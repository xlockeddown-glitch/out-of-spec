extends RefCounted
## Slice 1160: two players have the same side quest page open. The first one's answer moves the quest on while the
## second one's press is still on its way. That press belongs to the old page, so it may not touch the new stage.

const Case := preload("res://tests/test_side_case.gd")
const Farm := Case.Farm
const GUEST: String = "guest"
## What a player can press on a page, one of every kind.
const PRESSES: Array[Array] = [[&"side_step", "talk"], [&"side_read", 0], [&"side_answer", 1.0], [&"side_choose", "one"]]


## Takes whatever reaches it, in every stage, as the worst quest would: answers are wrong and cost an hour, steps
## and choices move on.
class Takes extends SideRules:
	static var named: Array[String] = []
	static var place: String = ""

	func stages() -> Array[String]:
		return named

	func picks(_stage: String) -> Array[String]:
		return ["one", "two"]

	func place_problem(_farm: Node, _who: String, _stage: String, _act: String, _arg: Variant) -> String:
		return place

	func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
		row.value += 1.0
		return {"row": row, "line": "Taken."}

	func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
		return {"row": row, "line": "Taken."}

	func judge(_farm: Node, _row: Dictionary, _value: float) -> Dictionary:
		return {"right": false, "line": "Taken.", "hint": ""}

	func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
		return {"row": row, "line": "Taken."}


## Calls `body` with a farm that has a guest, and with every stage of the real quest, for each registered quest.
func _each(body: Callable) -> String:
	return Case.new()._solo(func(farm: Farm) -> String:
		var held: Array = [FarmCommands.state, FarmCommands.remote, CoopSession.players.duplicate(), GameClock.morning_waits]
		FarmCommands.state = farm
		CoopSession.players.append(GUEST)
		GameClock.morning_waits = false
		var issue: String = ""
		var walked: int = 0
		for quest: String in SideCase.KEYS:
			var rule: SideRules = SideCase.rules(quest)
			if rule == null:
				issue = quest + " has no rules."
				break
			Takes.named = rule.stages()
			Takes.place = ""
			SideCase.test_rules[quest] = Takes
			issue = body.call(farm, quest, ([""] as Array[String]) + Takes.named)
			SideCase.test_rules.erase(quest)
			farm.side_state[quest] = SideCase.EMPTY.duplicate()
			walked += 1
			if issue != "":
				break
		FarmCommands.state = held[0]
		FarmCommands.remote = held[1]
		FarmCommands.guest = false
		CoopSession.players.assign(held[2])
		GameClock.morning_waits = held[3]
		return issue if issue != "" or walked >= 40 else "Only %d quests were walked." % walked)


static func _at(farm: Node, quest: String, stage: String) -> void:
	farm.side_state[quest] = SideCase.EMPTY.merged({"stage": stage, "value": 3.0 if stage != "" else 0.0}, true)


## A guest presses while its page shows `from`, and its press reaches the host when the quest is at `to`.
func _press(farm: Node, quest: String, press: Array, from: String, to: String) -> Dictionary:
	var said: Array = []
	_at(farm, quest, from)
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_at(farm, quest, to)
		FarmCommands.guest = false
		var done: Variant = FarmCommands.execute(GUEST, action, arguments)
		FarmCommands.guest = true
		return done
	FarmCommands.guest = true
	(func() -> void: said.append(await FarmCommands.request(press[0], [quest, press[1]]))).call()
	FarmCommands.guest = false
	return said[0] if said.size() == 1 and said[0] is Dictionary else {}


func test_no_late_press_reaches_the_next_stage() -> String:
	return _each(func(farm: Farm, quest: String, stages: Array[String]) -> String:
		for from: String in stages:
			for to: String in stages:
				if from == to:
					continue
				for press: Array in PRESSES:
					var clock: float = GameClock.elapsed_days
					var reply: Dictionary = _press(farm, quest, press, from, to)
					var after: Dictionary = farm.side_state[quest].duplicate()
					_at(farm, quest, to)
					if after != farm.side_state[quest] or GameClock.elapsed_days != clock:
						return "%s: a %s from '%s' was taken in '%s'." % [quest, press[0], from, to]
					if reply.get("ok", true) or reply.get("line") != SideCase.words("moved_on"):
						return "%s: a late %s was told %s." % [quest, press[0], reply]
		return "")


func test_a_press_in_time_still_counts() -> String:
	return _each(func(farm: Farm, quest: String, stages: Array[String]) -> String:
		for stage: String in stages.slice(1):
			for press: Array in PRESSES:
				var clock: float = GameClock.elapsed_days
				var reply: Dictionary = _press(farm, quest, press, stage, stage)
				if not str(reply.get("line", "")).begins_with("Taken.") or farm.side_state[quest].by != GUEST:
					return "%s: a %s in '%s' was told %s." % [quest, press[0], stage, reply]
				if (GameClock.elapsed_days > clock) != (press[0] == &"side_answer"):
					return quest + ": only the wrong answer takes time."
		return "")


## A quest may say more than the plain line, such as the result of the question that was just solved.
func test_the_quest_has_its_own_word_for_it() -> String:
	return _each(func(farm: Farm, quest: String, stages: Array[String]) -> String:
		for said: String in ["It was six.", SideCase.words("refused")]:
			Takes.place = said
			var wanted: String = said if said == "It was six." else SideCase.words("moved_on")
			var reply: Dictionary = _press(farm, quest, PRESSES[2], stages[1], stages[2])
			if reply.get("ok", true) or reply.get("line") != wanted:
				return "%s: '%s' became %s." % [quest, said, reply]
		return "")


func test_the_command_takes_a_stage() -> String:
	for press: Array in PRESSES:
		var action: StringName = press[0]
		for bad: Array in [[1], ["read", "read"]]:
			if FarmCommands.problem(action, [Case.ID, press[1]] + bad) == "":
				return "%s takes %s as its stage." % [action, bad]
		for good: Array in [[], [""], ["read"]]:
			if FarmCommands.problem(action, [Case.ID, press[1]] + good) != "":
				return "%s refuses the stage %s." % [action, good]
	return ""


## Wendell's Ruler asks two numbers in a row: how many millimeters it reads too much, then the real height.
## 18 is the first answer, and a wrong one to the second.
func test_a_late_right_answer_over_the_network() -> String:
	var ruler := preload("res://tests/test_wendells_ruler.gd").new()
	var quest: String = RulerQuest.ID
	var synced := func(farm: Node, guest: Node) -> bool:
		ruler.net._host_sync.send_farm()
		return ruler.net._both(func() -> bool: return guest.commands.state.side_state[quest] == farm.side_state[quest])
	return ruler.net._play(func(farm: Node, guest: Node) -> String:
		ruler.Offers._before_ruler(farm)
		farm.side_quests()
		for who: String in [ruler.HOST, ruler.net._id(guest)]:
			ruler.keys._home(farm, who)
		if not ruler._compare(farm) or not farm.side_answer(quest, 3.0).ok or not ruler._lay(farm) or not synced.call(farm, guest):
			return "The guest doesn't see the first question."
		if not farm.side_answer(quest, 18.0).ok:
			return "The host's answer failed."
		var clock: float = GameClock.elapsed_days
		var row: Dictionary = farm.side_state[quest].duplicate()
		var reply: Variant = ruler.net._ask(guest, &"side_answer", [quest, 18.0])
		if not reply is Dictionary or reply.ok or reply.line != SideCase.words("moved_on"):
			return "The late answer was told %s." % reply
		if farm.side_state[quest] != row or GameClock.elapsed_days != clock:
			return "The late answer was judged as an answer to the second question."
		if not synced.call(farm, guest):
			return "The guest doesn't see the second question."
		reply = ruler.net._ask(guest, &"side_answer", [quest, 163.2])
		return "" if reply is Dictionary and reply.ok and farm.side_state[quest].stage == "height" else "The next answer was told %s." % reply)
