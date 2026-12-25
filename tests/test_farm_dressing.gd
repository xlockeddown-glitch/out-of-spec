extends RefCounted
## Slice 661: the farm's own places as the real scene builds them. Each place shows its rounded shape and
## not the box it was made from, once, at its exact spot. Every number here is written out on purpose.

const FARM := "res://scenes/main_farm.tscn"
const MOUTH := "res://assets/voxels_cute/tunnel_mouth.glb"


func _on_farm(check: Callable) -> String:
	var held := SaveGame.snapshot()
	var farm := (load(FARM) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	var problem: String = check.call(farm, farm.get_node("WorldView/WorldViewport/World"))
	farm.free()
	SaveGame.restore(held)
	return problem


## The one visible shape of `parent` at `at`: "" when it is there once, is no box, and has this size.
func _shape(parent: Node3D, what: String, at: Vector3, size: Vector3, trims: int, turn := Vector3.ZERO) -> String:
	var found: Array[MeshInstance3D] = []
	for child: Node in parent.get_children():
		if child is MeshInstance3D and child.visible and (child as MeshInstance3D).position.is_equal_approx(at):
			found.append(child)
	if found.size() != 1:
		return "%s: %d shapes at %s, not 1" % [what, found.size(), at]
	var piece := found[0]
	if piece.mesh == null or piece.mesh is BoxMesh:
		return "%s is still the plain box" % what
	if not piece.mesh.get_aabb().size.is_equal_approx(size):
		return "%s is %s, not %s" % [what, piece.mesh.get_aabb().size, size]
	if not piece.rotation_degrees.is_equal_approx(turn) or not piece.scale.is_equal_approx(Vector3.ONE):
		return "%s turned or stretched: %s" % [what, piece.transform]
	if piece.get_child_count() != trims:
		return "%s has %d trims, not %d" % [what, piece.get_child_count(), trims]
	return ""


## No box may show anywhere below `place`.
func _no_boxes(place: Node3D) -> String:
	for piece: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
		if piece.is_visible_in_tree() and (piece.mesh == null or piece.mesh is BoxMesh):
			return "%s shows a plain box at %s" % [place.name, piece.global_position - place.global_position]
	return ""


func _first(problems: Array[String]) -> String:
	for problem: String in problems:
		if problem != "":
			return problem
	return ""


func test_mine_gate() -> String:
	return _on_farm(func(farm: Node, world: Node3D) -> String:
		var gate := world.get_node("MineGate") as Node3D
		var leaves := gate.get_node("Leaves") as Node3D
		if gate.position != Vector3(12, 0, -34) or leaves.position != Vector3.ZERO:
			return "The mine gate moved to %s" % gate.position
		var was_open: bool = GameState.mine_gate_open
		GameState.mine_gate_open = false
		farm.call("_refresh_mine_gate")
		var found: Array[String] = [
			_shape(gate, "Left post", Vector3(-2.2, 1.6, 0), Vector3(0.4428, 3.2, 0.4428), 4),
			_shape(gate, "Right post", Vector3(2.2, 1.6, 0), Vector3(0.4428, 3.2, 0.4428), 4),
			_shape(gate, "Beam", Vector3(0, 3.3, 0), Vector3(5.2, 0.45, 0.45), 7),
			_shape(leaves, "Left leaf", Vector3(-1, 1.4, 0), Vector3(1.9, 2.8, 0.18), 14),
			_shape(leaves, "Right leaf", Vector3(1, 1.4, 0), Vector3(1.9, 2.8, 0.18), 14),
			"" if leaves.get_child_count() == 10 else "The leaves hold %d shapes, not two leaves and a lock of 8" % leaves.get_child_count(),
			"" if leaves.visible else "The shut gate must show its leaves",
			_no_boxes(gate),
		]
		GameState.mine_gate_open = true
		farm.call("_refresh_mine_gate")
		if leaves.visible or not gate.visible:
			found.append("The open gate must hide its leaves and lock, and nothing else")
		GameState.mine_gate_open = was_open
		return _first(found))


func test_ice_ramp() -> String:
	return _on_farm(func(_farm: Node, world: Node3D) -> String:
		var ramp := world.get_node("IceRamp") as Node3D
		var wall := ramp.get_node("IceWall") as Node3D
		# The ramp is lifted onto the bank it leads into.
		if ramp.position.distance_to(Vector3(-12, 0.959, -76)) > 0.01 or wall.position != Vector3(0, 0, -1):
			return "The ice ramp moved to %s" % ramp.position
		return _first([
			_shape(ramp, "Left ice post", Vector3(-2.4, 1.5, 0), Vector3(0.328, 3.0, 0.328), 6),
			_shape(ramp, "Right ice post", Vector3(2.4, 1.5, 0), Vector3(0.328, 3.0, 0.328), 6),
			_shape(ramp, "Slab", Vector3(0, 0.3, 1.2), Vector3(4, 0.3, 3), 0, Vector3(12, 0, 0)),
			_shape(wall, "Ice band 0", Vector3(0, 0.24, 0), Vector3(5, 0.48, 1.6), 0),
			_shape(wall, "Ice band 1", Vector3(0.06, 0.72, 0), Vector3(4.88, 0.48, 1.48), 1),
			_shape(wall, "Ice band 2", Vector3(0, 1.2, 0), Vector3(5, 0.48, 1.6), 1),
			_shape(wall, "Ice band 3", Vector3(0.06, 1.68, 0), Vector3(4.88, 0.48, 1.48), 1),
			_shape(wall, "Ice band 4", Vector3(0, 2.16, 0), Vector3(5, 0.48, 1.6), 2),
			"" if wall.get_child_count() == 26 else "The ice wall holds %d shapes, not 26" % wall.get_child_count(),
			_shape(wall, "Shelf", Vector3(0, 1.16, 2.05), Vector3(3.48, 0.39, 2.45), 1, Vector3(3, 0, 0)),
			_no_boxes(ramp),
		] as Array[String]))


func test_notice_board() -> String:
	return _on_farm(func(_farm: Node, world: Node3D) -> String:
		var boards: Array[Node3D] = []
		for child: Node in world.get_children():
			if child is Node3D and (child as Node3D).position == Vector3(1.5, 0, 17.5) and not child is Area3D:
				boards.append(child)
		if boards.size() != 1:
			return "%d notice boards at the farm's spot" % boards.size()
		var board := boards[0]
		var hidden := 0
		for child: Node in board.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is BoxMesh:
				hidden += int(not (child as MeshInstance3D).visible)
		return _first([
			_shape(board, "Left post", Vector3(-0.82, 0.8, 0), Vector3(0.1558, 1.6, 0.1558), 4),
			_shape(board, "Right post", Vector3(0.82, 0.8, 0), Vector3(0.1558, 1.6, 0.1558), 4),
			_shape(board, "Board", Vector3(0, 1.12, 0), Vector3(1.94, 1.04, 0.18), 0),
			_shape(board, "Canopy", Vector3(0, 1.66, 0), Vector3(2.12, 0.42, 0.21), 0),
			"" if hidden == 12 else "%d of the 12 plain boxes are hidden" % hidden,
			"" if board.get_child_count() == 20 else "The notice board holds %d pieces, not 20" % board.get_child_count(),
			"" if board.find_children("*", "QuestBoardMarker", false, false).size() == 1 else "The board lost its quest marker",
			_no_boxes(board),
		] as Array[String]))


## The boxes stay in the scene, hidden, since they are what shows when the model is missing.
func _boxes_hidden(place: Node, count: int) -> String:
	var boxes := place.find_children("*", "CSGBox3D", false, false)
	for box: CSGBox3D in boxes:
		if box.visible:
			return "%s still shows its box %s" % [place.name, box.name]
	return "" if boxes.size() == count else "%s has %d boxes, not %d" % [place.name, boxes.size(), count]


## A pad shows one rounded shape of its own; the tools and the sign on it are models further down.
## The rim is drawn first and the last stud last.
func _pad(world: Node3D, id: String, at: Vector3, size: Vector3, points: int, rim: String, stud: String) -> String:
	var pad := world.get_node(id) as Area3D
	var shapes := pad.find_children("*", "MeshInstance3D", false, false)
	if shapes.size() != 1 or pad.position != at:
		return "%s has %d shapes, not one, at %s" % [id, shapes.size(), pad.position]
	var body := shapes[0] as MeshInstance3D
	if body.name != &"PadBody" or not body.is_visible_in_tree() or body.transform != Transform3D.IDENTITY:
		return "%s has its rounded pad out of place" % id
	if not body.mesh is ArrayMesh or body.mesh.get_surface_count() != 1:
		return "%s is not the rounded pad" % id
	if body.mesh.get_aabb().size.distance_to(size) > 0.001:
		return "%s is %s, not %s" % [id, body.mesh.get_aabb().size, size]
	var arrays: Array = body.mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if colors.size() != points:
		return "%s has %d points, not %d" % [id, colors.size(), points]
	var seen := [colors[0].to_html(false), colors[points - 1].to_html(false)]
	if seen != [rim, stud]:
		return "%s has a rim and studs of %s, not %s" % [id, seen, [rim, stud]]
	return _boxes_hidden(pad, 5)


func test_tunnel_mouth_and_pads() -> String:
	return _on_farm(func(_farm: Node, world: Node3D) -> String:
		var mouth := world.get_node("TunnelMouth") as StaticBody3D
		var models := 0
		for child: Node in mouth.get_children():
			if child.scene_file_path == MOUTH:
				models += 1
				if not (child as Node3D).visible or (child as Node3D).transform != Transform3D.IDENTITY:
					return "The tunnel mouth's model is out of place"
		if models != 1 or mouth.position != Vector3(20.5, 0, -19):
			return "The tunnel mouth has %d models, at %s" % [models, mouth.position]
		return _first([
			_boxes_hidden(mouth, 8),
			_pad(world, "FieldCalPad", Vector3(13.5, 0, 15), Vector3(4.0054, 0.144, 4.0043), 1680, "954128", "ffbd50"),
			_pad(world, "TunnelPad", Vector3(20.5, 0, -15.5), Vector3(4.0054, 0.132, 4.0043), 1576, "29595d", "ffbd50"),
		] as Array[String]))


## The shadow lies on the ground under the body: hung on the model it would lean and tip with it.
func test_tractor_shadow_and_readout() -> String:
	return _on_farm(func(_farm: Node, world: Node3D) -> String:
		var rover := world.get_node("Rover") as RoverController
		var readout := rover.get_node("CabReadout") as Node3D
		if not readout.position.is_equal_approx(Vector3(0, 1.48, 0.84)):
			return "The tractor's readout is not on the back of the cab roof: %s" % readout.position
		var shadows := rover.find_children("CuteBlobShadow", "Node3D", true, false)
		if shadows.size() != 1 or shadows[0].get_parent() != rover:
			return "The tractor needs one shadow, on its body and not on its model"
		var shadow := shadows[0] as Node3D
		if not shadow.visible or not Vector2(shadow.position.x, shadow.position.z).is_zero_approx():
			return "The tractor's shadow lies at %s" % shadow.position
		var size: Vector2 = ((shadow.get_node("Blob") as MeshInstance3D).mesh as PlaneMesh).size
		return "" if size.is_equal_approx(Vector2(2.4, 3.1)) else "The tractor's shadow is %s" % size)


## These ids stand in saves and in what one player sends another. They are names, not a look.
func test_neutral_finish_ids() -> String:
	if FinishLook.PLAIN != ({ &"tractor": "tractor_plain", &"suit": "suit_plain" } as Dictionary[StringName, String]):
		return "The neutral finishes are %s" % FinishLook.PLAIN
	if FinishLook.PLAIN_NAMES != ({ &"tractor": "Factory Orange", &"suit": "Your Own Color" } as Dictionary[StringName, String]):
		return "The neutral finishes are called %s" % FinishLook.PLAIN_NAMES
	return ""
