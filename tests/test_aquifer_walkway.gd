extends RefCounted
## Slice 279: the Aquifer hub's walkway, four decorative tiles on the dry east rim of the basin.
## Only the hub has them, they keep clear of the pool, the pump house, props and trails, and
## they have no collision.

const SEEDS: Array[int] = [1, 7, 42, 424242]
const DAY := 1
const AVOID_CLEAR_M: float = 1.5
const ROUTE_CLEAR_M: float = 0.8
const HALF_LONG_M: float = 0.8
const HALF_SHORT_M: float = 0.4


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


func _spot_rect(spot: Vector3) -> Rect2:
	var along_z: bool = absf(fposmod(spot.z, 180.0) - 90.0) < 0.01
	var half := Vector2(HALF_SHORT_M, HALF_LONG_M) if along_z else Vector2(HALF_LONG_M, HALF_SHORT_M)
	return Rect2(Vector2(spot.x, spot.y) - half, half * 2.0)


func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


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


func test_tiles_sit_on_the_floor_at_their_size() -> String:
	var host := Node3D.new()
	var tile: Node3D = AquiferLook.add_walkway(host, Vector3(10.5, 0.0, -8.0), 90.0, 0)
	if tile == null:
		host.free()
		return "add_walkway returned null with the model present."
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in tile.find_children("*", "MeshInstance3D", true, false):
		var local: AABB = mesh.get_aabb()
		var inner: Transform3D = mesh.transform
		var parent := mesh.get_parent() as Node3D
		while parent != null and parent != tile:
			inner = parent.transform * inner
			parent = parent.get_parent() as Node3D
		var fitted: AABB = inner * local
		box = fitted if first else box.merge(fitted)
		first = false
	var problem: String = ""
	if absf(box.position.y) > 0.01:
		problem = "The tile's base is at y %.3f, wanted 0." % box.position.y
	elif not box.size.is_equal_approx(AquiferLook.WALKWAY_SIZE_M) and box.size.distance_to(AquiferLook.WALKWAY_SIZE_M) > 0.02:
		problem = "The tile is %s m, wanted %s." % [str(box.size), str(AquiferLook.WALKWAY_SIZE_M)]
	host.free()
	return problem


func test_tiles_keep_clear_of_the_pool_pump_house_props_and_trails() -> String:
	var grid: PackedStringArray = AquiferDepth.hub_grid()
	var pool: Rect2i = AquiferDepth.HUB_POOL
	var pool_lo: Vector3 = TunnelRock.at_in(grid, pool.position) - Vector3(TunnelRock.CELL_M, 0.0, TunnelRock.CELL_M) * 0.5
	var pool_hi: Vector3 = TunnelRock.at_in(grid, pool.end - Vector2i.ONE) + Vector3(TunnelRock.CELL_M, 0.0, TunnelRock.CELL_M) * 0.5
	var pool_rect := Rect2(Vector2(pool_lo.x, pool_lo.z), Vector2(pool_hi.x - pool_lo.x, pool_hi.z - pool_lo.z))
	var blocked: Array[Vector2i] = [AquiferDepth.PUMP_HOUSE_CELL]
	blocked.append_array(AquiferDepth.PUMP_ABUTMENTS)
	for spot: Vector3 in AquiferLook.WALKWAY_SPOTS:
		var rect: Rect2 = _spot_rect(spot)
		var cell: Vector2i = Vector2i(roundi(spot.x / TunnelRock.CELL_M + (grid[0].length() - 1) * 0.5), roundi(spot.y / TunnelRock.CELL_M + (grid.size() - 1) * 0.5))
		if grid[cell.y][cell.x] != ".":
			return "Tile at %s is not on open floor (cell %s)." % [str(spot), str(cell)]
		if rect.intersects(pool_rect):
			return "Tile at %s overlaps the pool." % str(spot)
		for block: Vector2i in blocked:
			var centre: Vector3 = TunnelRock.at_in(grid, block)
			var cell_rect := Rect2(Vector2(centre.x, centre.z) - Vector2.ONE * TunnelRock.CELL_M * 0.5, Vector2.ONE * TunnelRock.CELL_M)
			if rect.intersects(cell_rect):
				return "Tile at %s overlaps the pump house or its abutment %s." % [str(spot), str(block)]
		for named: Vector2i in [Vector2i(8, 16), Vector2i(14, 16), Vector2i(8, 18), Vector2i(11, 16)]:
			var at: Vector3 = TunnelRock.at_in(grid, named)
			if Vector2(spot.x, spot.y).distance_to(Vector2(at.x, at.z)) < AVOID_CLEAR_M:
				return "Tile at %s is within %.1f m of the prop at cell %s." % [str(spot), AVOID_CLEAR_M, str(named)]
		if cell.x >= 10 and cell.x <= 12 and cell.y >= 13:
			return "Tile at %s is on the trunk." % str(spot)
		for world_seed: int in SEEDS:
			for point: Vector3 in ZoneTrails.avoid_points(AquiferDepth.ZONE, 0, world_seed, DAY):
				if Vector2(spot.x, spot.y).distance_to(Vector2(point.x, point.z)) < AVOID_CLEAR_M:
					return "Tile at %s is within %.1f m of an avoid point %s." % [str(spot), AVOID_CLEAR_M, str(point)]
			for route: Array in ZoneTrails.routes(AquiferDepth.ZONE, 0, world_seed, DAY):
				for i: int in range(route.size()):
					var a := Vector2((route[i] as Vector3).x, (route[i] as Vector3).z)
					var b: Vector2 = a if i + 1 >= route.size() else Vector2((route[i + 1] as Vector3).x, (route[i + 1] as Vector3).z)
					if _dist_to_segment(Vector2(spot.x, spot.y), a, b) < ROUTE_CLEAR_M:
						return "Tile at %s is within %.1f m of a hub route." % [str(spot), ROUTE_CLEAR_M]
	return ""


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
