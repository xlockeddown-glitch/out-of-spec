class_name LoudCase
extends RefCounted
## Loudest in the System (slice 431): a Claim Duel with BIG LOUD, a walking billboard on Hullabaloo.
## One shared stage in hullabaloo_state["loud"]; any player does any step and the host keeps it.
## Every answer is worked out here from data/loudest.json.

const TABLE: StringName = &"loudest"
const QUEST_ID: String = "loudest_in_the_system"
## The part of hullabaloo_state this quest keeps. Absent until Otto lends the meter.
const KEY: String = "loud"
const STAGES: Array[String] = ["", "lent", "checked", "measured", "powered", "verdict", "shrunk"]
## The steps that knock a boast panel off BIG LOUD, one each.
const PANEL_STAGES: Array[String] = ["checked", "measured", "powered", "verdict"]


static func stage(state: Dictionary) -> String:
	var part: Variant = state.get(KEY)
	return str((part as Dictionary).get("stage", "")) if part is Dictionary else ""


static func reached(now: String, at: String) -> bool:
	return STAGES.find(now) >= STAGES.find(at)


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


## BIG LOUD stays at its stand from the lending until it has seen the numbers.
static func standing(now: String) -> bool:
	return reached(now, "lent") and not reached(now, "shrunk")


static func panel_fallen(now: String, panel: String) -> bool:
	return reached(now, panel)


static func line(key: String) -> String:
	var words: String = str(DataManager.get_value(TABLE, "lines/" + key, ""))
	match key:
		"panel_measured":
			return words % [SP811.number(num("claim_db"), 0), SP811.number(num("claim_m"), 0)]
		"otto_lent":
			return words % SP811.number(num("claim_m"), 0)
	return words


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


## What one of the town's people adds to their talk while the duel is on, or "".
static func talk_line(state: Dictionary, npc_id: String) -> String:
	var now: String = stage(state)
	if reached(now, "shrunk"):
		return ""
	match npc_id:
		Hullabaloo.BUNTING:
			return line("bunting")
		Hullabaloo.FIZZ:
			return line("fizz")
		Hullabaloo.OTTO:
			return line("otto_measured") if reached(now, "measured") else ""
	return ""


# --- The measurement ----------------------------------------------------------------

## What is added to every reading of Otto's meter.
static func correction() -> float:
	return num("calibrator_db") - num("meter_on_calibrator_db")


## The real level at the near mark.
static func real_near() -> float:
	return num("measured_db") + correction()


## How many dB lower the level is at `meters` than at the near mark.
static func drop_db(meters: float) -> float:
	return num("distance_factor_db") * log(meters / num("claim_m")) / log(10.0)


static func real_far() -> float:
	return real_near() - drop_db(num("crowd_m"))


## What Otto's meter shows at the crowd's line, its own error and all.
static func meter_far() -> float:
	return real_far() - correction()


## How many times the sound power the claim is.
static func times() -> int:
	return roundi(pow(10.0, (num("claim_db") - real_near()) / num("power_step_db")))


static func picks() -> Array[int]:
	var out: Array[int] = []
	for pick: Variant in DataManager.get_value(TABLE, "power_picks", []):
		out.append(int(pick))
	return out


# --- The steps (host) ---------------------------------------------------------------

static func _set_stage(farm: Node, next: String) -> void:
	farm.hullabaloo_state[KEY] = { "stage": next }
	farm.hullabaloo_changed.emit()
	if QuestEngine.update(farm, farm.players_present(), true, {}, [QUEST_ID] as Array[String]):
		farm.quests_changed.emit()


## "" or why `who` cannot do the step that starts at stage `from`.
static func _refusal(farm: Node, from: String, who: String) -> String:
	var why: String = HullabalooCase._guard(farm, who)
	if why != "":
		return why
	if who not in farm.players_present() or not open(farm) or not QuestEngine.is_done(farm, "four_decimals"):
		return line("not_open")
	var now: String = stage(farm.hullabaloo_state)
	if now != from:
		return line("already") if reached(now, from) else line("not_ready")
	# The moon walkers already report their feet. Allow a little travel between packets.
	if from in ["checked", "powered"]:
		var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
		var mark := HullabalooTown.spot(BigLoud.near_mark() if from == "checked" else BigLoud.far_mark())
		if pose.is_empty() or Vector2(pose[0], pose[2]).distance_to(Vector2(mark.x, mark.z)) > BigLoud.MARK_M + 0.5:
			return line("stand_on_mark")
	return ""


static func _refused(reason: String) -> Dictionary:
	return { "ok": false, "refused": true, "reason": reason }


## Otto lends the meter and the calibrator, and BIG LOUD stands still.
static func lend(farm: Node, who: String) -> String:
	var why: String = _refusal(farm, "", who)
	if why != "":
		return why
	_set_stage(farm, "lent")
	return ""


## Show BIG LOUD the numbers. It paints itself a truer line.
static func show_numbers(farm: Node, who: String) -> String:
	var why: String = _refusal(farm, "verdict", who)
	if why != "":
		return why
	_set_stage(farm, "shrunk")
	return ""


## The host-side checks every answer passes before it is judged: "" or the refusal, asked before
## the answer is looked at so a full evening gives nothing away.
static func _answer_refusal(farm: Node, from: String, answer: float, who: String) -> String:
	var why: String = _refusal(farm, from, who)
	if why != "":
		return why
	if not is_finite(answer):
		return CurioCase.line("not_a_number")
	if GameClock.waits_within(num("wrong_minutes") / 1440.0):
		return farm.NO_TIME_TONIGHT
	return ""


static func _right(farm: Node, next: String, key: String) -> Dictionary:
	_set_stage(farm, next)
	return { "ok": true, "right": true, "text": line(key) }


static func _wrong(mistake: String, hint: String) -> Dictionary:
	GameClock.advance(num("wrong_minutes") / 1440.0)
	return { "ok": true, "right": false, "mistake": mistake, "hint": hint, "text": line("wrong") + " " + hint }


static func _near(answer: float, value: float, tolerance: String) -> bool:
	# The hair over is for the sum of two decimals, which is not exact in binary.
	return absf(answer - value) <= num(tolerance) + 1.0e-9


static func _db(value: float) -> String:
	return SP811.number(value, 1)


static func correct(farm: Node, answer: float, who: String) -> Dictionary:
	var why: String = _answer_refusal(farm, "lent", answer, who)
	if why != "":
		return _refused(why)
	if _near(answer, correction(), "correction_tolerance_db"):
		return _right(farm, "checked", "right_correct")
	var shows: float = num("meter_on_calibrator_db")
	if _near(answer, -correction(), "correction_tolerance_db"):
		return _wrong("sign", line("hint_correct_sign") % [_db(answer), _db(answer), _db(shows + answer)])
	return _wrong("other", line("hint_correct") % [_db(answer), _db(shows), _db(shows + answer), _db(num("calibrator_db"))])


static func level(farm: Node, answer: float, who: String) -> Dictionary:
	var why: String = _answer_refusal(farm, "checked", answer, who)
	if why != "":
		return _refused(why)
	if _near(answer, real_near(), "level_tolerance_db"):
		return _right(farm, "measured", "right_level")
	if _near(answer, num("measured_db"), "level_tolerance_db"):
		return _wrong("uncorrected", line("hint_level_raw") % _db(answer))
	if _near(answer, num("measured_db") - correction(), "level_tolerance_db"):
		return _wrong("wrong_way", line("hint_level_wrong_way") % _db(answer))
	return _wrong("other", line("hint_level") % [_db(answer), _db(num("measured_db")), _db(correction())])


static func power(farm: Node, pick: int, who: String) -> Dictionary:
	var why: String = _answer_refusal(farm, "measured", float(pick), who)
	if why == "" and not pick in picks():
		why = line("not_ready")
	if why != "":
		return _refused(why)
	if pick == times():
		return _right(farm, "powered", "right_power")
	return _wrong("power", line("hint_power") % [SP811.number(pick, 0),
		SP811.number(num("power_step_db") * log(float(pick)) / log(10.0), 0),
		SP811.number(num("claim_db") - real_near(), 0), SP811.number(num("power_step_db"), 0)])


static func crowd(farm: Node, answer: float, who: String) -> Dictionary:
	var why: String = _answer_refusal(farm, "powered", answer, who)
	if why != "":
		return _refused(why)
	if _near(answer, real_far(), "level_tolerance_db"):
		return _right(farm, "verdict", "right_crowd")
	var away: String = SP811.number(num("crowd_m"), 0)
	if _near(answer, real_near() / (num("crowd_m") / num("claim_m")), "level_tolerance_db"):
		return _wrong("divided", line("hint_crowd_divided") % _db(answer))
	if _near(answer, real_near() - drop_db(2.0 * num("claim_m")), "level_tolerance_db"):
		return _wrong("one_doubling", line("hint_crowd_once") % [_db(answer), SP811.number(2.0 * num("claim_m"), 0), away])
	if _near(answer, meter_far(), "level_tolerance_db"):
		return _wrong("meter_error", line("hint_crowd_raw") % [_db(answer), _db(-correction())])
	return _wrong("other", line("hint_crowd") % [_db(answer), _db(real_near() - answer), _db(real_near()),
		SP811.number(num("claim_m"), 0), away])


# --- Asking the host ----------------------------------------------------------------

static func ask_lend() -> Variant:
	return await FarmCommands.request(&"loud_lend", [])


static func ask_correct(answer: float) -> Variant:
	return await FarmCommands.request(&"loud_correct", [answer])


static func ask_level(answer: float) -> Variant:
	return await FarmCommands.request(&"loud_level", [answer])


static func ask_power(pick: int) -> Variant:
	return await FarmCommands.request(&"loud_power", [pick])


static func ask_crowd(answer: float) -> Variant:
	return await FarmCommands.request(&"loud_crowd", [answer])


static func ask_show() -> Variant:
	return await FarmCommands.request(&"loud_show", [])


# --- Saves ----------------------------------------------------------------------------

## Why a saved "loud" part cannot be loaded, or "". The one stage says which steps are done, so
## they cannot be saved out of order.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary or raw.size() != 1 or not raw.get("stage") is String:
		return "has the wrong keys or types in 'loud'."
	if (raw["stage"] as String).length() > 16 or STAGES.find(raw["stage"]) < 1:
		return "has an unknown stage in 'loud'."
	return ""


## The saved quest log and the stage must describe the same prefix, including the reward.
static func steps_problem(state: Dictionary, quests: Dictionary) -> String:
	var now: String = stage(state)
	var entry: Dictionary = quests.get(QUEST_ID, {})
	if now == "" and entry.is_empty():
		return ""
	if entry.is_empty() or int(quests.get("four_decimals", {}).get("done", -1)) < 0 \
			or entry["steps_done"] != STAGES.slice(1, STAGES.find(now) + 1) \
			or (int(entry["done"]) >= 0) != (now == "shrunk"):
		return "'hullabaloo_state' has the duel steps out of order."
	return ""
