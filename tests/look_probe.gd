extends RefCounted
## Reads what a mesh is drawn with: the material over the mesh, or else the one on it.


static func material_of(node: MeshInstance3D) -> StandardMaterial3D:
	if node.material_override != null:
		return node.material_override as StandardMaterial3D
	return node.mesh.surface_get_material(0) as StandardMaterial3D
