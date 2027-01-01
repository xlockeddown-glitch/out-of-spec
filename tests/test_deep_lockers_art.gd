extends RefCounted
## Store has exactly one surface. Inspect the wall work in that surface separately
## from the lockers, parcels and other props in their own click targets.

const D := preload("res://scripts/world/deep_lockers.gd")
const Forms := preload("res://scripts/world/deep_locker_forms.gd")
const Art := preload("res://scripts/world/deep_lockers_art.gd")
var yard := preload("res://tests/test_maybe_yard.gd").new()


func test_chart_knots_clear_the_wood() -> String:
	var kit := RoundKit.new()
	Art.chart_frame(kit)
	var stiles := _chart_part(kit, Art.P.WOOD)
	var knots := _chart_part(kit, Art.LEATHER)
	for side: int in [-1, 1]:
		for i: int in 3:
			# Just off the center so the ray lands inside a face, clear of the tip vertex.
			var at := Vector3(side * 0.535 + 0.001, 0.32 + 0.54 * i + 0.1 * side, 1)
			var wood: Dictionary = stiles.intersect_ray(at, Vector3.FORWARD)
			var knot: Dictionary = knots.intersect_ray(at, Vector3.FORWARD)
			if wood.is_empty() or knot.is_empty() or knot.position.z < wood.position.z + 0.003:
				return "Missing or buried chart knot at %s." % at
	return ""


func _chart_part(kit: RoundKit, tint: Color) -> TriangleMesh:
	var faces := PackedVector3Array()
	for i: int in kit._points[RoundKit.MATTE].size():
		if kit._colors[RoundKit.MATTE][i] == tint:
			faces.append(kit._points[RoundKit.MATTE][i])
	var part := TriangleMesh.new()
	part.create_from_faces(faces)
	return part


func test_height_off_the_rock() -> String:
	var rock: TriangleMesh = BoxMesh.new().generate_triangle_mesh()
	if Art._height(rock, Vector3(2, 1, 0)) != 0.0:
		return "A missed rock sample should fall back to floor level."
	return ""


func test_the_store_and_its_shelves() -> String:
	return await yard._held(func() -> String:
		var scene: WalkAreaScene = yard._scene(D.ID)
		var why: String = _check(scene)
		scene.free()
		return why)


func _check(scene: WalkAreaScene) -> String:
	var room := scene._root.get_node_or_null("DeepLockersRoom") as DeepLockersRoom
	if not room or scene._root.find_children("Store", "MeshInstance3D", true, false).size() != 1:
		return "Expected one store."
	var store := room.get_node_or_null("Store") as MeshInstance3D
	if not store or store.transform != Transform3D.IDENTITY or store.get_child_count() != 0:
		return "Missing store or extra nodes on the art."
	if room.find_children("*", "CollisionObject3D", true, false).size() != 7 or room.find_children("*", "Light3D", true, false).size() != 4:
		return "Expected just the two ledges, five solid props and four lamps."
	var clicks: Array[AABB] = []
	for shape: CollisionShape3D in scene.find_children("*", "CollisionShape3D", true, false):
		if shape.get_parent() is Area3D:
			var box := shape.shape as BoxShape3D
			if not box:
				return "Changed a click shape."
			clicks.append(shape.global_transform * AABB(-box.size * 0.5, box.size))
	if clicks.size() != 15:
		return "Expected both exits, nine quest spots and four deposits."
	var parts: Array[Node] = room.find_children("*", "MeshInstance3D", true, false)
	if parts.size() != 9:
		return "Expected Store, Ladder, Dust and six parcels."
	var triangles: int = 0
	for part: MeshInstance3D in parts:
		if not part.mesh or part.mesh.get_surface_count() != 1 or part.mesh.get_faces().is_empty():
			return "Empty or split mesh on " + str(part.name)
		@warning_ignore("integer_division")
		triangles += part.mesh.get_faces().size() / 3
		var arrays: Array = part.mesh.surface_get_arrays(0)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if normals.size() != points.size():
			return "Missing normals on " + str(part.name)
		for normal: Vector3 in normals:
			if not normal.is_finite() or absf(normal.length() - 1.0) > 0.001:
				return "Bad normal on " + str(part.name)
	print("Deep Lockers art including all parcels: %d triangles." % triangles)
	if triangles >= 40000:
		return "Too many triangles in the store."
	var kit := RoundKit.new()
	kit.shares = true  # as the shared one was drawn
	room._store(kit)
	if store.mesh != RoundKit._made.get("deep_store") or kit.mesh().surface_get_arrays(0) != store.mesh.surface_get_arrays(0):
		return "A fresh store differs from the shared one."
	var parcel := RoundKit.new()
	parcel.shares = true
	Forms.parcel(parcel)
	var wrapped: Array = parcel.mesh().surface_get_arrays(0)
	for i: int in range(3, 9):
		var gift := room.get_node_or_null("Parcel%d" % i) as MeshInstance3D
		if not gift or gift.mesh != RoundKit._made.get("deep_parcel") or gift.mesh.surface_get_arrays(0) != wrapped:
			return "Changed wrapping on parcel %d." % i
	var floor_part := scene._root.get_node("CrawlGround") as MeshInstance3D
	var rock: TriangleMesh = floor_part.mesh.generate_triangle_mesh()
	var wall_kit := RoundKit.new()
	Forms.walls(wall_kit, scene.area, rock)
	var walls: ArrayMesh = wall_kit.mesh()
	if not walls or walls.get_surface_count() != 1:
		return "Missing wall art."
	var faces: PackedVector3Array = store.mesh.get_faces()
	var added: PackedVector3Array = walls.get_faces()
	var start: int = faces.size() - added.size()
	if added.is_empty() or start <= 0 or faces.slice(start) != added:
		return "The wall work is missing from Store."
	for i: int in start:
		if scene.area.char_at(scene.area.world_to_cell(faces[i])) == WalkArea.WALL:
			return "Extra wall art at %s." % faces[i]
	return _clearance(scene, added, clicks, rock)


func _clearance(scene: WalkAreaScene, faces: PackedVector3Array, clicks: Array[AABB], rock: TriangleMesh) -> String:
	var area: WalkArea = scene.area
	var map := Rect2i(0, 0, area.width(), area.height())
	var eye: Vector3 = scene.camera.global_basis.z
	var contacts: Dictionary[Vector2i, bool] = {}
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		# Check the span too. A plank with two safe ends can bridge a path.
		var bounds: AABB = AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.01)
		var first: Vector2i = area.world_to_cell(bounds.position)
		var last: Vector2i = area.world_to_cell(bounds.end)
		for z: int in range(first.y, last.y + 1):
			for x: int in range(first.x, last.x + 1):
				var cell := Vector2i(x, z)
				if not map.has_point(cell) or area.char_at(cell) != WalkArea.WALL:
					return "Wall art reaches outside the rock at %s." % cell
		for box: AABB in clicks:
			if bounds.intersects(box) or not _clear_view(a, b, c, box, eye):
				return "Wall art at %s covers the click at %s." % [a, box.get_center()]
		for j: int in 3:
			var p: Vector3 = faces[i + j]
			var hit: Dictionary = rock.intersect_ray(p + Vector3.UP * 4, Vector3.DOWN)
			if hit.is_empty():
				return "No wall below %s." % p
			var surface: Vector3 = hit.position
			if p.y < surface.y - 0.001:
				return "Wall art sinks into rock at %s." % p
			if absf(p.y - surface.y) < 0.001:
				contacts[area.world_to_cell(p)] = true
	# Three trestles, both ends of the three ceiling bays and both return pipes.
	for cell: Vector2i in [Vector2i(6, 6), Vector2i(6, 2), Vector2i(7, 5),
			Vector2i(2, 0), Vector2i(5, 0), Vector2i(8, 0), Vector2i(10, 0), Vector2i(0, 6), Vector2i(0, 3),
			Vector2i(14, 4), Vector2i(14, 7), Vector2i(0, 8)]:
		if not contacts.has(cell):
			return "No support seated on %s." % cell
	return ""


## The camera looks from positive X, Y and Z. Along -eye each axis gives an
## interval of distances inside the box. If the same two intervals miss at all
## three vertices, they also miss everywhere between them.
func _clear_view(a: Vector3, b: Vector3, c: Vector3, box: AABB, eye: Vector3) -> bool:
	var leave_a: Vector3 = (a - box.position) / eye
	var leave_b: Vector3 = (b - box.position) / eye
	var leave_c: Vector3 = (c - box.position) / eye
	var span: Vector3 = box.size / eye
	for axis: int in 3:
		if maxf(leave_a[axis], maxf(leave_b[axis], leave_c[axis])) < 0.0:
			return true
		for other: int in 3:
			if (leave_a[axis] - span[axis] > leave_a[other]
					and leave_b[axis] - span[axis] > leave_b[other]
					and leave_c[axis] - span[axis] > leave_c[other]):
				return true
	return false
