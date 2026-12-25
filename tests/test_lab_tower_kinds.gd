extends RefCounted
## Slice 317: the four Lab Quarter towers differ in kind, height and LED colour.


func test_four_kinds_differ_in_height_and_colour() -> String:
	var heights: Dictionary[float, bool] = {}
	var accents: Dictionary[Color, bool] = {}
	for kind: LabTowerKinds.Kind in LabTowerKinds.Kind.values():
		heights[snappedf(LabTowerKinds.height_m(kind), 0.01)] = true
		accents[LabTowerKinds.ACCENT[kind]] = true
	if heights.size() != 4 or accents.size() != 4:
		return "The four kinds share a height or an LED colour"
	var low: float = INF
	var high: float = 0.0
	for h: float in heights:
		low = minf(low, h)
		high = maxf(high, h)
	if low > 3.0 or high < 7.5:
		return "The towers run %.1f m to %.1f m, not short to very tall" % [low, high]
	var sets: Array[Dictionary] = []
	for kind: LabTowerKinds.Kind in [LabTowerKinds.Kind.RADAR, LabTowerKinds.Kind.MAST, LabTowerKinds.Kind.RELAY]:
		var v: Dictionary[Vector3i, Color] = LabTowerKinds.voxels(kind)
		var colours: Dictionary[Color, bool] = {}
		var top: int = 0
		for cell: Vector3i in v:
			colours[v[cell]] = true
			top = maxi(top, cell.y + 1)
			if cell.x < 0 or cell.z < 0 or cell.x >= LabTowerKinds.FOOT_VOXELS or cell.z >= LabTowerKinds.FOOT_VOXELS or cell.y < 0:
				return "%s has a voxel %s outside its footprint" % [LabTowerKinds.Kind.keys()[kind], cell]
		if top != LabTowerKinds.HEIGHT_VOXELS[kind]:
			return "%s is %d voxels tall, not %d" % [LabTowerKinds.Kind.keys()[kind], top, LabTowerKinds.HEIGHT_VOXELS[kind]]
		if not colours.has(LabTowerKinds.ACCENT[kind]):
			return "%s has no LED of its colour" % LabTowerKinds.Kind.keys()[kind]
		for other: Dictionary in sets:
			if other == colours:
				return "Two kinds use the same colour set"
		sets.append(colours)
		var mesh: ArrayMesh = LabTowerKinds.mesh(kind)
		var box: AABB = mesh.get_aabb()
		if absf(box.size.y - LabTowerKinds.height_m(kind)) > 0.01:
			return "%s mesh is %.2f m tall" % [LabTowerKinds.Kind.keys()[kind], box.size.y]
		var foot_m: float = LabTowerKinds.FOOT_VOXELS * LabTowerKinds.VOXEL_M
		if box.size.x > foot_m + 0.001 or box.size.z > foot_m + 0.001 or absf(box.get_center().x) > 0.01 or absf(box.get_center().z) > 0.01:
			return "%s mesh %s leaves its centred footprint" % [LabTowerKinds.Kind.keys()[kind], box]
		if mesh.get_surface_count() != 2:
			return "%s mesh needs a body and an LED surface" % LabTowerKinds.Kind.keys()[kind]
	# The built footprint is the antenna's, so every placement check stays valid.
	if not is_equal_approx(LabTowerKinds.FOOT_VOXELS * LabTowerKinds.VOXEL_M, LabQuarterDressing.ANTENNA_HALF_M * 2.0):
		return "The tower footprint no longer matches ANTENNA_HALF_M"
	return ""


func test_each_spot_gets_its_kind() -> String:
	if LabTowerKinds.BY_SPOT.size() != LabQuarterDressing.ROAD_SPOTS.size():
		return "Expected one tower kind per Lab Quarter pad"
	var seen: Dictionary[int, bool] = {}
	for i: int in LabQuarterDressing.ROAD_SPOTS.size():
		seen[LabTowerKinds.kind_for(i)] = true
	if seen.size() != 4:
		return "Two pads share a tower kind"
	if not LabQuarterDressing.all_clear():
		return "A Lab Quarter pad fails its placement checks"
	var dressing := LabQuarterDressing.new()
	var saved_dug: Dictionary[Vector2i, int] = GameState.dug
	var saved_stone: Dictionary[Vector2i, int] = GameState.stone_pieces
	GameState.dug = {}
	GameState.stone_pieces = {}
	(Engine.get_main_loop() as SceneTree).root.add_child(dressing)
	var fail: String = ""
	for i: int in LabQuarterDressing.ROAD_SPOTS.size():
		var antenna := dressing.get_node_or_null("Antenna_%d" % i) as Node3D
		if antenna == null:
			fail = "Missing antenna %d" % i
			break
		var kind: LabTowerKinds.Kind = LabTowerKinds.kind_for(i)
		var top: float = 0.0
		for mesh: Node in antenna.find_children("*", "MeshInstance3D", true, false):
			var instance := mesh as MeshInstance3D
			if instance.visibility_range_end != LandmarkDressing.RANGE_M:
				fail = "Antenna %d has the wrong visibility range" % i
			var box: AABB = (antenna.global_transform.affine_inverse() * instance.global_transform) * instance.mesh.get_aabb()
			top = maxf(top, box.end.y)
		if fail == "" and absf(top - LabTowerKinds.height_m(kind)) > 0.2:
			fail = "Antenna %d stands %.2f m, its kind %s is %.2f m" % [i, top, LabTowerKinds.Kind.keys()[kind], LabTowerKinds.height_m(kind)]
		if fail != "":
			break
	dressing.free()
	GameState.dug = saved_dug
	GameState.stone_pieces = saved_stone
	return fail


## A stand-in fills in for a missing model, so ask which one is drawn, not only how tall it is.
func test_each_kind_draws_its_model_in_place() -> String:
	const FILES: Dictionary[LabTowerKinds.Kind, String] = {
		LabTowerKinds.Kind.LATTICE: "lab_quarter_antenna",
		LabTowerKinds.Kind.RADAR: "lab_quarter_radar",
		LabTowerKinds.Kind.MAST: "lab_quarter_mast",
		LabTowerKinds.Kind.RELAY: "lab_quarter_relay",
	}
	var wanted := Transform3D(Basis.from_scale(Vector3.ONE * 0.15), Vector3.ZERO)
	for kind: LabTowerKinds.Kind in LabTowerKinds.Kind.values():
		var piece := Node3D.new()
		var tower: Node3D = LabTowerKinds.build(piece, kind)
		var fail: String = ""
		if tower == null or piece.get_child_count() != 1 or tower.get_parent() != piece:
			fail = "Kind %d did not build one tower" % kind
		elif tower.scene_file_path != "res://assets/voxels_cute/%s.glb" % FILES[kind]:
			fail = "Kind %d draws '%s', not its model" % [kind, tower.scene_file_path]
		elif not tower.transform.is_equal_approx(wanted):
			fail = "Kind %d stands at %s" % [kind, tower.transform]
		piece.free()
		if fail != "":
			return fail
	return ""
