class_name GritSieve
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const COUNT := 4
const RADIUS_M := 0.9
const NPC_GAP_M := 3.0
const RIVER := "river"
static var _traffic: Dictionary[Vector2i, bool] = {}
static var _ground: FarmBorders.Taken
static var _banks: Array[Vector2] = []
static var _spoil: Array[Vector2] = []
static var _day := -1
static var _spots: Array[Vector2] = []

# These strips are only a veto on grit. Never reserve a cell in a shared layout.
static func _routes() -> void:
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == NpcRounds.FARM and points[i - 1].zone == NpcRounds.FARM:
				SurfaceScatter._mark_lane(_traffic, points[i - 1].at, points[i].at, NPC_GAP_M)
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
				SurfaceScatter._mark_lane(_traffic, Vector2(here.x, here.z), Vector2(next.x, next.z), Terrain.ROVER_HALF_WIDTH_M + RADIUS_M)
				if next.is_equal_approx(here):
					break
				here = next
	for group: Array in EggRuns.POINTS + MugTrays.POINTS:
		for at: Vector2 in group:
			SurfaceScatter._mark_circle(_traffic, at, 4.0)

## A grit heap on the river bank. The wash and the mine spoil are not the river.
static func by_river(at: Vector2) -> bool:
	return WestRiver.shore_m(at) < 12


static func by_drain(at: Vector2) -> bool:
	return by_river(at) or at.distance_to(Terrain.WASH_AT) < 18


## The same heap on the same day keeps this id. Two heaps that day do not share it.
static func heap_id(at: Vector2) -> String:
	return "%d,%d" % [roundi(at.x * 10.0), roundi(at.y * 10.0)]

# Keep a deck of dry cells per farm. Deal from the wash and river banks
# and the spoil nearest the mine first, then use outlying heaps as spares.
static func _survey(world: int, ground: FarmBorders.Taken) -> void:
	if _traffic.is_empty():
		_routes()
	_ground = ground
	_day = -1
	_banks.clear()
	_spoil.clear()
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	var paths := SurveyNails.paths(bare)
	bare.free()
	var mine := Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)
	for i: int in Forage.WIDTH * Forage.WIDTH:
		var at := Forage._candidate(i, 0, false)
		var cell := Terrain.cell_at(at)
		if cell not in paths or cell in _traffic or cell in ground.dressing or not ground.is_free(at, RADIUS_M, {cell: true}):
			continue
		if at.distance_to(SurveyNails.POST) < 6 or at.distance_to(SurveyNails.BOARD) < 6 or CoffeeTruck.on_lane(cell):
			continue
		if BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, RADIUS_M):
			continue
		if by_drain(at):
			_banks.append(at)
		else:
			_spoil.append(at)
	_spoil.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(mine) < b.distance_squared_to(mine))

static func spots(world: int, day: int) -> Array[Vector2]:
	var ground := FarmBorders.open_ground(world)
	if _ground != ground:
		_survey(world, ground)
	if _day == day:
		return _spots
	var clear := FarmSpots.open(world, day)
	var roll := ZoneDepth.stream(world, "grit", 0, day)
	var deck: Array[Vector2] = []
	# Drain banks first, then old spoil, then any open place on a crowded day.
	for bank: Array in [_banks, _spoil, FarmSpots.shuffled("grit", world, day)]:
		var start := ZoneDepth.draw(roll, deck.size(), maxi(mini(bank.size(), 18), 1))
		for i: int in bank.size():
			var at: Vector2 = bank[(start + i) % bank.size()]
			var cell := Terrain.cell_at(at)
			if at in clear and cell not in _traffic and not CoffeeTruck.on_lane(cell):
				deck.append(at)
	_spots = FarmSpots.deal(&"grit", world, day, deck, COUNT * 3, 8)
	_spots.make_read_only()
	_day = day
	return _spots

# A building can move a walk after the day's sites have been dealt.
static func _on_detour(farm: Node, at: Vector2) -> bool:
	for id: String in NpcRounds.ids():
		for line: PackedVector2Array in farm.npc_detour(id).get("legs", {}).values():
			for i: int in range(1, line.size()):
				if BiomeData.segment_gap(at, line[i - 1], line[i]) < NPC_GAP_M:
					return true
	return false

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "grit_sieve", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var paths := SurveyNails.paths(farm)
	var nails := SurveyNails.spots(farm, day)
	for i: int in range(slot, sites.size(), COUNT):
		var at := sites[i]
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4) and not _on_detour(farm, at):
			return at
	return Vector2.INF
