extends RefCounted
## Check the parts on the farm and the triangles in each visible pose.

const SIGN := AABB(Vector3(-2.65, 0, -0.3), Vector3(5.3, 2.56, 1.22))


func _make(id: String, sink: float) -> ShowpieceModel:
	var piece := ShowpieceModel.make(id)
	piece.sink_m = sink
	(Engine.get_main_loop() as SceneTree).root.add_child(piece)
	return piece


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box


func _drawn(piece: ShowpieceModel, copy: ShowpieceModel, old: AABB, problems: PackedStringArray) -> PackedVector3Array:
	var drawn := PackedVector3Array()
	for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		var other := copy.get_node_or_null(piece.get_path_to(part)) as MeshInstance3D
		var mesh := part.mesh as ArrayMesh
		if mesh == null or mesh.get_surface_count() == 0 or mesh.get_faces().is_empty():
			problems.append("Missing mesh on " + str(part.name))
			continue
		if other == null or other.mesh != mesh:
			problems.append("Copies do not share " + str(part.name))
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			if points.is_empty() or points.size() != normals.size():
				problems.append("Missing vertices or normals on " + str(part.name))
				continue
			for i: int in points.size():
				if not points[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
					problems.append("Bad vertex or normal on " + str(part.name))
					break
		if part.is_visible_in_tree():
			var at := piece.global_transform.affine_inverse() * part.global_transform
			drawn.append_array(at * mesh.get_faces())
	if drawn.is_empty() or drawn.size() > 9000 * 3:
		problems.append("%s has %d triangles." % [piece.id, drawn.size() / 3])
	if not drawn.is_empty():
		var box := _bounds(drawn)
		old.position.y -= piece.sink_m
		old.size.y += piece.sink_m
		if box.position.distance_to(old.position) > 0.03 or box.end.distance_to(old.end) > 0.03:
			problems.append("%s is at %s, expected %s." % [piece.id, box, old])
		if not is_equal_approx(box.position.y, -piece.sink_m):
			problems.append("The foot misses the ground under " + piece.id)
	return drawn


## Reserve the whole strip across the lettering. From above, a low foot can only project lower.
func _letters(label: Label3D, words: String, at: Vector3, faces: PackedVector3Array, problems: PackedStringArray) -> void:
	if label == null or label.text != words or not label.is_visible_in_tree() or not label.position.is_equal_approx(at):
		problems.append("Missing or moved lettering for " + words)
		return
	var bottom := at.y - label.pixel_size * label.font_size * 0.65
	for i: int in range(0, faces.size(), 3):
		var high := faces[i].max(faces[i + 1]).max(faces[i + 2])
		if high.z > at.z - 0.003 and high.y > bottom:
			problems.append("A face reaches in front of " + words)
			break


func _check_box(node: CollisionObject3D, size: Vector3, center: Vector3, layer: int) -> bool:
	if node == null or node.collision_layer != layer or node.collision_mask != 0 or node.get_child_count() != 1:
		return false
	var shape := node.get_child(0) as CollisionShape3D
	return node.transform.is_equal_approx(Transform3D.IDENTITY) and shape != null and not shape.disabled \
		and shape.transform.is_equal_approx(Transform3D(Basis.IDENTITY, center)) and shape.shape is BoxShape3D \
		and (shape.shape as BoxShape3D).size.is_equal_approx(size)


func _placed(id: String, title: String, verb: String, size: Vector3, problems: PackedStringArray) -> void:
	var view := StructuresView.new()
	var origin := Vector2i(2, 2)
	for rot: int in 2:
		var node := view._build(origin, id, rot, 0, false, true)
		(Engine.get_main_loop() as SceneTree).root.add_child(node)
		var press := node.get_node_or_null("Press") as Inspectable
		var body := node.get_node_or_null("Body") as StaticBody3D
		var piece := node.get_node_or_null("Showpiece") as ShowpieceModel
		var box := size if rot == 0 else Vector3(size.z, size.y, size.x)
		var cells := Vector2i(roundi(box.x / 1.84), roundi(box.z / 1.84))
		var fall := view._low_and_high(origin, cells)
		var sink := fall.y - fall.x
		var center := Vector3(4 + cells.x, fall.y + box.y * 0.5, 4 + cells.y)
		var pose := Transform3D(Basis(Vector3.UP, rot * PI * 0.5), Vector3.DOWN * box.y * 0.5)
		if not node.position.is_equal_approx(center) or piece == null or not piece.transform.is_equal_approx(pose):
			problems.append(id + " moved away from its cells.")
		if node.find_children("*", "CollisionObject3D", true, false).size() != 2 or \
				node.find_children("*", "CollisionShape3D", true, false).size() != 2:
			problems.append(id + " changed the number of targets or solids.")
		if not _check_box(body, box + Vector3.UP * sink, Vector3.DOWN * sink * 0.5, 1):
			problems.append(id + " changed the solid.")
		if not _check_box(press, box, Vector3.ZERO, 8) or not press.enabled or not press.input_ray_pickable \
				or press.verb != verb or press.hint != title or not press.half_m.is_equal_approx(Vector2(box.x, box.z) * 0.5):
			problems.append(id + " changed the press box or prompt.")
		elif piece != null:
			press.activate()
			if not piece.is_busy() or not press.enabled:
				problems.append(id + " did not take a press.")
		if node.find_children("*", "Light3D", true, false).size() != (1 if id == "farm_sign" else 0):
			problems.append(id + " changed the lights.")
		node.free()
	view.free()


func test_the_name_stays_clear_and_the_lamp_opens_at_dusk() -> String:
	var problems := PackedStringArray()
	_placed("farm_sign", "Farm sign", "Read", Vector3(5.52, 2.6, 1.84), problems)
	var saved := GameClock.elapsed_days
	for sink: float in [0.0, 0.38]:
		var sign := _make("farm_sign", sink)
		var copy := _make("farm_sign", sink)
		var lamp := sign.get_node_or_null("SignLamp") as OmniLight3D
		if lamp == null or not lamp.position.is_equal_approx(Vector3(0, 0.5, 0.85)):
			problems.append("The lamp moved.")
		for hour: float in [17.99, 18.0, 5.99, 6.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
			sign._move(0.0)
			var faces := _drawn(sign, copy, SIGN, problems)
			_letters(sign.get_node_or_null("FarmName") as Label3D, Showpieces.sign_text(GameState), Vector3(0, 1.55, 0.17), faces, problems)
			var high := 0.0
			for p: Vector3 in faces:
				if p.z > 0.5:
					high = maxf(high, p.y)
			var night := hour >= 18.0 or hour < 6.0
			if lamp == null or lamp.visible != night or (high < 0.6 if night else high > 0.46 or high < 0.4):
				problems.append("Wrong footlight outline at hour %f." % hour)
		sign.free()
		copy.free()
	GameClock.elapsed_days = saved
	return "\n".join(problems)


const STACK := AABB(Vector3(-0.545, 0.006, -0.21), Vector3(1.09, 2.988, 0.42))
const STACK_WITH_FOOT := AABB(Vector3(-0.6, 0, -0.3), Vector3(1.2, 2.994, 0.6))


func test_seven_wringing_faces_and_six_stamps() -> String:
	var problems := PackedStringArray()
	_placed("tall_stack", "The Tall Stack", "Measure", Vector3(1.84, 3, 1.84), problems)
	var lengths: Array[int] = [900, 700, 500, 400, 300, 150, 50]
	for sink: float in [0.0, 0.38]:
		var stack := _make("tall_stack", sink)
		var copy := _make("tall_stack", sink)
		var faces := _drawn(stack, copy, STACK if sink == 0 else STACK_WITH_FOOT, problems)
		var labels := stack.find_children("*", "Label3D", true, false)
		if labels.size() != 6 or stack.is_processing():
			problems.append("The stack stands still with six stamps.")
		var y := 0.0
		for i: int in lengths.size():
			var h := lengths[i] / 1000.0
			if i < 6 and i < labels.size():
				var at := Vector3(0.02 if i % 2 == 0 else -0.02, y + h * 0.5, 0.215)
				_letters(labels[i] as Label3D, str(lengths[i]), at, faces, problems)
			y += h
			# Each polished end has a shoulder wider than the contact just above it.
			var seam := PackedVector3Array()
			var shoulder := PackedVector3Array()
			for p: Vector3 in faces:
				if is_equal_approx(p.y, y):
					seam.append(p)
				elif p.y > y - h * 0.25 and p.y < y:
					shoulder.append(p)
			if seam.is_empty() or shoulder.is_empty() or _bounds(shoulder).size.x < _bounds(seam).size.x + 0.04:
				problems.append("Missing ground edge at %f m." % y)
		stack.free()
		copy.free()
	return "\n".join(problems)
