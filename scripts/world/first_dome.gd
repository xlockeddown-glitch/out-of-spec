class_name FirstDome
extends RefCounted
## The lab dome as it stood before it grew (slice 1239). The day's finds, nails, border stones and small games
## are still dealt round this one, so a farm that is already saved keeps every place it had. Afterwards only
## what stands in the way of the real dome (LabDome) takes another spot.
## Nothing here is drawn, and nothing walks or drives by it.

const DOOR := Vector2(22.6, 11.1)
const CENTER := Vector2(18.5, 7.0)
const R: float = 5.0
## The new ways only count this near the real dome. Farther out they run beside the old ones.
const NEAR_M: float = 14.0
const PORCH_AT := Vector2(22.035, 10.393)
const PORCH_HALF := Vector2(1.7, 0.9)
## The round part and the porch, as the roads and the map's filling keep off them.
const FOOT := Rect2(13.0, 1.5, 11.0, 11.0)
const TIN := Rect2(19.70, 0.50, 1.95, 1.6)
const TIN_AT := Vector2(21.2, 1.6)
const SHELF := Vector2(25.0, 7.0)
const STOP := Vector3(16.0, 0.05, 13.5)
const MUGS := [Vector2(23, 15.3), Vector2(25, 7), Vector2(29, 13)]
## The stand that was behind the big boulder until slice 1262.
const BOULDER_MUGS := [Vector2(23.3, 1), Vector2(25, 1), Vector2(25, 3)]
## Dr. Lin's steps by the door: where she walks now, to where she walked then.
const WALK := {
	Vector2(26.8, 16.4): Vector2(24.6, 13.1), Vector2(31.2, 13.6): Vector2(30.6, 8.5),
	Vector2(31.3, 13.7): Vector2(30.9, 8.7), Vector2(26.9, 16.5): Vector2(24.7, 13.2),
	Vector2(26.7, 16.3): Vector2(24.5, 13.0), Vector2(27.2, 18.6): Vector2(27.0, 16.0),
	Vector2(26.9, 18.3): Vector2(26.6, 15.4), Vector2(26.85, 16.45): Vector2(24.65, 13.15),
}

static var _legs: Array[Array] = []
static var _new_ways: Array[Array] = []
static var _old_ways: Array[Array] = []
static var _nodes := PackedVector2Array()
static var _outlines: Array[PackedVector2Array] = []


## An empty farm with the first dome on it, for dealing. The caller frees it.
static func bare(world_seed: int) -> Node:
	var farm: Node = GameState.get_script().new()
	farm.world_seed = world_seed
	farm.set_meta(&"first_dome", true)
	return farm


## The mug stands. The one by the dome's door moved with the door, and the next one out from behind a boulder.
static func mugs() -> Array:
	return [MUGS, BOULDER_MUGS] + MugTrays.POINTS.slice(2)


static func route(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = NpcRounds.route_points(id)
	for point: Dictionary in out:
		for now: Vector2 in WALK:
			if now.distance_to(point.at) < 0.01:
				point.at = WALK[now]
				break
	return out


static func stops() -> Array[Vector3]:
	return _stops(true)


## Every leg a rover on autopilot drove between the farm's stops and the parking strip at Bram's bay.
static func legs() -> Array[Array]:
	_drive()
	return _legs


static func nodes() -> PackedVector2Array:
	_drive()
	return _nodes


static func outlines() -> Array[PackedVector2Array]:
	_drive()
	return _outlines


## Whether something `half` wide at `at` would stand in the real dome or right against its walls.
static func at_the_dome(at: Vector2, half: float) -> bool:
	return at.distance_to(LabDome.CENTER) < LabDome.R + LabDome.CLEAR_M + half or Geometry2D.is_point_in_polygon(at, LabDome.porch(LabDome.CLEAR_M + half))


## Whether the real dome needs `at`: it stands within `half` of its walls, or in a way that leads round it
## or to its door and was not there before. Everything else on the farm stays where it was dealt.
static func in_the_way(at: Vector2, half: float) -> bool:
	if at_the_dome(at, half):
		return true
	if at.distance_to(LabDome.CENTER) > NEAR_M:
		return false
	_drive()
	return _on_way(_new_ways, at, half) and not _on_way(_old_ways, at, half)


static func _on_way(ways: Array[Array], at: Vector2, half: float) -> bool:
	return ways.any(func(way: Array) -> bool:
		return at.distance_to(Geometry2D.get_closest_point_to_segment(at, way[0], way[1])) < way[2] + half)


static func _drive() -> void:
	if not _legs.is_empty():
		return
	var solids: Array[Array] = RoverAutopilot.SOLID_BOXES.duplicate()
	for i: int in solids.size():
		if solids[i][0] == LabDome.PORCH_AT:
			solids[i] = [PORCH_AT, PORCH_HALF, LabDome.PORCH_TURN]
		elif solids[i][0] == GameState.Gnats.TREE:
			solids[i] = [SHELF, solids[i][1], solids[i][2]]
	solids.append([CENTER, Vector2(-1.0, R), 0.0])
	RoverAutopilot.among(solids, func() -> void:
		_legs = _all_legs(_stops(true))
		_nodes = RoverAutopilot._nodes.duplicate()
		_outlines = RoverAutopilot.solid_outlines())
	for leg: Array in _legs:
		_old_ways.append([leg[0], leg[1], Terrain.ROVER_HALF_WIDTH_M])
	# With the shelf in its usual place, whichever one this farm uses: a deal goes by the seed alone.
	RoverAutopilot.among(RoverAutopilot.solids(), func() -> void:
		for leg: Array in _all_legs(_stops(false)):
			if leg not in _legs:
				_new_ways.append([leg[0], leg[1], Terrain.ROVER_HALF_WIDTH_M]))
	for id: String in NpcRounds.ids():
		var then: Array[Dictionary] = route(id)
		var now: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in now.size():
			if now[i].zone != NpcRounds.FARM or now[i - 1].zone != NpcRounds.FARM:
				continue
			_old_ways.append([then[i - 1].at, then[i].at, Walker.RADIUS_M * 2.0])
			if now[i].at != then[i].at or now[i - 1].at != then[i - 1].at:
				_new_ways.append([now[i - 1].at, now[i].at, Walker.RADIUS_M * 2.0])


static func _stops(first: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for id: String in RoverAutopilot.stop_ids():
		out.append(STOP if first and id == "dome_door" else RoverAutopilot.stop_position(id))
	for x: float in [14.9, 16.0, 17.0, 19.0, 21.0]:
		for z: float in [-3.0, -2.0, -1.0]:
			out.append(Vector3(x, 0.05, z))
	return out


static func _all_legs(places: Array[Vector3]) -> Array[Array]:
	var seen: Dictionary[Array, bool] = {}
	for start: Vector3 in places:
		for goal: Vector3 in places:
			var here := start
			for hop: int in 12:
				var next := RoverAutopilot.waypoint(here, goal)
				if here.is_equal_approx(next):
					break
				seen[[Vector2(here.x, here.z), Vector2(next.x, next.z)]] = true
				here = next
	return Array(seen.keys(), TYPE_ARRAY, &"", null)
