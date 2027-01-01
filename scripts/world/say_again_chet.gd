class_name SayAgainChet
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const COUNT := 4
const RADIUS := 0.8
static var _key: Array = []
static var _spots: Array[Vector2] = []
static var _traffic: Dictionary[Vector2i, bool] = {}

# These are private exclusions. The roads, rounds and older games know
# nothing about radios, even when the radio view is the first to load.
static func _routes() -> void:
	if not _traffic.is_empty():
		return
	_traffic = BigScatter.lane_cells(RADIUS)
	_traffic.merge(BigScatter.branch_cells(RADIUS))
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i - 1].zone == "farm":
				BigScatter._mark_strip(_traffic, points[i - 1].at, points[i].at, 3)
	var stops: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		stops.append(RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: int in range(-3, 0):
			stops.append(Vector3(x, 0.05, z))
	for start: Vector3 in stops:
		for goal: Vector3 in stops:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				if here.is_equal_approx(next):
					break
				BigScatter._mark_strip(_traffic, Vector2(here.x, here.z), Vector2(next.x, next.z), Terrain.ROVER_HALF_WIDTH_M + RADIUS)
				here = next

static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	_routes()
	# Prefer the verge. Keep farther ground in reserve for crowded days.
	var verge: Array[Vector2] = []
	var farther: Array[Vector2] = []
	for at: Vector2 in FarmSpots.shuffled("radio", world, day):
		if Terrain.cell_at(at) not in _traffic:
			(verge if DrawnPaths.on_drawn_path(at, 7) else farther).append(at)
	_spots = FarmSpots.deal(&"radio", world, day, verge + farther, COUNT * 3, 8)
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "say_again_chet", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
			return at
	return Vector2.INF
