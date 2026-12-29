class_name DewTrays
extends RefCounted

const COUNT := 4
const WINDOWS := [Vector2(19, 13), Vector2(19, 15), Vector2(17, 15), Vector2(19, 17)]
static var _traffic: Dictionary[Vector2i, bool] = {}
static var _key: Array = []
static var _sites: Array[Vector2] = []

# Include the last turns between the shed, parked rovers and their stops.
static func _lanes() -> void:
	_traffic = BigScatter.lane_cells(1.0)
	_traffic.merge(BigScatter.branch_cells(1.0))
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				BigScatter._mark_strip(_traffic, points[i].at, points[i-1].at, 3.1)
	var stops: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		stops.append(RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			stops.append(Vector3(x, 0.05, z))
	for start: Vector3 in stops:
		for goal: Vector3 in stops:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				BigScatter._mark_strip(_traffic, Vector2(here.x, here.z), Vector2(next.x, next.z), Terrain.ROVER_HALF_WIDTH_M + 1.0)
				here = next
				if here.is_equal_approx(goal):
					break

# Try a window first, then the irrigation lines out from the dome. Deal two
# rounds of spares before looking at any player work, so only its own tray moves.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _sites
	if _traffic.is_empty():
		_lanes()
	var ground := FarmBorders.open_ground(world)
	var taken := MugTrays._sites(world, day).duplicate()
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		taken.append_array(row)
	taken.append_array([LandMeasure.AIRLOCK, SurveyNails.POST, SurveyNails.BOARD, Vector2(21.2, 1.6), Vector2(-37, 18.6)])
	var roll := ZoneDepth.stream(world, "trays", 0, day)
	_sites = []
	for width: int in [36, Forage.WIDTH]:
		for i: int in range(-WINDOWS.size() if width == 36 else 0, width * width):
			var index := (roll + i * 1931) % (width * width)
			var at: Vector2 = WINDOWS[(roll - i) % WINDOWS.size()] if i < 0 else Vector2(index % width, index / width) * 2 - Vector2.ONE * (width - 1)
			var cell := Terrain.cell_at(at)
			if cell in _traffic or cell in ground.dressing or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
				continue
			var gap := 4.0 if i < 0 else 6.0
			if _sites.any(func(p: Vector2) -> bool: return p.distance_to(at) < 10) or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < gap):
				continue
			if GameState.Castles.by_sand(at) or GolfCart.SITE.has_point(cell) or DrawnPaths.on_drawn_path(at, 0.96):
				continue
			# As for the egg stands, the window sites are inside the keep-clear strip.
			var cells: Dictionary[Vector2i, bool] = {}
			if i >= 0:
				cells[cell] = true
			if ground.is_free(at, 0.96, cells):
				_sites.append(at)
			if _sites.size() == COUNT * 3:
				break
		if _sites.size() == COUNT * 3:
			break
	_key = [world, day]
	_sites.make_read_only()
	return _sites

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var paths := SurveyNails.paths(farm)
	var nails := SurveyNails.spots(farm, day)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		if Terrain.cell_at(at) in paths and OldShapes.open(farm, at) and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			return at
	return Vector2.INF

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(id.to_int(), 0, false), "dew": true})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._dew_turns:
		var turn: Dictionary = walkers.farm._dew_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "dew", str(KnockStones.pose_cell(turn.at)), "tilt", turn.answer.mode, player)
