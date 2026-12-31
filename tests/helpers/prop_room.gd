class_name PropRoom
extends RefCounted
## Places you can use, the view to a prompt point, and how heavy a model is.
## The size of a prop's box stays in PropBounds.


## Why two of `spots` (name to place) stand closer than `least_m` on the flat, or "".
static func clearance_problem(spots: Dictionary, least_m: float) -> String:
	var names: Array[String] = []
	for key: Variant in spots:
		names.append(str(key))
	names.sort()
	var near_a: String = ""
	var near_b: String = ""
	var near_m: float = least_m
	for i: int in names.size():
		var a: Vector3 = spots[names[i]]
		for j: int in range(i + 1, names.size()):
			var b: Vector3 = spots[names[j]]
			var flat: float = Vector2(a.x - b.x, a.z - b.z).length()
			if flat < near_m:
				near_m = flat
				near_a = names[i]
				near_b = names[j]
	if near_m >= least_m:
		return ""
	return "%s and %s are %.2f m apart." % [near_a, near_b, near_m]


## Why the prompt point is inside a solid or hidden from the eye.
static func sight_problem(space: PhysicsDirectSpaceState3D, eye: Vector3, point: Vector3, own: Array[RID], mask: int) -> String:
	var probe: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	probe.position = point
	probe.exclude = own
	probe.collision_mask = mask
	var solids: Array[Dictionary] = space.intersect_point(probe, 1)
	if not solids.is_empty():
		var solid: Dictionary = solids[0]
		var body_name: String = _name_of(solid.collider)
		var entry: Dictionary = _entry_to(space, eye, point, own, mask, solid)
		if not entry.is_empty() and entry.normal != Vector3.ZERO:
			return "The prompt point is %.2f m inside %s." % [point.distance_to(entry.position), body_name]
		return "The prompt point is inside %s, %.2f m from the eye." % [body_name, point.distance_to(eye)]
	if eye == point:
		return ""
	var blocked: Dictionary = _ray(space, eye, point, own, mask)
	if blocked.is_empty():
		return ""
	return "%s blocks the prompt point, %.2f m short." % [_name_of(blocked.collider), point.distance_to(blocked.position)]


## Why the visible meshes under `node` have more than `most` triangles, or "".
static func triangle_problem(node: Node3D, most: int) -> String:
	var count: int = _triangles(node)
	if count > most:
		return "%s has %d triangles." % [node.name, count]
	return ""


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, own: Array[RID], mask: int) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask, own)
	query.hit_from_inside = true
	return space.intersect_ray(query)


## Where the look from `eye` enters the shape around `point`. Empty when another shape
## of the same body is hit first, because a ray can't leave out one shape.
static func _entry_to(space: PhysicsDirectSpaceState3D, eye: Vector3, point: Vector3, own: Array[RID], mask: int, solid: Dictionary) -> Dictionary:
	if eye == point:
		return {}
	var excluded: Array[RID] = own.duplicate()
	var hit: Dictionary = _ray(space, eye, point, excluded, mask)
	while not hit.is_empty() and hit.rid != solid.rid:
		excluded.append(hit.rid)
		hit = _ray(space, eye, point, excluded, mask)
	if not hit.is_empty() and hit.shape != solid.shape:
		return {}
	return hit


static func _name_of(body: Object) -> String:
	if body is Node:
		return (body as Node).name
	return "a solid"


static func _triangles(node: Node3D) -> int:
	var count: int = 0
	for piece: MeshInstance3D in PropBounds.meshes(node):
		if piece.mesh == null or not _shown(piece):
			continue
		count += _mesh_triangles(piece.mesh)
	for found: Node in node.find_children("*", "MultiMeshInstance3D", true, false):
		var many: MultiMeshInstance3D = found as MultiMeshInstance3D
		if many.multimesh == null or many.multimesh.mesh == null or not _shown(many):
			continue
		count += _mesh_triangles(many.multimesh.mesh) * _copies(many.multimesh)
	return count


static func _copies(many: MultiMesh) -> int:
	return many.instance_count if many.visible_instance_count < 0 else many.visible_instance_count


static func _mesh_triangles(mesh: Mesh) -> int:
	var made: ArrayMesh = mesh as ArrayMesh
	if made == null:
		return mesh.get_faces().size() / 3
	var total: int = 0
	for surface: int in made.get_surface_count():
		total += _surface_triangles(made, surface)
	return total


static func _surface_triangles(mesh: ArrayMesh, surface: int) -> int:
	var primitive: int = mesh.surface_get_primitive_type(surface)
	if primitive != Mesh.PRIMITIVE_TRIANGLES and primitive != Mesh.PRIMITIVE_TRIANGLE_STRIP:
		return 0
	var corners: int = _corner_count(mesh.surface_get_arrays(surface))
	if primitive == Mesh.PRIMITIVE_TRIANGLE_STRIP:
		return maxi(0, corners - 2)
	return corners / 3


static func _corner_count(arrays: Array) -> int:
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and not (indices as PackedInt32Array).is_empty():
		return (indices as PackedInt32Array).size()
	var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
	if vertices is PackedVector3Array:
		return (vertices as PackedVector3Array).size()
	return 0


static func _shown(piece: Node3D) -> bool:
	var at: Node = piece
	while at is Node3D:
		if not (at as Node3D).visible:
			return false
		at = at.get_parent()
	return true
