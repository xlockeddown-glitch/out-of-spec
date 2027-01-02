class_name FarBenchQuest
extends SideRules
## Each notice board has a radio and a job that can be done there even on days
## the giver is traveling. The same set of keys limits what the host accepts.

const HINT := 1 << 9
var id: String
var zone: String
var order: Array[String]
var sender: String


func stages() -> Array[String]:
	return order


func line(key: String, numbers: Dictionary = {}) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/%s/%s" % [id, key])).format(numbers)


func task(lines: Array, key: String, caption: String) -> Dictionary:
	return {"title": line("title"), "lines": lines, "action": &"side_step", "choices": {key: caption}}


func question(row: Dictionary, lines: Array, choices: Dictionary) -> Dictionary:
	if row.found & HINT:
		lines.append(miss(row.stage, row.value))
	return {"title": line("title"), "lines": lines, "action": &"side_answer", "choices": choices, "cost": true}


func card(_row: Dictionary) -> Dictionary:
	return task([line("intro")], "talk", line("start"))


func miss(_stage: String, _answer: float) -> String:
	return ""


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not farm.quest_state.has(id) or QuestEngine.is_done(farm, id) != (stage == order.back()):
		return no
	if zone == PolarDepth.ZONE:
		var grid := PolarDepth.hub_grid_for(farm.world_seed)
		var stop := TunnelRock.at_in(grid, PolarDepth.plan_for(farm.world_seed).sign)
		if not at_hub_stop(farm, who, zone, stop, ZoneDepth.REACH_M):
			return no
	else:
		var board: Vector3 = DeimosHub.DEIMOS_SPOTS.Board if zone == Shuttle.DEIMOS else PhobosHub.SPOTS.Board
		if not FarStop.at(farm, who, zone, board, 0, PhobosHub.REACH_M):
			return no
	sender = who
	var row: Dictionary = farm.side_state[id]
	var page := card(row)
	if page.get("action") != StringName("side_" + act) or not page.get("choices", {}).has(arg):
		return no
	if act == "answer" and row.found & HINT and row.value == arg:
		return miss(stage, arg)
	return ""


func step(_farm: Node, row: Dictionary, _key: String) -> Dictionary:
	row.stage = order.front() if row.stage == "" else order[order.find(row.stage) + 1]
	return {"row": row, "line": card(row).lines[0]}


func judge(_farm: Node, row: Dictionary, answer: float) -> Dictionary:
	var why := miss(row.stage, answer)
	if why != "":
		return {"right": false, "line": why, "hint": "", "hint_bit": HINT}
	var next: String = order[order.find(row.stage) + 1]
	row.stage = next
	row.found = 0
	row.value = answer
	return {"right": true, "stage": next, "found": 0, "line": card(row).lines[0]}


func open_board(hub: Node, notices: Callable) -> void:
	# The balloon is finished for good, so its board goes back to the notices. The moon tools stay in use.
	if not GameState.quest_state.has(id) or (zone == PolarDepth.ZONE and SideCase.stage_of(GameState, id) == order.back()):
		notices.call()
		return
	var job := self  # The page keeps this rule alive while it is open.
	SideCardUI.open_for(hub, id, func(row: Dictionary) -> Dictionary:
		var page := job.card(row)
		page.again = "Read the notices"
		page.again_action = func(ui: SideCardUI) -> void:
			ui.queue_free()
			notices.call()
		return page)
