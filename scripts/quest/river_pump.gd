class_name RiverPump
extends RefCounted
## The river pump (slice 389): learn its true pressure and flow, check both dials
## against WD-1, and prove the flow meter with a weighed tank. Rules only. GameState
## keeps river_state (shared) and river_secret (host only). Every number and line is
## [PLACEHOLDER] in data/river_pump.json. Slice 390 uses the public readers below.
## Spoken clues, the pipe end and tank scale follow the true value, never the dials.

const TABLE: StringName = &"river_pump"
const KEYS: Array[String] = ["on", "speed", "trim_before", "trim_after", "dial_before", "dial_after", "flowing",
	"meter_lpm", "factor", "tests", "proof", "runs", "last", "plant"]
## Keys a farm saved before slice 390 may lack. wake() fills them in.
const OPTIONAL_KEYS: Array[String] = ["plant"]
## The pump's own hidden errors (slice 389). The secret may also hold "plant" (slice 390).
const SECRET_KEYS: Array[String] = ["gauge", "offset", "meter"]
const STATE_KEYS: Array[String] = KEYS + ["hours"]
const FLOW_STATES: Array[String] = ["none", "dribble", "steady", "relief"]
const LASTS: Array[String] = ["", "power_on", "power_off", "speed", "listen_off", "listen_low", "listen_steady",
	"listen_high", "listen_none", "test_before_ok", "test_before_off", "test_after_ok", "test_after_off", "trim_before",
	"trim_after", "prove_short", "prove_spill", "prove_ok", "prove_off", "meter_set"]
const PUMP_AT: Vector2 = Vector2(-38.0, 13.4)
const METER_AT: Vector2 = Vector2(-28.6, 13.4)
const REACH_M: float = 3.5
const WD1_ID: String = "reference_gauge"
const DEFAULTS: Dictionary = {
	"BASE_KPA": 60.0, "DRAW_KPA": 1.0, "BOOST_KPA": 6.0, "SPEED_MAX": 25, "START_SPEED": 13,
	"FLOW_FROM_KPA": 60.0, "BAND_LO": 90.0, "BAND_HI": 110.0, "DIAL_STEP": 1.0, "TRIM_MAX": 40.0,
	"OFFSET_MIN": 21, "OFFSET_MAX": 30, "METER_MIN": 1.08, "METER_MAX": 1.15,
	"METER_STEP": 0.01, "FLOW_MAX": 50.0, "FACTOR_START": 1.0, "FACTOR_MIN": 0.7,
	"FACTOR_MAX": 1.3, "FACTOR_STEP": 0.001, "TEST_POINTS": [62.5, 125.0, 187.5], "TEST_TOL_KPA": 5.0,
	"TEST_PASS": 50, "PROVE_MIN_S": 60.0, "PROVE_MAX_S": 600.0, "TIME_ERROR_MAX_S": 1.0,
	"TARE_KG": 20.0, "TANK_L": 120.0, "WEIGHT_STEP_KG": 0.1, "METER_STEP_L": 0.1, "METER_STEP_LPM": 0.1,
	"PROVE_TOL_PCT": 2.0, "ERROR_PCT_STEP": 0.1,
}
const HOURS: Dictionary = {"listen": 0.5, "test": 0.5, "trim": 0.25, "prove": 0.25, "set_meter": 0.25}


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func whole(key: String) -> int:
	return roundi(num(key))


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, float(HOURS.get(job, 0.0)))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func clean() -> Dictionary:
	return {}


static func secret_clean() -> Dictionary:
	return {}


static func has_pump(state: Dictionary) -> bool:
	return not state.is_empty()


static func true_before(state: Dictionary) -> float:
	return num("BASE_KPA") - (num("DRAW_KPA") * int(state.get("speed", whole("START_SPEED"))) if bool(state.get("on", false)) else 0.0)


static func true_boost(state: Dictionary) -> float:
	return num("BOOST_KPA") * int(state.get("speed", whole("START_SPEED"))) if bool(state.get("on", false)) else 0.0


static func true_after(state: Dictionary) -> float:
	return true_before(state) + true_boost(state)


static func true_flow_state(state: Dictionary) -> String:
	var boost: float = true_boost(state)
	if boost <= num("FLOW_FROM_KPA"):
		return "none"
	if boost < band_lo():
		return "dribble"
	if boost <= band_hi():
		return "steady"
	return "relief"


static func true_flow_lpm_state(state: Dictionary) -> float:
	return clampf(true_boost(state) - num("FLOW_FROM_KPA"), 0.0, num("FLOW_MAX"))


static func band_lo() -> float:
	return num("BAND_LO")


static func band_hi() -> float:
	return num("BAND_HI")


static func shown_boost(state: Dictionary) -> float:
	return float(state.get("dial_after", 0.0)) - float(state.get("dial_before", 0.0))


## The farm's own WD-1, or the one Rick lends for the pump and the plant (slice 391).
static func owns_wd1(farm: Node) -> bool:
	return (farm.owned_standards as Dictionary).has(WD1_ID) or DownstreamCase.borrowed_wd1(farm)


static func true_flow_lpm(farm: Node) -> float:
	if FarmCommands.guest:
		return -1.0
	return true_flow_lpm_state(farm.river_state)


static func meter_lpm(farm: Node) -> float:
	return float((farm.river_state as Dictionary).get("meter_lpm", 0.0))


static func _round_step(value: float, step: float) -> float:
	return snappedf(value, step) if step > 0.0 else value


static func _settle(farm: Node) -> bool:
	var state: Dictionary = farm.river_state
	if state.is_empty():
		return false
	var before: Dictionary = state.duplicate(true)
	var secret: Dictionary = farm.river_secret
	# The offset carries its own sign: a lying "before" reads low, a lying "after" reads high,
	# so either one makes the boost look healthier than it is.
	var offset: float = float(secret.get("offset", 0.0))
	var bad: String = str(secret.get("gauge", ""))
	var before_error: float = offset if bad == "before" else 0.0
	var after_error: float = offset if bad == "after" else 0.0
	state.dial_before = GaugeRules.shown(true_before(state), before_error + float(state.trim_before), num("DIAL_STEP"))
	state.dial_after = GaugeRules.shown(true_after(state), after_error + float(state.trim_after), num("DIAL_STEP"))
	state.flowing = true_flow_state(state)
	state.meter_lpm = _round_step(true_flow_lpm_state(state) * float(secret.get("meter", 1.0)) * float(state.factor), num("METER_STEP_LPM"))
	return state != before


## Host only: gives a farm from before the pump its starting settings, and fits a pump saved
## under other numbers to the ones in the data file now.
static func wake(farm: Node) -> void:
	if FarmCommands.guest:
		return
	var before: Dictionary = (farm.river_state as Dictionary).duplicate(true)
	var secret: Dictionary = farm.river_secret
	var redrawn: bool = not _secret_fits(secret)
	if redrawn:
		# The world seed goes to guests, so mix in host-only randomness: the draw is saved once, and a
		# saved one that fits is never redone (slice 393). A generator of its own: the shared one may
		# have been seeded. The plant's part, if any, is kept for WaterPlant.wake_state() to judge.
		var host_dice := RandomNumberGenerator.new()
		host_dice.randomize()
		farm.river_secret = draw_secret(hash([farm.world_seed, host_dice.randi()]))
		if secret.has("plant"):
			(farm.river_secret as Dictionary)["plant"] = secret.plant
	if (farm.river_state as Dictionary).is_empty():
		farm.river_state = {"on": false, "speed": whole("START_SPEED"), "trim_before": 0, "trim_after": 0,
			"dial_before": 0.0, "dial_after": 0.0, "flowing": "none", "meter_lpm": 0.0, "factor": num("FACTOR_START"),
			"tests": {"before": {}, "after": {}}, "proof": {}, "runs": 0, "last": "", "hours": 0.0}
	else:
		_fit(farm.river_state, redrawn and not secret.is_empty())
	_settle(farm)
	WaterPlant.wake_state(farm)
	_changed(farm, before)


## Whether today's numbers could have drawn this secret.
static func _secret_fits(secret: Dictionary) -> bool:
	if secret.is_empty():
		return false
	var size: float = float(secret.offset) * (-1.0 if str(secret.gauge) == "before" else 1.0)
	var meter: float = float(secret.meter)
	return size >= num("OFFSET_MIN") and size <= num("OFFSET_MAX") \
		and meter >= num("METER_MIN") - 0.0001 and meter <= num("METER_MAX") + 0.0001 \
		and absf(meter - snappedf(meter, num("METER_STEP"))) <= 0.0001


## Brings settings into range and drops results that were worked out under other numbers.
## With a newly drawn secret the old trims and results mean nothing, so that work starts again.
static func _fit(state: Dictionary, new_secret: bool) -> void:
	state.speed = clampi(int(state.speed), 0, whole("SPEED_MAX"))
	for gauge: String in ["before", "after"]:
		var trim: int = 0 if new_secret else clampi(int(state["trim_" + gauge]), -whole("TRIM_MAX"), whole("TRIM_MAX"))
		if new_secret or trim != int(state["trim_" + gauge]) or not _test_fits(state.tests[gauge]):
			state.tests[gauge] = {}
		state["trim_" + gauge] = trim
	var factor: float = num("FACTOR_START") if new_secret else _factor_in_range(float(state.factor))
	if new_secret or not is_equal_approx(factor, float(state.factor)) or not _proof_fits(state.proof):
		state.proof = {}
		state.factor = factor


static func _factor_in_range(factor: float) -> float:
	return clampf(_round_step(factor, num("FACTOR_STEP")), num("FACTOR_MIN"), num("FACTOR_MAX"))


static func _test_points() -> Array:
	return DataManager.get_value(TABLE, "model/TEST_POINTS", DEFAULTS.TEST_POINTS)


static func _test_fits(test: Dictionary) -> bool:
	return test.is_empty() or (test.ref as Array).size() == _test_points().size()


static func _proof_fits(proof: Dictionary) -> bool:
	return proof.is_empty() or (float(proof.tare_kg) == num("TARE_KG") and float(proof.gross_kg) >= num("TARE_KG") \
		and float(proof.gross_kg) <= num("TARE_KG") + num("TANK_L") and float(proof.seconds) >= num("PROVE_MIN_S") \
		and float(proof.seconds) <= num("PROVE_MAX_S"))


static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:river_pump" % seed_value)
	var gauge: String = "before" if rng.randf() < 0.5 else "after"
	var offset_size: int = rng.randi_range(whole("OFFSET_MIN"), whole("OFFSET_MAX"))
	# Whole steps divided back, so the largest draw is METER_MAX itself and not a hair over it.
	var per_unit: float = roundf(1.0 / num("METER_STEP"))
	var meter: float = float(rng.randi_range(roundi(num("METER_MIN") * per_unit), roundi(num("METER_MAX") * per_unit))) / per_unit
	return {"gauge": gauge, "offset": -float(offset_size) if gauge == "before" else float(offset_size), "meter": meter}


## Keys and types only: a number out of today's range is put right by wake(), so changing a
## number in the data file can't stop a farm from loading.
static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'river_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	# A 389 secret has the pump's three keys; a 390 one may add the plant's.
	if secret.size() != SECRET_KEYS.size() + (1 if secret.has("plant") else 0) \
			or not secret.has("gauge") or not secret.has("offset") or not secret.has("meter"):
		return "'river_secret' has the wrong keys."
	if not secret.gauge is String or str(secret.gauge) not in ["before", "after"] or not _num(secret.offset) or not _num(secret.meter):
		return "'river_secret' has the wrong types."
	if secret.has("plant"):
		return WaterPlant.secret_problem(secret.plant)
	return ""


static func gauges_ok(farm: Node) -> bool:
	var tests: Dictionary = (farm.river_state as Dictionary).get("tests", {})
	return bool((tests.get("before", {}) as Dictionary).get("ok", false)) and bool((tests.get("after", {}) as Dictionary).get("ok", false))


static func meter_ok(farm: Node) -> bool:
	return bool(((farm.river_state as Dictionary).get("proof", {}) as Dictionary).get("ok", false))


static func ready(farm: Node) -> bool:
	return bool((farm.river_state as Dictionary).get("on", false)) and str((farm.river_state as Dictionary).get("flowing", "")) == "steady" \
		and gauges_ok(farm) and meter_ok(farm)


static func _tested(state: Dictionary, gauge: String) -> Dictionary:
	return (state.get("tests", {}) as Dictionary).get(gauge, {})


## What the panel may offer now. Also works before wake() and on a guest.
static func legal(farm: Node) -> Dictionary:
	var state: Dictionary = farm.river_state
	var before: Dictionary = _tested(state, "before")
	var after: Dictionary = _tested(state, "after")
	var proof: Dictionary = state.get("proof", {})
	return {"river_power": true, "river_speed": true, "river_listen": true, "river_test": owns_wd1(farm),
		"river_trim_before": owns_wd1(farm) and not before.is_empty() and not bool(before.get("ok", false)),
		"river_trim_after": owns_wd1(farm) and not after.is_empty() and not bool(after.get("ok", false)),
		"river_prove": true_flow_lpm_state(state) > 0.0,
		"river_set_meter": not proof.is_empty() and not bool(proof.get("spilled", false)) and not bool(proof.get("ok", false))}


static func view(farm: Node) -> Dictionary:
	var state: Dictionary = farm.river_state.duplicate(true)
	var public_tank_rate: float = true_flow_lpm_state(state) / 60.0
	return {"state": state, "boost_shown": shown_boost(state), "boost_state": GaugeRules.band_state(shown_boost(state), band_lo(), band_hi()),
		"band_lo": band_lo(), "band_hi": band_hi(), "full_scale": GaugeRules.FULL_SCALE_KPA, "owns_wd1": owns_wd1(farm),
		"hours": {"listen": hours_for("listen"), "test": hours_for("test"), "trim": hours_for("trim"), "prove": hours_for("prove"), "set_meter": hours_for("set_meter")},
		"ready": ready(farm), "tank_kg_s": public_tank_rate, "tare_kg": num("TARE_KG"), "tank_l": num("TANK_L"), "legal": legal(farm)}


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	return ""


static func _near(farm: Node, who: String, spot: Vector2) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	return line("too_far") if at.distance_to(spot) > REACH_M else ""


static func _problem(farm: Node, who: String, spot: Vector2) -> String:
	var why: String = _guard(farm, who)
	if why == "":
		why = _near(farm, who, spot)
	return why


static func reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return {"ok": ok, "line": said, "view": view(farm)}


static func _no(farm: Node, why: String) -> Dictionary:
	return reply(farm, false, why)


static func _time_problem(job: String) -> String:
	return GameState.NO_TIME_TONIGHT if GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY) else ""


static func _spend(farm: Node, job: String) -> void:
	var hours: float = hours_for(job)
	(farm.river_state as Dictionary).hours = float((farm.river_state as Dictionary).get("hours", 0.0)) + hours
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)


static func _changed(farm: Node, before: Dictionary) -> void:
	if farm.river_state != before:
		farm.river_changed.emit()


static func _wd1_at(farm: Node, target: float) -> float:
	var sensor: DriftingSensor = farm.get_sensor(WD1_ID)
	var error: float = sensor.error if sensor != null else 0.0
	var step: float = sensor.resolution if sensor != null and sensor.resolution > 0.0 else 0.01
	return GaugeRules.shown(target, error, step)


static func power(farm: Node, on: bool, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, PUMP_AT)
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.river_state
	var before: Dictionary = state.duplicate(true)
	state.on = on
	state.last = "power_on" if on else "power_off"
	_settle(farm)
	_changed(farm, before)
	return reply(farm, true, line("power_on") if on else line("power_off"))


static func speed(farm: Node, speed_value: int, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, PUMP_AT)
	if why == "":
		why = line("bad_speed") % str(whole("SPEED_MAX")) if speed_value < 0 or speed_value > whole("SPEED_MAX") else ""
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.river_state
	var before: Dictionary = state.duplicate(true)
	state.speed = speed_value
	state.last = "speed"
	_settle(farm)
	_changed(farm, before)
	return reply(farm, true, line("speed") % [str(speed_value), SP811.number(float(state.dial_before), 0), SP811.number(float(state.dial_after), 0)])


static func listen(farm: Node, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, PUMP_AT)
	if why != "":
		why = _problem(farm, who, METER_AT) if why == line("too_far") else why
	if why == "":
		why = _time_problem("listen")
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.river_state
	var before: Dictionary = state.duplicate(true)
	# The sound follows the true flow, never the dials.
	var key: String = "listen_off"
	if bool(state.on):
		key = {"none": "listen_none", "dribble": "listen_low", "steady": "listen_steady", "relief": "listen_high"}[true_flow_state(state)]
	state.last = key
	_spend(farm, "listen")
	_changed(farm, before)
	return reply(farm, true, line(key))


static func test_gauge(farm: Node, gauge: String, score: int, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, PUMP_AT)
	if why == "" and not owns_wd1(farm):
		why = line("no_wd1")
	if why == "":
		why = TagOut.refusal(farm, WD1_ID)
	if why == "" and gauge not in ["before", "after"]:
		why = line("bad_gauge")
	if why == "" and score != MinigameScore.SKIPPED and (score < 0 or score > MinigameScore.MAX_SCORE):
		why = line("bad_score")
	if why == "":
		why = _time_problem("test")
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.river_state
	var before: Dictionary = state.duplicate(true)
	if score >= 0 and score < whole("TEST_PASS"):
		_spend(farm, "test")
		_changed(farm, before)
		return reply(farm, true, line("test_unsettled"))
	var refs: Array[float] = []
	var dials: Array[float] = []
	var error: float = float(farm.river_secret.offset) if str(farm.river_secret.gauge) == gauge else 0.0
	var trim: float = float(state["trim_" + gauge])
	for point: Variant in _test_points():
		var target: float = float(point)
		refs.append(_wd1_at(farm, target))
		dials.append(GaugeRules.shown(target, error + trim, num("DIAL_STEP")))
	var ok: bool = true
	for i: int in refs.size():
		if not GaugeRules.agree(dials[i], refs[i], num("TEST_TOL_KPA")):
			ok = false
	state.tests[gauge] = {"ref": refs, "dial": dials, "ok": ok}
	state.last = "test_" + gauge + ("_ok" if ok else "_off")
	_spend(farm, "test")
	_changed(farm, before)
	return reply(farm, true, line("test_ok" if ok else "test_off") % [line("gauge_" + gauge), _list(refs, 1), _list(dials, 0)])


static func _list(values: Array, digits: int) -> String:
	var shown: PackedStringArray = []
	for value: Variant in values:
		shown.append(SP811.number(float(value), digits))
	return ", ".join(shown)


static func trim_gauge(farm: Node, gauge: String, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, PUMP_AT)
	if why == "" and not owns_wd1(farm):
		why = line("no_wd1")
	if why == "" and gauge not in ["before", "after"]:
		why = line("bad_gauge")
	var state: Dictionary = farm.river_state
	var test: Dictionary = (state.get("tests", {}) as Dictionary).get(gauge, {}) if gauge in ["before", "after"] else {}
	if why == "" and test.is_empty():
		why = line("test_first")
	if why == "" and bool(test.get("ok", false)):
		return _no(farm, line("reads_true"))
	if why == "":
		why = _time_problem("trim")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = state.duplicate(true)
	var ref: Array = test.ref
	var dial: Array = test.dial
	var correction: float = 0.0
	for i: int in ref.size():
		correction += float(ref[i]) - float(dial[i])
	correction = roundf(correction / float(ref.size()))
	var old_trim: int = state["trim_" + gauge]
	state["trim_" + gauge] = clampi(old_trim + roundi(correction), -whole("TRIM_MAX"), whole("TRIM_MAX"))
	state.tests[gauge] = {}
	state.last = "trim_" + gauge
	_spend(farm, "trim")
	_settle(farm)
	_changed(farm, before)
	return reply(farm, true, line("trimmed") % [line("gauge_" + gauge), SP811.number(float(int(state["trim_" + gauge]) - old_trim), 0)])


static func prove(farm: Node, seconds: float, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, METER_AT)
	if why == "" and (not is_finite(seconds) or seconds <= 0.0 or seconds > num("PROVE_MAX_S")):
		why = line("bad_seconds") % SP811.number(num("PROVE_MAX_S"), 0)
	if why == "" and true_flow_lpm_state(farm.river_state) <= 0.0:
		why = line("no_flow")
	if why == "":
		why = _time_problem("prove")
	if why != "":
		return _no(farm, why)
	var state: Dictionary = farm.river_state
	var before: Dictionary = state.duplicate(true)
	if seconds < num("PROVE_MIN_S"):
		# It costs the time and proves nothing. The last good run still stands.
		_spend(farm, "prove")
		state.last = "prove_short"
		_changed(farm, before)
		return reply(farm, true, line("prove_short"))
	var run: int = int(state.runs)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:river_tank:%d" % [farm.world_seed, run])
	var timing_error: float = rng.randf_range(-num("TIME_ERROR_MAX_S"), num("TIME_ERROR_MAX_S"))
	var true_lpm: float = true_flow_lpm_state(state)
	# The water runs a little longer or shorter than the stopwatch says. Whether it spilled goes
	# by the stopwatch, so the scale's line always agrees with what the tank screen showed.
	var spilled: bool = true_lpm * seconds / 60.0 > num("TANK_L")
	var caught: float = num("TANK_L") if spilled else minf(true_lpm * (seconds + timing_error) / 60.0, num("TANK_L"))
	var gross: float = minf(_round_step(num("TARE_KG") + caught, num("WEIGHT_STEP_KG")), num("TARE_KG") + num("TANK_L"))
	# The water as the scale shows it, so the worksheet's own numbers give its difference.
	var net: float = gross - num("TARE_KG")
	# The meter shows a rate, not a count: its L/min times the stopwatch time.
	var meter_l: float = _round_step(float(state.meter_lpm) * seconds / 60.0, num("METER_STEP_L"))
	var error_pct: float = _round_step((meter_l - net) / net * 100.0, num("ERROR_PCT_STEP")) if net > 0.0 else 0.0
	var ok: bool = not spilled and net > 0.0 and absf(error_pct) <= num("PROVE_TOL_PCT")
	state.proof = {"seconds": seconds, "tare_kg": num("TARE_KG"), "gross_kg": gross, "meter_l": meter_l,
		"spilled": spilled, "ok": ok, "error_pct": error_pct}
	state.runs = run + 1
	state.last = "prove_spill" if spilled else ("prove_ok" if ok else "prove_off")
	_spend(farm, "prove")
	_changed(farm, before)
	return reply(farm, true, line("prove_result") % [SP811.number(gross, 1), SP811.number(meter_l, 1), SP811.number(error_pct, 1), line("yes") if spilled else line("no")])


static func set_meter(farm: Node, who: String) -> Dictionary:
	wake(farm)
	var why: String = _problem(farm, who, METER_AT)
	var state: Dictionary = farm.river_state
	var proof: Dictionary = state.get("proof", {})
	if why == "" and proof.is_empty():
		why = line("prove_first")
	if why == "" and bool(proof.get("spilled", false)):
		why = line("start_again")
	if why == "" and bool(proof.get("ok", false)):
		return _no(farm, line("meter_true"))
	if why == "":
		why = _time_problem("set_meter")
	if why != "":
		return _no(farm, why)
	var before: Dictionary = state.duplicate(true)
	var net: float = float(proof.gross_kg) - float(proof.tare_kg)
	if float(proof.meter_l) <= 0.0 or net <= 0.0:
		return _no(farm, line("bad_proof"))
	state.factor = _factor_in_range(float(state.factor) * net / float(proof.meter_l))
	state.proof = {}
	state.last = "meter_set"
	_spend(farm, "set_meter")
	_settle(farm)
	_changed(farm, before)
	return reply(farm, true, line("meter_set") % SP811.number(float(state.factor), 3))


static func _num(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


## Keys, types and words only, like secret_problem(): wake() brings the numbers into range.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'river_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	for key: Variant in state:
		if not key is String or not STATE_KEYS.has(key):
			return "'river_state' has the wrong keys."
	for key: String in STATE_KEYS:
		if not state.has(key) and key not in OPTIONAL_KEYS:
			return "'river_state' has the wrong keys."
	if state.has("plant") and WaterPlant.problem(state.plant) != "":
		return WaterPlant.problem(state.plant)
	if not state.on is bool or not state.speed is int:
		return "'river_state' has bad power or speed."
	for key: String in ["trim_before", "trim_after"]:
		if not state[key] is int:
			return "'river_state' has a bad trim."
	for key: String in ["dial_before", "dial_after", "meter_lpm", "factor"]:
		if not _num(state[key]):
			return "'river_state' has a bad reading."
	if not state.flowing is String or str(state.flowing) not in FLOW_STATES:
		return "'river_state' has a bad flow word."
	if not state.tests is Dictionary or (state.tests as Dictionary).size() != 2:
		return "'river_state' has bad gauge tests."
	for gauge: String in ["before", "after"]:
		if not state.tests.has(gauge) or _test_problem(state.tests[gauge]) != "":
			return "'river_state' has bad gauge tests."
	if not state.proof is Dictionary or _proof_problem(state.proof) != "":
		return "'river_state' has a bad proof."
	if not state.runs is int or int(state.runs) < 0 or not state.last is String or str(state.last) not in LASTS:
		return "'river_state' has bad run count or last word."
	if not _num(state.hours) or float(state.hours) < 0.0:
		return "'river_state' has bad hours."
	return ""


static func _test_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "bad"
	var test: Dictionary = raw
	if test.is_empty():
		return ""
	if test.size() != 3 or not test.has("ref") or not test.has("dial") or not test.has("ok") or not test.ok is bool \
			or not test.ref is Array or not test.dial is Array or test.ref.is_empty() or test.ref.size() != test.dial.size():
		return "bad"
	for i: int in test.ref.size():
		if not _num(test.ref[i]) or not _num(test.dial[i]):
			return "bad"
	return ""


static func _proof_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "bad"
	var proof: Dictionary = raw
	if proof.is_empty():
		return ""
	var keys: Array[String] = ["seconds", "tare_kg", "gross_kg", "meter_l", "spilled", "ok", "error_pct"]
	if proof.size() != keys.size():
		return "bad"
	for key: String in keys:
		if not proof.has(key):
			return "bad"
	for key: String in ["seconds", "tare_kg", "gross_kg", "meter_l", "error_pct"]:
		if not _num(proof[key]):
			return "bad"
	if not proof.spilled is bool or not proof.ok is bool:
		return "bad"
	if bool(proof.spilled) and bool(proof.ok):
		return "bad"
	return ""

