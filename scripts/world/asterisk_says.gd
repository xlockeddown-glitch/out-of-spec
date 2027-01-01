class_name AsteriskSays
extends RefCounted

const FarmSpots := preload("res://scripts/world/farm_spots.gd")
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

# Shared open ground, dealt in this game's own order.
static func spots(world: int, day: int) -> Array[Vector2]:
	if _key == [world, day]:
		return _spots
	_spots = FarmSpots.deal(&"asterisk", world, day, FarmSpots.shuffled("warm_rock", world, day), COUNT * 4, 9)
	_spots.make_read_only()
	_key = [world, day]
	return _spots

static func place(farm: Node, slot: int, day: int) -> Vector2:
	return KeptSpots.today(farm, "asterisk_says", slot, day, _pick)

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
