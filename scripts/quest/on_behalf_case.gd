class_name OnBehalfCase
extends RefCounted
## On Behalf Of (slice 440). The colony's own rover, scale and door are still wrong after Certainty
## Plus folded, and its caretaker asks the lab to measure them.
##
## It lives in CertaintyCase's state under KEY, and is absent until a morning after the fold, so an
## older save that is past it gets the call on its next morning, and nobody gets it twice:
##   day      the morning she came
##   heard    somebody took it on. Until then she waits MORNINGS mornings, then tidies up
##   ref      what the work rests on: "" (nothing yet), "sent" (the colony's tin is at OIRM until the
##            morning `back`), "tin" (back and in date) or "lab" (the lab's own standards)
##   scale, door, rover   how many steps of each stop are done
##   scale_on what the scale was finished against, "tin" or "lab": its as-left uncertainty stays that one's
##   label    what goes where the last green sticker was; done, the day it did; tidied, the day she gave up
## The stops go in any order, and may come before the reference: the last step of one that rests on
## nothing says so, and the stop starts again. A new reference starts every half-done stop again too, so the
## readings of one stop never mix two. Only the host moves the state. It reads the lab's
## standards and never touches them. Numbers and lines: data/on_behalf.json.

const TABLE: StringName = &"on_behalf"
const KEY: String = "on_behalf"
const QUEST: String = "on_behalf_of"
const KEYS: Array[String] = ["day", "heard", "ref", "back", "scale", "door", "rover", "scale_on", "label", "done", "tidied"]
const STOPS: Dictionary[String, int] = { "scale": 3, "door": 2, "rover": 2 }
const REFS: Array[String] = ["", "sent", "tin", "lab"]
const REF_PICKS: Array[String] = ["tin", "send", "lab"]
const LABELS: Array[String] = ["plain", "warm", "dry"]
## What do_step does with the caretaker; the others are STOPS.
const TALKS: Array[String] = ["hear", "ref", "label"]
const MASS: String = "reference_mass_set"
const TABLE_ID: String = "rotary_table"
const REACH_M: float = 2.6
const REACH_DOOR_M: float = 3.2
const REACH_ROVER_M: float = 4.2  # From the middle of where it drives.
const DEFAULTS: Dictionary = { "MORNINGS": 14.0, "OIRM_DAYS": 2.0, "WRONG_H": 0.5, "MASS_KG": 5.0, "FOUND_KG": 5.42, "U_KG": 0.002,
	"SCALE_TOL_KG": 0.03, "SCALE_RES_KG": 0.001, "ANGLE_RES_DEG": 0.1, "PLATE_KG": 5.0, "PLATE_SET_KG": 20.0, "ANGLE_DEG": 10.0, "ANGLE_TOL_DEG": 1.0, "OFFSET_DEG": 12.0 }


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, "model/" + key, DEFAULTS[key])


## A line with its {tokens} filled.
static func line(farm: Node, key: String, more: Dictionary = {}) -> String:
	return str(DataManager.get_value(TABLE, key, "")).format(words(farm)).format(more)


static func lines(farm: Node, key: String, more: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	for part: Variant in DataManager.get_value(TABLE, key, []):
		out.append(str(part).format(words(farm)).format(more))
	return out


static func words(farm: Node) -> Dictionary:
	var kg: Callable = func(value: float) -> String: return SP811.number(value, 3)
	var tenth: Callable = func(value: float) -> String: return SP811.number(value, 1)
	return { "mass": kg.call(num("MASS_KG")), "found": kg.call(num("FOUND_KG")), "high": kg.call(num("FOUND_KG") - num("MASS_KG")),
		"double": kg.call(2.0 * num("FOUND_KG") - num("MASS_KG")), "cert_u": kg.call(num("U_KG")), "u": kg.call(as_left_u(farm)), "empty": tenth.call(0.0),
		"plate": tenth.call(num("PLATE_KG")), "setting": SP811.number(num("PLATE_SET_KG"), 0), "at0": tenth.call(0.0),
		"at1": tenth.call(num("ANGLE_DEG")), "r0": tenth.call(num("OFFSET_DEG")), "r1": tenth.call(num("ANGLE_DEG") + num("OFFSET_DEG")),
		"offset": tenth.call(num("OFFSET_DEG")), "back": SP811.integer(int(state_of(farm).get("back", 0))) }


static func state_of(farm: Node) -> Dictionary:
	return farm.certainty_state.get(KEY, {})


## "" before the call; then offered, heard, referenced, worked, done; or tidied if nobody came.
static func stage_of(farm: Node) -> String:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		return ""
	if int(state.tidied) > 0:
		return "tidied"
	if int(state.done) > 0:
		return "done"
	if STOPS.keys().all(func(id: String) -> bool: return stop_done(farm, id)):
		return "worked"
	if str(state.ref) in ["tin", "lab"]:
		return "referenced"
	return "heard" if state.heard else "offered"


static func stop_done(farm: Node, id: String) -> bool:
	return int(state_of(farm).get(id, 0)) >= STOPS[id]


## The three stand on their plazas from the call on, for good once they are put right.
static func props_shown(farm: Node) -> bool:
	return stage_of(farm) not in ["", "tidied"]


## She stands at the airlock until the end of the day the label went on.
static func is_here(farm: Node, day: int) -> bool:
	return props_shown(farm) and (stage_of(farm) != "done" or day <= int(state_of(farm).done))


# --- Mornings (host) --------------------------------------------------------------------

static func dawn(farm: Node, day: int) -> void:
	var state: Dictionary = state_of(farm)
	if state.is_empty():
		if CollapseCase.stage_of(farm) != "folded" or day <= int(farm.certainty_state[CollapseCase.KEY].folded) or farm._everyone_away():
			return
		farm.certainty_state[KEY] = { "day": day, "heard": false, "ref": "", "back": 0, "scale": 0, "door": 0, "rover": 0, "scale_on": "", "label": "", "done": 0, "tidied": 0 }
		farm.post_phone(line(farm, "call"))
	elif stage_of(farm) == "offered" and day >= int(state.day) + int(num("MORNINGS")):
		state.tidied = day
		farm.post_phone(line(farm, "call_tidied"))
	elif state.ref == "sent" and day >= int(state.back):
		state.ref = "tin"
		state.back = 0
		farm.post_phone(line(farm, "tin_back"))
	elif stage_of(farm) != "done" or day != int(state.done) + 1:
		return
	farm.certainty_changed.emit()  # Also the morning after the end, when she has gone home.


# --- What it rests on ---------------------------------------------------------------------

## The bench's own budget (CalUncertainty) for the scale or the rover's angle against a standard.
static func budget(standard: DriftingSensor, angle: bool = false) -> Dictionary:
	var checked := DriftingSensor.new()
	checked.mpe = num("ANGLE_TOL_DEG" if angle else "SCALE_TOL_KG")
	checked.resolution = num("ANGLE_RES_DEG" if angle else "SCALE_RES_KG")
	return CalUncertainty.budget(checked, standard)


## The scale's expanded uncertainty as it is left, by what it was measured against: the lab's set may
## be anywhere inside its limits, the tin's mass has just had its value from OIRM.
static func as_left_u(farm: Node) -> float:
	var state: Dictionary = state_of(farm)
	var against: String = str(state.get("scale_on", ""))
	if (against if against != "" else str(state.get("ref", ""))) == "lab":
		return budget(DriftingSensor.from_config(MASS)).expanded_uncertainty
	var tin := DriftingSensor.new()
	tin.mpe = 0.0
	tin.certificate_uncertainty = num("U_KG")
	return budget(tin).expanded_uncertainty


## How many times better than what it has to check a standard of the lab's is.
static func tur(farm: Node, id: String) -> float:
	return budget(DriftingSensor.from_config(id), id == TABLE_ID).tur if farm.get_sensor(id) != null else 0.0


## Why the lab's own standards can't carry this today, in plain words, or "".
static func lab_problem(farm: Node) -> String:
	for id: String in [MASS, TABLE_ID]:
		var named: Dictionary = { "name": farm.instrument_name(id, true) }
		if not farm.owned_standards.has(id):
			return line(farm, "lab_missing", named)
		var found: Dictionary = RecoveryChain.trouble(farm, id)
		if not found.is_empty():
			return line(farm, "lab_fault", { "name": farm.instrument_name(found.id, true), "why": found.why })
		if tur(farm, id) < CalUncertainty.tur_clean():
			return line(farm, "lab_tur", { "name": named.name, "tur": SP811.number(tur(farm, id), 1), "floor": SP811.number(CalUncertainty.tur_clean(), 0) })
	return ""


## The choice of reference is open: nothing chosen, the tin away, or the lab's own fell out since.
static func ref_open(farm: Node) -> bool:
	var state: Dictionary = state_of(farm)
	return stage_of(farm) not in ["", "tidied", "done", "worked", "offered"] and (state.ref in ["", "sent"] or state.ref == "lab" and lab_problem(farm) != "")


# --- Where ----------------------------------------------------------------------------------

static func spot(farm: Node, id: String) -> Vector2:
	match id:
		"scale":
			return WonkyColony.SCALE_AT
		"door":
			return WonkyColony.DOOR_AT
		"rover":
			return WonkyColony.ROVER_AT
	return CollapseCase.spot(farm)


## Where a pinned quest points: the caretaker, or the first stop that is not done.
static func next_spot(farm: Node) -> Vector2:
	if stage_of(farm) == "referenced" and not ref_open(farm):
		for id: String in STOPS:
			if not stop_done(farm, id):
				return spot(farm, id)
	return spot(farm, "")


static func reach_problem(farm: Node, who: String, id: String, slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line(farm, "on_foot")
	var reach: float = { "door": REACH_DOOR_M, "rover": REACH_ROVER_M }.get(id, REACH_M)
	return line(farm, "too_far") if at.distance_to(spot(farm, id)) > reach + slack else ""


# --- Doing it -------------------------------------------------------------------------------

## The step of a stop that is open now, as the data has it, or {}.
static func step_now(farm: Node, id: String) -> Dictionary:
	var steps: Array = DataManager.get_value(TABLE, "stops/%s/steps" % id, [])
	var at: int = int(state_of(farm).get(id, 0))
	return steps[at] if at < mini(steps.size(), STOPS[id]) else {}


## `job`: one of TALKS or STOPS. `step`: how many steps of that stop the player's screen showed (0
## for a talk), so of two players at one stop only the first moves it. `pick`: the option's id.
static func do_step(farm: Node, who: String, job: String, step: int, pick: String) -> Dictionary:
	if FarmCommands.guest:
		return _no(line(farm, "not_host"))
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return _no(line(farm, "players_only"))
	if job not in TALKS and not STOPS.has(job):
		return _no(line(farm, "bad_pick"))
	if stage_of(farm) in ["", "tidied", "done"]:
		return _no(line(farm, "not_now"))
	var far: String = reach_problem(farm, who, job, 1.0)
	if far != "":
		return _no(far)
	if STOPS.has(job):
		return _stop(farm, job, step, pick)
	if step != 0:
		return _no(line(farm, "bad_pick"))
	var state: Dictionary = state_of(farm)
	match job:
		"hear":
			if pick != "":
				return _no(line(farm, "bad_pick"))
			if state.heard:
				return _no(line(farm, "moved_on"))
			state.heard = true
			return _yes(farm, line(farm, "did_hear"))
		"ref":
			return _reference(farm, state, pick)
	if pick not in LABELS:
		return _no(line(farm, "bad_pick"))
	if stage_of(farm) != "worked":
		return _no(line(farm, "not_now"))
	state.label = pick
	state.done = GameClock.get_day_index()
	return _yes(farm, line(farm, "did_label"))


static func _reference(farm: Node, state: Dictionary, pick: String) -> Dictionary:
	if pick not in REF_PICKS:
		return _no(line(farm, "bad_pick"))
	if not ref_open(farm):
		return _no(line(farm, "not_now" if not state.heard else "moved_on"))
	if state.ref == "sent" and pick != "lab":
		return _no(line(farm, "ref_sent_already"))
	if pick == "tin":
		return _wrong(farm, line(farm, "ref_tin"))
	if pick == "send":
		state.ref = "sent"
		state.back = GameClock.get_day_index() + maxi(int(num("OIRM_DAYS")), 1)
		var again: String = _start_again(farm, state)
		return _yes(farm, line(farm, "ref_send") + again)
	var why: String = lab_problem(farm)
	if why != "":
		return _no(why)
	state.ref = "lab"
	state.back = 0
	var retake: String = _start_again(farm, state)
	return _yes(farm, line(farm, "ref_lab", { "mass_set": farm.instrument_name(MASS, true), "table": farm.instrument_name(TABLE_ID, true),
		"tur_mass": SP811.number(tur(farm, MASS), 1), "tur_angle": SP811.number(tur(farm, TABLE_ID), 1) }) + retake)


## The reference has changed: what was read against the old one is read again. The words for it, or "".
static func _start_again(farm: Node, state: Dictionary) -> String:
	var begun: Array = STOPS.keys().filter(func(id: String) -> bool: return state[id] > 0 and not stop_done(farm, id))
	for id: String in begun:
		state[id] = 0
	return "" if begun.is_empty() else " " + line(farm, "retake")


static func _stop(farm: Node, id: String, step: int, pick: String) -> Dictionary:
	var state: Dictionary = state_of(farm)
	var now: Dictionary = step_now(farm, id)
	if step != int(state[id]) or now.is_empty():
		return _no(line(farm, "moved_on"))
	if not (now.options as Dictionary).has(pick):
		return _no(line(farm, "bad_pick"))
	if state.ref == "sent":
		return _no(line(farm, "wait_tin"))
	if state.ref == "lab":
		var why: String = lab_problem(farm)
		if why != "":
			return _no(why)
	var said: String = str(now.options[pick].said).format(words(farm))
	if pick != now.right:
		return _wrong(farm, said)
	if state.ref == "" and step == STOPS[id] - 1:
		return _wrong(farm, line(farm, "hollow"), id)
	state.heard = true
	state[id] = step + 1
	if id == "scale" and stop_done(farm, id):
		state.scale_on = state.ref
	return _yes(farm, said)


## Kind, exact, and WRONG_H of the day. `again`: the stop that starts over.
static func _wrong(farm: Node, said: String, again: String = "") -> Dictionary:
	var part: float = num("WRONG_H") / GameClock.HOURS_PER_DAY
	if GameClock.waits_within(part):
		return _no(farm.NO_TIME_TONIGHT)
	if again != "":
		state_of(farm)[again] = 0
		_changed(farm)
	GameClock.advance(part)
	return _no(said)


static func _no(said: String) -> Dictionary:
	return CertaintyCase._reply(false, said)


static func _yes(farm: Node, said: String) -> Dictionary:
	_changed(farm)
	return CertaintyCase._reply(true, said)


static func _changed(farm: Node) -> void:
	farm.certainty_changed.emit()
	farm.certainty_quests()


# --- What is left of it -----------------------------------------------------------------------

## What a prop's `key` (name, mark or text) says since the call, or "" while it isn't ours.
static func prop_word(farm: Node, id: String, key: String) -> String:
	if not props_shown(farm):
		return ""
	if id == "dot":  # She is talked to; from too far off, that is what there is to say.
		return line(farm, "who") if key == "name" else reach_problem(farm, farm.local_player_id, "") if key == "text" else ""
	if key == "text":
		key = "done" if stop_done(farm, id) else "out"
	return line(farm, "stops/%s/%s" % [id, key])


## The stamp for the certificate wall, { title, day }, or {}.
static func wall(farm: Node) -> Dictionary:
	if stage_of(farm) != "done":
		return {}
	var day: int = int(state_of(farm).done)
	return { "title": line(farm, "wall", { "day": SP811.integer(day) }), "day": day }


# --- Saves --------------------------------------------------------------------------------------

## True if a saved `on_behalf` can be, in a certainty_state that is right without it.
static func is_ok(raw: Variant, certainty: Dictionary) -> bool:
	if not raw is Dictionary or raw.size() != KEYS.size() or not raw.has_all(KEYS) or not certainty.has(CollapseCase.KEY):
		return false
	var folded: int = certainty[CollapseCase.KEY].folded
	if folded <= 0 or not CollapseCase._day_ok(raw.day, folded + 1) or not raw.heard is bool:
		return false
	if not raw.ref is String or raw.ref not in REFS or not raw.label is String or raw.label != "" and raw.label not in LABELS:
		return false
	for key: String in ["back", "done", "tidied"]:
		if not raw[key] is int or raw[key] != 0 and not CollapseCase._day_ok(raw[key], raw.day):
			return false
	var begun: bool = raw.ref != ""
	var all_done: bool = true
	for id: String in STOPS:
		if not raw[id] is int or raw[id] < 0 or raw[id] > STOPS[id] or raw[id] == STOPS[id] and raw.ref == "":
			return false
		begun = begun or raw[id] > 0
		all_done = all_done and raw[id] == STOPS[id]
	if not raw.scale_on is String or raw.scale_on not in (["tin", "lab"] if raw.scale == STOPS.scale else [""]) or raw.scale_on == "tin" and raw.ref != "tin":
		return false  # Once the tin is back, it stays the reference.
	if (raw.ref == "sent") != (raw.back > 0) or begun and not raw.heard or raw.tidied > 0 and raw.heard:
		return false
	return (raw.label != "") == (raw.done > 0) and (raw.done == 0 or all_done)
