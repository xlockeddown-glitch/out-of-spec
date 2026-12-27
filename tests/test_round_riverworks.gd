extends RefCounted
## Measure imported faces, including the transforms that put them on the farm.
const FRESH_MODELS_EACH_TEST := true
const OLD := "res://assets/voxels/"
const CUTE := "res://assets/voxels_cute/"
const MODELS: Array[String] = [
	"farm_fuel_pump", "farm_fuel_tank", "bram_fuel_stand", "bram_bench", "buying_meter",
	"river_plant_drum", "river_plant_filter", "river_plant_panel", "river_plant_tank", "river_outfall",
	"river_pipe", "river_pipe_tee", "river_pipe_dive", "river_spout", "river_weigh_tank",
	"river_flow_meter", "river_bridge_wall", "river_leaper",
	"river_reeds", "river_sedge", "river_pebbles", "claim_board", "patch_sign", "check_post", "claim_stake",
]


func _faces(root: Node3D, part: String = "*") -> PackedVector3Array:
	var faces := PackedVector3Array()
	for node: Node in root.find_children(part, "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		faces.append_array((root.global_transform.affine_inverse() * mesh.global_transform) * mesh.mesh.get_faces())
	return faces


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for v: Vector3 in points:
		box = box.expand(v)
	return box


func test_cute_files_keep_their_feet_and_fit() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	for file: String in MODELS:
		var path: String = OLD + file + ".glb"
		var chosen: String = CuteLook.model_path(path)
		if chosen != CUTE + file + ".glb":
			return "Old drawing for " + file
		var old := (load(path) as PackedScene).instantiate() as Node3D
		var model := (load(chosen) as PackedScene).instantiate() as Node3D
		tree.root.add_child(old)
		tree.root.add_child(model)
		var original: AABB = _bounds(_faces(old))
		var faces: PackedVector3Array = _faces(model)
		old.free()
		model.free()
		print("  %s %d triangles" % [file, faces.size() / 3])
		var limit: int = 600 if RiverLook.PLANTS.has(file) else 5000
		if faces.is_empty() or faces.size() > limit * 3:
			return "Triangle budget for " + file
		var box: AABB = _bounds(faces)
		if not box.position.is_equal_approx(original.position) or not box.end.is_equal_approx(original.end):
			return "%s moved from %s to %s" % [file, original, box]
	return ""


func _backed(root: Node3D, at: Vector3, direction: Vector3, part: String) -> bool:
	var surface := TriangleMesh.new()
	var faces: PackedVector3Array = _faces(root, part)
	if faces.is_empty():
		return false
	surface.create_from_faces(faces)
	return not surface.intersect_segment(at, at + direction * 0.045).is_empty()


func test_pump_readout_dial_and_hose() -> String:
	var station := FarmFuelStation.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(station)
	var pump := station.get_node("FarmFuelPump") as Node3D
	var readout := pump.get_node("MeterReadout") as Label3D
	var why: String = ""
	if not _backed(pump, readout.position, Vector3.FORWARD, "meter"):
		why = "Fuel digits off the window."
	elif not _backed(pump, Vector3(0, 0.928, 0.27), Vector3.FORWARD, "dial"):
		why = "Pump dial off its face."
	else:
		var hose: AABB = _bounds(_faces(pump, "hose"))
		for point: Vector3 in [Vector3(0.235, 0.95, -0.13), Vector3(0.275, 0.6, 0.13), Vector3(0.275, 0.21, 0)]:
			if not hose.grow(0.005).has_point(point):
				why = "Hose misses the coupling, nozzle or loop at %s." % point
	station.free()
	return why


func test_bram_labels_have_backing() -> String:
	var yard := BuyingMeter.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(yard)
	var why: String = ""
	for path: String in ["Bench/Plaque", "Bay/Meter/Name", "Bay/Meter/Big", "Bay/Meter/Small"]:
		var label := yard.get_node(path) as Label3D
		if not _backed(label.get_parent(), label.position, Vector3.BACK, "*"):
			why = "No backing for " + path
	yard.free()
	return why


# Find the actual cut ring in farm coordinates. A reversed dive still has the
# same footprint, but no flange on the expected side.
func _rim(site: Node3D, piece: String, joint: Vector3, axis: Vector3, part: String) -> String:
	var root := site.find_child(piece, true, false) as Node3D
	var mesh := root as MeshInstance3D
	var faces: PackedVector3Array = mesh.mesh.get_faces() if mesh else _faces(root, part)
	var ring := PackedVector3Array()
	for v: Vector3 in root.global_transform * faces:
		var offset: Vector3 = v - joint
		if absf(offset.dot(axis)) < 0.01 and offset.length() < 0.21:
			ring.append(v)
	if ring.size() < 16:
		return "%s has no %s ring at %s." % [piece, part, joint]
	var box: AABB = _bounds(ring)
	if box.get_center().distance_to(joint) > 0.012 or box.size.length() < 0.4:
		return "%s misses %s with ring %s." % [piece, joint, box]
	return ""


func test_every_pipe_joint_in_place() -> String:
	var site := RiverPumpSite.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(site)
	var why: String = ""
	for pair: Array in [
		["PipeWestDive", "PumpHouse", -40, 12], ["PumpHouse", "PipeMid", -36, 12],
		["PipeMid", "PipeGapWestDive", -34, 12], ["PipeGapEastDive", "FlowMeter", -29, 12],
		["FlowMeter", "PipeEast", -28, 12], ["PipeEast", "Outfall", -26, 12],
		["PlantFeedDive", "PlantFilter", -30.9, 9.45], ["PlantFilter", "PlantCleanPipe0", -29.9, 9.3],
		["PlantCleanPipe0", "PlantCleanPipe1", -27.9, 9.3], ["PlantCleanPipe1", "TankCoupling", -25.9, 9.3],
		["TankCoupling", "PlantCleanTank", -25.8, 9.3]]:
		for piece: String in pair.slice(0, 2):
			why = _rim(site, piece, Vector3(pair[2], 0.25, pair[3]), Vector3.RIGHT, "main" if piece == "PumpHouse" else "socket")
			if why != "":
				site.free()
				return why
	for leg: Array in [["PipeGapWestDive", -32, 12, -33.3, 12], ["PipeGapEastDive", -31, 12, -29.7, 12],
			["PlantFeedDive", -31.5, 11.25, -31.6, 9.45]]:
		for end: int in 2:
			var joint := Vector3(leg[1 + 2 * end], 0, leg[2 + 2 * end])
			var normal: Vector3 = Vector3.UP if end else (Vector3.FORWARD if leg[0] == "PlantFeedDive" else Vector3.RIGHT)
			for piece: String in ["BuriedFeed", leg[0] if end else "PlantFeedTee"]:
				why = _rim(site, piece, joint, normal, "pipe" if end else "socket")
				if why != "":
					site.free()
					return why
	site.free()
	return ""


func test_live_instruments_and_water() -> String:
	var site := RiverPumpSite.build()
	(Engine.get_main_loop() as SceneTree).root.add_child(site)
	var why: String = ""
	for pair: Array in [["MeterDigits", "window"], ["MeterUnit", "window"], ["ScreenLines", "screen"],
			["ScreenStatus", "screen"], ["MaWindow", "test"], ["LevelBar", "level"]]:
		var label := site.find_child(pair[0], true, false) as Node3D
		if not _backed(label.get_parent(), label.position, Vector3.BACK, pair[1]):
			why = "Off its window: " + pair[0]
	var filter := site.find_child("PlantFilter", true, false) as Node3D
	if not _backed(filter, site._filter_needle.position, Vector3.BACK, "dial"):
		why = "Filter dial moved."
	var hose := site.find_child("PlantWasteHose", true, false) as MeshInstance3D
	for s: int in [-1, 1]:
		var tip: Vector3 = hose.to_global(Vector3.UP * s * hose.mesh.get_aabb().size.y / 2)
		var mount := filter if s == 1 else site.find_child("PlantWasteDrum", true, false) as Node3D
		var side: Vector3 = Vector3.RIGHT * s
		if not _backed(mount, mount.to_local(tip) - side * 0.01, side, "drain" if s == 1 else "stub"):
			why = "Waste hose misses " + mount.name
	var spout := site.get_node("Spout") as Node3D
	var lip: AABB = _bounds(spout.global_transform * _faces(spout, "lip"))
	var tank := site.get_node("WeighTank") as Node3D
	if lip.get_center().distance_to(tank.global_position + Vector3.UP * 1.425) > 0.01:
		why = "Spout misses the open tank."
	var outfall := site.get_node("Outfall") as Node3D
	if not _backed(outfall, RiverPumpSite.OUTFALL_MOUTH - Vector3.UP * 0.01, Vector3.UP, "lip"):
		why = "Stream misses the mouth."
	site.free()
	return why


func test_wheel_steam_and_fish_rest() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var site := RiverPumpSite.build()
	tree.root.add_child(site)
	site.refresh({"on": true, "flowing": "relief"})
	var fish := RiverLeaper.new()
	tree.root.add_child(fish)
	fish._leap_s = 0.25
	var paused: bool = tree.paused
	var reduced: bool = GameSettings.reduced_effects()
	tree.paused = true
	var held: bool = not site.can_process() and not fish.can_process()
	tree.paused = false
	GameSettings.set_reduced_effects(true)
	var start: Basis = site._wheel.basis
	site._process(0.15)
	fish._process(0.15)
	held = held and fish._leap_s == 0.25 and site._wheel.basis == start and site._steam_age == 0.0
	GameSettings.set_reduced_effects(reduced)
	tree.paused = paused
	fish.free()
	site.free()
	return "" if held else "Fish, wheel or steam kept moving."


func test_bank_multimeshes_share_their_paint() -> String:
	var a := Node3D.new()
	var b := Node3D.new()
	RiverLook.add_plants(a)
	RiverLook.add_plants(b)
	var why: String = ""
	for file: String in RiverLook.PLANTS:
		var path := NodePath(file.to_pascal_case())
		var first := a.get_node(path) as MultiMeshInstance3D
		var second := b.get_node(path) as MultiMeshInstance3D
		var mesh: Mesh = first.multimesh.mesh
		if not mesh.resource_path.begins_with(CUTE + file + ".glb::") or first.multimesh.instance_count < 10:
			why = "Missing clumps of " + file
		for i: int in mesh.get_surface_count():
			if not mesh.surface_get_material(i) or mesh.surface_get_material(i) != second.multimesh.mesh.surface_get_material(i):
				why = "Unshared paint for " + file
	a.free()
	b.free()
	return why


func test_claim_words_clear_from_the_camera() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var camera := IsoCamera.new()
	var patch := ClaimPatch.build()
	var lines := ClaimLines.new()
	tree.root.add_child(camera)
	tree.root.add_child(patch)
	tree.root.add_child(lines)
	var why: String = ""
	for label: Label3D in [patch.get_node("PatchSign/SignText"), lines._plate]:
		var board := label.get_parent() as Node3D
		var back: Vector3 = board.global_basis.inverse() * camera.global_basis.z
		var surface := TriangleMesh.new()
		surface.create_from_faces(_faces(board))
		var size: Vector2 = ThemeDB.fallback_font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER,
				-1, label.font_size) * label.pixel_size
		if label.text.is_empty() or label.basis.z.dot(back) < 0.75:
			why = "Missing or turned lettering on " + board.name
		for x: float in [-0.5, 0, 0.5]:
			for y: float in [-0.5, 0, 0.5]:
				var at: Vector3 = label.transform * Vector3(x * size.x, y * size.y, 0)
				if not surface.intersect_ray(at, back).is_empty() or surface.intersect_segment(at, at + Vector3.BACK * 0.045).is_empty():
					why = "%s covered or off the board at %s." % [label.name, at]
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	lines._pop()
	if lines._stake.scale != Vector3.ONE:
		why = "Stake bounced with effects reduced."
	GameSettings.set_reduced_effects(reduced)
	lines.free()
	patch.free()
	camera.free()
	return why
