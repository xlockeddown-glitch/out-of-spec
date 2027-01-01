class_name MindTheNetQuest
extends SideRules
## "Mind the Net" (slice 1030): the Tollivers haven't made one catch since they came to Mars. The
## player tests the net, watches four tries, and says where Bruno was each time.

const ID := "mind_the_net"
const TRIES: int = 4
const SEEN: int = (1 << TRIES) - 1
const HINT: int = 1 << TRIES
# Negative, so a late choice never counts as a length.
const ELSEWHERE := -1.0
const SLOW := -2.0
const LOW := -3.0


func stages() -> Array[String]:
	return ["asked", "dropped", "safe", "seen", "told", "done"]


static func sag_cm() -> float:
	return CatchAct.tune().net_cm - CatchAct.tune().stop_cm


static func line(key: String) -> String:
	return worded(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))


static func worded(words: String) -> String:
	if not words.contains("{"):
		return words
	var tune: Dictionary = CatchAct.tune()
	return words.format({"net": SP811.integer(tune.net_cm), "stop": SP811.integer(tune.stop_cm), "sag": SP811.integer(sag_cm())})


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func stage(farm: Node) -> String:
	return farm.side_state.get(ID, SideCase.EMPTY).stage


## Whether the test bag lies in the net and not on its line.
static func dropped(farm: Node) -> bool:
	return stage(farm) == "dropped"


## The host's own copy of the walker decides, by the nearer of Zaza and the measuring pole.
static func is_near(farm: Node, who: String) -> bool:
	if who in farm._in_transit or farm.is_camping(who):
		return false
	var pose: Array = farm._walkers().area_poses(CircusTank.ID).get(who, [])
	if pose.is_empty():
		return false
	var at: Vector3 = CoopWalkers.spot(pose)
	var area: WalkArea = WalkArea.get_area(CircusTank.ID)
	return CircusTank.CELLS.values().any(func(cell: Vector2i) -> bool:
		return at.distance_to(area.cell_to_world(cell)) <= WalkArea.REACH_M + 0.5)


func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or not is_near(farm, who):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"asked": return "" if act == "step" and arg == "play" else no
		"safe": return "" if act == "read" and arg < TRIES else no
		"told": return "" if act == "step" and arg == "serve" else no
	if act != "answer" or at_stage not in ["dropped", "seen"]:
		return no
	if at_stage == "seen" and arg not in [ELSEWHERE, SLOW, LOW]:
		return no
	if at_stage == "dropped" and arg < 0:
		return line("negative")
	return hint(at_stage, arg) if row.found & HINT and row.value == arg else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"talk": "asked", "play": "dropped", "serve": "done"}[action]
	return {"row": row, "line": card(row).lines[0]}


func read(_farm: Node, row: Dictionary, attempt: int) -> Dictionary:
	if row.found & SEEN == SEEN:
		row.stage = "seen"
	return {"row": row, "line": line("try_%d" % attempt)}


static func hint(at_stage: String, value: float) -> String:
	if at_stage == "seen":
		return line("slow" if value == SLOW else "low")
	if is_equal_approx(value, CatchAct.tune().stop_cm):
		return line("floor")
	return line("added" if is_equal_approx(value, CatchAct.tune().net_cm + CatchAct.tune().stop_cm) else "subtract")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var seen: bool = row.stage == "seen"
	if value == ELSEWHERE if seen else absf(value - sag_cm()) <= CatchAct.tune().slip_cm:
		return {"right": true, "found": SEEN if seen else 0, "stage": "told" if seen else "safe", "line": line("right" if seen else "good_net")}
	return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step"}
	match row.stage:
		"":
			page.lines = [line("intro"), line("why"), line("first")]
			page.choices = {"talk": line("start")}
		"asked":
			page.lines = [line("bag"), line("pole")]
			page.choices = {"play": line("drop")}
		"dropped":
			page.lines = [line("stopped"), line("question_dropped")]
			page.unit = line("unit")
		"safe":
			page.lines = [line("good_net"), line("watch")]
			page.action = &"side_read"
			for attempt: int in TRIES:
				if not row.found & (1 << attempt):
					page.choices[attempt] = line("see_%d" % attempt)
		"seen":
			page.lines = [line("blame"), line("question_seen")]
			page.action = &"side_answer"
			page.choices = {SLOW: line("pick_slow"), ELSEWHERE: line("pick_elsewhere"), LOW: line("pick_low")}
		"told":
			page.lines = [line("right"), line("tell")]
			page.choices = {"serve": line("say")}
		"done":
			page.lines = [line("thanks"), line("relief"), line("next")]
	page.cost = row.stage in ["dropped", "seen"]
	if row.found & HINT and page.cost:
		page.explanation = hint(row.stage, row.value)
		page.lines.append(page.explanation)
	return page
