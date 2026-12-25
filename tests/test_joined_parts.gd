extends RefCounted
## Many painted parts made into one mesh (JoinedParts): nothing of the look is lost, and what is to
## stay apart does.


func _part(parent: Node3D, mesh: Mesh, color: Color, at: Transform3D) -> MeshInstance3D:
	var made: MeshInstance3D = TunnelLook.part(mesh, Vector3.ZERO, TunnelLook.flat_mat(color))
	made.transform = at
	parent.add_child(made)
	return made


## A round mesh with an index, and paint of its own at every corner that joining must replace.
func _painted_ball() -> ArrayMesh:
	var ball := SphereMesh.new()
	ball.radial_segments = 7
	ball.rings = 4
	var arrays: Array = ball.get_mesh_arrays()
	var paint := PackedColorArray()
	for corner: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		paint.append(Color(corner.x + 0.5, corner.y + 0.5, corner.z + 0.5))
	arrays[Mesh.ARRAY_COLOR] = paint
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## A flat-sided ball without an index: every face has three corners of its own.
func _loose_ball() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var corners: PackedVector3Array = _painted_ball().get_faces()
	var normals := PackedVector3Array()
	for i: int in range(0, corners.size(), 3):
		var out: Vector3 = (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).normalized()
		normals.append_array([out, out, out])
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func test_every_corner_keeps_its_place_its_paint_and_its_side() -> String:
	var root := Node3D.new()
	var inner := Node3D.new()
	inner.position = Vector3(0.0, 2.0, 0.0)
	var parts: Array[MeshInstance3D] = [
		_part(root, TunnelLook.box(Vector3(1.0, 2.0, 3.0)), Color(0.8, 0.2, 0.1), Transform3D(Basis(Vector3.UP, 0.7), Vector3(1.0, 0.0, 0.0))),
		_part(inner, TunnelLook.sphere(0.5), Color(0.1, 0.4, 0.9), Transform3D(Basis.from_scale(Vector3(0.2, 1.0, 0.6)), Vector3(0.0, 0.0, 3.0))),
		_part(inner, _painted_ball(), Color(0.3, 0.7, 0.2), Transform3D(Basis.IDENTITY, Vector3(-2.0, 0.0, 0.0))),
		_part(inner, _loose_ball(), Color(0.9, 0.6, 0.1), Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(2.0, 1.0, 0.0))),
	]
	if parts[3].mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] != null:
		root.free()
		inner.free()
		return "The loose ball has an index, so parts without one go untested."
	root.add_child(inner)
	var faces := PackedVector3Array()
	var paints: Array[Color] = []
	for part: MeshInstance3D in parts:
		var at: Transform3D = part.transform if part.get_parent() == root else inner.transform * part.transform
		faces.append_array(at * part.mesh.get_faces())
		for corner: Vector3 in part.mesh.get_faces():
			paints.append((part.material_override as StandardMaterial3D).albedo_color)
	var joined: MeshInstance3D = JoinedParts.solid(root)
	var problem: String = _differs(joined, faces, paints)
	if problem == "" and root.find_children("*", "MeshInstance3D", true, false).size() != 1:
		problem = "The parts are gone once they are joined."
	root.free()
	return problem


func _differs(joined: MeshInstance3D, faces: PackedVector3Array, paints: Array[Color]) -> String:
	var look: StandardMaterial3D = joined.material_override
	if not look.vertex_color_use_as_albedo or not look.vertex_color_is_srgb or look.albedo_color != Color.WHITE:
		return "The corners' paint isn't what is shown."
	var arrays: Array = joined.mesh.surface_get_arrays(0)
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if order.size() != faces.size():
		return "%d corners, not %d." % [order.size(), faces.size()]
	for i: int in range(0, order.size(), 3):
		for k: int in 3:
			if arrays[Mesh.ARRAY_VERTEX][order[i + k]].distance_to(faces[i + k]) > 0.001:  # get_faces rounds a little
				return "Corner %d has moved." % (i + k)
			var paint: Color = arrays[Mesh.ARRAY_COLOR][order[i + k]]
			if absf(paint.r - paints[i + k].r) + absf(paint.g - paints[i + k].g) + absf(paint.b - paints[i + k].b) > 0.02:
				return "Corner %d is %s, not %s." % [i + k, paint, paints[i + k]]
		# Clockwise is a face's front, and the light goes by the normal: both must look outward.
		var front: Vector3 = (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		if front.length() < 0.00001:
			continue
		for k: int in 3:
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][order[i + k]]
			if absf(normal.length() - 1.0) > 0.01 or normal.dot(front.normalized()) < 0.85:
				return "The normal at corner %d is %s on a face to %s." % [i + k, normal, front.normalized()]
	return ""


func test_what_is_apart_or_see_through_stays_as_it_is() -> String:
	var root := Node3D.new()
	var hip := Node3D.new()
	root.add_child(hip)
	var box: BoxMesh = TunnelLook.box(Vector3.ONE)
	_part(root, box, Color.RED, Transform3D.IDENTITY)
	_part(root, box, Color.BLUE, Transform3D.IDENTITY)
	var leg: MeshInstance3D = _part(hip, box, Color.RED, Transform3D.IDENTITY)
	var pane: MeshInstance3D = _part(root, box, Color.RED, Transform3D.IDENTITY)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.material_override = glass
	JoinedParts.solid(root, [hip])
	var left: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	var problem: String = ""
	if left.size() != 3 or not leg in left or not pane in left:
		problem = "The leg, the pane and one joined mesh, not %s." % [left]
	root.free()
	return problem
