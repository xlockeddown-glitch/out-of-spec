class_name SayAgainChet
extends RefCounted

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
	var ground := FarmBorders.open_ground(world)
	var taken := KnockStones.spots(world, day) + OldShapes.sites(world, day)
	for stop: Vector2 in [HonestyTin.AT, Fishing.RACK, Fishing.BENCH, Fishing.DINER, Fishing.FALLBACK]:
		taken.append(stop)
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		for point: Vector2 in row:
			taken.append(point)
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	var paths := SurveyNails.paths(bare)
	taken.append_array(SurveyNails.spots(bare, day))
	bare.free()
	# The nails have already checked both dew layouts, homes, water and roads.
	var bands := SurveyNails._bands_for(world, day)
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	var ranked: Array[Vector2] = []
	var ranks: Dictionary[Vector2, int] = {}
	var roll := ZoneDepth.stream(world, "radio", 0, day)
	for band: Array in bands:
		for at: Vector2 in band:
			var cell := Terrain.cell_at(at)
			if cell not in paths or cell in _traffic or cell in ground.dressing or not ground.is_free(at, RADIUS, {cell: true}):
				continue
			if at.distance_to(LandMeasure.AIRLOCK) <= 4 or DrawnPaths.on_drawn_path(at, RADIUS) \
					or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
				continue
			# Prefer the verge. Keep farther ground in reserve for crowded days.
			ranks[at] = ZoneDepth.draw(roll, ranked.size(), 1000) + (0 if DrawnPaths.on_drawn_path(at, 7) else 1000)
			ranked.append(at)
	ranked.sort_custom(func(a: Vector2, b: Vector2) -> bool: return ranks[a] < ranks[b])
	_spots = []
	for at: Vector2 in ranked:
		if not _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 8):
			_spots.append(at)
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
				and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 3):
			return at
	return Vector2.INF
