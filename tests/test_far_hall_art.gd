extends RefCounted
## Measure the decor builders in the tree without starting the rooms or a farm.

const VALLES := VallesDepth.ZONE
const OLYMPUS := OlympusDepth.ZONE
const POLAR := PolarDepth.ZONE
const WALL_PIECES: Array[StringName] = [&"SampleLedge", &"LavaRoots", &"SnowCases"]
const LIMIT: int = 40000
const EPS: float = 0.001
const HATCH_RADIUS_M: float = 1.42


func test_all_hall_outlines() -> String:
	var held: int = GameState.world_seed
	var problem: String = ""
	for zone: String in [VALLES, OLYMPUS, POLAR]:
		for variant: int in ZoneDepth.HUB_PLANS:
			var value: int = 0
			while ZoneDepth.hub_variant(zone, value) != variant:
				value += 1
			GameState.world_seed = value
			problem = _hall(zone)
			if problem != "":
				problem = "%s plan %d. %s" % [zone, variant, problem]
				break
		if problem != "":
			break
	GameState.world_seed = held
	return problem


func _build(hub: Node) -> Node3D:
	var decor := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(decor)
	if hub is VallesHub:
		hub._decor = decor
		hub._build_hub_decor()
	elif hub is OlympusHub:
		hub._decor = decor
		hub._build_hub_decor()
		OlympusCrawl.build_hub_hatch(decor)
	elif hub is PolarHub:
		hub._decor = decor
		hub._build_hub_decor()
		PolarCrawl.build_hub_hatch(decor)
	return decor


func _hall(zone: String) -> String:
	var scene: PackedScene = load(SceneSwitcher.scene_for_zone(zone))
	var hub: Node = scene.instantiate()
	var first: Node3D = _build(hub)
	var second: Node3D = _build(hub)
	var problem: String = _check(zone, hub, first, second)
	first.free()
	second.free()
	hub.free()
	return problem


func _art(root: Node3D) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and node.mesh.get_surface_count() > 0 and node.mesh.surface_get_material(0) == RoundKit._material(RoundKit.MATTE):
			result.append(node)
	return result


func _check(zone: String, hub: Node, first: Node3D, second: Node3D) -> String:
	var expected: Array[StringName] = []
	var grid: PackedStringArray = ZoneDepth.grid_for(0, GameState.world_seed, 0, zone)
	var hatch: Vector3 = TunnelRock.at_in(grid, ZoneDepth.hub_hatch_cell(zone))
	var sign_at: Vector3
	var crawl: Vector3
	match zone:
		VALLES:
			expected.assign([&"FieldCore", &"FieldCore", &"FieldCore", &"SoftPost", &"SoftPost", &"CanyonGrille", &"SampleLedge"])
			sign_at = VallesDepth.sign_position()
			crawl = VallesCrawl.hub_position()
		OLYMPUS:
			expected.assign([&"ProppedBasalt", &"ProppedBasalt", &"LavaRoots", &"VentGrille"])
			sign_at = OlympusDepth.sign_position()
			crawl = OlympusCrawl.hub_position()
		POLAR:
			expected.assign([&"ColdBox", &"SnowCases"])
			sign_at = PolarDepth.sign_position()
			crawl = PolarCrawl.hub_position()
	var bodies: int = OlympusLook.hub_blocks(GameState.world_seed).size() if zone == OLYMPUS else 0
	for root: Node3D in [first, second]:
		if root.find_children("*", "CollisionObject3D", true, false).size() != bodies or root.find_children("*", "CollisionShape3D", true, false).size() != bodies:
			return "Only the original breakdown blocks should be solid."
		if root.find_children("*", "Light3D", true, false).size() != int(zone == OLYMPUS):
			return "Only the skylight should have a lamp."
	var art: Array[MeshInstance3D] = _art(first)
	var again: Array[MeshInstance3D] = _art(second)
	if art.size() != expected.size() or again.size() != expected.size():
		return "Expected %s once each. Got %d and %d pieces." % [expected, art.size(), again.size()]
	var clear: Array[Rect2] = _keep_clear(hub, zone, grid, sign_at)
	var wall_clear: Array[Rect2] = clear.duplicate()
	wall_clear.append_array(ZoneTrails.decor_footprints(zone, 0, {}, grid, GameState.world_seed))
	var triangles: int = 0
	for i: int in art.size():
		var node: MeshInstance3D = art[i]
		if node.name != expected[i] or again[i].name != node.name or node.mesh != again[i].mesh or node.global_transform != again[i].global_transform:
			return "Missing, moved or uncached %s." % expected[i]
		var problem: String = _mesh_problem(node)
		if problem != "":
			return "%s. %s" % [node.name, problem]
		var points: PackedVector3Array = node.global_transform * node.mesh.get_faces()
		triangles += points.size() / 3
		var wall: bool = node.name in WALL_PIECES
		# A shelf turns to face the aisle, so check its own foot.
		if not _seated(node.mesh.get_faces() if wall else points):
			return "%s has a raised or buried foot." % node.name
		problem = _shelf_problem(points, grid, wall_clear) if wall else _clearance(points, grid, clear, hatch)
		if problem != "":
			return "%s %s" % [node.name, problem]
		for p: Vector3 in points:
			if not _inside(node.name, i, p, grid, hatch, sign_at, crawl):
				return "%s adds something on the walk at %s." % [node.name, p]
	triangles = _hall_triangles(zone, triangles)
	print("%s hall art, %d triangles." % [zone, triangles])
	return "" if triangles < LIMIT else "Hall art exceeds the budget."


## Budget the depth markers with the Olympus hall. Every player uses the same mesh.
func _hall_triangles(zone: String, triangles: int) -> int:
	if zone != OLYMPUS:
		return triangles
	var root := Node3D.new()
	var marker: Node3D = OlympusLook.add_marker_beacon(root, Vector3.ZERO)
	for node: MeshInstance3D in _art(marker):
		triangles += node.mesh.get_faces().size() / 3 * CoopSession.MAX_PLAYERS
	root.free()
	return triangles


## Check for support under both ends, including the two shoes of the cold
## box and the loose tubes at the end of the row. Use the drawn span.
func _seated(points: PackedVector3Array, base: float = 0.0) -> bool:
	var left: float = INF
	var right: float = -INF
	var sole_left: float = INF
	var sole_right: float = -INF
	for p: Vector3 in points:
		if p.y < base - EPS:
			return false
		left = minf(left, p.x)
		right = maxf(right, p.x)
		if p.y <= base + EPS:
			sole_left = minf(sole_left, p.x)
			sole_right = maxf(sole_right, p.x)
	var margin: float = (right - left) * 0.22
	return sole_left <= left + margin and sole_right >= right - margin


## The fixed scene boxes (including any pick areas) are in the same world as
## the decor. The board, hatch, camp and door use proximity, with no click body.
func _keep_clear(hub: Node, zone: String, grid: PackedStringArray, sign_at: Vector3) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var world := hub.get_node("WorldView/WorldViewport/World") as Node3D
	for shape: CollisionShape3D in world.find_children("*", "CollisionShape3D", true, false):
		if shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var pose: Transform3D = shape.transform
			var parent: Node3D = shape.get_parent() as Node3D
			while parent != world:
				pose = parent.transform * pose
				parent = parent.get_parent() as Node3D
			var box: AABB = pose * AABB(-size * 0.5, size)
			out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	for at: Vector3 in [sign_at, TunnelRock.at_in(grid, Camp.CELLS[zone]), TunnelRock.at_in(grid, ZoneDepth.START_CELL)]:
		out.append(Rect2(at.x - 1.5, at.z - 1.5, 3, 3))
	if zone == VALLES:
		var door: Vector3 = ElevatorDoor.hub_position()
		out.append(Rect2(door.x - ElevatorDoor.WIDE_M * 0.5, door.z - 1.5, ElevatorDoor.WIDE_M, 6))
	elif zone == POLAR:
		var hut: Vector3 = PolarCrawl.hub_position()
		out.append(Rect2(hut.x - 1.5, hut.z - 1.5, 3, 3))
	return out


func test_faces_crossing_reserved_ground() -> String:
	var floor_grid := PackedStringArray(["...", "...", "..."])
	var rock_grid := PackedStringArray(["...", ".#.", "..."])
	var boxes: Array[Rect2] = [Rect2(-0.5, -0.5, 1, 1)]
	# All three corners are on open floor, outside even the middle cell.
	var span := PackedVector3Array([Vector3(-3, 0, 0), Vector3(3, 0, 0), Vector3(3, 0, 1)])
	if _clearance(span, floor_grid, boxes) == "" or _clearance(span, rock_grid, []) == "":
		return "A face can bridge a box or a rock cell."
	if _clearance(span, floor_grid, [], Vector3.ZERO) == "":
		return "An edge can cut across the way down."
	var cover := PackedVector3Array([Vector3(-4, 0, -3), Vector3(4, 0, -3), Vector3(0, 0, 4)])
	if _clearance(cover, floor_grid, boxes) == "":
		return "A face can swallow a whole box."
	var miss := PackedVector3Array([Vector3(-3, 0, 1), Vector3(1, 0, 3), Vector3(-3, 0, 3)])
	return _clearance(miss, rock_grid, [])


## Only test faces against obstacles within the piece's world bounds.
func _clearance(points: PackedVector3Array, grid: PackedStringArray, clear: Array[Rect2],
		hatch: Vector3 = Vector3.INF) -> String:
	var bounds := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		if not TunnelRock.holds_in(grid, p):
			return "crosses rock at %s." % p
		bounds = bounds.expand(p)
	var span := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	var areas: Array[Rect2] = []
	for area: Rect2 in clear:
		if area.intersects(span, true):
			areas.append(area)
	var first: Vector2i = AquiferDepth.cell_in(grid, bounds.position)
	var last: Vector2i = AquiferDepth.cell_in(grid, bounds.end)
	var size := Vector2.ONE * TunnelRock.CELL_M
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var at: Vector3 = TunnelRock.at_in(grid, Vector2i(x, y))
			if not TunnelRock.holds_in(grid, at):
				areas.append(Rect2(Vector2(at.x, at.z) - size * 0.5, size))
	var centre := Vector2(hatch.x, hatch.z)
	var near_hatch: bool = span.grow(HATCH_RADIUS_M).has_point(centre)
	if areas.is_empty() and not near_hatch:
		return ""
	for i: int in range(0, points.size(), 3):
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		var c := Vector2(points[i + 2].x, points[i + 2].z)
		for area: Rect2 in areas:
			if _overlaps(a, b, c, area):
				return "covers %s near %s." % [area, a]
		if near_hatch and _hits_hatch(a, b, c, centre):
			return "enters the way down near %s." % a
	return ""


## Separating axes of the box and the three edges. This also catches a
## vertical face whose projection is just a line through the box.
func _overlaps(a: Vector2, b: Vector2, c: Vector2, area: Rect2) -> bool:
	if not Rect2(a, Vector2.ZERO).expand(b).expand(c).intersects(area, true):
		return false
	for edge: Vector2 in [b - a, c - b, a - c]:
		var axis: Vector2 = edge.orthogonal()
		var middle: float = axis.dot(area.get_center())
		var half: float = axis.abs().dot(area.size) * 0.5
		var low: float = minf(axis.dot(a), minf(axis.dot(b), axis.dot(c)))
		var high: float = maxf(axis.dot(a), maxf(axis.dot(b), axis.dot(c)))
		if high < middle - half or low > middle + half:
			return false
	return true


func _hits_hatch(a: Vector2, b: Vector2, c: Vector2, centre: Vector2) -> bool:
	if (b - a).cross(c - a) != 0.0 and Geometry2D.point_is_inside_triangle(centre, a, b, c):
		return true
	var previous: Vector2 = c
	for point: Vector2 in [a, b, c]:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(centre, previous, point)
		if centre.distance_to(nearest) < HATCH_RADIUS_M:
			return true
		previous = point
	return false


## Existing non-solid landmarks retain only their own footprints.
func _inside(piece: StringName, index: int, p: Vector3, grid: PackedStringArray,
		hatch: Vector3, sign_at: Vector3, crawl: Vector3) -> bool:
	if piece == &"SoftPost" or piece == &"ProppedBasalt":
		var delta: Vector3 = p - hatch
		var offset: Vector3 = VallesHub.POST_OFFSET if piece == &"SoftPost" else OlympusHub.POST_OFFSET
		var half: float = 0.326 if piece == &"SoftPost" else 0.35
		var side: float = -1.0 if index == 3 or index == 0 else 1.0
		return absf(delta.x - side * offset.x) <= half and absf(delta.z - offset.z) <= half and p.y <= (1.601 if piece == &"SoftPost" else 2.401)
	if piece in WALL_PIECES:
		return true  # _shelf_problem() has measured it.
	if p.y >= 1.0:
		return false
	if piece == &"FieldCore":
		return Vector2(p.x - sign_at.x - 2.6 - index * 0.5, p.z - sign_at.z + 0.6).length() <= 0.12 + EPS
	if piece == &"ColdBox":
		var d: Vector3 = p - PolarDepth.centre_position()
		return absf(d.x) <= 1.0 and absf(d.z) <= 0.25
	return absf(p.x - crawl.x) <= 0.9 and absf(p.z - crawl.z) <= 0.9 and p.y < 0.27


## A shelf hangs on the landing's west wall: its back sunk in the rock, its front past the
## 0.7 m the drawn stone can bulge, and all of it above a walker's hat and the bob.
func _shelf_problem(points: PackedVector3Array, grid: PackedStringArray, clear: Array[Rect2]) -> String:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	if box.position.y < maxf(Walker.TALL_M, 2.0) or box.end.y >= 3.1:
		return "leaves its height, %.2f to %.2f." % [box.position.y, box.end.y]
	var face: float = TunnelRock.at_in(grid, FarHallArt.SHELF_CELL).x - TunnelRock.CELL_M * 0.5
	if box.position.x > face - 0.3 or box.end.x < face + 0.8 or box.end.x > face + 1.0:
		return "is not out from the wall, %.2f to %.2f at %.2f." % [box.position.x, box.end.x, face]
	for z: float in [box.position.z, box.end.z]:
		if TunnelRock.holds_in(grid, Vector3(face - 0.1, 0, z)) or not TunnelRock.holds_in(grid, Vector3(face + 0.9, 0, z)):
			return "runs past its wall at %.2f." % z
	var span := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	for area: Rect2 in clear:
		if area.intersects(span):
			return "hangs over %s." % area
	return ""


func _mesh_problem(node: MeshInstance3D) -> String:
	if not node.is_visible_in_tree() or not node.mesh is ArrayMesh or node.mesh.get_surface_count() == 0:
		return "Missing drawing."
	var seen: Array[Material] = []
	for surface: int in node.mesh.get_surface_count():
		var mat: Material = node.mesh.surface_get_material(surface)
		if mat == null or mat in seen:
			return "Missing or repeated finish."
		seen.append(mat)
		var data: Array = node.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		if points.is_empty() or normals.size() != points.size() or indices.is_empty() or indices.size() % 3 != 0:
			return "Incomplete surface."
		for j: int in points.size():
			if not points[j].is_finite() or not normals[j].is_finite() or absf(normals[j].length() - 1.0) > EPS:
				return "Invalid point or normal."
		var volume: float = 0
		for j: int in range(0, indices.size(), 3):
			var a: int = indices[j]
			var b: int = indices[j + 1]
			var c: int = indices[j + 2]
			var out: Vector3 = (points[c] - points[a]).cross(points[b] - points[a])
			if out.dot(normals[a] + normals[b] + normals[c]) <= 0:
				return "Face wound against its normals at %s." % points[a]
			volume += points[a].dot(out)
		if volume <= 0:
			return "Inside-out surface."
	return ""


func test_markers_are_shared_and_stay_on_the_old_feet() -> String:
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var problem: String = _markers(root)
	root.free()
	return problem


func _markers(root: Node3D) -> String:
	var shared: Mesh
	var triangles: int = 0
	var grid: PackedStringArray = ZoneDepth.grid_for(1, 1210, 1, OLYMPUS)
	for i: int in CoopSession.MAX_PLAYERS:
		var at: Vector3 = TunnelRock.at_in(grid, Vector2i(1 + i, 3))
		var marker: Node3D = OlympusLook.add_marker_beacon(root, at)
		var art: Array[MeshInstance3D] = _art(marker)
		if art.size() != 1 or art[0].name != &"SkylightLantern" or (shared != null and art[0].mesh != shared):
			return "A marker is missing, repeated or uncached."
		var problem: String = _mesh_problem(art[0])
		if problem != "":
			return problem
		shared = art[0].mesh
		var points: PackedVector3Array = art[0].global_transform * shared.get_faces()
		problem = _clearance(points, grid, [])
		if problem != "":
			return "Lantern %s" % problem
		for p: Vector3 in points:
			if p.y >= 1.0 or Vector2(p.x - at.x, p.z - at.z).length() > 0.35:
				return "A lantern leaves the old marker at %s." % p
		if not _seated(points):
			return "A lantern has a raised or buried foot."
		triangles += points.size() / 3
	if _hall_triangles(OLYMPUS, LIMIT - triangles) != LIMIT:
		return "The Olympus hall budget must include every marker exactly once."
	if not root.find_children("*", "CollisionObject3D", true, false).is_empty() or not root.find_children("*", "Light3D", true, false).is_empty():
		return "A marker added a body or lamp."
	return ""
