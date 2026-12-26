class_name RoverAutopilot
extends RefCounted
## Pure rules and stop data for multi-rover farm autopilot routes (slice 69b).

const TABLE: StringName = &"farm_stops"
const MIN_STOPS: int = 2
const MAX_STOPS: int = 4
## Cruise speed along an autopilot route, m/s [PLACEHOLDER].
const SPEED_MPS: float = 4.0
## Distance from a stop's origin at which the rover advances to the next stop, m [PLACEHOLDER].
const ARRIVE_M: float = 0.5


## All named farm stops in data order.
static func stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in DataManager.get_records(TABLE):
		out.append(entry)
	return out


## All known stop ids in data order.
static func stop_ids() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in DataManager.get_records(TABLE):
		out.append(str(entry["id"]))
	return out


static func is_known_stop(stop_id: String) -> bool:
	return not DataManager.get_record(TABLE, stop_id).is_empty()


static func stop_name(stop_id: String) -> String:
	var rec: Dictionary = DataManager.get_record(TABLE, stop_id)
	return str(rec.get("name", stop_id))


static func stop_position(stop_id: String) -> Vector3:
	var rec: Dictionary = DataManager.get_record(TABLE, stop_id)
	var pos: Variant = rec.get("position", [])
	if pos is Array and (pos as Array).size() == 3:
		return Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return Vector3.ZERO


## Validates a saved `rover_routes` dictionary, or returns "".
static func routes_problem(routes: Variant) -> String:
	if not routes is Dictionary:
		return "'rover_routes' is not a dictionary."
	var dict: Dictionary = routes
	if dict.size() > GameState.MAX_KNOWN_GUESTS + 1:
		return "'rover_routes' has too many entries."
	for rid: Variant in dict:
		if not rid is String or rid == "" or (rid as String).length() > CoopSession.MAX_TEXT or rid == GameState.TUNNEL_ROVER:
			return "'rover_routes' has a bad rover id."
		var entry: Variant = dict[rid]
		if not entry is Dictionary or (entry as Dictionary).size() != 2 or not (entry as Dictionary).has_all(["stops", "index"]):
			return "'rover_routes' has a malformed route."
		var stops_val: Variant = (entry as Dictionary)["stops"]
		var index_val: Variant = (entry as Dictionary)["index"]
		if not stops_val is Array or (stops_val as Array).size() < MIN_STOPS or (stops_val as Array).size() > MAX_STOPS:
			return "'rover_routes' has a route with too few or too many stops."
		for stop: Variant in stops_val:
			if not stop is String or not is_known_stop(stop as String):
				return "'rover_routes' has an unknown stop."
		if (stops_val as Array).count((stops_val as Array)[0]) == (stops_val as Array).size():
			return "'rover_routes' has a route of one repeated stop."
		if not index_val is int or (index_val as int) < 0 or (index_val as int) >= (stops_val as Array).size():
			return "'rover_routes' has a bad stop index."
	return ""


## Advances `current` toward `target` for `delta_s` seconds at SPEED_MPS.
## Returns { "transform": Transform3D, "arrived": bool }.
static func step_toward(current: Transform3D, target: Vector3, delta_s: float) -> Dictionary:
	var flat := Vector3(target.x - current.origin.x, 0.0, target.z - current.origin.z)
	var dist: float = flat.length()
	var step_m: float = SPEED_MPS * maxf(delta_s, 0.0)
	if dist <= ARRIVE_M or dist <= step_m:
		var basis: Basis = Basis.looking_at(flat.normalized(), Vector3.UP) if dist > 0.001 else current.basis
		return { "transform": Transform3D(basis, Vector3(target.x, current.origin.y, target.z)), "arrived": true }
	var dir: Vector3 = flat / dist
	var next_origin: Vector3 = current.origin + dir * step_m
	return { "transform": Transform3D(Basis.looking_at(dir, Vector3.UP), next_origin), "arrived": false }


## Use the pose as the cursor, so even a save halfway round the shed needs no extra state.
## Approach from the north, clear the fuel stand, then line up with the deck.
static func waypoint(here: Vector3, target: Vector3) -> Vector3:
	var at := Vector2(here.x, here.z)
	var goal := Vector2(target.x, target.z)
	var bay := Vector2(16, -2)
	var corner := Vector2(22.6, -8)
	var west := Vector2(11.5, -8)
	var mouth := Vector2(corner.x, bay.y)
	var next: Vector2 = goal
	if goal == bay:
		if at.y == bay.y and at.x >= 14.5:
			next = bay
		elif at.x >= corner.x:
			next = mouth
		elif at.y <= west.y:
			next = corner
		elif at.y > 12.5 and at.x > west.x:
			next = Vector2(west.x, at.y)
		else:
			next = west
	elif at.x > west.x and at.x <= corner.x and at.y >= corner.y and at.y < 0.0:
		if at.y == corner.y:
			if goal.y > corner.y:
				next = west
		elif at.x == corner.x:
			next = corner
		elif at.y >= -3.0:
			next = mouth
		else:
			next = corner
	elif goal.y > 0.0 and at.x == west.x and at.y < goal.y:
		next = Vector2(west.x, goal.y)
	return Vector3(next.x, here.y, next.y)


static func leg_m(here: Vector3, target: Vector3) -> float:
	target.y = here.y
	var metres: float = 0.0
	for i: int in 8:
		var next: Vector3 = waypoint(here, target)
		metres += here.distance_to(next)
		here = next
		if here == target:
			break
	return metres
