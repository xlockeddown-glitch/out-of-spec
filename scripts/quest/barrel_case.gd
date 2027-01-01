class_name BarrelCase
extends RefCounted
## First Barrel (slice 385). A pump on the capped well stops by the tank scale.
## Zero is right, but the span is off. Only the host keeps the error and true kg.
## Every number and line is [PLACEHOLDER] in data/first_barrel.json. DEFAULTS
## stand in when the table is missing.

const TABLE: StringName = &"first_barrel"
const KEYS: Array[String] = ["stage", "span", "weight", "weight_reads", "reads", "pumping", "checked", "checked_reads", "paid", "hours", "last"]
const LASTS: Array[String] = ["", "weight_high", "weight_low", "weight_right", "lifted", "started", "stopped", "full", "brim", "drained", "short", "over", "sold"]
const DEFAULTS: Dictionary = { "RATE_KG_H": 40, "FULL_KG": 400, "GOOD_LO": 390, "GOOD_HI": 410, "BRIM_KG": 480,
	"WEIGHT_KG": 50, "SPAN_STEP": 0.02, "ERROR_MIN": 4, "ERROR_MAX": 8, "SPAN_MAX": 12, "DIAL_STEP": 2,
	"DRAIN_KG": 20, "PAY_PER_KG": 0.5 }
const HOURS: Dictionary = { "setup": 1.0, "weight": 0.25, "wait": 1.0, "drain": 0.25, "sell": 0.5 }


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


static func has_barrel(state: Dictionary) -> bool:
	return not state.is_empty()


static func stage_of(farm: Node) -> String:
	if farm.well_state.get("stage", "") != "done":
		return ""
	return str(farm.barrel_state.get("stage", "capped"))


static func factor(error: int, notch: int) -> float:
	return 1.0 + num("SPAN_STEP") * (error + notch)


static func reads_for(kg: float, scale: float) -> float:
	return snappedf(kg * scale, num("DIAL_STEP"))


static func weight_for(scale: float) -> float:
	return snappedf(num("WEIGHT_KG") * scale, 0.1)


# --- The secret ---------------------------------------------------------------

static func draw_secret(seed_value: int) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash("%d:barrel" % seed_value)
	var sign_value: int = 1 if rng.randf() < 0.5 else -1
	return { "error": sign_value * rng.randi_range(whole("ERROR_MIN"), whole("ERROR_MAX")), "kg": 0.0 }


## A missing mass can only be recovered to the nearest mark on the dial.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	var state: Dictionary = farm.barrel_state
	if farm.barrel_secret.is_empty() or secret_problem(farm.barrel_secret) != "":
		# A tank with no usable secret is from a damaged save: give back the draw by seed alone,
		# which older farms had, not a new answer.
		var secret: Dictionary = draw_secret(farm.world_seed if has_barrel(state)
				else ClaimCase.host_salted(farm.world_seed))
		if has_barrel(state):
			var scale: float = factor(secret.error, state.span)
			secret.kg = minf(num("BRIM_KG"), float(state.reads) / scale)
			if state.weight:
				state.weight_reads = weight_for(scale)
		farm.barrel_secret = secret
	return farm.barrel_secret


static func _redial(state: Dictionary, secret: Dictionary) -> void:
	var scale: float = factor(secret.error, state.span)
	state.reads = reads_for(secret.kg, scale)
	state.weight_reads = weight_for(scale) if state.weight else 0.0


# --- What the screen shows ----------------------------------------------------

static func legal(farm: Node) -> Array[String]:
	if farm.marmalade_state.get("phase", "fill") != "fill":
		return []
	match stage_of(farm):
		"capped":
			return ["setup"]
		"set":
			var state: Dictionary = farm.barrel_state
			if state.weight:
				return ["weight", "span"]
			if state.pumping:
				return ["pump", "wait"]
			var out: Array[String] = ["weight"]
			if state.reads < num("FULL_KG") and state.last != "brim":
				out.append("pump")
			if state.reads > 0.0:
				out.append("drain")
				if farm.marmalade_state.is_empty():
					out.append("sell")
			return out
	return []


## The shared readings only. Roz's last check stays visible after the tank changes.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = farm.barrel_state
	return { "stage": stage_of(farm), "reads": state.get("reads", 0.0), "weight": state.get("weight", false),
		"weight_reads": state.get("weight_reads", 0.0), "span": state.get("span", 0), "span_max": whole("SPAN_MAX"),
		"pumping": state.get("pumping", false), "full_kg": num("FULL_KG"), "good_lo": num("GOOD_LO"),
		"good_hi": num("GOOD_HI"), "weight_kg": num("WEIGHT_KG"), "checked": state.get("checked", 0.0),
		"checked_reads": state.get("checked_reads", 0.0), "paid": state.get("paid", 0),
		"last": state.get("last", ""), "hours": state.get("hours", 0.0), "legal": legal(farm) }


# --- The host's commands ------------------------------------------------------

## What the player saw, or [] for a direct call. Malformed readings never match.
static func _stale(state: Dictionary, seen: Array) -> bool:
	if seen.is_empty():
		return false
	if seen.size() != 4 or not seen[0] is float or not seen[1] is int or not seen[2] is bool or not seen[3] is bool:
		return true
	return seen != [state.reads, state.span, state.weight, state.pumping]


static func _guard(farm: Node, who: String, seen: Array = [], setting_up: bool = false) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var stage: String = stage_of(farm)
	if stage == "":
		return line("need_well")
	if stage == "sold":
		return line("done_already")
	if farm.marmalade_state.get("phase", "fill") != "fill":
		return MarmaladeRun.line("no_fill")
	if setting_up and stage == "set":
		return line("already_set")
	if not setting_up and stage == "capped":
		return line("need_setup")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	var site: Array = farm.well_state.site
	if at.distance_to(Vector2(site[0], site[1])) > WellRig.REACH_M:
		return line("too_far")
	return line("moved_on") if _stale(farm.barrel_state, seen) else ""


static func _changed(farm: Node) -> void:
	farm.barrel_changed.emit()
	farm.claim_quests()


static func reply(farm: Node, ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said, "view": view(farm) }


static func _time_problem(job: String) -> String:
	if GameClock.waits_within(hours_for(job) / GameClock.HOURS_PER_DAY):
		return GameState.NO_TIME_TONIGHT
	return ""


static func _spend(farm: Node, job: String) -> void:
	var hours: float = hours_for(job)
	farm.barrel_state.hours += hours
	GameClock.advance(hours / GameClock.HOURS_PER_DAY)


static func new_tank(notch: int) -> Dictionary:
	return { "stage": "set", "span": notch, "weight": false, "weight_reads": 0.0, "reads": 0.0,
		"pumping": false, "checked": 0.0, "checked_reads": 0.0, "paid": 0, "hours": 0.0, "last": "" }


static func setup(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, [], true)
	if why == "":
		why = _time_problem("setup")
	if why != "":
		return reply(farm, false, why)
	farm.barrel_state = new_tank(0)
	farm.barrel_secret = draw_secret(ClaimCase.host_salted(farm.world_seed))
	_spend(farm, "setup")
	_changed(farm)
	return reply(farm, true, line("set_up"))


static func _weight_line(state: Dictionary) -> String:
	var stamped: float = num("WEIGHT_KG")
	var shown: float = state.weight_reads
	state.last = "weight_right" if shown == stamped else ("weight_high" if shown > stamped else "weight_low")
	return line(state.last) % [SP811.number(stamped, 0), SP811.number(shown, 1)]


static func weight(farm: Node, who: String, on: bool, seen: Array = []) -> Dictionary:
	var why: String = _guard(farm, who, seen)
	var state: Dictionary = farm.barrel_state
	if why == "" and state.pumping:
		why = line("stop_first")
	if why == "" and state.weight == on:
		why = line("already_on" if on else "already_off")
	if why == "" and on:
		why = _time_problem("weight")
	if why != "":
		return reply(farm, false, why)
	state.weight = on
	_redial(state, ensure_secret(farm))
	state.last = "lifted"
	var said: String = line("lifted")
	if on:
		said = _weight_line(state)
		_spend(farm, "weight")
	_changed(farm)
	return reply(farm, true, said)


static func span(farm: Node, who: String, notch: int, seen: Array = []) -> Dictionary:
	var why: String = _guard(farm, who, seen)
	var state: Dictionary = farm.barrel_state
	if why == "" and not state.weight:
		why = line("need_weight")
	if why == "" and (notch < -whole("SPAN_MAX") or notch > whole("SPAN_MAX")):
		why = line("bad_span")
	if why != "":
		return reply(farm, false, why)
	var secret: Dictionary = ensure_secret(farm)
	state.span = notch
	_redial(state, secret)
	var said: String = _weight_line(state)
	_changed(farm)
	return reply(farm, true, said)


static func pump(farm: Node, who: String, on: bool, seen: Array = []) -> Dictionary:
	# The dial climbs while the pump runs, so a guest's Stop always saw a little less than it shows now.
	if not on and seen.size() == 4 and seen[0] is float:
		seen = [farm.barrel_state.get("reads", 0.0)] + seen.slice(1)
	var why: String = _guard(farm, who, seen)
	var state: Dictionary = farm.barrel_state
	if why == "" and state.pumping == on:
		why = line("pump_on" if on else "pump_off")
	if why == "" and on and state.weight:
		why = line("lift_first")
	if why == "" and on and state.reads >= num("FULL_KG"):
		why = line("already_full")
	if why == "" and on and ensure_secret(farm).kg >= num("BRIM_KG"):
		why = line("at_brim")
	if why != "":
		return reply(farm, false, why)
	state.pumping = on
	state.last = "started" if on else "stopped"
	_changed(farm)
	return reply(farm, true, line("started") % SP811.number(num("FULL_KG"), 0) if on else line("stopped"))


## The clock calls fill, just as it does when the players are away from the pad.
static func wait(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why == "" and not farm.barrel_state.pumping:
		why = line("pump_off")
	if why == "":
		why = _time_problem("wait")
	if why != "":
		return reply(farm, false, why)
	_spend(farm, "wait")
	return reply(farm, true, line("waited") % SP811.number(farm.barrel_state.reads, 0))


static func _tank_problem(farm: Node, who: String, seen: Array) -> String:
	var why: String = _guard(farm, who, seen)
	if why == "" and farm.barrel_state.pumping:
		why = line("stop_first")
	if why == "" and farm.barrel_state.weight:
		why = line("lift_first")
	return why


static func drain(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _tank_problem(farm, who, seen)
	if why == "" and ensure_secret(farm).kg <= 0.0:
		why = line("empty")
	if why == "":
		why = _time_problem("drain")
	if why != "":
		return reply(farm, false, why)
	var secret: Dictionary = farm.barrel_secret
	var before: float = secret.kg
	secret.kg = maxf(0.0, before - num("DRAIN_KG"))
	if not farm.marmalade_state.is_empty():
		farm.marmalade_secret.cloudy = minf(secret.kg, farm.marmalade_secret.cloudy * (secret.kg / before))
	var state: Dictionary = farm.barrel_state
	_redial(state, secret)
	state.last = "drained"
	_spend(farm, "drain")
	_changed(farm)
	return reply(farm, true, line("drained") % SP811.number(state.reads, 0))


## Roz buys by true kg. Even when she passes, the check stands and the wax stays.
static func sell(farm: Node, who: String, seen: Array = []) -> Dictionary:
	var why: String = _tank_problem(farm, who, seen)
	var state: Dictionary = farm.barrel_state
	if why == "" and not farm.marmalade_state.is_empty():
		why = MarmaladeRun.line("bram_only")
	if why == "" and state.reads <= 0.0:
		why = line("no_reading")
	if why == "":
		why = _time_problem("sell")
	if why != "":
		return reply(farm, false, why)
	var kg: float = ensure_secret(farm).kg
	state.checked = roundf(kg)
	state.checked_reads = state.reads
	var said: String
	if kg >= num("GOOD_LO") and kg <= num("GOOD_HI"):
		state.stage = "sold"
		state.last = "sold"
		state.paid = roundi(kg * num("PAY_PER_KG"))
		farm.add_credits(state.paid)
		NpcMoods.event(farm, "sale", "", who, "roz")
		said = line("sold") % [SP811.number(state.checked, 0), SP811.number(state.paid, 0)]
	else:
		state.last = "short" if kg < num("GOOD_LO") else "over"
		said = line("check") % [SP811.number(state.checked, 0), SP811.number(state.checked_reads, 0),
			SP811.number(num("GOOD_LO"), 0), SP811.number(num("GOOD_HI"), 0)]
		var hint: String = state.last
		if absf(state.checked_reads - state.checked) > num("DIAL_STEP"):
			hint = "high" if state.checked_reads > state.checked else "low"
		said += " " + line(hint)
	_spend(farm, "sell")
	_changed(farm)
	return reply(farm, state.stage == "sold", said)


## Stop by the unrounded scale or the float, whichever comes first. Only a
## visible change wakes the screen. Small ticks accumulate in the host's kg.
static func fill(farm: Node, delta_days: float) -> void:
	var state: Dictionary = farm.barrel_state
	if FarmCommands.guest or not state.get("pumping", false) or state.stage != "set" or not is_finite(delta_days) or delta_days <= 0.0:
		return
	var secret: Dictionary = ensure_secret(farm)
	var scale: float = factor(secret.error, state.span)
	var full: float = num("FULL_KG") / scale
	var brim: float = num("BRIM_KG")
	var stop: float = minf(full, brim)
	var before: float = state.reads
	var old_kg: float = secret.kg
	var kg: float = old_kg + delta_days * GameClock.HOURS_PER_DAY * num("RATE_KG_H")
	# Allow for roundoff when the last of many ticks lands on the cut-out.
	var stopped: bool = kg >= stop - 1e-9
	secret.kg = stop if stopped else kg
	if farm.marmalade_state.get("phase") == "fill" and MarmaladeRun.band(farm) != GaugeRules.IN:
		# Only the part of this tick before cut-out was pumped.
		farm.marmalade_secret.cloudy = minf(secret.kg, farm.marmalade_secret.cloudy + (secret.kg - old_kg))
	state.reads = reads_for(secret.kg, scale)
	if stopped:
		state.pumping = false
		state.last = "brim" if brim < full else "full"
		farm.post_phone(line(state.last) % SP811.number(state.reads, 0))
	if stopped or state.reads != before:
		farm.barrel_changed.emit()  # filling moves no quest, so the quests need no look


# --- Saves --------------------------------------------------------------------

static func _mass(value: Variant, high: float) -> bool:
	return value is float and is_finite(value) and value >= 0.0 and value <= high


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'barrel_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	for key: Variant in secret:
		if not key is String or key not in ["error", "kg"]:
			return "'barrel_secret' has the wrong keys."
	if secret.size() != 2 or not secret.get("error") is int or not _mass(secret.get("kg"), num("BRIM_KG")):
		return "'barrel_secret' has bad keys, error or kg."
	var size: int = absi(secret.error)
	if size < whole("ERROR_MIN") or size > whole("ERROR_MAX"):
		return "'barrel_secret' has a bad span error."
	return ""


## "" or why a saved barrel_state can't be.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'barrel_state' is not a dictionary."
	var state: Dictionary = raw
	if state.is_empty():
		return ""
	if state.size() != KEYS.size():
		return "'barrel_state' has the wrong keys."
	for key: Variant in state:
		if not key is String or key not in KEYS:
			return "'barrel_state' has the wrong keys."
	if not state.stage is String or state.stage not in ["set", "sold"] or not state.last is String or state.last not in LASTS:
		return "'barrel_state' has a bad stage or last word."
	var limit: int = whole("SPAN_MAX")
	if not state.span is int or state.span < -limit or state.span > limit:
		return "'barrel_state' has a bad span."
	if not state.weight is bool or not state.pumping is bool or state.weight and state.pumping:
		return "'barrel_state' has a bad weight or pump switch."
	var high: float = factor(whole("ERROR_MAX"), limit)
	var low: float = factor(-whole("ERROR_MAX"), -limit)
	if not _mass(state.weight_reads, weight_for(high)) or (state.weight and state.weight_reads < weight_for(low)) \
			or (not state.weight and state.weight_reads != 0.0):
		return "'barrel_state' has a bad test weight reading."
	for key: String in ["reads", "checked_reads"]:
		if not _mass(state[key], reads_for(num("BRIM_KG"), high)) or state[key] != snappedf(state[key], num("DIAL_STEP")):
			return "'barrel_state' has a bad dial reading."
	if state.pumping and state.reads > num("FULL_KG"):
		return "'barrel_state' is pumping past full."
	if not _mass(state.checked, num("BRIM_KG")) or state.checked != roundf(state.checked):
		return "'barrel_state' has a bad check weight."
	if (state.checked == 0.0) != (state.checked_reads == 0.0):
		return "'barrel_state' has only half a check."
	if not state.hours is float or not is_finite(state.hours) or state.hours < 0.0:
		return "'barrel_state' has bad hours."
	if not state.paid is int or state.paid < 0 or state.paid > roundi(num("GOOD_HI") * num("PAY_PER_KG")):
		return "'barrel_state' has bad pay."
	var sold: bool = state.stage == "sold"
	if sold != (state.paid > 0) or sold != (state.last == "sold"):
		return "'barrel_state' has a sale and pay that don't match."
	if sold and (state.weight or state.pumping or state.checked < num("GOOD_LO") or state.checked > num("GOOD_HI") \
			or state.checked_reads != state.reads or state.paid < roundi(num("GOOD_LO") * num("PAY_PER_KG"))):
		return "'barrel_state' has a bad sale."
	return ""
