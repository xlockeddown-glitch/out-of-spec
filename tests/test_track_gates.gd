extends RefCounted

const Gates := preload("res://scripts/world/track_gates.gd")
const GlowGnats := preload("res://scripts/world/glow_gnats.gd")
const ZONES: Array[StringName] = [&"polar_caps", &"olympus_caves", &"valles_marineris", &"flooded_aquifer"]
const SINKHOLE_SIZE := Vector3(4.0, 3.0, 4.0)


func test_twenty_meter_approaches_thicken_toward_the_gate() -> String:
	# Check the design before a seed or a player's work takes pieces away.
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Gates.TABLE))
	for row: Dictionary in table.tracks:
		var near_count := 0
		var far_count := 0
		var reach := 0.0
		for item: Array in row.verge:
			var distance := float(item[0])
			reach = maxf(reach, distance)
			if distance < 10.0:
				near_count += 1
			else:
				far_count += 1
		if reach < 19.0 or reach > 21.0 or near_count <= far_count:
			return "%s needs a denser approach near the gate and a light start about 20 m out." % row.zone
	return ""


func test_gate_clearance_and_access_across_twenty_farms() -> String:
	var old := GameState.world_seed
	var buildings := GameState.structures.duplicate()
	var gates := Gates.new()
	var problem := ""
	for world_seed: int in range(20):
		GameState.world_seed = world_seed
		GameState.structures.clear()
		var day := 1 + world_seed
		gates.layout(world_seed, day)
		problem = _check(gates, world_seed, day)
		if problem != "":
			problem = "Seed %d. %s" % [world_seed, problem]
			break
	gates.free()
	GameState.structures.assign(buildings)
	GameState.world_seed = old
	return problem


## Only a piece with one of the day's finds on its spot may step aside. When each day dealt every
## piece again, a third of them stood somewhere new each morning.
func test_most_pieces_stay_put_from_day_to_day() -> String:
	var gates := Gates.new()
	var stood := 0
	var moved := 0
	for world_seed: int in [7, 99, 1234]:
		var before: Array = []
		for day: int in range(1, 9):
			gates.layout(world_seed, day)
			var now: Array = gates.pieces.map(func(p: Dictionary) -> Array: return [p.zone, p.kind, p.at])
			for piece: Array in before:
				stood += 1
				if piece not in now:
					moved += 1
			before = now
	gates.free()
	if stood == 0 or moved * 4 > stood:
		return "%d of %d pieces moved overnight." % [moved, stood]
	return ""


func _check(gates: Gates, world_seed: int, day: int) -> String:
	var sites: Array[Vector2] = []
	var forage := Forage.layout(world_seed, day)
	for entry: Dictionary in forage.finds + forage.homes + Forage.layout(world_seed, day, true).finds:
		sites.append(entry.at)
	for game: GDScript in [KnockStones, EggRuns, MugTrays, CoreHalves]:
		for slot: int in game.COUNT:
			sites.append(game.place(GameState, slot, day))
	sites.append_array(SurveyNails.spots(GameState, day))
	# They come out at dusk, when a player may be standing at the gate.
	sites.append_array(GlowGnats.spots(GameState, day))
	var ore := SurfaceScatter._seed_delta(world_seed)
	var roads: Dictionary[StringName, Array] = {}
	var blocked := LayoutSweep.fixed_cells(world_seed).duplicate()
	var walks := SurveyNails.walking_paths(GameState)
	var signs: Array[Vector2] = []
	for sign: Dictionary in ExitSignposts.signs():
		signs.append(DrawnPosts.exit_sign(sign))
	for zone: StringName in ZONES:
		var pad := BiomeData.zone_pad(zone)
		roads[zone] = PathNetwork.lit_road(zone)
		if roads[zone].is_empty() or not LayoutSweep._has_approach(walks, pad):
			return "No walking approach to %s." % zone
		var posts := 0
		var verge := 0
		var trigger := pad + Vector2(GameState.ICE_TRIGGER_OFFSET.x, GameState.ICE_TRIGGER_OFFSET.z)
		var half := Vector2(GameState.ICE_TRIGGER_SIZE.x, GameState.ICE_TRIGGER_SIZE.z) * 0.5
		if zone == &"flooded_aquifer":
			trigger = pad
			half = Vector2(SINKHOLE_SIZE.x, SINKHOLE_SIZE.z) * 0.5
		for p: Dictionary in gates.pieces:
			if p.zone != String(zone):
				continue
			var at: Vector2 = p.at
			var r: float = p.radius
			if at.distance_to(at.clamp(trigger - half, trigger + half)) <= r or at.distance_to(pad) < r + BigScatter.TURN_RADIUS_M:
				return "%s at %s covers the pad or its prompt." % [p.kind, at]
			for sign: Vector2 in signs:
				if at.distance_to(sign) < r + ExitSignposts.BOARD_SIZE.x * 0.5:
					return "%s at %s covers the sign at %s." % [p.kind, at, sign]
			if DrawnPaths.FootPaths.trail_inset(at) > -r:
				return "%s at %s covers a country trail." % [p.kind, at]
			if DrawnPaths.on_drawn_path(at, r) or BiomeData.road_gap(at) < r + RoadEdges.LANE_HALF_M:
				return "%s at %s covers a path." % [p.kind, at]
			for site: Vector2 in sites:
				if at.distance_to(site) < r + 1.0:
					return "%s at %s covers a find or stand at %s." % [p.kind, at, site]
			for cell: Vector2i in p.cells:
				if cell in ore:
					return "%s at %s covers a buried find." % [p.kind, at]
				# Even treating the decorations as walls must leave a driving route.
				blocked[cell] = "decoration"
			GameState.structures[Terrain.cell_at(at)] = {"kind": "fence", "rot": 0}
			if p.post:
				posts += 1
			else:
				verge += 1
		if posts != 2 or verge < 3:
			return "%s has %d posts and %d roadside pieces." % [zone, posts, verge]
	var problems := WayfindingAudit.seed_road_problems(world_seed, blocked, roads, [])
	if not problems.is_empty():
		return problems[0]
	gates._refresh()
	if gates.shown.has(true):
		return "A fence did not hide a piece."
	return ""


func test_matching_gate_batches_give_way_to_the_players() -> String:
	var host := Gates.new()
	var guest := Gates.new()
	var problem := _compare(host, guest)
	host.free()
	guest.free()
	return problem


func _compare(host: Gates, guest: Gates) -> String:
	host._rebuild()
	guest._rebuild()
	if host.pieces != guest.pieces or host.shown != guest.shown:
		return "Two views disagree on where to draw the gates."
	if not host.find_children("*", "CollisionObject3D", true, false).is_empty():
		return "The new scenery has a body or trigger."
	var batches := host.find_children("*", "MeshInstance3D", true, false)
	if batches.size() != ZONES.size():
		return "Expected one street kit mesh per entrance."
	for batch: MeshInstance3D in batches:
		if batch.mesh.get_surface_count() != 1 or batch.mesh.surface_get_material(0) != StreetKit.material():
			return "A gate lost the shared lamp material."
	var targets: Array[int] = []
	for zone: StringName in ZONES:
		for i: int in host.pieces.size():
			if host.shown[i] and host.pieces[i].zone == String(zone):
				targets.append(i)
				break
	if targets.size() != ZONES.size():
		return "Missing visible scenery at an entrance."
	var still_visible := func(i: int) -> bool: return host.shown[i]
	for i: int in targets:
		GameState.dug[Terrain.cell_at(host.pieces[i].at)] = 1
	host._refresh()
	var dug := not targets.any(still_visible)
	for i: int in targets:
		var cell := Terrain.cell_at(host.pieces[i].at)
		GameState.dug.erase(cell)
		GameState.plantings[Vector3i(cell.x, 0, cell.y)] = {"crop_id": "tuber"}
	host._refresh()
	var planted := not targets.any(still_visible)
	for i: int in targets:
		var at: Vector2 = host.pieces[i].at
		var cell := Terrain.cell_at(at)
		GameState.plantings.erase(Vector3i(cell.x, 0, cell.y))
		host._parked.append(Vector3(at.x, at.y, 1.0))
	host._refresh()
	var parked := not targets.any(still_visible)
	host._parked.clear()
	host._refresh()
	if not dug or not planted or not parked or host.shown != guest.shown:
		return "A gate did not disappear and return after digging, planting or parking."
	return ""


func test_farm_keeps_track_labels_and_parking_prompts() -> String:
	return await preload("res://tests/test_groundfall_ui.gd").new()._on_the_farm(_on_farm)


func _on_farm(_world: RefCounted, farm: Node) -> String:
	var world := farm.get_node("WorldView/WorldViewport/World")
	var gates := world.get_node_or_null("TrackGates") as Gates
	if gates == null or gates.street != world.get_node("StreetKit"):
		return "The farm has no gates connected to its street kit."
	var names: Array = []
	for row: Array in [["PolarTrack", GameState.POLAR_PAD, "POLAR CAPS", farm.VERB_POLAR_TRACK],
			["ClimbTrack", GameState.OLYMPUS_PAD, "OLYMPUS MONS", farm.VERB_OLYMPUS_CLIMB],
			["CanyonRoad", GameState.VALLES_PAD, "VALLES MARINERIS", farm.VERB_VALLES_ROAD]]:
		var track := world.get_node_or_null(row[0]) as Node3D
		var pad := world.get_node_or_null(row[0] + "Pad") as ParkingPad
		if track == null or track.position != row[1] or pad == null or pad.position != row[1] + GameState.ICE_TRIGGER_OFFSET:
			return "%s moved." % row[0]
		if pad.verb != row[3] or not pad.monitoring or not pad.get_collision_mask_value(2):
			return "%s lost its rover prompt." % row[0]
		var labels := track.find_children("*", "Label3D", true, false)
		if not labels.any(func(label: Label3D) -> bool:
			return label.text == row[2] and label.position == Vector3.UP * 3.6 and label.no_depth_test):
			return "%s lost its label." % row[0]
		names.append_array(labels.filter(func(label: Label3D) -> bool: return label.text == row[2]))
	# The sinkhole has a centered parking box and its label is on the road sign.
	var sinkhole := world.get_node_or_null("SinkholePad") as ParkingPad
	var spring := world.get_node_or_null("SoftSinkhole") as MeshInstance3D
	if spring == null or spring.position.x != GameState.AQUIFER_PAD.x or spring.position.z != GameState.AQUIFER_PAD.z:
		return "The spring moved."
	if sinkhole == null or sinkhole.position != GameState.AQUIFER_PAD or sinkhole.verb != farm.VERB_SINKHOLE \
			or not sinkhole.monitoring or not sinkhole.get_collision_mask_value(2):
		return "The sinkhole lost its rover prompt."
	var shape := sinkhole.get_child(0) as CollisionShape3D
	if shape == null or shape.disabled or shape.position != Vector3.UP * SINKHOLE_SIZE.y * 0.5 \
			or not shape.shape is BoxShape3D or (shape.shape as BoxShape3D).size != SINKHOLE_SIZE:
		return "The sinkhole parking box changed."
	var signs := world.get_node("ExitSignposts") as ExitSignposts
	var text := signs.text_of(&"flooded_aquifer")
	if not text.begins_with("Flooded Aquifer\n") or text != signs.billboard_text_of(&"flooded_aquifer"):
		return "The sinkhole lost its road label."
	var billboard := signs.get_node_or_null("Sign_flooded_aquifer/Billboard") as Label3D
	if billboard == null or not billboard.no_depth_test or billboard.position != Vector3.UP * ExitSignposts.BILLBOARD_HEIGHT_M:
		return "The sinkhole road label moved or lost its visibility."
	# Last, for this moves the farm's own pieces about.
	for world_seed: int in 8:
		gates.layout(world_seed, 3)
		for label: Label3D in names:
			var problem := _cable_off_label(gates, label)
			if problem != "":
				return "Seed %d. %s" % [world_seed, problem]
	return ""


## On screen no gate's cable or flags may run through the name of the place.
func _cable_off_label(gates: Gates, label: Label3D) -> String:
	var view := Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0))
	# A billboard's box is a cube, so only its width is the real one.
	var half := Vector2(label.get_aabb().size.x, label.font_size * label.pixel_size) * 0.5
	if half.x < 0.5:
		return "The label %s has no size." % label.text
	for track: Dictionary in gates._settings.tracks:
		var ends: Array[Vector3] = []
		for piece: Dictionary in gates.pieces:
			if piece.zone == track.zone and piece.post:
				ends.append(piece.pose.origin + Vector3.UP * float(gates._settings.spool_m))
		if ends.size() != 2 or not track.get("cable", true):
			continue
		for k: int in 101:
			var off := (StreetKit.cable_point(ends[0], ends[1], gates._settings.sag_m, k / 100.0) - label.global_position) * view
			# The flags hang about half a meter under the cable.
			if absf(off.x) < half.x and off.y > -half.y and off.y - 0.5 < half.y:
				return "The cable at %s runs through the label %s." % [track.zone, label.text]
	return ""
