extends RefCounted
## Constance's room on a morning with Merritt at the window.

const Visit: GDScript = preload("res://tests/test_elevator_ui.gd")
const Shells: GDScript = preload("res://tests/test_cupboard_lockers_look.gd")
const ROOM: String = "elevator_top"
const LIMIT: int = 40000
const INSIDE := AABB(Vector3(-7, 0, -4), Vector3(14, ElevatorRoom.WALL_M, 8))
const LANDING := AABB(Vector3(-1.2, 0, -4), Vector3(2.4, 3, 0.5))
const STEPS := AABB(Vector3(-6.8, 0, 0.4), Vector3(0.5, 2.1, 1.2))


func test_one_shared_mesh_on_two_visits() -> String:
	var rooms := Visit.new()
	var seen: Array[Mesh] = []
	for visit: int in 2:
		var why: String = await rooms._in_room(ROOM, "top", func(scene: WalkAreaScene) -> String:
			var room: ElevatorRoom = scene._elevator
			var art := room.furniture.get_node_or_null(^"TopArt") as MeshInstance3D
			if art == null or not art.is_visible_in_tree() or not art.mesh is ArrayMesh:
				return "Missing top room art."
			if art.get_child_count() != 0 or room.find_children("TopArt*", "", true, false).size() != 1:
				return "Expected one top room mesh with no children."
			var copies: int = 0
			for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
				if part.mesh == art.mesh:
					copies += 1
			if copies != 1:
				return "The top room draws the same mesh %d times." % copies
			if room.find_children("*", "Light3D", true, false).size() != 4:
				return "The two room lights, lamp or sunrise changed."
			if room.find_children("*", "CollisionObject3D", true, false).size() != 6 \
					or room.find_children("*", "CollisionShape3D", true, false).size() != 6:
				return "Expected only the six original furniture solids."
			seen.append(art.mesh)
			return _check_art(scene, art) if visit == 0 else "")
		if why != "":
			return why
	if seen.size() != 2 or seen[0] != seen[1]:
		return "The top room did not reuse its mesh."
	# A cache hit alone would hide a random change in the drawing.
	var fresh := RoundKit.new()
	ElevatorTopArt._draw(fresh)
	var again: ArrayMesh = fresh.mesh()
	if again == null or again.get_surface_count() != 1 \
			or seen[0].surface_get_arrays(0) != again.surface_get_arrays(0):
		return "A fresh drawing changed the top room."
	return ""


func _surface(art: MeshInstance3D) -> String:
	if art.mesh.get_surface_count() != 1 or art.get_active_material(0) == null:
		return "The top room trim should share one finish."
	var arrays: Array = art.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if vertices.is_empty() or normals.size() != vertices.size():
		return "Missing top room vertices or normals."
	for normal: Vector3 in normals:
		if not normal.is_finite() or absf(normal.length() - 1.0) > 0.001:
			return "Bad top room normal %s." % normal
	return Shells.new()._closed(art)


func _check_art(scene: WalkAreaScene, art: MeshInstance3D) -> String:
	var why: String = _surface(art)
	if why != "":
		return why
	var faces: PackedVector3Array = art.global_transform * art.mesh.get_faces()
	if faces.is_empty() or faces.size() >= LIMIT * 3:
		return "Top room art has %d triangles." % (faces.size() / 3)
	var total: int = 0
	var things: ElevatorFloorProps = scene._elevator.furniture
	for part: MeshInstance3D in things.find_children("*", "MeshInstance3D", true, false):
		total += part.mesh.get_faces().size() / 3
	if total > 60000:
		return "Furniture and top room art total %d triangles." % total
	return _clearance(scene, faces)


## A triangle must fit entirely in the wall band or over one of the two
## existing solids. Testing only its corners would let it bridge a walkway.
func _clearance(scene: WalkAreaScene, faces: PackedVector3Array) -> String:
	var targets: Array[AABB] = []
	for shape: CollisionShape3D in scene._root.find_children("*", "CollisionShape3D", true, false):
		if not shape.get_parent() is Clickable:
			continue
		var box := shape.shape as BoxShape3D
		if box == null or not box.size.is_equal_approx(Vector3(1.6, 2, 1.6)):
			return "Unexpected click box at %s." % shape.global_position
		targets.append(shape.global_transform * AABB(-box.size * 0.5, box.size))
	if targets.size() != 8 or not scene._elevator_people.has("merritt"):
		return "Expected five stations, stairs, landing and Merritt."
	# Protect both lines of the written plate as well as the click below it.
	var writing := Vector3(1.0, 0.45, 0.003)
	targets.append(AABB(scene._elevator._plate_words.global_position - writing * 0.5, writing))
	var supports: Array[AABB] = []
	for title: String in ["SolidSunriseWindow", "SolidBed"]:
		var body: Node = scene._elevator.furniture.get_node(title)
		var shape := body.get_child(0) as CollisionShape3D
		var size: Vector3 = (shape.shape as BoxShape3D).size
		supports.append(shape.global_transform * AABB(-size * 0.5, size))
	var eye: Vector3 = scene.camera.global_basis.z
	var walls: AABB = INSIDE.grow(0.00001)
	var walk_edge: Vector3 = INSIDE.position + Vector3.ONE * Walker.RADIUS_M
	for i: int in range(0, faces.size(), 3):
		var bounds := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		if not walls.encloses(bounds) or bounds.position.y <= 0.03 \
				or bounds.intersects(LANDING) or bounds.intersects(STEPS):
			return "Art crosses a wall, the floor or a doorway at %s." % faces[i]
		if bounds.end.x > walk_edge.x and bounds.end.z > walk_edge.z:
			if not supports[0].encloses(bounds) and not supports[1].encloses(bounds):
				return "Art over the walking floor at %s." % faces[i]
		for target: AABB in targets:
			# Sweep the whole target towards the camera. Expand the triangle
			# bounds by half the box on each side so one ray covers every point.
			var swept := AABB(bounds.position - target.size * 0.5, bounds.size + target.size)
			if bounds.intersects(target) or swept.intersects_ray(target.get_center(), eye) != null:
				return "Art at %s covers the target at %s." % [faces[i], target.get_center()]
	return ""
