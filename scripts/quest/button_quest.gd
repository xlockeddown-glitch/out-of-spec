class_name ButtonQuest
extends SideRules
## "One Button for Everything" (slice 1133): halving. Nettie Larkspur strung one line with a button past
## the beetles, the umbrellas and the boot washer. One of its 16 joints is crossed, so everything starts
## at once. Her lamp lasts for four tests, and four are enough when each one halves what is left.

const ID := "one_button_for_everything"
const PICKS: Array[String] = ["bell", "lights", "stop"]
const HINT: int = 1
## The stages before the joint is put right: everything runs.
const LOUD: Array[String] = ["", "walk", "fix"]
## Joint 1, and from each joint to the next.
const FIRST := Vector2(24.0, 45.1)
const NEXT := Vector2(1.4, -0.1)
const REACH_M: float = 1.5
const LAG_M: float = 0.8


func stages() -> Array[String]:
	return ["walk", "fix", "count", "home", "chosen"]


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["home", "chosen"] else ([] as Array[String])


## On the day the washer is put right the colony stays quiet. Everything starts on a later morning.
func comes_at_once(farm: Node) -> bool:
	return QuestEngine.is_done(farm, WasherQuest.ID) and int(farm.quest_state[WasherQuest.ID].done) < GameClock.get_day_index()


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "button_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


static func is_up(farm: Node) -> bool:
	return farm.quest_state.has(ID) or row_of(farm).stage != ""


## Whether the crossed joint has the beetles, the umbrellas and the washer all going, whatever was
## decided about them before.
static func all_on(farm: Node) -> bool:
	return offered(farm) and row_of(farm).stage in LOUD


# --- The line ---------------------------------------------------------------------

static func joints() -> int:
	return int(tune().joints)


static func spot(joint: int) -> Vector2:
	return FIRST + NEXT * (joint - 1)


## Where the lamp hangs on the line, or 0. While Nettie charges it and until it's clipped on again, it doesn't.
static func lamp_at(farm: Node) -> int:
	return known(farm)[2] if row_of(farm).found > 0 else 0


## The crossed joint. Every farm has its own.
static func crossed(farm: Node) -> int:
	var chance := RandomNumberGenerator.new()
	chance.seed = hash("%d %s" % [farm.world_seed, ID])
	return chance.randi_range(1, joints())


## What the tests have shown, as [first it can be, last it can be, the joint of the last test, or 0].
static func known(farm: Node) -> Array[int]:
	var row: Dictionary = row_of(farm)
	if row.stage != "walk" and row.stage != "fix" or row.value < 10000.0:
		return [1, joints(), 0]
	var all: int = int(row.value)
	return [clampi(all / 10000, 1, joints()), clampi(all / 100 % 100, 1, joints()), clampi(all % 100, 0, joints())]


static func written(first: int, last: int, lamp: int) -> float:
	return first * 10000.0 + last * 100.0 + lamp


static func left(farm: Node) -> int:
	return maxi(int(tune().tests) - int(row_of(farm).found), 0)


static func is_charging(farm: Node) -> bool:
	return row_of(farm).stage == "walk" and GameClock.elapsed_days < row_of(farm).wait_until


## How many tests find one crossed joint among `many`, when each halves what is left.
static func tests_for(many: int) -> int:
	var out: int = 0
	while many > 1:
		many = ceili(many / 2.0)
		out += 1
	return out


static func right_answer() -> int:
	return tests_for(joints() * 2)


static func _numbers(farm: Node) -> Dictionary:
	var now: Array[int] = known(farm)
	return {"joints": SP811.integer(joints()), "tests": SP811.integer(tune().tests), "first": SP811.integer(now[0]), "last": SP811.integer(now[1]),
		"left": SP811.integer(left(farm)), "more": SP811.integer(joints() * 2), "one_by_one": SP811.integer(joints() - 1),
		"clock": CoffeeTruck.clock_text(GameClock.DAY_START_HOUR + row_of(farm).wait_until * GameClock.HOURS_PER_DAY)}


static func hint(farm: Node, value: float) -> String:
	for wrong: Array in tune().wrong:
		if is_equal_approx(value, wrong[0]):
			return line(wrong[1], _numbers(farm))
	return line("wrong_other", _numbers(farm))


# --- The rules --------------------------------------------------------------------

## The joint `who` stands at, or 0.
static func joint_at(farm: Node, who: String, reach: float) -> int:
	return nearest(TryoutCorner.standing(farm, who), reach)


static func nearest(foot: Vector2, reach: float) -> int:
	var best: int = 0
	for joint: int in range(1, joints() + 1):
		var far: float = foot.distance_to(spot(joint))
		if far <= reach:
			reach = far
			best = joint
	return best


## Why the lamp would tell nothing new at this joint, or can't be used now.
static func lamp_problem(farm: Node, joint: int) -> String:
	var now: Array[int] = known(farm)
	var with: Dictionary = _numbers(farm)
	with.joint = SP811.integer(joint)
	if is_charging(farm):
		return line("charging", with)
	if left(farm) == 0:
		return line("empty")
	if joint < now[0]:
		return line("known_good", with)
	return line("known_bad", with) if joint >= now[1] else ""


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if act == "answer" and stage in ["walk", "fix"]:
		# Mending a joint is its number below zero, so a friend's late press is never taken for a test with the
		# lamp, or for the answer in Nettie's book.
		var joint: int = int(arg) if stage == "walk" else -int(arg)
		if arg != roundf(arg) or joint < 1 or joint > joints() or TryoutCorner.standing(farm, who).distance_to(spot(joint)) > REACH_M + LAG_M:
			return no
		if stage == "fix":
			return "" if joint == known(farm)[0] else no
		return lamp_problem(farm, joint)
	if not TryoutCorner.is_at(farm, who):
		return no
	match act:
		"step":
			return "" if stage == "" and arg == "talk" or stage == "walk" and arg == "play" and left(farm) == 0 else no
		"choose":
			return "" if stage == "home" and arg in PICKS else no
		"answer":
			if stage != "count" or arg <= 0.0:
				return no
			var row: Dictionary = farm.side_state[ID]
			return hint(farm, arg) if row.found & HINT and row.value == arg else ""
	return no


func step(farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.found = 0
	if action == "play":
		row.wait_until = GameClock.elapsed_days + tune().charge_h / GameClock.HOURS_PER_DAY
		return {"row": row, "line": line("put_on")}
	row.stage = "walk"
	row.value = written(1, joints(), 0)
	return {"row": row, "line": line("go", _numbers(farm))}


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "count":
		if is_equal_approx(value, right_answer()):
			return {"right": true, "found": 0, "value": 0.0, "stage": "home", "line": line("right", _numbers(farm))}
		return {"right": false, "line": "", "hint": hint(farm, value), "hint_bit": HINT}
	var joint: int = absi(int(value))
	var with := {"joint": SP811.integer(joint)}
	if row.stage == "fix":
		return {"right": true, "found": 0, "value": 0.0, "stage": "count", "line": line("fixed", with)}
	var now: Array[int] = known(farm)
	var steady: bool = joint < crossed(farm)
	if steady:
		now[0] = joint + 1
	else:
		now[1] = joint
	var found: bool = now[0] == now[1]
	with.merge({"first": SP811.integer(now[0]), "last": SP811.integer(now[1])})
	return {"right": true, "value": written(now[0], now[1], joint), "found": row.found + 1, "stage": "fix" if found else "walk",
		"line": line("steady" if steady else "flickers", with) + " " + line("found" if found else "between", with)}


func choose(farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	row.value = 0.0
	return {"row": row, "line": line("end_" + pick, _numbers(farm))}


# --- The page ---------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var farm: Node = GameState
	var with: Dictionary = _numbers(farm)
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage == "count"}
	match row.stage:
		"":
			page.lines = [line("intro"), line("tried"), line("ask", with)]
			page.choices = {"talk": line("start")}
		"walk":
			page.lines = [line("so_far", with)]
			if is_charging(farm):
				page.lines.append(line("charging", with))
				page.notice = ""  # Look again twice a second, so the page knows when the hour is up.
			elif left(farm) == 0:
				page.lines.append(line("is_empty"))
				page.choices = {"play": line("charge")}
			else:
				page.lines.append_array([line("lamp_left", with), line("advice")])
		"fix":
			page.lines = [line("only_one", with)]
		"count":
			page.lines = [line("quiet"), line("halved", with), line("question", with)]
			page.unit = line("unit")
			if row.found & HINT:
				page.explanation = hint(farm, row.value)
				page.lines.push_front(page.explanation)
		"home":
			page.lines = [line("book"), line("name"), line("decide")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick, with)]
	return page
