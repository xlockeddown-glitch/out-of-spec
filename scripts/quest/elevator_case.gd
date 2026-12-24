class_name ElevatorCase
extends RefCounted
## The Slowest Elevator (slice 530): the rules under the old elevator in the Valles canyon.
## Every floor's plate says TOP, so the true heights have to be found with barometers. Air gets
## thinner upward by the same share each kilometer, and the canyon's air swells and sinks through
## the day: two readings only compare when they are taken at nearly the same time.
## Here are the sums, the judging of answers and one saved dictionary (`elevator_state`).
## A minute is an int: farm minutes since day 1, 06:00, and -1 means "not running".
## Only mend() writes to the farm. Numbers and hints: data/elevator.json.

const TABLE: StringName = &"elevator"
## Saved ids: never rename or reorder these.
const ORDER: Array[String] = ["", "called", "running", "ordered", "measured", "agreed", "counted", "top"]
const LOBBY: String = "lobby"
const TOP: String = "top"
const FLOORS: Array[String] = ["f1", "f2", "f3", "f4", "f5"]
const PLACES: Array[String] = ["lobby", "f1", "f2", "f3", "f4", "f5", "top"]
const FIRST: String = "first"
const SECOND: String = "second"
const METERS: Array[String] = ["first", "second"]
const CLUES: Array[String] = ["notch", "bell", "hook"]
const TOLD: Array[String] = ["f1", "f3", "f4"]
## The floors from the lowest to the highest.
const UPWARD: Array[String] = ["f1", "f3", "f2", "f4", "f5"]
## The floor the hotel is on.
const SWAP_AT: String = "f2"

const KEYS: Array[String] = ["stage", "car", "weights", "readings", "matched", "second_at", "recorder_from", "sheet",
	"told", "swap", "molt_day", "seen", "miss", "front_from", "plates", "stops", "wrong",
	"up", "swap_wrong", "rested", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]
## The floors whose plate was read, and the lobby once Merritt was told.
const STOPS: Array[String] = ["f1", "f2", "f3", "f4", "f5", "lobby"]
const CAR_KEYS: Array[String] = ["from", "to", "left"]
const READING_KEYS: Array[String] = ["place", "meter", "port", "pa", "at", "by"]
const MAX_DAY: int = 1000000
const MAX_MINUTE: int = MAX_DAY * 1440
const MAX_READINGS: int = 40
const MAX_ID: int = 64
const MAX_MISS: int = 1000000
const MAX_WEIGHTS: int = 2000
const MOST_M: int = 9999
const PLATE_KG: int = 50
## [PLACEHOLDER] Plantings in Ansel's trunk. Fixed here, so that a change to the data can't turn a
## save away.
const TRUNK_SEEDS: int = 12
const PORT_PA := Vector2i(400, 1100)
const ROOM_PA := Vector2i(60000, 80000)

## The air thins by a factor e in this height, on Mars and on Earth. The second one is the wrong
## side of Merritt's paper strip.
const SCALE_M: float = 11100.0
const EARTH_M: float = 8400.0
## "9 % a kilometer", as painted in the car.
const PAINTED_SHARE: float = 0.09
const WEIGHT_RIGHT: int = 1200  # The car, 900, and half of the 600 it may carry.
const WEIGHT_SLIPS: Dictionary[int, String] = { 900: "no_load", 1500: "all_load", 450: "mars_weight" }
const GIVE_M: float = 120.0
## The middle of two honest pairs lies between 2465 and 2669: adding 20 Pa weighs more on the
## thinner air upstairs, so it comes out about 33 m low.
const SWAP_M := Vector2(2440.0, 2720.0)
## What a saved sheet is held against. Fixed here, so that a change to the data can't turn a save away.
const SHEET_M: Dictionary[String, int] = { "f1": 800, "f2": 2600, "f3": 1900, "f4": 3700, "f5": 4660 }
## And what a saved last stop and leftover are held against.
const TOP_M: int = 5000
const LEFT_M: int = TOP_M - 4660
const ORDER_MIN: int = 60
const SHEET_MIN: int = 5
## Days: far less than a second, for a clock that was moved on by exactly one ride.
const RIDE_SLACK: float = 1.0e-9


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func clean() -> Dictionary:
	return {
		"stage": "", "car": { "from": LOBBY, "to": LOBBY, "left": 0.0 }, "weights": 900, "readings": [],
		"matched": false, "second_at": "", "recorder_from": -1, "sheet": {}, "told": {}, "swap": 0,
		"molt_day": 0, "seen": [], "miss": 0, "front_from": -1, "plates": [], "stops": [], "wrong": {},
		"up": FIRST, "swap_wrong": 0, "rested": false, "left": 0, "left_wrong": 0, "why": false, "stop_wrong": 0,
		"tea_day": 0,
		# Plantings left from the trunk on Floor 1, or -1 while nobody has opened it.
		"seeds": -1,
	}


## Books saved before `stops`, `wrong`, the two of the hotel's question, `rested`, the four of the
## missing floor, `tea_day` or `seeds` get empty ones.
static func filled(state: Dictionary) -> Dictionary:
	if state.has_all(["stops", "wrong", "up", "swap_wrong", "rested", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]):
		return state
	var out: Dictionary = state.duplicate()
	if not out.has("stops"):
		out["stops"] = []
	if not out.has("wrong"):
		out["wrong"] = {}
	if not out.has("up"):
		out["up"] = FIRST
	if not out.has("swap_wrong"):
		out["swap_wrong"] = 0
	if not out.has("rested"):
		out["rested"] = false
	for key: String in ["left", "left_wrong", "stop_wrong", "tea_day"]:
		if not out.has(key):
			out[key] = 0
	if not out.has("why"):
		out["why"] = false
	if not out.has("seeds"):
		out["seeds"] = -1
	return out


static func minute_at(days: float) -> int:
	return floori(days * 1440.0 + 0.000001)


## m above the lobby; an unknown place counts as the lobby.
static func height_of(place: String) -> float:
	return num("places/" + place) if place in PLACES else 0.0


# --- The air ------------------------------------------------------------------

static func hour_of(minute: int) -> float:
	return fposmod(6.0 + minute / 60.0, 24.0)


## The share by which the canyon's air is above (or below) its mean at this hour.
static func tide(hour: float) -> float:
	return (num("air/day_swing") * cos(TAU * (hour - num("air/day_peak_h")) / 24.0)
		+ num("air/half_day_swing") * cos(2.0 * TAU * (hour - num("air/half_day_peak_h")) / 24.0))


## The share a dust front takes away: down for half its time, up for the other half, over again.
static func front(minute: int, front_from: int) -> float:
	if front_from < 0 or front_from > minute:
		return 0.0
	var long: float = num("air/front_h")
	var h: float = fmod((minute - front_from) / 60.0, long)
	return num("air/front_per_h") * minf(h, long - h)


static func outside_pa(place: String, minute: int, front_from: int) -> float:
	var share: float = 1.0 + tide(hour_of(minute)) - front(minute, front_from)
	return num("air/lobby_pa") * share * exp(-height_of(place) / SCALE_M)


## How much too high this barometer reads.
static func offset_of(meter: String) -> float:
	return num("air/second_offset_pa") if meter == SECOND else 0.0


## What a barometer shows: at the tap to the outside (`port`) or in the room. All rooms are kept
## at one pressure. Asked again in the same minute it shows the same.
static func read_pa(world_seed: int, place: String, meter: String, port: bool, minute: int, front_from: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:elevator:%s:%s:%s:%d" % [world_seed, place, meter, port, minute])
	var give: float = num("air/scatter_pa")
	var true_pa: float = outside_pa(place, minute, front_from) if port else num("air/room_pa")
	return roundi(true_pa + offset_of(meter) + rng.randf_range(-give, give))


static func height_m(bottom_pa: float, top_pa: float, scale_m: float = SCALE_M) -> float:
	if not (bottom_pa > 0.0 and top_pa > 0.0):
		return 0.0
	return scale_m * log(bottom_pa / top_pa)


static func fair_pa(reading: Dictionary) -> float:
	return float(reading["pa"]) - offset_of(reading["meter"])


# --- The car ------------------------------------------------------------------

static func ride_days(from: String, to: String) -> float:
	return absf(height_of(to) - height_of(from)) / num("ride/m_per_h") / 24.0


## How much of its last trip the car has done, 0 to 1. A start still to come is no start yet.
static func _ridden(car: Dictionary, now_days: float) -> float:
	var gone: float = now_days - float(car["left"])
	if gone < 0.0:
		return 0.0
	var ride: float = ride_days(car["from"], car["to"])
	return 1.0 if gone >= ride - RIDE_SLACK else gone / ride


static func car_height(car: Dictionary, now_days: float) -> float:
	return lerpf(height_of(car["from"]), height_of(car["to"]), _ridden(car, now_days))


## The place the car stands at, or "" on the way.
static func car_place(car: Dictionary, now_days: float) -> String:
	var ridden: float = _ridden(car, now_days)
	if ridden <= 0.0:
		return car["from"]
	return car["to"] if ridden >= 1.0 else ""


# --- The readings -------------------------------------------------------------

## The newest outside reading at `place` (by `top_meter`, if named) and the lobby's nearest to it
## in time, as { top, bottom, apart }, or {} with none within `max_min` minutes. Room readings
## never count. The rows are copies: changing them doesn't change `readings`.
static func pair(readings: Array, place: String, max_min: int, top_meter: String = "") -> Dictionary:
	return _pair_rows(readings, place, max_min, top_meter).duplicate(true)


## pair() with the very rows of `readings`: add_reading() has to know them from others that say the same.
static func _pair_rows(readings: Array, place: String, max_min: int, top_meter: String) -> Dictionary:
	var top: Dictionary = {}
	for row: Dictionary in readings:
		if row["port"] and row["place"] == place and (top_meter == "" or row["meter"] == top_meter):
			if top.is_empty() or row["at"] >= top["at"]:
				top = row
	if top.is_empty() or place == LOBBY:
		return {}
	var bottom: Dictionary = {}
	var apart: int = 0
	for row: Dictionary in readings:
		if not row["port"] or row["place"] != LOBBY:
			continue
		var gap: int = absi(int(row["at"]) - int(top["at"]))
		if bottom.is_empty() or gap < apart or (gap == apart and row["at"] >= bottom["at"]):
			bottom = row
			apart = gap
	if bottom.is_empty() or apart > max_min:
		return {}
	return { "top": top, "bottom": bottom, "apart": apart }


## Adds a row. A full list lets go of its oldest row that no pair needs, and never the new one.
static func add_reading(readings: Array, row: Dictionary) -> void:
	readings.append(row)
	while readings.size() > MAX_READINGS:
		var needed: Array[Dictionary] = [row]
		for place: String in PLACES:
			for meter: String in METERS:
				var found: Dictionary = _pair_rows(readings, place, ORDER_MIN, meter)
				if not found.is_empty():
					needed.append(found["top"])
					needed.append(found["bottom"])
		for meter: String in METERS:
			var swapped: Dictionary = ElevatorSwap.pair_rows_for(readings, meter)
			if not swapped.is_empty():
				needed.append(swapped["top"])
				needed.append(swapped["bottom"])
		var oldest: int = -1
		for i: int in readings.size():
			# The row itself, not one that says the same.
			if needed.any(func(kept: Dictionary) -> bool: return is_same(kept, readings[i])):
				continue
			if oldest < 0 or readings[i]["at"] < readings[oldest]["at"]:
				oldest = i
		if oldest < 0:
			return  # Can't be: the pairs hold 28 rows at most.
		readings.remove_at(oldest)


# --- The judging --------------------------------------------------------------
# Each gives {} when right, else { slip: <key>, … }. How it was measured is judged before the
# number. Nothing here counts a miss or moves a stage.

## An answer as a number, or NAN when it is none.
static func _number(value: Variant) -> float:
	if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value):
		return float(value)
	return NAN


## False for NAN too.
static func _near(value: float, target: float) -> bool:
	return absf(value - target) <= GIVE_M


static func weigh_slip(kg: Variant) -> Dictionary:
	var value: float = _number(kg)
	if value == WEIGHT_RIGHT:
		return {}
	for wrong: int in WEIGHT_SLIPS:
		if value == wrong:
			return { "slip": WEIGHT_SLIPS[wrong] }
	return { "slip": "heavy" if value > WEIGHT_RIGHT else "light" }


## What is wrong with how the floors were read, or {}: each needs a pair within `max_min`.
static func _pairs_slip(readings: Array, max_min: int) -> Dictionary:
	for place: String in UPWARD:
		if not pair(readings, place, max_min).is_empty():
			continue
		var here: Array = readings.filter(func(row: Dictionary) -> bool: return row["place"] == place)
		if not here.is_empty() and not here.any(func(row: Dictionary) -> bool: return row["port"]):
			return { "slip": "room", "place": place }
		var far: Dictionary = pair(readings, place, MAX_MINUTE)
		if not far.is_empty():
			return { "slip": "late", "place": place, "minutes": far["apart"] }
		return { "slip": "missing", "place": place }
	return {}


static func order_slip(readings: Array, order: Array) -> Dictionary:
	var how: Dictionary = _pairs_slip(readings, ORDER_MIN)
	if not how.is_empty():
		return how
	for i: int in maxi(order.size(), UPWARD.size()):
		var tag: Variant = order[i] if i < order.size() else null
		if i < UPWARD.size() and tag is String and tag == UPWARD[i]:
			continue
		if tag is String and tag in FLOORS:
			return { "slip": "order", "place": tag }
		# No tag here, or not a floor's: name one that was left out, in the order of the buttons,
		# so that it doesn't tell which one belongs here.
		for place: String in FLOORS:
			if not place in order:
				return { "slip": "order", "place": place }
		return { "slip": "order", "place": FLOORS[0] }
	return {}


static func sheet_slip(state: Dictionary, heights: Dictionary) -> Dictionary:
	if not state["matched"]:
		return { "slip": "unmatched" }
	var how: Dictionary = _pairs_slip(state["readings"], SHEET_MIN)
	if not how.is_empty():
		return how
	for place: String in FLOORS:
		if is_nan(_number(heights.get(place))):
			return { "slip": "no_height", "place": place }
	var worst: String = ""
	var worst_by: float = 0.0
	for place: String in FLOORS:
		var by: float = _number(heights[place]) - height_of(place)
		if absf(by) > GIVE_M and absf(by) > absf(worst_by):
			worst = place
			worst_by = by
	if worst == "":
		return {}
	# Lower down the wrong sums give heights too close together to tell apart.
	for place: String in ["f5", "f4"]:
		var value: float = _number(heights[place])
		if not _near(value, height_of(place)):
			var named: String = _sum_slip(pair(state["readings"], place, SHEET_MIN), value)
			if named != "":
				return { "slip": named, "place": place }
			break
	return { "slip": "off", "place": worst, "high": worst_by > 0.0 }


## The wrong sum that gives a height nearest to `value` from this pair, or "".
static func _sum_slip(readings: Dictionary, value: float) -> String:
	var bottom: Dictionary = readings["bottom"]
	var top: Dictionary = readings["top"]
	var low: float = fair_pa(bottom)
	var high: float = fair_pa(top)
	var sums: Dictionary[String, float] = {
		"earth": height_m(low, high, EARTH_M),
		"straight": (1.0 - high / low) / PAINTED_SHARE * 1000.0,
		"flipped": (low / high - 1.0) / PAINTED_SHARE * 1000.0,
	}
	# With the first barometer at both ends there was nothing to take off.
	if SECOND in [bottom["meter"], top["meter"]]:
		sums["wrong_way"] = height_m(bottom["pa"] + offset_of(bottom["meter"]), top["pa"] + offset_of(top["meter"]))
	var best: String = ""
	for key: String in sums:
		if _near(value, sums[key]) and (best == "" or absf(value - sums[key]) < absf(value - sums[best])):
			best = key
	return best


## The hotel's height, read twice with the barometers changing places: the middle is fair.
static func swap_slip(readings: Array, value: Variant) -> Dictionary:
	var singles: Array[float] = ElevatorSwap.heights(readings)
	return { "slip": "one_way" } if singles.is_empty() else ElevatorSwap.slip_for(singles, value)


## How far it is from the last floor to the top.
static func left_slip(value: Variant) -> Dictionary:
	var height: float = _number(value)
	var last: float = height_of("f5")
	if _near(height, height_of(TOP) - last):
		return {}
	if _near(height, last):
		return { "slip": "have" }
	return { "slip": "added" if _near(height, height_of(TOP) + last) else "off" }


## Where the car has to stop, counted from the lobby.
static func stop_slip(value: Variant) -> Dictionary:
	var height: float = _number(value)
	var top: float = height_of(TOP)
	var rest: float = top - height_of("f5")
	if _near(height, top):
		return {}
	if _near(height, rest):
		return { "slip": "above_what" }
	return { "slip": "added_top" if _near(height, top + rest) else "off" }


## All that could shorten the ride, in m: less than what is missing.
static func excuse_total() -> int:
	var total: float = 0.0
	for key: String in DataManager.get_value(TABLE, "excuses", {}):
		total += num("excuses/" + key)
	return roundi(total)


## A stop's name. Floor 2 takes the hotel's new name once the house has agreed; worked out, never saved.
static func floor_name(place: String) -> String:
	if place == SWAP_AT and ElevatorMeeting.agreed(GameState.elevator_state):
		return str(DataManager.get_value(TABLE, "agreed_names/" + place, ""))
	return str(DataManager.get_value(TABLE, "names/" + place, ""))


## The words for a slip of `what` ("weigh", "order", "sheet", "swap", "left" or "stop").
static func hint(what: String, slip: Dictionary) -> String:
	if not slip.has("slip"):
		return ""
	return str(DataManager.get_value(TABLE, "hints/%s/%s" % [what, slip["slip"]], "")).format({
		"floor": floor_name(str(slip.get("place", ""))),
		"minutes": SP811.integer(int(slip.get("minutes", 0))),
		"way": DataManager.get_value(TABLE, "ways/" + ("high" if slip.get("high", false) else "low"), ""),
	})


# --- The save -----------------------------------------------------------------

static func _int_in(value: Variant, low: int, high: int) -> bool:
	return typeof(value) == TYPE_INT and value >= low and value <= high


static func _one_of(value: Variant, known: Array[String]) -> bool:
	return typeof(value) == TYPE_STRING and value in known


static func _has_only(raw: Variant, keys: Array[String]) -> bool:
	return raw is Dictionary and (raw as Dictionary).size() == keys.size() and (raw as Dictionary).has_all(keys)


## A list of `known` ids, each at most once.
static func _each_once(raw: Variant, known: Array[String]) -> bool:
	if not raw is Array or (raw as Array).size() > known.size():
		return false
	return (raw as Array).all(func(id: Variant) -> bool: return _one_of(id, known) and (raw as Array).count(id) == 1)


## Why a saved elevator_state can't be loaded, or "". It can't see the save's clock (the farm is
## looked at first), so times still to come are left to mend().
static func problem(raw: Variant) -> String:
	# Exactly the keys of today, or without `seeds`, then without `tea_day` as well, the missing
	# floor's four, `rested`, the hotel's two, `wrong` and `stops`; nothing between.
	if not [0, 1, 2, 6, 7, 9, 10, 11].any(func(newer: int) -> bool: return _has_only(raw, KEYS.slice(0, KEYS.size() - newer))):
		return "'elevator_state' must be a dictionary with exactly its own keys."
	var state: Dictionary = raw
	if not _one_of(state["stage"], ORDER):
		return "'elevator_state' has an unknown stage."
	if not _has_only(state["car"], CAR_KEYS):
		return "'elevator_state' has a car with the wrong keys."
	var car: Dictionary = state["car"]
	if not _one_of(car["from"], PLACES) or not _one_of(car["to"], PLACES):
		return "'elevator_state' has a car at an unknown place."
	if typeof(car["left"]) != TYPE_FLOAT or not (car["left"] >= 0.0 and car["left"] <= MAX_DAY):
		return "'elevator_state' has a car that left at no real time."
	if not _int_in(state["weights"], 0, MAX_WEIGHTS) or state["weights"] % PLATE_KG != 0:
		return "'elevator_state' has impossible weights."
	if not state["readings"] is Array or (state["readings"] as Array).size() > MAX_READINGS:
		return "'elevator_state' has readings that are no list, or too many."
	for row: Variant in state["readings"]:
		if not _reading_ok(row):
			return "'elevator_state' has a bad reading."
	if typeof(state["matched"]) != TYPE_BOOL:
		return "'elevator_state' has a bad 'matched'."
	if typeof(state["second_at"]) != TYPE_STRING or (state["second_at"] as String).length() > MAX_ID:
		return "'elevator_state' has its second barometer nowhere."
	for key: String in ["recorder_from", "front_from"]:
		if not _int_in(state[key], -1, MAX_MINUTE):
			return "'elevator_state' has a bad '%s'." % key
	if not state["sheet"] is Dictionary or not state["told"] is Dictionary:
		return "'elevator_state' has a sheet or a 'told' that is not a dictionary."
	var told: Dictionary = state["told"]
	if told.size() > TOLD.size():
		return "'elevator_state' has too many told."
	for place: Variant in told:
		if not _one_of(place, TOLD) or not _int_in(told[place], 0, 2):
			return "'elevator_state' has somebody told what can't be told."
	if not _int_in(state["swap"], 0, roundi(SWAP_M.y)) or (state["swap"] != 0 and state["swap"] < SWAP_M.x):
		return "'elevator_state' has a hotel at a wrong height."
	if not _int_in(state["molt_day"], 0, MAX_DAY):
		return "'elevator_state' has a bad molt day."
	if not _each_once(state["seen"], CLUES) or not _each_once(state["plates"], PLACES):
		return "'elevator_state' has an unknown clue or plate, or one twice."
	var stops: Variant = state.get("stops", [])
	if not _each_once(stops, STOPS) or (LOBBY in stops and (stops as Array).size() != STOPS.size()):
		return "'elevator_state' has a stop that can't be, or one twice."
	if not _int_in(state["miss"], 0, MAX_MISS):
		return "'elevator_state' has a bad count of misses."
	var wrong: Variant = state.get("wrong", {})
	if not wrong is Dictionary:
		return "'elevator_state' has a 'wrong' that is not a dictionary."
	var wrong_dict: Dictionary = wrong
	if not wrong_dict.is_empty():
		if not _has_only(wrong_dict, FLOORS):
			return "'elevator_state' has a 'wrong' with the wrong floors."
		for place: String in FLOORS:
			if not _int_in(wrong_dict[place], 0, MOST_M):
				return "'elevator_state' has a bad height in 'wrong'."
	if not _one_of(state.get("up", FIRST), METERS):
		return "'elevator_state' has an unknown barometer upstairs."
	if not _int_in(state.get("swap_wrong", 0), 0, MOST_M):
		return "'elevator_state' has a bad 'swap_wrong'."
	if typeof(state.get("rested", false)) != TYPE_BOOL:
		return "'elevator_state' has a bad 'rested'."
	for key: String in ["left", "left_wrong", "stop_wrong"]:
		if not _int_in(state.get(key, 0), 0, MOST_M):
			return "'elevator_state' has a bad '%s'." % key
	if typeof(state.get("why", false)) != TYPE_BOOL:
		return "'elevator_state' has a bad 'why'."
	if not _int_in(state.get("tea_day", 0), 0, MAX_DAY):
		return "'elevator_state' has a bad 'tea_day'."
	if not _int_in(state.get("seeds", -1), -1, TRUNK_SEEDS):
		return "'elevator_state' has a bad 'seeds'."
	return _reach_problem(state)


static func _reading_ok(row: Variant) -> bool:
	if not _has_only(row, READING_KEYS):
		return false
	if not _one_of(row["place"], PLACES) or not _one_of(row["meter"], METERS) or typeof(row["port"]) != TYPE_BOOL:
		return false
	var span: Vector2i = PORT_PA if row["port"] else ROOM_PA
	if not _int_in(row["pa"], span.x, span.y) or not _int_in(row["at"], 0, MAX_MINUTE):
		return false
	return typeof(row["by"]) == TYPE_STRING and row["by"] != "" and (row["by"] as String).length() <= MAX_ID


## Well formed, but could play have led here?
static func _reach_problem(state: Dictionary) -> String:
	var at: int = ORDER.find(state["stage"])
	var measured: bool = at >= ORDER.find("measured")
	if at < ORDER.find("running") and (state.car.from != LOBBY or state.car.to != LOBBY):
		return "'elevator_state' has the car away from the lobby before it runs."
	if at < ORDER.find("running") and not (state.get("stops", []) as Array).is_empty():
		return "'elevator_state' has ridden the car before it runs."
	if at >= ORDER.find("running") and state["weights"] != WEIGHT_RIGHT:
		return "'elevator_state' runs with the wrong weights."
	if measured and not state["matched"]:
		return "'elevator_state' was measured with barometers that never met."
	if state["recorder_from"] >= 0 and state["second_at"] != LOBBY:
		return "'elevator_state' has a recorder with no barometer."
	if state["front_from"] >= 0 and state["stage"] != "ordered":
		return "'elevator_state' has a dust front at the wrong time."
	if not (state.get("wrong", {}) as Dictionary).is_empty() and state["stage"] != "ordered":
		return "'elevator_state' has 'wrong' at the wrong stage."
	if state.get("up", FIRST) == SECOND and (state["stage"] != "measured" or not state["matched"] or state["second_at"] == ""):
		return "'elevator_state' has its second barometer upstairs too early or too late."
	if state.get("swap_wrong", 0) != 0 and (state["stage"] != "measured" or state["swap"] != 0):
		return "'elevator_state' has 'swap_wrong' at the wrong stage."
	if measured:
		if not _has_only(state["sheet"], FLOORS):
			return "'elevator_state' has no full sheet."
		for place: String in FLOORS:
			if typeof(state["sheet"][place]) != TYPE_INT or not _near(float(state["sheet"][place]), SHEET_M[place]):
				return "'elevator_state' has a wrong height on its sheet."
	else:
		for key: String in ["sheet", "told", "plates"]:
			if not state[key].is_empty():
				return "'elevator_state' has '%s' before anything was measured." % key
		if state["swap"] != 0 or state["molt_day"] != 0:
			return "'elevator_state' has a hotel or a molt before anything was measured."
	if at >= ORDER.find("agreed") and (state["told"].size() != TOLD.size() or state["swap"] == 0 or state["molt_day"] == 0):
		return "'elevator_state' was agreed with somebody left out."
	if state["molt_day"] != 0 and (state["told"].size() != TOLD.size() or state["swap"] == 0):
		return "'elevator_state' has a molt before everybody was told."
	if state.get("rested", false) and state["molt_day"] == 0:
		return "'elevator_state' has let a spider rest that has no molt."
	var missing: String = _missing_problem(state)
	if missing != "":
		return missing
	if at < ORDER.find("counted"):
		if TOP in [state["car"]["from"], state["car"]["to"]]:
			return "'elevator_state' has the car at the top too early."
		if state["readings"].any(func(row: Dictionary) -> bool: return row["place"] == TOP):
			return "'elevator_state' has a reading from the top too early."
	if state["stage"] != "top" and TOP in state["plates"]:
		return "'elevator_state' has the top's plate too early."
	if state.get("tea_day", 0) != 0 and (state["stage"] != "top" or not TOP in state["plates"]):
		return "'elevator_state' has had tea before the top's plate was written."
	if state.get("seeds", -1) != -1 and state["stage"] != "top":
		return "'elevator_state' has the trunk open too early."
	return ""


## The missing floor's four are only written at "agreed", one after the other.
static func _missing_problem(state: Dictionary) -> String:
	var agreed: bool = state["stage"] == "agreed"
	var left: int = state.get("left", 0)
	var left_wrong: int = state.get("left_wrong", 0)
	var why: bool = state.get("why", false)
	var stop_wrong: int = state.get("stop_wrong", 0)
	if left != 0 and (ORDER.find(state["stage"]) < ORDER.find("agreed") or not _near(float(left), LEFT_M)):
		return "'elevator_state' has a leftover too early, or a wrong one."
	if why and left == 0:
		return "'elevator_state' has excuses before there is anything left over."
	if left_wrong != 0 and (left != 0 or not agreed or _near(float(left_wrong), LEFT_M)):
		return "'elevator_state' has a 'left_wrong' that was never paid for."
	if stop_wrong != 0 and (not why or not agreed or _near(float(stop_wrong), TOP_M)):
		return "'elevator_state' has a 'stop_wrong' that was never paid for."
	return ""


## Host only: a save whose clock is behind its elevator. Readings still to come are dropped, and
## everything else that began later than now begins now. Whether it did anything.
static func mend(farm: Node) -> bool:
	if FarmCommands.guest:
		return false
	var state: Dictionary = farm.elevator_state
	var now: int = minute_at(GameClock.elapsed_days)
	var readings: Array = state["readings"]
	var past: Array = readings.filter(func(row: Dictionary) -> bool: return row["at"] <= now)
	var changed: bool = past.size() != readings.size()
	if changed:
		state["readings"] = past
	for key: String in ["recorder_from", "front_from"]:
		if state[key] > now:
			state[key] = now
			changed = true
	if state["car"]["left"] > GameClock.elapsed_days:
		state["car"]["left"] = GameClock.elapsed_days
		changed = true
	var molt_day: int = state["molt_day"]
	# Told late in the evening, she turns over tomorrow.
	if state["molt_day"] > GameClock.get_day_index() + 1:
		state["molt_day"] = GameClock.get_day_index() + 1
		changed = true
	if state["tea_day"] > GameClock.get_day_index():
		state["tea_day"] = GameClock.get_day_index()
		changed = true
	# All is said and done and no day was written: she would never turn over.
	ElevatorMeeting.set_molt_day(farm)
	if state["molt_day"] != molt_day:
		changed = true
	if state["second_at"] not in ["", LOBBY]:
		state["second_at"] = LOBBY
		changed = true
	if changed:
		farm.elevator_changed.emit()
	return changed
