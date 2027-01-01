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
	var saved: Dictionary = GameState.side_state[HillQuests.ID]
	GameState.side_state[HillQuests.ID] = SideCase.EMPTY.merged({"stage": "measured", "found": HillQuests.ALL_READ}, true)
	var why: String = await _check(AiringCupboard.ID)
	GameState.side_state[HillQuests.ID] = saved
	return why


func test_shift_and_birthday() -> String:
	var saved: Dictionary = GameState.side_state[DeepLockers.QUEST]
	var sticks: Dictionary = GameState.sticks_state
	GameState.side_state[DeepLockers.QUEST] = SideCase.EMPTY.merged({"stage": "gathered"}, true)
	GameState.sticks_state = preload("res://tests/test_bridge.gd").GREETED.duplicate()
	var why: String = await _check(BShift.ID)
	GameState.side_state[DeepLockers.QUEST] = saved
	GameState.sticks_state = sticks
	return why


func _check(id: String) -> String:
	return await rooms.yard._held(func() -> String:
		var scene: WalkAreaScene = rooms.yard._scene(id)
		# Let Label3D finish its bounds without a room tick refreshing the initial state.
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		await scene.get_tree().process_frame
		var why: String = _visit(scene)
		scene.free()
		return why)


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
	# In B Shift two of these are the switch and the pipe of the bird in the wall. They are closed until Juniper asks.
	if boxes.size() != (8 if cupboard else 14):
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
	var why: String = _signs(scene, room, parts, false) if cupboard else _shift_cost(scene._root)
	if why == "" and not cupboard:
		why = _shift_stages(room as BShiftRoom, parts)
	return why if why != "" else _repeat(scene.area.id, names, parts)


## Include the three modelled workers, the floor and even the hidden decorations.
func _shift_cost(root: Node3D) -> String:
	var triangles: int = 0
	var draws: int = 0
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		@warning_ignore("integer_division")
		triangles += part.mesh.get_faces().size() / 3
		draws += part.mesh.get_surface_count()
	for many: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
		@warning_ignore("integer_division")
		triangles += many.multimesh.mesh.get_faces().size() / 3 * many.multimesh.instance_count
		draws += many.multimesh.mesh.get_surface_count()
	print("B Shift has %d triangles and %d draws." % [triangles, draws])
	return "B Shift exceeds its mesh budget." if triangles > 190000 or draws > 128 else ""


func _shift_stages(room: BShiftRoom, parts: Array[MeshInstance3D]) -> String:
	# Check the late arrival and each guest update before calling _refresh ourselves.
	var why: String = _shift_view(room, parts, "gathered", "who")
	if why != "":
		return why
	var before: Dictionary = {"sticks_state": GameState.sticks_state.duplicate()}
	GameState.sticks_state.said = "lunch"
	FarmSync._show_changes(GameState, before, false)
	why = _shift_view(room, parts, "gathered", "lunch")
	if why != "":
		return why
	before = {"side_state": GameState.side_state.duplicate(true)}
	GameState.side_state[DeepLockers.QUEST].stage = "party"
	FarmSync._show_changes(GameState, before, false)
	why = _shift_view(room, parts, "party", "lunch")
	if why != "":
		return why
	for stage: String in ["", "asked", "party", "rung"]:
		GameState.side_state[DeepLockers.QUEST].stage = stage
		for said: String in ["", "lunch"]:
			GameState.sticks_state.said = said
			room._refresh()
			why = _shift_view(room, parts, stage, said)
			if why != "":
				return why
	return ""


func _shift_view(room: BShiftRoom, parts: Array[MeshInstance3D], stage: String, said: String) -> String:
	var birthday: bool = stage in ["party", "rung"]
	for part: MeshInstance3D in parts:
		var shown: bool = true
		match RoundKit._made.find_key(part.mesh):
			"birthday_flags": shown = stage != ""
			"shift_lunch", "shift_handle": shown = said == "lunch" and not birthday
			"birthday_gifts", "birthday_face", "hour0", "hour1": shown = birthday
		if part.is_visible_in_tree() != shown:
			return "Wrong visibility for %s at '%s' with '%s'." % [part.name, stage, said]
	return _signs(room._scene, room, parts, birthday)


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


## Consume one entry per visible sign, including both boots signs and both Satos.
func _signs(scene: WalkAreaScene, room: Node3D, parts: Array[MeshInstance3D], birthday: bool) -> String:
	var expected: Array[String] = []
	if scene.area.id == AiringCupboard.ID:
		expected.append(HillQuests.line("plate"))
	else:
		expected.assign(DataManager.get_value(SticksCase.TABLE, "locker_names", []))
		if expected.size() != 14:
			return "Missing locker names."
		for key: String in ["wall", "wall_small", "juniper", "relief", "urn", "boots", "boots"]:
			expected.append(SticksCase.line("sign_" + key))
		# The numbers on the pipe of the bird in the wall. The pipe is always there.
		for place: int in BirdWallQuest.PLACES:
			expected.append(str(place + 1))
		if birthday:
			expected.append(DeepLockers.line("shift"))
			expected.append(DeepLockers.line("birthdays"))
	for sign: Label3D in room.find_children("*", "Label3D", true, false):
		if sign.get_parent() is NpcFigure or not sign.is_visible_in_tree():
			continue
		if sign.text.is_empty() or sign.text not in expected:
			return "Unexpected sign '%s'." % sign.text
		expected.erase(sign.text)
		var bounds: AABB = sign.get_aabb()
		if bounds.size.x <= 0 or bounds.size.y <= 0:
			return "Empty lettering on " + sign.text
		for part: MeshInstance3D in parts:
			if not part.is_visible_in_tree():
				continue
			var shell: TriangleMesh = part.mesh.generate_triangle_mesh()
			var eye: Vector3 = part.global_basis.inverse() * scene.camera.global_basis.z
			var local: Transform3D = part.global_transform.affine_inverse() * sign.global_transform
			var steps: int = 2 * sign.text.length()
			for column: int in steps + 1:
				var x: float = float(column) / steps
				for y: float in [0.0, 0.5, 1.0]:
					var start: Vector3 = local * (bounds.position + bounds.size * Vector3(x, y, 0))
					if not shell.intersect_ray(start, eye).is_empty():
						return "'%s' covered by %s at %s." % [sign.text, part.name, start]
	return "" if expected.is_empty() else "Missing or hidden signs " + str(expected)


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
	var shell: TriangleMesh = mesh.generate_triangle_mesh()
	if label == "WashingLines":
		var why: String = _cupboard_fittings(scene.area, part, shell)
		if why != "":
			return why
	if label == "Tunnel":
		# The tile tops in BShiftProps.shell stand 14 mm above the collider.
		var floor_at := Vector3(BShiftRoom.TUNNEL_X, 0.014, BShiftRoom.BACK_Z)
		for side: int in [-1, 1]:
			for foot: Vector2 in [Vector2(1.04, 0.119), Vector2(0.79, 0.126), Vector2(0.54, 0.089)]:
				if not _seated(part, shell, floor_at + Vector3(side * foot.x, 0, foot.y)):
					return "Floating tunnel foot at %s." % foot
	var eye: Vector3 = part.global_basis.inverse() * scene.camera.global_basis.z
	# Bounds per triangle also catch a wide face spanning a click with all corners outside.
	var nearby: Array[AABB] = []
	var whole: AABB = part.global_transform * mesh.get_aabb()
	for box: AABB in boxes:
		if whole.intersects(box):
			nearby.append(box)
		var start: Vector3 = part.to_local(box.get_center())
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


## Probe the underside just off the cap's center, clear of its shared vertex.
func _seated(part: MeshInstance3D, shell: TriangleMesh, floor_at: Vector3) -> bool:
	var start: Vector3 = part.to_local(floor_at + Vector3(0.007, -0.1, 0.003))
	var hit: Dictionary = shell.intersect_ray(start, part.global_basis.inverse() * Vector3.UP)
	return not hit.is_empty() and part.to_global(hit.position).y <= floor_at.y + 0.001


func _cupboard_fittings(area: WalkArea, part: MeshInstance3D, shell: TriangleMesh) -> String:
	for line: int in 3:
		for end: int in [0, 1]:
			var post: Vector3 = AiringCupboardProps._cord(line, end)
			if not _seated(part, shell, Vector3(post.x, 0, post.z)):
				return "Floating post on line %d at end %d." % [line, end]
	var gap: Vector3 = area.cell_to_world(AiringCupboard.CELLS.breathing_gap)
	for i: int in HillQuests.GAPS:
		var x: float = (i - 2) * 0.92
		if shell.intersect_ray(gap + Vector3(x, 2, -0.59), Vector3.UP).is_empty():
			return "Missing plate rail above gap %d." % i
		for side: int in [-1, 1]:
			var column: float = x + side * 0.3
			# Only the two outside columns carry pins. No fitting gives away the answer.
			var has_pin: bool = not shell.intersect_ray(gap + Vector3(column, 2, -0.9), Vector3.UP).is_empty()
			if has_pin != (absf(column) > 2):
				return "Unexpected plate support layout at gap %d." % i
			# Test the front of each base where the rock slopes down to the path.
			if not _seated(part, shell, gap + Vector3(column, 0, -1.1)):
				return "Floating limestone beside gap %d." % i
	var shelf: Vector3 = area.cell_to_world(AiringCupboard.CELLS.pea_wall) + Vector3(0, 2.45, -0.87)
	for i: int in 2:
		var spool: Vector3 = shelf + Vector3(-1.57 + i * 0.51, 0.089, 0.088)
		for j: int in 3:
			var front: Vector3 = spool + Vector3(0, 0.159 + j * 0.077, 0.3)
			var hit: Dictionary = shell.intersect_ray(front, Vector3.FORWARD)
			if hit.is_empty() or hit.position.z < spool.z + 0.18:
				return "Wrap %d sinks into bobbin %d." % [j, i]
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
		var table: Vector3 = area.cell_to_world(BShift.CELLS.juniper) + Vector3(1.6, 0.565, 0.62)
		return at.y >= table.y - 0.003 and Vector2(at.x - table.x, at.z - table.z).length() <= 0.5
	if label == "TeaBoard":
		return at.y >= 1.87 and at.x <= -8.77
	if label == "Tunnel":
		# The old shoes of the arch reach 0.23 m in from the wall.
		return absf(at.x - BShiftRoom.TUNNEL_X) <= 1.201 and at.z <= (-3.77 if at.y < 0.26 else -3.67)
	return at.z <= (-3.8 if at.y < 2 else -3.12)
