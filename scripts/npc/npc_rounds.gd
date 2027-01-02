class_name NpcRounds
extends RefCounted
## The daily rounds Bram, Dr. Lin and Kestrel walk (slice 372): data/npc_rounds.json.
## Only the sums: the host steps each figure (GameState.tick_npc_rounds), the state
## travels in the farm snapshot, and whoever draws a figure asks GameState.npc_pose.
##
## A route is a LOOP of points walked forward only. A figure's place is `s`, metres
## along the loop, plus `side`, metres to the left of the path (it steps aside for
## rovers). A figure has no collider: it blocks nothing. Bystanders get WAIT_S.
##
## A yaw is atan2(x, z) of the way the figure faces: a node with that rotation.y has
## its +Z axis pointing that way.

const TABLE: StringName = &"npc_rounds"
const FARM: String = "farm"
const DOME: String = "dome"
## A person on foot this near stops the figure, which faces them.
const TALK_M: float = 2.5
const NEAR_PERSON_M: float = 2.0
## How long it waits for a person, or for a rover it cannot step round, before it walks on.
const WAIT_S: float = 10.0
## A rover this near (or just ahead on the path) is stepped aside for.
const VEHICLE_M: float = 2.8
## "Just ahead": this far past VEHICLE_M along the path.
const AHEAD_M: float = 1.5
const SIDE_MPS: float = 3.0
const SIDE_MAX_M: float = 3.0
## How far it goes around rovers that leave no room within SIDE_MAX_M, on a straight and open stretch.
const AROUND_MAX_M: float = 7.0
## Two bits of path this alike in direction count as one straight stretch (the cosine between them).
const STRAIGHT: float = 0.95
## Room given to a person when stepping round them.
const PASS_M: float = 1.0
const HELD_MAX_S: float = 3600.0
## A long frame is walked in steps no longer than this, and no more than MAX_STEPS of them.
const STEP_S: float = 0.2
const MAX_STEPS: int = 50
const SECONDS_MAX: float = 3600.0
## A shown figure this far behind the host's is put there (follow).
const FOLLOW_SNAP_M: float = 8.0
## Kestrel walks in from the airlock when first seen this soon after arriving.
const ARRIVE_WINDOW_H: float = 0.5
const DAY_MAX: int = 1000000000
const EPS: float = 0.01
## How finely `carried` looks along a leg's new line.
const CARRY_STEP_M: float = 0.1
const KEYS: Array[String] = ["s", "side", "held", "yaw", "day"]

static var _src: Variant = null
static var _routes: Dictionary = {}
static var _order: Array[String] = []
static var _speed: float = 1.4


## The characters, in the table's order.
static func ids() -> Array[String]:
	_read()
	return _order.duplicate()


static func has(id: String) -> bool:
	_read()
	return _routes.has(id)


static func display_name(id: String) -> String:
	_read()
	return str((_routes[id] as Dictionary)["name"]) if _routes.has(id) else ""


static func walk_speed() -> float:
	_read()
	return _speed


## True for a character who is only there while Kestrel is at the dome.
static func flare_only(id: String) -> bool:
	_read()
	return _routes.has(id) and bool((_routes[id] as Dictionary)["flare_only"])


## Metres round the whole loop, or 0 for no such character.
static func route_length(id: String) -> float:
	_read()
	return float((_routes[id] as Dictionary)["length"]) if _routes.has(id) else 0.0


## The route's points in order: [{ "zone": String, "at": Vector2, "s": float }].
static func route_points(id: String) -> Array[Dictionary]:
	_read()
	var out: Array[Dictionary] = []
	if not _routes.has(id):
		return out
	var route: Dictionary = _routes[id]
	for i: int in (route["pts"] as PackedVector2Array).size():
		out.append({ "zone": route["zones"][i], "at": route["pts"][i], "s": route["cum"][i] })
	return out


## The day's stops in hour order: [{ "hour": float, "point": int, "s": float, "zone": String, "at": Vector2 }].
static func stops(id: String) -> Array[Dictionary]:
	_read()
	var out: Array[Dictionary] = []
	if not _routes.has(id):
		return out
	var route: Dictionary = _routes[id]
	for stop: Dictionary in route["stops"]:
		var point: int = stop["point"]
		out.append({ "hour": stop["hour"], "point": point, "s": stop["s"], "zone": route["zones"][point], "at": route["pts"][point] })
	return out


## How much further `s` gets by walking `ground` metres from `s`: the same number, but on
## a detour (NpcDetours) a leg can be longer or shorter on the ground than as authored.
static func advance(id: String, s: float, ground: float, detour: Dictionary = {}) -> float:
	_read()
	return _advance(_routes[id], s, ground, detour) if _routes.has(id) else 0.0


## Where `s` metres along the loop is: { "zone": String, "at": Vector2, "dir": Vector2 }
## (dir: the way the path goes there, a unit vector). {} for no such character.
static func point_at(id: String, s: float, detour: Dictionary = {}) -> Dictionary:
	_read()
	if not _routes.has(id):
		return {}
	return _point(_routes[id], s, detour)


## How far along the loop the stop for this hour is, or -1 for no such character.
static func target_distance(id: String, hour: float) -> float:
	_read()
	if not _routes.has(id):
		return -1.0
	var route: Dictionary = _routes[id]
	return float((route["stops"][_stop_index(route, hour)] as Dictionary)["s"])


## One character's state after `seconds` more. `vehicles` and `people` are farm (x, z)
## places: rovers on the farm and players on foot there. `open` (from, to -> bool) says whether the
## ground between two places can be walked; without it no figure leaves its path by more than
## SIDE_MAX_M. The state given is not changed.
static func step(state: Dictionary, id: String, hour: float, day: int, seconds: float, vehicles: Array[Vector2], people: Array[Vector2], detour: Dictionary = {}, prompt: Vector2 = Vector2.INF, open: Callable = Callable()) -> Dictionary:
	_read()
	if not _routes.has(id):
		return {}
	var route: Dictionary = _routes[id]
	var length: float = route["length"]
	if not is_finite(hour):
		hour = 0.0
	day = clampi(day, 0, DAY_MAX)
	var stop: Dictionary = route["stops"][_stop_index(route, hour)]
	var target: float = stop["s"]
	var now: Dictionary = clean_state(state, id)
	if now.is_empty() or int(now["day"]) != day:
		var from: float = target
		if now.is_empty() and bool(route["flare_only"]) and fposmod(hour - float(route["arrives"]), 24.0) < ARRIVE_WINDOW_H:
			from = 0.0
		var facing: float = _stop_yaw(route, stop, detour) if is_equal_approx(from, target) else _yaw_of(_point(route, from, detour)["dir"])
		return { "s": from, "side": 0.0, "held": 0.0, "yaw": facing, "day": day }
	var s: float = now["s"]
	var side: float = now["side"]
	var held: float = now["held"]
	var yaw: float = now["yaw"]
	# An endless step is the longest one; NaN is no step at all.
	var left: float = 0.0 if is_nan(seconds) else clampf(seconds, 0.0, SECONDS_MAX)
	var dt_most: float = maxf(STEP_S, left / float(MAX_STEPS))
	var nobody: Array[Vector2] = []
	var solids: Array[Rect2] = _solids_of(detour)
	while left > 0.0:
		var dt: float = minf(left, dt_most)
		left -= dt
		var spot: Dictionary = _point(route, s, detour)
		var dir: Vector2 = spot["dir"]
		var normal: Vector2 = Vector2(-dir.y, dir.x)
		var base: Vector2 = spot["at"]
		var remaining: float = _ahead(target - s, length)
		# Beside a building it walks the last hair too: every place is one the side step was checked for.
		if remaining <= (EPS if solids.is_empty() else 0.0):
			s = target
			remaining = 0.0
		if spot["zone"] != FARM:
			# Nothing drives or walks in the dome's view of the figure.
			side = 0.0
			held = 0.0
			if remaining > 0.0:
				s = _forward(s, minf(_advance(route, s, _speed * dt, detour), remaining), target, length)
				yaw = _yaw_of(dir)
			else:
				yaw = _stop_yaw(route, stop, detour)
			continue
		var me: Vector2 = base + normal * side
		var person: Variant = _nearest(people, me, NEAR_PERSON_M)
		if person == null and prompt.distance_to(me) <= TALK_M:
			person = prompt
		var passing: bool = held >= WAIT_S
		var next_s: float = s
		if remaining > 0.0:
			next_s = _forward(s, minf(_advance(route, s, _speed * dt, detour), remaining), target, length)
		var next: Dictionary = _point(route, next_s, detour)
		var next_dir: Vector2 = next["dir"]
		var next_normal: Vector2 = Vector2(-next_dir.y, next_dir.x)
		# A side step goes no further than what was built lets it, here and at the next place.
		var fits: Callable = func(at: float) -> bool:
			return _side_fits(solids, base, normal, at) and _side_fits(solids, next["at"], next_normal, at) and not NpcDetours.hits_any(base + normal * at, (next["at"] as Vector2) + next_normal * at, solids)
		# Sideways: clear of the rovers, and of the people it has waited for.
		var wanted: float = _wanted_side(base, dir, normal, side, vehicles, people if passing else nobody, Callable() if solids.is_empty() else fits)
		if open.is_valid() and _room_at(base, dir, normal, wanted, vehicles) < 0.0:
			var around: float = _way_around(route, s, remaining, detour, spot, side, vehicles, open)
			if is_finite(around) and next["zone"] == FARM and remaining > 0.0:
				# Where the path turns a little, the next place can need a wider step than this one.
				var later: float = _way_around(route, next_s, _ahead(target - next_s, length), detour, next, side, vehicles, open)
				if is_finite(later) and later * around > 0.0 and absf(later) > absf(around):
					around = later
			if is_finite(around) and (solids.is_empty() or bool(fits.call(around))):
				wanted = around
		side = clampf(move_toward(side, wanted, SIDE_MPS * dt), -AROUND_MAX_M, AROUND_MAX_M)
		me = base + normal * side
		var waiting: bool = false
		if person != null:
			waiting = true
			if not passing or remaining <= 0.0:
				yaw = _yaw_of((person as Vector2) - me, yaw)
		elif remaining <= 0.0:
			yaw = _stop_yaw(route, stop, detour)
		if remaining > 0.0 and (person == null or passing):
			var there: Vector2 = (next["at"] as Vector2) + next_normal * side
			var blocked: bool = next["zone"] == FARM and _walks_into(vehicles, me, there)
			if blocked:
				waiting = true
			# Still coming in to pass a wall: walk on once clear of it. `wanted` always fits,
			# so that takes no longer than the side step.
			var clear: bool = side == 0.0 or solids.is_empty() or bool(fits.call(side))
			if clear and (not blocked or passing):
				s = next_s
				yaw = _yaw_of(dir)
		held = minf(held + dt, HELD_MAX_S) if waiting else 0.0
	return { "s": s, "side": side, "held": held, "yaw": wrapf(yaw, -PI, PI), "day": day }


## What to draw: { "zone", "at": Vector2 (the route point plus the side step), "s", "side",
## "walking": bool, "yaw" }. With no (or a bad) state it is the hour's stop. {} for no such character.
static func pose(state: Variant, id: String, hour: float, detour: Dictionary = {}) -> Dictionary:
	_read()
	if not _routes.has(id):
		return {}
	var route: Dictionary = _routes[id]
	if not is_finite(hour):
		hour = 0.0
	var stop: Dictionary = route["stops"][_stop_index(route, hour)]
	var now: Dictionary = clean_state(state, id)
	if now.is_empty():
		now = { "s": stop["s"], "side": 0.0, "held": 0.0, "yaw": _stop_yaw(route, stop, detour), "day": 0 }
	var s: float = now["s"]
	var spot: Dictionary = _point(route, s, detour)
	var dir: Vector2 = spot["dir"]
	var side: float = now["side"] if spot["zone"] == FARM else 0.0
	var remaining: float = _ahead(float(stop["s"]) - s, float(route["length"]))
	var held: float = now["held"]
	return {
		"zone": spot["zone"],
		"at": (spot["at"] as Vector2) + Vector2(-dir.y, dir.x) * side,
		"s": s,
		"side": side,
		"walking": remaining > 0.0 and (held <= 0.0 or held >= WAIT_S),
		"yaw": now["yaw"],
	}


## For a guest's screen, which hears the host's `s` about once a second: the distance to
## show after `seconds` more. Forward along the loop at up to twice the walking speed,
## and straight there when it is more than FOLLOW_SNAP_M behind (or ahead).
static func follow(id: String, shown_s: float, host_s: float, seconds: float, detour: Dictionary = {}) -> float:
	_read()
	if not _routes.has(id) or not is_finite(host_s):
		return 0.0
	var length: float = (_routes[id] as Dictionary)["length"]
	host_s = fposmod(host_s, length)
	if host_s >= length:
		host_s = 0.0
	if not is_finite(shown_s) or not is_finite(seconds):
		return host_s
	var gap: float = fposmod(host_s - shown_s, length)
	if gap > FOLLOW_SNAP_M:
		return host_s
	var go: float = _advance(_routes[id], shown_s, 2.0 * _speed * maxf(seconds, 0.0), detour)
	if go >= gap:
		return host_s
	var out: float = fposmod(shown_s + go, length)
	return out if out < length else 0.0


## One saved state made safe, or {} when it is not one.
static func clean_state(value: Variant, id: String) -> Dictionary:
	_read()
	if not value is Dictionary or not _routes.has(id):
		return {}
	var numbers: Dictionary = {}
	for key: String in KEYS:
		var part: Variant = (value as Dictionary).get(key)
		if typeof(part) != TYPE_INT and typeof(part) != TYPE_FLOAT:
			return {}
		if not is_finite(float(part)):
			return {}
		numbers[key] = float(part)
	if numbers["day"] < 0.0 or numbers["day"] > float(DAY_MAX) or numbers["s"] < -1.0e6 or numbers["s"] > 1.0e6:
		return {}
	var length: float = (_routes[id] as Dictionary)["length"]
	var s: float = fposmod(numbers["s"], length)
	return {
		"s": s if s < length else 0.0,
		"side": clampf(numbers["side"], -AROUND_MAX_M, AROUND_MAX_M),
		"held": clampf(numbers["held"], 0.0, HELD_MAX_S),
		"yaw": wrapf(numbers["yaw"], -PI, PI),
		"day": int(numbers["day"]),
	}


## The saved table made safe: known characters with good states. Anything else is dropped.
static func clean(value: Variant) -> Dictionary:
	_read()
	var out: Dictionary = {}
	if not value is Dictionary:
		return out
	for id: String in _order:
		var state: Dictionary = clean_state((value as Dictionary).get(id), id)
		if not state.is_empty():
			out[id] = state
	return out


# ---- inside ----

static func _yaw_of(way: Vector2, fallback: float = 0.0) -> float:
	return atan2(way.x, way.y) if way.length_squared() > 1.0e-8 else fallback


## Metres forward round the loop to get `gap` further; a hair behind counts as there.
static func _ahead(gap: float, length: float) -> float:
	var out: float = fposmod(gap, length)
	return 0.0 if out > length - 0.05 else out


static func _forward(s: float, go: float, target: float, length: float) -> float:
	if go >= _ahead(target - s, length) - 1.0e-6:
		return target
	var out: float = fposmod(s + go, length)
	return out if out < length else 0.0


static func _stop_index(route: Dictionary, hour: float) -> int:
	var list: Array = route["stops"]
	var found: int = list.size() - 1
	for i: int in list.size():
		if float((list[i] as Dictionary)["hour"]) <= hour:
			found = i
		else:
			break
	return found


static func _stop_yaw(route: Dictionary, stop: Dictionary, detour: Dictionary = {}) -> float:
	var spot: Dictionary = _point(route, stop["s"], detour)
	var fallback: float = _yaw_of(spot["dir"])
	var face: Variant = detour.get("faces", {}).get(stop["point"], stop["face"])
	if face == null:
		return fallback
	return _yaw_of((face as Vector2) - (spot["at"] as Vector2), fallback)


static func _solids_of(detour: Dictionary) -> Array[Rect2]:
	var none: Array[Rect2] = []
	return detour.get("solids", none)


## The ground line of a leg: the detour's, or as authored.
static func _line(route: Dictionary, leg: int, detour: Dictionary) -> PackedVector2Array:
	var legs: Dictionary = detour.get("legs", {})
	if legs.has(leg):
		return legs[leg]
	var pts: PackedVector2Array = route["pts"]
	return PackedVector2Array([pts[leg], pts[(leg + 1) % pts.size()]])


## The leg that `s` (0 to the loop's length) is on: one with a length, never an airlock hop.
static func _leg_of(route: Dictionary, s: float) -> int:
	var cum: PackedFloat64Array = route["cum"]
	for i: int in cum.size() - 1:
		if cum[i + 1] > cum[i] and s >= cum[i] and s < cum[i + 1]:
			return i
	return -1


static func _advance(route: Dictionary, s: float, ground: float, detour: Dictionary) -> float:
	var legs: Dictionary = detour.get("legs", {})
	if legs.is_empty() or not is_finite(s):
		return ground
	var cum: PackedFloat64Array = route["cum"]
	s = fposmod(s, route["length"])
	var leg: int = _leg_of(route, s)
	if leg < 0:
		return ground
	var out: float = 0.0
	# Once round is further than any one step goes.
	for i: int in cum.size():
		var span: float = cum[leg + 1] - cum[leg]
		if span > 0.0:
			var left: float = cum[leg + 1] - s
			var walk: float = NpcDetours.length_of(legs[leg]) / span if legs.has(leg) else 1.0
			if left * walk > ground:
				return out + ground / walk
			ground -= left * walk
			out += left
		leg = (leg + 1) % (cum.size() - 1)
		s = cum[leg]
	return out


## True when a side step of `side` metres from the path's `base` meets nothing solid.
static func _side_fits(solids: Array[Rect2], base: Vector2, normal: Vector2, side: float) -> bool:
	return absf(side) < 0.001 or not NpcDetours.hits_any(base, base + normal * side, solids)


## The side step nearest to `side` that is clear of what was built, `s` metres along the loop:
## a guest's figure is not quite where the host checked its side step.
static func fitting_side(id: String, s: float, side: float, detour: Dictionary) -> float:
	_read()
	var solids: Array[Rect2] = _solids_of(detour)
	if solids.is_empty() or not _routes.has(id):
		return side
	var spot: Dictionary = _point(_routes[id], s, detour)
	var normal := Vector2(-spot["dir"].y, spot["dir"].x)
	if spot["zone"] != FARM or _side_fits(solids, spot["at"], normal, side):
		return side
	var fits: float = 0.0
	var not_fits: float = side
	for i: int in 8:
		var half: float = (fits + not_fits) / 2.0
		if _side_fits(solids, spot["at"], normal, half):
			fits = half
		else:
			not_fits = half
	return fits


## A state carried over from one detour to another without moving the figure on the
## ground more than it must: the nearest place on the same leg's new line, stepped aside
## to where it stood (it eases back in as it walks). At its stop it stays at its stop.
static func carried(state: Dictionary, id: String, hour: float, old: Dictionary, new: Dictionary) -> Dictionary:
	var now: Dictionary = clean_state(state, id)
	if now.is_empty():
		return state
	var route: Dictionary = _routes[id]
	var s: float = now["s"]
	var leg: int = _leg_of(route, s)
	if leg < 0 or route["zones"][leg] != FARM:
		return now
	var was: Dictionary = _point(route, s, old)
	var stood: Vector2 = (was["at"] as Vector2) + Vector2(-was["dir"].y, was["dir"].x) * float(now["side"])
	var solids: Array[Rect2] = _solids_of(new)
	var cum: PackedFloat64Array = route["cum"]
	var line: PackedVector2Array = _line(route, leg, new)
	var ground: float = NpcDetours.length_of(line)
	var tries: PackedFloat64Array = []
	if _ahead(target_distance(id, hour) - s, route["length"]) <= EPS or ground < 0.05:
		tries.append((s - cum[leg]) / (cum[leg + 1] - cum[leg]))
	else:
		var count: int = ceili(ground / CARRY_STEP_M)
		for i: int in count + 1:
			tries.append(float(i) / float(count))
	var best: float = INF
	for part: float in tries:
		# As it will be drawn there: a leg's last place is the first of the next leg, which may turn.
		var at_s: float = lerpf(cum[leg], cum[leg + 1], part)
		var spot: Dictionary = _point(route, at_s, new)
		if spot["zone"] != FARM:
			continue
		var normal := Vector2(-spot["dir"].y, spot["dir"].x)
		var aside: float = clampf((stood - (spot["at"] as Vector2)).dot(normal), -SIDE_MAX_M, SIDE_MAX_M)
		if not _side_fits(solids, spot["at"], normal, aside):
			aside = 0.0
		var off: float = stood.distance_to((spot["at"] as Vector2) + normal * aside)
		# Of two places as near, the one further in on the path.
		if off + 0.05 * absf(aside) < best:
			best = off + 0.05 * absf(aside)
			now["s"] = at_s
			now["side"] = aside
	return clean_state(now, id)


static func _point(route: Dictionary, s: float, detour: Dictionary = {}) -> Dictionary:
	var pts: PackedVector2Array = route["pts"]
	var cum: PackedFloat64Array = route["cum"]
	var dirs: PackedVector2Array = route["dirs"]
	var zones: PackedStringArray = route["zones"]
	var length: float = route["length"]
	s = fposmod(s, length) if is_finite(s) else 0.0
	if s >= length:
		s = 0.0
	var found: int = _leg_of(route, s)
	if found < 0:
		found = int(route["first"])
		s = cum[found]
	if (detour.get("legs", {}) as Dictionary).has(found):
		var line: PackedVector2Array = detour["legs"][found]
		var part: float = (s - cum[found]) / (cum[found + 1] - cum[found])
		var spot: Dictionary = NpcDetours.along(line, part * NpcDetours.length_of(line))
		return { "zone": zones[found], "at": spot["at"], "dir": spot["dir"] if spot["dir"] != Vector2.ZERO else dirs[found] }
	return { "zone": zones[found], "at": pts[found] + dirs[found] * (s - cum[found]), "dir": dirs[found] }


static func _nearest(places: Array[Vector2], me: Vector2, within: float) -> Variant:
	var best: Variant = null
	var best_d: float = within * within
	for place: Vector2 in places:
		var d: float = place.distance_squared_to(me)
		if is_finite(d) and d < best_d:
			best_d = d
			best = place
	return best


## True when going from `me` to `there` goes nearer a rover that is already too near.
static func _walks_into(vehicles: Array[Vector2], me: Vector2, there: Vector2) -> bool:
	for vehicle: Vector2 in vehicles:
		var after: float = vehicle.distance_to(there)
		if is_finite(after) and after < VEHICLE_M and after < vehicle.distance_to(me) - 1.0e-6:
			return true
	return false


## The side step nearest the path that is clear of every rover near it (and of the
## people being passed); the least bad one when none is clear. `fits` (side -> bool), when
## given, rules out steps into what players built; the path itself always fits.
static func _wanted_side(base: Vector2, dir: Vector2, normal: Vector2, side: float, vehicles: Array[Vector2], people: Array[Vector2], fits: Callable = Callable()) -> float:
	var lats: PackedFloat64Array = []
	var gaps: PackedFloat64Array = []
	for vehicle: Vector2 in vehicles:
		_add_obstacle(lats, gaps, vehicle - base, dir, normal, VEHICLE_M, AHEAD_M)
	for person: Vector2 in people:
		_add_obstacle(lats, gaps, person - base, dir, normal, PASS_M, NEAR_PERSON_M)
	if lats.is_empty():
		return 0.0
	var tries: PackedFloat64Array = [0.0, SIDE_MAX_M, -SIDE_MAX_M]
	for i: int in lats.size():
		tries.append(clampf(lats[i] + gaps[i], -SIDE_MAX_M, SIDE_MAX_M))
		tries.append(clampf(lats[i] - gaps[i], -SIDE_MAX_M, SIDE_MAX_M))
	var best: float = 0.0
	var best_room: float = -INF
	var best_cost: float = INF
	for at: float in tries:
		if at != 0.0 and fits.is_valid() and not bool(fits.call(at)):
			continue
		var room: float = INF
		for i: int in lats.size():
			room = minf(room, absf(lats[i] - at) - gaps[i])
		room = minf(room, 0.0) if room > -1.0e-4 else room
		# Nearest the path first; of two as near, the one nearer where it stands.
		var cost: float = absf(at) + 0.001 * absf(at - side)
		if room > best_room + 1.0e-6 or (absf(room - best_room) <= 1.0e-6 and cost < best_cost):
			best = at
			best_room = room
			best_cost = cost
	return best


## How much room a figure at side step `at` has beside the rovers near it: below zero when one is too near.
static func _room_at(base: Vector2, dir: Vector2, normal: Vector2, at: float, vehicles: Array[Vector2]) -> float:
	var lats: PackedFloat64Array = []
	var gaps: PackedFloat64Array = []
	for vehicle: Vector2 in vehicles:
		_add_obstacle(lats, gaps, vehicle - base, dir, normal, VEHICLE_M, AHEAD_M)
	var room: float = INF
	for i: int in lats.size():
		room = minf(room, absf(lats[i] - at) - gaps[i])
	return 0.0 if room > -1.0e-4 and room < 0.0 else room


## The side step that leads around rovers with no room between them, up to AROUND_MAX_M from the path, or INF
## when there is none. The path has to run straight until they are all behind, the stop has to lie beyond them, and
## the ground has to be open on the way out, beside them and on the way back.
static func _way_around(route: Dictionary, s: float, remaining: float, detour: Dictionary, spot: Dictionary, side: float, vehicles: Array[Vector2], open: Callable) -> float:
	var base: Vector2 = spot["at"]
	var dir: Vector2 = spot["dir"]
	var normal := Vector2(-dir.y, dir.x)
	var lats: PackedFloat64Array = []
	var gaps: PackedFloat64Array = []
	var past: float = 0.0
	for vehicle: Vector2 in vehicles:
		var before: int = lats.size()
		_add_obstacle(lats, gaps, vehicle - base, dir, normal, VEHICLE_M, AHEAD_M, AROUND_MAX_M)
		if lats.size() > before:
			past = maxf(past, (vehicle - base).dot(dir) + VEHICLE_M)
	if past <= 0.0 or remaining <= past:
		return INF
	for i: int in range(1, ceili(past) + 1):
		var ahead: Dictionary = _point(route, s + _advance(route, s, minf(float(i), past), detour), detour)
		if ahead["zone"] != FARM or (ahead["dir"] as Vector2).dot(dir) < STRAIGHT:
			return INF
	var best: float = INF
	var best_cost: float = INF
	for i: int in lats.size():
		for at: float in [lats[i] + gaps[i], lats[i] - gaps[i]]:
			# The shorter way, but one that is begun is kept.
			var cost: float = absf(at) + absf(at - side)
			if absf(at) > AROUND_MAX_M or cost >= best_cost or _room_at(base, dir, normal, at, vehicles) < 0.0:
				continue
			var me: Vector2 = base + normal * side
			var out: Vector2 = base + normal * at
			if _walks_into(vehicles, me, out) or _walks_into(vehicles, me, me.lerp(out, 0.5)):
				continue
			if bool(open.call(me, out)) and bool(open.call(out, out + dir * past)) and bool(open.call(out + dir * past, base + dir * past)):
				best = at
				best_cost = cost
	return best


static func _add_obstacle(lats: PackedFloat64Array, gaps: PackedFloat64Array, away: Vector2, dir: Vector2, normal: Vector2, radius: float, ahead: float, aside: float = SIDE_MAX_M) -> void:
	var along: float = away.dot(dir)
	var lateral: float = away.dot(normal)
	if not is_finite(along) or not is_finite(lateral):
		return
	if along <= -radius or along >= radius + ahead or absf(lateral) >= radius + aside:
		return
	lats.append(lateral)
	# Beside or behind it only the room left is needed; ahead, all of it.
	gaps.append(radius if along >= 0.0 else sqrt(maxf(0.0, radius * radius - along * along)))


static func _read() -> void:
	var raw: Variant = DataManager.get_raw(TABLE)
	if is_same(raw, _src) and (not _routes.is_empty() or raw == null):
		return
	_src = raw
	_routes = {}
	_order = []
	_speed = 1.4
	if not raw is Dictionary:
		return
	var speed: Variant = (raw as Dictionary).get("walk_speed_mps")
	if (speed is float or speed is int) and is_finite(float(speed)) and float(speed) > 0.05:
		_speed = minf(float(speed), 20.0)
	var characters: Variant = (raw as Dictionary).get("characters")
	if not characters is Array:
		return
	for entry: Variant in characters:
		if not entry is Dictionary:
			continue
		var id: Variant = (entry as Dictionary).get("id")
		if not id is String or id == "" or _routes.has(id):
			continue
		var route: Dictionary = _parse(entry)
		if route.is_empty():
			push_error("npc_rounds: '%s' has a bad route or stops." % id)
			continue
		_routes[id] = route
		_order.append(id)


static func _xz(value: Variant, from: int) -> Variant:
	if not value is Array or (value as Array).size() != from + 2:
		return null
	var x: Variant = value[from]
	var z: Variant = value[from + 1]
	if not (x is float or x is int) or not (z is float or z is int) or not is_finite(float(x)) or not is_finite(float(z)):
		return null
	return Vector2(float(x), float(z))


## One character's table entry, or {} when it cannot be walked.
static func _parse(entry: Dictionary) -> Dictionary:
	var points: Variant = entry.get("route")
	var listed: Variant = entry.get("stops")
	if not points is Array or not listed is Array or (points as Array).size() < 2 or (listed as Array).is_empty():
		return {}
	var zones: PackedStringArray = []
	var pts: PackedVector2Array = []
	for point: Variant in points:
		var at: Variant = _xz(point, 1)
		if at == null or not point[0] is String or not point[0] in [FARM, DOME]:
			return {}
		zones.append(point[0])
		pts.append(at)
	var count: int = pts.size()
	var cum: PackedFloat64Array = [0.0]
	var dirs: PackedVector2Array = []
	var first: int = -1
	for i: int in count:
		var j: int = (i + 1) % count
		var span: float = 0.0
		var way: Vector2 = Vector2(0.0, 1.0)
		if zones[i] == zones[j]:
			span = pts[i].distance_to(pts[j])
			if span < 0.05:
				return {}  # two points on one spot: no way to face
			way = (pts[j] - pts[i]) / span
			if first < 0:
				first = i
		dirs.append(way)
		cum.append(cum[i] + span)
	if first < 0:
		return {}
	var stops_out: Array = []
	for stop: Variant in listed:
		if not stop is Dictionary:
			return {}
		var point: Variant = (stop as Dictionary).get("point")
		var hour: Variant = (stop as Dictionary).get("from_hour")
		if not (point is float or point is int) or not (hour is float or hour is int):
			return {}
		var index: int = int(point)
		if index < 0 or index >= count or not is_finite(float(hour)) or float(hour) < 0.0 or float(hour) >= 24.0:
			return {}
		if cum[index + 1] <= cum[index]:
			return {}  # a stop is never the near side of an airlock hop
		stops_out.append({ "hour": float(hour), "point": index, "s": cum[index], "face": _xz((stop as Dictionary).get("face"), 0) })
	stops_out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hour"]) < float(b["hour"]))
	var arrives: Variant = entry.get("arrives_hour", 0.0)
	return {
		"name": str(entry.get("name", entry.get("id"))),
		"flare_only": entry.get("flare_only") == true,
		"arrives": float(arrives) if (arrives is float or arrives is int) and is_finite(float(arrives)) else 0.0,
		"zones": zones,
		"pts": pts,
		"cum": cum,
		"dirs": dirs,
		"first": first,
		"length": cum[count],
		"stops": stops_out,
	}
