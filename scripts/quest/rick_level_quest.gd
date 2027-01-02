class_name RickLevelQuest
extends SideRules
## Positive readings are to the right, as seen from the marked end of the tool.

const ID := "the_shelf_that_wont_stay_level"
const NPC := "rill"
const STAGES: Array[String] = ["first", "reverse", "explain", "screw", "tape", "done"]
const TAPE: Array[String] = ["turn", "marks", "check"]
const DIAGNOSES: Array[String] = ["shelf_only", "tool_only", "both"]
const CHECK := 20
const HINT := 1 << 2


static func line(key: String, more: Dictionary = {}) -> String:
	return NearlyQuest.words_of(ID, key, more)


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "rick_level")


static func offset(turns: float) -> float:
	return tune().shelf_marks + turns


static func reading(turns: float, reversed: bool) -> float:
	return tune().tool_marks + offset(turns) * (-1 if reversed else 1)


static func caption(marks: float) -> String:
	if marks == 0:
		return line("center").format({"marks": SP811.integer(0)})
	var count := roundi(absf(marks))
	return line("left" if marks < 0 else "right", {"marks": SP811.integer(count), "unit": line("mark" if count == 1 else "marks")})


static func tape_text(pick: String) -> String:
	return line("tape_" + pick, {"reading": caption(tune().tool_marks)})


static func available(farm: Node, who: String) -> bool:
	return (NearlyQuest.offers(farm, ID) or QuestEngine.is_done(farm, ID)) \
		and not ChanceTalk.busy(farm, NPC) and not farm.is_camping(who) and not farm._in_transit.has(who) \
		and farm.place_of(who) == ZonePresence.FARM and not farm._walkers().is_in_area(who) \
		and farm.npc_reach_problem(NPC, who) == ""


func mended(row: Dictionary) -> void:
	if row.stage == "screw":
		row.value = clampf(roundf(row.value), -tune().screw_limit, tune().screw_limit)


func stages() -> Array[String]:
	return STAGES


func picks(stage: String) -> Array[String]:
	return TAPE if stage in ["tape", "done"] else ([] as Array[String])


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	if not available(farm, who):
		return SideCase.words("refused")
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"":
			if act == "step" and arg == "talk":
				return ""
		"first", "reverse":
			if act == "read" and arg == STAGES.find(stage):
				return ""
		"explain":
			if act == "answer" and arg in [10.0, 11.0, 12.0]:
				return line("split_hint") if row.found & HINT and row.value == arg else ""
		"screw":
			if act == "answer" and (arg == CHECK or (arg == floorf(arg) and absf(arg - row.value) == 1 and absf(arg) <= tune().screw_limit)):
				if arg == CHECK and row.found & HINT:
					return mug(row.value)
				return ""
		"tape":
			if act == "choose":
				return ""
	return SideCase.words("refused")


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "first"
	return {"row": row, "line": line("set_down")}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	row.stage = STAGES[thing + 1]
	return {"row": row, "line": caption(reading(0, thing == 1))}


func costs(value: float) -> bool:
	return value >= 10


static func mug(turns: float) -> String:
	var slope := offset(turns)
	return line("steady" if slope == 0 else ("slides" if slope > 0 else "slides_back"))


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "explain":
		if value == 12:
			return {"right": true, "stage": "screw", "value": 0, "found": 3, "line": line("split", {
				"shelf": SP811.integer(roundi(absf(offset(0)))), "tool": SP811.integer(roundi(absf(tune().tool_marks)))})}
		return {"right": false, "hint_bit": HINT, "line": line("split_hint")}
	if value != CHECK:
		return {"right": true, "stage": "screw", "found": 3, "line": ""}
	return {"right": offset(row.value) == 0, "stage": "tape", "value": row.value, "hint_bit": HINT, "line": mug(row.value)}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "done"
	return {"row": row, "line": line("thanks").format({"tape": tape_text(pick)})}


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer",
		"again": line("other_talk"), "again_action": other_talk, "cost": row.stage in ["explain", "screw"]}
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("ask")]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"first", "reverse":
			var first: bool = row.stage == "first"
			page.lines = [line("set_down" if first else "turn_around")]
			page.action = &"side_read"
			page.choices[0 if first else 1] = line("lay" if first else "flip")
		"explain":
			page.lines = [line("explain")]
			for i: int in DIAGNOSES.size():
				page.choices[float(10 + i)] = line(DIAGNOSES[i])
			if row.found & HINT:
				page.explanation = line("split_hint")
		"screw":
			page.lines = [line("adjust")]
			if row.value > -tune().screw_limit:
				page.choices[float(row.value - 1)] = line("lower")
			if row.value < tune().screw_limit:
				page.choices[float(row.value + 1)] = line("raise")
			page.choices[float(CHECK)] = line("mug")
			if row.found & HINT:
				page.explanation = mug(row.value)
		"tape":
			page.lines = [line("steady"), line("label")]
			page.action = &"side_choose"
			for pick: String in TAPE:
				page.choices[pick] = tape_text(pick)
		"done":
			page.lines = [line("thanks").format({"tape": tape_text(row.pick if row.pick in TAPE else TAPE[0])})]
	return page


static func other_talk(page: SideCardUI) -> void:
	var from: Variant = page.get_parent()
	page.tree_exited.connect(func() -> void:
		if is_instance_valid(from) and from.is_inside_tree() and not QuestsUI.other_panel_open(from.get_tree()):
			NpcTalk.talk_rick_other(from), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	page.queue_free()


static func open(from: Node) -> bool:
	if QuestsUI.other_panel_open(from.get_tree()) or not available(GameState, GameState.local_player_id):
		return false
	if QuestEngine.is_done(GameState, ID):
		return false
	SideCardUI.open_for(from, ID, card)
	return true
