class_name CoffeeTruck
extends RefCounted
## The Ice Point, an iced coffee truck (slice 425): data/coffee_truck.json.
## Only the sums. The host steps the truck (GameState.tick_coffee_truck), the state
## travels in the farm snapshot, and whoever draws it asks GameState.coffee_truck_pose.
##
## The truck drives a closed LOOP forward only, like NpcRounds: real roads between the
## plazas (PathNetwork), and at each stop a short pocket off the road, in to a parking
## spot in the plaza and out again. `s` is metres along the loop; home is s = 0.
## It never pushes anyone: people, rovers and the walking figures in its way stop it,
## and after wait_s it hops over them and lands clear.
##
## Hours: the timetable runs on game-day hours 6 to 30 (the day begins at 06:00); what
## `stops()` returns is on the 24 h clock.
##
## A yaw is atan2(x, z) of the way the truck's FRONT points. The model faces -Z, so a
## node showing it turns by yaw + PI. The serving hatch is on the right-hand side (+X).

const TABLE: StringName = &"coffee_truck"
const HOME: String = "home"
const KEYS: Array[String] = ["s", "held", "yaw", "clock", "hop_from", "hop_to"]
## Real seconds in a game hour at the usual pace: what the timetable is worked out with.
const HOUR_S: float = 30.0
## How long a hop takes (Mars gravity: a 3 m arc).
const HOP_S: float = 2.5
const STEP_S: float = 0.2
const MAX_STEPS: int = 50
const SECONDS_MAX: float = 3600.0
const HELD_MAX_S: float = 3600.0
const EPS: float = 0.05
## The clock moving this far (game days, two game minutes) from the step's own time is a jump.
const JUMP_DAYS: float = 2.0 / 1440.0
const DAY_MAX: float = 1.0e9
## Radii of what is in the way: a person, a rover (a circle round its middle) and a walking figure.
const PERSON_M: float = 0.45
const ROVER_M: float = 1.6
const FIGURE_M: float = 0.45
## Corners of the line are rounded: on the real roads a little, in the pockets more.
const ROUND_ROAD_M: float = 1.2
const ROUND_POCKET_M: float = 4.5
const HOME_CLIP_M: float = 8.0
const LEAD_M: float = 5.5
## A landing keeps this far from anybody; the places tried run this far apart.
const LAND_MARGIN_M: float = 0.4
const SCAN_M: float = 0.5
## At a stop when this near its spot.
const AT_M: float = 0.3
## Why nothing can be built or dug on the truck's way.
const LANE_TEXT: String = "The Ice Point drives here. Keep its way clear."  # [PLACEHOLDER]

static var _src: Variant = null
static var _lines_key: Array = []
static var _built: Dictionary = {}
static var _lane: Dictionary[Vector2i, bool] = {}


## One section of data/coffee_truck.json ("truck", "vendor", "orders", "menu"), or {}.
static func row(section: String) -> Dictionary:
	var raw: Variant = DataManager.get_raw(TABLE)
	if raw is Dictionary and (raw as Dictionary).get(section) is Dictionary:
		return (raw as Dictionary)[section]
	return {}


## A number of the truck section, or `fallback`.
static func num(key: String, fallback: float) -> float:
	var value: Variant = row("truck").get(key)
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback


static func speed_mps() -> float:
	return clampf(num("speed_mps", 4.0), 0.5, 20.0)


static func length_m() -> float:
	return clampf(num("length_m", 4.4), 1.0, 10.0)


static func width_m() -> float:
	return clampf(num("width_m", 2.2), 0.5, 5.0)


static func wait_s() -> float:
	return clampf(num("wait_s", 12.0), 0.5, 600.0)


static func order_hold_s() -> float:
	return clampf(num("order_hold_s", 45.0), 0.0, 600.0)


static func hop_height_m() -> float:
	return clampf(num("hop_height_m", 3.0), 0.0, 20.0)


static func hop_reach_m() -> float:
	return clampf(num("hop_reach_m", 20.0), 1.0, 100.0)


static func look_ahead_m() -> float:
	return clampf(num("look_ahead_m", 1.2), 0.0, 10.0)


static func hatch_out_m() -> float:
	return clampf(num("hatch_out_m", 1.6), 0.5, 5.0)


static func serve_near_m() -> float:
	return clampf(num("serve_near_m", 12.0), 1.0, 100.0)


## The day's stops in day order: [{ "id", "name", "leave", "arrive", "until" (24 h clock hours),
## "s", "at": Vector2 (the parking spot), "yaw", "hatch": Vector2, "post": Vector2 (the timetable post; INF at home) }].
## The last one is home, which has no post.
static func stops() -> Array[Dictionary]:
	var plan: Dictionary = _plan()
	var out: Array[Dictionary] = []
	if plan.is_empty():
		return out
	for stop: Dictionary in plan["stops"]:
		out.append({
			"id": stop["id"], "name": stop["name"],
			"leave": fposmod(float(stop["leave"]), 24.0), "arrive": fposmod(float(stop["arrive"]), 24.0),
			"until": fposmod(float(stop["until"]), 24.0),
			"s": stop["s"], "at": stop["at"], "yaw": stop["yaw"],
			"hatch": hatch_of(stop["at"], stop["yaw"]), "post": stop["post"],
		})
	return out


static func has_stop(id: String) -> bool:
	return _stop_index(id) >= 0


## One stop, as `stops()` gives it, or {}.
static func stop(id: String) -> Dictionary:
	var all: Array[Dictionary] = stops()
	var i: int = _stop_index(id)
	return all[i] if i >= 0 else {}


## Metres round the whole loop (0 with no table).
static func loop_length() -> float:
	var plan: Dictionary = _plan()
	return float(plan["length"]) if not plan.is_empty() else 0.0


## The loop as dense points, closed (the last joins the first).
static func loop_points() -> PackedVector2Array:
	var plan: Dictionary = _plan()
	return plan["pts"] if not plan.is_empty() else PackedVector2Array()


## The ground cells the truck's body passes over or stands on, on the whole loop. The roads and
## plazas keep themselves clear; its pockets between them are kept clear by this (Terrain,
## Structures, StonePieces and SurfaceScatter ask). Read-only.
static func lane_cells() -> Dictionary[Vector2i, bool]:
	var plan: Dictionary = _plan()
	if plan.is_empty() or not _lane.is_empty():
		return _lane
	var length: float = plan["length"]
	var steps: int = ceili(length / SCAN_M)
	for i: int in steps:
		var spot: Dictionary = _point(plan, length * i / steps)
		_mark_body(spot["at"], spot["dir"])
	for stop_i: Dictionary in plan["stops"]:
		_mark_body(stop_i["at"], heading_of(stop_i["yaw"]))
	return _lane


static func on_lane(cell: Vector2i) -> bool:
	return lane_cells().has(cell)


## Marks the cells that the body, at `at` with its front to `front`, covers any part of.
static func _mark_body(at: Vector2, front: Vector2) -> void:
	var side := Vector2(-front.y, front.x)
	var half := Vector2(length_m(), width_m()) * 0.5
	var cell_half: float = Terrain.CELL_M * 0.5
	var reach: Vector2 = front.abs() * half.x + side.abs() * half.y
	var low: Vector2i = Terrain.cell_at(at - reach)
	var high: Vector2i = Terrain.cell_at(at + reach)
	var grown: float = cell_half * (absf(front.x) + absf(front.y))
	for z: int in range(low.y, high.y + 1):
		for x: int in range(low.x, high.x + 1):
			var rel: Vector2 = (Vector2(x, z) + Vector2.ONE * 0.5) * Terrain.CELL_M - at
			if absf(rel.dot(front)) < half.x + grown and absf(rel.dot(side)) < half.y + grown:
				_lane[Vector2i(x, z)] = true


## Where a customer stands at the hatch of a truck at `at` facing `yaw`: out from its right-hand side.
static func hatch_of(at: Vector2, yaw: float) -> Vector2:
	return at + right_of(yaw) * (width_m() * 0.5 + hatch_out_m())


## The unit vector out of the truck's right-hand side (the +X of its model).
static func right_of(yaw: float) -> Vector2:
	return Vector2(-cos(yaw), sin(yaw))


## The way the front points, a unit vector.
static func heading_of(yaw: float) -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## The truck's corners (x, z), clockwise from front-left, for a box at `at` facing `yaw`, grown by `grow` all round.
static func box_corners(at: Vector2, yaw: float, grow: float = 0.0) -> PackedVector2Array:
	var f: Vector2 = heading_of(yaw) * (length_m() * 0.5 + grow)
	var r: Vector2 = right_of(yaw) * (width_m() * 0.5 + grow)
	return PackedVector2Array([at + f - r, at + f + r, at - f + r, at - f - r])


## The game-day hour (6 to 30) of a clock in days since the start.
static func day_hour(clock: float) -> float:
	return 6.0 + fposmod(clock, 1.0) * 24.0 if is_finite(clock) else 6.0


## A truck still serving a shift may have missed its departure.
static func shifts_open(id: String, clock: float) -> bool:
	var index: int = _stop_index(id)
	if index < 0 or id == HOME:
		return false
	var list: Array = _plan()["stops"]
	var hour: float = day_hour(clock)
	return hour >= float(list[index]["leave"]) and hour < _next_leave(list, index)


static func jumped(now: Dictionary, clock: float, seconds: float, spd: float) -> bool:
	return now.is_empty() or absf((clock - float(now["clock"])) - seconds / spd) > JUMP_DAYS


## Where on the loop the timetable has the truck at a clock hour (any 24 h hour is taken).
static func scheduled_s(hour: float) -> float:
	var plan: Dictionary = _plan()
	if plan.is_empty():
		return 0.0
	var dh: float = fposmod(hour - 6.0, 24.0) + 6.0 if is_finite(hour) else 6.0
	var list: Array = plan["stops"]
	var home: Dictionary = list.back()
	var prev_s: float = 0.0
	var prev_leave: float = -INF
	for i: int in list.size():
		var stop_i: Dictionary = list[i]
		var leave: float = stop_i["leave"]
		if dh < leave:
			break
		var arrive: float = minf(float(stop_i["arrive"]), _next_leave(list, i))
		if dh < arrive:
			return fposmod(prev_s + (dh - leave) * HOUR_S * speed_mps(), plan["length"])
		prev_s = stop_i["s"]
		prev_leave = leave
	return prev_s if prev_leave > -INF else float(home["s"])


## The state for a truck put where the timetable has it at `clock`.
static func placed(clock: float) -> Dictionary:
	var plan: Dictionary = _plan()
	if plan.is_empty():
		return {}
	var s: float = scheduled_s(day_hour(clock) if is_finite(clock) else 6.0)
	return { "s": s, "held": 0.0, "yaw": _yaw_at(plan, s), "clock": clampf(clock, 0.0, DAY_MAX) if is_finite(clock) else 0.0, "hop_from": -1.0, "hop_to": -1.0 }


## One saved state made safe, or {} when it is not one.
static func clean(value: Variant) -> Dictionary:
	var plan: Dictionary = _plan()
	if plan.is_empty() or not value is Dictionary:
		return {}
	var numbers: Dictionary = {}
	for key: String in KEYS:
		var part: Variant = (value as Dictionary).get(key)
		if typeof(part) != TYPE_INT and typeof(part) != TYPE_FLOAT:
			return {}
		if not is_finite(float(part)):
			return {}
		numbers[key] = float(part)
	if numbers["clock"] < 0.0 or numbers["clock"] > DAY_MAX or absf(float(numbers["s"])) > 1.0e7:
		return {}
	var length: float = plan["length"]
	var s: float = fposmod(numbers["s"], length)
	var hop_from: float = numbers["hop_from"]
	var hop_to: float = numbers["hop_to"]
	var held: float = clampf(numbers["held"], 0.0, HELD_MAX_S)
	if hop_from >= 0.0 and hop_to >= 0.0 and hop_from <= length and hop_to <= length:
		hop_from = fposmod(hop_from, length)
		hop_to = fposmod(hop_to, length)
		held = minf(held, HOP_S)
	else:
		hop_from = -1.0
		hop_to = -1.0
	return {
		"s": s if s < length else 0.0,
		"held": held,
		"yaw": wrapf(numbers["yaw"], -PI, PI),
		"clock": numbers["clock"],
		"hop_from": hop_from,
		"hop_to": hop_to,
	}


## What to draw, from a state and the clock hour: { "at": Vector2, "yaw", "s", "lift" (hop height, m),
## "driving": bool (moving along the road), "held": bool (stopped by somebody in the way), "hopping": bool,
## "stop": String (the stop it is at, serves beside or is heading for), "serving": bool, "hatch": Vector2 }.
## With no (or a bad) state it is where the timetable has the truck at that hour.
static func pose(state: Variant, hour: float) -> Dictionary:
	var plan: Dictionary = _plan()
	if plan.is_empty():
		return {}
	var now: Dictionary = clean(state)
	if now.is_empty():
		now = { "s": scheduled_s(hour), "held": 0.0, "yaw": 0.0, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
		now["yaw"] = _yaw_at(plan, now["s"])
	var s: float = now["s"]
	var spot: Dictionary = _point(plan, s)
	var hopping: bool = float(now["hop_from"]) >= 0.0
	var held: bool = not hopping and float(now["held"]) > 0.0
	var list: Array = plan["stops"]
	var at_stop: int = -1
	var next_stop: int = 0
	var next_gap: float = INF
	for i: int in list.size():
		var gap: float = _ahead(float(list[i]["s"]) - s, plan["length"])
		if gap <= AT_M or float(plan["length"]) - gap <= AT_M:
			at_stop = i
		if gap < next_gap and gap > AT_M:
			next_gap = gap
			next_stop = i
	var idx: int = at_stop if at_stop >= 0 else next_stop
	var serving: bool = false
	var here: Vector2 = spot["at"]
	if at_stop >= 0:
		serving = list[at_stop]["id"] != HOME and not hopping
	elif held:
		# Held up on its way in or just out of a plaza, it serves as that plaza's stop.
		for i: int in list.size():
			if list[i]["id"] != HOME and here.distance_to(list[i]["at"]) <= serve_near_m():
				serving = true
				idx = i
	var yaw: float = now["yaw"]
	return {
		"at": here, "yaw": yaw, "s": s, "lift": hop_lift(now),
		"driving": at_stop < 0 and not held and not hopping, "held": held, "hopping": hopping,
		"stop": list[idx]["id"], "serving": serving, "hatch": hatch_of(here, yaw),
	}


## A 24 h clock hour as "HH:MM" (hours past 24 wrap).
static func clock_text(hour: float) -> String:
	if not is_finite(hour):
		return "--:--"
	var whole: int = int(floorf(hour))
	var minutes: int = int(roundf((hour - floorf(hour)) * 60.0))
	if minutes >= 60:
		whole += 1
		minutes = 0
	return "%02d:%02d" % [posmod(whole, 24), minutes]


## How high a hopping truck is (m), from its state: 0 when it is not hopping.
static func hop_lift(state: Dictionary) -> float:
	if float(state.get("hop_from", -1.0)) < 0.0:
		return 0.0
	var u: float = clampf(float(state.get("held", 0.0)) / HOP_S, 0.0, 1.0)
	return hop_height_m() * 4.0 * u * (1.0 - u)


## For a guest's screen, which hears the host's `s` about once a second: the distance to
## show after `seconds` more. Forward at up to twice the drive speed, and straight there
## when it is more than a hop and a bit behind (or ahead).
static func follow(shown_s: float, host_s: float, seconds: float) -> float:
	var length: float = loop_length()
	if length <= 0.0 or not is_finite(host_s):
		return 0.0
	host_s = fposmod(host_s, length)
	if host_s >= length:
		host_s = 0.0
	if not is_finite(shown_s) or not is_finite(seconds):
		return host_s
	var gap: float = fposmod(host_s - shown_s, length)
	if gap > hop_reach_m() + 5.0:
		return host_s
	var go: float = 2.0 * speed_mps() * maxf(seconds, 0.0)
	if gap > 6.0:
		go = maxf(go, gap * minf(1.0, seconds * 3.0))
	if go >= gap:
		return host_s
	var out: float = fposmod(shown_s + go, length)
	return out if out < length else 0.0


## One step of the truck: the state after `seconds` more, at `clock` (GameClock.elapsed_days).
## `people` (on foot), `vehicles` (farm rovers) and `figures` (the walking characters) are the
## places (x, z) of what must never be run into; `order_open` holds it at a stop for a coffee order.
## The state given is not changed.
static func step(state: Variant, clock: float, seconds: float, people: Array[Vector2], vehicles: Array[Vector2], figures: Array[Vector2], order_open: bool = false, seconds_per_day: float = 720.0) -> Dictionary:
	var plan: Dictionary = _plan()
	if plan.is_empty():
		return {}
	if not is_finite(clock) or clock < 0.0:
		clock = 0.0
	clock = minf(clock, DAY_MAX)
	var spd: float = seconds_per_day if is_finite(seconds_per_day) and seconds_per_day > 1.0 else 720.0
	var left: float = 0.0 if is_nan(seconds) else clampf(seconds, 0.0, SECONDS_MAX)
	var now: Dictionary = clean(state)
	if jumped(now, clock, left, spd):
		var put: Dictionary = placed(clock)
		return _unstick(plan, put, people, vehicles, figures)
	var length: float = plan["length"]
	var s: float = now["s"]
	var held: float = now["held"]
	var yaw: float = now["yaw"]
	var hop_from: float = now["hop_from"]
	var hop_to: float = now["hop_to"]
	var at_clock: float = now["clock"]
	var dt_most: float = maxf(STEP_S, left / float(MAX_STEPS))
	var speed: float = speed_mps()
	while left > 0.0:
		var dt: float = minf(left, dt_most)
		left -= dt
		at_clock += dt / spd
		var aim: int = _aim(plan, s, day_hour(at_clock), order_open, spd)
		var target: float = plan["stops"][aim]["s"]
		var gap: float = _ahead(target - s, length)
		if hop_from >= 0.0:
			var free: bool = _clear(plan, hop_to, 0.0, 0.0, people, vehicles, figures)
			# Somebody on its landing spot: it goes (back) up to the top of the hop and waits there.
			held = minf(held + dt, HOP_S) if free else move_toward(held, HOP_S * 0.5, dt)
			var span: float = _ahead(hop_to - hop_from, length)
			s = fposmod(hop_from + span * held / HOP_S, length)
			if not free and is_equal_approx(held, HOP_S * 0.5):
				var again: float = _landing(plan, s, _ahead(target - s, length), people, vehicles, figures)
				if again >= 0.0:
					# The same height and place, now as the middle of a hop to the new spot.
					hop_to = again
					hop_from = fposmod(2.0 * s - again, length)
			elif held >= HOP_S:
				s = hop_to
				hop_from = -1.0
				hop_to = -1.0
				held = 0.0
			yaw = _yaw_at(plan, s)
			continue
		if gap <= EPS:
			s = target
			yaw = _yaw_at(plan, s)
			held = 0.0
			continue
		var go: float = minf(speed * dt, gap)
		if not _clear(plan, s, go + look_ahead_m(), 0.0, people, vehicles, figures):
			held = minf(held + dt, HELD_MAX_S)
			if held >= wait_s():
				var land: float = _landing(plan, s, gap, people, vehicles, figures)
				if land >= 0.0:
					hop_from = s
					hop_to = land
					held = 0.0
			continue
		s = target if go >= gap - 1.0e-6 else fposmod(s + go, length)
		if s >= length:
			s = 0.0
		yaw = _yaw_at(plan, s)
		held = 0.0
	return { "s": s, "held": held, "yaw": wrapf(yaw, -PI, PI), "clock": clock, "hop_from": hop_from, "hop_to": hop_to }


## True when nobody is within the truck's box (grown by `margin`) at any place from `s`
## to `s + reach` metres on.
static func clear_along(s: float, reach: float, margin: float, people: Array[Vector2], vehicles: Array[Vector2], figures: Array[Vector2]) -> bool:
	var plan: Dictionary = _plan()
	return plan.is_empty() or _clear(plan, s, reach, margin, people, vehicles, figures)


## True when a truck at `at` facing `yaw` has somebody (a circle of `radius` at `who`) within its box grown by `margin`.
static func box_hits(at: Vector2, yaw: float, who: Vector2, radius: float, margin: float = 0.0) -> bool:
	var rel: Vector2 = who - at
	var along: float = absf(rel.dot(heading_of(yaw)))
	var across: float = absf(rel.dot(right_of(yaw)))
	var dx: float = maxf(along - length_m() * 0.5 - margin, 0.0)
	var dz: float = maxf(across - width_m() * 0.5 - margin, 0.0)
	return dx * dx + dz * dz < radius * radius


# ---- inside ----

static func _stop_index(id: String) -> int:
	var plan: Dictionary = _plan()
	if plan.is_empty():
		return -1
	var list: Array = plan["stops"]
	for i: int in list.size():
		if list[i]["id"] == id:
			return i
	return -1


static func _ahead(gap: float, length: float) -> float:
	var out: float = fposmod(gap, length)
	return 0.0 if out > length - 0.05 else out


static func _next_leave(list: Array, i: int) -> float:
	return float((list[i + 1] as Dictionary)["leave"]) if i + 1 < list.size() else float((list[0] as Dictionary)["leave"]) + 24.0


## Which stop the truck is going to or staying at: the last one whose leave hour has come, held
## back at a stop with an order open there (for order_hold_s past the leave hour).
static func _aim(plan: Dictionary, s: float, dh: float, order_open: bool, spd: float) -> int:
	var list: Array = plan["stops"]
	var idx: int = list.size() - 1
	for i: int in list.size():
		if float(list[i]["leave"]) <= dh:
			idx = i
	if order_open and idx >= 1 and dh >= float(list[idx]["leave"]):
		var prev: int = idx - 1
		if list[prev]["id"] != HOME and absf(fposmod(s - float(list[prev]["s"]) + plan["length"] * 0.5, plan["length"]) - float(plan["length"]) * 0.5) <= AT_M:
			if (dh - float(list[idx]["leave"])) * spd / 24.0 < order_hold_s():
				return prev
	return idx


static func _yaw_at(plan: Dictionary, s: float) -> float:
	var dir: Vector2 = _point(plan, s)["dir"]
	return atan2(dir.x, dir.y)


## { "at": Vector2, "dir": Vector2 } at `s` metres along the loop.
static func _point(plan: Dictionary, s: float) -> Dictionary:
	var pts: PackedVector2Array = plan["pts"]
	var cum: PackedFloat64Array = plan["cum"]
	var length: float = plan["length"]
	s = fposmod(s, length) if is_finite(s) else 0.0
	var lo: int = 0
	var hi: int = pts.size() - 1
	while lo < hi:
		var mid: int = (lo + hi + 1) / 2
		if cum[mid] <= s:
			lo = mid
		else:
			hi = mid - 1
	var a: Vector2 = pts[lo]
	var b: Vector2 = pts[(lo + 1) % pts.size()]
	var span: float = cum[lo + 1] - cum[lo]
	var dir: Vector2 = (b - a) / span if span > 1.0e-9 else Vector2(0.0, 1.0)
	return { "at": a + dir * (s - cum[lo]), "dir": dir }


## True when nobody is in the box from `s` to `s + reach` m on, the box grown by `margin`.
static func _clear(plan: Dictionary, s: float, reach: float, margin: float, people: Array[Vector2], vehicles: Array[Vector2], figures: Array[Vector2]) -> bool:
	if people.is_empty() and vehicles.is_empty() and figures.is_empty():
		return true
	var k: float = 0.0
	while true:
		var spot: Dictionary = _point(plan, s + minf(k, reach))
		var dir: Vector2 = spot["dir"]
		var yaw: float = atan2(dir.x, dir.y)
		for who: Vector2 in people:
			if is_finite(who.x) and is_finite(who.y) and box_hits(spot["at"], yaw, who, PERSON_M, margin):
				return false
		for who: Vector2 in vehicles:
			if is_finite(who.x) and is_finite(who.y) and box_hits(spot["at"], yaw, who, ROVER_M, margin):
				return false
		for who: Vector2 in figures:
			if is_finite(who.x) and is_finite(who.y) and box_hits(spot["at"], yaw, who, FIGURE_M, margin):
				return false
		if k >= reach:
			return true
		k += SCAN_M
	return true


## The first place ahead (s, not past `gap` metres on, within hop_reach_m) where the truck sits clear
## of everybody with room to drive on; -1 for none.
static func _landing(plan: Dictionary, s: float, gap: float, people: Array[Vector2], vehicles: Array[Vector2], figures: Array[Vector2]) -> float:
	var k: float = SCAN_M
	var reach: float = minf(hop_reach_m(), gap)
	while k <= reach + 1.0e-6:
		var at_target: bool = k >= gap - 1.0e-6
		var ahead: float = 0.0 if at_target else look_ahead_m()
		if _clear(plan, s + k, ahead, LAND_MARGIN_M, people, vehicles, figures):
			return fposmod(s + k, plan["length"])
		k += SCAN_M
	return -1.0


## A truck put down by the timetable where somebody is stands at the first clear place BEFORE it, and
## drives up from there: never past its stop, which would send it all the way round.
static func _unstick(plan: Dictionary, put: Dictionary, people: Array[Vector2], vehicles: Array[Vector2], figures: Array[Vector2]) -> Dictionary:
	if _clear(plan, put["s"], 0.0, 0.0, people, vehicles, figures):
		return put
	var k: float = SCAN_M
	while k <= hop_reach_m():
		var back: float = fposmod(float(put["s"]) - k, plan["length"])
		if _clear(plan, back, 0.0, LAND_MARGIN_M, people, vehicles, figures):
			put["s"] = back
			put["yaw"] = _yaw_at(plan, back)
			return put
		k += SCAN_M
	return put


# ---- the loop ----

static func _plan() -> Dictionary:
	var raw: Variant = DataManager.get_raw(TABLE)
	var key: Array = PathNetwork.lines()
	if is_same(raw, _src) and is_same(key, _lines_key) and not _built.is_empty():
		return _built
	_src = raw
	_lines_key = key
	_built = {}
	_lane = {}
	if not raw is Dictionary or not (raw as Dictionary).get("stops") is Array:
		return _built
	var defs: Array[Dictionary] = []
	for entry: Variant in (raw as Dictionary)["stops"]:
		if not entry is Dictionary:
			return _built
		defs.append(entry)
	_built = build(defs)
	return _built


## The loop for a list of stop rows (see data/coffee_truck.json), or {} when it cannot be made
## (the problem goes to the error log). Public so that a probe can try a parking spot.
static func build(defs: Array[Dictionary], quiet: bool = false) -> Dictionary:
	var out: Dictionary = _build(defs, quiet)
	return out


static func _fail(quiet: bool, text: String) -> Dictionary:
	if not quiet:
		push_error("coffee_truck: " + text)
	return {}


static func _xy(value: Variant, count: int) -> Array:
	if not value is Array or (value as Array).size() != count:
		return []
	for part: Variant in value:
		if not (part is float or part is int) or not is_finite(float(part)):
			return []
	return value


static func _build(defs: Array[Dictionary], quiet: bool) -> Dictionary:
	var count: int = defs.size()
	if count < 2 or str(defs[count - 1].get("id", "")) != HOME:
		return _fail(quiet, "the stops need a list ending in home.")
	var plazas: Dictionary = {}
	for plaza: Dictionary in StationLayout.plazas():
		plazas[String(plaza.get("id", ""))] = plaza
	var rows: Array[Dictionary] = []
	for i: int in count:
		var d: Dictionary = defs[i]
		var park: Array = _xy(d.get("park"), 3)
		var via: Variant = d.get("via")
		var leave: Variant = d.get("leave")
		if park.is_empty() or not via is Array or (via as Array).size() < 2 or not (leave is float or leave is int):
			return _fail(quiet, "stop %d has no park, via or leave." % i)
		var id: String = str(d.get("id", ""))
		var is_home: bool = id == HOME
		if is_home != (i == count - 1) or (not is_home and not plazas.has(id)):
			return _fail(quiet, "stop '%s' is not a plaza." % id)
		var post: Array = _xy(d.get("post"), 2)
		if not is_home and post.is_empty():
			return _fail(quiet, "stop '%s' has no post." % id)
		var nodes: Array[String] = []
		for node: Variant in via:
			nodes.append(str(node))
		if nodes.back() != str(d.get("node", "")):
			return _fail(quiet, "stop '%s' does not end its via at its node." % id)
		var yaw: float = deg_to_rad(float(park[2]))
		var clip: float = HOME_CLIP_M if is_home else StationLayout.plaza_radius(plazas[id])
		rows.append({
			"id": id, "name": "Frost Gate" if is_home else str((plazas[id] as Dictionary).get("name", id)),
			"node": nodes.back(), "via": nodes, "leave": float(leave), "at": Vector2(float(park[0]), float(park[1])), "yaw": wrapf(yaw, -PI, PI),
			"lead_in": float(d.get("lead_in", LEAD_M)), "lead_out": float(d.get("lead_out", LEAD_M)), "clip": clip,
			"post": Vector2(float(post[0]), float(post[1])) if not post.is_empty() else Vector2.INF,
		})
	# The road of each leg, from the last stop's pocket to this one's.
	var legs: Array = []
	for i: int in count:
		var line: Array[Vector2] = PathNetwork.line_along(rows[i]["via"])
		if line.size() < 2:
			return _fail(quiet, "no road for the leg to '%s'." % rows[i]["id"])
		var before: Dictionary = rows[(i + count - 1) % count]
		if str((rows[i]["via"] as Array).front()) != str(before["node"]):
			return _fail(quiet, "the leg to '%s' does not start at the stop before." % rows[i]["id"])
		var trimmed: Array[Vector2] = _trim(line, float(rows[i]["clip"]), false)
		trimmed = _trim(trimmed, float(before["clip"]), true)
		if trimmed.size() < 2:
			return _fail(quiet, "the leg to '%s' is too short to pull in and out." % rows[i]["id"])
		legs.append(trimmed)
	# The vertices: home's park first, then each leg and the pocket at its end; the loop closes on home.
	var verts: Array[Vector2] = []
	var radii: PackedFloat64Array = []
	var marks: Array[int] = []
	var home: Dictionary = rows[count - 1]
	marks.resize(count)
	verts.append(home["at"])
	radii.append(0.0)
	marks[count - 1] = 0
	var hh: Vector2 = heading_of(float(home["yaw"]))
	verts.append((home["at"] as Vector2) + hh * float(home["lead_out"]))
	radii.append(ROUND_POCKET_M)
	for i: int in count:
		var row_i: Dictionary = rows[i]
		var leg: Array[Vector2] = legs[i]
		for j: int in leg.size():
			verts.append(leg[j])
			radii.append(ROUND_POCKET_M if j == 0 or j == leg.size() - 1 else ROUND_ROAD_M)
		var h: Vector2 = heading_of(float(row_i["yaw"]))
		verts.append((row_i["at"] as Vector2) - h * float(row_i["lead_in"]))
		radii.append(ROUND_POCKET_M)
		if i == count - 1:
			break
		marks[i] = verts.size()
		verts.append(row_i["at"])
		radii.append(0.0)
		verts.append((row_i["at"] as Vector2) + h * float(row_i["lead_out"]))
		radii.append(ROUND_POCKET_M)
	var made: Dictionary = _rounded(verts, radii, marks)
	var pts: PackedVector2Array = made["pts"]
	var cum: PackedFloat64Array = [0.0]
	for i: int in pts.size():
		cum.append(cum[i] + pts[i].distance_to(pts[(i + 1) % pts.size()]))
	var length: float = cum[pts.size()]
	var park_s: Array[float] = []
	for i: int in count:
		park_s.append(float(cum[int((made["marks"] as Array)[i])]) if i < count - 1 else 0.0)
	# Hours: a stop's arrival is its leave plus the drive from the last stop's spot.
	var speed: float = speed_mps()
	var stops_out: Array[Dictionary] = []
	for i: int in count:
		var from_s: float = park_s[i - 1] if i > 0 else 0.0
		var to_s: float = park_s[i] if i < count - 1 else length
		var leave: float = float(rows[i]["leave"])
		var next_leave: float = float(rows[i + 1]["leave"]) if i + 1 < count else float(rows[0]["leave"]) + 24.0
		var entry: Dictionary = (rows[i] as Dictionary).duplicate()
		entry["s"] = park_s[i]
		entry["arrive"] = leave + (to_s - from_s) / speed / HOUR_S
		entry["until"] = next_leave
		stops_out.append(entry)
		if i > 0 and leave < float(rows[i - 1]["leave"]):
			return _fail(quiet, "the leave hours must go up.")
		if float(entry["arrive"]) > next_leave:
			return _fail(quiet, "'%s' is not reached before the next stop's leave hour." % entry["id"])
	return { "pts": pts, "cum": cum, "length": length, "stops": stops_out }


## `line` without its last (or, `front`, first) `clip` metres: the line is left at the circle of radius `clip` round its end.
static func _trim(line: Array[Vector2], clip: float, front: bool) -> Array[Vector2]:
	var work: Array[Vector2] = line.duplicate()
	if front:
		work.reverse()
	if work.size() < 2:
		return []
	var hub: Vector2 = work.back()
	var j: int = work.size() - 1
	while j >= 0 and work[j].distance_to(hub) <= clip:
		j -= 1
	var out: Array[Vector2] = []
	if j < 0:
		return out
	for i: int in j + 1:
		out.append(work[i])
	var a: Vector2 = work[j]
	var b: Vector2 = work[j + 1]
	# Where a + t (b - a) is `clip` from the hub.
	var d: Vector2 = b - a
	var f: Vector2 = a - hub
	var qa: float = d.dot(d)
	var qb: float = 2.0 * f.dot(d)
	var qc: float = f.dot(f) - clip * clip
	var disc: float = maxf(qb * qb - 4.0 * qa * qc, 0.0)
	var t: float = clampf((-qb - sqrt(disc)) / (2.0 * qa), 0.0, 1.0) if qa > 1.0e-9 else 0.0
	out.append(a + d * t)
	if front:
		out.reverse()
	return out


## The closed polyline with its corners rounded (radius per vertex, 0 for none). `marks` are vertex
## indexes to follow: the result gives where each one ended up.
static func _rounded(verts: Array[Vector2], radii: PackedFloat64Array, marks: Array[int]) -> Dictionary:
	# Doubled points are dropped first.
	var keep: Array[int] = []
	for i: int in verts.size():
		var prev: Vector2 = verts[keep.back()] if not keep.is_empty() else Vector2.INF
		if keep.is_empty() or verts[i].distance_to(prev) > 0.05:
			keep.append(i)
	if verts[keep.back()].distance_to(verts[keep[0]]) <= 0.05 and keep.size() > 1:
		keep.pop_back()
	var n: int = keep.size()
	var pts: PackedVector2Array = []
	var mapped: Array[int] = []
	mapped.resize(marks.size())
	for k: int in n:
		var i: int = keep[k]
		var v: Vector2 = verts[i]
		var a: Vector2 = verts[keep[(k + n - 1) % n]]
		var b: Vector2 = verts[keep[(k + 1) % n]]
		for m: int in marks.size():
			if marks[m] == i:
				mapped[m] = pts.size()
		var la: float = v.distance_to(a)
		var lb: float = v.distance_to(b)
		var bend: float = ((a - v) / la).dot((b - v) / lb)
		var cut: float = minf(radii[i], minf(la, lb) * 0.5)
		if cut <= 0.01 or bend < -0.9995:
			pts.append(v)
			continue
		var p0: Vector2 = v + (a - v) / la * cut
		var p1: Vector2 = v + (b - v) / lb * cut
		for step: int in 7:
			var t: float = float(step) / 6.0
			pts.append(p0 * (1.0 - t) * (1.0 - t) + v * 2.0 * t * (1.0 - t) + p1 * t * t)
	return { "pts": pts, "marks": mapped }
