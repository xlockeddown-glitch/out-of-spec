class_name BeetleQuest
extends SideRules
## "How Many Brush Beetles?" (slice 1130): mark and recapture. Nobody can count wind-up beetles that
## never stand still. The player catches six and Nettie paints a dot under each, they run about for an
## hour, and then two of the next ten have a dot. So two in ten of all of them do: about thirty.
## It is an estimate. Twenty-seven come home when she rings her bell.
##
## Which beetles are in the crate: the first 19 have a bit each in `value`, the other eight in `found`.
## A beetle is caught with the answer -1 - id, so it can't be taken for a number on the page.

const ID := "how_many_beetles"
const PICKS: Array[String] = ["sweep", "plazas", "rest"]
const CATCHING: Array[String] = ["first", "second"]
const CRATED: Array[String] = ["first", "mark", "loose", "second"]
const COUNT: int = 27
const IN_VALUE: int = 19
const HINT: int = 1
## Bits of `found` at "mark", above those of the beetles: wrong answers given.
const SLIPS: Array[int] = [256, 512]
const STEPS: Dictionary[String, Array] = {"": ["talk", "first"], "loose": ["open", "second"], "hooks": ["play", "home"]}
## Heaps of dust the beetles have swept together, and which beetle sweeps round which.
const HEAPS: Array[Vector2] = [Vector2(6.3, 25.9), Vector2(9.5, 35.5), Vector2(2.5, 30.0),
	Vector2(-39.5, -55.0), Vector2(2.6, -42.0), Vector2(-9.5, 88.5), Vector2(90.0, 23.0)]
const SQUARE_HEAPS: int = 3
const AT_THE_SQUARE: int = 15
const EACH_PLAZA: int = 3
## Beetles each choice leaves running: these at the square, and these at every other plaza.
const LEFT: Dictionary[String, Array] = {"sweep": [6, 0], "plazas": [2, 2], "rest": [0, 0]}
## Near enough to pick one up, and how far off the host's own beetle may be from the one a guest saw.
const CATCH_M: float = 1.3
const LAG_M: float = 2.4
const SPEED_M_S: float = 0.35


func stages() -> Array[String]:
	return ["first", "mark", "loose", "second", "count", "hooks", "home", "chosen"]


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["home", "chosen"] else ([] as Array[String])


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "beetle_tuning")


## How many there seem to be: the painted ones, times the second catch, over the dots in it.
static func estimate(dots: int = tune().dots_on.size()) -> float:
	return float(tune().marked * tune().caught) / dots


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var dots: int = tune().dots_on.size()
	return words.format(with.merged({"marked": SP811.integer(tune().marked), "caught": SP811.integer(tune().caught), "dots": SP811.integer(dots),
		"about": SP811.number(estimate(), 0), "fewer": SP811.number(estimate(dots + 1), 0), "more": SP811.number(estimate(dots - 1), 0),
		"hooks": SP811.integer(tune().hooks), "all": SP811.integer(COUNT)}))


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


# --- Who is caught ----------------------------------------------------------------

static func is_caught(row: Dictionary, id: int) -> bool:
	if row.stage not in CRATED:
		return false
	return bool(int(row.value) & (1 << id)) if id < IN_VALUE else bool(row.found & (1 << (id - IN_VALUE)))


static func caught(row: Dictionary) -> int:
	return range(COUNT).filter(func(id: int) -> bool: return is_caught(row, id)).size()


static func wanted(stage: String) -> int:
	return tune().marked if stage == "first" else tune().caught


## The hour in which the painted ones mix with the rest.
static func is_mixing(row: Dictionary) -> bool:
	return row.stage == "second" and GameClock.elapsed_days < row.wait_until


static func can_catch(farm: Node, id: int) -> bool:
	var row: Dictionary = row_of(farm)
	return offered(farm) and row.stage in CATCHING and not is_mixing(row) and id in running(farm) and not is_caught(row, id)


# --- Where they run ----------------------------------------------------------------

static func heap_of(id: int) -> int:
	@warning_ignore("integer_division")
	return id % SQUARE_HEAPS if id < AT_THE_SQUARE else SQUARE_HEAPS + (id - AT_THE_SQUARE) / EACH_PLAZA


## Beetles out on the ground now.
static func running(farm: Node) -> Array[int]:
	var row: Dictionary = row_of(farm)
	var out: Array[int] = []
	if ButtonQuest.all_on(farm):
		out.assign(range(COUNT))
		return out
	if row.stage == "home" or (row.stage == "" and not offered(farm)):
		return out
	for id: int in COUNT:
		if stays(id, row.pick) if row.stage == "chosen" else not is_caught(row, id):
			out.append(id)
	return out


## Whether beetle `id` is one of those that `pick` leaves running.
static func stays(id: int, pick: String) -> bool:
	if id < AT_THE_SQUARE:
		return id < LEFT[pick][0]
	return (id - AT_THE_SQUARE) % EACH_PLAZA < LEFT[pick][1]


## Where beetle `id` is at `days` on the clock: round its heap, in and out a little. x, z and heading.
static func pose(id: int, days: float) -> Vector3:
	var far: float = 0.85 + 0.13 * (id * 3 % 5)
	var way: float = -1.0 if id % 2 else 1.0
	var turned: float = way * days * GameClock.DEFAULT_SECONDS_PER_DAY * SPEED_M_S / far + id * 2.4
	var at: Vector2 = HEAPS[heap_of(id)] + Vector2.from_angle(turned) * (far + 0.13 * sin(turned * 3.0 + id))
	var ahead: Vector2 = Vector2.from_angle(turned + way * PI / 2.0)
	return Vector3(at.x, at.y, atan2(ahead.x, ahead.y))


static func at(id: int, days: float) -> Vector2:
	var there: Vector3 = pose(id, days)
	return Vector2(there.x, there.y)


# --- The rules --------------------------------------------------------------------

func costs(value: float) -> bool:
	return value >= 0.0


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	var row: Dictionary = farm.side_state[ID]
	if stage in CATCHING:
		if act != "answer" or arg != floorf(arg) or arg >= 0.0 or arg < -COUNT:
			return no
		var id: int = -1 - int(arg)
		var foot: Vector2 = TryoutCorner.standing(farm, who)
		if not foot.is_finite():
			return no
		if is_mixing(row):
			return line("mixing", {"time": _time(row)})
		if is_caught(row, id):
			return line("taken")
		return "" if foot.distance_to(at(id, GameClock.elapsed_days)) <= CATCH_M + LAG_M else line("ran_off")
	if not TryoutCorner.is_at(farm, who):
		return no
	if act == "step":
		return "" if STEPS.has(stage) and STEPS[stage][0] == arg else no
	if act == "choose":
		return "" if stage == "home" and arg in PICKS else no
	if act != "answer" or stage not in ["mark", "count"]:
		return no
	if stage == "mark":
		if arg not in [0.0, 1.0, 2.0]:
			return no
		return line("mark_wrong_%d" % arg) if arg > 0.0 and row.found & SLIPS[int(arg) - 1] else ""
	# A late catch is a number below nothing. It is no count, and it takes no time.
	if arg < 0.0:
		return no
	return hint(arg) if row.found & HINT and row.value == arg else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	var old: String = row.stage
	_clear(row, STEPS[old][1])
	if action == "open":
		row.wait_until = GameClock.elapsed_days + tune().mix_h / GameClock.HOURS_PER_DAY
	return {"row": row, "line": {"": line("go"), "loose": line("let_go"), "hooks": line("rang")}[old]}


static func _clear(row: Dictionary, stage: String) -> void:
	row.stage = stage
	row.found = 0
	row.value = 0.0
	row.wait_until = 0.0


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	match row.stage:
		"first", "second":
			return _catch(row, -1 - int(value))
		"mark":
			if value == 0.0:
				return {"right": true, "value": row.value, "stage": "loose", "line": line("mark_right")}
			return {"right": false, "line": "", "hint": line("mark_wrong_%d" % value), "hint_bit": SLIPS[int(value) - 1], "value": row.value}
	if absf(value - estimate()) <= tune().off:
		return {"right": true, "found": 0, "value": 0.0, "stage": "hooks", "line": line("count_right")}
	return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}


static func _catch(row: Dictionary, id: int) -> Dictionary:
	var out: Dictionary = {"right": true, "found": row.found, "value": row.value, "stage": row.stage}
	if id < IN_VALUE:
		out.value = float(int(row.value) | (1 << id))
	else:
		out.found = row.found | (1 << (id - IN_VALUE))
	var many: int = caught(row) + 1
	var with: Dictionary = {"n": SP811.integer(many)}
	if row.stage == "first":
		out.line = line("caught_first", with)
	else:
		out.line = line("caught_dot" if has_dot(many) else "caught_plain", with)
	if many >= wanted(row.stage):
		if row.stage == "first":
			out.stage = "mark"
		else:
			out.merge({"stage": "count", "found": 0, "value": 0.0}, true)
		out.line += " " + line("full_" + row.stage)
	return out


## Whether the `nth` beetle of the second catch has a dot under it.
static func has_dot(nth: int) -> bool:
	return nth in tune().dots_on.map(func(on: float) -> int: return int(on))


static func hint(value: float) -> String:
	for wrong: Array in tune().wrong:
		if absf(value - wrong[0]) <= tune().off:
			return line(wrong[1])
	return line("wrong_low" if value < estimate() else "wrong_high")


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick)}


static func _time(row: Dictionary) -> String:
	return CoffeeTruck.clock_text(GameClock.DAY_START_HOUR + row.wait_until * GameClock.HOURS_PER_DAY)


# --- The page ---------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ["mark", "count"]}
	var with: Dictionary = {"n": SP811.integer(caught(row)), "time": _time(row)}
	match row.stage:
		"":
			page.lines = [line("intro"), line("tried"), line("ask")]
			page.choices = {"talk": line("start")}
		"first":
			page.lines = [line("six"), line("where"), line("so_far_first", with)]
		"mark":
			page.lines = [line("painted"), line("question_mark")]
			page.action = &"side_answer"
			# A wrong choice leaves the list, and its reason stays on the page.
			for i: int in SLIPS.size():
				if row.found & SLIPS[i]:
					page.explanation = line("mark_wrong_%d" % (i + 1))
					page.lines.push_front(page.explanation)
			for pick: int in [1, 0, 2]:
				if pick == 0 or not row.found & SLIPS[pick - 1]:
					page.choices[float(pick)] = line("mark_pick_%d" % pick)
		"loose":
			page.lines = [line("mark_right"), line("lid")]
			page.choices = {"open": line("open")}
		"second":
			page.lines = [line("ten"), line("so_far_second", with)]
			if is_mixing(row):
				page.lines = [line("mixing", with), line("ten")]
			page.notice = ""  # Look again twice a second, so the page knows when the hour is up.
		"count":
			page.lines = [line("two_dots"), line("question_count")]
			page.unit = line("unit")
			if row.found & HINT:
				page.explanation = hint(row.value)
				page.lines.push_front(page.explanation)  # First, so a phone shows all of it.
		"hooks":
			page.lines = [line("count_right"), line("unsure"), line("hang")]
			page.choices = {"play": line("ring")}
		"home":
			page.lines = [line("home"), line("close"), line("decide")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick)]
	return page
