class_name DewTrays
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
const Clearance := preload("res://scripts/world/stand_clearance.gd")
const COUNT := 4
# The nearest open cells: paths and the dome take the ground right under the panes.
const WINDOWS := [Vector2(23, 27), Vector2(21, 27)]
static var _traffic: Dictionary[Vector2i, bool] = {}
static var _key: Array = []
static var _sites: Array[Vector2] = []

# Include the last turns between the shed, parked rovers and their stops.
static func _lanes() -> void:
	_traffic = BigScatter.lane_cells(1.0)
	_traffic.merge(BigScatter.branch_cells(1.0))
	for id: String in NpcRounds.ids():
		var points := FirstDome.route(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i-1].zone == "farm":
				BigScatter._mark_strip(_traffic, points[i].at, points[i-1].at, 3.1)
	for leg: Array in FirstDome.legs():
		BigScatter._mark_strip(_traffic, leg[0], leg[1], Terrain.ROVER_HALF_WIDTH_M + 1.0)

# Try a window first, then the irrigation lines out from the dome. Deal two
# rounds of spares before looking at any player work, so only its own tray moves.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _sites
	if _traffic.is_empty():
		_lanes()
	var ground := FarmBorders.open_ground(world)
	var roll := ZoneDepth.stream(world, "trays", 0, day)
	var taken := FarmSpots.fixed(world, day)
	var bare := FirstDome.bare(world)
	var paths := SurveyNails.paths(bare)
	bare.free()
	var deck: Array[Vector2] = []
	# A window tray first. As for the egg stands, those sit inside the keep-clear strip.
	for i: int in WINDOWS.size():
		var at: Vector2 = WINDOWS[(roll + i) % WINDOWS.size()]
		var cell := Terrain.cell_at(at)
		if cell in paths and cell not in ground.dressing and cell not in _traffic and not FarmSpots.near(taken, at, 4) \
				and not DrawnPaths.on_drawn_path(at, 0.96) and ground.is_free(at, 0.96, {}):
			deck.append(at)
	for at: Vector2 in FarmSpots.shuffled("trays", world, day):
		if Terrain.cell_at(at) not in _traffic:
			deck.append(at)
	_sites = FarmSpots.deal(&"dew", world, day, deck, COUNT * 3, 10)
	_key = [world, day]
	_sites.make_read_only()
	return _sites

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "dew_trays", slot, day, _pick)

static func _pick(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var paths := SurveyNails.paths(farm)
	var nails := SurveyNails.spots(farm, day)
	for at: Vector2 in Clearance.order(farm.world_seed, day, slot, sites, COUNT):
		if Terrain.cell_at(at) in paths and OldShapes.open(farm, at) and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			return at
	return Vector2.INF

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(id.to_int(), 0, false), "dew": true})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._dew_turns:
		var turn: Dictionary = walkers.farm._dew_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "dew", str(KnockStones.grid_id(turn.at)), "tilt", turn.answer.mode, player)
