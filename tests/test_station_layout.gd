extends RefCounted
## The station layout (slice 334): districts, plazas, junctions and links in data/station_layout.json,
## the sites they read from the world's own constants, and the old-save remap of the moved aquifer pad.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
## Sites in different districts keep this far apart (metres).
const SITE_APART_M: float = 8.0
## A plaza's painted reach keeps this far from every built thing and pad (metres).
const PLAZA_CLEAR_M: float = 1.0
## A plaza's ground varies by less than this over its painted reach (metres).
const PLAZA_SPREAD_MAX_M: float = 1.0
## The farm seed the tests use.
const FARM_SEED: int = 78
## How high above the ground the old-save rover is parked.
const ABOVE_GROUND_M: float = 0.05
## Roads are sampled this often along each segment (metres).
const ROAD_SAMPLE_M: float = 0.5
## Scatter seeds checked for props on plazas.
const SCATTER_SEEDS: Array[int] = [0, 7, 99, 424242]
## Where each plaza's sign was seen to stand well: beside the drawn paths, hiding no prompt.
const SIGN_SPOTS: Dictionary[String, Vector2] = {
	"station_square": Vector2(1.0, 32.0),
	"science_plaza": Vector2(-40.0, -66.0),
	"works_yard": Vector2(8.5, -47.33),
	"market_square": Vector2(-11.0, 82.804),
	"east_post": Vector2(93.214, 24.17),
}


func _gap_to_box(at: Vector2, box: Vector4) -> float:
	var dx: float = maxf(absf(at.x - box.x) - box.z, 0.0)
	var dz: float = maxf(absf(at.y - box.y) - box.w, 0.0)
	return sqrt(dx * dx + dz * dz)


## The distance between two points on the ground (x, z), ignoring height.
func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func test_the_file_loads_with_every_part() -> String:
	if StationLayout.districts().size() != 5 or StationLayout.plazas().size() != 5:
		return "Expected 5 districts and 5 plazas, got %d and %d." % [StationLayout.districts().size(), StationLayout.plazas().size()]
	if StationLayout.junctions().is_empty() or StationLayout.links().is_empty():
		return "The layout has no junctions or no links."
	var dict: Dictionary = StationLayout.to_dict()
	for key: String in ["districts", "plazas", "junctions", "links", "sites"]:
		if not dict.has(key):
			return "to_dict is missing %s." % key
	for entry: Dictionary in dict["sites"]:
		if not entry.has("id") or not entry.has("at") or not entry.has("district"):
			return "A site row lacks id, at or district: %s" % [entry]
	return ""


func test_every_site_has_a_place_and_a_district() -> String:
	for id: String in StationLayout.site_ids():
		if StationLayout.site_at(id) == Vector2.INF:
			return "Site %s has no position." % id
		if StationLayout.district_of(id) == "":
			return "Site %s is in no district." % id
	if StationLayout.site_at("nowhere") != Vector2.INF:
		return "An unknown site has a position."
	return ""


func test_sites_read_the_real_constants() -> String:
	var pad: Vector2 = StationLayout.site_at("aquifer_pad")
	if pad != Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z):
		return "aquifer_pad is not GameState.AQUIFER_PAD: %s" % pad
	if StationLayout.site_at("colony_ruin") != ColonyRuin.ENTRANCE_AT:
		return "colony_ruin is not the ruin's entrance."
	if StationLayout.site_at("satellite_relay") != Terrain.RELAY:
		return "satellite_relay is not Terrain.RELAY."
	return ""


func test_every_site_is_inside_its_district() -> String:
	for id: String in StationLayout.site_ids():
		var district: String = StationLayout.district_of(id)
		var at: Vector2 = StationLayout.site_at(id)
		if not StationLayout.in_reach(district, at):
			return "Site %s at %s is outside district %s." % [id, at, district]
	return ""


func test_sites_in_different_districts_are_apart() -> String:
	var ids: Array[String] = StationLayout.site_ids()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			if StationLayout.district_of(ids[i]) == StationLayout.district_of(ids[j]):
				continue
			var gap: float = StationLayout.site_at(ids[i]).distance_to(StationLayout.site_at(ids[j]))
			if gap < SITE_APART_M:
				return "%s and %s are %.1f m apart, under %.0f m." % [ids[i], ids[j], gap, SITE_APART_M]
	return ""


## A plaza's painted reach: its radius and the one metre of soft edge TerrainGround paints past it.
func _reach(plaza: Dictionary) -> float:
	return StationLayout.plaza_radius(plaza) + 1.0


func test_plazas_are_clear_of_built_things_and_pads() -> String:
	var boxes: Array[Vector4] = []
	var points: Array[Vector2] = []
	for id: String in StationLayout.site_ids():
		var at: Vector2 = StationLayout.site_at(id)
		if id.ends_with("_pad") or id in ["lab_quarter", "basalt_ridge", "frost_flats", "landing_field"]:
			boxes.append(Vector4(at.x, at.y, BiomeData.PAD_HALF_M, BiomeData.PAD_HALF_M))
		elif id in ["tunnel_exit", "rover_start", "shuttle_terminal", "notice_board", "bram_bay", "landing_slab"]:
			points.append(at)
	boxes.append_array(BiomeData.SCENE_SPOTS)
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza["at"])
		var reach: float = _reach(plaza)
		for box: Vector4 in boxes:
			if _gap_to_box(at, box) < reach + PLAZA_CLEAR_M:
				return "Plaza %s (painted reach %.0f m) is %.1f m from the box at (%s, %s)." % [plaza["id"], reach, _gap_to_box(at, box), box.x, box.y]
		for spot: Vector2 in points:
			if at.distance_to(spot) < reach + PLAZA_CLEAR_M:
				return "Plaza %s (painted reach %.0f m) is %.1f m from the site at %s." % [plaza["id"], reach, at.distance_to(spot), spot]
		if not StationLayout.in_reach(String(plaza["district"]), at):
			return "Plaza %s is outside its district." % plaza["id"]
	return ""


## The plaza's own ground, over its painted reach, varies by less than a pad's limit.
func test_plaza_ground_is_flat_and_kept_clear() -> String:
	var none: Dictionary[Vector2i, int] = {}
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza["at"])
		var reach: int = int(ceilf(_reach(plaza)))
		var low: float = INF
		var high: float = -INF
		for dx: int in range(-reach, reach + 1):
			for dz: int in range(-reach, reach + 1):
				if Vector2(dx, dz).length() <= _reach(plaza):
					var h: float = Terrain.height(at + Vector2(dx, dz), none)
					low = minf(low, h)
					high = maxf(high, h)
		if high - low > PLAZA_SPREAD_MAX_M:
			return "Plaza %s ground varies by %.2f m over its reach." % [plaza["id"], high - low]
		# Every cell of the plaza refuses digging and stone; where the ground could be dug at all, the
		# refusal is the plaza's own.
		var radius: float = StationLayout.plaza_radius(plaza)
		var span: int = int(ceilf(radius / Terrain.CELL_M)) + 1
		var centre: Vector2i = Terrain.cell_at(at)
		var checked: int = 0
		for cx: int in range(centre.x - span, centre.x + span + 1):
			for cz: int in range(centre.y - span, centre.y + span + 1):
				var cell := Vector2i(cx, cz)
				if (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(at / Terrain.CELL_M) * Terrain.CELL_M >= radius:
					continue
				checked += 1
				var dig: String = Terrain.dig_problem(cell, none, FARM_SEED, none)
				var stone: String = StonePieces.problem(cell, StonePieces.WALL, none, [] as Array[Transform3D], none, FARM_SEED)
				if dig == "" or stone == "":
					return "Plaza %s cell %s can be dug or built on." % [plaza["id"], cell]
				if Terrain.can_dig(cell) and not HillDressing.is_at_rock(cell) and not BiomeMarkers.is_blocked_cell(cell) and not BiomeData.is_road_cell(cell):
					if dig != BiomeData.PLAZA_TEXT or stone != BiomeData.PLAZA_TEXT:
						return "Plaza %s cell %s answers dig '%s', stone '%s'." % [plaza["id"], cell, dig, stone]
		if checked < 10:
			return "Plaza %s checked only %d cells." % [plaza["id"], checked]
		if StationPlazas.lamp_spots(plaza).size() != StationPlazas.LAMPS_PER_PLAZA:
			return "Plaza %s has the wrong lamp count." % plaza["id"]
	return ""


func test_plazas_are_not_roads() -> String:
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza["at"])
		# Slice 335: a path comes into a plaza only to its middle junction (PathNetwork.problems checks
		# that nothing else enters), so the middle is a road cell only where a path of the network ends.
		var middle_cell: Vector2i = Vector2i((at / Terrain.CELL_M).floor())
		if BiomeData.is_road_cell(middle_cell) and not _is_a_path_end(at):
			return "Plaza %s middle is a road cell with no path ending there." % plaza["id"]
	return ""


func _is_a_path_end(at: Vector2) -> bool:
	for line: Array in PathNetwork.lines():
		if (line.front() as Vector2).is_equal_approx(at) or (line.back() as Vector2).is_equal_approx(at):
			return true
	return false


## Slice 334: scatter keeps off plazas, so no small or big prop stands on a plaza's paving, and a lamp
## or the sign never stands on one.
func test_no_scatter_prop_lies_on_a_plaza() -> String:
	for seed_value: int in SCATTER_SEEDS:
		SurfaceScatter.reset()
		var props: Array[Dictionary] = SurfaceScatter.props(seed_value)
		props.append_array(BigScatter.props(seed_value))
		for prop: Dictionary in props:
			var at: Vector2 = prop["at"]
			for plaza: Dictionary in StationLayout.plazas():
				var middle: Vector2 = StationLayout.point(plaza["at"])
				if at.distance_to(middle) < StationLayout.plaza_radius(plaza):
					return "Seed %d: a %s prop stands on %s at %s." % [seed_value, prop["kind"], plaza["id"], at]
			for cell: Vector2i in prop["cells"]:
				if BiomeData.is_plaza_cell(cell):
					return "Seed %d: a %s prop at %s covers plaza cell %s." % [seed_value, prop["kind"], at, cell]
		# The lamps and the sign are in plaza cells, so none shares a cell with a prop.
		for plaza: Dictionary in StationLayout.plazas():
			var spots: Array[Vector2] = StationPlazas.lamp_spots(plaza)
			spots.append(StationPlazas.sign_at(plaza))
			for spot: Vector2 in spots:
				var cell: Vector2i = Terrain.cell_at(spot)
				for prop: Dictionary in props:
					if (prop["cells"] as Array).has(cell):
						return "Seed %d: a lamp or sign of %s at %s shares a cell with a %s prop." % [seed_value, plaza["id"], spot, prop["kind"]]
	return ""


func test_plaza_lamps_and_signs_stay_off_roads_and_the_junction() -> String:
	for plaza: Dictionary in StationLayout.plazas():
		var middle: Vector2 = StationLayout.point(plaza["at"])
		var radius: float = StationLayout.plaza_radius(plaza)
		var spots: Array[Vector2] = StationPlazas.lamp_spots(plaza)
		spots.append(StationPlazas.sign_at(plaza))
		for spot: Vector2 in spots:
			if BiomeData.is_road_cell(Terrain.cell_at(spot)) or BiomeData.on_road(spot):
				return "Plaza %s has a lamp or sign on a road at %s." % [plaza["id"], spot]
			if spot.distance_to(middle) > radius:
				return "Plaza %s has a lamp or sign outside it at %s." % [plaza["id"], spot]
		var sign_spot: Vector2 = StationPlazas.sign_at(plaza)
		if sign_spot.distance_to(middle) < radius - StationPlazas.SIGN_INSET_M - 0.01:
			return "Plaza %s sign is not at the plaza's edge." % plaza["id"]
		for junction: Dictionary in StationLayout.junctions():
			if junction.get("plaza", "") == plaza["id"] and StationLayout.point(junction["at"]) != middle:
				return "Junction %s is not on its plaza's middle." % junction["id"]
			if sign_spot.distance_to(StationLayout.point(junction["at"])) < 1.0:
				return "Plaza %s sign stands on junction %s." % [plaza["id"], junction["id"]]
		var yaw: float = StationPlazas.sign_yaw(plaza)
		var faces := Vector2(sin(yaw), cos(yaw))
		if faces.dot((middle - sign_spot).normalized()) < 0.99:
			return "Plaza %s sign does not face its middle." % plaza["id"]
	return ""


func test_a_plaza_row_with_no_point_is_skipped_and_radius_has_one_default() -> String:
	var bare: Dictionary = {"id": "x", "at": [1, 2]}
	if StationLayout.plaza_radius(bare) != StationLayout.DEFAULT_PLAZA_RADIUS_M:
		return "A plaza with no radius does not get the default."
	if StationLayout.point(["bad"]) != Vector2.INF:
		return "A malformed point is not INF."
	# Inject bad rows through the table the layout reads, then put the real one back.
	var real_data: Dictionary = StationLayout._data
	var real_loaded: bool = StationLayout._loaded
	var real_count: int = StationLayout.plazas().size()
	StationLayout._data = {"plazas": [
		{"id": "no_at", "radius_m": 5},
		{"id": "text_at", "at": ["x", "y"]},
		{"id": "short_at", "at": [3]},
		{"id": "good", "at": [10, 20], "radius_m": 4},
	]}
	StationLayout._loaded = true
	StationLayout._lists = {}
	var listed: Array[Dictionary] = StationLayout.plazas()
	var problem: String = ""
	if listed.size() != 1 or listed[0].get("id") != "good":
		problem = "Bad plaza rows were listed: %d rows, not just the good one." % listed.size()
	StationLayout._data = real_data
	StationLayout._loaded = real_loaded
	StationLayout._lists = {}
	if problem == "" and StationLayout.plazas().size() != real_count:
		problem = "The real plazas did not come back."
	return problem


func test_plazas_build_follow_the_ground_and_free() -> String:
	var plazas := StationPlazas.new()
	var none: Dictionary[Vector2i, int] = {}
	plazas.build(none)
	# One sign each, and the lamps that have room beside the drawn paths.
	var want: int = StationLayout.plazas().size()
	for plaza: Dictionary in StationLayout.plazas():
		want += DrawnPosts.plaza_lamps(plaza).size()
	var problem: String = ""
	if plazas.get_child_count() != want:
		problem = "Built %d posts, expected %d." % [plazas.get_child_count(), want]
	else:
		var first: Node3D = plazas.get_child(0)
		var kept: Node = first
		first.position.y = 99.0
		plazas._on_terrain_changed()
		if plazas.get_child(0) != kept:
			problem = "terrain_changed rebuilt the posts instead of re-setting their heights."
		elif absf(first.position.y - Terrain.height(Vector2(first.position.x, first.position.z), GameState.dug)) > 0.001:
			problem = "terrain_changed did not set the post back on the ground."
	plazas.free()
	return problem


## The built posts themselves: each sign at its reviewed place beside the path, turned to its plaza's
## middle and lettered cream on ink; each lamp at its drawn place with the round lantern head. A
## second build puts up the same ones and no more.
func test_built_plaza_signs_and_lamps_stand_in_place() -> String:
	var plazas := StationPlazas.new()
	var none: Dictionary[Vector2i, int] = {}
	plazas.build(none)
	var first: int = plazas.get_child_count()
	plazas.build(none)
	var problems: PackedStringArray = []
	if plazas.get_child_count() != first:
		problems.append("%d posts, and %d after a second build." % [first, plazas.get_child_count()])
	if SIGN_SPOTS.size() != StationLayout.plazas().size():
		problems.append("%d plazas, but %d reviewed sign places." % [StationLayout.plazas().size(), SIGN_SPOTS.size()])
	for plaza: Dictionary in StationLayout.plazas():
		var id: String = plaza["id"]
		var post := plazas.get_node_or_null("Sign_%s" % id) as Node3D
		if post == null or not SIGN_SPOTS.has(id):
			problems.append("%s has no sign, or no reviewed place for one." % id)
			continue
		var at := Vector2(post.position.x, post.position.z)
		if at.distance_to(SIGN_SPOTS[id]) > 0.01:
			problems.append("The sign of %s is at %s, not %s." % [id, at, SIGN_SPOTS[id]])
		if DrawnPaths.on_drawn_path(at, 1.0):
			problems.append("The sign of %s is less than 1 m from a path." % id)
		var front := Vector2(post.basis.z.x, post.basis.z.z)
		if front.dot(at.direction_to(StationLayout.point(plaza["at"]))) < 0.9999:
			problems.append("The sign of %s doesn't face its plaza's middle." % id)
		var board := post.get_node(^"Board") as MeshInstance3D
		if (board.material_override as StandardMaterial3D).albedo_color != StationPlazas.CuteProps.INK or board.mesh is BoxMesh:
			problems.append("The sign of %s has a stand-in board." % id)
		if (board.get_node(^"Text") as Label3D).modulate != StationPlazas.CuteProps.CREAM:
			problems.append("The sign of %s is lettered in another color." % id)
		var lamps: Array[Vector2] = DrawnPosts.plaza_lamps(plaza)
		if lamps.is_empty() or plazas.has_node("Lamp_%s_%d" % [id, lamps.size()]):
			problems.append("%s has the wrong number of lamps." % id)
		for i: int in lamps.size():
			var lamp := plazas.get_node_or_null("Lamp_%s_%d" % [id, i]) as Node3D
			if lamp == null or not Vector2(lamp.position.x, lamp.position.z).is_equal_approx(lamps[i]):
				problems.append("Lamp %d of %s isn't at %s." % [i, id, lamps[i]])
			elif not (lamp.get_node(^"Head") as MeshInstance3D).mesh is SphereMesh:
				problems.append("Lamp %d of %s has a stand-in head." % [i, id])
	plazas.free()
	return "\n".join(problems)


func test_links_and_junctions_are_known_and_on_the_map() -> String:
	var seen: Dictionary = {}
	for junction: Dictionary in StationLayout.junctions():
		var at: Vector2 = StationLayout.point(junction["at"])
		if absf(at.x) > Terrain.HALF_M or absf(at.y) > Terrain.HALF_M:
			return "Junction %s is off the map at %s." % [junction["id"], at]
		if seen.has(junction["id"]):
			return "Junction %s is listed twice." % junction["id"]
		seen[junction["id"]] = true
	for link: Array in StationLayout.links():
		for end: String in link:
			if StationLayout.node_at(end) == Vector2.INF:
				return "Link %s has an unknown end %s." % [link, end]
	return ""


func test_the_aquifer_pad_passes_the_pad_rules() -> String:
	var at := Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z)
	var problems: Array[String] = BiomeData.pad_problems("aquifer", "pad", at)
	if not problems.is_empty():
		return problems[0]
	if BiomeData.pad_spread_m(at) > BiomeData.PAD_SPREAD_MAX_M:
		return "The aquifer pad ground is not flat."
	return ""


func _fresh_farm() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(FARM_SEED)
	return gs


func test_an_old_save_remaps_a_rover_at_the_old_pad() -> String:
	var gs: Node = _fresh_farm()
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var far := Transform3D(Basis.IDENTITY, Vector3(40.0, 0.05, 40.0))
	old.erase("layout_version")
	var parked := Vector3(GameState.AQUIFER_PAD_OLD.x + 1.0, 0.0, GameState.AQUIFER_PAD_OLD.z - 2.0)
	parked.y = Terrain.height(Vector2(parked.x, parked.z), gs.dug) + ABOVE_GROUND_M
	old["rover_transforms"] = {
		GameState.ROVER: Transform3D(Basis.IDENTITY, parked),
		"rover_far": far,
	}
	var problem: String = gs.farm_dict_problem(old)
	if problem == "":
		gs.put_farm(old)
		var moved: Vector3 = (gs.rover_transforms[GameState.ROVER] as Transform3D).origin
		var want := Vector2(GameState.AQUIFER_PAD.x + 1.0, GameState.AQUIFER_PAD.z - 2.0)
		var above: float = moved.y - Terrain.height(Vector2(moved.x, moved.z), gs.dug)
		if Vector2(moved.x, moved.z).distance_to(want) > 0.001:
			problem = "The rover at the old pad is at %s, not over %s." % [moved, want]
		elif absf(above - ABOVE_GROUND_M) > 0.01:
			problem = "The remapped rover is %.3f m above the new ground, not %.2f m." % [above, ABOVE_GROUND_M]
		elif (gs.rover_transforms["rover_far"] as Transform3D).origin != far.origin:
			problem = "A rover far from the old pad moved."
		elif gs.layout_version != 1:
			problem = "layout_version is %d after the remap, not 1." % gs.layout_version
	gs.free()
	return problem


func test_the_remap_is_a_static_step_that_runs_once() -> String:
	var at := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD)
	var poses: Dictionary = {"a": at, GameState.TUNNEL_ROVER: at}
	StationLayout.migrate_poses(poses, {}, 0)
	if _flat((poses["a"] as Transform3D).origin, GameState.AQUIFER_PAD) > 0.001:
		return "migrate_poses did not move the rover to the new pad."
	if (poses[GameState.TUNNEL_ROVER] as Transform3D).origin != GameState.AQUIFER_PAD_OLD:
		return "migrate_poses moved the tunnel rover."
	var again: Dictionary = {"a": at}
	StationLayout.migrate_poses(again, {}, StationLayout.VERSION)
	if (again["a"] as Transform3D).origin != GameState.AQUIFER_PAD_OLD:
		return "migrate_poses ran on a save already on the new layout."
	var routes: Dictionary = {"a": {"stops": ["dome_door", "bram_bay"], "index": 0, "points": [GameState.AQUIFER_PAD_OLD, Vector3(40, 0, 40)]}}
	StationLayout.migrate_poses({}, routes, 0)
	var points: Array = routes["a"]["points"]
	if _flat(points[0] as Vector3, GameState.AQUIFER_PAD) > 0.001 or points[1] != Vector3(40, 0, 40):
		return "A route point was not remapped by the same rule."
	return ""


func test_a_fresh_farm_round_trips_on_layout_one() -> String:
	var gs: Node = _fresh_farm()
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problem: String = ""
	if int(data.get("layout_version", 0)) != 1:
		problem = "A new farm saves layout_version %s, not 1." % data.get("layout_version")
	var spot := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD)
	data["rover_transforms"] = {GameState.ROVER: spot}
	if problem == "":
		problem = gs.farm_dict_problem(data)
	if problem == "":
		gs.put_farm(data)
		if gs.layout_version != 1:
			problem = "layout_version is %d after a load, not 1." % gs.layout_version
		elif (gs.rover_transforms[GameState.ROVER] as Transform3D).origin != GameState.AQUIFER_PAD_OLD:
			problem = "A farm already on layout 1 had its rover remapped."
	gs.free()
	return problem


func test_the_remap_reach_is_six_metres() -> String:
	var reach: float = StationLayout.MIGRATE_REACH_M
	if reach != 6.0:
		return "The remap reach is %s m, not 6." % reach
	var inside := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD + Vector3(5.9, 0.0, 0.0))
	var exact := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD + Vector3(reach, 0.0, 0.0))
	var outside := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD + Vector3(6.1, 0.0, 0.0))
	var poses: Dictionary = {"in": inside, "exact": exact, "out": outside}
	StationLayout.migrate_poses(poses, {}, 0)
	if (poses["in"] as Transform3D).origin.x == inside.origin.x:
		return "A rover 5.9 m from the old pad did not move."
	if (poses["exact"] as Transform3D).origin.x == exact.origin.x:
		return "A rover exactly 6.0 m from the old pad did not move (the check is <=)."
	if (poses["out"] as Transform3D).origin != outside.origin:
		return "A rover 6.1 m from the old pad moved."
	return ""


func test_a_guest_or_partial_dict_does_not_migrate() -> String:
	var gs: Node = _fresh_farm()
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	old.erase("layout_version")
	var spot := Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD)
	old["rover_transforms"] = {GameState.ROVER: spot}
	var problem: String = gs.farm_dict_problem(old)
	var was: bool = FarmCommands.guest
	if problem == "":
		FarmCommands.guest = true
		gs.put_farm(old)
		FarmCommands.guest = was
		if (gs.rover_transforms[GameState.ROVER] as Transform3D).origin != GameState.AQUIFER_PAD_OLD:
			problem = "A guest remapped the host's rover pose."
		elif gs.layout_version != 1:
			problem = "A guest's layout_version is %d, not 1." % gs.layout_version
	FarmCommands.guest = was
	gs.free()
	return problem


func test_save_load_save_round_trips_the_layout() -> String:
	var gs: Node = _fresh_farm()
	var first: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var problem: String = gs.farm_dict_problem(first)
	if problem == "":
		gs.put_farm(first)
		var second: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		if int(second.get("layout_version", 0)) != 1 or int(first.get("layout_version", 0)) != 1:
			problem = "layout_version is not 1 on both saves."
		elif second.hash() != first.hash():
			problem = "A save, load, save changed the farm."
	gs.free()
	return problem


func test_the_aquifer_pad_ground_is_kept_clear() -> String:
	var none: Dictionary[Vector2i, int] = {}
	var at := Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z)
	for dx: int in range(-2, 2):
		for dz: int in range(-2, 2):
			var cell: Vector2i = Terrain.cell_at(at + Vector2(dx + 0.5, dz + 0.5))
			if Terrain.dig_problem(cell, none, FARM_SEED, none) == "":
				return "The aquifer pad cell %s can be dug." % cell
	# Each branch road, sampled every 0.5 m, keeps its half-width clear of every scene box.
	for spot: Vector4 in BiomeData.SCENE_SPOTS:
		for line: Array in BiomeData.branches().values():
			for i: int in range(line.size() - 1):
				var from: Vector2 = line[i]
				var to: Vector2 = line[i + 1]
				var steps: int = maxi(1, int(ceilf(from.distance_to(to) / ROAD_SAMPLE_M)))
				for step: int in steps + 1:
					var on_road: Vector2 = from.lerp(to, float(step) / float(steps))
					if _gap_to_box(on_road, spot) < BiomeData.ROAD_HALF_M:
						return "A branch road at %s comes within its half-width of the thing at (%s, %s)." % [on_road, spot.x, spot.y]
	return ""


func test_copied_positions_match_the_scene() -> String:
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var world: Node = scene.get_node_or_null("WorldView/WorldViewport/World")
	var problem: String = ""
	if world == null:
		problem = "main_farm.tscn has no World node."
	else:
		var pad: Node3D = world.get_node_or_null("FieldCalPad")
		var lab: Node3D = world.get_node_or_null("Airlock")
		var bay: Node3D = world.get_node_or_null("BramBay")
		var stand: StaticBody3D = world.get_node_or_null("BramFuelStand")
		if pad == null or lab == null or bay == null:
			problem = "main_farm.tscn lacks FieldCalPad, Airlock or BramBay."
		elif Vector2(pad.position.x, pad.position.z) != StationLayout.FIELD_CAL_PAD:
			problem = "FIELD_CAL_PAD %s is not the scene's %s." % [StationLayout.FIELD_CAL_PAD, pad.position]
		elif Vector2(lab.position.x, lab.position.z) != LandMeasure.AIRLOCK:
			problem = "The dome airlock is not LandMeasure.AIRLOCK."
		elif Vector2(bay.position.x, bay.position.z) != StationLayout.site_at("bram_bay"):
			problem = "Bram's bay node is not at the bay stop."
		elif stand == null:
			problem = "Bram's fuel stand is missing."
		else:
			var shape: CollisionShape3D = stand.get_node("Shape")
			var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
			var at: Vector3 = stand.transform * shape.position
			if not Vector4(at.x, at.z, half.x, half.z) in BiomeData.SCENE_SPOTS:
				problem = "Bram's fuel stand footprint differs from SCENE_SPOTS."
	scene.free()
	return problem


## The market and outer squares have no claim on the ground, even for games with spare places.
const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const StreetTests := preload("res://tests/test_street_kit.gd")
const MARKET_SEEDS: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 21, 39, 78, 357, 384, 9001, 424242]


func test_market_keeps_people_paths_prompts_finds_and_stands_clear() -> String:
	var saved: int = GameState.world_seed
	var problem := ""
	for world_seed: int in MARKET_SEEDS:
		GameState.world_seed = world_seed
		SurfaceScatter.reset()
		EnvScatter.reset()
		problem = _market_problem(world_seed)
		if problem != "":
			problem = "Seed %d: %s" % [world_seed, problem]
			break
	GameState.world_seed = saved
	SurfaceScatter.reset()
	EnvScatter.reset()
	return problem


func _market_problem(world_seed: int) -> String:
	var day := world_seed % 7
	var dealt := hash(MapFillNear.dealt_layout(world_seed))
	var places: Array[Vector2] = []
	# Both dew mornings, the nests, mugs, wash lines, nails, and the other daily games.
	places.append_array(FarmSpots.fixed(world_seed, day))
	places.append_array(FarmSpots.before(&"tortoise", world_seed, day))
	places.append_array(TortoiseSpots.spots(world_seed, day))
	places.append_array(GameState.Gnats.spots(GameState, day))
	places.append_array([Shuttle.TERMINAL_AT, Shuttle.RETURN_AT, LarderWing.PAD_CRATE_AT])
	places.append_array([WasherQuest.FRONT, WasherQuest.BIG, WasherQuest.SMALL, WonkyColony.DOOR_AT])
	for area: String in ["market_square", "science_plaza", "works_yard", "east_post"]:
		var stop := CoffeeTruck.stop(area)
		places.append_array([stop.at, stop.post, stop.hatch])
		for i: int in CoffeeTruckQueue.PLACES[area].size():
			places.append(CoffeeTruckQueue.place(area, i, stop.at, stop.yaw))
	var walks: Array = DrawnPaths.FootPaths.lines().values()
	walks.append_array(DrawnPaths.FootPaths.trails().values())
	walks.append_array(GameState.Shoes.BRAM_WAYS.values())
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		for i: int in route.size():
			if route[i].zone == NpcRounds.FARM and route[i - 1].zone == NpcRounds.FARM:
				walks.append([route[i - 1].at, route[i].at])
	var rows := StationPlazas._scenery_layout(world_seed, day)
	if hash(MapFillNear.dealt_layout(world_seed)) != dealt or rows != StationPlazas._scenery_layout(world_seed, day):
		return "Plaza scenery changed a deal or differed on a second build."
	var outer: Array[Dictionary] = []
	var seen: Array[Rect2] = []
	var streets := StreetTests.new()
	var stalls := 0
	var freight := 0
	var lamps := 0
	for row: Dictionary in rows:
		var foot: Rect2 = row.foot
		var label := "%s at %s" % [row.kind, row.at]
		if row.area in ["works_yard", "science_plaza", "east_post"]:
			outer.append(row)
			for cell: Vector2i in StreetKit.cells(foot):
				if CoffeeTruck.on_lane(cell) or SurfaceScatter._seed_delta(world_seed).has(cell):
					return "%s covers the truck route or a find." % label
			for heap: Vector2 in BeetleQuest.HEAPS:
				if heap.distance_to(heap.clamp(foot.position, foot.end)) < 2.5:
					return "%s covers the beetles sweeping around %s." % [label, heap]
			for id: String in StationGifts.ids():
				for part: Dictionary in StationGifts.parts(id):
					if foot.intersects(StationGifts.footprint(part)):
						return "%s covers the station gift %s." % [label, id]
		if row.kind in [&"market_greens", &"market_fruit"]:
			stalls += 1
		if row.kind == &"market_cargo":
			freight += 1
		if row.kind == &"lamp" and row.area == "road":
			lamps += 1
		for at: Vector2 in places:
			if at.is_finite() and at.distance_to(at.clamp(foot.position, foot.end)) < 1.0:
				return "%s covers a prompt, person, find or stand at %s." % [label, at]
		for line: Array in BiomeData.road_lines():
			if streets._off(foot, line) < RoadEdges.LANE_HALF_M:
				return "%s is in a rover lane." % label
		for line: Array in walks:
			if streets._off(foot, line) < 1.0:
				return "%s is on a walk." % label
		for corner: Vector2 in [foot.position, foot.end, foot.get_center(), Vector2(foot.position.x, foot.end.y), Vector2(foot.end.x, foot.position.y)]:
			if DrawnPaths.on_drawn_path(corner) or DrawnPaths.FootPaths.trail_inset(corner) >= 0.0:
				return "%s is on the path at %s." % [label, corner]
		if RoadEdges._hits(seen, foot) or RoadEdges._hits(DrawnPosts._solid_boxes(), foot):
			return "%s covers an existing piece or a shop." % label
		if foot.intersects(StationGifts.footprint(StationGifts.parts(StationGifts.CLOCK)[0])):
			return "%s covers the town clock." % label
		var rover := WonkyColony.ROVER_AT
		if rover.distance_to(rover.clamp(foot.position, foot.end)) < WonkyColony.ROVER_RING_M + WonkyColony.ROVER_HALF_M:
			return "%s covers the circling rover." % label
		seen.append(foot)
	if stalls < 2 or freight < 2 or lamps == 0:
		return "Only %d stalls, %d stacks and %d approach lamps." % [stalls, freight, lamps]
	return _outer_build_problem(outer)


## Load with a fence on every new piece. Clearing that work restores the same
## layout, then parked rovers from either player can cover it again.
func _outer_build_problem(rows: Array[Dictionary]) -> String:
	var wanted := {"works_yard": [&"parts_bench", &"pipe_rack"], "science_plaza": [&"wind_meter", &"sky_notices"],
			"east_post": [&"lookout", &"parcels"]}
	for area: String in wanted:
		for kind: StringName in wanted[area]:
			if not rows.any(func(row: Dictionary) -> bool: return row.area == area and row.kind == kind):
				return "No %s at %s." % [kind, area]
	var saved := GameState.structures.duplicate()
	var plazas := StationPlazas.new()
	plazas._market = rows
	plazas._market_day = GameClock.get_day_index()
	for row: Dictionary in rows:
		var cells := StreetKit.cells(row.foot)
		GameState.structures[cells.back()] = {"kind": "fence", "rot": 0}
	var built := GameState.structures.duplicate(true)
	plazas._refresh_market()
	var problem := ""
	if plazas._shown.has(true) or GameState.structures != built:
		problem = "Plaza scenery covered or changed a saved fence."
	GameState.structures.assign(saved)
	plazas._refresh_market()
	for area: String in wanted:
		if not plazas._batches.has(area) or not plazas._batches[area].visible:
			problem = "Nothing came back at %s after clearing the fences." % area
	for row: Dictionary in rows:
		plazas._parked.append(Vector3(row.at.x, row.at.y, Terrain.ROVER_HALF_WIDTH_M))
	plazas._refresh_market()
	if plazas._shown.has(true):
		problem = "Scenery still stands in a parked rover."
	plazas.free()
	return problem


func test_outer_models_fit_their_footprints_and_thin_out() -> String:
	var table: Dictionary = StationLayout._table()["outer_squares"]
	var areas: Dictionary = table.areas
	if areas.works_yard.size() <= areas.science_plaza.size() or areas.science_plaza.size() <= areas.east_post.size():
		return "The outer squares do not thin out toward East Post."
	for kind: String in table.half_m:
		var model := StreetKit.model(StringName(kind))
		var half := StationLayout.point(table.half_m[kind])
		if model.verts.is_empty():
			return "%s has no model." % kind
		for point: Vector3 in model.verts:
			if absf(point.x) > half.x or absf(point.z) > half.y:
				return "%s extends beyond its footprint at %s." % [kind, point]
	return ""


func test_market_batches_give_way_to_edits_and_parked_rovers() -> String:
	var plazas := StationPlazas.new()
	plazas._build_market()
	var problem := ""
	var market := 0
	for area: String in plazas._batches:
		if area in ["road", "square", "port"]:
			market += 1
		elif area not in ["works_yard", "science_plaza", "east_post"]:
			problem = "Unexpected scenery batch at %s." % area
	if market == 0 or market > 3 or not plazas.find_children("*", "CollisionObject3D", true, false).is_empty():
		problem = "The market needs one to three batches and no bodies."
	for batch: MeshInstance3D in plazas._batches.values():
		if batch.mesh.get_surface_count() != 1 or batch.mesh.surface_get_material(0) != StreetKit.material():
			problem = "Market pieces must share the street material."
	var k := plazas._shown.find(true)
	if k < 0:
		problem = "The whole market disappeared."
	else:
		var row: Dictionary = plazas._market[k]
		var cell: Vector2i = row.cells[0]
		var plot := Vector3i(cell.x, 0, cell.y)
		for edit: Array in [[GameState.dug, cell, 1], [GameState.stone_pieces, cell, 1], [GameState.structures, cell, {"kind": "fence", "rot": 0}],
				[GameState.tilled_cells, plot, true], [GameState.plantings, plot, {}]]:
			var work: Dictionary = edit[0]
			work[edit[1]] = edit[2]
			plazas._refresh_market()
			var covered := not plazas._shown[k]
			work.erase(edit[1])
			plazas._refresh_market()
			if not covered or not plazas._shown[k]:
				problem = "An edit at %s did not hide and restore %s." % [cell, row.kind]
		plazas._parked.append(Vector3(row.at.x, row.at.y, Terrain.ROVER_HALF_WIDTH_M))
		plazas._refresh_market()
		if plazas._shown[k]:
			problem = "A parked rover shares ground with %s." % row.kind
	plazas.free()
	return problem
