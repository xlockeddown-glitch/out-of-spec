class_name ShortCase
extends RefCounted
## Short Measure (slice 407). BNH's buying meter reads 4 % low at the loads Bram sells on it, though
## its sticker is in date. Bram has always paid the player by the true kg, so this only pays Bram back.
## Shared state holds what was done; every reading is worked out from the table. There is no secret.
## Wording is in the table. Numbers there and here are [PLACEHOLDER].

const TABLE: StringName = &"short_measure"
const QUESTS: Array[String] = ["short_measure"]
const DEFAULTS: Dictionary = {
	"NEED_DRUMS": 2, "CHECK_KG": 50, "HALF_KG": 200, "FULL_KG": 400,
	"BNH_GAIN": 0.96, "BNH_STEP": 5, "BRAM_STEP": 1, "CAL_KG": 20, "BENCH_DAYS_QUIET": 1, "BENCH_DAYS_VANCE": 3,
}
const HOURS: Dictionary = { "weigh": 0.25, "wrong": 0.25 }
const LOADS: Array[String] = ["check", "half", "full"]
const SCALES: Array[String] = ["own", "bnh"]
const FAULTS: Array[String] = ["percent", "fixed", "step", "scale", "sticker"]
const ENDINGS: Array[String] = ["quiet", "vance"]
const KEYS: Array[String] = ["heard", "own", "bnh", "read", "fault", "ending", "bench_day"]
const DAY_MAX: int = 1000000
## Between the meter and Bram's own scale, on the side the view looks from.
const SPOT := Vector2(-6.2, 16.5)
const REACH_M: float = 2.6


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, HOURS[job])


static func clean() -> Dictionary:
	return { "heard": false, "own": [], "bnh": [], "read": false, "fault": false, "ending": "", "bench_day": -1 }


# --- The measurement ----------------------------------------------------------------

static func load_kg(load_id: String) -> float:
	return num(load_id.to_upper() + "_KG")


## What a scale shows for a true mass: Bram's to 1 kg, BNH's 4 % low and to 5 kg.
static func reads(scale: String, kg: float) -> float:
	if scale == "own":
		return snappedf(kg, num("BRAM_STEP"))
	return snappedf(kg * num("BNH_GAIN"), num("BNH_STEP"))


static func gap(load_id: String) -> float:
	return reads("own", load_kg(load_id)) - reads("bnh", load_kg(load_id))


## Expanded uncertainty (k = 2) of a gap between the two scales, from both display steps.
static func gap_u() -> float:
	return 2.0 * sqrt((pow(num("BNH_STEP"), 2.0) + pow(num("BRAM_STEP"), 2.0)) / 12.0)


## The error the 50 kg check would have to show, too small for the meter's step.
static func check_error() -> float:
	return load_kg("check") * (1.0 - num("BNH_GAIN"))


static func percent() -> float:
	return (1.0 - num("BNH_GAIN")) * 100.0


# --- Where the farm is --------------------------------------------------------------

## Drums Bram has bought. The first tank went to Roz's claim office, so it does not count.
static func drums_sold(farm: Node) -> int:
	var run: Dictionary = farm.marmalade_state
	if run.is_empty():
		return 0
	return int(run.get("round", 0)) - (0 if run.get("phase") == "rest" else 1)


## The loads that settle it: a half and a full drum on both scales, once Bram's own is checked.
static func has_loads(state: Dictionary) -> bool:
	return "check" in state.own and ["half", "full"].all(func(id: String) -> bool: return id in state.own and id in state.bnh)


static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.short_state
	if state.ending != "":
		return state.ending
	if state.fault:
		return "named"
	if has_loads(state):
		return "weighed"
	if "check" in state.own:
		return "scale"
	if state.heard:
		return "heard"
	return "ready" if drums_sold(farm) >= roundi(num("NEED_DRUMS")) else ""


static func bench_here(state: Dictionary, day: int) -> bool:
	return state.ending != "" and day >= state.bench_day


static func view(farm: Node) -> Dictionary:
	var out: Dictionary = farm.short_state.duplicate(true)
	out["stage"] = stage_of(farm)
	out["bench"] = bench_here(out, GameClock.get_day_index())
	return out


## Why this player can't use the meter from where they are, or "".
static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return line("too_far") if at.distance_to(SPOT) > REACH_M + slack else ""


# --- What the players do (host) -------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return BarrelCase.line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return BarrelCase.line("players_only")
	if stage_of(farm) == "":
		return line("not_ready")
	return reach_problem(farm, who)


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "view": view(farm) }


static func _done(farm: Node, said: String) -> Dictionary:
	farm.short_changed.emit()
	if QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()
	return _reply(farm, true, said)


static func _no_time(job: String) -> bool:
	return GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY)


static func _spend(job: String) -> void:
	GameClock.advance(hours_for(job) / GameClock.HOURS_PER_DAY)


static func hear(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(farm, false, why)
	if farm.short_state.heard:
		return _reply(farm, true, line("heard_again"))
	farm.short_state.heard = true
	return _done(farm, line("heard"))


static func weigh(farm: Node, who: String, scale: String, load_id: String) -> Dictionary:
	var state: Dictionary = farm.short_state
	var why: String = _guard(farm, who)
	if why == "" and (scale not in SCALES or load_id not in LOADS):
		why = line("no_load")
	if why == "" and not state.heard:
		why = line("ask_first")
	if why == "" and scale == "own" and load_id != "check" and "check" not in state.own:
		why = line("check_first")
	if why != "":
		return _reply(farm, false, why)
	# Both players may ask at once: the second gets the same reading and no time passes.
	if load_id in state[scale]:
		return _reply(farm, true, reading_line(state, scale, load_id))
	if _no_time("weigh"):
		return _reply(farm, false, farm.NO_TIME_TONIGHT)
	state[scale].append(load_id)
	_spend("weigh")
	return _done(farm, reading_line(state, scale, load_id))


## What a weighing says. The 50 kg check on BNH's meter says why it settles nothing.
static func reading_line(state: Dictionary, scale: String, load_id: String) -> String:
	var kg: String = SP811.number(reads(scale, load_kg(load_id)), 0)
	if load_id == "check":
		return line("own_check") % [SP811.number(load_kg("check"), 0), kg] if scale == "own" else check_line()
	var said: String = line("weighed_" + scale) % [line("load_" + load_id), kg]
	if load_id in state.own and load_id in state.bnh:
		said += " " + line("gap") % [SP811.number(gap(load_id), 0), SP811.number(gap_u(), 0)]
	return said


static func check_line() -> String:
	return line("inconclusive") % [SP811.number(load_kg("check"), 0), SP811.number(percent(), 0),
		SP811.number(check_error(), 0), SP811.number(num("BNH_STEP"), 0)]


static func read_print(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not farm.short_state.heard:
		why = line("ask_first")
	if why != "":
		return _reply(farm, false, why)
	var said: String = line("small_print") % SP811.number(num("CAL_KG"), 0)
	if farm.short_state.read:
		return _reply(farm, true, said)
	farm.short_state.read = true
	return _done(farm, said)


## Why the fault can't be named yet, or "". The 50 kg check alone never does it.
static func name_problem(state: Dictionary) -> String:
	if "check" not in state.own:
		return line("check_first")
	if not has_loads(state):
		var both: Array = ["half", "full"].filter(func(id: String) -> bool: return id in state.own and id in state.bnh)
		if both.is_empty() and "check" in state.bnh:
			return check_line()
		return line("need_loads" if both.is_empty() else "need_two")
	return "" if state.read else line("need_print")


static func name_fault(farm: Node, who: String, fault: String) -> Dictionary:
	var state: Dictionary = farm.short_state
	var why: String = _guard(farm, who)
	if why == "" and fault not in FAULTS:
		why = line("no_fault")
	if why == "" and state.fault:
		why = line("named_already")
	if why == "":
		why = name_problem(state)
	if why != "":
		return _reply(farm, false, why)
	if fault != "percent":
		if _no_time("wrong"):
			return _reply(farm, false, farm.NO_TIME_TONIGHT)
		_spend("wrong")
		return _reply(farm, false, hint(fault))
	state.fault = true
	return _done(farm, line("named") % [SP811.number(percent(), 0), SP811.number(num("CAL_KG"), 0), SP811.number(load_kg("full"), 0)])


static func hint(fault: String) -> String:
	match fault:
		"fixed":
			return line("hint_fixed") % [SP811.number(gap("half"), 0), SP811.number(gap("full"), 0)]
		"step":
			return line("hint_step") % [SP811.number(num("BNH_STEP"), 0), SP811.number(gap("full"), 0)]
		"scale":
			return line("hint_scale") % SP811.number(load_kg("check"), 0)
	return line("hint_sticker")


## Either way Bram is paid back by BNH and the players' credits do not move.
static func settle(farm: Node, who: String, way: String) -> Dictionary:
	var state: Dictionary = farm.short_state
	var why: String = _guard(farm, who)
	if why == "" and way not in ENDINGS:
		why = line("no_way")
	if why == "" and state.ending != "":
		why = line("settled_already")
	if why == "" and not state.fault:
		why = line("name_first")
	if why != "":
		return _reply(farm, false, why)
	state.ending = way
	state.bench_day = GameClock.get_day_index() + maxi(1, roundi(num("BENCH_DAYS_" + way.to_upper())))
	return _done(farm, line("done_" + way))


# --- Saves and sync -----------------------------------------------------------------

static func _loads_problem(raw: Variant, checked_first: bool) -> bool:
	if not raw is Array or raw.size() > LOADS.size():
		return true
	for i: int in raw.size():
		if not raw[i] is String or raw[i] not in LOADS or raw.find(raw[i]) != i:
			return true
	return checked_first and not raw.is_empty() and raw[0] != "check"


## Why a saved or synced state can't be used, or "".
static func problem(raw: Variant) -> String:
	const BAD: String = "'short_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size():
		return BAD
	for key: Variant in raw:
		if not key is String or key not in KEYS:
			return BAD
	for key: String in ["heard", "read", "fault"]:
		if not raw[key] is bool:
			return BAD
	if _loads_problem(raw.own, true) or _loads_problem(raw.bnh, false):
		return BAD
	if not raw.ending is String or raw.ending not in ["", "quiet", "vance"] or not raw.bench_day is int:
		return BAD
	if not raw.heard and (raw.read or not raw.own.is_empty() or not raw.bnh.is_empty()):
		return BAD
	if raw.fault and not (raw.read and has_loads(raw)):
		return BAD
	if raw.ending == "":
		return "" if raw.bench_day == -1 else BAD
	return "" if raw.fault and raw.bench_day >= 0 and raw.bench_day <= DAY_MAX else BAD
