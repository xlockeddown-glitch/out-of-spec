class_name UpshawJob
extends SideRules
## The desk and the lobby already have a conversation and a reach check. Leopold shares Aurelia's.
## The last bit keeps the explanation on a card after a reload or another player's reading.
const HINT := 1 << 9
var id: String
var person := "aurelia"


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "upshaw")


func line(key: String, substitutions: Dictionary = {}) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/%s/%s" % [id, key])).format(substitutions)


func offered(farm: Node) -> bool:
	return farm.quest_state.has(id) and not QuestEngine.is_done(farm, id)


func place_problem(farm: Node, who: String, _stage: String, act: String, arg: Variant) -> String:
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who):
		return SideCase.words("refused")
	if person == "merritt" and ElevatorTop.merritt_up(farm.elevator_state, GameClock.get_hour()):
		return line("away")
	var why := ElevatorTalk.talk_problem(farm, who, person)
	if why != "":
		return why
	var row: Dictionary = farm.side_state[id]
	var refusal := problem(row, act, arg)
	if refusal == "" and act == "answer" and row.found & HINT and row.value == arg and costs(arg):
		return mistake(arg)
	return refusal


## If a damaged book has every reading while still asking for one, let the
## player repeat the last one. SideCase treats an already marked bit as a replay.
func mended(row: Dictionary) -> void:
	match row.stage:
		"views", "counts":
			row.found &= 3
			if row.found == 3:
				row.found = 1
		"cold":
			row.found &= 7
			if row.found == 7:
				row.found = 3
		"warm":
			row.found = (row.found & 56) | 7
			if row.found == 63:
				row.found = 31


func problem(_row: Dictionary, _act: String, _arg: Variant) -> String:
	return SideCase.words("refused")


func numbers() -> Dictionary:
	return {}


func page(row: Dictionary, lines: Array, action: StringName = &"side_step", choices: Dictionary = {}) -> Dictionary:
	var out := {"title": line("title"), "lines": lines, "action": action, "choices": choices, "cost": action == &"side_answer"}
	if row.found & HINT:
		out.explanation = line("hint", numbers())
		out.lines.append(out.explanation)
	return out


func advance(row: Dictionary, stage: String, words: String = "") -> Dictionary:
	row.stage = stage
	return {"row": row, "line": words}


func mistake(_value: float) -> String:
	return line("wrong", numbers())


func answer(right: bool, stage: String, value: float = 0.0) -> Dictionary:
	if not right:
		return {"right": false, "line": "", "hint": mistake(value), "hint_bit": HINT}
	return {"right": true, "stage": stage, "found": 0, "line": ""}


func card(_row: Dictionary) -> Dictionary:
	return {}


static func describe(row: Dictionary, quest: String) -> Dictionary:
	var job := SideCase.rules(quest) as UpshawJob
	return job.card(row)
