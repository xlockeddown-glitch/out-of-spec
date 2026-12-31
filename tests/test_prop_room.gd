extends RefCounted
## Slice 995: made-up rooms for the shared check. One clear case and one fault for each.


const MASK: int = 1


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _body(body_name: String, at: Vector3, size: Vector3, layer: int = 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = at
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	return body


func _space(root: Node3D) -> PhysicsDirectSpaceState3D:
	_tree().root.add_child(root)
	await _tree().physics_frame
	await _tree().physics_frame
	return root.get_world_3d().direct_space_state


func _surface(vertices: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _stand() -> Node3D:
	var root := Node3D.new()
	root.name = "Stand"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT, Vector3.UP,
	]), PackedInt32Array()))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3(1.0, 1.0, 0.0),
	]), PackedInt32Array([0, 1, 2, 1, 3, 2])))
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	root.add_child(shown)
	var block := MeshInstance3D.new()
	block.mesh = BoxMesh.new()
	root.add_child(block)
	var one := ArrayMesh.new()
	one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(PackedVector3Array([
		Vector3.ZERO, Vector3.RIGHT, Vector3.UP,
	]), PackedInt32Array()))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = one
	multi.instance_count = 4
	for index: int in multi.instance_count:
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(float(index), 0.0, 0.0)))
	multi.visible_instance_count = 3
	var copies := MultiMeshInstance3D.new()
	copies.multimesh = multi
	root.add_child(copies)
	var hidden := Node3D.new()
	hidden.visible = false
	var extra := MeshInstance3D.new()
	extra.mesh = one
	hidden.add_child(extra)
	root.add_child(hidden)
	return root


func test_spots_a_reach_apart_are_fine() -> String:
	if PropRoom.clearance_problem({"only": Vector3.ZERO}, 2.0) != "":
		return "One place should have nothing to stand too close to."
	var exact: Dictionary = {"bin": Vector3.ZERO, "cup": Vector3(2.0, 40.0, 0.0)}
	var flat: Dictionary = {"bin": Vector3.ZERO, "cup": Vector3(0.0, 40.0, 2.0)}
	var exact_problem: String = PropRoom.clearance_problem(exact, 2.0)
	var flat_problem: String = PropRoom.clearance_problem(flat, 2.0)
	if exact_problem != "" or flat_problem != "":
		return exact_problem + flat_problem
	return ""


func test_spots_closer_than_a_reach_are_named() -> String:
	var spots: Dictionary = {
		"bin": Vector3.ZERO,
		"cup": Vector3(1.25, 9.0, 0.0),
		"tin": Vector3(0.0, 0.0, 5.0),
	}
	var problem: String = PropRoom.clearance_problem(spots, 2.0)
	if problem != "bin and cup are 1.25 m apart.":
		return problem if problem != "" else "A close pair went unseen."
	return ""


func test_a_close_last_pair_is_named() -> String:
	var spots: Dictionary = {
		"bin": Vector3.ZERO,
		"cup": Vector3(5.0, 0.0, 0.0),
		"rug": Vector3(10.0, 0.0, 0.0),
		"tin": Vector3(10.0, 0.0, 1.5),
	}
	var problem: String = PropRoom.clearance_problem(spots, 2.0)
	if problem != "rug and tin are 1.50 m apart.":
		return problem if problem != "" else "The last pair went unseen."
	return ""


func test_a_clear_view_leaves_the_props_own_body_out() -> String:
	var root := Node3D.new()
	var crate: StaticBody3D = _body("Crate", Vector3(0.0, 1.0, 2.0), Vector3(2.0, 2.0, 0.4))
	var aside: StaticBody3D = _body("Aside", Vector3(4.0, 1.0, 2.0), Vector3(1.0, 1.0, 1.0), 2)
	root.add_child(crate)
	root.add_child(aside)
	var space: PhysicsDirectSpaceState3D = await _space(root)
	var own: Array[RID] = [crate.get_rid()]
	var eye: Vector3 = Vector3(0.0, 1.0, 5.0)
	var point: Vector3 = Vector3(0.0, 1.0, 0.0)
	var through: String = PropRoom.sight_problem(space, eye, point, own, MASK)
	var open: String = PropRoom.sight_problem(space, Vector3(4.0, 1.0, 5.0), Vector3(4.0, 1.0, 0.0), [] as Array[RID], MASK)
	var held: StaticBody3D = _body("Held", Vector3(0.0, 1.0, -4.0), Vector3(2.0, 2.0, 2.0))
	root.add_child(held)
	await _tree().physics_frame
	await _tree().physics_frame
	var inside_own: String = PropRoom.sight_problem(space, Vector3(0.0, 1.0, -1.0), Vector3(0.0, 1.0, -4.0), [held.get_rid()] as Array[RID], MASK)
	root.free()
	if through != "" or open != "" or inside_own != "":
		return through + open + inside_own
	return ""


func test_a_prompt_point_inside_a_solid_is_named() -> String:
	var root := Node3D.new()
	root.add_child(_body("Wall", Vector3(0.0, 1.0, 0.0), Vector3(2.0, 2.0, 2.0)))
	var space: PhysicsDirectSpaceState3D = await _space(root)
	var problem: String = PropRoom.sight_problem(space, Vector3(0.0, 1.0, 4.0), Vector3(0.0, 1.0, 0.0), [] as Array[RID], MASK)
	root.free()
	if problem != "The prompt point is 1.00 m inside Wall.":
		return problem if problem != "" else "A point inside the wall went unseen."
	return ""


func test_a_point_in_the_far_box_of_one_body_is_not_measured_from_the_near_box() -> String:
	var root := Node3D.new()
	var pair: StaticBody3D = _body("Pair", Vector3(0.0, 1.0, 0.0), Vector3(2.0, 2.0, 2.0))
	var near := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.4)
	near.shape = box
	near.position = Vector3(0.0, 0.0, 3.0)
	pair.add_child(near)
	root.add_child(pair)
	var space: PhysicsDirectSpaceState3D = await _space(root)
	var problem: String = PropRoom.sight_problem(space, Vector3(0.0, 1.0, 5.0), Vector3(0.0, 1.0, 0.0), [] as Array[RID], MASK)
	root.free()
	if problem != "The prompt point is inside Pair, 5.00 m from the eye.":
		return problem if problem != "" else "A point inside the far box went unseen."
	return ""


func test_a_wall_in_front_of_a_prompt_point_is_named() -> String:
	var root := Node3D.new()
	root.add_child(_body("Wall", Vector3(0.0, 1.0, 2.0), Vector3(4.0, 4.0, 0.4)))
	var space: PhysicsDirectSpaceState3D = await _space(root)
	var problem: String = PropRoom.sight_problem(space, Vector3(0.0, 1.0, 5.0), Vector3(0.0, 1.0, 0.0), [] as Array[RID], MASK)
	root.free()
	if problem != "Wall blocks the prompt point, 2.20 m short.":
		return problem if problem != "" else "A wall in the view went unseen."
	return ""


func test_the_eye_inside_a_solid_has_no_clear_view() -> String:
	var root: Node3D = Node3D.new()
	root.add_child(_body("Wall", Vector3(0.0, 1.0, 2.0), Vector3(4.0, 4.0, 0.4)))
	var space: PhysicsDirectSpaceState3D = await _space(root)
	var problem: String = PropRoom.sight_problem(space, Vector3(0.0, 1.0, 2.0), Vector3(0.0, 1.0, 0.0), [] as Array[RID], MASK)
	root.free()
	if problem != "Wall blocks the prompt point, 2.00 m short.":
		return problem if problem != "" else "The eye inside the wall went unseen."
	return ""


func test_exactly_the_most_triangles_is_fine() -> String:
	var stand: Node3D = _stand()
	var problem: String = PropRoom.triangle_problem(stand, 18)
	stand.free()
	return problem


func test_too_many_triangles_are_named() -> String:
	var stand: Node3D = _stand()
	var problem: String = PropRoom.triangle_problem(stand, 17)
	stand.free()
	if problem != "Stand has 18 triangles.":
		return problem if problem != "" else "An extra triangle went unseen."
	return ""
