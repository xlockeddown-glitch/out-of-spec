class_name JoinedParts
extends RefCounted
## Many small painted parts made into one mesh, so that a thing built from shapes costs one draw
## instead of dozens. The paint goes into the corners' colours, so parts of any flat colour join.
## Only the look is kept: a part that moves on its own must stay out (`apart`), and joins by itself.

static var _painted: StandardMaterial3D


## Joins the solid flat parts under `root` into one mesh there, and frees them. Leaves alone what is
## under a node in `apart`, and what can be seen through. No joined mesh casts a shadow.
static func solid(root: Node3D, apart: Array[Node3D] = []) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = _under(root, apart).filter(func(part: MeshInstance3D) -> bool:
		return (part.material_override as StandardMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED)
	if _painted == null:
		_painted = TunnelLook.flat_mat_unique(Color.WHITE)
		_painted.vertex_color_use_as_albedo = true
		_painted.vertex_color_is_srgb = true
	return _join(root, parts, _painted, "Solid")


## Joins the see-through parts under `root` that wear `look` into one mesh there.
static func clear(root: Node3D, look: Material, named: String) -> MeshInstance3D:
	var parts: Array[MeshInstance3D] = _under(root, []).filter(func(part: MeshInstance3D) -> bool: return part.material_override == look)
	return _join(root, parts, look, named)


static func _under(node: Node, apart: Array[Node3D]) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child: Node in node.get_children():
		if child in apart:
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).material_override is StandardMaterial3D:
			out.append(child)
		out.append_array(_under(child, apart))
	return out


static func _join(root: Node3D, parts: Array[MeshInstance3D], look: Material, named: String) -> MeshInstance3D:
	if parts.is_empty():
		return null
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	# Reading a mesh back is the slow part, and many parts share one.
	var read: Dictionary[Mesh, Array] = {}
	for part: MeshInstance3D in parts:
		var at: Transform3D = _from(root, part)
		# A part squashed unevenly turns its normals the other way round.
		var turn: Basis = at.basis.inverse().transposed()
		var paint: Color = (part.material_override as StandardMaterial3D).albedo_color
		if not read.has(part.mesh):
			read[part.mesh] = range(part.mesh.get_surface_count()).map(part.mesh.surface_get_arrays)
		for arrays: Array in read[part.mesh]:
			var first: int = corners.size()
			corners.append_array(at * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array:
				normals.append((turn * normal).normalized())
				colors.append(paint)
			if arrays[Mesh.ARRAY_INDEX] == null:
				faces.append_array(PackedInt32Array(range(first, corners.size())))
			else:
				for corner: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
					faces.append(first + corner)
	var made: Array = []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = corners
	made[Mesh.ARRAY_NORMAL] = normals
	made[Mesh.ARRAY_COLOR] = colors
	made[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	for part: MeshInstance3D in parts:
		part.free()
	var joined: MeshInstance3D = TunnelLook.part(mesh, Vector3.ZERO, look)
	joined.name = named
	joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(joined)
	return joined


static func _from(root: Node3D, part: Node3D) -> Transform3D:
	var out: Transform3D = part.transform
	var up: Node = part.get_parent()
	while up != root:
		out = (up as Node3D).transform * out
		up = up.get_parent()
	return out
