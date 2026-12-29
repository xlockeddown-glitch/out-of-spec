extends RefCounted
## Both rooms as built for a visit, including hidden lunch and birthday meshes.

const Rooms := preload("res://tests/test_cupboard_lockers_look.gd")
const CUPBOARD: Dictionary[String, String] = {"cupboard_lines": "WashingLines"}
const SHIFT: Dictionary[String, String] = {
	"shift_cards_26_14": "Cards", "shift_arch": "Tunnel", "shift_board": "DutyBoard",
	"shift_shelf": "ShiftShelf", "shift_tea": "TeaBoard", "shift_lunch": "Tin",
	"shift_handle": "Handle", "birthday_flags": "Bunting", "birthday_gifts": "Presents",
	"birthday_face": "Clock", "hour0": "Hand", "hour1": "Hand",
}
var rooms := Rooms.new()


func test_drying_lines_and_vault() -> String:
	return await rooms._check(AiringCupboard.ID, _visit)


func test_shift_and_birthday() -> String:
	return await rooms._check(BShift.ID, _visit)


func _visit(scene: WalkAreaScene) -> String:
	var cupboard: bool = scene.area.id == AiringCupboard.ID
	var room := scene._root.find_child("AiringCupboard" if cupboard else "BShiftRoom", true, false) as Node3D
	if not room:
		return "Missing room in " + scene.area.id
	if room.find_children("*", "Light3D", true, false).size() != (1 if cupboard else 3):
		return "The room lights changed."
	# Two ledges, the bench and the pea trough. B Shift has no solid furniture.
	if room.find_children("*", "CollisionShape3D", true, false).size() != (4 if cupboard else 0):
		return "The room solids changed."
	var boxes: Array[AABB] = _clicks(scene)
	if boxes.size() != (8 if cupboard else 12):
		return "Missing or extra click boxes in " + scene.area.id
	_other_positions(scene.area, boxes)
	var names: Dictionary[String, String] = CUPBOARD if cupboard else SHIFT
	var parts: Array[MeshInstance3D] = _art(room, names)
	var triangles: int = 0
	for key: String in names:
		var mesh: ArrayMesh = RoundKit._made.get(key)
		if not mesh or not room.find_child(names[key], true, false):
			return "Missing " + names[key]
		var copies: int = 0
		for part: MeshInstance3D in parts:
			if part.mesh == mesh:
				copies += 1
		if copies != (2 if key in ["birthday_face", "hour0", "hour1"] else 1):
			return "Wrong number of copies of " + key
	for part: MeshInstance3D in parts:
		if part.get_child_count() != 0:
			return "Unexpected child of " + str(part.name)
		var problem: String = _geometry(scene, part, boxes)
		if problem != "":
			return problem
		@warning_ignore("integer_division")
		triangles += part.mesh.get_faces().size() / 3
	print("%s new art has %d triangles." % [scene.area.id, triangles])
	if triangles >= 40000:
		return "Too many triangles in " + scene.area.id
	return _repeat(scene.area.id, names, parts)


func _art(root: Node3D, names: Dictionary[String, String]) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	var meshes: Array[Mesh] = []
	for key: String in names:
		if RoundKit._made.has(key):
			meshes.append(RoundKit._made[key])
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.mesh in meshes:
			parts.append(part)
	return parts


## Check reuse, then force a fresh draw of just these meshes to catch an unseeded roll.
func _repeat(id: String, names: Dictionary[String, String], parts: Array[MeshInstance3D]) -> String:
	var saved: Dictionary = RoundKit._made.duplicate()
	var same: bool = true
	for cold: bool in [false, true]:
		if cold:
			for key: String in names:
				RoundKit._made.erase(key)
		var other: WalkAreaScene = rooms.yard._scene(id)
		var again: Array[MeshInstance3D] = _art(other._root, names)
		same = same and again.size() == parts.size()
		for i: int in mini(parts.size(), again.size()):
			var mesh: Mesh = parts[i].mesh
			var copy: Mesh = again[i].mesh
			same = same and parts[i].global_transform == again[i].global_transform
			same = same and (mesh != copy if cold else mesh == copy)
			same = same and mesh.get_surface_count() == copy.get_surface_count()
			if cold and same:
				for surface: int in mesh.get_surface_count():
					same = same and mesh.surface_get_arrays(surface) == copy.surface_get_arrays(surface)
		other.free()
	RoundKit._made.assign(saved)
	return "" if same else "Different second visit or lost mesh sharing in " + id


func _clicks(scene: WalkAreaScene) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for shape: CollisionShape3D in scene._root.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is Clickable:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			boxes.append(shape.global_transform * AABB(-size * 0.5, size))
	return boxes


func _other_positions(area: WalkArea, boxes: Array[AABB]) -> void:
	if area.id == AiringCupboard.ID:
		# Allow the offset of either foot in laundry() at any of the six hiding spots.
		for cell: Vector2i in AiringCupboard.SLOTS:
			boxes.append(AABB(area.cell_to_world(cell) - Vector3(1, 0.1, 1), Vector3(2, 0.6, 2)))
		return
	var size := Vector3(1.6, 2, 1.6)
	for who: String in SticksCase.PEOPLE:
		for at: Vector3 in [BShiftRoom.PARTY[who], area.cell_to_world(BShift.CELLS[who])]:
			boxes.append(AABB(at + Vector3.UP - size * 0.5, size))
	var quiet: Vector3 = area.cell_to_world(BShift.CELLS.book) + Vector3(1.12, 1, -0.38)
	boxes.append(AABB(quiet - size * 0.5, size))


func _geometry(scene: WalkAreaScene, part: MeshInstance3D, boxes: Array[AABB]) -> String:
	var mesh: Mesh = part.mesh
	var label: String = str(part.name)
	# The lamp in the tunnel is the only second material.
	if mesh.get_surface_count() != (2 if label == "Tunnel" else 1):
		return "Missing or split material on " + label
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if points.is_empty() or points.size() != normals.size():
			return "Missing points or normals on " + label
		for i: int in points.size():
			if not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
				return "Bad normal on " + label
			var at: Vector3 = part.to_global(points[i])
			if not at.is_finite() or not _fits(scene.area, at, label):
				return "%s crosses a wall or walking space at %s." % [label, at]
	var faces: PackedVector3Array = mesh.get_faces()
	if faces.is_empty():
		return "Empty " + label
	var closed: String = rooms._closed(part)
	if closed != "":
		return closed
	# Bounds per triangle also catch a wide face spanning a click with all corners outside.
	var nearby: Array[AABB] = []
	var whole: AABB = part.global_transform * mesh.get_aabb()
	var shell: TriangleMesh = mesh.generate_triangle_mesh()
	for box: AABB in boxes:
		if whole.intersects(box):
			nearby.append(box)
		var start: Vector3 = part.to_local(box.get_center())
		var eye: Vector3 = part.global_basis.inverse() * scene.camera.global_basis.z
		if not shell.intersect_ray(start, eye).is_empty():
			return "%s covers a click at %s." % [label, box.get_center()]
	if not nearby.is_empty():
		for i: int in range(0, faces.size(), 3):
			var bounds := AABB(part.to_global(faces[i]), Vector3.ZERO)
			bounds = bounds.expand(part.to_global(faces[i + 1])).expand(part.to_global(faces[i + 2]))
			for box: AABB in nearby:
				if bounds.grow(0.003).intersects(box):
					return "%s touches a click at %s." % [label, box.get_center()]
	return ""


func _fits(area: WalkArea, at: Vector3, label: String) -> bool:
	if at.y < 0:
		return false
	if area.id == AiringCupboard.ID:
		# Within the cut rock. Below the headroom of a click only wall cells may carry art.
		return absf(at.x) <= 17 and absf(at.z) <= 12 and (at.y > 2 or area.is_solid(area.world_to_cell(at)))
	if absf(at.x) > 9.0001 or absf(at.z) > 4.0001:
		return false
	if label in ["Tin", "Handle", "Presents"]:
		var table: Vector3 = area.cell_to_world(BShift.CELLS.juniper) + Vector3(1.6, 0.565, 1)
		return at.y >= table.y - 0.003 and Vector2(at.x - table.x, at.z - table.z).length() <= 0.5
	if label == "TeaBoard":
		return at.y >= 1.87 and at.x <= -8.77
	if label == "Tunnel":
		# The old shoes of the arch reach 0.23 m in from the wall.
		return absf(at.x - BShiftRoom.TUNNEL_X) <= 1.201 and at.z <= (-3.77 if at.y < 0.26 else -3.67)
	return at.z <= (-3.8 if at.y < 2 else -3.12)
