extends RefCounted
## The station layout (slice 334): districts, plazas, junctions and links in data/station_layout.json,
## the sites they read from the world's own constants, and the old-save remap of the moved aquifer pad.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
## Sites in different districts keep this far apart (metres).
const SITE_APART_M: float = 8.0
## A plaza keeps this far from every built thing and pad (metres).
const PLAZA_CLEAR_M: float = 6.0


func _gap_to_box(at: Vector2, box: Vector4) -> float:
	var dx: float = maxf(absf(at.x - box.x) - box.z, 0.0)
	var dz: float = maxf(absf(at.y - box.y) - box.w, 0.0)
	return sqrt(dx * dx + dz * dz)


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


func test_plazas_are_clear_of_built_things_and_pads() -> String:
	var pads: Array[Vector2] = []
	for id: String in StationLayout.site_ids():
		if id.ends_with("_pad") or id in ["lab_quarter", "basalt_ridge", "frost_flats", "landing_field"]:
			pads.append(StationLayout.site_at(id))
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza["at"])
		for spot: Vector4 in BiomeData.SCENE_SPOTS:
			if _gap_to_box(at, spot) < PLAZA_CLEAR_M:
				return "Plaza %s is %.1f m from the thing at (%s, %s)." % [plaza["id"], _gap_to_box(at, spot), spot.x, spot.y]
		for pad_at: Vector2 in pads:
			var gap: float = _gap_to_box(at, Vector4(pad_at.x, pad_at.y, BiomeData.PAD_HALF_M, BiomeData.PAD_HALF_M))
			if gap < PLAZA_CLEAR_M:
				return "Plaza %s is %.1f m from the pad at %s." % [plaza["id"], gap, pad_at]
		if not StationLayout.in_reach(String(plaza["district"]), at):
			return "Plaza %s is outside its district." % plaza["id"]
	return ""


func test_plaza_ground_is_flat_and_kept_clear() -> String:
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = StationLayout.point(plaza["at"])
		if BiomeData.pad_spread_m(at) > BiomeData.PAD_SPREAD_MAX_M:
			return "Plaza %s ground varies by %.2f m." % [plaza["id"], BiomeData.pad_spread_m(at)]
		if not BiomeData.is_road_cell(Vector2i((at / Terrain.CELL_M).floor())):
			return "Plaza %s middle can be dug or built on." % plaza["id"]
		if StationPlazas.lamp_spots(plaza).size() < 2 or StationPlazas.lamp_spots(plaza).size() > 4:
			return "Plaza %s has the wrong lamp count." % plaza["id"]
	return ""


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
	gs.set_world_seed(78)
	return gs


func test_an_old_save_remaps_a_rover_at_the_old_pad() -> String:
	var gs: Node = _fresh_farm()
	var old: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var far := Transform3D(Basis.IDENTITY, Vector3(40.0, 0.05, 40.0))
	old.erase("layout_version")
	old["rover_transforms"] = {
		GameState.ROVER: Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD_OLD + Vector3(1.0, 0.05, -2.0)),
		"rover_far": far,
	}
	var problem: String = gs.farm_dict_problem(old)
	if problem == "":
		gs.put_farm(old)
		var moved: Vector3 = (gs.rover_transforms[GameState.ROVER] as Transform3D).origin
		var want: Vector3 = GameState.AQUIFER_PAD + Vector3(1.0, 0.05, -2.0)
		if moved.distance_to(want) > 0.001:
			problem = "The rover at the old pad is at %s, not %s." % [moved, want]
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
	if (poses["a"] as Transform3D).origin.distance_to(GameState.AQUIFER_PAD) > 0.001:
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
	if (points[0] as Vector3).distance_to(GameState.AQUIFER_PAD) > 0.001 or points[1] != Vector3(40, 0, 40):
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
