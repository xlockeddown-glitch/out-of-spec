class_name ClaimCase
extends RefCounted
## The Marmalade Patch, Roz Tandy's claim (slice 381). The rules only: GameState keeps
## the state and the secret and calls these. Every number here is [PLACEHOLDER].

const TABLE: StringName = &"claim_case"

## Where things are on the map, (x, z): x is east, z is south.
const CENTER := Vector2(-90.0, 78.0)
const ROVER_AT := Vector2(-93.0, 81.0)  # Roz's stuck rover, in the puddle
const PUDDLE_AT := Vector2(-93.0, 81.0)
const PUDDLE_W: float = 5.0
const BOARD_AT := Vector2(-89.0, 73.0)  # Clear of Roz and the rover as the camera sees them
const ROZ_AT := Vector2(-88.5, 77.5)
const FLAG_AT := Vector2(-97.0, 76.0)
const MARK_AT := Vector2(-84.0, 73.0)
## The check post: 18 m from the mark on a painted 300.0 deg.
const POST_BEARING: float = 300.0
const POST_DIST: float = 18.0
const POST_AT := Vector2(-99.588457, 64.0)
## The props stand in CENTER +- FOOTPRINT, and a POST_SQUARE square at the post.
const FOOTPRINT := Vector2(10.0, 9.0)
const POST_SQUARE: float = 2.0
## Where the farm is, for the phone call's bearing and distance.
const FARM_AT := Vector2.ZERO

const ROZ_TALK_M: float = 4.0
const SCOOP_M: float = 4.0
const BOARD_M: float = 3.0
const FIELD_M: float = 32.0
const MARK_M: float = 3.0
const LINE_SAME_M: float = 6.0
const MIN_ANGLE_DEG: float = 15.0
const PLANT_M: float = 1.5
const PULL_M: float = 2.0
const GOOD_M: float = 0.75
const MIXED_DEG: float = 0.5
const SHALLOW_M: float = GOOD_M
const INVITE_DAY: int = 4

## The seams: SEAM_MIN to SEAM_MAX from CENTER, SEAM_APART apart, SEAM_CLEAR off the props.
const SEAM_COUNT: int = 3
const SEAM_MIN: float = 10.0
const SEAM_MAX: float = 24.0
const SEAM_APART: float = 12.0
const SEAM_CLEAR: float = 3.0
const MAP_EDGE: float = 116.0
const HOOK_MIN: float = 0.18
const HOOK_MAX: float = 0.42
const WAX_MIN: float = 1.2
const WAX_MAX: float = 2.6
const KG_STEP: float = 0.01

const HOOKS: Array[String] = ["empty", "tin"]
const WEIGH_KINDS: Array[String] = ["shown", "minus", "plus"]
const RIGHT_WEIGH: String = "minus"
const CAUSES: Array[String] = ["planted", "mixed", "shallow", "encoder"]
const STAGES: Array[String] = ["", "called", "met", "scooped", "weighed", "lined", "staked"]
const QUESTS: Array[String] = ["something_orange", "two_lines_and_a_stake", "first_barrel", "door_grease", GroundfallCase.QUEST, SticksCase.QUEST, RingCase.QUEST, RingCase.STAY_QUEST, BridgeCase.QUEST, BridgeCase.CHOICE_QUEST, VoteCase.QUEST,
	QuietCase.QUEST, QuietCase.METER_QUEST, BedsCase.QUEST]


static func clean() -> Dictionary:
	return { "called": false, "met": false, "scooped": false, "hook": [], "readings": {}, "weighed": false,
		"lines": [], "stake": {}, "tries": 0 }


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


## "", called, met, scooped, weighed, lined or staked. Each step only ever turns on,
## so the stage never goes back: a pulled bad stake leaves the lines, and a good
## stake is never cleared.
static func stage(state: Dictionary) -> String:
	if not (state.get("stake", {}) as Dictionary).is_empty() and bool(state.stake.get("good", false)):
		return "staked"
	if not (state.get("lines", []) as Array).is_empty():
		return "lined"
	for key: String in ["weighed", "scooped", "met", "called"]:
		if bool(state.get(key, false)):
			return key
	return ""


static func is_good(state: Dictionary) -> bool:
	return stage(state) == "staked"


# --- Geometry -----------------------------------------------------------------

static func _v(pair: Variant) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


static func _pair(at: Vector2) -> Array:
	return [at.x, at.y]


static func _wrap(deg: float) -> float:
	return fposmod(deg + 180.0, 360.0) - 180.0


## The angle the two lines meet at, folded to 0 to 90 deg; 0 for fewer than two.
static func crossing_angle_deg(lines: Array) -> float:
	if lines.size() < 2:
		return 0.0
	var a: Vector2 = OrePocket.way(float(lines[0].bearing))
	var b: Vector2 = OrePocket.way(float(lines[1].bearing))
	return rad_to_deg(acos(clampf(absf(a.dot(b)), 0.0, 1.0)))


## Where the two lines cross, or Vector2.INF when they don't: fewer than two, under
## MIN_ANGLE_DEG apart, or crossing behind a shooting spot.
static func crossing(lines: Array) -> Vector2:
	if lines.size() < 2 or crossing_angle_deg(lines) < MIN_ANGLE_DEG:
		return Vector2.INF
	var p1: Vector2 = _v(lines[0].from)
	var p2: Vector2 = _v(lines[1].from)
	var d1: Vector2 = OrePocket.way(float(lines[0].bearing))
	var d2: Vector2 = OrePocket.way(float(lines[1].bearing))
	var den: float = d1.cross(d2)
	if absf(den) < 1e-9:
		return Vector2.INF
	var gap: Vector2 = p2 - p1
	var t1: float = gap.cross(d2) / den
	var t2: float = gap.cross(d1) / den
	if t1 <= 0.0 or t2 <= 0.0:
		return Vector2.INF
	return p1 + d1 * t1


## A bearing as 0 up to 360. fposmod gives 360 itself for a hair under 0.
static func turn(bearing: float) -> float:
	var out: float = fposmod(bearing, 360.0)
	return 0.0 if out >= 360.0 else out


static func crosses(at: Vector2) -> bool:
	return at.is_finite()


## A line's own encoder error: its bearing less the true one to the seam.
static func line_error(row: Dictionary, seam: Vector2) -> float:
	return _wrap(float(row.bearing) - OrePocket.bearing_deg(_v(row.from), seam))


## How far out (m) these two lines would put the crossing if they met at 90 degrees.
static func square_miss(lines: Array, seam: Vector2) -> float:
	var out := Vector2.ZERO
	for i: int in 2:
		out[i] = _v(lines[i].from).distance_to(seam) * sin(deg_to_rad(line_error(lines[i], seam)))
	return out.length()


## { miss, cause, good }: how far the stake is from the seam and, if it is out, why,
## the first of planted, mixed, shallow and encoder that holds. "planted" when the
## crossing itself was good enough; "shallow" only when wider lines would have been.
static func judge(stake: Vector2, lines: Array, seam: Vector2) -> Dictionary:
	var miss: float = stake.distance_to(seam)
	if miss <= GOOD_M:
		return { "miss": miss, "cause": "", "good": true }
	var cross: Vector2 = crossing(lines)
	var cause: String = "encoder"
	if not crosses(cross):
		cause = "planted"
	else:
		var off: float = cross.distance_to(seam)
		if off <= GOOD_M or stake.distance_to(cross) > off:
			cause = "planted"
		elif absf(_wrap(line_error(lines[0], seam) - line_error(lines[1], seam))) > MIXED_DEG:
			cause = "mixed"
		elif square_miss(lines, seam) <= SHALLOW_M:
			cause = "shallow"
	return { "miss": miss, "cause": cause, "good": false }


## "seam" (a bearing to the seam), "post" (the check post) or "": what V reads from a
## rover stopped at `at`. The post comes first at the mark.
static func survey_kind(state: Dictionary, at: Vector2) -> String:
	if bool(state.met) and at.distance_to(MARK_AT) <= MARK_M:
		return "post"
	if bool(state.weighed) and not is_good(state) and at.distance_to(CENTER) <= FIELD_M:
		return "seam"
	return ""


static func in_footprint(at: Vector2, grow: float = 0.0) -> bool:
	var d: Vector2 = (at - CENTER).abs()
	if d.x <= FOOTPRINT.x + grow and d.y <= FOOTPRINT.y + grow:
		return true
	var p: Vector2 = (at - POST_AT).abs()
	return p.x <= POST_SQUARE * 0.5 + grow and p.y <= POST_SQUARE * 0.5 + grow


# --- The secret ---------------------------------------------------------------

static func _kg(value: float) -> float:
	return snappedf(value, KG_STEP)


static func _seam_ok(at: Vector2, seams: Array) -> bool:
	var r: float = at.distance_to(CENTER)
	if r < SEAM_MIN or r > SEAM_MAX or in_footprint(at, SEAM_CLEAR):
		return false
	if absf(at.x) >= MAP_EDGE or absf(at.y) >= MAP_EDGE:
		return false
	for other: Variant in seams:
		if at.distance_to(_v(other)) < SEAM_APART:
			return false
	return true


## The host's secret for a seed: three seams, the hook's offset and the wax.
## New seams keep off the ground too near the river, the lake or the wash. The
## check is here and not in _seam_ok, which also judges older saves' wet seams.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:seam" % seed_value)
	var seams: Array = []
	var tries: int = 0
	while seams.size() < SEAM_COUNT and tries < 20000:
		tries += 1
		var at: Vector2 = CENTER + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(SEAM_MIN, SEAM_MAX)
		if _seam_ok(at, seams) and not Terrain.is_near_water(Terrain.cell_at(at)):
			seams.append(_pair(at))
	var sign_value: float = 1.0 if rng.randf() < 0.5 else -1.0
	return { "seams": seams, "hook_offset_kg": _kg(sign_value * rng.randf_range(HOOK_MIN, HOOK_MAX)),
		"wax_kg": _kg(rng.randf_range(WAX_MIN, WAX_MAX)) }


## A seed for a quest secret. The world seed goes to guests, so this mixes in host-only
## randomness (slices 393 and 398). The salt is never stored; save what is drawn from it.
## A generator of its own: the shared one may have been seeded.
static func host_salted(world_seed: int) -> int:
	var host_dice := RandomNumberGenerator.new()
	host_dice.randomize()
	return hash([world_seed, host_dice.randi()])


## The host draws it the first time it is needed. A guest never has one.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.claim_secret as Dictionary).is_empty():
		var state: Dictionary = farm.claim_state
		# A claim already measured with no secret is from a damaged save: give back the draw by
		# seed alone, which older farms had, not a new answer.
		var begun: bool = not (state.hook as Array).is_empty() or not (state.lines as Array).is_empty() \
				or not (state.stake as Dictionary).is_empty() or int(state.tries) > 0
		farm.claim_secret = draw_secret(farm.world_seed if begun else host_salted(farm.world_seed))
	return farm.claim_secret


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'claim_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	if secret.size() != 3 or not secret.get("seams") is Array or not _num(secret.get("hook_offset_kg")) \
			or not _num(secret.get("wax_kg")):
		return "'claim_secret' has the wrong keys or types."
	var seams: Array = []
	for at: Variant in secret.seams:
		if not _is_pair(at) or not _seam_ok(_v(at), seams):
			return "'claim_secret' has a seam out of place."
		seams.append(at)
	if seams.size() != SEAM_COUNT:
		return "'claim_secret' does not have three seams."
	var hook: float = absf(float(secret.hook_offset_kg))
	if hook < HOOK_MIN - 1e-6 or hook > HOOK_MAX + 1e-6 or float(secret.wax_kg) <= 0.0:
		return "'claim_secret' has a bad hook or wax."
	return ""


# --- What everyone may see ----------------------------------------------------

static func invitation() -> String:
	return line("phone_call") % [SP811.number(OrePocket.bearing_deg(FARM_AT, CENTER), 0),
		SP811.number(FARM_AT.distance_to(CENTER), 0)]


static func invite(farm: Node) -> void:
	var state: Dictionary = farm.claim_state
	if FarmCommands.guest or bool(state.called) or bool(state.met):
		return
	state.called = true
	farm.post_phone(invitation())
	farm.claim_changed.emit()


static func is_invitation(text: String) -> bool:
	return text == invitation()


## The three weigh buttons, in the farm's fixed order: [{ kind, kg }].
static func weigh_options(state: Dictionary, seed_value: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var readings: Dictionary = state.readings
	if not readings.has("empty") or not readings.has("tin"):
		return out
	var kinds: Array[String] = WEIGH_KINDS.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:weigh" % seed_value)
	for i: int in range(kinds.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var keep: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = keep
	var empty: float = float(readings.empty)
	var tin: float = float(readings.tin)
	for kind: String in kinds:
		var kg: float = tin
		if kind == "minus":
			kg = tin - empty
		elif kind == "plus":
			kg = tin + empty
		out.append({ "kind": kind, "kg": _kg(kg) })
	return out


## Roz's line about a stake: the miss and why, and the check post for the encoder.
static func stake_line(stake: Dictionary) -> String:
	if stake.is_empty():
		return ""
	var miss: String = SP811.number(float(stake.miss), 1)
	if bool(stake.good):
		return line("stake_good") % miss
	var said: String = line("stake_off") % [miss, line("cause_" + str(stake.cause))]
	if str(stake.cause) in ["encoder", "mixed"]:
		said += " " + line("try_post")
	return said


## Everything the board and Roz may show, from the shared state alone.
static func board_view(farm: Node) -> Dictionary:
	var state: Dictionary = farm.claim_state
	var lines: Array = state.lines
	var cross: Vector2 = crossing(lines)
	var view: Dictionary = { "stage": stage(state), "readings": state.readings.duplicate(),
		"weigh": weigh_options(state, farm.world_seed), "weighed": state.weighed,
		"lines": lines.duplicate(true), "crosses": crosses(cross), "crossing": _pair(cross) if crosses(cross) else [],
		"angle": crossing_angle_deg(lines), "stake": (state.stake as Dictionary).duplicate(true),
		"roz": stake_line(state.stake), "tries": state.tries, "seam": [], "true_bearings": [], "encoder": [] }
	if lines.size() == 2 and not crosses(cross):
		view.problem = line("no_cross")
	if is_good(state):
		view.seam = state.stake.seam
		view.true_bearings = state.stake.true_bearings
		var said: Array[String] = []
		for i: int in lines.size():
			var off: float = _wrap(float(lines[i].bearing) - float(state.stake.true_bearings[i]))
			said.append(line("encoder_read") % [SP811.number(absf(off), 1),
				line("clockwise") if off >= 0.0 else line("anticlockwise")])
		view.encoder = said
	return view


# --- The host's commands ------------------------------------------------------

static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who):
		return line("players_only")
	return ""


## Where the player stands on foot, or Vector2.INF.
static func foot_of(farm: Node, who: String) -> Vector2:
	var w: Node = farm._walkers()
	if not w.is_out_on_farm(who):
		return Vector2.INF
	var at: Vector3 = w.spot(w.out[who])
	return Vector2(at.x, at.z)


static func _near(farm: Node, who: String, spot: Vector2, reach: float) -> String:
	var at: Vector2 = foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(spot) > reach:
		return line("too_far")
	return ""


static func _changed(farm: Node) -> void:
	farm.claim_changed.emit()
	farm.claim_quests()


static func scoop(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.claim_state
	if why == "" and not bool(state.met):
		why = line("need_met")
	if why == "" and bool(state.scooped):
		why = line("scooped_already")
	if why == "":
		why = _near(farm, who, PUDDLE_AT, SCOOP_M)
	if why != "":
		return why
	state.scooped = true
	_changed(farm)
	return ""


static func hook(farm: Node, which: String, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.claim_state
	if why == "" and which not in HOOKS:
		why = line("no_such_reading")
	if why == "" and not bool(state.scooped):
		why = line("need_scooped")
	if why == "":
		why = _near(farm, who, BOARD_AT, BOARD_M)
	if why != "":
		return why
	if which in state.hook:
		return ""
	var secret: Dictionary = ensure_secret(farm)
	var offset: float = float(secret.hook_offset_kg)
	state.hook.append(which)
	state.readings[which] = _kg(offset if which == "empty" else float(secret.wax_kg) + offset)
	_changed(farm)
	return ""


## "" when right; the kind hint when wrong, which costs nothing.
static func weigh(farm: Node, index: int, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.claim_state
	if why == "" and bool(state.weighed):
		why = line("weighed_already")
	if why == "" and (state.hook as Array).size() < HOOKS.size():
		why = line("need_readings")
	if why == "":
		why = _near(farm, who, BOARD_AT, BOARD_M)
	if why != "":
		return why
	var options: Array[Dictionary] = weigh_options(state, farm.world_seed)
	if index < 0 or index >= options.size():
		return line("no_such_answer")
	if options[index].kind != RIGHT_WEIGH:
		return line("weigh_hint_" + str(options[index].kind))
	state.weighed = true
	_changed(farm)
	return ""


static func _refused(reason: String) -> Dictionary:
	return { "refused": true, "reason": reason }


## V from a stopped rover: a bearing to the seam, or the check post at the mark.
## { refused, reason } or { refused: false, kind, bearing, mpe, from, replaced, problem }.
static func survey(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _refused(why)
	var rover_id: String = farm.rover_for(who)
	if farm.rover_is_away(rover_id):
		return _refused("The rover is %s." % farm.rover_place_phrase())
	SaveGame.saving.emit()  # it says where it is
	if not farm.rover_transforms.has(rover_id):
		return _refused("The rover's place is not known.")
	var at3: Vector3 = farm.parked_rover_transform(rover_id).origin
	var at := Vector2(at3.x, at3.z)
	var state: Dictionary = farm.claim_state
	var kind: String = survey_kind(state, at)
	if kind == "":
		if at.distance_to(CENTER) <= FIELD_M and bool(state.met):
			return _refused(line("staked_already") if is_good(state) else line("need_weighed"))
		return _refused(line("nothing_to_sight"))
	why = TagOut.refusal(farm, farm.STEERING_ID)
	if why != "":
		return _refused(why)
	var sensor: DriftingSensor = farm.get_sensor(farm.STEERING_ID)
	why = OrePocket.problem(sensor)
	if why != "":
		return _refused(why)
	var aim: float = POST_BEARING
	if kind == "seam":
		aim = OrePocket.bearing_deg(at, _v(ensure_secret(farm).seams[0]))
	var bearing: float = aim + sensor.error
	if sensor.resolution > 0.0:
		bearing = snappedf(bearing, sensor.resolution)
	bearing = turn(bearing)
	# "lines" is how many there are now: a guest's own copy is older than this answer.
	var out: Dictionary = { "refused": false, "kind": kind, "bearing": bearing, "mpe": sensor.mpe,
		"from": _pair(at), "replaced": -1, "problem": "", "lines": (state.lines as Array).size() }
	if kind == "post":
		return out
	# The line from within LINE_SAME_M goes, or else the oldest once there are two.
	var lines: Array = state.lines
	var gone: int = -1
	for i: int in lines.size():
		if at.distance_to(_v(lines[i].from)) <= LINE_SAME_M:
			gone = i
			break
	if gone < 0 and lines.size() >= 2:
		gone = 0
	if gone >= 0:
		lines.remove_at(gone)
	out.replaced = gone
	lines.append({ "from": _pair(at), "bearing": bearing })
	out.lines = lines.size()
	if lines.size() == 2 and not crosses(crossing(lines)):
		out.problem = line("no_cross")
	_changed(farm)
	return out


static func post_line(bearing: float) -> String:
	return line("post_log") % [SP811.number(bearing, 1), SP811.number(POST_BEARING, 1)]


static func plant(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.claim_state
	var stake: Dictionary = state.stake
	if why == "" and not stake.is_empty():
		why = line("staked_already") if bool(stake.good) else line("pull_first")
	if why == "" and (state.lines as Array).size() < 2:
		why = line("need_lines")
	var cross: Vector2 = crossing(state.lines)
	if why == "" and not crosses(cross):
		why = line("no_cross")
	if why == "":
		why = _near(farm, who, cross, PLANT_M)
	if why != "":
		return why
	var at: Vector2 = foot_of(farm, who)
	var seam: Vector2 = _v(ensure_secret(farm).seams[0])
	var result: Dictionary = judge(at, state.lines, seam)
	var placed: Dictionary = { "at": _pair(at), "miss": result.miss, "cause": result.cause, "good": result.good }
	if result.good:
		placed.seam = _pair(seam)
		placed.true_bearings = (state.lines as Array).map(
			func(row: Dictionary) -> float: return OrePocket.bearing_deg(_v(row.from), seam))
	state.stake = placed
	state.tries = int(state.tries) + 1
	if not result.good:
		NpcMoods.event(farm, "stake_off", "", who, "roz")
	_changed(farm)
	return ""


static func pull(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.claim_state
	var stake: Dictionary = state.stake
	if why == "" and stake.is_empty():
		why = line("no_stake")
	if why == "" and bool(stake.good):
		why = line("staked_already")
	if why == "":
		why = _near(farm, who, _v(stake.at), PULL_M)
	if why != "":
		return why
	state.stake = {}
	_changed(farm)
	return ""


# --- Saves --------------------------------------------------------------------

static func _num(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _is_pair(value: Variant) -> bool:
	return value is Array and (value as Array).size() == 2 and _num(value[0]) and _num(value[1])


static func _line_problem(row: Variant) -> bool:
	if not row is Dictionary or (row as Dictionary).size() != 2 or not _is_pair(row.get("from")):
		return true
	var bearing: Variant = row.get("bearing")
	return not _num(bearing) or float(bearing) < 0.0 or float(bearing) >= 360.0


## "" or why a saved claim_state can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return "'claim_state' has the wrong keys or types."
	for key: Variant in raw:
		if not key is String or not blank.has(key):
			return "'claim_state' has the wrong keys or types."
		var want: int = typeof(blank[key])
		if want == TYPE_INT and not raw[key] is int or want != TYPE_INT and typeof(raw[key]) != want:
			return "'claim_state' has the wrong keys or types."
	var state: Dictionary = raw
	if bool(state.scooped) and not bool(state.met) or bool(state.weighed) and not bool(state.scooped):
		return "'claim_state' has steps out of order."
	var hooks: Array = state.hook
	if hooks.size() > HOOKS.size() or not hooks.is_empty() and not bool(state.scooped):
		return "'claim_state' has a bad hook."
	for which: Variant in hooks:
		if not which is String or which not in HOOKS or hooks.count(which) != 1:
			return "'claim_state' has a bad hook."
	var readings: Dictionary = state.readings
	if readings.size() != hooks.size():
		return "'claim_state' has bad readings."
	for which: Variant in readings:
		if not which in hooks or not _num(readings[which]):
			return "'claim_state' has bad readings."
	if bool(state.weighed) and hooks.size() != HOOKS.size():
		return "'claim_state' was weighed without both readings."
	var lines: Array = state.lines
	if lines.size() > 2 or not lines.is_empty() and not bool(state.weighed):
		return "'claim_state' has bad lines."
	for row: Variant in lines:
		if _line_problem(row):
			return "'claim_state' has bad lines."
	if int(state.tries) < 0:
		return "'claim_state' has bad tries."
	return _stake_problem(state)


static func _stake_problem(state: Dictionary) -> String:
	var stake: Dictionary = state.stake
	if stake.is_empty():
		return ""
	if (state.lines as Array).size() != 2 or int(state.tries) < 1:
		return "'claim_state' has a stake without two lines."
	var good: Variant = stake.get("good")
	var keys: int = 6 if good is bool and good else 4
	if stake.size() != keys or not _is_pair(stake.get("at")) or not _num(stake.get("miss")) \
			or not good is bool or not stake.get("cause") is String:
		return "'claim_state' has a bad stake."
	var miss: float = float(stake.miss)
	if miss < 0.0 or (miss <= GOOD_M) != bool(good):
		return "'claim_state' has a stake judged wrong."
	if bool(good):
		var bearings: Variant = stake.get("true_bearings")
		if stake.cause != "" or not _is_pair(stake.get("seam")) or not _is_pair(bearings):
			return "'claim_state' has a bad good stake."
	elif str(stake.cause) not in CAUSES:
		return "'claim_state' has a bad cause."
	return ""
