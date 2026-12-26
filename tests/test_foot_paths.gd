extends RefCounted

const FARM: PackedScene = preload("res://scenes/main_farm.tscn")
const WORLD: String = "WorldView/WorldViewport/World"


func test_all_walks_on_the_farm() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.world_seed = 1234
	var start: int = Time.get_ticks_usec()
	var farm: Node = FARM.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(farm)
	print("Farm open %.3f s" % ((Time.get_ticks_usec() - start) * 0.000001))
	var world: Node3D = farm.get_node(WORLD)
	var problem: String = _check(world)
	farm.free()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


const FootPaths: GDScript = preload("res://scripts/world/foot_paths.gd")


func _check(world: Node3D) -> String:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = Walker.capsule()
	query.collision_mask = Walker.MASK
	query.exclude = [world.get_node("Ground").get_rid()]
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var errors: Array[String] = []
	for id: String in FootPaths.lines():
		var line: Array = FootPaths.lines()[id]
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var steps: int = ceili(a.distance_to(b) / 0.15)
			var y: float = Terrain.height(a, {}, true)
			for k: int in steps + 1:
				var at: Vector2 = a.lerp(b, float(k) / steps)
				var height: float = Terrain.height(at, {}, true)
				query.transform.origin = Vector3(at.x, height + Walker.TALL_M * 0.5, at.y)
				var hits: Array[Dictionary] = space.intersect_shape(query, 1)
				if not hits.is_empty():
					errors.append("%s blocked by %s at %s" % [id, hits[0].collider.name, at])
					break
				if absf(y - height) > 0.10 or Terrain.water_depth_m(at, true) > 0:
					errors.append("%s wet or steep at %s" % [id, at])
					break
				y = height
				if maxf(absf(at.x), absf(at.y)) < BiomeData.PLOT_HALF_M:
					errors.append("%s crosses the plot at %s" % [id, at])
					break
				var end_m: float = minf(at.distance_to(line.front()), at.distance_to(line.back()))
				if end_m > 4.5 and DrawnPaths.road_inset(at) > -FootPaths.HALF_M:
					errors.append("%s shares a road at %s" % [id, at])
					break
	return ", ".join(errors)


func test_endpoints_and_distances() -> String:
	var ends: Dictionary[String, Array] = {
		"shuttle": [PathNetwork.node_at("gate_south"), PathNetwork.leg("port_gate", "shuttle_terminal")[1]],
		"market": [Vector2(7, 79), Vector2(-12, 50).lerp(PathNetwork.node_at("market_hub"), 29.0 / 38.0).snappedf(0.01)],
		"board": [Vector2(4.5, BiomeData.PLOT_HALF_M), Vector2(2.6, 17.8)],
		"scale": [Vector2(0, 17.8), BuyingMeter.SCALE_AT + Vector2(1.2, 0.8)],
		"bench": [BuyingMeter.BENCH_AT + Vector2(1.1, 0.7), PathNetwork.node_at("tunnel_exit")],
		"cistern": [Vector2(-13.6, 4), Vector2(-12.9, 13.2)],
		"stall": [Vector2(16, 0.4), StationLayout.FIELD_CAL_PAD + Vector2.UP * 2],
		"airlock": [Vector2(13.5, 13), LandMeasure.AIRLOCK + Vector2(0.3, 1.0)],
	}
	var roads: Array[Array] = PathNetwork.lines()
	var before: Array = roads.duplicate(true)
	var paths: Dictionary = FootPaths.lines()
	if paths.size() != ends.size() or not paths.is_read_only():
		return "Missing or writable paths"
	for id: String in ends:
		var line: Array = paths[id]
		if not line.is_read_only() or not line.front().is_equal_approx(ends[id][0]) or not line.back().is_equal_approx(ends[id][1]):
			return "%s misses its destination" % id
		print(id, " walk ", ExitSignposts.line_length(line))
	for i: int in roads.size():
		if FootPaths.HALF_M >= DrawnPaths.half_of(i):
			return "Trail wider than road %d" % i
	var drive: float = ExitSignposts.line_length(PathNetwork.route("gate_south", "port_gate")) + 8.0
	print("Shuttle road ", drive)
	for pair: Array in [["board", "farm", "notice_board"], ["stall", "bram_bay", "field_cal_pad"], ["airlock", "field_cal_pad", "cal_lab"]]:
		var road: float = ExitSignposts.line_length(PathNetwork.route(pair[1], pair[2]))
		print(pair[0], " road ", road)
		if road > 0.0 and road <= ExitSignposts.line_length(paths[pair[0]]):
			return "No shortcut to " + pair[0]
	if drive <= ExitSignposts.line_length(paths.shuttle) or before != roads:
		return "The walk changed the roads or saved no distance"
	return ""


func test_bad_list_is_empty() -> String:
	for bad: Variant in [null, {}, [1], [{}], [{"id":"x","from":"missing","to":[1,2],"via":[]}],
			[{"id":"x","from":[1,2],"to":[1,2],"via":[null]}]]:
		if not FootPaths.read(bad).is_empty():
			return "Broken data produced trails"
	return ""


func test_building_masks_only_the_paint() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.world_seed = 7
	var paths: Dictionary = FootPaths.lines().duplicate(true)
	GameState.world_seed = 357
	var at := Vector2(10.5, 61)
	var cell: Vector2i = Terrain.cell_at(at)
	var pixel := Vector2i((at + RoadSurface.ORIGIN) * RoadSurface.SCALE)
	var paint := RoadSurface.new()
	paint._cuts = DrawnPaths.cut_image()
	var clean: bool = paint._coverage_mask().get_pixelv(pixel).r == 0 and DrawnPaths.stone_image().get_pixelv(pixel).b > 0.5
	GameState.structures[cell] = {"kind": "fence", "rot": 0}
	var before: Dictionary = GameState.farm_to_dict().duplicate(true)
	var hidden: bool = paint._coverage_mask().get_pixelv(pixel).r == 1
	paint.free()
	var same: bool = paths == FootPaths.lines() and GameState.farm_to_dict() == before and GameState.structures.has(cell)
	var back: String = SaveGame.restore(held)
	return back if clean and hidden and same else "Paint, seed or building changed: %s %s %s" % [clean, hidden, same]


func test_scatter_keeps_off_the_walks() -> String:
	for line: Array in FootPaths.lines().values():
		for spot: Vector2 in line:
			if not DrawnPaths.on_drawn_path(spot):
				return "Scatter can stand on the walk at %s" % spot
	for world_seed: int in [0, 7, 99, 357, 761, 1234]:
		var rocks: Dictionary = FarmBoulders.layout(world_seed)
		var before: Dictionary = rocks.duplicate()
		var sites: Dictionary = Forage.layout(world_seed, 1)
		if sites.finds.is_empty() or sites.homes.is_empty():
			return "Daily places missing for %d" % world_seed
		for spot: Dictionary in sites.finds + sites.homes:
			if not spot.is_read_only() or DrawnPaths.on_drawn_path(spot.at, Forage.RADIUS_M):
				return "Unsafe or writable daily place %s for %d" % [spot.at, world_seed]
		for id: StringName in rocks:
			if DrawnPaths.on_drawn_path(rocks[id], FarmBoulders.half_size(id).length()):
				return "%s on the path at %s for %d" % [id, rocks[id], world_seed]
		if before != rocks or not rocks.is_read_only():
			return "Shared boulders changed"
		for prop: Dictionary in BigScatter.props(world_seed):
			if DrawnPaths.on_drawn_path(prop.at, Vector2(prop.size.x, prop.size.z).length() * 0.5):
				return "Large piece on the path at %s" % prop.at
		var scatter := SurfaceScatter.new()
		scatter.build(world_seed)
		var small: Array[Dictionary] = SurfaceScatter.props(world_seed)
		var clear: bool = true
		for i: int in small.size():
			if not scatter._hidden.has(i) and DrawnPaths.on_drawn_path(small[i].at, 0.4):
				clear = false
		scatter.free()
		if not clear:
			return "Small scatter on a path for %d" % world_seed
	var stones: Array[Dictionary] = GroundPieces.trail_stones(1234, GroundPieces._taken(1234))
	print("Trail stones ", stones.size(), " triangles ", stones.size() * GroundPieces.clod_mesh().get_faces().size() / 3)
	return "" if not stones.is_empty() else "No stones beside the trails"


func test_cleared_rock_keeps_its_name() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.world_seed = 357
	GameState.boulder_hits[&"RockD"] = GameState.BOULDER_HITS
	var old: Dictionary = SaveGame.snapshot()
	GameState.boulder_hits.clear()
	FarmBoulders.reset()
	var problem: String = SaveGame.restore(old)
	if GameState.boulder_hits != {&"RockD": GameState.BOULDER_HITS}:
		problem = "Another rock was cleared"
	var back: String = SaveGame.restore(held)
	return back if problem == "" else problem
