class_name BlanketQuest
extends SideRules
## "Room for Everyone" (slice 1123): the parachute becomes one big supper blanket. Four pegs can have every
## side right and still lean, so the player moves them until both tapes from corner to corner read the same.
## Then it comes out who sewed the parachute, and whose sheet was number 114.
##
## Moving the pegs, laying the blanket and asking Quade come in below zero and cost no time.

const ID := "room_for_everyone"
const PICKS: Array[String] = ["names", "thanks", "seat"]
const LEFT := -11.0
const RIGHT := -12.0
const LAY := -13.0
const ASK := -14.0
## Answers have numbers of their own below zero, so one that arrives late is never taken for an answer to the next question.
## Why the blanket doesn't fit:
const FERRO := -21.0
const SHRANK := -22.0
const LEAN := -23.0
## Are two equal tapes enough?
const NO := -24.0
const YES := -25.0
const ANSWERS: Array[float] = [FERRO, SHRANK, LEAN, NO, YES]
const SLIP_FERRO := 1
const SLIP_SHRANK := 2
const SLIP_YES := 4


func stages() -> Array[String]:
	return ["asked", "leans", "square", "sewed", "told", "chosen"]


func picks(at_stage: String) -> Array[String]:
	return PICKS if at_stage in ["told", "chosen"] else ([] as Array[String])


func costs(value: float) -> bool:
	return value >= 0.0 or value in ANSWERS


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "supper_blanket")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.groundfall_stage == "landed" and farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


## The pegs are in once the quest starts, and the blanket lies there from the day it fits.
static func is_laid(farm: Node) -> bool:
	return farm.side_state[ID].stage in ["square", "sewed", "told", "chosen"]


## Quade speaks by radio while the ring is up, and in person once it is down.
static func by_quade(farm: Node, key: String) -> String:
	return line(key + ("_down" if VoteCase.ending_of(farm) == VoteCase.DOWN else "_stay"))


# --- The pegs --------------------------------------------------------------------

## Near left, near right, far right and far left, in meters from the middle. The sides never change length.
static func pegs(lean: float) -> Array[Vector2]:
	var half := Vector2(tune().long_m, tune().short_m * cos(deg_to_rad(lean))) * 0.5
	var slip: float = tune().short_m * sin(deg_to_rad(lean)) * 0.5
	return [Vector2(-half.x - slip, half.y), Vector2(half.x - slip, half.y), Vector2(half.x + slip, -half.y), Vector2(-half.x + slip, -half.y)]


## Corner to corner: near left to far right, and near right to far left.
static func tapes_m(lean: float) -> Array[float]:
	var at := pegs(lean)
	return [at[0].distance_to(at[2]), at[1].distance_to(at[3])]


static func _m(meters: float) -> String:
	return SP811.number(meters, 2)


static func _words(row: Dictionary) -> Dictionary:
	var tapes := tapes_m(row.value if row.stage == "leans" else 0.0)
	return {"long": SP811.number(tune().long_m, 1), "short": SP811.number(tune().short_m, 1), "one": _m(tapes[0]), "two": _m(tapes[1]),
		"even": _m(tapes_m(0.0)[0])}


# --- The rules -------------------------------------------------------------------

func place_problem(farm: Node, who: String, at_stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or farm.is_camping(who) or not HillQuests.is_at(farm, who, "tamsin"):
		return no
	var row: Dictionary = farm.side_state[ID]
	match at_stage:
		"": return "" if act == "step" and arg == "talk" else no
		"told": return "" if act == "choose" and arg in PICKS else no
	if act != "answer":
		return no
	match at_stage:
		"asked":
			if arg not in [FERRO, SHRANK, LEAN]:
				return no
			return _hint(at_stage, arg) if arg != LEAN and row.found & _slip(at_stage, arg) else ""
		"leans":
			if arg == LEFT:
				return "" if row.value > -tune().most_deg else line("no_more")
			if arg == RIGHT:
				return "" if row.value < tune().most_deg else line("no_more")
			return no if arg != LAY else "" if row.value == 0.0 else line("misses")
		"square":
			if arg not in [NO, YES]:
				return no
			return _hint(at_stage, arg) if arg == YES and row.found & SLIP_YES else ""
		"sewed":
			return "" if arg == ASK else no
	return no


func step(farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": card_of(farm, row).lines[0]}


static func _slip(at_stage: String, value: float) -> int:
	return SLIP_YES if at_stage == "square" else SLIP_FERRO if value == FERRO else SLIP_SHRANK


static func _hint(at_stage: String, value: float) -> String:
	return line("wrong_yes" if at_stage == "square" else "wrong_ferro" if value == FERRO else "wrong_shrank")


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if value in [LEFT, RIGHT]:
		var moved: Dictionary = row.duplicate()
		moved.value = row.value + tune().step_deg * (1 if value == RIGHT else -1)
		return {"right": true, "stage": "leans", "value": moved.value, "found": 0, "line": line("moved", _words(moved))}
	if row.stage == "asked" and value != LEAN or row.stage == "square" and value != NO:
		return {"right": false, "line": "", "hint": _hint(row.stage, value), "hint_bit": _slip(row.stage, value), "value": row.value}
	var next: Dictionary = row.duplicate()
	next.stage = stages()[stages().find(row.stage) + 1]
	next.found = 0
	next.value = float(tune().start_deg) if next.stage == "leans" else 0.0
	return {"right": true, "stage": next.stage, "found": 0, "value": next.value, "line": card_of(farm, next).lines[0]}


func choose(farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": _end(farm, pick)}


static func _end(farm: Node, pick: String) -> String:
	return by_quade(farm, "end_seat") if pick == "seat" else line("end_" + pick)


# --- The page --------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	return card_of(GameState, row)


static func card_of(farm: Node, row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": false}
	var with := _words(row)
	match row.stage:
		"":
			page.action = &"side_step"
			page.lines = [line("intro"), line("pegs")]
			page.choices = {"talk": line("start")}
		"asked":
			page.cost = true
			page.lines = [line("sides", with), line("question")]
			page.choices = {FERRO: line("ferro_wrong"), SHRANK: line("shrank"), LEAN: line("lean")}
			for wrong: float in [FERRO, SHRANK]:
				if row.found & _slip(row.stage, wrong):
					page.choices.erase(wrong)
					page.explanation = _hint(row.stage, wrong)
		"leans":
			page.keep_focus = true
			page.lines = [line("leaning"), line("tapes", with)]
			page.choices = {LEFT: line("left"), RIGHT: line("right"), LAY: line("lay")}
		"square":
			page.cost = true
			page.lines = [line("fits", with), line("next_time")]
			page.choices = {YES: line("yes"), NO: line("no")}
			if row.found & SLIP_YES:
				page.choices.erase(YES)
				page.explanation = _hint(row.stage, YES)
		"sewed":
			page.lines = [line("remembered"), by_quade(farm, "sewed")]
			page.choices = {ASK: line("ask_114")}
		"told":
			page.action = &"side_choose"
			page.lines = [by_quade(farm, "took"), line("myself")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [_end(farm, row.pick), by_quade(farm, "socks")]
	# A hint takes the place of what was said first, so the small screen has room for both it and the question.
	if page.has("explanation"):
		page.lines = [page.lines[-1], page.explanation]
	return page
