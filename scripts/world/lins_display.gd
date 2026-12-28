class_name LinsDisplay
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.92
static var _key: Array = []
static var _spots: Array[Vector2] = []
static var _lanes: Array[Array] = []

# The farm stops and the approaches to Bram's bay, including each bend.
static func clear_lane(at: Vector2) -> bool:
	if _lanes.is_empty():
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
					var lane := [Vector2(here.x, here.z), Vector2(next.x, next.z)]
					if here != next and lane not in _lanes:
						_lanes.append(lane)
					if next.is_equal_approx(here):
						break
					here = next
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if route[i].zone == "farm" and route[i - 1].zone == "farm":
					_lanes.append([route[i].at, route[i - 1].at])
	for lane: Array in _lanes:
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, lane[0], lane[1])) < 3.0:
			return false
	return true

# Deal two spares per stand. Leave room even for the other games' spare sites.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var taken := MugTrays._sites(world, day).duplicate()
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		taken.append_array(row)
	taken.append_array([SurveyNails.POST, SurveyNails.BOARD, LandMeasure.AIRLOCK, Vector2(21.2, 1.6), Vector2(-37, 18.6)])
	var ground := FarmBorders.open_ground(world)
	var roll := ZoneDepth.stream(world, "stand", 0, day)
	var cells := Forage.WIDTH * Forage.WIDTH
	_spots = []
	for i: int in cells:
		var at := Forage._candidate((roll + i * 1931) % cells, 0, false)
		var cell := Terrain.cell_at(at)
		if cell in ground.dressing or not ground.is_free(at, RADIUS_M, {cell: true}) or not Forage._free(at, ground, [], []):
			continue
		if BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, RADIUS_M):
			continue
		if taken.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 4) or not clear_lane(at):
			continue
		if _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 8):
			continue
		_spots.append(at)
		if _spots.size() == COUNT * 3:
			break
	_key = [world, day]
	_spots.make_read_only()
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
