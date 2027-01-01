extends RefCounted
## Slice 849. Check the actual room, including repeats of the same glass and lamp,
## in room coordinates. A single box around the whole porch would enclose the exit.

const Props: GDScript = preload("res://tests/test_burrow_props.gd")
const Shells = preload("res://tests/test_pucker_props.gd")
const LIMIT: int = 40000
const FLOOR_BOTTOM: float = -0.05
# The glass wall of the porch stands low before the round door to the back room, which shows above it.
const PORCH_GLASS := AABB(Vector3(-6.3, -0.01, -7.01), Vector3(0.6, 2.4, 6.3))
# The south lamp's shade, bulb and end of the neck already hung over the hatch in this view.
const HATCH_LAMP := AABB(Vector3(-10.71, 2.28, 2.69), Vector3(1.02, 0.88, 0.62))
const COUNTS: Dictionary[String, int] = {
	"shell": 1, "porch": 1, "red_lamp": 2, "bay": 6, "cards": 1,
	"bench": 1, "stove": 1, "chair1": 1, "chair2": 1,
}


func test_one_set_of_art_and_the_same_meshes_on_return() -> String:
	var first: Dictionary[String, Mesh] = {}
	for visit: int in 2:
		var fault: String = await Props.new()._in_the_room(func(scene: WalkAreaScene) -> String:
			return _check_room(scene, first, visit == 0))
		if fault != "":
			return fault
	return ""


func _check_room(scene: WalkAreaScene, first: Dictionary[String, Mesh], measure: bool) -> String:
	var rooms: Array[Node] = scene.find_children("*", "BurrowEndRoom", true, false)
	if rooms.size() != 1:
		return "Found %d rooms." % rooms.size()
	var room := rooms[0] as BurrowEndRoom
	for kind: String in ["CollisionObject3D", "CollisionShape3D"]:
		if not room.find_children("*", kind, true, false).is_empty():
			return "The art added a %s." % kind
	var lights: String = Props.new()._lights_fault(scene)
	if lights != "":
		return lights

	var parts: Array[MeshInstance3D] = []
	var count: Dictionary[String, int] = {}
	for prop: BurrowEndProps in room.find_children("*", "BurrowEndProps", true, false):
		count[prop.id] = count.get(prop.id, 0) + 1
		var names: Array[String] = ["body"]
		for extra: String in BurrowEndProps.PARTS.get(prop.id, []):
			names.append(extra)
		if prop.find_children("*", "MeshInstance3D", true, false).size() != names.size():
			return "%s has missing or extra meshes." % prop.name
		for part: String in names:
			var piece := prop.get_node_or_null(part.to_pascal_case()) as MeshInstance3D
			if piece == null or piece != prop.parts.get(part) or piece.mesh != BurrowEndArt.mesh(prop.id, part):
				return "%s has no sculpted %s." % [prop.name, part]
			parts.append(piece)
	if count != COUNTS:
		return "Wrong number of pieces in Burrow End: %s." % [count]
	var glow: String = _glow_fault(room)
	if glow != "":
		return glow
	var stools: Array[Node] = room.find_children("Footstool*", "Node3D", false, false)
	if stools.size() != 2:
		return "Found %d footstools." % stools.size()
	for i: int in [1, 2]:
		var stool := room.get_node_or_null("Footstool%d/Body" % i) as MeshInstance3D
		if stool == null or stool.get_parent().get_child_count() != 1:
			return "Footstool %d needs one cushion mesh." % i
		parts.append(stool)

	# The second lamp gets an automatic name. Compare by parent and position
	# for those two, and use the full path for each of the six beds.
	for piece: MeshInstance3D in parts:
		var key: String = str(room.get_path_to(piece))
		if piece.get_parent().get_parent() == room.get_node("RedLamp"):
			key = "RedLamp/%s/%s" % [(piece.get_parent() as Node3D).position, piece.name]
		if not piece.is_visible_in_tree() or not piece.mesh is ArrayMesh or piece.mesh.get_surface_count() == 0:
			return "%s is missing or empty." % key
		if measure:
			if first.has(key):
				return "%s was drawn twice." % key
			first[key] = piece.mesh
		elif piece.mesh != first.get(key):
			return "%s did not reuse its mesh." % key
	return _geometry(scene, room, parts) if measure else ""


func _glow_fault(room: BurrowEndRoom) -> String:
	var lamps: Node = room.get_node("RedLamp")
	var bulbs: Array[Node] = lamps.find_children("Bulb", "MeshInstance3D", true, false)
	for light: OmniLight3D in lamps.find_children("*", "OmniLight3D", true, false):
		var match_at: int = bulbs.find_custom(func(bulb: MeshInstance3D) -> bool:
			return bulb.get_aabb().has_point(bulb.to_local(light.global_position)))
		if match_at < 0:
			return "No bulb around the red light at %s." % light.position
		bulbs.remove_at(match_at)
	if not bulbs.is_empty():
		return "A red bulb has no light."

	var stove := room.get_node("Stove") as BurrowEndProps
	var fire: MeshInstance3D = stove.parts["fire"]
	var body: MeshInstance3D = stove.parts["body"]
	var flames: PackedVector3Array = fire.transform * fire.mesh.get_faces()
	var iron: PackedVector3Array = body.transform * body.mesh.get_faces()
	var light_at: Vector3 = stove.to_local((room.get_node("StoveLight") as OmniLight3D).global_position)
	var probe := Shells.new()
	# Look between the bars on all four sides, from the ember light on its side.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var side := Vector3(x, 0, z)
			var window := Vector3(0, 0.58, 0.055) + side * 0.32
			var eye: Vector3 = light_at if x < 0 and z > 0 else window + side
			var way: Vector3 = eye.direction_to(window)
			if probe._gap(flames, eye, way) >= probe._gap(iron, eye, way):
				return "No fire visible from %s." % eye
	return ""


func _geometry(scene: WalkAreaScene, room: BurrowEndRoom, parts: Array[MeshInstance3D]) -> String:
	var back: Transform3D = room.global_transform.affine_inverse()
	var clear: Array[AABB] = [Props.CORNER, AABB(Vector3(-6.3, 0, -1), Vector3(0.6, 2, 2))]
	var clicks: Array[AABB] = []
	var keys: Array[String] = ["hatch"]
	for station: String in BurrowEnd.CELLS:
		keys.append("burrow_end:" + station)
	for key: String in keys:
		if not scene._interactions.has(key):
			return "Missing interaction %s." % key
		var click := scene._interactions[key][1] as Clickable
		if click == null or click.get_child_count() == 0:
			return "Missing click box for %s." % key
		var holder := click.get_child(0) as CollisionShape3D
		if holder == null or not holder.shape is BoxShape3D:
			return "%s needs a box." % key
		var size: Vector3 = (holder.shape as BoxShape3D).size
		if not size.is_equal_approx(Vector3(1.6, 2, 1.6)):
			return "%s has another click box." % key
		clicks.append(back * holder.global_transform * AABB(-size * 0.5, size))
	clear.append_array(clicks)
	# Keep the wall band from test_burrow_props. Check right down through the
	# floor so even a thin strip laid on CrawlGround would be caught.
	var half: float = WalkArea.CELL_M * 0.5 - Props.WALK_EDGE_M
	for z: int in scene.area.height():
		for x: int in scene.area.width():
			var cell := Vector2i(x, z)
			if not scene.area.is_solid(cell):
				var at: Vector3 = scene.area.cell_to_world(cell)
				clear.append(AABB(at + Vector3(-half, FLOOR_BOTTOM, -half), Vector3(half * 2, Props.HEAD_M - FLOOR_BOTTOM, half * 2)))

	var way: Vector3 = back.basis * scene.camera.global_basis.z
	if way.x <= 0 or way.y <= 0 or way.z <= 0:
		return "Expected the room camera above the open corner."
	if keys[-1] != "burrow_end:back_room":
		return "The glass is let off for the back room's door only, and that is the last click."
	# A press on the picture of the round door lands on its click box.
	var door: Vector3 = room.get_node("BackDoor").position + Vector3(0, 0.83, 0.1)
	if clicks[-1].intersects_segment(door, door + way * 3.0) == null:
		return "A press on the round door misses it."
	var total: int = 0
	for piece: MeshInstance3D in parts:
		var place: Transform3D = back * piece.global_transform
		var lamp: bool = piece.get_parent().get_parent() == room.get_node("RedLamp")
		var seen: Array[Material] = []
		for surface: int in piece.mesh.get_surface_count():
			var paint: Material = piece.get_active_material(surface)
			if paint == null or seen.has(paint):
				return "%s needs one surface per material." % room.get_path_to(piece)
			seen.append(paint)
			var arrays: Array = piece.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_NORMAL] == null:
				return "%s has no indices or normals." % room.get_path_to(piece)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var points: PackedVector3Array = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			if indices.is_empty() or indices.size() % 3 != 0 or points.size() != normals.size():
				return "%s has an incomplete surface." % room.get_path_to(piece)
			total += indices.size() / 3
			var problem: String = _faces(points, normals, indices, place.basis, clear, clicks, way, lamp)
			if problem != "":
				return "%s: %s" % [room.get_path_to(piece), problem]
	return "" if total < LIMIT else "Burrow End draws %d triangles." % total


func _faces(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		basis: Basis, clear: Array[AABB], clicks: Array[AABB], way: Vector3, lamp: bool) -> String:
	var axes: Array[Vector3] = [way.cross(Vector3.RIGHT), way.cross(Vector3.UP), way.cross(Vector3.BACK)]
	for i: int in points.size():
		var at: Vector3 = points[i]
		if not at.is_finite() or absf(at.x) > 13.0001 or absf(at.z) > 7.0001 or at.y < FLOOR_BOTTOM - 0.0001 or at.y > BurrowEndRoom.WALL_M:
			return "Outside the walls at %s." % at
		if not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
			return "Bad normal at %s." % at
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		var normal: Vector3 = basis * (normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]])
		if (c - a).cross(b - a).dot(normal) <= 0.0:
			return "Flat or reversed triangle at %s." % a
		var face: AABB = AABB(a, Vector3.ZERO).expand(b).expand(c)
		for box: AABB in clear:
			if box.intersects(face):
				return "The face at %s enters %s." % [a, box]
		for box: AABB in clicks:
			if face.end.x < box.position.x or face.end.y < box.position.y or face.end.z < box.position.z:
				continue
			if lamp and box == clicks[0] and HATCH_LAMP.encloses(face):
				continue
			if box == clicks[-1] and PORCH_GLASS.encloses(face):
				continue
			if _covers_click(box, axes, a, b, c):
				return "In front of the click at %s." % box.get_center()
	return ""


## The three pairs of parallel edges of a box seen by the orthographic camera.
## Require the whole triangle to clear at least one edge, including at the corners.
func _covers_click(box: AABB, axes: Array[Vector3], a: Vector3, b: Vector3, c: Vector3) -> bool:
	var center: Vector3 = box.get_center()
	for axis: Vector3 in axes:
		var radius: float = axis.abs().dot(box.size) * 0.5
		var pa: float = axis.dot(a - center)
		var pb: float = axis.dot(b - center)
		var pc: float = axis.dot(c - center)
		if minf(pa, minf(pb, pc)) > radius or maxf(pa, maxf(pb, pc)) < -radius:
			return false
	return true
