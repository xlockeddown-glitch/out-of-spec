class_name FrostZippers
extends RefCounted

const COUNT := 4
const RADIUS := 0.9
const WIDTH := Terrain.SIZE_M / Terrain.CELL_M
static var _day: Array = []
static var _spots: Array[Vector2] = []
static var _traffic: Array[Array] = []

# Keep the whole walk clear, including the last leg back to the first stop.
static func _routes() -> void:
	for id: String in NpcRounds.ids():
		var route := NpcRounds.route_points(id)
		for i: int in route.size():
			if route[i].zone == NpcRounds.FARM and route[i - 1].zone == NpcRounds.FARM:
				_traffic.append([route[i - 1].at, route[i].at, 3.0])
	var stops: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		stops.append(RoverAutopilot.stop_position(id))
	# Include starts along the parking strip at Bram's bay.
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			stops.append(Vector3(x, 0.05, z))
	for start: Vector3 in stops:
		for goal: Vector3 in stops:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				if here.is_equal_approx(next):
					break
				var leg := [Vector2(here.x, here.z), Vector2(next.x, next.z), Terrain.ROVER_HALF_WIDTH_M + RADIUS]
				if leg not in _traffic:
					_traffic.append(leg)
				if next.is_equal_approx(goal):
					break
				here = next

static func _clear(at: Vector2) -> bool:
	for leg: Array in _traffic:
		if Geometry2D.get_closest_point_to_segment(at, leg[0], leg[1]).distance_to(at) < leg[2]:
			return false
	return true

# The survey's unbuilt bands already exclude roads, water, both dew layouts,
# homes and lanes. Read them before looking at today's buildings or any player.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _day == [world, day]:
		return _spots
	if _traffic.is_empty():
		_routes()
	var ground := FarmBorders.open_ground(world)
	var kept := [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]
	Forage._sites = Forage._sites.duplicate()
	var taken := KnockStones.spots(world, day) + OldShapes.sites(world, day)
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		for point: Vector2 in row:
			taken.append(point)
	var bare: Node = GameState.get_script().new()
	bare.world_seed = world
	var paths := SurveyNails.paths(bare)
	taken.append_array(SurveyNails.spots(bare, day))
	bare.free()
	var free: Array[Vector2] = []
	for band: Array in SurveyNails._bands_for(world, day):
		for at: Vector2 in band:
			var cell := Terrain.cell_at(at)
			if cell in paths and ground.is_free(at, RADIUS, {cell: true}) and _clear(at) \
					and not taken.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 3):
				free.append(at)
	# Favor the shady side of the lab and the cave approaches. A remote
	# spare carries its own condenser elbow. Deal all mains before spares.
	var anchors: Array[Vector2] = [RoverAutopilot.DOME_AT + Vector2.UP * RoverAutopilot.DOME_R]
	for pad: Vector3 in [GameState.MINE_PAD, GameState.AQUIFER_PAD, GameState.ICE_PAD]:
		anchors.append(Vector2(pad.x, pad.z))
	var roll := ZoneDepth.stream(world, "rime", 0, day)
	_spots = []
	for i: int in COUNT * 3:
		var best := INF
		var point := Vector2.INF
		for j: int in free.size():
			var cost := free[j].distance_to(anchors[i % COUNT]) + ZoneDepth.draw(roll, j, 14)
			if cost < best and not _spots.any(func(other: Vector2) -> bool: return other.distance_to(free[j]) < 7):
				best = cost
				point = free[j]
		if not point.is_finite():
			break
		_spots.append(point)
	# On a crowded morning the bands can run out. Try the outer forage grid.
	if _spots.size() < COUNT * 2:
		var layout := Forage.layout(world, day)
		var finds: Array[Dictionary] = layout.finds + Forage.layout(world, day, true).finds
		var cells := Forage.WIDTH * Forage.BAND
		for i: int in cells * 4:
			var at := Forage._candidate((roll + (i / 4) * 1931) % cells, i % 4, true)
			var cell := Terrain.cell_at(at)
			if cell not in paths or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
				continue
			if not ground.is_free(at, RADIUS, {cell: true}) or not Forage._free(at, ground, finds, layout.homes) or not _clear(at):
				continue
			if (taken + _spots).any(func(p: Vector2) -> bool: return p.distance_to(at) < 7):
				continue
			_spots.append(at)
			if _spots.size() == COUNT * 2:
				break
	Forage._ground = kept[0]
	Forage._morning = kept[1]
	Forage._sites = kept[2]
	Forage._pearls = kept[3]
	_spots.make_read_only()
	_day = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	var sites := spots(farm.world_seed, day)
	var nails := SurveyNails.spots(farm, day)
	var paths := SurveyNails.paths(farm)
	for i: int in range(slot, sites.size(), COUNT):
		var at: Vector2 = sites[i]
		var cell := Terrain.cell_at(at)
		if cell in paths and OldShapes.open(farm, at) and not WellRig.on_pad(farm.well_state, cell) \
				and not nails.any(func(p: Vector2) -> bool: return p.distance_to(at) <= 3):
			return at
	return Vector2.INF

# A pose may arrive ahead of the layout. Pack the exact soil cell and the curl.
static func pose_id(turn: Dictionary) -> String:
	var cell := Terrain.cell_at(turn.at) + Vector2i.ONE * (WIDTH / 2)
	return str((cell.x + cell.y * WIDTH) * MugCall.TIERS.size() + turn.tier)

static func valid_pose(id: String) -> bool:
	return id == str(clampi(id.to_int(), 0, WIDTH * WIDTH * MugCall.TIERS.size() - 1))

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	var index: int = id.to_int() / MugCall.TIERS.size()
	var cell := Vector2i(index % WIDTH, index / WIDTH) - Vector2i.ONE * (WIDTH / 2)
	var find := {"at": LayoutSweep._centre(cell), "frost": MugCall.TIERS[id.to_int() % MugCall.TIERS.size()]}
	KnockStones.queue_pose(walkers, who, phase, mode, find)

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._frost_turns:
		var turn: Dictionary = walkers.farm._frost_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "frost", pose_id(turn), "peel", turn.answer.mode, player)
