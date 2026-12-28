class_name CoreHalves
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.88
static var _traffic: Dictionary[Vector2i, bool] = {}
static var _key: Array = []
static var _spots: Array[Vector2] = []

# Extra clearance for people and for the rover legs that cut across the roads.
# Mark a private map only. A core never reserves ground, even from another find.
static func _routes() -> Dictionary[Vector2i, bool]:
	if _traffic.is_empty():
		for id: String in NpcRounds.ids():
			var points := NpcRounds.route_points(id)
			for i: int in points.size():
				if points[i].zone == "farm" and points[i-1].zone == "farm":
					SurfaceScatter._mark_lane(_traffic, points[i-1].at, points[i].at, 3.0)
		var stops: Array[Vector3] = []
		for id: String in RoverAutopilot.stop_ids():
			stops.append(RoverAutopilot.stop_position(id))
		for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
			for z: float in [-3.0, -2.0, -1.0]:
				stops.append(Vector3(x, 0.05, z))
		var legs: Array[Array] = []
		for start: Vector3 in stops:
			for goal: Vector3 in stops:
				var here := start
				for hop: int in 12:
					var dest := RoverAutopilot.waypoint(here, goal)
					var leg := [Vector2(here.x, here.z), Vector2(dest.x, dest.z)]
					if leg not in legs and here != dest:
						legs.append(leg)
						SurfaceScatter._mark_lane(_traffic, leg[0], leg[1], Terrain.ROVER_HALF_WIDTH_M + 1.0)
					if dest.is_equal_approx(here):
						break
					here = dest
	return _traffic

# Start on the shoulders of the cuts, then look a little farther up the bank.
# Deal one per slot before dealing spares so a building cannot shuffle the others.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var ground := FarmBorders.open_ground(world)
	var nearby := MugTrays._sites(world, day).duplicate()
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		nearby.append_array(row)
	var traffic := _routes()
	var roll := ZoneDepth.stream(world, "cuttings", 0, day)
	var cells := Forage.WIDTH * Forage.WIDTH
	var mouth := Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)
	_spots = []
	for reach: float in [9.0, 14.0]:
		for i: int in cells:
			var at := Forage._candidate((roll + i * 1931) % cells, 0, false)
			var cell := Terrain.cell_at(at)
			if cell in traffic or not ground.cell_open(cell) or cell in ground.dressing:
				continue
			if at.distance_to(mouth) > 13 and BiomeData.road_gap(at) > reach:
				continue
			if Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, RADIUS_M):
				continue
			if not ground.is_free(at, RADIUS_M, {cell: true}) or not Forage._free(at, ground, [], []):
				continue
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
