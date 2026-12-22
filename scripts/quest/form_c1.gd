class_name FormC1
extends RefCounted
## Form C-1 (slice 448): the farm's fourth robot is Sora-7, and it asks to be examined. The players
## sponsor its credential or keep the lock. The exam is a proficiency test: a player and Sora-7
## measure the same sealed capsule, and En (EnScore) says whether they agree.
##
## farm.credential_state is saved and synced. farm.credential_secret is saved and never synced: the
## capsule's true value, and how far off each hand will be. Words and numbers are data/form_c1.json.

const TABLE: StringName = &"form_c1"
const POSTED: String = "posted"
const LOCKED: String = "locked"
const EXAM: String = "exam"
const SPONSORED: String = "sponsored"
const SUSPENDED: String = "suspended"
## "" is Sora-7 at work, before its form hangs.
const STAGES: Array[String] = ["", POSTED, LOCKED, EXAM, SPONSORED, SUSPENDED]
const ANSWERABLE: Array[String] = [POSTED, LOCKED]
## Why a credential is suspended.
const WHYS: Array[String] = ["", "overdue", "round", "returned"]
const TELLS: Array[String] = ["standard", "guard_band", "unsteady"]
## The uncertainties a player can state, smallest first.
const CHOICES: Array[String] = ["small", "whole", "wide", "guess"]
const ROBOT_NUMBER: int = 4
const DAY_MAX: int = 1000000000
const DEFAULTS: Dictionary = {
	"WORK_DAYS": 3, "NOMINAL": 40, "SPREAD": 1.5, "RES": 0.1, "U_HAND": 0.6, "U_SORA": 0.05, "U_REF": 0.1,
	"HAND_LOW": 0.9, "HAND_HIGH": 1.35, "TOLERANCE": 4, "STANDARD_SHARE": 0.4, "U_LIMIT": 3, "U_GUESS": 6,
	"HOURS": 0.5, "RETAKE_DAYS": 2, "ROUND_DAYS": 28, "LOOK_EVERY": 10, "LOW_SCORE": 40, "LOOK_XP": 15,
}
const RESULT_NUMBERS: Array[String] = ["you", "u_you", "sora", "u_sora", "ref", "u_ref"]
const SECRET_KEYS: Array[String] = ["value", "hand", "sora"]


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## The state on the day Sora-7 is known. `worked` counts mornings with a job card.
## `arrive_day` is the capsule's day, `round_day` the next round's, both -1 for none.
## `reading` is {} or { by, x, u_hand }; `result` {} or RESULT_NUMBERS, by, day and u_choice.
## `concern` is {} or { unit, tell }; `last_round` is -1 or its En.
static func begin(robot_id: String) -> Dictionary:
	return {
		"robot": robot_id, "stage": "", "worked": 0, "signed": [], "arrive_day": -1, "reading": {}, "result": {},
		"round_day": -1, "last_round": -1.0, "suspended_day": -1, "why": "", "bench": 0, "concern": {}, "concern_day": -1, "looks": 0,
		"look_paid": {},  # unit: its last calibration day when a look at it paid lab XP
	}


static func stage_of(farm: Node) -> String:
	return str(farm.credential_state.get("stage", ""))


## Sora-7's robot id, or "" while there is none.
static func robot_of(farm: Node) -> String:
	return str(farm.credential_state.get("robot", ""))


## Whether this robot signs all its calibrations under its own credential now.
static func signs_alone(farm: Node, robot_id: String) -> bool:
	return robot_id != "" and stage_of(farm) == SPONSORED and robot_of(farm) == robot_id and not farm.is_interlock_overridden(robot_id)


# --- What time does -----------------------------------------------------------

## The player's fourth robot, once it is released. An old save's too.
static func fourth(farm: Node) -> String:
	var ids: Array = farm.robots.keys()
	if ids.size() < ROBOT_NUMBER or farm.robots[ids[ROBOT_NUMBER - 1]]["state"] != "released":
		return ""
	return str(ids[ROBOT_NUMBER - 1])


## Host, each morning, after the robots are built. Returns what the phone says.
static func dawn(farm: Node, day: int) -> Array[String]:
	var said: Array[String] = []
	if FarmCommands.guest:
		return said
	if farm.credential_state.is_empty():
		var id: String = fourth(farm)
		if id == "":
			return said
		farm.credential_state = begin(id)
		farm.robots[id]["name"] = line("name") % id
		farm.robots_changed.emit()
		farm.credential_changed.emit()
		return [line("hello")] as Array[String]
	var state: Dictionary = farm.credential_state
	match state["stage"]:
		"":
			if not farm.robot_cards(state["robot"]).is_empty() and not farm.is_robot_holding(state["robot"]):
				state["worked"] += 1
				if state["worked"] >= int(num("WORK_DAYS")):
					_move(farm, POSTED)  # Its quest's offer is the one phone line.
		EXAM:
			if farm.credential_secret.is_empty() and day >= int(state["arrive_day"]):
				_draw_capsule(farm)
				said.append(line("capsule") % SP811.number(num("NOMINAL"), 0))
				farm.credential_changed.emit()
		SPONSORED:
			if _is_wonky(farm):
				said.append(line("returned"))
				_suspend(farm, "returned", day)
			elif day >= int(state["round_day"]):
				said.append(_round(farm, day))
			if state["stage"] == SUSPENDED:
				said.append(line("fallback"))
	return said


## Host, whenever time has passed: a player who leaves without signing holds nothing up.
static func tick(farm: Node) -> void:
	if not FarmCommands.guest and stage_of(farm) in ANSWERABLE and _all_signed(farm):
		_file(farm)


static func _move(farm: Node, stage: String) -> void:
	farm.credential_state["stage"] = stage
	farm.credential_changed.emit()
	farm.robots_changed.emit()
	farm.transfer_quests()


# --- The form -----------------------------------------------------------------

static func _no(text: String) -> Dictionary:
	return { "ok": false, "line": text }


static func _yes(text: String) -> Dictionary:
	return { "ok": true, "line": text }


## {} or the refusal of a job that belongs to these stages.
static func _guard(farm: Node, who: String, stages: Array[String]) -> Dictionary:
	if FarmCommands.guest:
		return _no(line("not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return _no(line("players_only"))
	if stage_of(farm) not in stages:
		return _no(line("moved_on"))
	return {}


## Who is here and hasn't signed.
static func unsigned(farm: Node) -> Array[String]:
	var signed: Array = farm.credential_state.get("signed", [])
	return farm.players_present().filter(func(id: String) -> bool: return id not in signed)


static func _all_signed(farm: Node) -> bool:
	return not (farm.credential_state["signed"] as Array).is_empty() and unsigned(farm).is_empty()


static func sponsor(farm: Node, who: String) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, ANSWERABLE)
	if not refused.is_empty():
		return refused
	var signed: Array = farm.credential_state["signed"]
	if who not in signed:
		signed.append(who)
	if _all_signed(farm):
		_file(farm)
		return _yes(line("sent_short") % SP811.integer(farm.credential_state["arrive_day"]))
	farm.credential_changed.emit()
	return _yes(line("signed_by_you"))


static func _file(farm: Node) -> void:
	_send_capsule(farm, 1)
	farm.credential_state["result"] = {}
	farm.post_phone(line("sent") % SP811.integer(farm.credential_state["arrive_day"]))
	_move(farm, EXAM)


## The lock stays on, and any signature so far is taken off the form.
static func keep_lock(farm: Node, who: String) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, ANSWERABLE)
	if not refused.is_empty():
		return refused
	farm.credential_state["signed"] = []
	if stage_of(farm) == LOCKED:
		farm.credential_changed.emit()
	else:
		farm.post_phone(line("locked"))
		_move(farm, LOCKED)
	return _yes(line("kept"))


# --- The proficiency test -----------------------------------------------------

static func _send_capsule(farm: Node, days: int) -> void:
	farm.credential_state["arrive_day"] = GameClock.get_day_index() + days
	farm.credential_state["reading"] = {}
	farm.credential_secret = {}


static func _draw_capsule(farm: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var side: float = 1.0 if rng.randf() < 0.5 else -1.0
	farm.credential_secret = {
		"value": num("NOMINAL") + rng.randf_range(-1.0, 1.0) * num("SPREAD"),
		"hand": side * rng.randf_range(num("HAND_LOW"), num("HAND_HIGH")),
		"sora": rng.randf_range(-1.0, 1.0),
	}


static func has_capsule(farm: Node) -> bool:
	return stage_of(farm) == EXAM and GameClock.get_day_index() >= int(farm.credential_state["arrive_day"])


## The torque standard both of them read against.
static func _standard(farm: Node) -> DriftingSensor:
	return farm.get_sensor("torque_standard")


static func u_standard(farm: Node) -> float:
	var standard: DriftingSensor = _standard(farm)
	var from_spec: float = CalUncertainty.spec_to_standard(standard.mpe, standard.spec_confidence_pct) * num("STANDARD_SHARE")
	var from_certificate: float = standard.certificate_uncertainty / standard.certificate_k * num("STANDARD_SHARE")
	return sqrt(from_spec * from_spec + from_certificate * from_certificate)


static func u_display() -> float:
	return CalUncertainty.resolution_to_standard(num("RES"))


## Expanded (k = 2) and rounded up to 0.01 N·m, so nobody claims more than they know.
static func _expanded(parts: Array[float]) -> float:
	var sum: float = 0.0
	for part: float in parts:
		sum += part * part
	return ceilf(CalUncertainty.coverage_factor() * sqrt(sum) * 100.0 - 1e-6) / 100.0


## What the player's choice comes to, in N·m.
static func stated_u(farm: Node, choice: String) -> float:
	var hand: float = float(farm.credential_state["reading"].get("u_hand", num("U_HAND")))
	match choice:
		"small":
			return _expanded([u_display()])
		"whole":
			return _expanded([u_standard(farm), hand, u_display()])
		"wide":
			return 2.0 * _expanded([u_standard(farm), hand, u_display()])
		"guess":
			return num("U_GUESS")
	return 0.0


## Sora-7's own uncertainty. It takes itself to be in tolerance, as any robot does.
static func sora_u(farm: Node) -> float:
	var own: float = CalUncertainty.spec_to_standard(num("TOLERANCE") * farm.robot_fraction_of_mpe(), 0.0)
	return _expanded([u_standard(farm), num("U_SORA"), own, u_display()])


static func _standard_error(farm: Node) -> float:
	return _standard(farm).error * num("STANDARD_SHARE")


## What Sora-7 reads: its worn hand counts, whatever it believes.
static func _sora_reads(farm: Node, value: float, noise: float) -> float:
	return snappedf(value + _standard_error(farm) + farm._robot_cal_error(robot_of(farm), num("TOLERANCE")) + noise * num("U_SORA"), 0.01)


## One player measures the capsule. `score` is the bench game's, or SKIPPED.
static func measure(farm: Node, who: String, score: int) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, [EXAM])
	if not refused.is_empty():
		return refused
	var state: Dictionary = farm.credential_state
	if not has_capsule(farm):
		return _no(line("not_yet") % SP811.integer(state["arrive_day"]))
	if not (state["reading"] as Dictionary).is_empty():
		return _no(line("read_already"))
	var fault: String = farm.standard_problem("torque_standard")
	if fault != "":
		return _no(line("standard_out") % [farm.instrument_name("torque_standard", true), fault])
	var days: float = num("HOURS") / GameClock.HOURS_PER_DAY
	if GameClock.waits_within(days):
		return _no(farm.NO_TIME_TONIGHT)
	if farm.credential_secret.is_empty():
		_draw_capsule(farm)
	var u_hand: float = num("U_HAND") * MinigameScore.operator_factor(clampi(score, MinigameScore.SKIPPED, MinigameScore.MAX_SCORE))
	var secret: Dictionary = farm.credential_secret
	state["reading"] = {
		"by": who, "u_hand": u_hand, "x": snappedf(secret["value"] + _standard_error(farm) + secret["hand"] * u_hand, 0.01),
	}
	farm.credential_changed.emit()
	GameClock.advance(days)
	return _yes(line("read") % SP811.number(state["reading"]["x"], 2))


## The player states U, Sora-7's result goes in with it, and OIRM answers.
static func submit(farm: Node, who: String, choice: String) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, [EXAM])
	if not refused.is_empty():
		return refused
	var state: Dictionary = farm.credential_state
	if choice not in CHOICES:
		return _no(line("no_choice"))
	if (state["reading"] as Dictionary).is_empty() or farm.credential_secret.is_empty():
		state["reading"] = {}
		farm.credential_changed.emit()
		return _no(line("read_first"))
	var u1: float = stated_u(farm, choice)
	if u1 > num("U_LIMIT"):
		return _no(line("too_wide") % [SP811.number(u1, 1), SP811.number(num("U_LIMIT"), 1)])
	var secret: Dictionary = farm.credential_secret
	var day: int = GameClock.get_day_index()
	var result: Dictionary = {
		"you": state["reading"]["x"], "u_you": u1, "sora": _sora_reads(farm, secret["value"], secret["sora"]), "u_sora": sora_u(farm),
		"ref": snappedf(secret["value"], 0.01), "u_ref": num("U_REF"), "by": state["reading"]["by"], "day": day, "u_choice": choice,
	}
	state["result"] = result
	var en: float = en_of(result)
	if EnScore.passes(en):
		farm.credential_secret = {}
		state["reading"] = {}
		state["arrive_day"] = -1
		state["round_day"] = day + int(num("ROUND_DAYS"))
		state["why"] = ""
		state["suspended_day"] = -1
		_drop_proposal(farm)
		farm.post_phone(line("passed_phone") % EnScore.text(en))
		_move(farm, SPONSORED)
		return _yes(line("passed") % EnScore.text(en))
	_send_capsule(farm, int(num("RETAKE_DAYS")))
	farm.post_phone(line("failed_phone") % [EnScore.text(en), SP811.integer(state["arrive_day"])])
	farm.credential_changed.emit()
	return _yes(line("failed") % [EnScore.text(en), SP811.integer(state["arrive_day"])])


static func en_of(result: Dictionary) -> float:
	return EnScore.score(result["you"], result["u_you"], result["sora"], result["u_sora"])


## What OIRM says of each result against its own value, as the words' key.
static func note_of(result: Dictionary) -> String:
	var you: bool = EnScore.passes(EnScore.score(result["you"], result["u_you"], result["ref"], result["u_ref"]))
	var sora: bool = EnScore.passes(EnScore.score(result["sora"], result["u_sora"], result["ref"], result["u_ref"]))
	return "note_good" if you and sora else "note_sora" if you else "note_you" if sora else "note_both"


## A proposal it still had out is handed back: its card comes round again, and Sora-7 signs it.
static func _drop_proposal(farm: Node) -> void:
	var id: String = robot_of(farm)
	var open: Dictionary = farm.robot_proposals.get(id, {})
	if open.is_empty():
		return
	var why: String = JigProposal.withdrawn_by(farm, open)
	farm.robot_proposals.erase(id)
	JigProposal._give_back(farm, id, open, why)


# --- Under its own credential -------------------------------------------------

## Asked as a CALIBRATE card of this robot starts: does it sign this one itself? OIRM suspends it
## here if it came to work with its own instruments overdue.
static func signs_own(farm: Node, robot_id: String) -> bool:
	if stage_of(farm) != SPONSORED or robot_of(farm) != robot_id:
		return false
	for model: String in ReviewPlan.OWN_MODELS:
		var sensor: DriftingSensor = farm.get_sensor("%s@%s" % [model, robot_id])
		if sensor != null and sensor.is_overdue(GameClock.get_day_index()):
			farm.post_phone(line("overdue") % sensor.short_name.trim_prefix(robot_id + " "))
			_suspend(farm, "overdue", GameClock.get_day_index())
			farm.post_phone(line("fallback"))
			return false
	return signs_alone(farm, robot_id)


static func _suspend(farm: Node, why: String, day: int) -> void:
	var state: Dictionary = farm.credential_state
	state.merge({ "why": why, "suspended_day": day, "round_day": -1, "signed": [], "concern": {} }, true)
	# A card that signed by itself falls back to the review plan. One that asks first still asks.
	for card: Dictionary in farm.robot_cards(state["robot"]):
		if card["job"] == farm.JOB_CALIBRATE and ReviewPlan.how_of(card) == ReviewPlan.HOW_ALONE:
			card["plan"] = true
	_move(farm, SUSPENDED)


static func _is_wonky(farm: Node) -> bool:
	return farm.exposure_tier >= int(RecoveryChain.num("offer_tier", 2.0))


## A proficiency round: Sora-7 alone against OIRM's own value.
static func _round(farm: Node, day: int) -> String:
	var state: Dictionary = farm.credential_state
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var value: float = num("NOMINAL") + rng.randf_range(-1.0, 1.0) * num("SPREAD")
	var en: float = EnScore.score(_sora_reads(farm, value, rng.randf_range(-1.0, 1.0)), sora_u(farm), value, num("U_REF"))
	state["last_round"] = en
	if EnScore.passes(en):
		state["round_day"] = day + int(num("ROUND_DAYS"))
		farm.credential_changed.emit()
		return line("round_good") % EnScore.text(en)
	_suspend(farm, "round", day)
	return line("round_bad") % EnScore.text(en)


## Why a suspended Sora-7 can't be tested again yet, or "".
static func back_problem(farm: Node) -> String:
	var state: Dictionary = farm.credential_state
	var since: int = int(state["suspended_day"])
	if _is_wonky(farm):
		return line("back_wonky")
	if (farm.recal_state.get("stamps", []) as Array).any(func(day: int) -> bool: return day >= since):
		return ""
	for model: String in ReviewPlan.OWN_MODELS:
		var id: String = "%s@%s" % [model, state["robot"]]
		var done: int = int(farm.last_cal_records.get(id, {}).get("day", -1))
		if farm.robot_sensor_problem(id) != "" or (state["why"] != "returned" and done < since):
			return line("back_calibrate") % farm.get_sensor(id).short_name.trim_prefix(state["robot"] + " ")
	return ""


static func retake(farm: Node, who: String) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, [SUSPENDED])
	if not refused.is_empty():
		return refused
	var problem: String = back_problem(farm)
	if problem != "":
		return _no(problem)
	farm.credential_state["result"] = {}
	_send_capsule(farm, 1)
	_move(farm, EXAM)
	return _yes(line("retake") % SP811.integer(farm.credential_state["arrive_day"]))


# --- What it says about the others' work --------------------------------------

## The true causes for a concern in a player's own calibration, by JigProposal's names.
static func tells_of(farm: Node, record: Dictionary, score: int) -> Array[String]:
	var found: Array[String] = []
	if str(record.get("standard_problem", "")) != "":
		found.append("standard")
	if record.get("result", "") == CalUncertainty.INDETERMINATE:
		found.append("guard_band")
	# Hold the Reading scores the share of its time that the reading was held inside the bracket.
	if score >= 0 and score < int(num("LOW_SCORE")) and MinigameScore.game_for(farm, record["instrument_id"]) == MinigameScore.HOLD_THE_READING:
		found.append("unsteady")
	return found


## calibrate() has a record. `score` is the bench game's, or SKIPPED.
static func calibrated(farm: Node, record: Dictionary, robot_id: String, score: int) -> void:
	if signs_alone(farm, robot_id):
		record["cal_initials"] = line("signs_as")
	if FarmCommands.guest or stage_of(farm) != SPONSORED:
		return
	var state: Dictionary = farm.credential_state
	var unit: String = record["instrument_id"]
	var open: Dictionary = state["concern"]
	var answered: bool = open.get("unit", "") == unit
	if answered:
		state["concern"] = {}
	if answered and robot_id == "":
		farm.post_phone(line("concern_done") % farm.instrument_name(unit, true))
	var who: String = record["performed_by"]
	# It never looks at a calibration of itself.
	if robot_id == "" and who != farm.MANAGER_ID and farm.robot_of(unit) != state["robot"]:
		state["bench"] += 1
		var found: Array[String] = tells_of(farm, record, score)
		var today: int = GameClock.get_day_index()
		if int(state["bench"]) % int(num("LOOK_EVERY")) == 0 and not found.is_empty() \
				and (state["concern"] as Dictionary).is_empty() and int(state["concern_day"]) != today:
			state["concern"] = { "unit": unit, "tell": found[0] }
			state["concern_day"] = today
			farm.post_phone(line("concern_" + found[0]) % farm.instrument_name(unit, true))
		answered = true
	if answered:
		farm.credential_changed.emit()


static func keep_concern(farm: Node, who: String) -> Dictionary:
	var refused: Dictionary = _guard(farm, who, [SPONSORED])
	if not refused.is_empty():
		return refused
	if (farm.credential_state["concern"] as Dictionary).is_empty():
		return _no(line("moved_on"))
	farm.credential_state["concern"] = {}
	farm.credential_changed.emit()
	return _yes(line("concern_kept"))


# --- Under the lock -----------------------------------------------------------

## A proposal of a supervised Sora-7 was signed: the unit's record names who, and as what.
static func supervised(farm: Node, robot_id: String, record: Dictionary, who: String) -> void:
	if stage_of(farm) != LOCKED or robot_of(farm) != robot_id:
		return
	record["cal_initials"] = "%s, %s" % [Cosmetics.player_initials(farm, who), line("title")]


## Who put a name to a robot's calibration, in the words of `key`, or "" when nobody did.
static func signed_text(farm: Node, record: Dictionary, key: String) -> String:
	var who: String = str(record.get("cal_initials", ""))
	return "" if who == "" or not farm.robots.has(record.get("performed_by", "")) else line(key) % who


## The review plan counted a look at one of its samples. `pays` as for a calibration: not before
## half the unit's interval has run, and once per unit until it is next calibrated. `since` is the unit's
## last calibration day as the look began.
static func looked(farm: Node, robot_id: String, unit_id: String, since: int, pays: bool) -> void:
	if stage_of(farm) != LOCKED or robot_of(farm) != robot_id:
		return
	farm.credential_state["looks"] += 1
	if pays:
		farm.credential_state.get_or_add("look_paid", {})[unit_id] = since
		farm.give_lab_xp(int(num("LOOK_XP")))
	farm.credential_changed.emit()


## Whether no look at this unit has paid since its last calibration.
static func look_unpaid(farm: Node, unit: DriftingSensor) -> bool:
	return int(farm.credential_state.get("look_paid", {}).get(unit.instrument_id, -2)) != unit.last_cal_day


## One line under its name on the robots panel, or "" for any other robot.
static func panel_line(farm: Node, robot_id: String) -> String:
	if robot_id == "" or robot_of(farm) != robot_id:
		return ""
	match stage_of(farm):
		SPONSORED:
			return line("robot_sponsored")
		LOCKED:
			return line("robot_locked") % line("title")
		POSTED:
			return line("robot_waiting")
		EXAM:
			return line("robot_exam")
		SUSPENDED:
			return line("robot_suspended")
	return line("robot_plain")


# --- Saves --------------------------------------------------------------------

static func _day_ok(value: Variant) -> bool:
	return value is int and value >= -1 and value <= DAY_MAX


static func _count_ok(value: Variant) -> bool:
	return value is int and value >= 0 and value <= DAY_MAX


static func _name_ok(value: Variant) -> bool:
	return value is String and value != "" and value.length() <= CoopSession.MAX_TEXT


static func _number_ok(value: Variant) -> bool:
	return value is float and is_finite(value) and absf(value) <= 1000.0


static func _has_just(value: Variant, keys: Array) -> bool:
	return value is Dictionary and value.size() == keys.size() and value.has_all(keys)


## "" or why a saved credential_state can't be. `robots` is the save's.
## Tuning a [PLACEHOLDER] must not turn a save away.
static func problem(raw: Variant, robots: Variant = null) -> String:
	if not raw is Dictionary:
		return "'credential_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	# A save from before the marker has no look_paid.
	if not _has_just(state.merged({ "look_paid": {} }), begin("").keys()):
		return "'credential_state' has the wrong keys."
	var paid: Variant = state.get("look_paid", {})
	if not paid is Dictionary or not paid.keys().all(_name_ok) or not paid.values().all(_day_ok):
		return "'credential_state' has a bad look_paid."
	if not _name_ok(state.robot) or (robots is Dictionary and not robots.has(state.robot)):
		return "'credential_state' names no robot."
	if not state.stage is String or state.stage not in STAGES:
		return "'credential_state' has an unknown stage."
	if not state.signed is Array or state.signed.size() > 1000 or not state.signed.all(_name_ok):
		return "'credential_state' has bad signatures."
	for key: String in ["arrive_day", "round_day", "suspended_day", "concern_day"]:
		if not _day_ok(state[key]):
			return "'credential_state' has a bad day."
	for key: String in ["worked", "bench", "looks"]:
		if not _count_ok(state[key]):
			return "'credential_state' has a bad count."
	if not _number_ok(state.last_round) or (state.last_round < 0.0 and state.last_round != EnScore.REFUSED):
		return "'credential_state' has a bad round."
	if not state.why is String or state.why not in WHYS or (state.stage == SUSPENDED) != (state.suspended_day >= 0 and state.why != "" and state.arrive_day < 0):
		return "'credential_state' has a bad suspension."
	if state.stage not in [SUSPENDED, EXAM] and (state.why != "" or state.suspended_day >= 0):
		return "'credential_state' has a bad suspension."
	for key: String in ["reading", "result", "concern"]:
		if not state[key] is Dictionary:
			return "'credential_state' has a bad %s." % key
	if not state.reading.is_empty() and not (_has_just(state.reading, ["by", "x", "u_hand"]) and _name_ok(state.reading.by)
			and _number_ok(state.reading.x) and _number_ok(state.reading.u_hand) and state.reading.u_hand > 0.0 and state.stage == EXAM):
		return "'credential_state' has a bad reading."
	if not state.result.is_empty():
		if not _has_just(state.result, RESULT_NUMBERS + ["by", "day", "u_choice"]) or not _name_ok(state.result.by) \
				or not _day_ok(state.result.day) or not state.result.u_choice is String or state.result.u_choice not in CHOICES:
			return "'credential_state' has a bad result."
		for key: String in RESULT_NUMBERS:
			if not _number_ok(state.result[key]) or (key.begins_with("u_") and state.result[key] <= 0.0):
				return "'credential_state' has a bad result."
	if not state.concern.is_empty() and not (_has_just(state.concern, ["unit", "tell"]) and _name_ok(state.concern.unit)
			and state.concern.tell is String and state.concern.tell in TELLS and state.stage == SPONSORED):
		return "'credential_state' has a bad concern."
	if state.stage == EXAM and state.arrive_day < 1:
		return "'credential_state' waits for a capsule that has no day."
	if state.stage == SPONSORED and (state.round_day < 1 or state.result.is_empty() or not EnScore.passes(en_of(state.result))):
		return "'credential_state' has a credential with no pass."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'credential_secret' is not a dictionary."
	if raw.is_empty():
		return ""
	if not _has_just(raw, SECRET_KEYS) or not SECRET_KEYS.all(func(key: String) -> bool: return _number_ok(raw[key])):
		return "'credential_secret' is bad."
	return ""
