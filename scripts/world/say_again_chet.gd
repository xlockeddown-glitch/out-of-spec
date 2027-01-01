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
		var points := FirstDome.route(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i - 1].zone == "farm":
				BigScatter._mark_strip(_traffic, points[i - 1].at, points[i].at, 3)
	for leg: Array in FirstDome.legs():
		BigScatter._mark_strip(_traffic, leg[0], leg[1], Terrain.ROVER_HALF_WIDTH_M + RADIUS)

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
