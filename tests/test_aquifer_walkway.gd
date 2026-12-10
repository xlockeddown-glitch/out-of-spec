extends RefCounted
## Slice 279: the Aquifer hub's walkway, four decorative tiles on the dry east rim of the basin.
## Only the hub has them, they keep clear of the pool, the pump house, props and trails, and
## they have no collision.

const SEEDS: Array[int] = [1, 7, 42, 424242]
const DAY := 1
const AVOID_EDGE_M: float = 0.7  ## Gap from the tile's rotated rect edge to a prop or avoid point.
const ROUTE_EDGE_M: float = 0.4  ## Gap from the tile's rect edge to a hub route.


func _make_shell() -> FloodedAquifer:
	var aq := FloodedAquifer.new()
	aq._decor = Node3D.new()
	aq._decor.name = "AquiferDecor"
	aq.add_child(aq._decor)
	return aq


func _free(aq: FloodedAquifer) -> void:
	aq.free()


func _count_prefix(node: Node, prefix: String) -> int:
	var n: int = 1 if String(node.name).begins_with(prefix) else 0
	for child: Node in node.get_children():
		n += _count_prefix(child, prefix)
	return n


func _has_collision(node: Node) -> bool:
	if node is CollisionObject3D or node is CollisionShape3D:
		return true
	for child: Node in node.get_children():
		if _has_collision(child):
			return true
	return false


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Distance from a point to the nearest edge or inside of an axis-aligned rect (0 inside).
func _dist_to_rect(p: Vector2, rect: Rect2) -> float:
	var nearest := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
	return p.distance_to(nearest)


## Smallest distance from a segment to a rect, sampled every 5 cm.
func _segment_to_rect(a: Vector2, b: Vector2, rect: Rect2) -> float:
	var steps: int = maxi(1, ceili(a.distance_to(b) / 0.05))
	var best: float = INF
	for i: int in range(steps + 1):
		best = minf(best, _dist_to_rect(a.lerp(b, float(i) / float(steps)), rect))
	return best


## The box of a built tile in the decor's space, from its real meshes and transforms.
func _tile_box(tile: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in tile.find_children("*", "MeshInstance3D", true, false):
		var inner: Transform3D = mesh.transform
		var parent := mesh.get_parent() as Node3D
		while parent != null and parent != tile:
			inner = parent.transform * inner
			parent = parent.get_parent() as Node3D
		var fitted: AABB = tile.transform * (inner * mesh.get_aabb())
		box = fitted if first else box.merge(fitted)
		first = false
	return box


## Builds the hub and returns [shell, tiles by index]; null entries when a tile is missing.
func _built_tiles() -> Array:
	var aq: FloodedAquifer = _make_shell()
	aq._built_depth = 0
	aq._build_hub_decor()
	var tiles: Array = []
	for i: int in AquiferLook.WALKWAY_SPOTS.size():
		tiles.append(aq._decor.get_node_or_null("AquiferWalkway%d" % i))
	return [aq, tiles]


func test_the_hub_builds_at_least_three_walkway_tiles() -> String:
	var aq: FloodedAquifer = _make_shell()
	aq._built_depth = 0
	aq._build_hub_decor()
	var count: int = _count_prefix(aq._decor, "AquiferWalkway")
	var collides: bool = _has_collision(aq._decor)
	_free(aq)
	if count < 3:
		return "The hub built %d walkway tiles, wanted at least 3." % count
	if count != AquiferLook.WALKWAY_SPOTS.size():
		return "Built %d tiles for %d spots." % [count, AquiferLook.WALKWAY_SPOTS.size()]
	if collides:
		return "The hub decor, walkway included, must have no collision."
	return ""


func test_built_tiles_sit_at_their_spots_and_size_with_yaw() -> String:
	var built: Array = _built_tiles()
	var aq: FloodedAquifer = built[0]
	var problem: String = ""
	for i: int in AquiferLook.WALKWAY_SPOTS.size():
		var spot: Vector3 = AquiferLook.WALKWAY_SPOTS[i]
		var tile := built[1][i] as Node3D
		if tile == null:
			problem = "Tile %d was not built." % i
			break
		if not is_equal_approx(tile.position.x, spot.x) or not is_equal_approx(tile.position.z, spot.y):
			problem = "Tile %d is at x %.2f z %.2f, wanted %.2f %.2f." % [i, tile.position.x, tile.position.z, spot.x, spot.y]
			break
		if absf(fposmod(tile.rotation_degrees.y - spot.z, 360.0)) > 0.01 and absf(fposmod(tile.rotation_degrees.y - spot.z, 360.0) - 360.0) > 0.01:
			problem = "Tile %d yaw is %.1f, wanted %.1f." % [i, tile.rotation_degrees.y, spot.z]
			break
		var box: AABB = _tile_box(tile)
		var centre: Vector3 = box.get_center()
		if absf(box.position.y) > 0.01:
			problem = "Tile %d base is at y %.3f, wanted 0." % [i, box.position.y]
		elif absf(centre.x - spot.x) > 0.02 or absf(centre.z - spot.y) > 0.02:
			problem = "Tile %d centre is x %.2f z %.2f, wanted %.2f %.2f." % [i, centre.x, centre.z, spot.x, spot.y]
		elif absf(box.size.x - AquiferLook.WALKWAY_SIZE_M.z) > 0.02 or absf(box.size.z - AquiferLook.WALKWAY_SIZE_M.x) > 0.02 or absf(box.size.y - AquiferLook.WALKWAY_SIZE_M.y) > 0.02:
			problem = "Tile %d is %s m after yaw, wanted the long side along z (%.1f x %.1f x %.1f)." % [i, str(box.size), AquiferLook.WALKWAY_SIZE_M.z, AquiferLook.WALKWAY_SIZE_M.y, AquiferLook.WALKWAY_SIZE_M.x]
		if problem != "":
			break
	_free(aq)
	return problem


func test_tiles_keep_clear_of_the_pool_pump_house_props_and_trails() -> String:
	var grid: PackedStringArray = AquiferDepth.hub_grid()
	var pool: Rect2i = AquiferDepth.HUB_POOL
	var pool_lo: Vector3 = TunnelRock.at_in(grid, pool.position) - Vector3(TunnelRock.CELL_M, 0.0, TunnelRock.CELL_M) * 0.5
	var pool_hi: Vector3 = TunnelRock.at_in(grid, pool.end - Vector2i.ONE) + Vector3(TunnelRock.CELL_M, 0.0, TunnelRock.CELL_M) * 0.5
	var pool_rect := Rect2(Vector2(pool_lo.x, pool_lo.z), Vector2(pool_hi.x - pool_lo.x, pool_hi.z - pool_lo.z))
	var blocked: Array[Vector2i] = [AquiferDepth.PUMP_HOUSE_CELL]
	blocked.append_array(AquiferDepth.PUMP_ABUTMENTS)
	var avoid_sets: Array = []
	var route_sets: Array = []
	for world_seed: int in SEEDS:
		avoid_sets.append(ZoneTrails.avoid_points(AquiferDepth.ZONE, 0, world_seed, DAY))
		route_sets.append(ZoneTrails.routes(AquiferDepth.ZONE, 0, world_seed, DAY))
	var built: Array = _built_tiles()
	var aq: FloodedAquifer = built[0]
	var problem: String = ""
	for i: int in AquiferLook.WALKWAY_SPOTS.size():
		var tile := built[1][i] as Node3D
		if tile == null:
			problem = "Tile %d was not built." % i
			break
		var box: AABB = _tile_box(tile)
		var rect := Rect2(Vector2(box.position.x, box.position.z), Vector2(box.size.x, box.size.z))
		var label: String = "Tile %d at (%.2f, %.2f)" % [i, tile.position.x, tile.position.z]
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
			var cell := Vector2i(roundi(corner.x / TunnelRock.CELL_M + (grid[0].length() - 1) * 0.5), roundi(corner.y / TunnelRock.CELL_M + (grid.size() - 1) * 0.5))
			if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length() or grid[cell.y][cell.x] != ".":
				problem = "%s has a corner %s off open floor (cell %s)." % [label, str(corner), str(cell)]
			elif cell.x >= 10 and cell.x <= 12 and cell.y >= 13:
				problem = "%s has a corner on the trunk (cell %s)." % [label, str(cell)]
			if problem != "":
				break
		if problem == "" and rect.intersects(pool_rect):
			problem = "%s overlaps the pool." % label
		if problem == "":
			for block: Vector2i in blocked:
				var centre: Vector3 = TunnelRock.at_in(grid, block)
				var cell_rect := Rect2(Vector2(centre.x, centre.z) - Vector2.ONE * TunnelRock.CELL_M * 0.5, Vector2.ONE * TunnelRock.CELL_M)
				if rect.intersects(cell_rect):
					problem = "%s overlaps the pump house or its abutment %s." % [label, str(block)]
					break
		if problem == "":
			for named: Vector2i in [Vector2i(8, 16), Vector2i(14, 16), Vector2i(8, 18), Vector2i(11, 16)]:
				var at: Vector3 = TunnelRock.at_in(grid, named)
				if _dist_to_rect(Vector2(at.x, at.z), rect) < AVOID_EDGE_M:
					problem = "%s is within %.1f m of the prop at cell %s." % [label, AVOID_EDGE_M, str(named)]
					break
		if problem == "":
			for points: Array in avoid_sets:
				for point: Vector3 in points:
					if _dist_to_rect(Vector2(point.x, point.z), rect) < AVOID_EDGE_M:
						problem = "%s is within %.1f m of an avoid point %s." % [label, AVOID_EDGE_M, str(point)]
						break
				if problem != "":
					break
		if problem == "":
			for routes: Array in route_sets:
				for route: Array in routes:
					for k: int in range(route.size()):
						var a := Vector2((route[k] as Vector3).x, (route[k] as Vector3).z)
						var b: Vector2 = a if k + 1 >= route.size() else Vector2((route[k + 1] as Vector3).x, (route[k + 1] as Vector3).z)
						if _segment_to_rect(a, b, rect) < ROUTE_EDGE_M:
							problem = "%s is within %.1f m of a hub route." % [label, ROUTE_EDGE_M]
							break
					if problem != "":
						break
				if problem != "":
					break
		if problem != "":
			break
	_free(aq)
	return problem


func test_no_walkway_below_the_hub_or_outside_the_aquifer() -> String:
	for depth: int in [1, 2, 3]:
		var aq: FloodedAquifer = _make_shell()
		aq._built_depth = depth
		aq._build_depth_decor()
		var count: int = _count_prefix(aq._decor, "AquiferWalkway")
		_free(aq)
		if count != 0:
			return "Depth %d built %d walkway tiles, wanted none." % [depth, count]
	var users: Array[String] = []
	for dir: String in ["res://scripts"]:
		_scan(dir, users)
	users.sort()
	var expected: Array[String] = ["res://scripts/world/aquifer_look.gd", "res://scripts/world/flooded_aquifer.gd"]
	if users != expected:
		return "The walkway is referenced from %s, wanted only %s." % [str(users), str(expected)]
	return ""


func _scan(dir: String, users: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"):
			continue
		var path: String = dir.path_join(file)
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("zone_aquifer_walkway") or text.contains("WALKWAY") or text.contains("add_walkway") or text.contains("_build_walkway"):
			users.append(path)
	for sub: String in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(sub), users)
