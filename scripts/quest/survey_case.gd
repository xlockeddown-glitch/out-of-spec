class_name SurveyCase
extends RefCounted
## Everybody's Map Is Wrong (slice 406): Orin's five old survey pins. Each cross is where
## the site map says a pin is. The player sights the four flagged ones, names the kind of
## error the arrows show, and digs for the fifth. Rules only: SurveyPins stands the props
## up, SurveyUI is the board. The numbers here are [PLACEHOLDER]; the lines are in the table.
##
## The host keeps where the pins really are (`survey_secret`). Everybody gets the readings.

const TABLE: StringName = &"survey_case"
const QUEST_ID: String = "everybodys_map_is_wrong"
const QUESTS: Array[String] = [QUEST_ID]
const TUNNELS: String = "lava_tubes"

## Where the map says the pins are, 1 to 5, as (x, z) from the middle of the farm. They sit
## in four different directions, so a stretched or turned map can't pass for a shifted one.
const CROSSES: Array[Vector2] = [
	Vector2(-100.0, -90.0), Vector2(72.0, -86.0), Vector2(-81.0, 100.0), Vector2(28.0, 96.0), Vector2(56.0, 84.0)]
const FLAGGED: Array[int] = [1, 2, 3, 4]
const BURIED: int = 5
const ROZ_PIN: int = 3  # the one nearest her claim
## How far each pin stands from its cross: 40 m, due east.
const SHIFT := Vector2(40.0, 0.0)

const PIN_SCATTER_M: float = 0.4
const ROZ_MIN_M: float = 24.0
const ROZ_MAX_M: float = 27.0
const ROZ_MIN_DEG: float = 262.0
const ROZ_MAX_DEG: float = 292.0
const SIGHT_M_ERROR: float = 1.0
const SIGHT_DEG_ERROR: float = 2.0
const READ_STEP: float = 0.1  # the scope reads to 0.1 m and 0.1°

const REACH_M: float = 4.0
const FOOT_M: float = 2.5
const DIG_REACH_M: float = 3.5
const DIG_BY_BOARD_M: float = 1.5  # a mark on the fifth cross itself: dig on it, read the board beside it
## A hole this wide finds anything inside it. Three good arrows are never worse than
## 0.4 + 0.4 + 1.8 m off, and an average with Roz's pin in it is at least 6.0 - 2.4 m off.
const HOLE_M: float = 3.0
const DIG_HOURS: float = 0.5
const HOLES_MAX: int = 6

const KINDS: Array[String] = ["scatter", "scale", "turn", "offset"]
const RIGHT_KIND: String = "offset"
const MISSES: Array[String] = ["scatter", "scale", "turn", "moved_pin"]
const STAGES: Array[String] = ["", "sighting", "sighted", "marked", "found", "told"]


static func clean() -> Dictionary:
	return { "sights": [], "feet": [], "left_out": [], "answer": {}, "holes": [], "miss": "", "tries": 0,
		"found": false, "told": false }


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, key, ""))


static func stage(state: Dictionary) -> String:
	if bool(state.told):
		return "told"
	if bool(state.found):
		return "found"
	if not (state.answer as Dictionary).is_empty():
		return "marked"
	var sights: Array = state.sights
	if sights.size() >= FLAGGED.size():
		return "sighted"
	return "" if sights.is_empty() else "sighting"


## Whether Orin has asked: the crosses are on the ground from then on.
static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func cross_at(pin: int) -> Vector2:
	return CROSSES[pin - 1]


static func sight_of(state: Dictionary, pin: int) -> Dictionary:
	for row: Dictionary in state.sights:
		if int(row.pin) == pin:
			return row
	return {}


## The arrow a reading draws, from the cross to the pin.
static func arrow(row: Dictionary) -> Vector2:
	return OrePocket.way(float(row.bearing)) * float(row.dist)


## Where a sighted pin stands, as measured.
static func pin_spot(row: Dictionary) -> Vector2:
	return cross_at(int(row.pin)) + arrow(row)


static func _v(pair: Variant) -> Vector2:
	return Vector2(float(pair[0]), float(pair[1]))


static func _pair(at: Vector2) -> Array:
	return [snappedf(at.x, 0.01), snappedf(at.y, 0.01)]


# --- What only the host knows ---------------------------------------------------

## Each pin's own small miss, and how far Roz put pin 3 back from its place.
static func draw_secret(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:survey" % seed_value)
	var pins: Array = []
	for i: int in CROSSES.size():
		pins.append(_pair(OrePocket.way(rng.randf_range(0.0, 360.0)) * rng.randf_range(0.0, PIN_SCATTER_M)))
	var moved: Vector2 = OrePocket.way(rng.randf_range(ROZ_MIN_DEG, ROZ_MAX_DEG)) * rng.randf_range(ROZ_MIN_M, ROZ_MAX_M)
	return { "pins": pins, "roz": _pair(moved) }


## A draw nobody can work out from the farm's seed, which guests know.
static func _salted(world_seed: int) -> int:
	var host_dice := RandomNumberGenerator.new()
	host_dice.randomize()
	return hash([world_seed, host_dice.randi()])


## The host draws it at the first sighting. A guest never has one. Readings with no secret
## are from a damaged save: a new draw suits them, since each reading keeps its own numbers.
static func ensure_secret(farm: Node) -> Dictionary:
	if FarmCommands.guest:
		return {}
	if (farm.survey_secret as Dictionary).is_empty():
		farm.survey_secret = draw_secret(_salted(farm.world_seed))
	return farm.survey_secret


## Host only: where a pin really is.
static func true_pin(secret: Dictionary, pin: int) -> Vector2:
	var at: Vector2 = cross_at(pin) + SHIFT + _v(secret.pins[pin - 1])
	return at + _v(secret.roz) if pin == ROZ_PIN else at


# --- The arithmetic -------------------------------------------------------------

## One look through the scope, with its own scatter: { pin, dist, bearing }.
static func read(pin: int, truth: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	var from: Vector2 = cross_at(pin)
	var dist: float = from.distance_to(truth) + rng.randf_range(-SIGHT_M_ERROR, SIGHT_M_ERROR)
	var bearing: float = OrePocket.bearing_deg(from, truth) + rng.randf_range(-SIGHT_DEG_ERROR, SIGHT_DEG_ERROR)
	bearing = fposmod(snappedf(bearing, READ_STEP), 360.0)
	return { "pin": pin, "dist": snappedf(dist, READ_STEP), "bearing": 0.0 if bearing >= 359.95 else bearing }


## The readings that count: all of them but the ones left out.
static func kept(state: Dictionary) -> Array:
	return (state.sights as Array).filter(func(row: Dictionary) -> bool: return int(row.pin) not in state.left_out)


static func mean_arrow(rows: Array) -> Vector2:
	var sum := Vector2.ZERO
	for row: Dictionary in rows:
		sum += arrow(row)
	return sum / maxf(1.0, rows.size())


## What this kind of error, fitted to the rows, says the miss is at `at`. A stretch and a
## turn are about the middle of the farm, where the map is pinned. Scatter says nothing.
static func predicted(kind: String, rows: Array, at: Vector2) -> Vector2:
	var size: float = 0.0
	var along: float = 0.0
	var across: float = 0.0
	for row: Dictionary in rows:
		var cross: Vector2 = cross_at(int(row.pin))
		size += cross.length_squared()
		along += cross.dot(arrow(row))
		across += cross.cross(arrow(row))
	match kind:
		"offset":
			return mean_arrow(rows)
		"scale":
			return at * (along / maxf(size, 1.0))
		"turn":
			return at.orthogonal() * -(across / maxf(size, 1.0))
	return Vector2.ZERO


## The spot this answer points at, and how far the readings stray from it: { at, radius }.
static func fit(kind: String, rows: Array) -> Dictionary:
	var worst: float = 0.0
	for row: Dictionary in rows:
		worst = maxf(worst, arrow(row).distance_to(predicted(kind, rows, cross_at(int(row.pin)))))
	var buried: Vector2 = cross_at(BURIED)
	return { "at": _pair(buried + predicted(kind, rows, buried)), "radius": snappedf(maxf(worst, HOLE_M), READ_STEP) }


# --- What everybody may see -----------------------------------------------------

static func reading_line(row: Dictionary) -> String:
	return line("reading") % [SP811.integer(int(row.pin)), SP811.number(float(row.dist), 1), SP811.number(float(row.bearing), 1)]


## What the board makes of the arrows so far.
static func verdict(state: Dictionary) -> String:
	var rows: Array = state.sights
	if bool(state.found):
		var both: Vector2 = mean_arrow(kept(state))
		return line("verdict_found") % [SP811.number(both.length(), 0), PlaceBearing.bearing_word(Vector2.ZERO, both)]
	if not (state.answer as Dictionary).is_empty():
		var mark: Vector2 = _v(state.answer.at)
		return line("verdict_marked_wide" if float(state.answer.radius) > HOLE_M else "verdict_marked") \
			% [SP811.number(mark.length(), 0), PlaceBearing.bearing_word(Vector2.ZERO, mark), SP811.number(float(state.answer.radius), 1), SP811.number(HOLE_M, 1)]
	if str(state.miss) != "":
		return line("miss_" + str(state.miss))
	if rows.size() >= FLAGGED.size():
		return line("verdict_four" if (state.left_out as Array).is_empty() else "verdict_three_left")
	return line(["verdict_none", "verdict_one", "verdict_two", "verdict_three"][rows.size()])


## Everything the board draws. It reads only what every player has.
static func view(farm: Node) -> Dictionary:
	var state: Dictionary = farm.survey_state
	var pins: Array[Dictionary] = []
	for pin: int in CROSSES.size() + 1:
		if pin == 0:
			continue
		var row: Dictionary = sight_of(state, pin)
		var shown: Dictionary = { "pin": pin, "cross": cross_at(pin), "sighted": not row.is_empty(),
			"foot": pin in state.feet, "fresh": pin in state.feet and pin == ROZ_PIN, "left_out": pin in state.left_out }
		if not row.is_empty():
			shown.at = pin_spot(row)
			shown.text = reading_line(row)
		pins.append(shown)
	var out: Dictionary = { "stage": stage(state), "pins": pins, "verdict": verdict(state), "kind": "", "holes": [] }
	for hole: Variant in state.holes:
		(out.holes as Array).append(_v(hole))
	if not (state.answer as Dictionary).is_empty():
		out.kind = state.answer.kind
		out.mark = _v(state.answer.at)
		out.radius = float(state.answer.radius)
	return out


## What E does at `at`, on foot: { survey, at, verb }, or {}. `survey` is "sight", "foot",
## "dig", "board" or "page". The host checks the same reaches again.
static func use_at(state: Dictionary, at: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var nearest: float = INF
	for use: Dictionary in _uses(state):
		var away: float = at.distance_to(use.at)
		if away <= float(use.reach) and away <= nearest:
			nearest = away
			best = { "survey": use.survey, "at": use.at, "verb": line("verb_" + str(use.survey)) }
	return best


static func _uses(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pin: int in FLAGGED:
		var row: Dictionary = sight_of(state, pin)
		out.append({ "survey": "sight" if row.is_empty() else "board", "at": cross_at(pin), "reach": REACH_M })
		if not row.is_empty() and pin not in state.feet and not bool(state.found):
			out.append({ "survey": "foot", "at": pin_spot(row), "reach": FOOT_M })
	out.append({ "survey": "board", "at": cross_at(BURIED), "reach": REACH_M })
	if stage(state) == "marked":
		var mark: Vector2 = _v(state.answer.at)
		out.append({ "survey": "dig", "at": mark, "reach": DIG_REACH_M if mark.distance_to(cross_at(BURIED)) > REACH_M else DIG_BY_BOARD_M })
	if bool(state.found):
		out.append({ "survey": "page", "at": _v(state.answer.at), "reach": DIG_REACH_M })
	return out


## Whether the board is open to somebody standing here: at a tripod, at the fifth cross, or by
## the open tin.
static func board_near(state: Dictionary, at: Vector2, slack: float = 0.0) -> bool:
	return _uses(state).any(func(use: Dictionary) -> bool:
		return use.survey in ["board", "page"] and at.distance_to(use.at) <= float(use.reach) + slack)


## The nearest spot still to visit, for the hint line: { name, at }, or {}.
static func next_spot(state: Dictionary, from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	match stage(state):
		"", "sighting":
			for pin: int in FLAGGED:
				if sight_of(state, pin).is_empty() and (best.is_empty() or from.distance_to(cross_at(pin)) < from.distance_to(best.at)):
					best = { "name": line("cross_name") % SP811.integer(pin), "at": cross_at(pin) }
		"marked":
			best = { "name": line("mark_name"), "at": _v(state.answer.at) }
	return best


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	if not ClaimCase.foot_of(farm, who).is_finite():
		return line("on_foot")
	return line("found_already") if bool(farm.survey_state.found) else ""


static func _changed(farm: Node) -> void:
	farm.survey_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


## Sights the pin of the cross this player stands at.
static func sight(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var use: Dictionary = use_at(farm.survey_state, ClaimCase.foot_of(farm, who))
	var pin: int = CROSSES.find(use.get("at", Vector2.INF)) + 1
	if pin == 0:
		return _reply(false, line("no_cross_here"))
	if use.survey != "sight":
		return _reply(false, line("no_flag" if pin == BURIED else "sighted_already"))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var row: Dictionary = read(pin, true_pin(ensure_secret(farm), pin), rng)
	(farm.survey_state.sights as Array).append(row)
	if (farm.survey_state.sights as Array).size() == 1:
		farm.post_phone(line("orin_one"))
	_changed(farm)
	return _reply(true, reading_line(row))


## Looks at the ground round a sighted pin. Fresh dirt means somebody has had it out.
static func look(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _reply(false, why)
	var state: Dictionary = farm.survey_state
	var me: Vector2 = ClaimCase.foot_of(farm, who)
	for row: Dictionary in state.sights:
		var pin: int = int(row.pin)
		if me.distance_to(pin_spot(row)) > FOOT_M:
			continue
		var fresh: bool = pin == ROZ_PIN
		if pin not in state.feet:
			(state.feet as Array).append(pin)
			if fresh:
				farm.post_phone(line("roz_tarp"))
			_changed(farm)
		return _reply(true, line("foot_fresh" if fresh else "foot_firm") % SP811.integer(pin))
	return _reply(false, line("no_pin_here"))


static func _board_problem(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who)
	if why == "" and not board_near(farm.survey_state, ClaimCase.foot_of(farm, who)):
		why = line("too_far")
	return why


## Leaves a pin out of the sums, or puts it back. Leaving one out takes a reason, and
## "it doesn't fit" isn't one: the ground at its foot has to show it was moved.
static func leave_out(farm: Node, pin: int, out: bool, who: String) -> Dictionary:
	var why: String = _board_problem(farm, who)
	var state: Dictionary = farm.survey_state
	if why == "" and (pin not in FLAGGED or sight_of(state, pin).is_empty()):
		why = line("no_such_pin")
	if why == "" and out and pin not in state.feet:
		why = line("need_reason") % SP811.integer(pin)
	if why == "" and out and pin != ROZ_PIN:
		why = line("no_reason") % SP811.integer(pin)
	if why != "":
		return _reply(false, why)
	if out != (pin in state.left_out):
		if out:
			(state.left_out as Array).append(pin)
		else:
			(state.left_out as Array).erase(pin)
		state.answer = {}  # the mark came from the old sums
		_changed(farm)
	return _reply(true, line("left_out" if out else "put_back") % SP811.integer(pin))


## Names the kind of error. The board marks where that puts the fifth pin.
static func answer(farm: Node, kind: String, who: String) -> Dictionary:
	var why: String = _board_problem(farm, who)
	var state: Dictionary = farm.survey_state
	if why == "" and kind not in KINDS:
		why = line("no_such_kind")
	if why == "" and (state.sights as Array).size() < FLAGGED.size():
		why = line("need_four")
	if why != "":
		return _reply(false, why)
	var spot: Dictionary = fit(kind, kept(state))
	state.answer = { "kind": kind, "at": spot.at, "radius": spot.radius }
	state.miss = ""
	_changed(farm)
	return _reply(true, line("marked"))


## Digs at the mark. An empty hole says why that answer can't be right, and the board
## takes another.
static func dig(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	var state: Dictionary = farm.survey_state
	if why == "" and (state.answer as Dictionary).is_empty():
		why = line("no_mark")
	if why == "" and ClaimCase.foot_of(farm, who).distance_to(_v(state.answer.at)) > DIG_REACH_M:
		why = line("too_far")
	if why == "" and GameClock.waits_within(DIG_HOURS / GameClock.HOURS_PER_DAY):
		why = GameState.NO_TIME_TONIGHT
	if why != "":
		return _reply(false, why)
	var mark: Vector2 = _v(state.answer.at)
	state.tries = int(state.tries) + 1
	state.found = mark.distance_to(true_pin(ensure_secret(farm), BURIED)) <= HOLE_M
	if state.found:
		farm.post_phone(line("orin_found"))
	else:
		state.miss = "moved_pin" if state.answer.kind == RIGHT_KIND else str(state.answer.kind)
		(state.holes as Array).append(_pair(mark))
		while (state.holes as Array).size() > HOLES_MAX:
			(state.holes as Array).pop_front()
		state.answer = {}
	GameClock.advance(DIG_HOURS / GameClock.HOURS_PER_DAY)
	_changed(farm)
	return _reply(true, line("dug_tin" if state.found else "dug_empty"))


## Host: somebody is in the tunnels, where Orin's beacons carry a call. With the log found,
## he makes it.
static func arrived(farm: Node, place: String) -> void:
	if FarmCommands.guest or place != TUNNELS or not bool(farm.survey_state.found) or bool(farm.survey_state.told):
		return
	farm.survey_state.told = true
	for key: String in ["orin_told_1", "orin_told_2", "orin_told_3"]:
		farm.post_phone(line(key))
	_changed(farm)


# --- Saves ----------------------------------------------------------------------

static func _pins_problem(raw: Array, allowed: Array) -> bool:
	return raw.any(func(pin: Variant) -> bool: return not pin is int or pin not in allowed or raw.count(pin) != 1)


## "" or why a saved survey_state can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return "'survey_state' has the wrong keys or types."
	for key: String in blank:
		if typeof((raw as Dictionary).get(key)) != typeof(blank[key]):
			return "'survey_state' has the wrong keys or types."
	var state: Dictionary = raw
	var seen: Array = []
	for row: Variant in state.sights:
		if not row is Dictionary or (row as Dictionary).size() != 3 or not row.get("pin") is int \
				or not ClaimCase._num(row.get("dist")) or not ClaimCase._num(row.get("bearing")) \
				or float(row.dist) <= 0.0 or float(row.dist) > SHIFT.length() + ROZ_MAX_M \
				or float(row.bearing) < 0.0 or float(row.bearing) >= 360.0:
			return "'survey_state' has a bad reading."
		seen.append(row.pin)
	if _pins_problem(seen, FLAGGED) or _pins_problem(state.feet, seen):
		return "'survey_state' has a bad pin."
	if _pins_problem(state.left_out, [ROZ_PIN] if ROZ_PIN in state.feet else []):
		return "'survey_state' leaves a pin out for no reason."
	var spots: Array = (state.holes as Array).duplicate()
	var marked: Dictionary = state.answer
	if not marked.is_empty():
		if marked.size() != 3 or marked.get("kind") not in KINDS or not ClaimCase._num(marked.get("radius")) \
				or float(marked.radius) < HOLE_M or seen.size() != FLAGGED.size():
			return "'survey_state' has a bad answer."
		spots.append(marked.get("at"))
	for spot: Variant in spots:
		if not ClaimCase._is_pair(spot) or _v(spot).distance_to(cross_at(BURIED)) > SHIFT.length() + ROZ_MAX_M:
			return "'survey_state' has a mark or a hole out of place."
	var dug: int = (state.holes as Array).size() + (1 if state.found else 0)
	if (state.holes as Array).size() > HOLES_MAX or int(state.tries) < dug or str(state.miss) not in [""] + MISSES \
			or dug > 0 and seen.size() != FLAGGED.size():
		return "'survey_state' has bad digging."
	if bool(state.told) and not bool(state.found) or bool(state.found) \
			and (marked.get("kind") != RIGHT_KIND or ROZ_PIN not in state.left_out):
		return "'survey_state' has steps out of order."
	return ""


static func secret_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'survey_secret' is not a dictionary."
	var secret: Dictionary = raw
	if secret.is_empty():
		return ""
	if secret.size() != 2 or not secret.get("pins") is Array or not ClaimCase._is_pair(secret.get("roz")) \
			or (secret.pins as Array).size() != CROSSES.size():
		return "'survey_secret' has the wrong keys or types."
	for miss: Variant in secret.pins:
		if not ClaimCase._is_pair(miss) or _v(miss).length() > PIN_SCATTER_M + 0.01:
			return "'survey_secret' has a pin out of place."
	var moved: float = _v(secret.roz).length()
	if moved < ROZ_MIN_M - 0.01 or moved > ROZ_MAX_M + 0.01:
		return "'survey_secret' has a bad move."
	return ""
