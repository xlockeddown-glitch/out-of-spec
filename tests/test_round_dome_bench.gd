extends RefCounted
## Measure the imported triangles in the room, after the dome hangs its art.
const FRESH_MODELS_EACH_TEST := true
const DOME := preload("res://scenes/dome_interior.tscn")
const OLD := "res://assets/voxels/"
const CUTE := "res://assets/voxels_cute/"
const SLOTS: Dictionary[String, String] = {
	"RightBenchModel": "lab_calibration_bench",
	"DryWellModel": "dry_well_calibrator",
	"EnvChamberCartModel": "env_chamber_cart",
	"HumidityGeneratorModel": "md2p_humidity_generator",
	"RefMeterModel": "ref_meter_ls85",
	"FieldMeterCaseModel": "fm3_field_meter_case",
	"SilkSpoolModel": "silk_winding_spool",
	"MisterKitModel": "terrarium_mister_kit",
	"SentinelTank/TankModel": "sentinel_crib",
	"MugRing": "mug_ring",
	"HygrometerModel": "chilled_mirror_hygrometer",
}


func _mount(node: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.add_child(node)


func _faces(home: Node3D) -> PackedVector3Array:
	# Tags and inspection helpers belong to the slot, outside the imported drawing.
	if home is ModelSlot:
		var slot := home as ModelSlot
		home = slot.get_node("Art") as Node3D if slot.has_node("Art") else slot._model
	var faces := PackedVector3Array()
	var pieces: Array[Node] = home.find_children("*", "MeshInstance3D", true, false)
	if home is MeshInstance3D:
		pieces.append(home)
	for node: Node in pieces:
		var piece := node as MeshInstance3D
		if piece.layers and piece.mesh != null:
			faces.append_array(piece.global_transform * piece.mesh.get_faces())
	return faces


func _bounds(faces: PackedVector3Array) -> AABB:
	var box := AABB(faces[0], Vector3.ZERO)
	for point: Vector3 in faces:
		box = box.expand(point)
	return box


func test_dome_uses_the_drawings_and_shares_their_materials() -> String:
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var why: String = ""
	for path: String in SLOTS:
		var slot := dome.get_node(path) as ModelSlot
		var file: String = SLOTS[path] + ".glb"
		if not slot.has_model() or slot._model.scene_file_path != CUTE + file:
			why = "Wrong file on " + path
			break
		var original := (load(OLD + file) as PackedScene).instantiate() as Node3D
		slot.add_child(original)
		original.scale = Vector3.ONE * slot.model_scale
		var was: AABB = _bounds(_faces(original))
		original.free()
		var faces: PackedVector3Array = _faces(slot)
		var limit: int = 5000 if path in ["RightBenchModel", "SentinelTank/TankModel"] else 3000
		print("  %s %d triangles" % [file, faces.size() / 3])
		if faces.is_empty() or faces.size() > limit * 3 or not was.grow(.03).encloses(_bounds(faces)):
			why = "Missing, too big or too costly at " + path
			break
		var copy := (load(CUTE + file) as PackedScene).instantiate() as Node3D
		for mesh: Node in slot._model.find_children("*", "MeshInstance3D", true, false):
			var other := copy.find_child(mesh.name, true, false) as MeshInstance3D
			var part := mesh as MeshInstance3D
			for surface: int in part.mesh.get_surface_count():
				var paint: Material = part.mesh.surface_get_material(surface)
				if paint == null or other.mesh.surface_get_material(surface) != paint:
					why = "Private paint on " + file
		copy.free()
	dome.free()
	return why


func _surface(home: Node3D) -> TriangleMesh:
	var surface := TriangleMesh.new()
	surface.create_from_faces(_faces(home))
	return surface


func _height(surface: TriangleMesh, at: Vector3) -> float:
	var hit: Dictionary = surface.intersect_ray(at + Vector3.UP * 2, Vector3.DOWN)
	return -INF if hit.is_empty() else (hit.position as Vector3).y


func _rests(surface: TriangleMesh, item: Node3D) -> String:
	var faces: PackedVector3Array = _faces(item)
	if faces.is_empty():
		return "No feet on " + str(item.name)
	var box: AABB = _bounds(faces)
	var gap: float = box.position.y - _height(surface, box.get_center())
	# A centered foot can still have a corner buried in the backsplash.
	for point: Vector3 in faces:
		if point.y < box.position.y + .001 and _height(surface, point) > point.y + .009:
			return "%s catches on the rail at %s." % [item.name, point]
	return "" if absf(gap) < .01 else "%s misses its top by %.4f m." % [item.name, gap]


func _top(surface: TriangleMesh, at: Vector3) -> String:
	for x: float in [-.8, 0.0, .8]:
		for z: float in [-.5, 0.0, .5]:
			var y: float = _height(surface, at + Vector3(x, 0, z)) - at.y
			if absf(y - .9) > .0001:
				return "The working surface at %s, %s is %.5f m high." % [x, z, y]
	return ""


func test_dome_bench_top_and_every_foot() -> String:
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var bench := dome.get_node("RightBenchModel") as Node3D
	var surface: TriangleMesh = _surface(bench)
	var why: String = _top(surface, bench.global_position)
	# Each drawer label is proud of its backing by just under half a centimeter.
	for x: float in [-.4, .4]:
		var hit: Dictionary = surface.intersect_ray(bench.global_position + Vector3(x, .534, 1), Vector3.FORWARD)
		if why == "" and (hit.is_empty() or absf(hit.position.z - .647) > .001):
			why = "A drawer lost its label."
	for path: String in ["CalStation/StationModel", "CalStation/FabricationBench", "CalStation/HydroponicTrays",
			"DryWellModel", "HygrometerModel", "FieldMeterCaseModel"]:
		if why == "":
			why = _rests(surface, dome.get_node(path) as Node3D)
	if why == "":
		why = _rests(_surface(dome.get_node("EnvChamberCartModel")), dome.get_node("RefMeterModel"))
	dome.free()
	return why


func test_maybe_bench_meter_and_tea() -> String:
	var area: String = WalkAreaScene.area_id
	var state: Dictionary = GameState.maybe_state
	GameState.maybe_state = MaybeCase.clean()
	WalkAreaScene.area_id = MaybeShed.ID
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	_mount(scene)
	var room := scene.find_child("MaybeRoom", true, false) as MaybeRoom
	var bench := room._kettle.get_parent() as Node3D
	var table := bench.get_child(0) as Node3D
	var surface: TriangleMesh = _surface(table)
	var why: String = _top(surface, bench.global_position)
	if table.scene_file_path != CUTE + "lab_calibration_bench.glb":
		why = "Old bench in The Maybe."
	for item: Node3D in [room._kettle, room._towel, bench.get_child(-1)]:
		if why == "":
			why = _rests(surface, item)
	var posts: int = 0
	for node: Node in room.get_children():
		if node is MeshInstance3D and (node as MeshInstance3D).get_aabb().size.is_equal_approx(Vector3(.1, .3, .1)):
			if absf((node as Node3D).position.distance_to(bench.position + Vector3(0, 1.05, -.38)) - .43) < .001:
				posts += 1
				if why == "":
					why = _rests(surface, node)
	if posts != 2:
		why = "Missing dial stands."
	scene.free()
	WalkAreaScene.area_id = area
	GameState.maybe_state = state
	return why


func test_open_well_mirror_displays_and_gauges() -> String:
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var well := dome.get_node("DryWellModel") as Node3D
	var shell: TriangleMesh = _surface(well)
	var why: String = ""
	for x: float in [-.02, 0.0, .02]:
		var bottom: float = _height(shell, well.to_global(Vector3(x, 0, 0))) - well.global_position.y
		if bottom < .25 or bottom > .27 or _height(shell, well.to_global(Vector3(.04, 0, x))) < 1.24:
			why = "The probe misses its socket."
	for row: Array in [["DryWellModel", "display"], ["HygrometerModel", "mirror"], ["HygrometerModel", "display"],
			["RefMeterModel", "probe"], ["RefMeterModel", "display"], ["FieldMeterCaseModel", "meter"]]:
		var slot := dome.get_node(row[0]) as ModelSlot
		var detail := slot._model.find_child(row[1], true, false) as MeshInstance3D
		var body := slot._model.find_child("body", true, false) as MeshInstance3D
		if not detail or not detail.layers or not _bounds(_faces(body)).intersects(_bounds(_faces(detail))):
			why = "Detached " + str(row)
	if (dome.get_node("CalStation/SilkTray") as Node3D).is_visible_in_tree():
		why = "The old tray covers the hygrometer."
	var robot := dome.get_node("HumidityGeneratorModel") as Node3D
	var frame := robot.get_node("Art/Frame") as MeshInstance3D
	var panel: TriangleMesh = _surface(frame)
	for x: float in [-.128, .128]:
		var hit: Dictionary = panel.intersect_ray(robot.to_global(Vector3(x, .492, -1)), Vector3.FORWARD)
		if hit.is_empty() or robot.to_local(hit.position).z > -.29:
			why = "Missing pressure dial."
	dome.free()
	return why


func test_coffee_ring_above_mat_only_after_warning() -> String:
	var grace: bool = GameState.audit_grace_used
	var sent: bool = GameState.odalys_mug_sent
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var ring := dome.get_node("MugRing") as ModelSlot
	var surface: TriangleMesh = _surface(dome.get_node("RightBenchModel"))
	var why: String = ""
	for earned: bool in [false, true, false]:
		GameState.audit_grace_used = earned
		GameState.odalys_mug_sent = false
		dome._show_mug_ring()
		if ring._model.is_visible_in_tree() != earned:
			why = "The coffee stain ignored the audit."
	var stain: AABB = _bounds(_faces(ring))
	var top: float = _height(surface, ring.global_position)
	if stain.position.y <= top or stain.end.y >= top + .005:
		why = "Coffee ring at %.4f to %.4f m, mat at %.4f m." % [stain.position.y, stain.end.y, top]
	var transfer: Dictionary = GameState.transfer_state
	GameState.transfer_state = TransferCase.begin()
	GameState.transfer_state.stage = "resident"
	var spot := dome.get_node("TransferSpot") as TransferSpot
	spot.refresh()
	GameState.odalys_mug_sent = true
	dome._show_mug_ring()
	for mug: Node3D in [dome.get_node("OdalysMug"), dome.get_node("TransferSpot/HerMug")]:
		if why == "":
			why = _rests(surface, mug)
	GameState.transfer_state = transfer
	GameState.audit_grace_used = grace
	GameState.odalys_mug_sent = sent
	dome.free()
	return why


func test_walk_in_brings_the_same_case() -> String:
	var visitor := WonkyColony.WalkIn.new()
	_mount(visitor)
	var model := visitor.get_node("Cart").get_child(0) as Node3D
	var ok: bool = model.scene_file_path == CUTE + "fm3_field_meter_case.glb"
	var box: AABB = _bounds(_faces(model))
	visitor.free()
	return "" if ok and box.size.is_equal_approx(Vector3(.6, .3, .4)) else "Wrong visitor case at %s." % box


func test_crib_bed_dish_and_silk() -> String:
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var tank := dome.get_node("SentinelTank/TankModel") as ModelSlot
	var art := tank.get_node("Art") as MeshInstance3D
	var base: TriangleMesh = art.mesh.generate_triangle_mesh()
	var floor_y: float = TankRoom.floor_y(tank)
	var why: String = ""
	var scale: Vector3 = tank.scale.abs() * tank.model_scale
	var dish: Vector2 = SpiderDish.PLACES["sentinel_crib.glb"].dish
	var places: Array[Vector3] = [TankRoom.home(tank, "cobalt_sentinel"), TankRoom.corner(tank, .23),
		Vector3(dish.x, 0, dish.y) * scale]
	for spot: Vector2 in SpiderDish.PLACES["sentinel_crib.glb"].way:
		places.append(Vector3(spot.x, 0, spot.y) * scale)
	for point: Vector3 in places:
		if absf(_height(base, point / tank.scale.abs()) * tank.scale.y - floor_y) > .001:
			why = "The crib floor misses " + str(point)
	var glass := art.get_node("Glass") as MeshInstance3D
	var shell: AABB = glass.global_transform * glass.get_aabb()
	for strand: Transform3D in TankSilk.threads(tank):
		for end: float in [-.5, .5]:
			var tip: Vector3 = (tank.get_parent() as Node3D).to_global(strand * Vector3(0, 0, end))
			if not shell.has_point(tip):
				why = "Silk outside the crib."
	dome.free()
	return why


func test_spool_axis_and_still_tools() -> String:
	var dome: Node = DOME.instantiate()
	_mount(dome)
	var spool := dome.get_node("SilkSpoolModel/Art") as MeshInstance3D
	var why: String = ""
	var shell: TriangleMesh = spool.mesh.generate_triangle_mesh()
	for side: int in [-1, 1]:
		var hit: Dictionary = shell.intersect_ray(Vector3(side, .13, 0), Vector3.LEFT * side)
		if hit.is_empty() or absf(hit.position.x) < .07:
			why = "Winding hub off its axle."
	var paused: bool = GameClock.paused
	var reduced: bool = GameSettings.reduced_effects()
	for pause: bool in [true, false]:
		GameClock.paused = pause
		GameSettings.set_reduced_effects(not pause)
		var before: Dictionary[Node3D, Transform3D] = {}
		for path: String in SLOTS:
			for piece: MeshInstance3D in dome.get_node(path).find_children("*", "MeshInstance3D", true, false):
				if piece.layers:
					before[piece] = piece.global_transform
		await (Engine.get_main_loop() as SceneTree).process_frame
		for piece: Node3D in before:
			if piece.global_transform != before[piece]:
				why = "Moving with pause or reduced effects at " + str(piece.name)
	GameClock.paused = paused
	GameSettings.set_reduced_effects(reduced)
	dome.free()
	return why
