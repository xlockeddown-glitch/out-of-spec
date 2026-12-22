class_name ChetCase
extends RefCounted
## Give or Take, part 1: Calibrating Chet. The rules only: GameState keeps the state and the secret.
##
## Chet guesses sizes that are known, so his eye can be checked. It reads high by about the same
## number of times every time (a bias, which can be divided out) and wanders a little (a spread,
## which can't). His corrected fuel guess is too wide to say whether the drum outlasts the storm.
## The 10 L can gives a narrower number, and the heater turned down one notch gives it margin.
##
## The state is shared: what he guessed, what was answered and what was measured. The secret holds
## his bias, the wander of each guess and what is in the drum; it is the host's alone and FarmSync
## never sends it. No clock runs on Chet: he is warm, waiting costs him nothing, and the red lever
## brings him home with every step kept. Wording and numbers are in the table, all [PLACEHOLDER].

const TABLE: StringName = &"give_or_take"
const QUESTS: Array[String] = ["calibrating_chet"]
## Both must be done before Chet calls.
const AFTER: Array[String] = ["certified_in_three_fonts", "everybodys_map_is_wrong"]
const SIZES: Array[String] = ["can", "kettle", "bucket"]
const NAMES: Array[String] = ["times", "plus", "random"]
const RIGHT_NAME: String = "times"
const USES: Array[String] = ["liters", "kilos", "both"]
const RIGHT_USE: String = "liters"
const YES: String = "yes"
const NO: String = "no"
const UNSURE: String = "unsure"
const ANSWERS: Array[String] = ["yes", "no", "probably", "unsure"]
const KEYS: Array[String] = ["heard", "guesses", "named", "used", "judged", "measured", "notch", "lever", "done", "by"]
const DAY_MAX: int = 1000000
## Redraws before the plain draw is used (draw_secret).
const DRAWS: int = 50


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, 0.0)


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, 0.25)


static func size_of(thing: String) -> float:
	return DataManager.get_number(TABLE, "sizes/" + thing, 1.0)


static func clean() -> Dictionary:
	return { "heard": false, "guesses": {}, "named": false, "used": false, "judged": false,
		"measured": 0.0, "notch": false, "lever": false, "done": -1, "by": "" }


# --- Where the farm is --------------------------------------------------------------

## "", ready, heard, guessed, named, used, judged, measured, done, or home while the red lever
## has brought him back.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.chet_state
	if state.done >= 0:
		return "done"
	if state.lever:
		return "home"
	if state.measured > 0.0:
		return "measured"
	for step: String in ["judged", "used", "named"]:
		if state[step]:
			return step
	if state.guesses.size() == SIZES.size():
		return "guessed"
	if state.heard:
		return "heard"
	return "ready" if AFTER.all(func(id: String) -> bool: return QuestEngine.is_done(farm, id)) else ""


# --- The secret (host) --------------------------------------------------------------

## What the host hides: { bias, spread: { thing: fraction }, fuel }.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:calibrating_chet" % seed_value)
	var hidden: Dictionary = { "bias": 0.0, "spread": {}, "fuel": rng.randf_range(num("FUEL_MIN"), num("FUEL_MAX")) }
	for i: int in DRAWS:
		hidden.bias = rng.randf_range(num("BIAS_MIN"), num("BIAS_MAX"))
		for thing: String in SIZES:
			hidden.spread[thing] = rng.randf_range(-num("SCATTER"), num("SCATTER"))
		if _fair(hidden):
			return hidden
	hidden.bias = (num("BIAS_MIN") + num("BIAS_MAX")) / 2.0
	for thing: String in SIZES:
		hidden.spread[thing] = 0.0
	return hidden


## He rounds what he says, so a few draws would have his guesses show another factor than most.
static func _fair(hidden: Dictionary) -> bool:
	var guesses: Dictionary = {}
	for thing: String in SIZES:
		guesses[thing] = guess_for(thing, hidden)
	return is_equal_approx(factor(guesses), usual_factor())


## The host draws it, salted, the first time it is needed. A guest never has one. If a damaged
## save lost it, guesses not yet judged are asked again, since a new draw would not match them.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.chet_secret as Dictionary).is_empty():
		if not farm.chet_state.named:
			farm.chet_state.guesses = {}
		farm.chet_secret = draw_secret(ClaimCase.host_salted(farm.world_seed))
	return farm.chet_secret


# --- The measurement ----------------------------------------------------------------

static func guess_for(thing: String, hidden: Dictionary) -> float:
	return snappedf(size_of(thing) * float(hidden.bias) * (1.0 + float(hidden.spread[thing])), num("GUESS_STEP"))


## What he says is in the drum. The same for every draw: he rounds it.
static func fuel_guess() -> float:
	return snappedf((num("FUEL_MIN") + num("FUEL_MAX")) / 2.0 * (num("BIAS_MIN") + num("BIAS_MAX")) / 2.0, num("FUEL_STEP"))


## How many times too high he reads, as the screen says it: the mean of his three guesses.
static func factor(guesses: Dictionary) -> float:
	var sum: float = 0.0
	for thing: String in guesses:
		sum += float(guesses[thing]) / size_of(thing)
	return snappedf(sum / maxi(guesses.size(), 1), 0.1)


static func usual_factor() -> float:
	return snappedf((num("BIAS_MIN") + num("BIAS_MAX")) / 2.0, 0.1)


static func per_day(state: Dictionary) -> float:
	return num("USE_LOW" if state.notch else "USE_HIGH")


## What the best number so far says, from the shared state alone: { liters, liters_u, days,
## days_u, low, high, verdict }. verdict is yes, no or unsure; empty before there is a number.
static func outlook(state: Dictionary) -> Dictionary:
	if not state.used:
		return {}
	var liters: float = state.measured
	var liters_u: float = num("CAN_U")
	if liters <= 0.0:
		liters = fuel_guess() / factor(state.guesses)
		liters_u = liters * num("EYE_U")
	var use: float = per_day(state)
	var out: Dictionary = { "liters": liters, "liters_u": liters_u, "days": liters / use, "days_u": liters_u / use,
		"low": (liters - liters_u) / use, "high": (liters + liters_u) / use, "verdict": UNSURE }
	if out.low > num("STORM_MAX"):
		out.verdict = YES
	elif out.high < num("STORM_MIN"):
		out.verdict = NO
	return out


# --- What it says -------------------------------------------------------------------

## As he says it: 13, but 2.5.
static func say(value: float) -> String:
	return SP811.number(value, 0 if is_equal_approx(value, roundf(value)) else 1)


static func say_factor(state: Dictionary) -> String:
	return SP811.number(factor(state.guesses), 1)


static func storm(key: String) -> String:
	return SP811.integer(int(num("STORM_" + key)))


static func guess_line(state: Dictionary, thing: String) -> String:
	return line("guess_" + thing) % say(state.guesses[thing])


static func measured_line(state: Dictionary) -> String:
	return line("measured") % line("words/" + SP811.number(state.measured, 1))


static func outlook_line(state: Dictionary) -> String:
	var found: Dictionary = outlook(state)
	return "" if found.is_empty() else line("ui_outlook") % [SP811.number(per_day(state), 1),
		SP811.number(found.days, 1), SP811.number(found.days_u, 1), storm("MIN"), storm("MAX")]


## His notebook. The guess and the measurement stand side by side, as if they were equals.
static func notebook(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if not state.heard:
		return out
	for thing: String in SIZES:
		if state.guesses.has(thing):
			out.append(line("ui_guess_row") % [line("names/" + thing), say(state.guesses[thing]), say(size_of(thing))])
	if state.measured > 0.0:
		out.append(line("ui_fuel_real") % [say(fuel_guess()), SP811.number(state.measured, 1), SP811.number(num("CAN_U"), 1)])
	else:
		out.append(line("ui_fuel_guess") % say(fuel_guess()))
	if state.named:
		out.append(line("ui_named") % say_factor(state))
	if state.used and state.measured <= 0.0:
		var found: Dictionary = outlook(state)
		out.append(line("ui_used") % [say(fuel_guess()), say_factor(state), SP811.number(found.liters, 0), SP811.number(found.liters_u, 0)])
	if state.used:
		out.append(outlook_line(state))
	return out


# --- What the players do (host) -----------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


## Why `who` can't do a step now, or "". The steps in `needs` must be done first.
static func _guard(farm: Node, who: String, needs: Array[String] = []) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	match stage_of(farm):
		"":
			return line("not_ready")
		"done":
			return line("is_done")
		"home":
			return line("is_home")
	for need: String in needs:
		var met: bool = farm.chet_state.guesses.size() == SIZES.size() if need == "guesses" else farm.chet_state[need]
		if not met:
			return line({ "heard": "hear_first", "guesses": "need_guesses", "named": "need_name", "used": "need_use", "judged": "need_judge" }[need])
	return ""


static func _done(farm: Node, said: String) -> Dictionary:
	farm.chet_changed.emit()
	farm.chet_quests()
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


## The first call, and the call that picks it up again after the red lever.
static func hear(farm: Node, who: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who)
	if state.lever and why == line("is_home"):
		state.lever = false
		return _done(farm, line("back"))
	if why != "":
		return _reply(false, why)
	if state.heard:
		return _reply(true, line("heard"))
	state.heard = true
	return _done(farm, line("heard"))


static func guess(farm: Node, who: String, thing: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard"])
	if why == "" and thing not in SIZES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	var hidden: Dictionary = ensure_secret(farm)
	# Two players may ask at once: the second hears the same guess and no time passes.
	if state.guesses.has(thing):
		return _reply(true, guess_line(state, thing))
	if _no_time("guess"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	state.guesses[thing] = guess_for(thing, hidden)
	_spend("guess")
	return _done(farm, guess_line(state, thing))


static func name_it(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard", "guesses"])
	if why == "" and answer not in NAMES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if state.named:
		return _reply(true, line("named"))
	if answer == "plus":
		return _wrong(farm, line("hint_plus") % [say(state.guesses.kettle - size_of("kettle")), say(state.guesses.can - size_of("can"))])
	if answer != RIGHT_NAME:
		return _wrong(farm, line("hint_" + answer))
	state.named = true
	return _done(farm, line("named"))


## Which guess the correction is for. Only his liters were checked.
static func use(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard", "guesses", "named"])
	if why == "" and answer not in USES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if not state.used:
		if answer != RIGHT_USE:
			return _wrong(farm, line("hint_" + answer))
		state.used = true
		return _done(farm, _used_line(state))
	return _reply(true, _used_line(state))


static func _used_line(state: Dictionary) -> String:
	return line("used") % SP811.number(fuel_guess() / factor(state.guesses), 0)


## Will it outlast the storm? Judged on the best number there is now. "This can't say" is the
## right answer until the can and the lower notch are both in; "probably fine" never is.
static func judge(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	# A partner's press of the same right answer may land just after the quest is done.
	if state.done >= 0 and answer == YES and who in farm.players_present() and not FarmCommands.guest:
		return _reply(true, line("settled"))
	var why: String = _guard(farm, who, ["heard", "guesses", "named", "used"])
	if why == "" and answer not in ANSWERS:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	var found: Dictionary = outlook(state)
	if answer != found.verdict:
		var low: String = SP811.number(found.low, 1)
		if found.verdict == YES:
			return _wrong(farm, line("hint_clear") % [low, storm("MAX")])
		if answer == NO:
			return _wrong(farm, line("hint_no") % [SP811.number(found.high, 1), storm("MIN")])
		return _wrong(farm, line("hint_" + answer) % [low, storm("MAX")])
	if answer != YES:
		if state.judged:
			return _reply(true, line("judged_again"))
		state.judged = true
		return _done(farm, line("judged") % [SP811.number(found.days, 0), storm("MIN"), storm("MAX")])
	state.done = GameClock.get_day_index()
	state.by = who
	return _done(farm, line("settled"))


static func measure(farm: Node, who: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard", "guesses", "named", "used", "judged"])
	if why != "":
		return _reply(false, why)
	if state.measured > 0.0:
		return _reply(true, line("measured_again") % [SP811.number(state.measured, 1), SP811.number(num("CAN_U"), 1)])
	if _no_time("measure"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	state.measured = snappedf(float(ensure_secret(farm).fuel), num("CAN_STEP"))
	_spend("measure")
	return _done(farm, measured_line(state))


static func notch(farm: Node, who: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard", "guesses", "named", "used", "judged"])
	if why != "":
		return _reply(false, why)
	if state.notch:
		return _reply(true, line("notched_again"))
	state.notch = true
	return _done(farm, line("notched"))


## The red lever: a rover brings him home. Nothing is lost, and hear() picks it up again.
static func lever(farm: Node, who: String) -> Dictionary:
	var state: Dictionary = farm.chet_state
	var why: String = _guard(farm, who, ["heard"])
	if state.lever and why == line("is_home"):
		return _reply(true, line("lever_again"))
	if why != "":
		return _reply(false, why)
	state.lever = true
	return _done(farm, line("lever"))


# --- Saves and sync -----------------------------------------------------------------

static func _num(value: Variant, low: float, high: float) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and float(value) >= low and float(value) <= high


## Why a saved or synced state can't be used, or "". Each step needs the one before it.
static func problem(raw: Variant) -> String:
	const BAD: String = "'chet_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size():
		return BAD
	for key: Variant in raw:
		if not key is String or key not in KEYS:
			return BAD
	for key: String in ["heard", "named", "used", "judged", "notch", "lever"]:
		if not raw[key] is bool:
			return BAD
	if not raw.guesses is Dictionary or not raw.measured is float or not raw.done is int or not raw.by is String:
		return BAD
	for thing: Variant in raw.guesses:
		if not thing is String or thing not in SIZES or not _num(raw.guesses[thing], size_of(thing), size_of(thing) * 2.0):
			return BAD
	var all_in: bool = raw.guesses.size() == SIZES.size()
	if all_in and not is_equal_approx(factor(raw.guesses), usual_factor()):
		return BAD
	if raw.measured != 0.0 and not _num(raw.measured, num("FUEL_MIN") - num("CAN_STEP"), num("FUEL_MAX") + num("CAN_STEP")):
		return BAD
	var steps: Array[bool] = [raw.heard, not raw.guesses.is_empty(), all_in, raw.named, raw.used, raw.judged, raw.measured > 0.0 or raw.notch]
	for i: int in range(1, steps.size()):
		if steps[i] and not steps[i - 1]:
			return BAD
	if raw.lever and not raw.heard:
		return BAD
	if raw.done == -1:
		return "" if raw.by == "" else BAD
	return "" if raw.measured > 0.0 and raw.notch and not raw.lever and raw.by != "" and raw.done >= 1 and raw.done <= DAY_MAX else BAD


static func secret_problem(raw: Variant) -> String:
	const BAD: String = "'chet_secret' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != 3 or not _num(raw.get("bias"), num("BIAS_MIN"), num("BIAS_MAX")) \
			or not _num(raw.get("fuel"), num("FUEL_MIN"), num("FUEL_MAX")) \
			or not raw.get("spread") is Dictionary or raw.spread.size() != SIZES.size():
		return BAD
	for thing: String in SIZES:
		if not _num(raw.spread.get(thing), -num("SCATTER"), num("SCATTER")):
			return BAD
	return "" if _fair(raw) else BAD
