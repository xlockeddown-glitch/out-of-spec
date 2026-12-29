extends RefCounted
## Measure the parts the dome actually draws, in each prop's local coordinates.

const Care := preload("res://tests/test_spider_care.gd")
const EPS: float = 0.0001


func _faces(root: Node3D, skip: Node = null) -> PackedVector3Array:
	var points := PackedVector3Array()
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.layers == 0 or not part.is_visible_in_tree() or (skip != null and skip.is_ancestor_of(part)):
			continue
		var pose := root.global_transform.affine_inverse() * part.global_transform
		points.append_array(pose * part.mesh.get_faces())
	return points


func _whole(root: Node3D, skip: Node = null) -> String:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.layers == 0 or (skip != null and skip.is_ancestor_of(part)):
			continue
		if part.mesh == null or part.mesh.get_surface_count() == 0:
			return "No mesh on %s." % part.name
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			if points.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null:
				return "Missing points or normals on %s." % part.name
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			if normals.size() != points.size():
				return "Missing normals on %s." % part.name
			for i: int in points.size():
				if not points[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > EPS:
					return "%s at %s has normal %s." % [part.name, points[i], normals[i]]
	return ""


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box


func _fits(points: PackedVector3Array, old: AABB) -> String:
	if points.is_empty():
		return "Nothing drawn."
	var box := _bounds(points)
	for axis: int in 3:
		if absf(box.position[axis] - old.position[axis]) > 0.03 + EPS or absf(box.end[axis] - old.end[axis]) > 0.03 + EPS:
			return "%s was %s." % [box, old]
	return ""


func _click(parent: Node3D, item: Clickable, size: Vector3, enabled: bool) -> String:
	var shapes := parent.find_children("*", "CollisionShape3D", true, false)
	if shapes.size() != 1 or parent.find_children("*", "CollisionObject3D", true, false).size() != 1:
		return "Changed collision under %s." % parent.name
	var shape := shapes[0] as CollisionShape3D
	var box := shape.shape as BoxShape3D
	if shape.get_parent() != item or shape.disabled or box == null or not box.size.is_equal_approx(size):
		return "Changed hit box under %s." % parent.name
	var at := Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5)
	if item.get_parent() != parent or not (item.transform * shape.transform).is_equal_approx(at):
		return "Moved hit box under %s." % parent.name
	if item.enabled != enabled or item.collision_layer != 8 or item.collision_mask != 0:
		return "Changed interaction under %s." % parent.name
	return ""


## Look down into the open bowl, away from the center fan and the rolled edge.
func _surface(points: PackedVector3Array) -> float:
	var top := -INF
	for i: int in range(0, points.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.31, 1, 0.07), Vector3.DOWN,
			points[i], points[i + 1], points[i + 2])
		if hit != null:
			top = maxf(top, (hit as Vector3).y)
	return top


func test_the_water_rises_inside_every_bowl() -> String:
	return await Care.new()._with_dome(func(dome: Node) -> String:
		var dishes := dome.find_children("SpiderDish", "", true, false)
		if dishes.size() != 14:
			return "Expected fourteen bowls."
		var shared: Array[Mesh] = []
		for dish: SpiderDish in dishes:
			var bowl := dish._bowl
			var issue := _whole(bowl)
			if issue != "":
				return issue
			var meshes: Array[Mesh] = [(bowl.get_node("Stone") as MeshInstance3D).mesh, dish._water.mesh]
			if not shared.is_empty() and shared != meshes:
				return "Different bowl meshes in %s." % dish.tank
			shared = meshes
			var unit := dish._glass.model_scale * minf(dish._glass.scale.x, dish._glass.scale.z)
			var spot := Vector3(-3.5, 3, 2.6) if dish._glass.model_path.get_file() == "sentinel_crib.glb" else Vector3(-3.5, 4, 2)
			var at := dish._glass.position + spot * dish._glass.scale.abs() * dish._glass.model_scale
			if not bowl.position.is_equal_approx(at) or not dish.find_children("*", "CollisionObject3D", true, false).is_empty():
				return "Moved or solid bowl in %s." % dish.tank
			var old := AABB(Vector3(-1.4, 0, -1.4), Vector3(2.8, 0.75, 2.8))
			for level: float in [0.0, 0.5, 1.0]:
				dish._show_level(level)
				var points := _faces(bowl)
				if points.size() > 500 * 3:
					return "Over budget in %s." % dish.tank
				issue = _fits(points, AABB(old.position * unit, old.size * unit))
				if issue != "":
					return "%s at %s: %s" % [dish.tank, level, issue]
				var top := _surface(Transform3D(Basis.from_scale(Vector3.ONE / unit), Vector3.ZERO) * points)
				var expected := 0.14 if level == 0.0 else lerpf(0.2, 0.63, level)
				if absf(top - expected) > EPS:
					return "%s at %s has a surface at %s." % [dish.tank, level, top]
		return "")


func test_feeder_and_tap_keep_their_places() -> String:
	return await Care.new()._with_dome(func(dome: Node) -> String:
		var feeder: FeederBox = dome.get_node("FeederBox")
		var box: Node3D = feeder.get_node("Box")
		var tap: Node3D = feeder.get_node("Tap")
		if not box.position.is_equal_approx(Vector3(1.84, 0, 2.5)) or not tap.position.is_equal_approx(Vector3(-1.02, 0, -0.76)):
			return "Moved a station."
		var issue := _whole(feeder)
		if issue == "":
			issue = _click(box, feeder.box_click, Vector3(0.52, 0.9, 0.42), true)
		if issue == "":
			issue = _click(tap, feeder.tap_click, Vector3(0.36, 0.95, 0.36), true)
		if issue != "":
			return issue
		var walk: DomeWalk = dome.get_node("DomeWalk")
		var solids := 0
		for part: Node3D in walk._solids:
			if not feeder.is_ancestor_of(part):
				continue
			solids += 1
			var was := Rect2(1.58, 2.29, 0.52, 0.4358) if box.is_ancestor_of(part) else Rect2(-1.18972, -0.93168, 0.33944, 0.34336)
			var now := walk._solids[part]
			if now.position.distance_to(was.position) > 0.001 or now.size.distance_to(was.size) > 0.001:
				return "Changed walking space at %s." % part.get_parent().name
		if solids != 2:
			return "The feeder and tap each need one base."
		for sign: Label3D in [feeder._box_sign, feeder._tap_sign]:
			if not sign.position.is_equal_approx(Vector3(0, 0.26, 0.24)) or _bounds(_faces(sign.get_parent() as Node3D)).end.z >= sign.position.z:
				return "Obstructed or moved %s." % sign.text
		# The entire tap is the existing model. No second tap over it.
		var tap_points := _faces(tap)
		if (tap.get_node("Art") as MeshInstance3D).mesh != DomePropArt.mesh("water_tap") or tap_points.size() != DomePropArt.mesh("water_tap").get_faces().size():
			return "Changed or doubled tap."
		issue = _fits(tap_points, AABB(Vector3(-0.17, 0, -0.172), Vector3(0.34, 0.935, 0.344)))
		if issue != "":
			return issue
		var other := FeederBox.new()
		dome.add_child(other)
		for path: String in ["Box/Art", "Box/Cup", "Box/Fittings", "Tap/Art"]:
			if (feeder.get_node(path) as MeshInstance3D).mesh != (other.get_node(path) as MeshInstance3D).mesh:
				issue = "Unshared mesh at " + path
		other.free()
		return issue if issue != "" else _cup_states(feeder, box))


func _cup_states(feeder: FeederBox, box: Node3D) -> String:
	# The four live beetles have their own budget in test_rounder_spiders.
	var beetles := 0
	for beetle: MeshInstance3D in box.find_children("Beetle", "MeshInstance3D", true, false):
		beetles += beetle.mesh.get_faces().size()
	var before := _faces(box)
	for step: int in 3:
		if step > 0:
			feeder.box_click.activate()
		var points := _faces(box)
		var height := 0.802 if step == 1 else 0.9
		var issue := _fits(points, AABB(Vector3(-0.26, 0, -0.21), Vector3(0.52, height, 0.436)))
		if issue != "" or points.size() - beetles > 4000 * 3:
			return "Feeder at step %d: %d triangles. %s" % [step, (points.size() - beetles) / 3, issue]
		if step == 1:
			if not feeder.carrying or _bounds(points).end.y >= _bounds(before).end.y - 0.07:
				return "Taking the cup did not lower the outline."
		elif feeder.carrying or points != before:
			return "Putting the cup back did not restore the outline."
	return ""
