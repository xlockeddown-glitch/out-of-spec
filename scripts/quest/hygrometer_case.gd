class_name HygrometerCase
extends RefCounted
## What the Hygrometer Said: what happened in Greenhouse Four two years ago. The rules only:
## GameState keeps the state and the secret.
##
## Signs, everywhere here: error = reading less true value; correction = minus the error.
## The old hygrometer reads high, and more so in dry air, so the room was drier than its log.
##
## The errors are found today, against the humidity chamber at three set points. They stand for
## that night only because Kestrel took a wet-and-dry reading at the door at 06:00: the same
## error at the same humidity, inside what the two measurements can tell apart. What they can't
## rule out (then_u) goes into the uncertainty of the corrected log.
##
## The state is shared: what was read, asked and settled. The secret holds the true errors, the
## true night and the scatter; it is the host's alone and FarmSync never sends it. The state never
## names the cause before the host has judged it.
## Wording and numbers are in the table, all [PLACEHOLDER].

const TABLE: StringName = &"hygrometer_case"
const AFTER: String = "greenhouse_four"
const QUESTS: Array[String] = ["what_the_hygrometer_said"]
const STANDARD: String = "humidity_generator"
const POINTS: Array[String] = ["30", "50", "75"]
const CLUES: Array[String] = ["lin", "paper"]
const TIES: Array[String] = ["seal", "was", "date", "door"]
const RIGHT_TIE: String = "door"
const FIXES: Array[String] = ["add", "leave", "off"]
const RIGHT_FIX: String = "off"
const CAUSES: Array[String] = ["spiders", "date", "high", "kestrel"]
const RIGHT_CAUSE: String = "high"
const CATCHES: Array[String] = ["sticker", "wet", "dry", "screen"]
const RIGHT_CATCH: String = "dry"
const KEYS: Array[String] = ["opened", "lin", "paper", "points", "log", "door", "tied", "fixed", "cause", "filed", "by"]
const HOURS: int = 13
const DAY_MAX: int = 1000000


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func lines(key: String) -> Array:
	return DataManager.get_value(TABLE, key, [])


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, 0.0)


static func nums(key: String) -> Array:
	return DataManager.get_value(TABLE, "model/" + key, [])


static func hours_for(job: String) -> float:
	return DataManager.get_number(TABLE, "hours/" + job, 0.25)


static func clean() -> Dictionary:
	return { "opened": false, "lin": false, "paper": false, "points": {}, "log": [], "door": [],
		"tied": false, "fixed": false, "cause": "", "filed": -1, "by": "" }


## "", ready (the quest before it is done), open, clues (all three found), tied, fixed, named or done.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = farm.hygro_state
	if state.filed >= 0:
		return "done"
	if state.cause != "":
		return "named"
	if state.fixed:
		return "fixed"
	if state.tied:
		return "tied"
	if not state.door.is_empty():
		return "clues"
	if state.opened:
		return "open"
	return "ready" if QuestEngine.is_done(farm, AFTER) else ""


# --- The secret (host) --------------------------------------------------------------

## The hidden error at a true humidity: a smooth curve through the three set points.
static func true_error(now: Array, humidity: float) -> float:
	var at: Array = nums("set")
	var sum: float = 0.0
	for i: int in at.size():
		var share: float = now[i]
		for j: int in at.size():
			if j != i:
				share *= (humidity - at[j]) / (at[i] - at[j])
		sum += share
	return sum


## What the host hides: { now, noise, shift, sling, night }. now is today's error at each set point,
## shift how far that night's error was from today's, night the room's true humidity each hour.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:hygrometer_case" % seed_value)
	var scale: float = 1.0 + rng.randf_range(-num("SCALE"), num("SCALE"))
	var out: Dictionary = { "now": [], "noise": [], "night": [],
		"shift": rng.randf_range(-num("SHIFT"), num("SHIFT")),
		"sling": rng.randf_range(-num("SLING_NOISE"), num("SLING_NOISE")) }
	for error: float in nums("now"):
		out.now.append(error * scale)
		out.noise.append(rng.randf_range(-num("POINT_NOISE"), num("POINT_NOISE")))
	for humidity: float in nums("night"):
		out.night.append(humidity + rng.randf_range(-num("NIGHT_NOISE"), num("NIGHT_NOISE")))
	return out


## The host draws it, salted, the first time it is needed. A guest never has one. If a damaged save
## lost it, the checks and the file are read again, since a new draw would not match them.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.hygro_secret as Dictionary).is_empty():
		farm.hygro_state.points = {}
		farm.hygro_state.paper = false
		farm.hygro_state.log = []
		farm.hygro_secret = draw_secret(ClaimCase.host_salted(farm.world_seed))
	return farm.hygro_secret


## What it reads today in the chamber.
static func reads_now(secret: Dictionary, point: String) -> float:
	var i: int = POINTS.find(point)
	return snappedf(nums("set")[i] + secret.now[i] + secret.noise[i], num("resolution"))


## What its log said that hour.
static func reads_then(secret: Dictionary, hour: int) -> int:
	var humidity: float = secret.night[hour]
	return roundi(humidity + true_error(secret.now, humidity) + secret.shift)


# --- The measurement (from the shared state alone) ------------------------------------

static func set_point(point: String) -> float:
	return nums("set")[POINTS.find(point)]


static func error_at_point(state: Dictionary, point: String) -> float:
	return state.points[point] - set_point(point)


## The bench's own budget (CalUncertainty) for one check in the humidity chamber, from the chamber's
## listed spec and certificate, so a filed result never changes.
static func budget() -> Dictionary:
	var old_one := DriftingSensor.new()
	old_one.mpe = num("limit")
	old_one.resolution = num("resolution")
	var chamber := DriftingSensor.new()
	var listed: String = "instruments/%s/" % STANDARD
	chamber.instrument_id = STANDARD
	chamber.mpe = DataManager.get_number(CalUncertainty.CONFIG_TABLE, listed + "max_permissible_error", 0.0)
	chamber.certificate_uncertainty = DataManager.get_number(CalUncertainty.CONFIG_TABLE, listed + "certificate_uncertainty", 0.0)
	chamber.certificate_k = DataManager.get_number(CalUncertainty.CONFIG_TABLE, listed + "certificate_k", 2.0)
	return CalUncertainty.budget(old_one, chamber, old_one.mpe * DataManager.get_number(CalUncertainty.CONFIG_TABLE,
		"calibration_uncertainty/operator_fraction_of_mpe", 0.0))


static func inside(error: float) -> bool:
	return absf(error) <= num("limit")


## Today's error at a true humidity, on a straight line between the checks.
static func error_at(state: Dictionary, humidity: float) -> float:
	var i: int = 0 if humidity < set_point(POINTS[1]) else 1
	var low: float = set_point(POINTS[i])
	var high: float = set_point(POINTS[i + 1])
	return lerpf(error_at_point(state, POINTS[i]), error_at_point(state, POINTS[i + 1]), (humidity - low) / (high - low))


## Standard uncertainty of an error read off the line between two checks and set against a reading
## that was only logged to a whole step.
static func _u_line() -> float:
	var u_check: float = budget().expanded_uncertainty / budget().k
	var u_between: float = CalUncertainty.spec_to_standard(num("between"), 0.0)
	var u_step: float = CalUncertainty.resolution_to_standard(num("log_step"))
	return sqrt(u_check * u_check + u_between * u_between + u_step * u_step)


## That morning's error at the door against today's at the same humidity:
## { humidity, then, now, apart, u }. u (k = 2) is what the two together can't tell apart.
static func bridge(state: Dictionary) -> Dictionary:
	var k: float = CalUncertainty.coverage_factor()
	var humidity: float = state.door[0]
	var then: float = state.door[1] - humidity
	var now: float = error_at(state, humidity)
	return { "humidity": humidity, "then": then, "now": now, "apart": absf(then - now),
		"u": k * sqrt(pow(_u_line(), 2.0) + pow(num("sling_u") / k, 2.0)) }


## Standard uncertainty of taking today's error for that night's. The door reading is what limits it:
## its own uncertainty, and the gap that was seen, as a rectangular bound. It is found at the dry end
## and used at every humidity: the old record shows the dry end moving most.
static func then_u(state: Dictionary) -> float:
	var u_step: float = CalUncertainty.resolution_to_standard(num("log_step"))
	var u_sling: float = num("sling_u") / CalUncertainty.coverage_factor()
	var u_gap: float = CalUncertainty.spec_to_standard(bridge(state).apart, 0.0)
	return sqrt(u_step * u_step + u_sling * u_sling + u_gap * u_gap)


## The room at one logged hour: { screen, room, u, stretch }. A reading is turned back through the
## line of the three checks. Where the reading moves less than the air does, one step of it is worth
## `stretch` steps in the room, and so is its uncertainty. u is expanded, k = 2, to a whole percent.
static func room_at(state: Dictionary, hour: int) -> Dictionary:
	var screen: float = state.log[hour]
	var i: int = 0 if screen < state.points[POINTS[1]] else 1
	var from: float = state.points[POINTS[i]]
	var stretch: float = (set_point(POINTS[i + 1]) - set_point(POINTS[i])) / (state.points[POINTS[i + 1]] - from)
	var u_error: float = sqrt(pow(_u_line(), 2.0) + pow(then_u(state), 2.0))
	return { "screen": screen, "room": roundf(set_point(POINTS[i]) + (screen - from) * stretch),
		"u": ceilf(CalUncertainty.coverage_factor() * u_error * stretch), "stretch": stretch }


static func vent_hour() -> int:
	return int(num("vent"))


## True when the room was too dry at the vent's hour at both ends of the uncertainty, while the screen
## never once fell to where the mister comes on. The verdict rests on this.
static func holds(state: Dictionary) -> bool:
	var vent: Dictionary = room_at(state, vent_hour())
	return vent.room + vent.u < num("mister") and state.log.min() >= num("mister")


# --- What it says -------------------------------------------------------------------

static func hour_name(hour: int) -> String:
	return "%02d:00" % ((int(num("first_hour")) + hour) % 24)


static func say(value: float, decimals: int = 0) -> String:
	return SP811.number(value, decimals)


static func say_error(value: float) -> String:
	return SP811.signed(value, 1)


static func say_u() -> String:
	return say(budget().expanded_uncertainty, 1)


static func record_line() -> String:
	var was: Array = nums("was")
	return line("record") % [say_error(was[0]), say_error(was[1]), say_error(was[2])]


static func log_line() -> String:
	return line("log_note") % say(num("mister"))


static func point_line(state: Dictionary, point: String) -> String:
	if not state.points.has(point):
		return ""
	var error: float = error_at_point(state, point)
	return "%s %s" % [line("point") % [point, say(state.points[point], 1), say_error(error), say_u()],
		line("point_in" if inside(error) else "point_out")]


static func door_line(state: Dictionary) -> String:
	return line("door_note") % [say(state.door[0]), say(state.door[1])]


static func tied_line(state: Dictionary) -> String:
	var found: Dictionary = bridge(state)
	return line("tied") % [say(found.humidity), say_error(found.then), say_error(found.now), say(found.apart, 1), say(found.u, 1)]


## The hour to try, and what each way of correcting it would give.
static func sample(state: Dictionary) -> Dictionary:
	var hour: int = int(num("sample"))
	var found: Dictionary = room_at(state, hour)
	var high_by: float = found.screen - found.room
	return { "hour": hour, "screen": found.screen, "high_by": high_by,
		"off": found.room, "leave": found.screen, "add": found.screen + high_by }


static func fix_line(state: Dictionary) -> String:
	var tried: Dictionary = sample(state)
	return line("fix_ask") % [hour_name(tried.hour), say(tried.screen), say(tried.high_by)]


static func vent_line(state: Dictionary) -> String:
	var found: Dictionary = room_at(state, vent_hour())
	return line("vent_line") % [say(found.room), say(found.u), say(found.screen)]


static func ends_line(state: Dictionary) -> String:
	var found: Dictionary = room_at(state, vent_hour())
	var since: int = 0
	while since < HOURS - 1 and room_at(state, since).room >= num("mister"):
		since += 1
	return line("ends_line") % [say(found.room - found.u), say(found.room + found.u), hour_name(since)]


static func wide_line(state: Dictionary) -> String:
	return line("wide_line") % say(room_at(state, HOURS - 1).stretch, 1)


## The certificate, once it is signed.
static func certificate_lines(state: Dictionary) -> Array[String]:
	var found: Dictionary = room_at(state, vent_hour())
	return [line("cert_points") % [SP811.integer(state.filed), say_error(error_at_point(state, POINTS[0])), say_error(error_at_point(state, POINTS[1])),
			say_error(error_at_point(state, POINTS[2])), say_u(), say(num("limit"), 1)],
		line("cert_night") % [say(found.room), say(found.u), say(found.screen)], line("cert_cause"), line("cert_kept")]


## What Dr. Lin or Kestrel says on later visits, one line a day, or "".
static func after_line(farm: Node, npc_id: String) -> String:
	if stage_of(farm) != "done":
		return ""
	var said: Array = DataManager.get_value(TABLE, "after/" + npc_id, [])
	return "" if said.is_empty() else str(said[posmod(GameClock.get_day_index() - int(farm.hygro_state.filed), said.size())])


# --- What the players do (host) -----------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	return line("not_ready") if stage_of(farm) == "" else ""


## The guard for a job that needs the case at `stage`. `early` says what is missing before it.
static func _at_stage(farm: Node, who: String, stage: String, early: String) -> String:
	const ORDER: Array[String] = ["ready", "open", "clues", "tied", "fixed", "named", "done"]
	var why: String = _guard(farm, who)
	if why != "":
		return why
	var here: int = ORDER.find(stage_of(farm))
	if here > ORDER.find(stage):
		return line("done_already")
	return line(early) if here < ORDER.find(stage) else ""


static func _done(farm: Node, said: String) -> Dictionary:
	farm.hygro_changed.emit()
	farm.hygro_quests()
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


static func open(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	if farm.hygro_state.opened:
		return _reply(true, line("opened_already"))
	farm.hygro_state.opened = true
	return _done(farm, line("open"))


## With all three found, whoever has the file turns the refusal over.
static func _found(farm: Node, said: String) -> Dictionary:
	var state: Dictionary = farm.hygro_state
	if state.door.is_empty() and state.lin and state.paper and state.points.size() == POINTS.size():
		var secret: Dictionary = ensure_secret(farm)
		if state.paper:  # A lost secret is drawn afresh, and then the file is read again.
			state.door = [roundi(secret.night[HOURS - 1] + secret.sling), state.log[HOURS - 1]]
			said += " " + line("door_found")
	return _done(farm, said)


## What Dr. Lin remembers ("lin"), or the file ("paper").
static func clue(farm: Node, who: String, id: String) -> Dictionary:
	var state: Dictionary = farm.hygro_state
	var why: String = _guard(farm, who)
	if why == "" and id not in CLUES:
		why = line("no_such")
	if why == "" and not state.opened:
		why = line("open_first")
	if why != "":
		return _reply(false, why)
	if state[id]:
		return _reply(true, line(id + "_again"))
	if id == "lin":
		state.lin = true
		return _found(farm, line("lin_reply"))
	if _no_time("paper"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	var secret: Dictionary = ensure_secret(farm)
	state.paper = true
	state.log = range(HOURS).map(func(hour: int) -> int: return reads_then(secret, hour))
	_spend("paper")
	return _found(farm, line("paper"))


## Why the farm's humidity chamber can't be used just now, or "".
static func chamber_problem(farm: Node) -> String:
	if farm.at_oirm.has(STANDARD):
		return line("gen_away")
	if farm.is_tagged(STANDARD):
		return TagOut.refusal(farm, STANDARD)
	var fault: String = farm.standard_problem(STANDARD)
	return line("gen_bad") % fault if fault != "" else ""


static func check(farm: Node, who: String, point: String) -> Dictionary:
	var state: Dictionary = farm.hygro_state
	var why: String = _guard(farm, who)
	if why == "" and point not in POINTS:
		why = line("no_such")
	if why == "" and not state.opened:
		why = line("open_first")
	if why != "":
		return _reply(false, why)
	# Two players may ask at once: the second gets the same reading and no time passes.
	if state.points.has(point):
		return _reply(true, point_line(state, point))
	why = chamber_problem(farm)
	if why == "" and _no_time("point"):
		why = farm.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	var secret: Dictionary = ensure_secret(farm)
	state.points[point] = reads_now(secret, point)
	_spend("point")
	return _found(farm, point_line(state, point))


static func tie(farm: Node, who: String, answer: String) -> Dictionary:
	var why: String = _at_stage(farm, who, "clues", "need_clues")
	if why == "" and answer not in TIES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if answer != RIGHT_TIE:
		return _wrong(farm, line("tie_hint_" + answer))
	farm.hygro_state.tied = true
	return _done(farm, tied_line(farm.hygro_state))


static func fix(farm: Node, who: String, way: String) -> Dictionary:
	var why: String = _at_stage(farm, who, "tied", "need_tie")
	if why == "" and way not in FIXES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if way != RIGHT_FIX:
		return _wrong(farm, line("fix_hint_" + way))
	if _no_time("correct"):
		return _reply(false, farm.NO_TIME_TONIGHT)
	farm.hygro_state.fixed = true
	_spend("correct")
	return _done(farm, line("fixed"))


static func name_cause(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.hygro_state
	var why: String = _at_stage(farm, who, "fixed", "need_fix")
	if why == "" and answer not in CAUSES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if answer != RIGHT_CAUSE:
		var hint: String = line("cause_hint_" + answer)
		if answer == "spiders":
			var vent: Dictionary = room_at(state, vent_hour())
			hint = hint % [say(vent.room), say(vent.u)]
		return _wrong(farm, hint)
	state.cause = answer
	return _done(farm, line("cause_said"))


## What would have caught it. The right answer signs the certificate and ends the case.
static func catch_it(farm: Node, who: String, answer: String) -> Dictionary:
	var state: Dictionary = farm.hygro_state
	var why: String = _at_stage(farm, who, "named", "need_cause")
	if why == "" and answer not in CATCHES:
		why = line("no_such")
	if why != "":
		return _reply(false, why)
	if answer != RIGHT_CATCH:
		var hint: String = line("catch_hint_" + answer)
		return _wrong(farm, hint % [say_error(error_at_point(state, POINTS[2])), say(num("limit"), 1)] if answer == "wet" else hint)
	state.filed = GameClock.get_day_index()
	state.by = who
	for player: String in farm.players_present():
		var own: Dictionary = NpcMoods.bond(farm, "lin", player, true)
		own.friendship = clampi(int(own.friendship) + int(DataManager.get_number(TABLE, "trust", 0.0)), 0, 100)
	farm.npc_moods_changed.emit()
	farm.post_phone(line("kestrel_phone"))
	return _done(farm, line("caught"))


# --- Saves and sync -----------------------------------------------------------------

static func _num(value: Variant, most: float = 100.0) -> bool:
	return (value is float or value is int) and is_finite(float(value)) and absf(float(value)) <= most


static func _whole_pct(value: Variant) -> bool:
	return value is int and value >= 0 and value <= 100


## Why a saved or synced state can't be used, or "".
static func problem(raw: Variant) -> String:
	const BAD: String = "'hygro_state' is not valid."
	if not raw is Dictionary or raw.size() != KEYS.size():
		return BAD
	for key: Variant in raw:
		if not key is String or key not in KEYS:
			return BAD
	for key: String in ["opened", "lin", "paper", "tied", "fixed"]:
		if not raw[key] is bool:
			return BAD
	if not raw.points is Dictionary or not raw.log is Array or not raw.door is Array or not raw.cause is String \
			or not raw.filed is int or not raw.by is String:
		return BAD
	for point: Variant in raw.points:
		if not point is String or point not in POINTS or not _num(raw.points[point]):
			return BAD
	if raw.log.size() != (HOURS if raw.paper else 0) or not raw.log.all(_whole_pct) \
			or raw.door.size() not in [0, 2] or not raw.door.all(_whole_pct):
		return BAD
	if not raw.opened and (raw.lin or raw.paper or not raw.points.is_empty()):
		return BAD
	var all_found: bool = raw.lin and raw.paper and raw.points.size() == POINTS.size()
	if all_found == raw.door.is_empty():
		return BAD
	# The corrected log divides by how far the readings are apart.
	if all_found and not (raw.points[POINTS[0]] < raw.points[POINTS[1]] and raw.points[POINTS[1]] < raw.points[POINTS[2]]):
		return BAD
	if (raw.tied and not all_found) or (raw.fixed and not raw.tied) or raw.cause not in ["", RIGHT_CAUSE] or (raw.cause != "" and not raw.fixed):
		return BAD
	if raw.filed == -1:
		return "" if raw.by == "" else BAD
	return "" if raw.cause != "" and raw.by != "" and raw.filed >= 1 and raw.filed <= DAY_MAX else BAD


static func secret_problem(raw: Variant) -> String:
	const BAD: String = "'hygro_secret' is not valid."
	if not raw is Dictionary:
		return BAD
	if raw.is_empty():
		return ""
	if raw.size() != 5 or not _num(raw.get("shift")) or not _num(raw.get("sling")):
		return BAD
	for key: String in ["now", "noise", "night"]:
		var held: Variant = raw.get(key)
		if not held is Array or held.size() != (HOURS if key == "night" else POINTS.size()) \
				or not held.all(func(value: Variant) -> bool: return _num(value)):
			return BAD
	return ""
