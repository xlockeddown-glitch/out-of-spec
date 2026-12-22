class_name OldStandards
extends RefCounted
## R-1 Reads Light: the three worn standards from the collapsed colony hab, checked against
## things that are in date. The rules only: GameState keeps the state and the secret.
##
## Each old standard is compared in two passes made in opposite order. The comparison creeps
## (or the thermometer lags) by the same amount in both, so it shifts one pass up and the other
## down and cancels in their mean. The uncertainty, TUR and verdict are the bench's own
## (CalUncertainty): one pass carries the whole creep, so it falls under the bench's TUR floor
## and nothing can be called on it.
##
## The state is shared: what was read, called and filed. The secret holds the true errors, the
## creep and the scatter of each pass; it is the host's alone and FarmSync never sends it.
## Wording and numbers are in the table, all [PLACEHOLDER].

const TABLE: StringName = &"old_standards"
const QUESTS: Array[String] = ["r1_reads_light"]
const ITEMS: Array[String] = ["mass", "block", "thermometer"]
const PASSES: Array[String] = ["a", "b"]
const WORN: String = "worn"
const WITHIN: String = "within"
const CALLS: Array[String] = [WORN, WITHIN]
const EFFECTS: Array[String] = ["heavy", "same", "light"]
const RIGHT_EFFECT: String = "heavy"
const KEYS: Array[String] = ["heard", "runs", "calls", "effect", "filed", "by"]
## R-1's reading in the lab terminal is what makes the mass worth checking.
const OPENING_LOG: String = "lab_terminal"
const LAST_LOG: String = "command_last"
## No reading on the tray can be further from nominal than this, in the item's own unit.
const READING_MAX: float = 1.0e6
const DAY_MAX: int = 1000000


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func text(item: String, key: String) -> String:
	return line("text/%s/%s" % [item, key])


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, 0.0)


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, 0.25)


static func spec(item: String, key: String) -> float:
	return DataManager.get_number(TABLE, "items/%s/%s" % [item, key], 0.0)


static func unit(item: String) -> String:
	return str(DataManager.get_value(TABLE, "items/%s/unit" % item, ""))


static func swaps(item: String) -> bool:
	return DataManager.get_value(TABLE, "items/%s/swap" % item, false) == true


static func clean() -> Dictionary:
	return { "heard": false, "runs": { "mass": {}, "block": {}, "thermometer": {} }, "calls": {},
		"effect": false, "filed": -1, "by": "" }


# --- Where the farm is --------------------------------------------------------------

static func holds(farm: Node, item: String) -> bool:
	return farm.colony_item_count(str(DataManager.get_value(TABLE, "items/%s/held" % item, ""))) > 0


static func has_read(farm: Node, log_id: String) -> bool:
	for area_id: String in ColonyRuin.area_ids():
		var saved: Variant = farm.walk_areas.get(area_id, {})
		if saved is Dictionary and log_id in (saved as Dictionary).get("logs", []):
			return true
	return false


## "", ready, heard, mass (R-1 is called), judged (all three are), effect or done.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.old_std_state
	if state.filed >= 0:
		return "done"
	if state.effect:
		return "effect"
	if ITEMS.all(func(item: String) -> bool: return state.calls.has(item)):
		return "judged"
	if state.calls.has("mass"):
		return "mass"
	if state.heard:
		return "heard"
	return "ready" if holds(farm, "mass") and has_read(farm, OPENING_LOG) else ""


# --- The secret (host) --------------------------------------------------------------

## What the host hides: { item: { error, creep, noise: [a, b] } } in the item's unit. R-1's
## error is the one the lab terminal gives. Of the other two, one is worn and one is good.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:old_standards" % seed_value)
	var good: String = "block" if rng.randf() < 0.5 else "thermometer"
	var out: Dictionary = {}
	for item: String in ITEMS:
		var error: float = num("R1_G")
		if item != "mass":
			var span: Array = DataManager.get_value(TABLE, "items/%s/%s" % [item, "good" if item == good else "worn"], [0.0, 0.0])
			error = rng.randf_range(float(span[0]), float(span[1]))
			if item == good and rng.randf() < 0.5:
				error = -error
		var creep: float = spec(item, "creep") * rng.randf_range(num("CREEP_MIN"), num("CREEP_MAX"))
		# A thermometer always lags toward where it came from; a balance creeps either way.
		if swaps(item) and rng.randf() < 0.5:
			creep = -creep
		var scatter: float = num("RUN_NOISE") * float(budget(item, true).expanded_uncertainty)
		out[item] = { "error": error, "creep": creep,
			"noise": [rng.randf_range(-scatter, scatter), rng.randf_range(-scatter, scatter)] }
	return out


## The world seed goes to guests, so the draw is salted with the host's own dice and saved.
## (Slice 398 adds ClaimCase.host_salted, which does the same.)
static func _host_salted(world_seed: int) -> int:
	var host_dice := RandomNumberGenerator.new()
	host_dice.randomize()
	return hash([world_seed, host_dice.randi()])


## The host draws it the first time it is needed. A guest never has one. If a damaged save
## lost it, passes not yet called are done again, since a new draw would not match them.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.old_std_secret as Dictionary).is_empty():
		for item: String in ITEMS:
			if not farm.old_std_state.calls.has(item):
				farm.old_std_state.runs[item] = {}
		farm.old_std_secret = draw_secret(_host_salted(farm.world_seed))
	return farm.old_std_secret


# --- The measurement ----------------------------------------------------------------

## The bench's own budget (CalUncertainty) for an old standard against its reference. With one
## pass the creep is all still in it, so its bound goes in with no stated confidence.
static func budget(item: String, both_passes: bool) -> Dictionary:
	var under_test := DriftingSensor.new()
	under_test.mpe = spec(item, "limit")
	under_test.resolution = spec(item, "resolution")
	var reference := DriftingSensor.new()
	reference.instrument_id = item
	reference.mpe = 0.0
	reference.certificate_uncertainty = spec(item, "ref_u")
	reference.certificate_k = spec(item, "ref_k")
	var u_op: float = under_test.mpe * DataManager.get_number(CalUncertainty.CONFIG_TABLE,
		"calibration_uncertainty/operator_fraction_of_mpe", 0.0)
	if not both_passes:
		var u_creep: float = CalUncertainty.spec_to_standard(spec(item, "creep"), 0.0)
		u_op = sqrt(u_op * u_op + u_creep * u_creep)
	return CalUncertainty.budget(under_test, reference, u_op)


## What the display shows in one pass, less the nominal. Pass "a" reads the old standard against
## the reference. Pass "b" of a comparison swaps them, so a light old one makes the good one read
## heavy; a thermometer's pass "b" comes at the ice from the other side.
static func display(item: String, pass_id: String, hidden: Dictionary) -> float:
	var raw: float = float(hidden.error) + float(hidden.creep) + float(hidden.noise[0])
	if pass_id == "b":
		raw = (-1.0 if swaps(item) else 1.0) * (float(hidden.error) - float(hidden.creep)) + float(hidden.noise[1])
	return snappedf(raw, spec(item, "resolution"))


## One pass's word for how far the old standard is from nominal.
static func from_pass(item: String, pass_id: String, shown: float) -> float:
	return -shown if pass_id == "b" and swaps(item) else shown


## What the passes made so far say, from the shared state alone: { passes, off, u, k, tur,
## refused, verdict }. verdict is "worn", "within" or "" (nothing can be called yet).
static func result(state: Dictionary, item: String) -> Dictionary:
	var runs: Dictionary = state.runs[item]
	var out: Dictionary = { "passes": runs.size(), "off": 0.0, "u": 0.0, "k": 0.0, "tur": 0.0, "refused": true, "verdict": "" }
	if runs.is_empty():
		return out
	for pass_id: String in runs:
		out.off += from_pass(item, pass_id, runs[pass_id]) / runs.size()
	var sums: Dictionary = budget(item, runs.size() == PASSES.size())
	out.u = sums.expanded_uncertainty
	out.k = sums.k
	out.tur = sums.tur
	out.refused = sums.refused
	if not out.refused:
		match CalUncertainty.classify(out.off, spec(item, "limit"), sums.acceptance_limit):
			CalUncertainty.PASS:
				out.verdict = WITHIN
			CalUncertainty.FAIL:
				out.verdict = WORN
	return out


# --- What it says -------------------------------------------------------------------

static func say(item: String, value: float) -> String:
	return SP811.number(value, int(spec(item, "decimals")))


static func say_signed(item: String, value: float) -> String:
	return SP811.signed(value, int(spec(item, "decimals")))


static func say_k(k: float) -> String:
	return SP811.number(k, 0)


static func pass_line(state: Dictionary, item: String, pass_id: String) -> String:
	if not state.runs[item].has(pass_id):
		return ""
	var shown: float = state.runs[item][pass_id]
	return text(item, "read_" + pass_id) % (say(item, spec(item, "nominal") + shown) if item == "mass" else say_signed(item, shown))


static func result_line(state: Dictionary, item: String) -> String:
	var found: Dictionary = result(state, item)
	var u: String = say(item, found.u)
	if found.passes == 0:
		return ""
	if found.refused:
		return line("one_pass") % [say_signed(item, found.off), unit(item), u, unit(item), say_k(found.k),
			text(item, "creep"), SP811.number(found.tur, 1), SP811.number(CalUncertainty.tur_floor(), 0)]
	match item:
		"mass":
			return text(item, "result") % [say_signed(item, found.off), say(item, spec(item, "nominal") + found.off), u, say_k(found.k)]
		"block":
			return text(item, "result") % [say_signed(item, found.off), u, say_k(found.k)]
	return text(item, "result") % [say_signed(item, found.off), u, say_k(found.k), say_signed(item, -found.off)]


static func call_line(state: Dictionary, item: String) -> String:
	if not state.calls.has(item):
		return ""
	var said: String = text(item, state.calls[item])
	return said + " " + line("never") if state.calls[item] == WITHIN else said


## What a true 1 kg reads on a scale set on R-1 as if it were 1 kg.
static func reads_on_r1(state: Dictionary) -> String:
	var nominal: float = spec("mass", "nominal")
	return say("mass", nominal * nominal / (nominal + result(state, "mass").off))


static func record_line(state: Dictionary) -> String:
	var found: Dictionary = result(state, "mass")
	return line("record") % [say("mass", spec("mass", "nominal") + found.off), say("mass", found.u), say_k(found.k),
		SP811.integer(state.filed)]


static func heavy_line(state: Dictionary) -> String:
	var off: float = result(state, "mass").off
	return line("effect_heavy") % [reads_on_r1(state), SP811.number(absf(off) / spec("mass", "nominal") * 100.0, 2)]


## What a light R-1 did, and what the greenhouse logs make of it once they are read.
static func effect_lines(farm: Node) -> Array[String]:
	var said: Array[String] = [heavy_line(farm.old_std_state)]
	if has_read(farm, "greenhouse_terminal"):
		said.append(line("odd"))
	if has_read(farm, "greenhouse_blight"):
		said.append(line("hygrometer"))
	return said


# --- What the players do (host) -----------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String, heard: bool = true) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	var stage: String = stage_of(farm)
	if stage == "":
		return line("not_ready")
	return line("hear_first") if heard and stage == "ready" else ""


static func _done(farm: Node, said: String) -> Dictionary:
	farm.old_std_changed.emit()
	farm.old_std_quests()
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


static func hear(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, false)
	if why != "":
		return _reply(false, why)
	if farm.old_std_state.heard:
		return _reply(true, line("heard_again"))
	farm.old_std_state.heard = true
	return _done(farm, line("heard"))


static func run(farm: Node, who: String, item: String, pass_id: String) -> Dictionary:
	var state: Dictionary = farm.old_std_state
	var why: String = _guard(farm, who)
	if why == "" and (item not in ITEMS or pass_id not in PASSES):
		why = line("no_such")
	if why == "" and not holds(farm, item):
		why = line("not_held")
	if why != "":
		return _reply(false, why)
	var hidden: Dictionary = ensure_secret(farm)[item]
	# Two players may ask at once: the second gets the same reading and no time passes.
	if state.runs[item].has(pass_id):
		return _reply(true, pass_line(state, item, pass_id))
	if _no_time("run"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	state.runs[item][pass_id] = display(item, pass_id, hidden)
	_spend("run")
	return _done(farm, pass_line(state, item, pass_id))


static func call_it(farm: Node, who: String, item: String, verdict: String) -> Dictionary:
	var state: Dictionary = farm.old_std_state
	var why: String = _guard(farm, who)
	if why == "" and (item not in ITEMS or verdict not in CALLS):
		why = line("no_such")
	if why == "" and state.calls.has(item):
		why = line("called_already")
	if why != "":
		return _reply(false, why)
	var found: Dictionary = result(state, item)
	if found.passes == 0:
		return _reply(false, line("need_pass"))
	if found.verdict == "":
		return _reply(false, result_line(state, item))
	if verdict != found.verdict:
		return _wrong(farm, line("hint_" + verdict) % [say(item, absf(found.off)), unit(item), say(item, found.u), unit(item),
			say(item, spec(item, "limit")), unit(item)])
	state.calls[item] = verdict
	return _done(farm, call_line(state, item))


static func effect(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.old_std_state
	var why: String = _guard(farm, who)
	if why == "" and answer not in EFFECTS:
		why = line("no_such")
	if why == "" and state.effect:
		why = line("effect_already")
	if why == "" and stage_of(farm) != "judged":
		why = line("need_all")
	if why != "":
		return _reply(false, why)
	if answer != RIGHT_EFFECT:
		return _wrong(farm, line("effect_hint_" + answer) % say("mass", spec("mass", "nominal") + state.runs.mass.b))
	state.effect = true
	return _done(farm, heavy_line(state))


static func file(farm: Node, who: String) -> Dictionary:
	var state: Dictionary = farm.old_std_state
	var why: String = _guard(farm, who)
	if why == "" and state.filed >= 0:
		why = line("filed_already")
	if why == "" and not state.effect:
		why = line("need_all") if stage_of(farm) != "judged" else line("effect_first")
	if why != "":
		return _reply(false, why)
	state.filed = GameClock.get_day_index()
	state.by = who
	farm.post_phone(line("orin"))
	return _done(farm, line("filed"))


# --- Saves and sync -----------------------------------------------------------------

static func _num(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and absf(float(value)) <= READING_MAX


## Why a saved or synced state can't be used, or "".
static func problem(raw: Variant) -> String:
	const BAD: String = "'old_std_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size():
		return BAD
	for key: Variant in raw:
		if not key is String or key not in KEYS:
			return BAD
	if not raw.heard is bool or not raw.effect is bool or not raw.filed is int or not raw.by is String \
			or not raw.runs is Dictionary or not raw.calls is Dictionary or raw.runs.size() != ITEMS.size():
		return BAD
	for item: String in ITEMS:
		var runs: Variant = raw.runs.get(item)
		if not runs is Dictionary:
			return BAD
		for pass_id: Variant in runs:
			if not pass_id is String or pass_id not in PASSES or not _num(runs[pass_id]):
				return BAD
		if not raw.heard and not runs.is_empty():
			return BAD
	for item: Variant in raw.calls:
		if not item is String or item not in ITEMS or not raw.calls[item] is String or raw.calls[item] not in CALLS \
				or raw.runs[item].size() != PASSES.size():
			return BAD
	if raw.effect and raw.calls.size() != ITEMS.size():
		return BAD
	if raw.filed == -1:
		return "" if raw.by == "" else BAD
	return "" if raw.effect and raw.by != "" and raw.filed >= 1 and raw.filed <= DAY_MAX else BAD


static func secret_problem(raw: Variant) -> String:
	const BAD: String = "'old_std_secret' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != ITEMS.size():
		return BAD
	for item: String in ITEMS:
		var hidden: Variant = raw.get(item)
		if not hidden is Dictionary or hidden.size() != 3 or not _num(hidden.get("error")) or not _num(hidden.get("creep")) \
				or not hidden.get("noise") is Array or hidden.noise.size() != PASSES.size() \
				or not hidden.noise.all(func(value: Variant) -> bool: return _num(value)):
			return BAD
	return ""
