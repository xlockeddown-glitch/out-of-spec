class_name RabbitCrossing
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.96
static var _key: Array = []
static var _spots: Array[Vector2] = []
static var _walks: Array[Array] = []
static var _lanes := PackedVector2Array()

# Every automatic leg lies inside the outline of its stops and possible corners.
static func clear_route(at: Vector2) -> bool:
	if _lanes.is_empty():
		RoverAutopilot._prepare()
		var points := RoverAutopilot._nodes.duplicate()
		for id: String in RoverAutopilot.stop_ids():
			var stop := RoverAutopilot.stop_position(id)
			points.append(Vector2(stop.x, stop.z))
		_lanes = Geometry2D.convex_hull(points)
		for i: int in range(1, _lanes.size()):
			_walks.append([_lanes[i - 1], _lanes[i]])
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if route[i].zone == "farm" and route[i - 1].zone == "farm":
					_walks.append([route[i].at, route[i - 1].at])
	if Geometry2D.is_point_in_polygon(at, _lanes):
		return false
	for leg: Array in _walks:
		if Geometry2D.get_closest_point_to_segment(at, leg[0] as Vector2, leg[1] as Vector2).distance_to(at) < 3:
			return false
	return true

# The nail bands already exclude lanes, water, homes and both dew layouts.
# Shuffle our own copy. Keep every spare clear of the other games' spares too.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var ground := FarmBorders.open_ground(world)
	var taken := KnockStones.spots(world, day) + OldShapes.sites(world, day)
	# Deal every slot on reachable ground. A new building can still shift a nail later.
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	var paths := SurveyNails.paths(bare)
	taken.append_array(SurveyNails.spots(bare, day))
	bare.free()
	for group: Array in MugTrays.POINTS + EggRuns.POINTS:
		taken.append_array(group)
	var pool: Array[Vector2] = []
	for band: Array in SurveyNails._bands_for(world, day):
		pool.append_array(band)
	var roll := ZoneDepth.stream(world, "culverts", 0, day)
	_spots = []
	for i: int in pool.size():
		var j := ZoneDepth.draw(roll, i, pool.size() - i)
		var at := pool[j]
		pool[j] = pool[pool.size() - 1 - i]
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in ground.dressing or not ground.is_free(at, RADIUS_M, {cell: true}) or not clear_route(at):
			continue
		if taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			continue
		if _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 8):
			continue
		_spots.append(at)
		if _spots.size() == COUNT * 3:
			break
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(int(farm.world_seed), day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at: Vector2 = sites[i]
		if Terrain.cell_at(at) in paths and OldShapes.open(farm, at) and not nails.any(func(p: Vector2) -> bool: return at.distance_to(p) < 4):
			return at
	return Vector2.INF

# As with a stone, the exact grid cell can arrive before the farm.
static func pose_id(at: Vector2) -> String:
	return str(KnockStones.grid_id(at))

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(id.to_int(), 0, false), "rabbit": true})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._rabbit_turns:
		var turn: Dictionary = walkers.farm._rabbit_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "rabbit", pose_id(turn.at as Vector2), "flip", turn.answer.mode, player)
