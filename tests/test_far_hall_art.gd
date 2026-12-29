extends RefCounted
## Measure the decor builders in the tree without starting the rooms or a farm.

const VALLES := VallesDepth.ZONE
const OLYMPUS := OlympusDepth.ZONE
const POLAR := PolarDepth.ZONE
const WALL_PIECES: Array[StringName] = [&"SampleLedge", &"LavaRoots", &"SnowCases"]
const LIMIT: int = 40000
const EPS: float = 0.001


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
	var other_props: Array[Rect2] = ZoneTrails.decor_footprints(zone, 0, {}, grid, GameState.world_seed)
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
		if not _seated(points):
			return "%s has a raised or buried foot." % node.name
		for p: Vector3 in points:
			if not TunnelRock.holds_in(grid, p):
				return "%s crosses rock at %s." % [node.name, p]
			for area: Rect2 in clear:
				if area.has_point(Vector2(p.x, p.z)):
					return "%s covers %s at %s." % [node.name, area, p]
			if Vector2(p.x - hatch.x, p.z - hatch.z).length() < 1.42:
				return "%s enters the way down at %s." % [node.name, p]
			if not _inside(node.name, i, p, grid, hatch, sign_at, crawl):
				return "%s adds something on the walk at %s." % [node.name, p]
			if node.name in WALL_PIECES:
				for other: Rect2 in other_props:
					if other.has_point(Vector2(p.x, p.z)):
						return "%s crosses the existing decor at %s." % [node.name, p]
	print("%s hall art, %d triangles." % [zone, triangles])
	return "" if triangles < LIMIT else "Hall art exceeds the budget."


## Check for support under both ends, including the two shoes of the cold
## box and the loose tubes at the end of the row. Use the drawn span.
func _seated(points: PackedVector3Array) -> bool:
	var left: float = INF
	var right: float = -INF
	var sole_left: float = INF
	var sole_right: float = -INF
	for p: Vector3 in points:
		if p.y < -EPS:
			return false
		left = minf(left, p.x)
		right = maxf(right, p.x)
		if p.y <= EPS:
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


## Existing non-solid landmarks retain only their own footprints. At head
## height only the two original posts may remain, inside their old shafts.
func _inside(piece: StringName, index: int, p: Vector3, grid: PackedStringArray,
		hatch: Vector3, sign_at: Vector3, crawl: Vector3) -> bool:
	if piece == &"SoftPost" or piece == &"ProppedBasalt":
		var delta: Vector3 = p - hatch
		var offset: Vector3 = VallesHub.POST_OFFSET if piece == &"SoftPost" else OlympusHub.POST_OFFSET
		var half: float = 0.326 if piece == &"SoftPost" else 0.35
		var side: float = -1.0 if index == 3 or index == 0 else 1.0
		return absf(delta.x - side * offset.x) <= half and absf(delta.z - offset.z) <= half and p.y <= (1.601 if piece == &"SoftPost" else 2.401)
	if p.y >= 1.0:
		return false
	if piece in WALL_PIECES:
		var cell: Vector2i = AquiferDepth.cell_in(grid, p)
		var face: float = TunnelRock.at_in(grid, cell).z - TunnelRock.CELL_M * 0.5
		return grid[cell.y - 1][cell.x] == "#" and p.z > face + 0.05 and p.z < face + Walker.RADIUS_M - 0.01
	if piece == &"FieldCore":
		return Vector2(p.x - sign_at.x - 2.6 - index * 0.5, p.z - sign_at.z + 0.6).length() <= 0.12 + EPS
	if piece == &"ColdBox":
		var d: Vector3 = p - PolarDepth.centre_position()
		return absf(d.x) <= 1.0 and absf(d.z) <= 0.25
	return absf(p.x - crawl.x) <= 0.9 and absf(p.z - crawl.z) <= 0.9 and p.y < 0.27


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
		for p: Vector3 in points:
			if not TunnelRock.holds_in(grid, p) or p.y >= 1.0 or Vector2(p.x - at.x, p.z - at.z).length() > 0.35:
				return "A lantern leaves the old marker at %s." % p
		if not _seated(points) or points.size() / 3 * CoopSession.MAX_PLAYERS >= LIMIT:
			return "Check marker seating and cost."
	if not root.find_children("*", "CollisionObject3D", true, false).is_empty() or not root.find_children("*", "Light3D", true, false).is_empty():
		return "A marker added a body or lamp."
	return ""
