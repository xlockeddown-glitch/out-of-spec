extends RefCounted
## Sample the built geometry before the walker and HUD join the scene.

const SEEDS: Array[int] = [7, 73, 3804]
const DAYS: Array[int] = [1, 4, 19]
const CELL := PhobosDepth2.CELL_M
const WALL := PhobosDepth2.WALL_HEIGHT_M
const EPS := 0.0001


func _cell(p: Vector3) -> Vector2i:
	var origin: Vector3 = PhobosDepth2.cell_to_world(Vector2i.ZERO)
	return Vector2i(roundi((p.x - origin.x) / CELL), roundi((p.z - origin.z) / CELL))


func _open(grid: PackedStringArray, cell: Vector2i) -> bool:
	return Rect2i(0, 0, PhobosDepth2.WIDTH, PhobosDepth2.HEIGHT).has_point(cell) and grid[cell.y][cell.x] == "."


func _deck(seed_value: int, day: int) -> PhobosDeep2:
	var old: int = GameState.world_seed
	GameState.world_seed = seed_value
	var deck := PhobosDeep2.new()
	deck._build_deck(day)
	GameState.world_seed = old
	return deck


func _wall_cells(grid: PackedStringArray) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in grid.size():
		for x: int in grid[y].length():
			var cell := Vector2i(x, y)
			if _open(grid, cell):
				continue
			for step: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if _open(grid, cell + step):
					cells.append(cell)
					break
	return cells


func test_deck_shell_covers_every_floor_and_bulkhead() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			var deck := _deck(seed_value, day)
			var problem: String = _shell_problem(deck)
			if problem.is_empty():
				problem = _deck_colliders(deck)
			deck.free()
			if not problem.is_empty():
				return "Seed %d day %d. %s" % [seed_value, day, problem]
	return ""


func _shell_problem(deck: PhobosDeep2) -> String:
	var shells: Array[Node] = deck.find_children("DeckShell*", "MeshInstance3D", true, false)
	if shells.size() != 1 or shells[0].name != &"DeckShell":
		return "Expected one DeckShell."
	var shell := shells[0] as MeshInstance3D
	if not shell.visible or shell.mesh == null or shell.mesh.get_surface_count() != 1:
		return "DeckShell needs one visible surface."
	var area: Dictionary[Vector2i, float] = {}
	var peaks: Dictionary[Vector2i, float] = {}
	var faces: PackedVector3Array = shell.mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = shell.transform * faces[i]
		var b: Vector3 = shell.transform * faces[i + 1]
		var c: Vector3 = shell.transform * faces[i + 2]
		var cell: Vector2i = _cell((a + b + c) / 3.0)
		var up: float = (c - a).cross(b - a).y
		if up > 0.0 and maxf(absf(a.y), maxf(absf(b.y), absf(c.y))) <= 0.05:
			area[cell] = float(area.get(cell, 0.0)) + up * 0.5
		peaks[cell] = maxf(peaks.get(cell, 0.0), a.y)
	var grid: PackedStringArray = deck.layout_data["grid"]
	for y: int in grid.size():
		for x: int in grid[y].length():
			var cell := Vector2i(x, y)
			# Count upward plate area, not the backing sheet down in the seams.
			if grid[y][x] == "." and float(area.get(cell, 0.0)) < CELL * CELL * 0.45:
				return "Missing floor near y 0 at %s." % cell
	for cell: Vector2i in _wall_cells(grid):
		var height: float = 0.75 if cell.y == grid.size() - 1 else WALL
		if absf(float(peaks.get(cell, 0.0)) - height) > 0.09:
			return "Missing or wrong-height bulkhead at %s." % cell
	return ""


func _deck_colliders(deck: PhobosDeep2) -> String:
	var size := Vector3(PhobosDepth2.WIDTH * CELL, 0, PhobosDepth2.HEIGHT * CELL)
	var expected: Array[AABB] = [AABB(-size * 0.5 - Vector3.ONE, size + Vector3(2, 1, 2))]
	var block := Vector3(CELL, WALL, CELL)
	for cell: Vector2i in _wall_cells(deck.layout_data["grid"]):
		expected.append(AABB(PhobosDepth2.cell_to_world(cell) - Vector3(1, 0, 1) * CELL * 0.5, block))
	return _colliders(deck, expected)


func _tunnel_colliders(tunnel: PhobosServiceTunnel) -> String:
	var x: float = PhobosServiceTunnel.HALF_LENGTH_M
	var z: float = PhobosServiceTunnel.HALF_WIDTH_M
	var h: float = PhobosServiceTunnel.WALL_HEIGHT_M
	var thickness: float = 0.8
	var expected: Array[AABB] = [AABB(Vector3(-x - 1.0, -1.0, -z - thickness), Vector3(2.0 * (x + 1.0), 1.0, 2.0 * (z + thickness)))]
	for side: float in [-1.0, 1.0]:
		var long_wall := Vector3(x * 2.0 + 1.0, h, thickness)
		var end_wall := Vector3(thickness, h, z * 2.0 + 1.2)
		expected.append(AABB(Vector3(0, h * 0.5, side * (z + thickness * 0.5)) - long_wall * 0.5, long_wall))
		expected.append(AABB(Vector3(side * (x + thickness * 0.5), h * 0.5, 0) - end_wall * 0.5, end_wall))
	return _colliders(tunnel, expected)


func _relative(node: Node3D, root: Node3D) -> Transform3D:
	var pose := Transform3D.IDENTITY
	while node != root:
		pose = node.transform * pose
		node = node.get_parent() as Node3D
	return pose


func _colliders(root: Node3D, expected: Array[AABB]) -> String:
	for body: StaticBody3D in root.find_children("*", "StaticBody3D", true, false):
		var shapes: Array[Node] = body.find_children("*", "CollisionShape3D", true, false)
		if body.collision_layer != 1 or shapes.size() != 1:
			return "Wrong layer or shape count on %s." % body.name
		var shape := shapes[0] as CollisionShape3D
		var box := shape.shape as BoxShape3D
		if shape.disabled or box == null:
			return "Expected a solid box on %s." % body.name
		var actual: AABB = _relative(shape, root) * AABB(-box.size * 0.5, box.size)
		var match_at: int = -1
		for i: int in expected.size():
			if expected[i].is_equal_approx(actual):
				match_at = i
				break
		if match_at < 0:
			return "Unexpected collider %s." % actual
		expected.remove_at(match_at)
	return "" if expected.is_empty() else "Missing collider %s." % expected[0]


func test_dressing_leaves_finds_landing_and_doorways_clear() -> String:
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			var deck := _deck(seed_value, day)
			var problem: String = _clearance(deck)
			if problem.is_empty():
				problem = _hangs_on_the_wall(deck)
			deck.free()
			if not problem.is_empty():
				return "Seed %d day %d. %s" % [seed_value, day, problem]
	return ""


func _clearance(deck: PhobosDeep2) -> String:
	var grid: PackedStringArray = deck.layout_data["grid"]
	var reserved: Array[Vector2i] = [PhobosDepth2.LIFT_CELL, PhobosDepth2.START_CELL]
	for find: Dictionary in deck.layout_data["finds"]:
		reserved.append(find["cell"])
	var root: Node3D = deck._deck_root
	var mounts: Dictionary[Vector2i, bool] = {}
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part.name == &"DeckShell" or root.get_node("Finds").is_ancestor_of(part) or root.get_node("LiftUpProp").is_ancestor_of(part):
			continue
		var pose: Transform3D = _relative(part, root)
		for vertex: Vector3 in part.mesh.get_faces():
			var p: Vector3 = pose * vertex
			var cell: Vector2i = _cell(p)
			if cell in reserved:
				return "Dressing at %s overlaps a find or landing." % p
			if p.y <= 0.03 + EPS:
				continue
			# Above the paint, only shallow fixtures backed by a solid north wall are safe.
			if not _open(grid, cell) or _open(grid, cell + Vector2i.UP):
				return "Raised dressing in a doorway or off the floor at %s." % p
			var depth: float = p.z - PhobosDepth2.cell_to_world(cell).z + CELL * 0.5
			if depth < 0.05 - EPS or depth > 0.25 + EPS:
				return "Wall fitting at %s projects %.3f meters." % [p, depth]
			mounts[cell] = true
	if mounts.size() < PhobosDepth2.ROOM_SLOTS.size() + 1:
		return "Missing room fittings."
	return ""


## A bulkhead's free corners are rounded away, so the wall must still be close behind the outer edges of what hangs
## on it. Measured on the drawn shell.
func _hangs_on_the_wall(deck: PhobosDeep2) -> String:
	var fittings: MeshInstance3D = deck._deck_root.get_node("WallFittings")
	var shell: MeshInstance3D = deck._deck_root.get_node("DeckShell")
	var pose: Transform3D = _relative(fittings, deck._deck_root)
	var edges: Dictionary[Vector2i, Array] = {}
	for vertex: Vector3 in fittings.mesh.get_faces():
		var p: Vector3 = pose * vertex
		var cell: Vector2i = _cell(p)
		if not edges.has(cell):
			edges[cell] = [p, p]
		elif p.x < (edges[cell][0] as Vector3).x:
			edges[cell][0] = p
		elif p.x > (edges[cell][1] as Vector3).x:
			edges[cell][1] = p
	var points: Array[Vector3] = []
	for cell: Vector2i in edges:
		points.append(edges[cell][0])
		points.append(edges[cell][1])
	var behind: Array[float] = []
	behind.resize(points.size())
	behind.fill(INF)
	var faces: PackedVector3Array = shell.mesh.get_faces()
	var at: Transform3D = _relative(shell, deck._deck_root)
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = at * faces[i]
		var b: Vector3 = at * faces[i + 1]
		var c: Vector3 = at * faces[i + 2]
		for j: int in points.size():
			var p: Vector3 = points[j]
			if absf(a.z - p.z) > CELL or minf(a.x, minf(b.x, c.x)) > p.x or maxf(a.x, maxf(b.x, c.x)) < p.x:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(p, Vector3.FORWARD, a, b, c)
			if hit is Vector3:
				behind[j] = minf(behind[j], p.z - (hit as Vector3).z)
	for j: int in points.size():
		# How far the drawn wall has already curved away from its flat face there.
		var curved: float = behind[j] - (points[j].z - PhobosDepth2.cell_to_world(_cell(points[j])).z + CELL * 0.5)
		if curved > 0.05:
			return "The wall is %.2f m further back than its flat face behind the fitting's edge at %s." % [curved, points[j]]
	return ""


## Every room piece, flip and corridor shift, with two finds in each room lying under its bulkheads, where a
## fitting would like to go: there is still a wall and two whole plates left for the dressing.
func test_every_room_shape_can_be_dressed() -> String:
	for piece: int in PhobosDepth2.PIECES.size():
		for flip: int in 2:
			for shift: int in 4:
				var picks: Array[int] = [piece, piece, piece]
				var flips: Array[int] = [flip, flip, flip]
				var data: Dictionary = PhobosDepth2.layout_from(1, picks, flips, shift % 2, floori(shift * 0.5))
				var grid: PackedStringArray = data["grid"]
				var finds: Array = []
				for room: Rect2i in data["rooms"]:
					var cells: Array[Vector2i] = ZoneDepth.floor_cells(grid, room)
					cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return not _open(grid, a + Vector2i.UP) and _open(grid, b + Vector2i.UP))
					finds.append({"cell": cells[0]})
					finds.append({"cell": cells[1]})
				data["finds"] = finds
				var deck := PhobosDeep2.new()
				deck._deck_root = Node3D.new()
				deck.add_child(deck._deck_root)
				for title: String in ["Finds", "LiftUpProp"]:
					var empty := Node3D.new()
					empty.name = title
					deck._deck_root.add_child(empty)
				deck.layout_data = data
				deck._dress_rooms(1)
				var problem: String = "The dressing was not finished."
				if deck._deck_root.has_node("FloorPaint") and deck._deck_root.has_node("WallFittings"):
					problem = _clearance(deck)
				deck.free()
				if not problem.is_empty():
					return "Piece %d flip %d shift %d. %s" % [piece, flip, shift, problem]
	return ""


func _dressing(day: int) -> Array:
	var deck := _deck(SEEDS[0], day)
	var snapshot: Array = []
	for title: String in ["FloorPaint", "WallFittings"]:
		var part := deck._deck_root.get_node(title) as MeshInstance3D
		var data: Array = part.mesh.surface_get_arrays(0)
		snapshot.append([part.transform, data[Mesh.ARRAY_VERTEX], data[Mesh.ARRAY_COLOR]])
	deck.free()
	return snapshot


func test_dressing_repeats_only_for_the_same_day() -> String:
	var first: Array = _dressing(DAYS[0])
	if first != _dressing(DAYS[0]):
		return "The same day gave different paint or fittings."
	if first == _dressing(DAYS[1]):
		return "The dressing did not change overnight."
	return ""


## Count surfaces as draws, including indexed models. The same daily finds can be
## collected independently of the room art, so track both totals.
func _cost(root: Node) -> Vector2i:
	var cost := Vector2i.ZERO
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		cost.x += part.mesh.get_surface_count()
		cost.y += floori(part.mesh.get_faces().size() / 3.0)
	return cost


## Sheet writes a clockwise triangle list. Check every generated station surface.
func _winding(root: Node, paths: Array[String]) -> String:
	for path: String in paths:
		var part := root.get_node_or_null(NodePath(path)) as MeshInstance3D
		if part == null or part.mesh == null or part.mesh.get_surface_count() != 1:
			return "Missing or split sheet %s." % path
		var data: Array = part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		if points.is_empty() or normals.size() != points.size():
			return "Missing positions or normals on %s." % path
		for i: int in range(0, points.size(), 3):
			var front: Vector3 = (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
			if front.dot(normals[i] + normals[i + 1] + normals[i + 2]) <= 0.0:
				return "Backwards or collapsed face on %s near %s." % [path, points[i]]
	return ""


func test_deck_draws_triangles_and_front_faces() -> String:
	var old: int = GameState.world_seed
	var peak_one := Vector2i.ZERO
	var peak_two := Vector2i.ZERO
	var largest_increase: int = 0
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			var first := PhobosDeep.new()
			GameState.world_seed = seed_value
			first._build_deck(day)
			GameState.world_seed = old
			var second := _deck(seed_value, day)
			var one: Vector2i = _cost(first)
			var two: Vector2i = _cost(second)
			peak_one = peak_one.max(one)
			peak_two = peak_two.max(two)
			var fixed_one: Vector2i = one - _cost(first._deck_root.get_node("Finds"))
			var fixed_two: Vector2i = two - _cost(second._deck_root.get_node("Finds"))
			largest_increase = maxi(largest_increase, fixed_two.y - fixed_one.y)
			var problem: String = _winding(second._deck_root, ["DeckShell", "FloorPaint", "WallFittings", "LiftUpProp/Cage"])
			first.free()
			second.free()
			if not problem.is_empty():
				return problem
			if fixed_two.x > fixed_one.x or fixed_two.y > fixed_one.y + 6000:
				return "Seed %d day %d, scenery draws and triangles %s above deck 1 %s." % [seed_value, day, fixed_two, fixed_one]
	print("Largest increase in fixed scenery, %d triangles" % largest_increase)
	print("Peak deck draws and triangles including finds, deck 1 %s, deck 2 %s" % [peak_one, peak_two])
	if peak_two.x > peak_one.x or peak_two.y > peak_one.y + 6000:
		return "Peak deck 2 cost %s above deck 1 %s." % [peak_two, peak_one]
	return ""


func _walkway(tunnel: PhobosServiceTunnel) -> String:
	var span: float = PhobosServiceTunnel.HALF_LENGTH_M - 0.12
	var bars: Dictionary[int, bool] = {}
	for part: MeshInstance3D in tunnel.find_children("*", "MeshInstance3D", true, false):
		if tunnel.get_node("Strays").is_ancestor_of(part):
			continue
		var pose: Transform3D = _relative(part, tunnel)
		for vertex: Vector3 in part.mesh.get_faces():
			var p: Vector3 = pose * vertex
			if absf(p.x) > span or absf(p.z) > ServiceTunnelLook.WALK_HALF_M:
				continue
			if p.y > 0.03 + EPS:
				return "Walkway obstructed at %s." % p
			if absf(p.y) <= 0.03 and absf(p.z) < ServiceTunnelLook.WALK_HALF_M - 0.1:
				bars[floori(p.x)] = true
	for x: int in range(ceili(-span), floori(span)):
		if not bars.has(x):
			return "Missing walkway near x %d." % x
	return ""


## People and finds stand on the whole floor from wall to wall, the side channels too, so some drawn floor must be
## near their feet everywhere. Fields of 20 cm, which every grate's gaps are narrower than.
func _floor_underfoot(tunnel: PhobosServiceTunnel) -> String:
	const FIELD := 0.2
	var drawn: Dictionary[Vector2i, bool] = {}
	for part: MeshInstance3D in tunnel.find_children("*", "MeshInstance3D", true, false):
		if tunnel.get_node("Strays").is_ancestor_of(part):
			continue
		var pose: Transform3D = _relative(part, tunnel)
		var faces: PackedVector3Array = part.mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			var box := AABB(pose * faces[i], Vector3.ZERO).expand(pose * faces[i + 1]).expand(pose * faces[i + 2])
			if box.position.y < -0.02 or box.end.y > 0.03 + EPS:
				continue
			for x: int in range(floori(box.position.x / FIELD), floori(box.end.x / FIELD) + 1):
				for z: int in range(floori(box.position.z / FIELD), floori(box.end.z / FIELD) + 1):
					drawn[Vector2i(x, z)] = true
	for spot: Vector3 in PhobosServiceTunnel.STRAY_SPOTS:
		if not drawn.has(Vector2i(floori(spot.x / FIELD), floori(spot.z / FIELD))):
			return "No floor is drawn under the stray spot %s." % spot
	var far := Vector2i(floori((PhobosServiceTunnel.HALF_LENGTH_M - 0.3) / FIELD), floori((PhobosServiceTunnel.HALF_WIDTH_M - 0.2) / FIELD))
	for x: int in range(-far.x, far.x):
		for z: int in range(-far.y, far.y):
			if not drawn.has(Vector2i(x, z)):
				return "No floor is drawn at %.1f, %.1f." % [x * FIELD, z * FIELD]
	return ""


## The mouse picks along the camera's own line of sight. Nothing solid that takes the mouse may stand in it.
func _in_the_mouses_way(tunnel: PhobosServiceTunnel, at: Vector3) -> String:
	var eye: Vector3 = at + tunnel.camera.global_basis.z * 40.0
	for body: StaticBody3D in tunnel.find_children("*", "StaticBody3D", true, false):
		if not body.input_ray_pickable:
			continue
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var into: Transform3D = shape.global_transform.affine_inverse()
			if AABB(-size * 0.5, size).intersects_segment(into * eye, into * at):
				return String(body.name)
	return ""


func _clickable(click: Clickable, at: Vector3) -> bool:
	if click == null or not click.enabled or not click.visible or not click.input_ray_pickable or click.collision_layer != 8:
		return false
	if click.clicked.get_connections().is_empty():
		return false
	for shape: CollisionShape3D in click.find_children("*", "CollisionShape3D", true, false):
		if not shape.disabled and shape.shape is BoxShape3D:
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var bounds := AABB(-size * 0.5, size)
			if bounds.has_point(shape.global_transform.affine_inverse() * at):
				return true
	return false


func _targets(tunnel: PhobosServiceTunnel) -> String:
	if not tunnel.get_viewport().physics_object_picking:
		return "Viewport picking is off."
	if not _clickable(tunnel.ladder_click, PhobosServiceTunnel.LADDER_AT + Vector3.UP):
		return "Cannot click the ladder."
	if not _clickable(tunnel.deep_hatch_click, PhobosServiceTunnel.DEEP_HATCH_AT + Vector3.UP * 0.1):
		return "Cannot click the hatch."
	if tunnel.stray_clicks.size() != PhobosServiceTunnel.STRAY_COUNT:
		return "Missing stray click target."
	for i: int in tunnel.stray_clicks.size():
		if not _clickable(tunnel.stray_clicks[i], tunnel.stray_nodes[i].global_position + Vector3.UP * 0.1):
			return "Cannot click stray %d." % i
	var aims: Array[Vector3] = [PhobosServiceTunnel.LADDER_AT + Vector3.UP, PhobosServiceTunnel.DEEP_HATCH_AT + Vector3.UP * 0.1]
	for spot: Vector3 in PhobosServiceTunnel.STRAY_SPOTS:
		aims.append(spot + Vector3.UP * 0.1)
	for aim: Vector3 in aims:
		var blocker: String = _in_the_mouses_way(tunnel, aim)
		if not blocker.is_empty():
			return "%s takes the click meant for %s." % [blocker, aim]
	return ""


func test_tunnel_walkway_colliders_lamps_and_clicks() -> String:
	var tunnel := PhobosServiceTunnel.new()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var picking: bool = root.physics_object_picking
	var arrival: bool = PhobosServiceTunnel.arrive_at_deep_hatch
	root.add_child(tunnel)
	var problem: String = _targets(tunnel)
	root.remove_child(tunnel)
	tunnel.free()
	root.physics_object_picking = picking
	PhobosServiceTunnel.arrive_at_deep_hatch = arrival
	if not problem.is_empty():
		return problem
	tunnel = PhobosServiceTunnel.new()
	tunnel._build_world()
	var lamps: Array[Node] = tunnel.find_children("*", "Light3D", true, false)
	if lamps.size() > 2:
		problem = "Too many conduit lamps."
	for lamp: Light3D in lamps:
		if lamp.shadow_enabled:
			problem = "Conduit lamp casts shadows."
	if problem.is_empty():
		problem = _tunnel_colliders(tunnel)
	if problem.is_empty():
		problem = _walkway(tunnel)
	if problem.is_empty():
		problem = _floor_underfoot(tunnel)
	tunnel.free()
	return problem


func test_tunnel_draws_triangles_and_front_faces() -> String:
	var tunnel := PhobosServiceTunnel.new()
	tunnel._build_world()
	var cost: Vector2i = _cost(tunnel)
	var fixed: Vector2i = cost - _cost(tunnel.get_node("Strays"))
	var problem: String = _winding(tunnel, ["TunnelShell", "PipesAndVents", "VentLight", "StationSign/Frame",
			"TunnelMouthDetail/Collar", "LadderProp/Rails", "DeepHatchProp/Wheel"])
	var coats: Array[Vector2i] = []
	for stray: Node3D in tunnel.stray_nodes:
		coats.append(_cost(stray))
	tunnel.free()
	print("Tunnel draws and triangles including strays %s" % cost)
	# Keep the old scenery allowance, taking out three spiders of thirteen boxes each.
	# The plush coats replace 468 triangles with 11,604, but take only three draws.
	if fixed.x >= 34 + 26 + 2 + 7 + 11 + 3 or fixed.y > 14000 - 3 * 13 * 12 or cost.y > 24996:
		return "Tunnel over budget at %s draws and triangles." % cost
	for coat: Vector2i in coats:
		if coat.x != 1 or coat.y > 4000:
			return "Stray over budget at %s draws and triangles." % coat
	if cost.x - fixed.x != 3:
		return "Tunnel over budget at %s draws and triangles." % cost
	return problem


func test_build_time_with_headroom_for_slow_hosts() -> String:
	ServiceTunnelLook._fixed.clear()
	DeepDeckLook._made.clear()
	var best_deck: int = 1000000
	var best_tunnel: int = 1000000
	for i: int in 4:
		var start: int = Time.get_ticks_usec()
		var deck := _deck(SEEDS[0], DAYS[0])
		var deck_us: int = Time.get_ticks_usec() - start
		deck.free()
		start = Time.get_ticks_usec()
		var tunnel := PhobosServiceTunnel.new()
		tunnel._build_world()
		var tunnel_us: int = Time.get_ticks_usec() - start
		tunnel.free()
		if i == 0:
			print("First build in microseconds, deck %d, tunnel %d" % [deck_us, tunnel_us])
			if deck_us > 500000 or tunnel_us > 200000:
				return "Slow first build, deck %d, tunnel %d microseconds." % [deck_us, tunnel_us]
		else:
			best_deck = mini(best_deck, deck_us)
			best_tunnel = mini(best_tunnel, tunnel_us)
	print("Repeat build in microseconds, deck %d, tunnel %d" % [best_deck, best_tunnel])
	if best_deck > 30000 or best_tunnel > 12000:
		return "Slow return visit, deck %d, tunnel %d microseconds." % [best_deck, best_tunnel]
	return ""
