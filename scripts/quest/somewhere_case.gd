class_name SomewhereCase
extends RefCounted
## Somewhere to Be (slice 473), the last story of The Second Opinion. The colony puts its true
## address down before the Quills go anywhere: three give or takes that don't lean on each
## other make one by the root of the sum of their squares, the Zero Stone is set at the datum
## with that number on it, and the family chooses the night route or the map room.
##
## Rules only: SomewhereUI is the screen and SomewhereWorld what stays. The numbers here are
## [PLACEHOLDER]; the lines are in the table. The state rides in `second_state` under KEY, with
## nothing secret in it, and a save without it loads as it is.

const TABLE: StringName = &"somewhere_to_be"
const QUEST_ID: String = "somewhere_to_be"
const QUESTS: Array[String] = [QUEST_ID]
const KEY: String = "somewhere"
const BEFORE: String = EchoCase.QUEST_ID

const ANSWER_MOST_M: float = 30.0
const PARTS: Array[String] = ["stars", "clock", "tape"]
const WHO: Dictionary = { "stars": "ondine", "clock": "ballast", "tape": "pim" }
const CHOICES: Array[String] = ["go", "stay"]
const STAGES: Array[String] = ["", "talked", "budget", "answered", "stone", "choice", "waiting", "done"]
const AFTER_LINES: int = 8

## North east of the datum, clear of the star stand and Pim's sign.
const STONE_AT: Vector2 = SecondCase.DATUM + Vector2(3.3, -3.5)
const STONE_HALF_M: float = 1.2
const STONE_REACH_M: float = 2.2
## What stays by the ship, north east of the hull on the ship's own kept ground: the camera
## sees it past the hull, and it stands clear of the crew, the board and the radio.
const KEEP_AT: Vector2 = SecondCase.LANDING + Vector2(4.2, -3.4)
const KEEP_REACH_M: float = 2.2
const REACH_M: float = SecondCase.REACH_M

const BAD: String = "'second_state' has a bad Zero Stone book."
const ORDER: String = "'second_state' has a Zero Stone book out of order."


static func clean() -> Dictionary:
	return { "talked": false, "heard": [], "answer": 0.0, "improve": "", "stone": false, "choice": "",
		"day": 0, "done": false, "delivered": 0 }


## This quest's part of `second_state`. A farm that has not got to it yet has none saved.
static func of(second: Dictionary) -> Dictionary:
	var held: Variant = second.get(KEY)
	return held if held is Dictionary else clean()


static func _mine(farm: Node) -> Dictionary:
	return (farm.second_state as Dictionary).get_or_add(KEY, clean())


static func line(key: String) -> String:
	var text: String = str(DataManager.get_value(TABLE, key, ""))
	match key:
		"talked", "ui_budget_head":
			return text % _n(StarCase.COVERAGE_K, 0)
		"stay_day_0":
			return text % _n(clock_s(), 3)
	return text


static func stage(second: Dictionary) -> String:
	var state: Dictionary = of(second)
	if bool(state.done):
		return "done"
	if str(state.choice) != "":
		return "waiting"
	if bool(state.stone):
		return "choice"
	if str(state.improve) != "":
		return "stone"
	if float(state.answer) > 0.0:
		return "answered"
	if (state.heard as Array).size() == PARTS.size():
		return "budget"
	return "talked" if bool(state.talked) else ""


static func open(farm: Node) -> bool:
	return (farm.quest_state as Dictionary).has(QUEST_ID)


static func stone_footprint() -> Rect2:
	return LandmarkDressing.footprint(STONE_AT, Vector2.ONE * STONE_HALF_M)


# --- The arithmetic -------------------------------------------------------------

## The public plate uses the ship console's published precision, not the unrounded
## uncertainty of the five-tick mean.
static func clock_s() -> float:
	return DataManager.get_number(TABLE, "budget/clock_s", 0.010)


static func clock_m() -> float:
	return SecondCase.east_m(clock_s())


static func stars_m() -> float:
	return StarCase.expanded_m(StarCase.RIGHT_PICK)


static func tape_m() -> float:
	return DataManager.get_number(TABLE, "budget/tape_m", 0.7)


static func total_m() -> float:
	return root_sum_squares([stars_m(), clock_m(), tape_m()])


static func part_m(part: String) -> float:
	return stars_m() if part == "stars" else clock_m() if part == "clock" else tape_m()


static func root_sum_squares(values: Array) -> float:
	var sum: float = 0.0
	for value: float in values:
		sum += value * value
	return sqrt(sum)


## The total if `part` had no give or take at all.
static func total_without(part: String) -> float:
	return root_sum_squares(PARTS.filter(func(other: String) -> bool: return other != part).map(part_m))


static func fourfold_total() -> float:
	return root_sum_squares([stars_m() / 2.0, clock_m(), tape_m()])


static func answer_ok(value: float) -> bool:
	return absf(value - total_m()) <= DataManager.get_number(TABLE, "budget/accept_m", 0.1) + 0.000001


static func _near(value: float, other: float) -> bool:
	return absf(value - other) <= 0.055


static func _n(value: float, decimals: int = 1) -> String:
	return SP811.number(value, decimals)


## What is said to a wrong total: which slip it looks like, with the player's own numbers.
static func wrong_hint(value: float) -> String:
	var straight: float = stars_m() + clock_m() + tape_m()
	if _near(value, straight):
		return line("hint_add") % [_n(stars_m()), _n(clock_m()), _n(tape_m()), _n(straight)]
	if is_equal_approx(value, stars_m()):
		return line("hint_biggest") % [_n(stars_m()), _n(clock_m()), _n(tape_m())]
	if _near(value, straight / 3.0):
		return line("hint_average") % _n(straight / 3.0)
	# The clock still in seconds, squared or added.
	if _near(value, root_sum_squares([stars_m(), clock_s(), tape_m()])) or _near(value, stars_m() + clock_s() + tape_m()):
		return line("hint_seconds") % [_n(clock_s(), 3), _n(SecondCase.GROUND_M_PER_S, 0), _n(clock_m())]
	return line("hint_total") % [_n(stars_m()), _n(clock_m()), _n(tape_m())]


static func part_line(part: String) -> String:
	match part:
		"stars":
			var count: String = _n(StarCase.SIGHTS_EACH * StarCase.SIDES.size(), 0)
			var scatter: String = _n(StarCase.SIGHT_SCATTER_M, 0)
			var k: String = _n(StarCase.COVERAGE_K, 0)
			return line("stars_value") % [count, scatter, k, k, scatter, count, _n(stars_m())]
		"clock":
			return line("clock_value") % [_n(clock_s(), 3), _n(SecondCase.GROUND_M_PER_S, 0), _n(clock_m())]
		_:
			return line("tape_value") % _n(tape_m())


## One row of the budget: the part, its give or take and that squared. The clock shows its
## seconds and the ground's speed, so the meters are the player's to see.
static func row_line(part: String) -> String:
	var value: float = part_m(part)
	if part == "clock":
		return line("row_clock") % [_n(clock_s(), 3), _n(SecondCase.GROUND_M_PER_S, 0), _n(value), _n(value * value, 2)]
	return line("row_" + part) % [_n(value), _n(value * value, 2)]


static func improve_line(part: String) -> String:
	if part == "stars":
		return line("right_improve") % _n(fourfold_total())
	return line("hint_improve") % [line("part_" + part), _n(total_without(part))]


static func stone_lines() -> Array[String]:
	return [line("stone_position") % [_n(total_m()), _n(StarCase.COVERAGE_K, 0)],
		line("stone_clock") % [CoffeeTruckUI.clock_text(GameClock.get_hour()), _n(clock_s(), 3)],
		line("stone_meaning") % [_n(clock_s(), 3), _n(clock_m())]]


## The lines that have come by phone since the choice, for the shelf or the counter.
static func kept_lines(second: Dictionary) -> Array[String]:
	var state: Dictionary = of(second)
	var out: Array[String] = []
	for index: int in int(state.delivered):
		out.append(line("%s_day_%d" % [str(state.choice), index]))
	return out


# --- Where to stand -------------------------------------------------------------

static func spot_at(spot: String) -> Vector2:
	if spot == "stone":
		return STONE_AT
	return KEEP_AT if spot == "keep" else SecondCase.spot(spot)


static func reach_of(spot: String) -> float:
	return STONE_REACH_M if spot == "stone" else KEEP_REACH_M if spot == "keep" else REACH_M


## What E would do, by spot, as things stand: { spot: verb key }.
static func _spots(second: Dictionary) -> Dictionary:
	var state: Dictionary = of(second)
	match stage(second):
		"":
			return { "ondine": "verb_talk" }
		"talked":
			var out: Dictionary = {}
			for part: String in PARTS:
				if part not in state.heard:
					out[WHO[part]] = "verb_part_" + part
			return out
		"budget", "answered":
			return { "ondine": "verb_budget" }
		"stone":
			return { "stone": "verb_stone" }
		"choice":
			return { "ondine": "verb_choice", "stone": "verb_read" }
		"waiting":
			return { "ondine": "verb_waiting", "stone": "verb_read" }
		_:
			return { "stone": "verb_read", "keep": "verb_keep_" + str(state.choice) }


## What E does at `at`, on foot: { somewhere, at, verb }, or {}. The nearest spot in reach.
static func use_at(second: Dictionary, at: Vector2) -> Dictionary:
	if not at.is_finite():
		return {}
	var spots: Dictionary = _spots(second)
	var best: Dictionary = {}
	var nearest: float = INF
	for spot: String in spots:
		var away: float = at.distance_to(spot_at(spot))
		# Ballast's radio is near the keepsakes: whichever is nearer answers.
		if spot == "keep" and away > at.distance_to(NanaCase.RADIO_AT):
			continue
		if away <= reach_of(spot) and away < nearest:
			nearest = away
			best = { "somewhere": spot, "at": spot_at(spot), "verb": line(spots[spot]) }
	return best


## Where to walk next, for the hint line: { name, at }, or {}.
static func next_spot(second: Dictionary) -> Dictionary:
	if stage(second) in ["waiting", "done"]:
		return {}
	var spot: String = _spots(second).keys()[0]
	return { "name": line("name_" + spot), "at": spot_at(spot), "reach": reach_of(spot) }


# --- What a player does ---------------------------------------------------------

static func _reply(ok: bool, said: String) -> Dictionary:
	return { "ok": ok, "line": said }


## "" when `who` may do something at `spot` with the quest at `needed`.
static func _guard(farm: Node, who: String, needed: String, spot: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return line("players_only")
	if not open(farm):
		return line("not_asked")
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	if not at.is_finite():
		return line("on_foot")
	var now: String = stage(farm.second_state)
	if now != needed:
		return line("done_already") if STAGES.find(now) > STAGES.find(needed) else line("not_yet")
	if at.distance_to(spot_at(spot)) > reach_of(spot):
		return line("too_far_" + spot)
	return ""


static func _changed(farm: Node) -> void:
	farm.second_changed.emit()
	if not FarmCommands.guest and QuestEngine.update(farm, farm.players_present(), true, {}, QUESTS):
		farm.quests_changed.emit()


static func talk(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "", "ondine")
	if why != "":
		return _reply(false, why)
	_mine(farm).talked = true
	_changed(farm)
	return _reply(true, line("talked"))


static func collect(farm: Node, part: String, who: String) -> Dictionary:
	if part not in PARTS:
		return _reply(false, line("bad_part"))
	var why: String = _guard(farm, who, "talked", str(WHO[part]))
	if why == "" and part in of(farm.second_state).heard:
		why = line("already")
	if why != "":
		return _reply(false, why)
	(_mine(farm).heard as Array).append(part)
	_changed(farm)
	return _reply(true, part_line(part))


static func _wrong(hint: String) -> Dictionary:
	GameClock.advance(DataManager.get_number(TABLE, "budget/wrong_hours", LiarCase.WRONG_HOURS) / GameClock.HOURS_PER_DAY)
	return _reply(true, hint)


## A wrong total costs a quarter of an hour. A refused one costs nothing.
static func say_total(farm: Node, value: float, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "budget", "ondine")
	if why == "" and (not is_finite(value) or value <= 0.0 or value > ANSWER_MOST_M):
		why = line("bad_number")
	if why != "":
		return _reply(false, why)
	if not answer_ok(value):
		return _wrong(wrong_hint(value))
	_mine(farm).answer = value
	_changed(farm)
	return _reply(true, line("right_total") % _n(total_m()))


static func improve(farm: Node, part: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "answered", "ondine")
	if why == "" and part not in PARTS:
		why = line("bad_part")
	if why != "":
		return _reply(false, why)
	if part != "stars":
		return _wrong(improve_line(part))
	_mine(farm).improve = part
	_changed(farm)
	return _reply(true, improve_line(part))


static func set_stone(farm: Node, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "stone", "stone")
	if why != "":
		return _reply(false, why)
	_mine(farm).stone = true
	_changed(farm)
	return _reply(true, line("stone_set") % [_n(total_m()), _n(clock_s(), 3)])


## The choice, made once, by whoever answers. The screen asks twice before it sends this.
static func choose(farm: Node, pick: String, who: String) -> Dictionary:
	var why: String = _guard(farm, who, "choice", "ondine")
	if why == "" and pick not in CHOICES:
		why = line("bad_choice")
	if why != "":
		return _reply(false, why)
	var state: Dictionary = _mine(farm)
	state.choice = pick
	state.day = GameClock.get_day_index()
	_changed(farm)
	return _reply(true, line("chosen_" + pick))


# --- Mornings -------------------------------------------------------------------

## Host only, at each dawn and when a save opens: the morning after the choice ends it, and
## every third morning after the choice brings one line, eight in all. Whether anything came.
static func dawn(farm: Node, day: int) -> bool:
	if FarmCommands.guest:
		return false
	var state: Dictionary = of(farm.second_state)
	var came: bool = false
	if stage(farm.second_state) == "waiting" and day > int(state.day):
		state.done = true
		_changed(farm)
		came = true
	if not bool(state.done):
		return came
	var interval: float = DataManager.get_number(TABLE, "budget/interval_days", 3.0)
	var due: int = clampi(floori((day - int(state.day)) / interval), 0, AFTER_LINES)
	var sent: int = int(state.delivered)
	if due <= sent:
		return came
	for index: int in range(sent, due):
		state.delivered = index + 1
		farm.post_phone(line("%s_day_%d" % [str(state.choice), index]))
	farm.second_changed.emit()
	return true


# --- Saves ----------------------------------------------------------------------

static func _whole(value: Variant, most: float) -> bool:
	return ClaimCase._num(value) and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= 0.0 and float(value) <= most


## "" or why a saved `second_state.somewhere` can't be: wrong keys, or steps out of order.
static func problem(raw: Variant) -> String:
	var blank: Dictionary = clean()
	if not raw is Dictionary or (raw as Dictionary).size() != blank.size():
		return BAD
	for key: String in blank:
		var value: Variant = (raw as Dictionary).get(key)
		if key in ["answer", "day", "delivered"]:
			if not ClaimCase._num(value) or not is_finite(float(value)):
				return BAD
		elif typeof(value) != typeof(blank[key]):
			return BAD
	var state: Dictionary = raw
	var heard: Array = state.heard
	if heard.size() > PARTS.size() or heard.any(func(part: Variant) -> bool: return not part is String or part not in PARTS or heard.count(part) != 1):
		return BAD
	var answer: float = float(state.answer)
	if answer != 0.0 and not answer_ok(answer):
		return BAD
	if str(state.improve) not in ["", "stars"] or str(state.choice) not in [""] + CHOICES:
		return BAD
	if not _whole(state.day, 1.0e9) or not _whole(state.delivered, AFTER_LINES):
		return BAD
	if not bool(state.talked) and not heard.is_empty():
		return ORDER
	if answer != 0.0 and heard.size() < PARTS.size():
		return ORDER
	if str(state.improve) != "" and answer == 0.0:
		return ORDER
	if bool(state.stone) and str(state.improve) == "":
		return ORDER
	if str(state.choice) != "" and not bool(state.stone):
		return ORDER
	if (str(state.choice) == "") != (int(state.day) == 0):
		return ORDER
	if bool(state.done) and str(state.choice) == "" or not bool(state.done) and int(state.delivered) != 0:
		return ORDER
	return ""
