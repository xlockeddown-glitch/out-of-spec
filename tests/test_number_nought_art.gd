extends RefCounted

const N := preload("res://scripts/world/number_nought.gd")
const Art := preload("res://scripts/world/number_nought_art.gd")
const Cup := preload("res://tests/test_airing_cupboard.gd")
const Look := preload("res://tests/test_nought_walk_look.gd")
const LIMIT: int = 40000


func test_number_nought_art() -> String:
	var old: String = WalkAreaScene.area_id
	var arrival: Vector2i = WalkAreaScene.arrive_cell
	var saved: PackedScene = NumberNoughtRoom._scenery
	NumberNoughtRoom._scenery = null
	var scene: WalkAreaScene = Cup.new()._visit(N.ID)
	var why: String = _check(scene)
	scene.free()
	NumberNoughtRoom._scenery = saved
	WalkAreaScene.area_id = old
	WalkAreaScene.arrive_cell = arrival
	CoopWalkers.forget()
	return why


func _check(scene: WalkAreaScene) -> String:
	var room := scene._root.get_node_or_null("NumberNought/Scenery") as Node3D
	var cellars: int = 0
	for child: Node in scene._root.get_children():
		if child is NumberNoughtRoom: cellars += 1
	if room == null or cellars != 1 or room.get_parent().find_children("Scenery*", "Node3D", false, false).size() != 1:
		return "Expected one cellar."
	var part := room.get_node_or_null("Solid") as MeshInstance3D
	if part == null or not part.is_visible_in_tree() or part.mesh == null or part.mesh.get_surface_count() != 1:
		return "Expected one painted cellar mesh."
	if room.find_children("*", "MeshInstance3D", true, false).size() != 1:
		return "More than one batch of fixed fittings."
	if part.get_child_count() != 0 or room.find_children("*", "Light3D", true, false).size() != 3:
		return "The fittings brought extra nodes or changed the cellar lamps."
	# These three bodies belong to the room. The art has no body or click of its own.
	var bodies: Array[Node] = room.find_children("*", "CollisionObject3D", true, false)
	if bodies.size() != 3 or room.find_children("*", "CollisionShape3D", true, false).size() != 3:
		return "The fittings changed the cellar collision."
	for path: String in ["Tank/Solid", "Tank/Book/Solid", "Drum/Solid"]:
		if not bodies.has(room.get_node_or_null(path)):
			return "Missing original body " + path
	var faces: PackedVector3Array = part.global_transform * part.mesh.get_faces()
	if faces.is_empty() or faces.size() >= 3 * LIMIT:
		return "Cellar art has %d triangles." % (faces.size() / 3)
	var arrays: Array = part.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if normals.size() != points.size():
		return "Missing cellar normals."
	for n: Vector3 in normals:
		if not n.is_finite() or absf(n.length() - 1.0) > 0.001:
			return "Bad cellar normal at %s." % n
	var look := Look.new()
	var why: String = look._closed(part.mesh)
	if why != "": return why
	var drawn: Dictionary[Vector3, bool] = {}
	for p: Vector3 in part.global_transform * points:
		drawn[p] = true
		var cell: Vector2i = scene.area.world_to_cell(p)
		var floor_kind: String = scene.area.char_at(cell)
		if floor_kind != WalkArea.FLOOR and not (floor_kind == WalkArea.LEDGE and p.x >= 7 and p.x <= 11 and p.z >= 3 and p.z <= 7):
			return "A fitting passed through the rock at %s." % p
		# Only the rim of the brass mark extends past its post at ground level.
		if p.y <= 0.03 and Vector2(p.x + 6, p.z + 6).length() <= 0.491:
			continue
		if not look._old_cellar(p):
			return "New fitting on the walking floor at %s." % p
	why = _clearance(scene, room, faces, drawn)
	if why != "": return why
	return _repeat(scene.area, part.mesh)


func _clearance(scene: WalkAreaScene, room: Node3D, faces: PackedVector3Array, drawn: Dictionary[Vector3, bool]) -> String:
	var spots: Dictionary[String, Vector2i] = {"door:" + N.DOOR: N.LADDER, "door:" + N.ROPE: N.HOIST}
	for spot: String in N.CELLS:
		spots["nought:" + spot] = N.CELLS[spot]
	var screen := TriangleMesh.new()
	screen.create_from_faces(faces)
	var eye: Vector3 = scene.camera.global_basis.z
	var boxes: Array[AABB] = []
	for key: String in spots:
		if not scene._interactions.has(key): return "Missing click " + key
		var click: Clickable = scene._interactions[key][1]
		var shape := click.get_child(0) as CollisionShape3D
		if shape == null or not shape.shape is BoxShape3D: return "Lost the box for " + key
		var size: Vector3 = (shape.shape as BoxShape3D).size
		var box: AABB = shape.global_transform * AABB(-size * 0.5, size)
		var at: Vector3 = scene.area.cell_to_world(spots[key]) + Vector3.UP
		if key == "nought:tank": at.z -= 0.8
		if not box.get_center().is_equal_approx(at) or not box.size.is_equal_approx(Vector3(1.6, 2, 1.6)):
			return "Changed the click for " + key
		boxes.append(box)
		# Each target occupies its own box. Sample the view from its near face
		# through the whole room mesh, including both exits.
		for x: float in [-0.4, 0.0, 0.4]:
			for z: float in [-0.4, 0.0, 0.4]:
				var inside := at + Vector3(x, 0, z)
				var outside := inside + eye * 30
				var front: Vector3 = box.intersects_segment(outside, inside)
				if not screen.intersect_segment(front + eye * 0.003, outside).is_empty():
					return "Covered " + key
	# Isolate the added props from the targets in the merged surface.
	var walls := Art.new()
	walls.dress_walls(room.get_node("Shelf").position)
	var hoist := Art.new()
	hoist.hoist_trim(room.get_node("Drum").position)
	var trim := PackedVector3Array()
	for batch: Art in [walls, hoist]:
		var mesh: ArrayMesh = batch.mesh()
		if mesh == null or mesh.get_surface_count() != 1:
			return "Missing wall or hoist fittings."
		var corners: PackedVector3Array = mesh.get_faces()
		if corners.is_empty(): return "Empty wall or hoist fittings."
		trim.append_array(room.global_transform * corners)
	for i: int in range(0, trim.size(), 3):
		var bounds := AABB(trim[i], Vector3.ZERO)
		for j: int in 3:
			var p: Vector3 = trim[i + j]
			if not drawn.has(p): return "Missing fitting at %s." % p
			bounds = bounds.expand(p)
		# Sweep the whole click box toward the orthographic camera. Expanding
		# each triangle's bounds by the half-size lets one ray cover every edge.
		for box: AABB in boxes:
			var expanded := AABB(bounds.position - box.size * 0.5, bounds.size + box.size).grow(0.003)
			var center: Vector3 = box.get_center()
			if expanded.intersects_segment(center, center + eye * 30) != null:
				return "Fitting in front of or inside the click at %s." % center
	return ""


func _repeat(area: WalkArea, mesh: Mesh) -> String:
	var cached: Node3D = NumberNoughtRoom._fixed_scenery(area)
	var shared: bool = cached.get_node("Solid").mesh == mesh
	cached.free()
	if not shared: return "A second visit rebuilt the cellar mesh."
	NumberNoughtRoom._scenery = null
	var fresh: Node3D = NumberNoughtRoom._fixed_scenery(area)
	var other: Mesh = fresh.get_node("Solid").mesh
	fresh.free()
	if other == mesh or other.get_surface_count() != 1 or other.surface_get_arrays(0) != mesh.surface_get_arrays(0):
		return "Fresh cellar meshes differ."
	return ""
