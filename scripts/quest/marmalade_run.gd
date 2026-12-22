class_name MarmaladeRun
extends RefCounted
## Repeat barrels (slice 394). The tank still belongs to BarrelCase. Only the
## host follows the true line pressure and the cloudy portion of each fill.

## The scale steps every slice 394 drum was sealed with.
const LEGACY_SPAN_STEP: float = 0.02
const LEGACY_DIAL_STEP: float = 2.0
const TABLE: StringName = &"marmalade_run"
const DEFAULTS: Dictionary = {
	"SHIFT_MIN": 2, "SETTLE_MAX": 25, "SETTLE_STEP": 5, "KNOCK_MIN": 8, "KNOCK_MAX": 16,
	"REST_DAYS": 2, "LOAD_M": 6, "MASS_A": 1.0, "MASS_B": 4.0, "CLOUDY_A": 5, "CLOUDY_B": 30,
	"PRICE_A": 0.5, "PRICE_B": 0.35, "PRICE_C": 0.2 }
const HOURS: Dictionary = { "check": 0.25, "trim": 0.25, "listen": 0.5, "seal": 0.25 }
const KEYS: Array[String] = ["phase", "round", "valve", "dial", "ref", "trim", "drum_at", "stamp", "rest_day", "last", "sheet"]
const LASTS: Array[String] = ["started", "valve", "check", "trim", "listen_low", "listen_in", "listen_high", "sealed", "loaded", "sold"]


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, float(DEFAULTS[key]))


static func whole(key: String) -> int:
	return roundi(num(key))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func _pressure(valve: int, settle: int) -> float:
	return WellRig.true_kpa({ "valve": valve, "pipes": WellRig.whole("SECTIONS") }) + settle


static func true_kpa(farm: Node) -> float:
	return _pressure(farm.marmalade_state.valve, farm.marmalade_secret.settle)


static func band(farm: Node) -> StringName:
	return GaugeRules.band_state(true_kpa(farm), WellRig.band_lo(), WellRig.band_hi())


static func _reachable(settle: int) -> bool:
	for notch: int in WellRig.whole("VALVE_MAX") + 1:
		if GaugeRules.band_state(_pressure(notch, settle), WellRig.band_lo(), WellRig.band_hi()) == GaugeRules.IN:
			return true
	return false


static func _redial(farm: Node) -> void:
	var state: Dictionary = farm.marmalade_state
	state.dial = GaugeRules.shown(true_kpa(farm), farm.marmalade_secret.knock + state.trim, WellRig.num("DIAL_STEP"))


## A caller can supply a local die for tests. The guest knows the world seed.
static func _draw(farm: Node, dice: RandomNumberGenerator) -> void:
	if dice == null:
		dice = RandomNumberGenerator.new()
		dice.randomize()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([farm.world_seed, dice.randi()])
	var errors: Array[int] = []
	for magnitude: int in range(BarrelCase.whole("ERROR_MIN"), BarrelCase.whole("ERROR_MAX") + 1):
		for error: int in [-magnitude, magnitude]:
			if absi(error + farm.barrel_state.span) >= whole("SHIFT_MIN"):
				errors.append(error)
	if errors.is_empty():
		errors.append(maxi(BarrelCase.whole("ERROR_MIN"), 1))
	var shifts: Array[int] = []
	var step: int = whole("SETTLE_STEP")
	if step > 0:
		var most: int = floori(float(absi(whole("SETTLE_MAX"))) / step)
		for k: int in range(-most, most + 1):
			if _reachable(k * step):
				shifts.append(k * step)
	if shifts.is_empty():
		shifts.append(0)
	farm.barrel_secret = { "error": errors[rng.randi_range(0, errors.size() - 1)], "kg": 0.0 }
	var knock: int = rng.randi_range(whole("KNOCK_MIN"), whole("KNOCK_MAX"))
	farm.marmalade_secret = { "settle": shifts[rng.randi_range(0, shifts.size() - 1)],
		"knock": knock if rng.randf() < 0.5 else -knock, "cloudy": 0.0 }
	_redial(farm)


static func _guard(farm: Node, who: String, pad: bool = true) -> String:
	if FarmCommands.guest:
		return BarrelCase.line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return BarrelCase.line("players_only")
	if farm.well_state.get("stage") != "done" or farm.barrel_stage != "sold":
		return line("need_sale")
	if pad:
		var at: Vector2 = ClaimCase.foot_of(farm, who)
		if not at.is_finite():
			return BarrelCase.line("on_foot")
		if at.distance_to(WellRig._v(farm.well_state.site)) > WellRig.REACH_M:
			return BarrelCase.line("too_far")
	return ""


static func _reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "view": farm.marmalade_state.duplicate(true) }


static func _done(farm: Node, job: String, said: String) -> Dictionary:
	farm.marmalade_state.last = job
	farm.marmalade_changed.emit()
	return _reply(farm, true, said)


static func next(farm: Node, who: String, dice: RandomNumberGenerator = null) -> Dictionary:
	var why: String = _guard(farm, who)
	var old: Dictionary = farm.marmalade_state
	if why == "" and old.get("phase", "rest") != "rest":
		why = line("busy")
	if why == "" and GameClock.get_day_index() < old.get("rest_day", 0):
		why = line("rest") % str(old.rest_day)
	if why != "":
		return _reply(farm, false, why)
	farm.barrel_state = BarrelCase.new_tank(farm.barrel_state.span)
	farm.marmalade_state = { "phase": "fill", "round": old.get("round", 0) + 1,
		"valve": old.get("valve", farm.well_state.valve), "dial": 0.0, "ref": -1.0,
		"trim": old.get("trim", farm.well_state.trim), "drum_at": "", "stamp": 0.0,
		"rest_day": 0, "last": "started", "sheet": old.get("sheet", {}) }
	_draw(farm, dice)
	farm.barrel_changed.emit()
	return _done(farm, "started", line("started"))


static func _fill_problem(farm: Node, who: String, job: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if farm.marmalade_state.get("phase") != "fill":
		return line("no_fill")
	if job in HOURS and GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY):
		return GameState.NO_TIME_TONIGHT
	return ""


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, HOURS[job])


static func _spend(farm: Node, job: String) -> void:
	var hours: float = hours_for(job)
	farm.barrel_state.hours += hours
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)


static func _stale(seen: Array, now: Array) -> bool:
	if seen.is_empty():
		return false
	if seen.size() != now.size():
		return true
	for i: int in now.size():
		if typeof(seen[i]) != typeof(now[i]) or seen[i] != now[i]:
			return true
	return false


static func valve(farm: Node, who: String, notch: int, seen: Array = []) -> Dictionary:
	var why: String = _fill_problem(farm, who, "valve")
	var state: Dictionary = farm.marmalade_state
	if why != "":
		return _reply(farm, false, why)
	if _stale(seen, [state.round, state.valve]):
		return _reply(farm, false, WellRig.line("moved_on"))
	var to: int = clampi(notch, 0, WellRig.whole("VALVE_MAX"))
	if state.valve != to:
		state.valve = to
		state.ref = -1.0
	_redial(farm)
	return _done(farm, "valve", WellRig.line("valve") % [str(to), SP811.number(state.dial, 0)])


static func check(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _fill_problem(farm, who, "check")
	if why == "" and not WellRig.owns_wd1(farm):
		why = WellRig.line("no_wd1")
	if why == "":
		why = TagOut.refusal(farm, WellRig.WD1_ID)
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = farm.marmalade_state
	if _stale(seen, [state.round, state.valve]):
		return _reply(farm, false, WellRig.line("moved_on"))
	_redial(farm)
	state.ref = WellRig.reference_at(farm, true_kpa(farm))
	_spend(farm, "check")
	return _done(farm, "check", WellRig.check_line(state.dial, state.ref))


static func trim(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _fill_problem(farm, who, "trim")
	var state: Dictionary = farm.marmalade_state
	if why == "" and _stale(seen, [state.round, state.valve]):
		why = WellRig.line("moved_on")
	if why == "" and (not WellRig.owns_wd1(farm) or state.ref < 0.0):
		why = WellRig.line("check_first")
	if why != "":
		return _reply(farm, false, why)
	state.trim = GaugeRules.trim_for(GaugeRules.shown(true_kpa(farm), farm.marmalade_secret.knock, 0.0), state.ref)
	_redial(farm)
	_spend(farm, "trim")
	return _done(farm, "trim", WellRig.line("trimmed") % SP811.number(state.dial, 0))


static func listen(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _fill_problem(farm, who, "listen")
	if why != "":
		return _reply(farm, false, why)
	if _stale(seen, [farm.marmalade_state.round, farm.marmalade_state.valve]):
		return _reply(farm, false, WellRig.line("moved_on"))
	var clue: String = "listen_" + str(band(farm))
	_spend(farm, "listen")
	return _done(farm, clue, WellRig.line(clue))


static func seal(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _fill_problem(farm, who, "seal")
	if why != "":
		return _reply(farm, false, why)
	var tank: Dictionary = farm.barrel_state
	var state: Dictionary = farm.marmalade_state
	if _stale(seen, [state.round, tank.reads, tank.span, tank.weight, tank.pumping]):
		return _reply(farm, false, BarrelCase.line("moved_on"))
	if tank.pumping or tank.weight:
		return _reply(farm, false, BarrelCase.line("stop_first" if tank.pumping else "lift_first"))
	if tank.reads < BarrelCase.num("GOOD_LO"):
		return _reply(farm, false, line("short") % SP811.number(BarrelCase.num("GOOD_LO"), 0))
	var secret: Dictionary = farm.marmalade_secret
	secret["drum_kg"] = farm.barrel_secret.kg
	secret["drum_cloudy"] = clampf(secret.cloudy / secret.drum_kg, 0.0, 1.0)
	secret["drum_span_step"] = BarrelCase.num("SPAN_STEP")
	secret["drum_dial_step"] = BarrelCase.num("DIAL_STEP")
	secret.cloudy = 0.0
	state.phase = "drum"
	state.drum_at = "pad"
	state.stamp = tank.reads
	state.rest_day = GameClock.get_day_index() + whole("REST_DAYS")
	tank.reads = 0.0
	tank.last = ""
	farm.barrel_secret.kg = 0.0
	_spend(farm, "seal")
	farm.barrel_changed.emit()
	return _done(farm, "sealed", line("sealed"))


# --- Hauling and sale ---------------------------------------------------------

static func loader(farm: Node, who: String) -> String:
	var rid: String = farm.rover_for(who)
	if rid == "" or rid == farm.TUNNEL_ROVER or farm.tractor_locked(rid) or not farm.can_drive_rover(who, rid) \
			or farm.rover_is_away(rid) or not farm.rover_stopped(rid):
		return ""
	var at: Variant = farm._rover_pose_now(rid)
	if at is Vector3 and Vector2(at.x, at.z).distance_to(WellRig._v(farm.well_state.site)) <= num("LOAD_M"):
		return rid
	return ""


static func load_drum(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(farm, false, why)
	if _stale(seen, [farm.marmalade_state.get("round", 0)]):
		return _reply(farm, false, WellRig.line("moved_on"))
	if farm.marmalade_state.get("drum_at") != "pad":
		return _reply(farm, false, line("no_drum"))
	var rid: String = loader(farm, who)
	if rid == "":
		return _reply(farm, false, line("need_tractor"))
	farm.marmalade_state.drum_at = rid
	return _done(farm, "loaded", line("loaded"))


static func return_drum(farm: Node, rid: String) -> void:
	if not FarmCommands.guest and rid != "" and farm.marmalade_state.get("drum_at") == rid:
		farm.marmalade_state.drum_at = "pad"
		farm.marmalade_state.last = "sealed"
		farm.marmalade_changed.emit()


static func at_bay(farm: Node, who: String) -> bool:
	var rid: String = farm.marmalade_state.get("drum_at", "")
	if rid in ["", "pad"] or farm.rover_is_away(rid) or not farm.fuel_at_bram_bay(who) or not farm.rover_stopped(rid):
		return false
	var walkers: Node = farm._walkers()
	if not walkers.is_out_on_farm(who):
		var riding: String = walkers.riding_rover(who) if walkers.is_riding(who) else farm.rover_for(who)
		if not farm.rover_stopped(riding):
			return false
	var at: Variant = farm._rover_pose_now(rid)
	return at is Vector3 and farm._flat_near(at, RoverAutopilot.stop_position("bram_bay"), RoverFuel.BAY_INSIDE_M)


static func _grade(pct: float, kind: String) -> String:
	# Allow roundoff at the inclusive limits after many small pump ticks.
	for letter: String in ["A", "B"]:
		if pct <= num(kind + "_" + letter) + 1e-9:
			return letter
	return "C"


static func sheet_for(kg: float, stamp: float, cloudy: float) -> Dictionary:
	var mass_pct: float = absf(kg - stamp) / kg * 100.0
	var cloudy_pct: float = cloudy * 100.0
	var scale: String = _grade(mass_pct, "MASS")
	var well: String = _grade(cloudy_pct, "CLOUDY")
	var grade: String = scale if scale > well else well
	var price: float = num("PRICE_" + grade)
	return { "kg": kg, "stamp": stamp, "mass_pct": mass_pct, "cloudy_pct": cloudy_pct,
		"mass_grade": scale, "cloudy_grade": well, "grade": grade, "price": price, "paid": roundi(kg * price) }


static func limits() -> String:
	return line("limits") % [SP811.number(num("MASS_A"), 0), SP811.number(num("CLOUDY_A"), 0),
		SP811.number(num("MASS_B"), 0), SP811.number(num("CLOUDY_B"), 0)]


static func sheet_line(sheet: Dictionary) -> String:
	return line("sheet") % [SP811.number(sheet.stamp, 0), SP811.number(sheet.kg, 1),
		SP811.number(sheet.mass_pct, 1), sheet.mass_grade,
		SP811.number(sheet.cloudy_pct, 1), sheet.cloudy_grade,
		sheet.grade, SP811.number(sheet.price, 2), SP811.number(sheet.paid, 0)]


static func sell(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _guard(farm, who, false)
	if why != "":
		return _reply(farm, false, why)
	var state: Dictionary = farm.marmalade_state
	if state.get("phase") != "drum" or not at_bay(farm, who):
		return _reply(farm, false, line("need_bay"))
	if _stale(seen, [state.round, state.drum_at]):
		return _reply(farm, false, BarrelCase.line("moved_on"))
	var secret: Dictionary = farm.marmalade_secret
	state.sheet = sheet_for(secret.drum_kg, state.stamp, secret.drum_cloudy)
	state.phase = "rest"
	state.stamp = 0.0
	state.drum_at = ""
	secret.erase("drum_kg")
	secret.erase("drum_cloudy")
	secret.erase("drum_span_step")
	secret.erase("drum_dial_step")
	farm.add_credits(state.sheet.paid)
	NpcMoods.event(farm, "sale", "", who, "bram")
	OrangeSeal.announce(farm)
	return _done(farm, "sold", sheet_line(state.sheet) + " " + limits())


# --- Saves --------------------------------------------------------------------

static func _keys(value: Dictionary, keys: Array) -> bool:
	if value.size() != keys.size():
		return false
	for key: Variant in value:
		if not key is String or key not in keys:
			return false
	return true


## A finite, non-negative float. Saved numbers are checked for shape, never against tuning.
static func _pos(value: Variant) -> bool:
	return value is float and is_finite(value) and value >= 0.0


## What the scale stamped on the sealed drum, by the steps it used then.
static func _stamped(secret: Dictionary, notches: float) -> float:
	var span_step: float = secret.get("drum_span_step", LEGACY_SPAN_STEP)
	var dial_step: float = secret.get("drum_dial_step", LEGACY_DIAL_STEP)
	return snappedf(secret.drum_kg * (1.0 + span_step * notches), dial_step)


static func _stamp(value: Variant) -> bool:
	return _pos(value) and value > 0.0


static func _sheet_ok(sheet: Dictionary) -> bool:
	if not _keys(sheet, ["kg", "stamp", "mass_pct", "cloudy_pct", "mass_grade", "cloudy_grade", "grade", "price", "paid"]):
		return false
	for key: String in ["kg", "stamp", "mass_pct", "cloudy_pct", "price"]:
		if not _pos(sheet[key]):
			return false
	for key: String in ["mass_grade", "cloudy_grade", "grade"]:
		if not sheet[key] is String or sheet[key] not in ["A", "B", "C"]:
			return false
	if sheet.kg <= 0.0 or sheet.stamp <= 0.0 or not sheet.paid is int or sheet.paid < 0:
		return false
	var worse: String = sheet.mass_grade if sheet.mass_grade > sheet.cloudy_grade else sheet.cloudy_grade
	return sheet.grade == worse and sheet.paid == roundi(sheet.kg * sheet.price) \
		and sheet.mass_pct == absf(sheet.kg - sheet.stamp) / sheet.kg * 100.0


static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'marmalade_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if not _keys(state, KEYS) or not state.phase is String or state.phase not in ["fill", "drum", "rest"] \
			or not state.last is String or state.last not in LASTS or not state.round is int or state.round < 1:
		return "'marmalade_state' has bad keys, phase, last word or round."
	if not WellRig._int_in(state.valve, 0, 1000) or not WellRig._num(state.trim) \
			or absf(state.trim) > GaugeRules.FULL_SCALE_KPA or not BarrelCase._mass(state.dial, GaugeRules.FULL_SCALE_KPA) \
			or not state.ref is float or (state.ref != -1.0 and not BarrelCase._mass(state.ref, GaugeRules.FULL_SCALE_KPA)):
		return "'marmalade_state' has a bad valve or gauge."
	if not state.drum_at is String or state.drum_at.length() > CoopSession.MAX_TEXT or state.drum_at == GameState.TUNNEL_ROVER \
			or (state.phase == "drum") != (state.drum_at != "") or not state.stamp is float \
			or (state.phase == "drum" and not _stamp(state.stamp)) or (state.phase != "drum" and state.stamp != 0.0):
		return "'marmalade_state' has a bad drum or stamp."
	if not state.rest_day is int or state.rest_day < 0 or (state.phase == "fill") != (state.rest_day == 0):
		return "'marmalade_state' has a bad rest day."
	if not state.sheet is Dictionary or state.sheet.is_empty() != (state.round == 1 and state.phase != "rest") \
			or (not state.sheet.is_empty() and not _sheet_ok(state.sheet)):
		return "'marmalade_state' has a bad batch sheet."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'marmalade_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	var keys: Array = ["settle", "knock", "cloudy"]
	if secret.has("drum_kg"):
		keys.append_array(["drum_kg", "drum_cloudy"])
		if not _pos(secret.drum_kg) or secret.drum_kg <= 0.0 or not _pos(secret.get("drum_cloudy")) or secret.drum_cloudy > 1.0:
			return "'marmalade_secret' has bad drum contents."
	# The scale steps the drum was weighed with, so retuning cannot reject it.
	# A slice 394 save has neither.
	if secret.has("drum_span_step") or secret.has("drum_dial_step"):
		keys.append_array(["drum_span_step", "drum_dial_step"])
		if not secret.has("drum_kg") or not _pos(secret.get("drum_span_step")) or secret.drum_span_step > 1.0 \
				or not _pos(secret.get("drum_dial_step")) or secret.drum_dial_step <= 0.0 or secret.drum_dial_step > 100.0:
			return "'marmalade_secret' has a bad scale record."
	if not _keys(secret, keys) or not _pos(secret.cloudy) \
			or not secret.settle is int or absi(secret.settle) > 1000 or not secret.knock is int or absi(secret.knock) > 1000:
		return "'marmalade_secret' has bad keys, pressure or cloudy mass."
	return ""


static func save_problem(data: Dictionary) -> String:
	var raw_state: Variant = data.get("marmalade_state", {})
	var raw_secret: Variant = data.get("marmalade_secret", {})
	var why: String = problem(raw_state)
	if why == "":
		why = secret_problem(raw_secret)
	if why != "":
		return why
	var state: Dictionary = raw_state
	var secret: Dictionary = raw_secret
	if state.is_empty():
		return "" if secret.is_empty() else "A marmalade secret has no barrel."
	var tank: Variant = data.get("barrel_state")
	if data.get("well_state", {}).get("stage") != "done" or BarrelCase.problem(tank) != "" or tank.get("stage") != "set" \
			or tank.checked != 0.0 or (state.phase != "fill" and (tank.weight or tank.pumping or tank.reads != 0.0)):
		return "The repeat barrel needs a capped well and a matching tank."
	# FarmSync snapshots carry the bench holder and omit both host secrets.
	if FarmCommands.guest:
		return ""
	var scale: Variant = data.get("barrel_secret")
	if secret.is_empty() or BarrelCase.secret_problem(scale) != "" or scale.is_empty() \
			or (state.phase == "drum") != secret.has("drum_kg") or secret.cloudy > scale.kg \
			or (state.phase != "fill" and scale.kg != 0.0):
		return "The marmalade contents do not match the tank and drum."
	# A seal moves the same mass from one vessel to the other. The span
	# cannot change again until the drum is gone.
	var factor: float = BarrelCase.factor(scale.error, tank.span)
	if tank.reads != BarrelCase.reads_for(scale.kg, factor) or (tank.weight and tank.weight_reads != BarrelCase.weight_for(factor)) \
			or (state.phase == "drum" and state.stamp != _stamped(secret, scale.error + tank.span)):
		return "The marmalade readings do not match the saved scale."
	return ""
