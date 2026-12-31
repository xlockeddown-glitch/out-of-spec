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
	if near_a == "":
		return ""
	return "%s and %s are %.2f m apart." % [near_a, near_b, near_m]


## Why `point` is inside a solid or hidden from `eye`, or "". `own` is the prop's bodies, left out.
## A ray that starts inside a shape hits nothing unless asked, so the point is tested on its own.
static func sight_problem(space: PhysicsDirectSpaceState3D, eye: Vector3, point: Vector3, own: Array[RID], mask: int) -> String:
	var inside: Dictionary = _ray(space, point, point + Vector3.UP, own, mask, true)
	if _began_inside(inside, point):
		var body: Object = inside.collider
		var depth: float = _depth_inside(space, eye, point, own, mask, body)
		return "The prompt point is %.2f m inside %s." % [depth, _name_of(body)]
	var blocked: Dictionary = _ray(space, eye, point, own, mask, false)
	if blocked.is_empty():
		return ""
	var gap: float = point.distance_to(blocked.position)
	if gap <= 0.05:
		return ""
	return "%s blocks the prompt point, %.2f m short." % [_name_of(blocked.collider), gap]


## Why the visible meshes under `node` have more than `most` triangles, or "".
static func triangle_problem(node: Node3D, most: int) -> String:
	var count: int = _triangles(node)
	if count > most:
		return "%s has %d triangles." % [node.name, count]
	return ""


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, own: Array[RID], mask: int, from_inside: bool) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = own
	query.collision_mask = mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.hit_from_inside = from_inside
	return space.intersect_ray(query)


static func _began_inside(hit: Dictionary, point: Vector3) -> bool:
	if hit.is_empty():
		return false
	var normal: Vector3 = hit.normal
	return normal.length() < 0.01 and point.distance_to(hit.position) < 0.05


static func _depth_inside(space: PhysicsDirectSpaceState3D, eye: Vector3, point: Vector3, own: Array[RID], mask: int, body: Object) -> float:
	var from: Vector3 = eye
	var span: Vector3 = point - eye
	var length: float = span.length()
	if length < 0.001:
		return 0.0
	var nudge: Vector3 = span / length * 0.05
	for _attempt: int in 8:
		var hit: Dictionary = _ray(space, from, point, own, mask, false)
		if hit.is_empty():
			return 0.0
		if hit.collider == body:
			return point.distance_to(hit.position)
		var next: Vector3 = hit.position + nudge
		if eye.distance_to(next) >= length:
			return 0.0
		from = next
	return 0.0


static func _name_of(body: Object) -> String:
	if body is Node:
		return (body as Node).name
	return "a solid"


static func _triangles(node: Node3D) -> int:
	var count: int = 0
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = found as MeshInstance3D
		if piece.mesh == null or not _shown(piece):
			continue
		count += _mesh_triangles(piece.mesh)
	for found: Node in node.find_children("*", "MultiMeshInstance3D", true, false):
		var many: MultiMeshInstance3D = found as MultiMeshInstance3D
		if many.multimesh == null or many.multimesh.mesh == null or not _shown(many):
			continue
		count += _mesh_triangles(many.multimesh.mesh) * _copies(many.multimesh)
	return count


## Drawn copies. Headless leaves the picture at the identity, so each copy is read from the multimesh.
static func _copies(many: MultiMesh) -> int:
	var copies: int = many.visible_instance_count
	if copies < 0:
		copies = many.instance_count
	var shown: int = 0
	for index: int in copies:
		var placed: Transform3D = many.get_instance_transform(index)
		if placed.origin.is_finite():
			shown += 1
	return shown


static func _mesh_triangles(mesh: Mesh) -> int:
	var total: int = 0
	for surface: int in mesh.get_surface_count():
		total += _surface_triangles(mesh, surface)
	return total


static func _surface_triangles(mesh: Mesh, surface: int) -> int:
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
