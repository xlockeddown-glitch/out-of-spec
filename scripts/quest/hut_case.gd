class_name HutCase
extends RefCounted
## Give or Take, part 2: Three Shifts as Chet. The rules only: GameState keeps the state, the
## secret and who is on shift.
##
## A snow slope has slid over the hut's door. From the radio in the dome one player at a time takes
## a shift as Chet and turns three opinions into numbers: the soup (a scale that doesn't read zero,
## and the weight of the tins), the air (five bags timed in a row, so his thumb matters five times
## less) and the dish (halfway between two spots where the signal has dropped by the same amount).
##
## The state is shared: what was read, marked and worked out. The secret holds what is still to be
## measured; it is the host's alone and FarmSync never sends it. Who is on shift (hut_holder) is
## for this visit only and never saved, and it counts only while that player is here and in the
## dome, so nobody can lock the hut. The red lever and leaving keep every step. No clock runs in
## the hut between shifts. Wording and numbers are in the table, all [PLACEHOLDER].

const TABLE: StringName = &"chet_shifts"
const QUESTS: Array[String] = ["three_shifts_as_chet"]
const AFTER: String = "calibrating_chet"
const KEEPSAKE: String = "chets_notebook"
const TINS: int = 8
const SOUP_TINS: int = 6
const SCALE_JOBS: Array[String] = ["look", "zero", "tin", "all"]
const SUMS: Array[String] = ["none", "one", "six", "scale"]
const FAN_ANSWERS: Array[String] = ["fine", "up", "duct"]
const TURNS: Array[int] = [-5, -1, 1, 5]
const MARK_JOBS: Array[String] = ["top", "mark", "clear", "half"]
const TIMES: Array[String] = ["one", "five", "one_clear", "five_clear"]
const KEYS: Array[String] = ["begun", "home", "scale", "looked", "zeroed", "tin", "tins", "odd", "soup", "times", "duct", "air",
	"dish", "signal", "marks", "locked", "done", "by"]
const SECRET_KEYS: Array[String] = ["scale", "tin", "tins", "blocked", "clear", "thumb", "peak", "start"]
const DAY_MAX: int = 1000000


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, 0.0)


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, 0.1)


## scale, tin, dish, signal: -1.0 or -1 until read. scale is what the empty scale shows, in every
## reading until it is zeroed; looked says somebody has seen it. tins: the eight readings with the zero taken off.
## odd: the tins found not to be soup. times: seconds read, by TIMES. marks: [angle, signal].
static func clean() -> Dictionary:
	return { "begun": false, "home": false, "scale": -1.0, "looked": false, "zeroed": false, "tin": -1.0, "tins": [], "odd": [], "soup": false,
		"times": {}, "duct": false, "air": false, "dish": -1, "signal": -1, "marks": [], "locked": false, "done": -1, "by": "" }


# --- Where the farm is --------------------------------------------------------------

## "", ready, soup, air, dish, door or done.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.hut_state
	if state.done >= 0:
		return "done"
	if not state.begun:
		return "ready" if QuestEngine.is_done(farm, AFTER) else ""
	if not state.soup:
		return "soup"
	if not state.air:
		return "air"
	return "door" if state.locked else "dish"


## Who is on shift, or "". Someone who has gone, or has left the dome, is not.
static func holder(farm: Node) -> String:
	var who: String = farm.hut_holder
	if who == "" or FarmCommands.guest:
		return who
	return who if who in farm.players_present() and farm.place_of(who) == ZonePresence.DOME else ""


## Host: frees the boots of someone who can't be wearing them any more.
static func tidy(farm: Node) -> void:
	if not FarmCommands.guest and farm.hut_holder != "" and holder(farm) == "":
		free_seat(farm)


## Host: the shift is over, whoever has it.
static func free_seat(farm: Node) -> void:
	if farm.hut_holder != "":
		farm.hut_holder = ""
		farm.hut_changed.emit()


## The notebook page, held by everyone on the farm once the door is open. Read from the state, so
## it can't come twice.
static func keepsake(farm: Node) -> String:
	return KEEPSAKE if farm.hut_state.done >= 0 else ""


# --- The secret (host) --------------------------------------------------------------

static func _hundredths(rng: RandomNumberGenerator, key: String) -> float:
	return rng.randi_range(roundi(num(key + "_MIN") * 100.0), roundi(num(key + "_MAX") * 100.0)) / 100.0


static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:three_shifts_as_chet" % seed_value)
	var tin: float = _hundredths(rng, "TIN")
	var tins: Array = []
	for i: int in TINS:
		tins.append(snappedf(tin + _hundredths(rng, "SOUP"), 0.01))
	var tea: int = rng.randi_range(0, TINS - 1)
	var screws: int = posmod(tea + rng.randi_range(1, TINS - 1), TINS)
	tins[tea] = snappedf(tin + _hundredths(rng, "TEA"), 0.01)
	tins[screws] = snappedf(tin + _hundredths(rng, "SCREWS"), 0.01)
	var thumb: Dictionary = {}
	for key: String in TIMES:
		thumb[key] = rng.randf_range(num("THUMB_ONE_MIN"), num("THUMB_ONE_MAX")) if key.begins_with("one") \
			else rng.randf_range(-num("THUMB_FIVE"), num("THUMB_FIVE"))
	var peak: int = rng.randi_range(int(num("PEAK_MIN")), int(num("PEAK_MAX")))
	var slip: int = rng.randi_range(int(num("SLIP_MIN")), int(num("SLIP_MAX")))
	return { "scale": _hundredths(rng, "ZERO"), "tin": tin, "tins": tins,
		"blocked": rng.randf_range(num("BLOCKED_MIN"), num("BLOCKED_MAX")), "clear": rng.randf_range(num("CLEAR_MIN"), num("CLEAR_MAX")),
		"thumb": thumb, "peak": peak, "start": peak + (slip if rng.randf() < 0.5 else -slip) }


## The host draws it, salted, the first time it is needed. A guest never has one. If a damaged save
## lost it, the shift that was half way starts again, since a new draw might not match its readings.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.hut_secret as Dictionary).is_empty():
		var state: Dictionary = farm.hut_state
		var fresh: Dictionary = clean()
		var half: Array[String] = []
		if not state.soup:
			half.append_array(["scale", "looked", "zeroed", "tin", "tins", "odd"])
		if not state.air:
			half.append_array(["times", "duct"])
		if not state.locked:
			half.append_array(["dish", "signal", "marks"])
		for key: String in half:
			state[key] = fresh[key]
		farm.hut_secret = draw_secret(ClaimCase.host_salted(farm.world_seed))
	return farm.hut_secret


## What the meter shows at `angle`: whole steps, and flat on top.
static func signal_at(angle: int, peak: int) -> int:
	var off: float = (angle - peak) / num("SIGNAL_W")
	return int(snappedf(100.0 * exp(-off * off), num("SIGNAL_STEP")))


# --- The sums, from the shared state alone ------------------------------------------

## What the scale shows for a true weight. Until it is zeroed, its own reading is in there too.
static func reads(state: Dictionary, kg: float) -> String:
	return SP811.number(kg if state.zeroed else kg + maxf(state.scale, 0.0), 2)


static func soup_total(state: Dictionary) -> float:
	var sum: float = 0.0
	for i: int in state.tins.size():
		if i not in state.odd:
			sum += float(state.tins[i])
	return snappedf(sum, 0.01)


## { kg, kg_u, days, days_u }, or empty before the sum is done. The give or take is the worst case:
## SCALE_U for each time a reading counts. The total counts once and the empty tin six times. A scale
## that wasn't zeroed adds its own reading: off the total once and off the tin six times is
## total − 6 × tin + 5 × zero, so five times more.
static func soup(state: Dictionary) -> Dictionary:
	if not state.soup:
		return {}
	var kg: float = snappedf(soup_total(state) - SOUP_TINS * float(state.tin), 0.01)
	var kg_u: float = _soup_u(state.zeroed)
	return { "kg": kg, "kg_u": kg_u, "days": kg / num("SOUP_PER_DAY"), "days_u": kg_u / num("SOUP_PER_DAY") }


static func _soup_u(zeroed: bool) -> float:
	return num("SCALE_U") * (1 + SOUP_TINS + (0 if zeroed else SOUP_TINS - 1))


## Chet eats only on a shift: a day's soup for each one finished after the soup was weighed.
static func soup_left(state: Dictionary) -> float:
	return float(soup(state).days) - int(state.air) - int(state.locked)


## The flow from one of TIMES: { flow, u, low, high }, or empty if it wasn't timed. The give or take
## is the larger side: a time read THUMB_S too long hides more air than one too short adds.
static func flow(state: Dictionary, key: String) -> Dictionary:
	if not state.times.has(key):
		return {}
	var seconds: float = state.times[key]
	var liters: float = num("BAG_L") * (1.0 if key.begins_with("one") else num("BAGS"))
	var thumb: float = num("THUMB_S")
	var high: float = liters / (seconds - thumb) if seconds > thumb else INF
	return { "flow": liters / seconds, "u": high - liters / seconds, "low": liters / (seconds + thumb), "high": high }


## A number and its give or take, to the same place: [value, give or take]. The give or take keeps
## two figures and is rounded up, so rounding never makes it a promise too small.
static func pair(value: float, u: float) -> Array:
	var places: int = 1 if u > 0.99 else 2
	var step: float = pow(10.0, -places)
	return [SP811.number(value, places), SP811.number(ceilf(u / step - 0.0001) * step, places)]


## The same for a flow, with what rounding the flow itself moves it by.
static func flow_pair(found: Dictionary) -> Array:
	var step: float = 0.1 if found.u > 0.99 else 0.01
	return pair(found.flow, found.u + absf(found.flow - snappedf(found.flow, step)))


## The middle of the two marks and its give or take. Halves happen, so both have one decimal.
static func dish_pair(state: Dictionary) -> Array:
	return [SP811.number(middle(state), 1), SP811.number(num("DISH_U"), 1)]


static func middle(state: Dictionary) -> float:
	return (int(state.marks[0][0]) + int(state.marks[1][0])) / 2.0


static func soup_work(state: Dictionary) -> Array[String]:
	var found: Dictionary = soup(state)
	var tail: Array = [SP811.number(found.kg, 2), SP811.number(num("SCALE_U"), 2), SP811.number(found.kg_u, 2)]
	var first: String
	if state.zeroed:
		first = line("ui_soup_work") % ([reads(state, soup_total(state)), reads(state, state.tin)] + tail)
	else:
		var zero: String = SP811.number(state.scale, 2)
		first = line("ui_soup_work_scale") % ([reads(state, soup_total(state)), zero, reads(state, state.tin), zero] + tail + [SP811.number(_soup_u(true), 2)])
	return [first, line("ui_soup_days") % ([SP811.number(num("SOUP_PER_DAY"), 2)] + pair(found.days, found.days_u))]


static func air_work(state: Dictionary) -> String:
	var key: String = "five_clear" if state.duct else "five"
	var found: Dictionary = flow(state, key)
	var said: Array = flow_pair(found)
	return line("ui_air_work") % [SP811.integer(int(num("BAGS"))), SP811.integer(int(num("BAG_L"))), SP811.number(state.times[key], 1),
		said[0], SP811.number(num("THUMB_S"), 1), said[1]]


static func dish_work(state: Dictionary) -> String:
	var said: Array = dish_pair(state)
	return line("ui_dish_work") % [SP811.integer(state.marks[0][0]), SP811.integer(state.marks[1][0]), said[0], said[0], said[1]]


## Every line has a guess. The measured ones have a number, a unit and a give or take as well.
static func notebook(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append(line("book_soup") % pair(soup(state).days, soup(state).days_u) if state.soup else line("book_soup_guess"))
	var blocked: Dictionary = flow(state, "five")
	if not blocked.is_empty():
		out.append(line("book_air_blocked") % flow_pair(blocked))
	elif not state.air:
		out.append(line("book_air_guess"))
	if state.air:
		var clear: Dictionary = flow(state, "five_clear")
		out.append(line("book_air") % flow_pair(clear))
	out.append(line("book_dish") % dish_pair(state) if state.locked else line("book_dish_guess"))
	if state.soup:
		out.append(line("book_soup_left") % pair(soup_left(state), soup(state).days_u))
	return out


# --- What the players do (host) -----------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if farm.place_of(who) != ZonePresence.DOME:
		return line("not_here")
	match stage_of(farm):
		"":
			return line("not_ready")
		"done":
			return line("is_done")
	return ""


## Why `who` can't do a job of `stage` now, or "".
static func _shift_guard(farm: Node, who: String, stage: String) -> String:
	var why: String = _guard(farm, who)
	if why == "" and holder(farm) != who:
		why = line("no_seat")
	if why == "" and stage_of(farm) != stage:
		why = line("not_yet")
	return why


static func _done(farm: Node, said: String) -> Dictionary:
	farm.hut_changed.emit()
	farm.hut_quests()
	return _reply(true, said)


static func _no_time(job: String) -> bool:
	return GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY)


static func _spend(job: String) -> void:
	GameClock.advance(hours_for(job) / GameClock.HOURS_PER_DAY)


## A wrong answer costs a little time and a hint, and can be tried again.
static func _wrong(farm: Node, hint: String) -> Dictionary:
	if _no_time("wrong"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	_spend("wrong")
	return _reply(false, hint)


## Takes the seat. The first shift, the next one, and the one after the red lever.
static func start(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var on_shift: String = holder(farm)
	if on_shift != "" and on_shift != who:
		return _reply(false, line("taken") % on_shift.capitalize())
	var state: Dictionary = farm.hut_state
	ensure_secret(farm)
	var said: String = line("start_back" if state.home else "start_again" if state.begun else "start")
	state.begun = true
	state.home = false
	farm.hut_holder = who
	return _done(farm, said)


## Ends the shift. Everything measured so far is kept.
static func leave(farm: Node, who: String) -> Dictionary:
	if FarmCommands.guest:
		return _reply(false, line("not_host"))
	if farm.hut_holder != who or who == "":
		return _reply(false, line("no_seat"))
	free_seat(farm)
	return _reply(true, line("leave"))


## The red lever works in every step of a shift. A rover fetches him, and start() picks it up again.
static func lever(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and holder(farm) != who:
		why = line("no_seat")
	if why != "":
		return _reply(false, why)
	farm.hut_state.home = true
	farm.hut_holder = ""
	return _done(farm, line("lever"))


static func scale(farm: Node, who: String, job: String) -> Dictionary:
	var why: String = _shift_guard(farm, who, "soup")
	if why == "" and job not in SCALE_JOBS:
		why = line("no_such")
	var hidden: Dictionary = ensure_secret(farm)
	var state: Dictionary = farm.hut_state
	if why == "" and job == "zero" and not state.looked:
		why = line("scale_look_first")
	if why != "":
		return _reply(false, why)
	if job != "zero" and _no_time("job"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	state.scale = hidden.scale
	match job:
		"look":
			if state.zeroed:
				return _reply(true, line("scale_zero_again"))
			if not state.looked:
				state.looked = true
				_spend("job")
			return _done(farm, line("scale_look") % SP811.number(state.scale, 2))
		"zero":
			state.zeroed = true
			return _done(farm, line("scale_zeroed"))
		"tin":
			if state.tin < 0.0:
				state.tin = hidden.tin
				_spend("job")
			return _done(farm, line("tin_weighed") % reads(state, state.tin))
	if state.tins.is_empty():
		state.tins = hidden.tins.duplicate()
		_spend("job")
	return _done(farm, line("all_weighed"))


## Is tin `index` one of the two that aren't soup?
static func odd(farm: Node, who: String, index: int) -> Dictionary:
	var why: String = _shift_guard(farm, who, "soup")
	var state: Dictionary = farm.hut_state
	if why == "" and (index < 0 or index >= TINS):
		why = line("no_such")
	if why == "" and state.tins.is_empty():
		why = line("odd_first")
	if why != "":
		return _reply(false, why)
	var said: String = str(index + 1)
	if is_soup(state, index):
		return _wrong(farm, line("odd_hint") % said)
	if index not in state.odd:
		state.odd.append(index)
	return _done(farm, line("odd_tea" if state.tins[index] < num("SOUP_MIN") else "odd_screws") % said)


static func is_soup(state: Dictionary, index: int) -> bool:
	var kg: float = state.tins[index]
	return kg > num("SOUP_MIN") + num("TIN_MIN") - 0.005 and kg < num("SOUP_MAX") + num("TIN_MAX") + 0.005


## What comes off the reading of the six soup tins.
static func sum(farm: Node, who: String, answer: String) -> Dictionary:
	var why: String = _shift_guard(farm, who, "soup")
	var state: Dictionary = farm.hut_state
	if why == "" and answer not in SUMS:
		why = line("no_such")
	if why == "" and (state.odd.size() < TINS - SOUP_TINS or state.tin < 0.0):
		why = line("sum_first")
	if why == "" and answer == "scale" and not state.looked:
		why = line("scale_look_first")
	if why != "":
		return _reply(false, why)
	if answer in ["none", "one"]:
		return _wrong(farm, line("sum_" + answer))
	if answer == "six" and not state.zeroed:
		return _wrong(farm, line("sum_six_unseen") if not state.looked else line("sum_six") % SP811.number(state.scale, 2))
	state.soup = true
	var found: Dictionary = soup(state)
	return _done(farm, line("soup_done") % pair(found.days, found.days_u))


## Times one bag, or five in a row. The thumb is off by about the same however many bags it is.
static func bag(farm: Node, who: String, count: int) -> Dictionary:
	var why: String = _shift_guard(farm, who, "air")
	var state: Dictionary = farm.hut_state
	if why == "" and count != 1 and count != int(num("BAGS")):
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	var hidden: Dictionary = ensure_secret(farm)
	var key: String = ("one" if count == 1 else "five") + ("_clear" if state.duct else "")
	if not state.times.has(key):
		if _no_time("job"):
			return _reply(false, farm.NO_TIME_TONIGHT)
		state.times[key] = timed(hidden, key)
		_spend("job")
	var seconds: String = SP811.number(state.times[key], 1)
	var found: Dictionary = flow(state, key)
	match key:
		"one":
			return _done(farm, line("bag_one") % [seconds, SP811.number(found.low, 1), SP811.number(found.high, 1), SP811.number(num("AIR_NEED"), 0)])
		"one_clear":
			return _done(farm, line("bag_one_clear") % seconds)
		"five":
			return _done(farm, line("bag_five") % seconds)
	state.air = true
	return _done(farm, line("air_done") % flow_pair(found))


## The seconds Chet reads, to 0.1 s.
static func timed(hidden: Dictionary, key: String) -> float:
	var bags: float = 1.0 if key.begins_with("one") else num("BAGS")
	var rate: float = hidden.clear if key.ends_with("clear") else hidden.blocked
	return maxf(snappedf(bags * num("BAG_L") / rate + float(hidden.thumb[key]), 0.1), 0.1)


static func fan(farm: Node, who: String, answer: String) -> Dictionary:
	var why: String = _shift_guard(farm, who, "air")
	var state: Dictionary = farm.hut_state
	if why == "" and answer not in FAN_ANSWERS:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if state.duct:
		return _reply(true, line("duct_again"))
	if answer != "duct":
		return _wrong(farm, line("fan_" + answer))
	if not state.times.has("five"):
		return _reply(false, line("fan_more"))
	state.duct = true
	return _done(farm, line("duct_done"))


## Turns the crank. This takes no time, so nobody has to count their turns.
static func turn(farm: Node, who: String, by: int) -> Dictionary:
	var why: String = _shift_guard(farm, who, "dish")
	if why == "" and by not in TURNS:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.hut_state
	var from: int = dish_angle(farm)
	var to: int = clampi(from + by, 0, int(num("DISH_MAX")))
	state.dish = to
	state.signal = signal_at(to, farm.hut_secret.peak)
	return _done(farm, line("dish_end") if to == from else line("dish_moved") % [SP811.integer(to), SP811.integer(state.signal)])


## Host: where the dish points, read off for everyone the first time.
static func dish_angle(farm: Node) -> int:
	var hidden: Dictionary = ensure_secret(farm)
	var state: Dictionary = farm.hut_state
	if state.dish < 0:
		state.dish = hidden.start
		state.signal = signal_at(state.dish, hidden.peak)
	return state.dish


static func mark(farm: Node, who: String, job: String) -> Dictionary:
	var why: String = _shift_guard(farm, who, "dish")
	if why == "" and job not in MARK_JOBS:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	var at: int = dish_angle(farm)
	var state: Dictionary = farm.hut_state
	var level: String = SP811.integer(state.signal)
	match job:
		"clear":
			state.marks = []
			return _done(farm, line("dish_unmarked"))
		"top":
			return _wrong(farm, line("dish_top") % [level, level] if state.signal == 100 else line("dish_need_pair"))
		"half":
			if state.marks.size() < 2:
				return _reply(false, line("dish_need_pair"))
			state.locked = true
			state.dish = roundi(middle(state))
			state.signal = signal_at(state.dish, farm.hut_secret.peak)
			return _done(farm, line("dish_done"))
	if state.marks.size() == 2:
		return _reply(false, line("dish_marks_full"))
	if state.signal == 100:
		return _reply(false, line("dish_mark_top"))
	if state.signal < int(num("SIGNAL_LOW")):
		return _reply(false, line("dish_low"))
	if state.marks.is_empty():
		state.marks.append([at, state.signal])
		return _done(farm, line("dish_marked") % [SP811.integer(at), level, level])
	var peak: int = farm.hut_secret.peak
	var first: Array = state.marks[0]
	if signi(at - peak) == signi(int(first[0]) - peak):
		return _reply(false, line("dish_same_side"))
	if state.signal != first[1]:
		return _reply(false, line("dish_uneven") % [level, SP811.integer(first[1])])
	state.marks.append([at, state.signal])
	return _done(farm, line("dish_pair") % [level, SP811.integer(first[0]), SP811.integer(at)])


static func door(farm: Node, who: String) -> Dictionary:
	var why: String = _shift_guard(farm, who, "door")
	if why == line("not_yet"):
		why = line("need_door")
	if why != "":
		return _reply(false, why)
	farm.hut_state.done = GameClock.get_day_index()
	farm.hut_state.by = who
	farm.hut_holder = ""
	return _done(farm, line("door_done"))


# --- Saves and sync -----------------------------------------------------------------

static func _num(value: Variant, low: float, high: float) -> bool:
	return value is float and is_finite(value) and value >= low - 0.0001 and value <= high + 0.0001


## A mark, or the dish itself, and what the meter said there.
static func _aim(angle: Variant, level: Variant) -> bool:
	return angle is int and level is int and angle >= 0 and angle <= int(num("DISH_MAX")) \
		and level >= 0 and level <= 100 and level % int(num("SIGNAL_STEP")) == 0


static func _tins_ok(tins: Variant) -> bool:
	if not tins is Array or tins.size() != TINS:
		return false
	var light: int = 0
	var heavy: int = 0
	for kg: Variant in tins:
		if _num(kg, num("TIN_MIN") + num("TEA_MIN"), num("TIN_MAX") + num("TEA_MAX")):
			light += 1
		elif _num(kg, num("TIN_MIN") + num("SCREWS_MIN"), num("TIN_MAX") + num("SCREWS_MAX")):
			heavy += 1
		elif not _num(kg, num("TIN_MIN") + num("SOUP_MIN"), num("TIN_MAX") + num("SOUP_MAX")):
			return false
	return light == 1 and heavy == 1


## The most and least a timing can read, thumb and rounding included.
static func _time_ok(key: String, value: Variant) -> bool:
	var liters: float = num("BAG_L") * (1.0 if key.begins_with("one") else num("BAGS"))
	var rate: String = "CLEAR" if key.ends_with("clear") else "BLOCKED"
	return _num(value, maxf(liters / num(rate + "_MAX") - num("THUMB_S"), 0.1), liters / num(rate + "_MIN") + num("THUMB_S"))


## Why a saved or synced state can't be used, or "". Each step needs the one before it.
static func problem(raw: Variant) -> String:
	const BAD: String = "'hut_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size():
		return BAD
	for key: Variant in raw:
		if not key is String or key not in KEYS:
			return BAD
	for key: String in ["begun", "home", "looked", "zeroed", "soup", "duct", "air", "locked"]:
		if not raw[key] is bool:
			return BAD
	if not raw.tins is Array or not raw.odd is Array or not raw.times is Dictionary or not raw.marks is Array \
			or not raw.done is int or not raw.by is String or not raw.dish is int or not raw.signal is int:
		return BAD
	if not (raw.scale is float and raw.scale == -1.0) and not _num(raw.scale, num("ZERO_MIN"), num("ZERO_MAX")):
		return BAD
	if not (raw.tin is float and raw.tin == -1.0) and not _num(raw.tin, num("TIN_MIN"), num("TIN_MAX")):
		return BAD
	if raw.zeroed and not raw.looked or raw.scale < 0.0 and (raw.looked or raw.tin >= 0.0 or not raw.tins.is_empty()) or not raw.tins.is_empty() and not _tins_ok(raw.tins):
		return BAD
	var seen: Array = []
	for index: Variant in raw.odd:
		if not index is int or index in seen or index < 0 or index >= raw.tins.size() or is_soup(raw, index):
			return BAD
		seen.append(index)
	if raw.soup and (raw.odd.size() != TINS - SOUP_TINS or raw.tin < 0.0 or not raw.looked):
		return BAD
	for key: Variant in raw.times:
		if not key is String or key not in TIMES or not _time_ok(key, raw.times[key]) or key.ends_with("clear") and not raw.duct:
			return BAD
	if raw.duct and not raw.times.has("five") or raw.air != raw.times.has("five_clear"):
		return BAD
	if raw.dish == -1 or raw.signal == -1:
		if raw.dish != raw.signal or not raw.marks.is_empty():
			return BAD
	elif not _aim(raw.dish, raw.signal):
		return BAD
	for at: Variant in raw.marks:
		if not at is Array or at.size() != 2 or not _aim(at[0], at[1]) or at[1] >= 100 or at[1] < int(num("SIGNAL_LOW")):
			return BAD
	if raw.marks.size() > 2 or raw.marks.size() == 2 and (raw.marks[0][1] != raw.marks[1][1] or raw.marks[0][0] == raw.marks[1][0]):
		return BAD
	if raw.locked and raw.marks.size() != 2:
		return BAD
	var steps: Array[bool] = [raw.begun, raw.soup, raw.air, raw.locked]
	for i: int in range(1, steps.size()):
		if steps[i] and not steps[i - 1]:
			return BAD
	var early: bool = raw.scale >= 0.0 or raw.tin >= 0.0 or not raw.tins.is_empty() or raw.home
	if early and not raw.begun or not raw.times.is_empty() and not raw.soup or raw.dish >= 0 and not raw.air:
		return BAD
	if raw.done == -1:
		return "" if raw.by == "" else BAD
	return "" if raw.locked and not raw.home and raw.by != "" and raw.done >= 1 and raw.done <= DAY_MAX else BAD


static func secret_problem(raw: Variant) -> String:
	const BAD: String = "'hut_secret' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != SECRET_KEYS.size() or not raw.has_all(SECRET_KEYS):
		return BAD
	if not _num(raw.scale, num("ZERO_MIN"), num("ZERO_MAX")) or not _num(raw.tin, num("TIN_MIN"), num("TIN_MAX")) or not _tins_ok(raw.tins) \
			or not _num(raw.blocked, num("BLOCKED_MIN"), num("BLOCKED_MAX")) or not _num(raw.clear, num("CLEAR_MIN"), num("CLEAR_MAX")):
		return BAD
	if not raw.thumb is Dictionary or raw.thumb.size() != TIMES.size():
		return BAD
	for key: String in TIMES:
		var one: bool = key.begins_with("one")
		if not _num(raw.thumb.get(key), num("THUMB_ONE_MIN") if one else -num("THUMB_FIVE"), num("THUMB_ONE_MAX") if one else num("THUMB_FIVE")):
			return BAD
	if not raw.peak is int or not raw.start is int or raw.peak < int(num("PEAK_MIN")) or raw.peak > int(num("PEAK_MAX")):
		return BAD
	var slip: int = absi(raw.start - raw.peak)
	return "" if slip >= int(num("SLIP_MIN")) and slip <= int(num("SLIP_MAX")) else BAD
