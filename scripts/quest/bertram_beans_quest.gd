class_name BertramBeansQuest
extends SideRules

const ID := "how_many_beans"
const NPC := "bertram"
const STAGES: Array[String] = ["small", "large", "full", "empty", "count", "done"]
const HINT := 1 << 4


static func line(key: String, more: Dictionary = {}) -> String:
	return NearlyQuest.words_of(ID, key, more)


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "bertram_beans")


static func mass(reading: int) -> int:
	var data := tune()
	var true_g: float = [data.small * data.bean_g, data.large * data.bean_g,
		data.jar_g + data.beans * data.bean_g, data.jar_g][reading]
	return roundi(true_g)


static func each() -> float:
	return float(mass(1)) / tune().large


static func counts() -> Array[int]:
	var net: float = mass(2) - mass(3)
	return [roundi(net / each()), roundi(net / (float(mass(0)) / tune().small)),
		roundi(float(mass(2)) / each() / 10.0) * 10]


static func figures() -> Dictionary:
	var amounts := counts()
	var plate: int = int(tune().plate)
	return {
		"small": SP811.integer(int(tune().small)), "large": SP811.integer(int(tune().large)),
		"plate": SP811.integer(plate), "beans": SP811.integer(amounts[0]),
		"plates": SP811.integer(floori(float(amounts[0]) / plate)),
		"short_small": SP811.integer(floori(float(amounts[1] - amounts[0]) / plate)),
		"short_full": SP811.integer(floori(float(amounts[2]) / plate) - floori(float(amounts[0]) / plate)),
		"each": SP811.number(each(), 2), "net": SP811.integer(mass(2) - mass(3)) + " g",
	}


static func reading(index: int) -> String:
	return SP811.integer(mass(index)) + " g"


static func near(farm: Node, who: String) -> bool:
	if ChanceTalk.busy(farm, NPC) or farm.is_camping(who) or farm._in_transit.has(who) \
			or QuietCase.inside_problem(farm, who) != "" or BedsCase.is_night(farm.quiet_state):
		return false
	var walkers: Node = farm._walkers()
	var at: Vector3 = walkers.spot(walkers.area_poses(QuietHouse.ID)[who])
	var station := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS[NPC])
	return at.is_finite() and at.distance_to(station) <= WalkArea.REACH_M + 0.5


func stages() -> Array[String]:
	return STAGES


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	if not NearlyQuest.offers(farm, ID) or not near(farm, who):
		return SideCase.words("refused")
	if stage == "" and act == "step" and arg == "talk":
		return ""
	if stage in ["small", "large", "full", "empty"] and act == "read" and arg == STAGES.find(stage):
		return ""
	if stage == "count" and act == "answer" and arg in counts():
		var row: Dictionary = farm.side_state[ID]
		return feedback(arg) if row.found & HINT and row.value == arg else ""
	return SideCase.words("refused")


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "small"
	return {"row": row, "line": ""}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	row.stage = STAGES[thing + 1]
	return {"row": row, "line": reading(thing)}


static func feedback(answer: float) -> String:
	return line("few_sample" if answer == counts()[1] else "with_jar", figures())


func judge(_farm: Node, _row: Dictionary, value: float) -> Dictionary:
	if value == counts()[0]:
		return {"right": true, "stage": "done", "line": line("thanks", figures())}
	return {"right": false, "hint_bit": HINT, "line": feedback(value)}


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_read",
		"again": line("other_talk"), "again_action": other_talk}
	var numbers := figures()
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("ask", numbers)]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"small", "large", "full", "empty":
			var index := STAGES.find(row.stage)
			page.lines = [line("measure")]
			page.choices[index] = line(row.stage, numbers)
		"count":
			page.lines = [line("question")]
			page.action = &"side_answer"
			var amounts := counts()
			for amount: int in [amounts[1], amounts[0], amounts[2]]:
				page.choices[float(amount)] = SP811.integer(amount)
			if row.found & HINT:
				page.explanation = feedback(row.value)
		"done":
			page.lines = [line("thanks", numbers), line("how", numbers)]
	return page


static func open(from: Node) -> bool:
	if QuestsUI.other_panel_open(from.get_tree()) or not NearlyQuest.offers(GameState, ID) \
			or not near(GameState, GameState.local_player_id):
		return false
	SideCardUI.open_for(from, ID, card)
	return true


static func other_talk(page: SideCardUI) -> void:
	var from: Variant = page.get_parent()
	page.tree_exited.connect(func() -> void:
		if is_instance_valid(from) and from.is_inside_tree() and not QuestsUI.other_panel_open(from.get_tree()):
			QuietUI.open_for(from, NPC), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	page.queue_free()


static func soup_out(hour: float, day: int) -> bool:
	var data := tune()
	return hour >= data.soup_hour and posmod(day, int(data.soup_every_days)) == 0
