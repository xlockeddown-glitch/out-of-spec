class_name RingCase
extends RefCounted
## The Wall Says 53 and How Many Can Stay (slice 417), by the camp's radio. The ring's wall
## monitor and its portable disagree. Swapping them tells rooms from monitors, and span gas
## tells which monitor to believe. Then come the days the ring has, and how many it can keep.
## Every farm has the same numbers and everyone sees the same ones, so nothing here is secret;
## only the host moves the state, kept under KEY in GameState.groundfall_state. Nothing counts
## down: the days are written on the card once. Numbers and lines: data/ring.json.

const TABLE: StringName = &"ring"
const QUEST: String = "the_wall_says_53"
const STAY_QUEST: String = "how_many_can_stay"
## Where this sits in groundfall_state. Farms from before slice 417 have no such key.
const KEY: String = "ring"
const KEYS: Array[String] = ["step", "swapped", "sorted", "span", "days", "doubt", "scrub", "places", "told"]
const RADIO_AT := Vector2(-79.4, -3.4)  # By the camp's east edge, clear of the hatch and the four.
const TAMSIN_AT := Vector2(-80.5, -4.0)  # Where she waits to say the number.
const ASKS: Array[String] = ["again", "swap", "photo"]
const ROOMS: Array[String] = ["hall", "green"]
const UNITS: Array[String] = ["wall", "portable"]
## What makes the difference between the rooms, then between the monitors.
const SORTS: Array[String] = ["room_unit", "unit_room", "room_room", "unit_unit"]
const RIGHT_SORT: String = "room_unit"
const MOLAR_G: float = 44.01
const GAS_R: float = 8.314
const DEFAULTS: Dictionary = { "HALL_PPM": 6500, "GREEN_PPM": 5200, "WALL_LOW_PPM": 1800, "SPAN_PPM": 2000,
	"LIMIT_PPM": 10000, "U_READ_PPM": 120, "SLOPE_NEAR": 5, "DOUBT_WIDE": 6, "FLOW_M3": 36000, "IN_G": 8.2,
	"OUT_G": 3.2, "U_SCRUB_KG": 10, "SCRUB_NEAR": 2, "PEOPLE": 240, "BREATH_KG": 1.0, "AIR_M3": 475000,
	"RING_KPA": 70, "RING_C": 20, "WRONG_H": 1, "REACH_M": 2.8 }
const MOST: int = 1000000


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func say(value: float, decimals: int = 0) -> String:
	return SP811.number(value, decimals)


static func state_of(farm: Node) -> Dictionary:
	return farm.groundfall_state.get(KEY, {})


static func step_of(farm: Node) -> int:
	return int(state_of(farm).get("step", 0))


## "" until the ring calls. Every later stage is kept in the state.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return "called" if farm.groundfall_stage == "landed" and farm.quest_state.has(QUEST) else ""
	if int(state.told) >= 0:
		return "told"
	if int(state.places) > 0:
		return "places_known"
	if int(state.scrub) > 0:
		return "scrubber_known"
	if int(state.days) > 0:
		return "days_given"
	if bool(state.span):
		return "wall_wrong"
	if bool(state.sorted):
		return "sorted"
	return "swapped" if bool(state.swapped) else "ring_read"


# --- The sums -----------------------------------------------------------------

## What `unit` shows in `room`, or on the "span" bottle.
static func shown_ppm(room: String, unit: String) -> float:
	var real: float = { "hall": num("HALL_PPM"), "green": num("GREEN_PPM"), "span": num("SPAN_PPM") }[room]
	return real - (num("WALL_LOW_PPM") if unit == "wall" else 0.0)


## The [room, unit] pairs that have been read once Quade has done `ask`.
static func cells_after(ask: String) -> Array[Array]:
	var cells: Array[Array] = [["hall", "wall"], ["green", "portable"]]
	if ask == "swap":
		cells.append_array([["hall", "portable"], ["green", "wall"]] as Array[Array])
	return cells


## True when `cells` can tell a room from a monitor: one room read by both monitors, and
## one monitor read in both rooms.
static func separates(cells: Array[Array]) -> bool:
	var room_twice: bool = ROOMS.any(func(room: String) -> bool: return [room, "wall"] in cells and [room, "portable"] in cells)
	return room_twice and UNITS.any(func(unit: String) -> bool: return ["hall", unit] in cells and ["green", unit] in cells)


static func has_cell(state: Dictionary, room: String, unit: String) -> bool:
	if state.is_empty():
		return false
	return bool(state.span) if room == "span" else [room, unit] in cells_after("swap" if bool(state.swapped) else "")


static func rooms_apart() -> float:
	return num("HALL_PPM") - num("GREEN_PPM")


## The wall unit's log, one reading a day, today last.
static func log_ppm() -> Array[float]:
	var out: Array[float] = []
	for reading: Variant in DataManager.get_value(TABLE, "LOG_PPM", []):
		out.append(float(reading))
	return out


## The best straight line through the log: { slope, doubt } in µmol/mol per day, doubt at k = 2.
static func fit() -> Dictionary:
	var log_read: Array[float] = log_ppm()
	var count: int = log_read.size()
	if count < 3:
		return { "slope": 0.0, "doubt": 0.0 }
	var day_mid: float = (count - 1) / 2.0
	var mean: float = log_read.reduce(func(sum: float, reading: float) -> float: return sum + reading, 0.0) / count
	var across: float = 0.0
	var both: float = 0.0
	for i: int in count:
		across += pow(i - day_mid, 2)
		both += (i - day_mid) * (log_read[i] - mean)
	var slope: float = both / across
	var left: float = 0.0
	for i: int in count:
		left += pow(log_read[i] - mean - slope * (i - day_mid), 2)
	return { "slope": slope, "doubt": 2.0 * sqrt(left / (count - 2) / across) }


## Days until the hall meets the limit, on a line that climbs `slope` a day from today.
static func days_at(slope: float) -> float:
	return (num("LIMIT_PPM") - num("HALL_PPM")) / slope


## How far off those days can be (k = 2): the line's tilt, and today's reading.
static func days_doubt() -> float:
	var best: Dictionary = fit()
	return days_at(best.slope) * sqrt(pow(best.doubt / best.slope, 2) + pow(num("U_READ_PPM") / (num("LIMIT_PPM") - num("HALL_PPM")), 2))


static func scrub_kg() -> float:
	return num("FLOW_M3") * (num("IN_G") - num("OUT_G")) / 1000.0


static func breath_kg() -> float:
	return num("PEOPLE") * num("BREATH_KG")


## What `kg` of CO2 a day adds to the ring's air, in µmol/mol per day (the ideal gas law).
static func climb_ppm(kg: float) -> float:
	var full_kg_m3: float = num("RING_KPA") * MOLAR_G / (GAS_R * (num("RING_C") + 273.15))
	return kg / (num("AIR_M3") * full_kg_m3) * 1.0e6


## The most people the scrubbers keep up with on a poor day: the low end, never the middle.
static func safe_places() -> int:
	return floori((scrub_kg() - num("U_SCRUB_KG")) / num("BREATH_KG") + 1.0e-6)


# --- Doing it -----------------------------------------------------------------

## "" when `who` stands at the camp radio, on foot. Guests ask this for their own screen.
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("not_yet")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite():
		return line("on_foot")
	return "" if foot.distance_to(RADIO_AT) <= num("REACH_M") + slack else line("too_far")


static func _guard(farm: Node, who: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	if why == "" and step != step_of(farm) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	if why == "" and stage_of(farm) == "told":
		why = line("told_already")
	return why


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "step": step_of(farm) }


## The answer names its sound, because a guest can hear back before the new state arrives.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.groundfall_state[KEY].step += 1
	farm.groundfall_changed.emit()
	farm.claim_quests()
	var reply: Dictionary = _reply(farm, true, said)
	reply["sound"] = sound  # A plain key: the wire takes no StringName.
	return reply


## One job at the radio: "answer" the call, one of ASKS, "span" gas, or "tell" the ring.
static func do_step(farm: Node, who: String, job: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and job not in ASKS and job not in ["answer", "span", "tell"]:
		why = line("bad_job")
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = state_of(farm)
	var stage: String = stage_of(farm)
	if job == "answer":
		if stage != "called":
			return _reply(farm, false, line("moved_on"))
		farm.groundfall_state[KEY] = { "step": 0, "swapped": false, "sorted": false, "span": false,
			"days": 0, "doubt": 0, "scrub": 0, "places": 0, "told": -1 }
		return _done(farm, line("answered") % [_shown("hall", "wall"), _shown("green", "portable")], "page")
	if state.is_empty():
		return _reply(farm, false, line("answer_first"))
	if job in ASKS:
		if stage != "ring_read":
			return _reply(farm, false, line("moved_on"))
		if not separates(cells_after(job)):  # Free, and the table stays as it was.
			var joke: Dictionary = _reply(farm, true, line("ask_photo") if job == "photo" else line("ask_again") % [_shown("hall", "wall"), _shown("green", "portable")])
			joke["sound"] = "page"
			return joke
		state.swapped = true
		return _done(farm, line("ask_swap") % [_shown("hall", "portable"), _shown("green", "wall")], "read")
	if job == "span":
		if stage != "sorted":
			return _reply(farm, false, line("moved_on" if bool(state.span) else "early"))
		state.span = true
		return _done(farm, line("span_good") % [say(num("SPAN_PPM")), _shown("span", "portable"), _shown("span", "wall")], "good")
	if stage != "places_known":
		return _reply(farm, false, line("early"))
	state.told = GameClock.get_day_index()
	return _done(farm, line("told") % [say(state.places), say(num("PEOPLE") - state.places)], "good")


static func _shown(room: String, unit: String) -> String:
	return say(shown_ppm(room, unit))


## The stage each question is asked at.
const ASKED_AT: Dictionary[String, String] = { "sort": "swapped", "days": "wall_wrong", "scrub": "days_given", "places": "scrubber_known" }


## An answer on the card. "sort" takes one of SORTS; "days" takes the line's tilt and the give
## or take in days; "scrub" takes kg per day; "places" takes people. A wrong one costs WRONG_H of
## the day and earns a hint, never a dead end. It moves the card's step on too, so the same
## answer sent twice is only charged once.
static func answer(farm: Node, who: String, question: String, choice: String, value: int, doubt: int, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	var state: Dictionary = state_of(farm)
	if why == "":
		if not ASKED_AT.has(question) or (question == "sort") != (choice in SORTS) or value < 0 or value > MOST or doubt < 0 or doubt > MOST:
			why = line("bad_job")
		elif state.is_empty():
			why = line("answer_first")
		elif stage_of(farm) != ASKED_AT[question]:
			why = line("moved_on" if _is_answered(state, question) else "early")
	# Asked before the answer is judged, so a full evening gives nothing away.
	var hours: float = num("WRONG_H")
	if why == "" and GameClock.waits_within(hours / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(farm, false, why)
	var hint: String = _hint(question, choice, value, doubt)
	if hint != "":
		state.step += 1
		farm.groundfall_changed.emit()
		GameClock.advance(hours / GameClock.HOURS_PER_DAY)
		var wrong: Dictionary = _reply(farm, false, hint)
		wrong["sound"] = "bad"
		return wrong
	match question:
		"sort":
			state.sorted = true
			return _done(farm, line("sort_good") % [say(rooms_apart()), say(num("WALL_LOW_PPM"))], "good")
		"days":
			state.days = roundi(days_at(fit().slope))
			state.doubt = doubt
			return _done(farm, line("days_good") % [say(state.days), say(doubt)], "good")
		"scrub":
			state.scrub = roundi(scrub_kg())
			var stays: float = breath_kg() - scrub_kg()
			return _done(farm, line("scrub_good") % [say(state.scrub), say(num("U_SCRUB_KG")), say(num("PEOPLE")), say(breath_kg()),
				say(stays), say(climb_ppm(stays)), slope_text()], "good")
	state.places = safe_places()
	return _done(farm, line("places_good") % [say(state.places), say(num("PEOPLE") - state.places)], "good")


## "100 ± 10", in µmol/mol per day.
static func slope_text() -> String:
	return "%s\u00a0±\u00a0%s" % [say(fit().slope), say(fit().doubt)]


static func _is_answered(state: Dictionary, question: String) -> bool:
	return bool(state.sorted) if question == "sort" else int(state[question]) > 0


## "" when the answer is right.
static func _hint(question: String, choice: String, value: int, doubt: int) -> String:
	match question:
		"sort":
			match choice:
				RIGHT_SORT:
					return ""
				"room_room":
					return line("sort_room_room") % say(num("WALL_LOW_PPM"))
				"unit_unit":
					return line("sort_unit_unit") % say(rooms_apart())
			return line("sort_unit_room")
		"days":
			var off: float = value - float(fit().slope)
			if absf(off) > num("SLOPE_NEAR"):
				return line("slope_low" if off < 0.0 else "slope_high")
			if doubt < roundi(days_doubt()):
				return line("doubt_narrow")
			return line("doubt_wide") if doubt > num("DOUBT_WIDE") else ""
		"scrub":
			return _scrub_hint(value)
	# Rounded, so 180 people against 180 kg isn't settled by the last binary digit.
	if value > roundi((scrub_kg() + num("U_SCRUB_KG")) / num("BREATH_KG")):
		return line("places_most")
	if value > roundi(scrub_kg() / num("BREATH_KG")):
		return line("places_best")
	if value > safe_places():
		return line("places_middle")
	return line("places_few") % say(safe_places() - value) if value < safe_places() else ""


static func _scrub_hint(kg: int) -> String:
	var near: float = num("SCRUB_NEAR")
	if absf(kg - scrub_kg()) <= near:
		return ""
	if absf(kg - num("FLOW_M3") * num("IN_G") / 1000.0) <= near:
		return line("scrub_in")
	if absf(kg - num("FLOW_M3") * num("OUT_G") / 1000.0) <= near:
		return line("scrub_out")
	return line("scrub_grams" if absf(kg - scrub_kg() * 1000.0) <= near * 1000.0 else "scrub_sum")


## What the radio says on `day` once the ring has its number.
static func after_line(day: int) -> String:
	var said: Array = DataManager.get_value(TABLE, "ui_after", [])
	return "" if said.is_empty() else str(said[posmod(day, said.size())])


## Why a saved ring card can't be used, or "".
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "The ring's card is not a dictionary."
	var state: Dictionary = raw
	if state.size() != KEYS.size() or not state.has_all(KEYS):
		return "The ring's card has the wrong keys."
	for key: String in KEYS:
		if typeof(state[key]) != (TYPE_BOOL if key in ["swapped", "sorted", "span"] else TYPE_INT):
			return "The ring's card has a bad '%s'." % key
	if state.step < 1 or state.told < -1:
		return "The ring's card has a bad value."
	for key: String in ["days", "doubt", "scrub", "places"]:  # Not against today's numbers: those may be tuned.
		if state[key] < 0 or state[key] > MOST:
			return "The ring's card has an impossible '%s'." % key
	# Each needs the one before it.
	var done: Array[bool] = [state.swapped, state.sorted, state.span, state.days > 0, state.scrub > 0, state.places > 0, state.told >= 0]
	for i: int in range(1, done.size()):
		if done[i] and not done[i - 1]:
			return "The ring's card has its steps out of order."
	return "" if (state.days > 0) == (state.doubt > 0) else "The ring's card has days with no give or take."
