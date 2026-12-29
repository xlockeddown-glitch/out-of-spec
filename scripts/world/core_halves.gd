class_name CoreHalves
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.88
static var _ground: FarmBorders.Taken
static var _banks: Array[Array] = []
static var _key: Array = []
static var _spots: Array[Vector2] = []

# At farm setup keep a short list of shoulders. The first group is by the
# shaft, then the near sides of the roads, then higher ground for spares.
static func _banks_for(ground: FarmBorders.Taken) -> Array[Array]:
	if ground == _ground:
		return _banks
	_ground = ground
	_banks = [[], [], []]
	var traffic: Dictionary[Vector2i, bool] = {}
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				SurfaceScatter._mark_lane(traffic, points[i-1].at, points[i].at, 3.0)
	# Every rover leg lies inside the outline of all stops and turning points.
	var corners := PackedVector2Array()
	for box: PackedVector2Array in RoverAutopilot.solid_outlines():
		corners.append_array(box)
	for id: String in RoverAutopilot.stop_ids():
		var stop := RoverAutopilot.stop_position(id)
		corners.append(Vector2(stop.x, stop.z))
	var hull := Geometry2D.convex_hull(corners)
	for i: int in range(1, hull.size()):
		SurfaceScatter._mark_lane(traffic, hull[i-1], hull[i], 4.0)
	var mouth := Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)
	var cells := Forage.WIDTH * Forage.WIDTH
	for i: int in cells:
		var at := Forage._candidate(i * 1931 % cells, 0, false)
		var cell := Terrain.cell_at(at)
		if cell in traffic or not ground.cell_open(cell) or cell in ground.dressing or Geometry2D.is_point_in_polygon(at, hull):
			continue
		var gap := BiomeData.road_gap(at)
		var shaft := at.distance_to(mouth) <= 13
		if (gap > 14 and not shaft) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, RADIUS_M):
			continue
		if ground.is_free(at, RADIUS_M, {cell: true}) and Forage._free(at, ground, [], []):
			_banks[0 if shaft else (1 if gap <= 9 else 2)].append(at)
	return _banks

# Deal one per slot before dealing spares so a building cannot shuffle the others.
static func spots(world: int, day: int) -> Array[Vector2]:
	var ground := FarmBorders.open_ground(world)
	if _key == [world, day] and ground == _ground:
		return _spots
	var nearby := MugTrays._sites(world, day).duplicate()
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		nearby.append_array(row)
	var roll := ZoneDepth.stream(world, "cuttings", 0, day)
	_spots = []
	for bank: Array in _banks_for(ground):
		for i: int in bank.size():
			var at: Vector2 = bank[(roll + i) % bank.size()]
			if nearby.any(func(p: Vector2) -> bool: return at.distance_to(p) < 8):
				continue
			if _spots.any(func(p: Vector2) -> bool: return at.distance_to(p) < 12):
				continue
			_spots.append(at)
			if _spots.size() == COUNT * 3:
				break
		if _spots.size() == COUNT * 3:
			break
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			return at
	return Vector2.INF

# The player can join before the layout arrives. Use the same cell code as stones.
static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var find := {"at": Forage._candidate(id.to_int() / 10, 0, false), "core": id.to_int() % 10}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._core_turns:
		var turn: Dictionary = walkers.farm._core_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "core", KnockStones.pose_id(turn.at), "turn", turn.answer.mode, player)
