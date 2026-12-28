class_name AsteriskSays
extends RefCounted

const COUNT := 4
const RADIUS_M := 0.91
static var _key: Array = []
static var _spots: Array[Vector2] = []
static var _lanes := PackedVector2Array()
static var _walks: Array[Array] = []

# Keep outside the hull of all stops and turning corners, including the bay.
static func _traffic(at: Vector2) -> bool:
	if _lanes.is_empty():
		for id: String in RoverAutopilot.stop_ids():
			var p := RoverAutopilot.stop_position(id)
			_lanes.append(Vector2(p.x, p.z))
		for outline: PackedVector2Array in RoverAutopilot.solid_outlines():
			_lanes.append_array(outline)
		_lanes = Geometry2D.convex_hull(_lanes)
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if route[i].zone == "farm" and route[i - 1].zone == "farm":
					_walks.append([route[i].at, route[i - 1].at])
	if Geometry2D.is_point_in_polygon(at, _lanes):
		return true
	for i: int in range(1, _lanes.size()):
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, _lanes[i - 1], _lanes[i])) < 4:
			return true
	for leg: Array in _walks:
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, leg[0], leg[1])) < 3:
			return true
	return false

# The survey already screened these cells for roads, water, both mornings'
# finds and animal homes. Shuffle our own copy. Never take a cell from it.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	var ground := FarmBorders.open_ground(world)
	var busy := KnockStones.spots(world, day) + OldShapes.sites(world, day)
	for row: Array in MugTrays.POINTS + EggRuns.POINTS:
		busy.append_array(row)
	var deck: Array[Vector2] = []
	for band: Array in SurveyNails._bands_for(world, day):
		deck.append_array(band)
	var roll := ZoneDepth.stream(world, "warm_rock", 0, day)
	_spots = []
	for i: int in range(deck.size() - 1, -1, -1):
		var pick := ZoneDepth.draw(roll, i, i + 1)
		var at := deck[pick]
		deck[pick] = deck[i]
		var cell := Terrain.cell_at(at)
		if cell in ground.dressing or not ground.is_free(at, RADIUS_M, {cell: true}) or _traffic(at):
			continue
		if busy.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4):
			continue
		if _spots.any(func(p: Vector2) -> bool: return p.distance_to(at) < 9):
			continue
		_spots.append(at)
		if _spots.size() == COUNT * 4:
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

# The pose can reach a friend before the farm. Send the exact grid cell.
static func pose_id(turn: Dictionary) -> String:
	return str(KnockStones.pose_id(turn.at).to_int() / 10)

static func pose(walkers: Node, who: String, id: String, phase: String, mode: int) -> void:
	KnockStones.queue_pose(walkers, who, phase, mode, {"at": Forage._candidate(id.to_int(), 0, false), "asterisk": true})

static func tell_joiner(walkers: Node, player: String) -> void:
	for who: String in walkers.farm._asterisk_turns:
		var turn: Dictionary = walkers.farm._asterisk_turns[who]
		if turn.answer.mode != MinigameSettings.Mode.OFF:
			walkers.session.tell_pick(who, "asterisk", pose_id(turn), "copy", turn.answer.mode, player)
