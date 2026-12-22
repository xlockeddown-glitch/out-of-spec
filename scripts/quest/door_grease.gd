class_name DoorGrease
extends RefCounted
## Door Grease (slice 405). Bram's jar of wax goes on the dome door, and two pressure
## holds say whether it helped. Pressure drops are corrected to one temperature and
## carry an uncertainty; "better" needs a difference larger than its own uncertainty.
## Only the host knows the door's true leak. Numbers and lines: data/door_grease.json.

const TABLE: StringName = &"door_grease"
const GAUGE_ID: String = "dome_pressure"
const ZERO_C_K: float = 273.15
const KEYS: Array[String] = ["step", "wax", "before", "after", "done"]
const HOLD_KEYS: Array[String] = ["hours", "p1", "t1", "p2", "t2"]
const SECRET_KEYS: Array[String] = ["leak", "clear", "cloudy"]
const DEFAULTS: Dictionary = { "DOOR_X": 22.6, "DOOR_Z": 11.1, "REACH_M": 4.5,
	"LEAK_MIN": 0.05, "LEAK_MAX": 0.08, "CLEAR_MIN": 0.05, "CLEAR_MAX": 0.1, "CLOUDY_MIN": 0.4, "CLOUDY_MAX": 0.5,
	"P_MIN": 99.5, "P_MAX": 100.5, "T_MIN": 20, "T_MAX": 22, "SWING": 0.3, "T_REF": 20,
	"NOISE": 0.0087, "AIR": 0.05, "T_STEP": 0.1, "K": 2 }
const HOLDS: Array = [0.1, 1, 2, 4]
const HOURS: Dictionary = { "grease": 0.5, "wipe": 0.25 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, float(HOURS[job]))


static func holds() -> Array[float]:
	var out: Array[float] = []
	for hours: Variant in DataManager.get_value(TABLE, "holds", HOLDS):
		out.append(float(hours))
	return out


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func spot() -> Vector2:
	return Vector2(num("DOOR_X"), num("DOOR_Z"))


## "" until a drum has been sold to Bram. That sale's sheet stays through later
## barrels and is in older saves, so they get the quest as well.
static func stage_of(farm: Node) -> String:
	if (farm.marmalade_state.get("sheet", {}) as Dictionary).is_empty():
		return ""
	var state: Dictionary = farm.door_state
	if state.get("done", false):
		return "done"
	if state.get("wax", "") != "":
		return "greased"
	return "ask" if (state.get("before", {}) as Dictionary).is_empty() else "held"


## Cloudy wax is anything Bram graded below A for cloud.
static func jar(farm: Node) -> String:
	return "clear" if farm.marmalade_state.sheet.cloudy_grade == "A" else "cloudy"


static func hisses(farm: Node) -> bool:
	return stage_of(farm) in ["ask", "held"]


# --- The sums -----------------------------------------------------------------

## A pressure as it would read at T_REF, in a room that holds the same air.
static func at_ref(kpa: float, deg_c: float) -> float:
	return kpa * (num("T_REF") + ZERO_C_K) / (deg_c + ZERO_C_K)


static func _gauge_num(key: String, fallback: float) -> float:
	return DataManager.get_number(DriftingSensor.CONFIG_TABLE, "instruments/%s/%s" % [GAUGE_ID, key], fallback)


## One hold's loss per hour and its expanded uncertainty, both to 0.001 kPa/h.
## The gauge's steady error is in both readings, so all but a trace of it cancels.
## Reading errors are shared over the hold and shrink as it gets longer. Drift and
## the air's own temperature change grow with the hold, so their share per hour stays.
static func result(hold: Dictionary) -> Dictionary:
	var first: float = at_ref(hold.p1, hold.t1)
	var second: float = at_ref(hold.p2, hold.t2)
	var per_deg: float = first / (hold.t1 + ZERO_C_K)
	var step: float = _gauge_num("resolution", 0.01) / sqrt(12.0)
	var noise: float = num("NOISE") / sqrt(3.0)
	var degrees: float = per_deg * num("T_STEP") / sqrt(12.0)
	var reading: float = sqrt(2.0 * (step * step + noise * noise + degrees * degrees)) / hold.hours
	var drift: float = _gauge_num("daily_drift_rate", 0.024) / GameClock.HOURS_PER_DAY / sqrt(3.0)
	var air: float = per_deg * absf(hold.t2 - hold.t1) / hold.hours * num("AIR") / sqrt(3.0)
	var u: float = num("K") * sqrt(reading * reading + drift * drift + air * air)
	return { "first": first, "second": second, "loss": snappedf((first - second) / hold.hours, 0.001), "u": _up(u) }


static func _up(u: float) -> float:
	return ceilf(u * 1000.0 - 1e-6) / 1000.0


## Better only when the fall in loss is larger than the uncertainty of that fall.
static func compare(before: Dictionary, after: Dictionary) -> Dictionary:
	var one: Dictionary = result(before)
	var two: Dictionary = result(after)
	var fall: float = snappedf(one.loss - two.loss, 0.001)
	var u: float = _up(sqrt(one.u * one.u + two.u * two.u))
	return { "fall": fall, "u": u, "better": fall > u + 1e-6 }


static func verdict(before: Dictionary, after: Dictionary) -> String:
	var both: Dictionary = compare(before, after)
	var said: String = line("better" if both.better else "unclear") % [SP811.number(both.fall, 3), SP811.number(both.u, 3)]
	if both.better:
		return said
	# Point at the shorter hold: it has the wider uncertainty. Equal ones are both weak.
	var longest: float = holds().max()
	var hint: String = "longer_before" if before.hours < after.hours else "longer_after"
	if before.hours == after.hours:
		hint = "longer_both"
	if minf(before.hours, after.hours) >= longest:
		hint = "again"
	return said + " " + line(hint)


# --- The secret ---------------------------------------------------------------

static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:door" % seed_value)
	return { "leak": rng.randf_range(num("LEAK_MIN"), num("LEAK_MAX")),
		"clear": rng.randf_range(num("CLEAR_MIN"), num("CLEAR_MAX")),
		"cloudy": rng.randf_range(num("CLOUDY_MIN"), num("CLOUDY_MAX")) }


## Guests know the world seed, so the draw mixes in host-only randomness. It is made
## once and saved. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if farm.door_secret.is_empty():
		var host_dice := RandomNumberGenerator.new()
		host_dice.randomize()
		farm.door_secret = draw_secret(hash([farm.world_seed, host_dice.randi()]))
	return farm.door_secret


## The door's true loss as it is now, in kPa/h. Host only: never shown, sent or logged.
static func _leak(farm: Node) -> float:
	var secret: Dictionary = ensure_secret(farm)
	return secret.leak * float(secret.get(farm.door_state.get("wax", ""), 1.0))


# --- The host's commands ------------------------------------------------------

## Why the dome gauge can't be used for this, or "". The same standing the Larder asks
## of it, and a recalled gauge is out too.
static func gauge_problem(farm: Node) -> String:
	var gauge: DriftingSensor = farm.get_sensor(GAUGE_ID)
	var why: String = ""
	if gauge == null or gauge.last_cal_day < 0:
		why = "never calibrated"
	elif farm.suspect_units.has(GAUGE_ID):
		why = "suspect, recalled"
	elif gauge.is_overdue(GameClock.get_day_index()):
		why = "overdue"
	return "" if why == "" else line("gauge") % [farm.instrument_name(GAUGE_ID), why]


static func reach_problem(farm: Node, who: String, slack: float = 0.0) -> String:
	if stage_of(farm) == "":
		return line("need_sale")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return line("too_far") if at.distance_to(spot()) > num("REACH_M") + slack else ""


## `step` is the count of jobs the player's screen showed, or -1 for a direct call on the host.
static func _guard(farm: Node, who: String, step: int) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var why: String = reach_problem(farm, who)
	if why == "" and step != farm.door_state.get("step", 0) and (step != -1 or who != farm.HOST_PLAYER_ID):
		why = line("moved_on")
	if why == "" and stage_of(farm) == "done":
		why = line("done_already")
	return why


static func _time_problem(hours: float) -> String:
	return GameState.NO_TIME_TONIGHT if GameClock.waits_within(hours / GameClock.HOURS_PER_DAY) else ""


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "step": farm.door_state.get("step", 0) }


## The answer names its sound, because a guest can hear back before the new state arrives.
## It tells no more than the line: clear and cloudy wax sound the same.
static func _done(farm: Node, said: String, sound: String) -> Dictionary:
	farm.door_state.step += 1
	farm.door_changed.emit()
	farm.claim_quests()
	var answer: Dictionary = _reply(farm, true, said)
	answer["sound"] = sound  # A plain key: the wire takes no StringName.
	return answer


## The whole hold in one go: read the gauge and thermometer, wait, read them again.
## The gauge really drifts while the clock runs, like any other wait.
static func hold(farm: Node, who: String, hours: float, step: int = -1, dice: RandomNumberGenerator = null) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and hours not in holds():
		why = line("bad_hold")
	if why == "":
		why = gauge_problem(farm)
	if why == "":
		why = _time_problem(hours)
	if why != "":
		return _reply(farm, false, why)
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	if farm.door_state.is_empty():
		farm.door_state = { "step": 0, "wax": "", "before": {}, "after": {}, "done": false }
	var state: Dictionary = farm.door_state
	var gauge: DriftingSensor = farm.get_sensor(GAUGE_ID)
	var leak: float = _leak(farm)
	var start: float = dice.randf_range(num("P_MIN"), num("P_MAX"))
	var warm: float = dice.randf_range(num("T_MIN"), num("T_MAX"))
	var swing: float = dice.randf_range(-num("SWING"), num("SWING")) * hours
	var air: float = swing * (1.0 + dice.randf_range(-num("AIR"), num("AIR")))
	var first: float = _read(gauge, start, dice)
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)
	var left: float = (at_ref(start, warm) - leak * hours) * (warm + air + ZERO_C_K) / (num("T_REF") + ZERO_C_K)
	var degree: float = num("T_STEP")
	var record: Dictionary = { "hours": hours, "p1": first, "t1": snappedf(warm, degree),
		"p2": _read(gauge, left, dice), "t2": snappedf(warm + swing, degree) }
	var said: String
	var sound: String = "hold"
	if state.wax == "":
		state.before = record
		var one: Dictionary = result(record)
		said = line("held") % [SP811.number(one.loss, 3), SP811.number(one.u, 3)]
		if one.loss <= one.u:
			said += " " + line("ui_unsure")
	else:
		state.after = record
		state.done = compare(state.before, record).better
		said = verdict(state.before, record)
		sound = "better" if state.done else "unclear"
		if state.done:
			farm.post_phone(line("roz_call"))
	return _done(farm, said, sound)


static func _read(gauge: DriftingSensor, kpa: float, dice: RandomNumberGenerator) -> float:
	return snappedf(kpa + gauge.error + dice.randf_range(-num("NOISE"), num("NOISE")), gauge.resolution)


static func grease(farm: Node, who: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and stage_of(farm) == "ask":
		why = line("need_hold")
	if why == "" and stage_of(farm) == "greased":
		why = line("already_greased")
	if why == "":
		why = _time_problem(hours_for("grease"))
	if why != "":
		return _reply(farm, false, why)
	farm.door_state.wax = jar(farm)
	GameClock.advance(hours_for("grease") / GameClock.HOURS_PER_DAY)
	return _done(farm, line("greased"), "grease")


## Back to the bare seal, so a first hold that was too short can be done again.
static func wipe(farm: Node, who: String, step: int = -1) -> Dictionary:
	var why: String = _guard(farm, who, step)
	if why == "" and stage_of(farm) != "greased":
		why = line("not_greased")
	if why == "":
		why = _time_problem(hours_for("wipe"))
	if why != "":
		return _reply(farm, false, why)
	farm.door_state.wax = ""
	farm.door_state.after = {}
	GameClock.advance(hours_for("wipe") / GameClock.HOURS_PER_DAY)
	return _done(farm, line("wiped"), "wipe")


# --- Saves --------------------------------------------------------------------

static func _within(value: Variant, low: float, high: float) -> bool:
	return value is float and is_finite(value) and value >= low and value <= high


static func _has_keys(raw: Dictionary, keys: Array[String]) -> bool:
	return raw.size() == keys.size() and raw.has_all(keys)


static func _hold_ok(raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var one: Dictionary = raw
	return one.is_empty() or (_has_keys(one, HOLD_KEYS) and _within(one.hours, 0.01, GameClock.HOURS_PER_DAY) \
		and _within(one.p1, 50.0, 150.0) and _within(one.p2, 50.0, 150.0) \
		and _within(one.t1, -50.0, 60.0) and _within(one.t2, -50.0, 60.0))


## "" or why a saved door_state can't be. The ranges are wide on purpose: retuning a
## [PLACEHOLDER] must not turn an older save away.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'door_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if not _has_keys(state, KEYS):
		return "'door_state' has the wrong keys."
	if not state.step is int or state.step < 1 or not state.done is bool:
		return "'door_state' has a bad step or done."
	if not state.wax is String or state.wax not in ["", "clear", "cloudy"]:
		return "'door_state' has bad wax."
	if not _hold_ok(state.before) or not _hold_ok(state.after) or state.before.is_empty():
		return "'door_state' has a bad hold."
	if (state.wax == "" and not state.after.is_empty()) or (state.done and state.after.is_empty()):
		return "'door_state' has a result with no test behind it."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'door_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	if not _has_keys(secret, SECRET_KEYS):
		return "'door_secret' has the wrong keys."
	for key: String in SECRET_KEYS:
		if not _within(secret[key], 0.0, 1.0):
			return "'door_secret' has a value out of range."
	return ""
