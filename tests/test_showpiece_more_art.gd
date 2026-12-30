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
		if box.position.distance_to(old.position) > 0.03 or box.end.distance_to(old.end) > 0.03 or box.size.distance_to(old.size) > 0.03:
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
		if not node.transform.is_equal_approx(Transform3D(Basis.IDENTITY, center)) or piece == null or not piece.transform.is_equal_approx(pose):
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
		var ghost := view._build(origin, id, rot, 0, true, true)
		if not ghost.find_children("*", "CollisionObject3D", true, false).is_empty():
			problems.append(id + " has a press target or solid during placement.")
		ghost.free()
	view.free()


func test_the_name_stays_clear_and_the_lamp_opens_at_dusk() -> String:
	var problems := PackedStringArray()
	_placed("farm_sign", "Farm sign", "Read", Vector3(5.52, 2.6, 1.84), problems)
	var saved := GameClock.elapsed_days
	for sink: float in [0.0, 0.38]:
		var board := _make("farm_sign", sink)
		var copy := _make("farm_sign", sink)
		var lamp := board.get_node_or_null("SignLamp") as OmniLight3D
		if lamp == null or not lamp.position.is_equal_approx(Vector3(0, 0.5, 0.85)):
			problems.append("The lamp moved.")
		for hour: float in [17.99, 18.0, 5.99, 6.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
			board._move(0.0)
			var faces := _drawn(board, copy, SIGN, problems)
			_letters(board.get_node_or_null("FarmName") as Label3D, Showpieces.sign_text(GameState), Vector3(0, 1.55, 0.17), faces, problems)
			var high := 0.0
			for p: Vector3 in faces:
				if p.z > 0.5:
					high = maxf(high, p.y)
			var night := hour >= 18.0 or hour < 6.0
			if lamp == null or lamp.visible != night or (high < 0.6 if night else high > 0.46 or high < 0.4):
				problems.append("Wrong footlight outline at hour %f." % hour)
		board.free()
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
				problems.append("Missing block edge at %f m." % y)
		stack.free()
		copy.free()
	return "\n".join(problems)


## Old vertex limits (left, right, top) at rest, pulling, click, give, return and rest.
## A rotated box includes two empty corners beyond the round head.
const PHASES: Array[float] = [0.0, 0.175, 0.350001, 0.383, 0.69, 0.91, 1.0]
const LIMITS: Array[Vector3] = [
	Vector3(-2.3624, 2.4171, 2.1920), Vector3(-2.37, 2.4504, 1.97),
	Vector3(-2.3685, 2.4481, 1.9685), Vector3(-2.3675, 2.4437, 1.9675),
	Vector3(-2.3695, 2.4514, 1.9695), Vector3(-2.3651, 2.4318, 2.0669),
	Vector3(-2.3624, 2.4171, 2.1920)]


func test_the_handle_dips_through_the_fork_and_returns() -> String:
	var problems := PackedStringArray()
	_placed("the_click", "The Click", "Pull", Vector3(5.52, 2.4, 1.84), problems)
	for sink: float in [0.0, 0.38]:
		var piece := _make("the_click", sink)
		var copy := _make("the_click", sink)
		var wrench := piece.get_node_or_null("Wrench") as Node3D
		if wrench == null or not wrench.position.is_equal_approx(Vector3(-1.75, 1.35, 0)):
			problems.append("The pivot moved.")
		var tops: Array[float] = []
		piece.press()
		for i: int in PHASES.size():
			var phase := PHASES[i]
			piece._move(phase * 0.9 - piece._pressed_s)
			if piece._clicked != (phase >= 0.35) or piece.is_busy() != (phase < 1.0):
				problems.append("Wrong click or swing time at %f." % phase)
			var span := LIMITS[i]
			var old := AABB(Vector3(span.x, 0, -0.55), Vector3(span.y - span.x, span.z, 1.1))
			var faces := _drawn(piece, copy, old, problems)
			if not _clears_fork(piece, wrench):
				problems.append("The grip catches on the fork at %f." % phase)
			var tip := -INF
			for p: Vector3 in faces:
				if p.x > 2.15:
					tip = maxf(tip, p.y)
			if not is_finite(tip):
				problems.append("The grip is missing.")
			elif phase < 1.0:
				for earlier: float in tops:
					if absf(tip - earlier) < 0.06:
						problems.append("Indistinguishable grip outlines at %f." % phase)
			elif not is_equal_approx(tip, tops[0]):
				problems.append("The wrench did not spring back.")
			tops.append(tip)
		if tops[0] < 2.16 or tops[2] > 1.31 or tops[3] >= tops[2] or tops[4] >= tops[5]:
			problems.append("Expected a pull, a little give and a return, got %s." % [tops])
		piece.free()
		copy.free()
	return "\n".join(problems)


## Look along the handle. Even the box around each triangle must miss the widest winding.
func _clears_fork(piece: ShowpieceModel, wrench: Node3D) -> bool:
	var grip := piece.get_node_or_null("Wrench/Grip") as MeshInstance3D
	var fork := piece.get_node_or_null("Fork") as MeshInstance3D
	if wrench == null or grip == null or fork == null or grip.mesh == null or fork.mesh == null:
		return false
	var radius := 0.0
	var winding: PackedVector3Array = grip.transform * grip.mesh.get_faces()
	for p: Vector3 in winding:
		radius = maxf(radius, Vector2(p.y, p.z).length())
	var at := wrench.transform.affine_inverse() * fork.transform
	var faces: PackedVector3Array = at * fork.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var low := faces[i].min(faces[i + 1]).min(faces[i + 2])
		var high := faces[i].max(faces[i + 1]).max(faces[i + 2])
		var near := Vector2(clampf(0, low.y, high.y), clampf(0, low.z, high.z))
		if near.length() < radius + 0.01:
			return false
	return radius > 0.0 and not faces.is_empty()
