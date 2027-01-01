class_name CloudQuest
extends SideRules
## "Posy Waved at a Cloud" (slice 1122): the cloud was the rest of the camp's parachute, and her mitten just
## covered it at arm's length. The player tries a stick with two sliding wires on the pod, finds out that
## twice as far away looks half as wide, and works out how far away the parachute was.
##
## Sliding the wires and reading them comes in below zero and costs no time.

const ID := "posy_waved_at_a_cloud"
const PICKS: Array[String] = ["keep", "trade", "invite"]
const WIDER := -11.0
const CLOSER := -12.0
const READ := -13.0
## Answers have numbers of their own below zero, so one that arrives late is never taken for an answer to the next question.
const SAME := -21.0
const HALF := -22.0
const QUARTER := -23.0
const ANSWERS: Array[float] = [SAME, HALF, QUARTER]
const SLIP_SAME := 1
const SLIP_QUARTER := 2
const SLIP_FAR := 4
## Bram keeps this many sheets in one of the endings.
const KEPT := 3


func stages() -> Array[String]:
	return ["asked", "fits", "half", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value in ANSWERS


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "distance_stick")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


# --- The stick -------------------------------------------------------------------

## How wide something looks on the stick, in centimeters.
static func looks_cm(wide_m: float, away_m: float) -> float:
	return wide_m / away_m * tune().arm_cm


static func pod_cm() -> int:
	return roundi(looks_cm(tune().pod_m, tune().near_m))


## How far away something is that looks as wide as the mitten.
static func far_m() -> float:
	return tune().chute_m / tune().mitten_cm * tune().arm_cm


static func times() -> float:
	return tune().chute_m * 100.0 / tune().mitten_cm


static func _words(row: Dictionary) -> Dictionary:
	var t := tune()
	return {"arm": SP811.integer(t.arm_cm), "near": SP811.number(t.near_m, 1), "back": SP811.integer(roundi(t.near_m * 2.0)),
		"cm": SP811.integer(int(row.value)), "gap": SP811.integer(pod_cm()), "half": SP811.integer(pod_cm() / 2),
		"quarter": SP811.integer(pod_cm() / 4), "mitten": SP811.integer(t.mitten_cm), "chute": SP811.integer(t.chute_m),
		"times": SP811.integer(roundi(times())), "far": SP811.integer(roundi(far_m())),
		"left": SP811.integer(t.sheets - KEPT)}


# --- The rules -------------------------------------------------------------------

## The lowest number still in the basket: Bram may have kept the first few, and the blanket takes the next six.
static func first_sheet(farm: Node) -> int:
	return 1 + (KEPT if farm.side_state[ID].pick == "keep" else 0) \
		+ (int(BlanketQuest.tune().sheets) if farm.side_state[BlanketQuest.ID].stage != "" else 0)


func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or farm.is_camping(who) or not HillQuests.is_at(farm, who, "posy"):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer":
		return no
	match at_stage:
		"asked":
			if arg == WIDER:
				return "" if row.value < tune().most_cm else line("widest")
			if arg == CLOSER:
				return "" if row.value > tune().least_cm else line("closest")
			if arg != READ:
				return no
			return "" if int(row.value) == pod_cm() else line("too_close" if row.value < pod_cm() else "too_far")
		"fits":
			if arg not in [SAME, HALF, QUARTER]:
				return no
			return _hint(row, arg) if arg != HALF and row.found & _slip(row.stage, arg) else ""
		"half":
			if arg in ANSWERS:
				return no
			if arg <= 0.0:
				return line("negative")
			return _hint(row, arg) if row.found & SLIP_FAR and row.value == arg else ""
	return no


func step(_farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	row.found = 0
	row.value = float(tune().start_cm)
	return {"row": row, "line": card(row).lines[0]}


static func _slip(at_stage: String, value: float) -> int:
	return SLIP_FAR if at_stage == "half" else SLIP_SAME if value == SAME else SLIP_QUARTER


static func _hint(row: Dictionary, value: float) -> String:
	if row.stage == "fits":
		return line("wrong_same" if value == SAME else "wrong_quarter")
	if absf(value - times()) <= 0.5:
		return line("wrong_times", _words(row))
	return line("wrong_near" if value < tune().near_m * 2.0 else "wrong_far")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "asked" and value != READ:
		var gap: float = row.value + tune().slide_cm * (1 if value == WIDER else -1)
		return {"right": true, "stage": "asked", "value": gap, "found": 0, "line": line("gap", {"cm": SP811.integer(int(gap))})}
	var right := true
	if row.stage == "fits":
		right = value == HALF
	elif row.stage == "half":
		right = absf(value - far_m()) <= tune().off_m
	if not right:
		return {"right": false, "line": "", "hint": _hint(row, value), "hint_bit": _slip(row.stage, value),
			"value": value if row.stage == "half" else row.value}
	var next: Dictionary = row.duplicate()
	next.stage = stages()[stages().find(row.stage) + 1]
	next.found = 0
	next.value = 0.0
	return {"right": true, "stage": next.stage, "found": 0, "value": 0.0, "line": card(next).lines[0]}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick, _words(row))}


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	var with := _words(row)
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("mitten")]
			page.choices = {"talk": line("start")}
		"asked":
			page.keep_focus = true
			page.lines = [line("stick", with), line("pod", with)]
			page.choices = {CLOSER: line("closer"), WIDER: line("wider"), READ: line("read")}
		"fits":
			page.cost = true
			page.lines = [line("fits", with), line("question")]
			page.choices = {SAME: line("same", with), HALF: line("half", with), QUARTER: line("quarter", with)}
			for wrong: float in [SAME, QUARTER]:
				if row.found & _slip(row.stage, wrong):
					page.choices.erase(wrong)
					page.explanation = _hint(row, wrong)
		"half":
			page.cost = true
			page.lines = [line("right", with), line("question_far", with)]
			page.unit = line("unit")
			if row.found & SLIP_FAR:
				page.explanation = _hint(row, row.value)
		"told":
			page.action = &"side_choose"
			page.lines = [line("found", with), line("bram"), line("what")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick, with), line("thread")]
	# A hint takes the place of what was said first, so the small screen has room for both it and the question.
	if page.has("explanation"):
		page.lines = [page.lines[-1], page.explanation]
	return page
