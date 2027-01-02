extends RefCounted

const FARM: PackedScene = preload("res://scenes/main_farm.tscn")
const WORLD: String = "WorldView/WorldViewport/World"
## How much of a trail may share a vehicle road, walking away from a point of it that sits on that road.
## A trail leaves a road at a shallow angle: the shuttle's takes 4.3 m to step clear of it.
const JOIN_M: float = 4.5


func test_all_walks_on_the_farm() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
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
	var walks: Dictionary[String, Array] = FootPaths.lines().duplicate()
	walks.merge(FootPaths.trails())
	for id: String in walks:
		var line: Array = walks[id]
		var length: float = ExitSignposts.line_length(line)
		var walked: float = 0.0
		var junctions: Array[float] = []
		var along: float = 0.0
		for i: int in line.size():
			if i > 0:
				along += (line[i - 1] as Vector2).distance_to(line[i])
			if DrawnPaths.road_inset(line[i]) > -FootPaths.HALF_M:
				junctions.append(along)
		for i: int in line.size() - 1:
			if i > 0:
				walked += (line[i - 1] as Vector2).distance_to(line[i])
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
				# A trail may share a road only while it fans out of a junction: a point of it that
				# sits on a vehicle road (not just any end), and only up to JOIN_M of walking from there.
				var here_m: float = walked + a.distance_to(at)
				var joins: bool = false
				for junction_m: float in junctions:
					joins = joins or absf(here_m - junction_m) <= JOIN_M
				if not joins and DrawnPaths.road_inset(at) > -FootPaths.HALF_M:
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
	for pair: Array in [["board", "farm", "notice_board"], ["stall", "bram_bay", "field_cal_pad"]]:
		var road: float = ExitSignposts.line_length(PathNetwork.route(pair[1], pair[2]))
		print(pair[0], " road ", road)
		if road > 0.0 and road <= ExitSignposts.line_length(paths[pair[0]]):
			return "No shortcut to " + pair[0]
	if drive <= ExitSignposts.line_length(paths.shuttle) or before != roads:
		return "The walk changed the roads or saved no distance"
	return ""


## Slice 1254's country trails: where each one starts and ends, and that they lead somewhere.
func test_country_trails_arrive() -> String:
	var ends: Dictionary[String, Array] = {
		"river": ["road", "plaza"], "bridge_east": ["trail", "bridge"], "bridge_west": ["pad", "bridge"],
		"circus": ["pad", "circus"], "circus_west": ["road", "trail"], "groundfall": ["road", "camp"], "hab": ["road", "hab"],
	}
	var trails: Dictionary[String, Array] = FootPaths.trails()
	if trails.size() != ends.size() or not trails.is_read_only():
		return "Missing or writable trails: %s" % [trails.keys()]
	for id: String in ends:
		var line: Array = trails[id]
		for i: int in 2:
			var at: Vector2 = line[0] if i == 0 else line[-1]
			if not _arrives(ends[id][i], at, id, trails):
				return "%s stops at %s, short of its %s" % [id, at, ends[id][i]]
	if not FootPaths.is_faint("groundfall") or FootPaths.is_faint("river"):
		return "Only the way to Groundfall is faint"
	return ""


func _arrives(what: String, at: Vector2, id: String, trails: Dictionary[String, Array]) -> bool:
	var box := Rect2()
	match what:
		"road", "plaza":
			return DrawnPaths.road_inset(at) > -FootPaths.trail_half(id)
		"trail":
			for other: String in trails:
				for i: int in trails[other].size() - 1:
					if other != id and BiomeData.segment_gap(at, trails[other][i], trails[other][i + 1]) < 0.5:
						return true
			return false
		"bridge":
			box = Footbridge.footprint()
		"camp":
			box = GroundfallCamp.footprint()
		"hab":
			box = Rect2(ColonyRuin.ENTRANCE_AT, Vector2.ZERO).grow(3.0)
		"circus":
			box = Rect2(CircusFront.FRONT, Vector2.ZERO)
		"pad":
			for pad: Vector2 in PathNetwork.entrances():
				if at.distance_to(pad) < BiomeData.PAD_HALF_M * sqrt(2.0) + 1.5:
					return true
			return false
	return at.distance_to(at.clamp(box.position, box.end)) < 2.5


## The trails are paint. Take them all away and every rule that deals, sets posts or times the wheels answers the same.
func test_country_trails_change_no_rule() -> String:
	var held: Dictionary[String, Array] = FootPaths.trails()
	var near: Dictionary[Vector2i, Array] = FootPaths.get("_trails_near")
	var nothing: Dictionary[Vector2i, Array] = {}
	var none: Dictionary[String, Array] = {"none": [Vector2(-119, -119), Vector2(-119, -118)]}
	var answers: Array[Array] = []
	for with: bool in [true, false]:
		FootPaths.set("_trails", held if with else none)
		FootPaths.set("_trails_near", near if with else nothing)
		if (FootPaths.trail_inset(held.river[3]) > 0.0) != with:
			return "The trails were not taken away"
		var now: Array = []
		for line: Array in held.values():
			for i: int in line.size() - 1:
				for k: int in 5:
					var at: Vector2 = (line[i] as Vector2).lerp(line[i + 1], k / 5.0)
					now.append_array([DrawnPaths.inset_at(at), DrawnPaths.dealt_inset(at), DrawnPaths.on_dealt_path(at, 0.5),
						FootPaths.inset(at), BiomeData.on_road(at), OuterFill.on_dealt_path(at, 1.0)])
		answers.append(now)
	FootPaths.set("_trails", held)
	FootPaths.set("_trails_near", near)
	if answers[0] != answers[1]:
		return "A country trail changed what the rules read"
	return "" if answers[0].size() > 200 else "Too few places asked"


func test_bad_list_is_empty() -> String:
	for bad: Variant in [null, {}, [1], [{}], [{"id":"x","from":"missing","to":[1,2],"via":[]}],
			[{"id":"x","from":[1,2],"to":[1,2],"via":[null]}]]:
		if not FootPaths.read(bad).is_empty():
			return "Broken data produced trails"
	return ""


func test_building_masks_only_the_paint() -> String:
	var held: Dictionary = SaveGame.snapshot()
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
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
	# Dug ground and stone pieces hide the paint as well.
	var digs := RoadSurface.new()
	digs._cuts = DrawnPaths.cut_image()
	digs._dug[cell] = 1
	var dug_hidden: bool = digs._coverage_mask().get_pixelv(pixel).r == 1
	digs.free()
	GameState.structures.erase(cell)
	GameState.stone_pieces[cell] = 1
	var stone := RoadSurface.new()
	stone._cuts = DrawnPaths.cut_image()
	var stone_hidden: bool = stone._coverage_mask().get_pixelv(pixel).r == 1
	stone.free()
	GameState.structures[cell] = {"kind": "fence", "rot": 0}
	GameState.stone_pieces.erase(cell)
	paint.free()
	var same: bool = paths == FootPaths.lines() and GameState.farm_to_dict() == before and GameState.structures.has(cell)
	var back: String = SaveGame.restore(held)
	return back if clean and hidden and dug_hidden and stone_hidden and same else "Paint, seed or building changed: %s %s %s %s %s" % [clean, hidden, dug_hidden, stone_hidden, same]


func test_scatter_keeps_off_the_walks() -> String:
	for line: Array in FootPaths.lines().values():
		for i: int in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var steps: int = ceili(a.distance_to(b) / 0.5)
			for k: int in steps + 1:
				var spot: Vector2 = a.lerp(b, float(k) / steps)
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
	GameState.gem_state.erase(ShownFirst.KEY)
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


func test_the_trails_are_re_read_when_the_roads_change() -> String:
	var held: Array = FootPaths._key
	FootPaths.lines()
	var spot: Vector2 = (FootPaths.lines()["board"] as Array)[0]
	if FootPaths.inset(spot) <= 0.0:
		return "No trail under its own start"
	FootPaths._near.clear()
	FootPaths.set("_key", [])
	var again: float = FootPaths.inset(spot)
	FootPaths.set("_key", held)
	return "" if again > 0.0 else "inset() answered from an empty cache"
