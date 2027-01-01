class_name WasherQuest
extends SideRules
## "Four Times the Boot Washer" (slice 1132): what grows by 16 and what by 64. Roz Tandy built a boot
## washer four times as long, wide and high. The soap works on the walls, so it needs 16 times as much,
## and the water fills the inside, so it needs 64 times as much. She swapped the two, and the foam covers
## the Works Yard. Tiles of the small washer's side are laid on the big one's side first.

const ID := "four_times_the_boot_washer"
const PICKS: Array[String] = ["boots", "wheels", "foam"]
const HINT: int = 1
const STEPS: Dictionary[String, Array] = {"": ["talk", "plug"], "plug": ["open", "tiles"], "fill": ["play", "home"]}
## Done with E at the washer. The pages from "tiles" on open there too, and only the first is Nettie's.
const BY_HAND: Array[String] = ["plug", "fill"]
## The stages with a number to work out.
const ASKED: Array[String] = ["soap", "water"]
const BIG := Vector2(-2.6, -42.4)
const SMALL := Vector2(-3.8, -41.2)
## Where the player stands for it, in front of the door.
const FRONT := Vector2(-1.4, -41.2)
const REACH_M: float = 2.2
const LAG_M: float = 0.8


func stages() -> Array[String]:
	return ["plug", "tiles", "soap", "water", "fill", "home", "chosen"]


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["home", "chosen"] else ([] as Array[String])


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "washer_tuning")


static func line(key: String, with: Dictionary = {}) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	return words.format(with) if words.contains("{") else words


static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func row_of(farm: Node) -> Dictionary:
	return farm.side_state.get(ID, SideCase.EMPTY)


static func is_up(farm: Node) -> bool:
	return farm.quest_state.has(ID) or row_of(farm).stage != ""


# --- The sum ----------------------------------------------------------------------

## How many sides of the small washer cover one side of the big one.
static func tiles() -> int:
	return int(tune().times) ** 2


## How many small washers fit inside the big one.
static func boxes() -> int:
	return int(tune().times) ** 3


static func right_for(stage: String) -> int:
	return {"tiles": tiles(), "soap": tiles() * int(tune().soap), "water": boxes() * int(tune().water)}[stage]


## What Roz put in: the two numbers the wrong way round.
static func used(stage: String) -> int:
	return {"soap": boxes() * int(tune().soap), "water": tiles() * int(tune().water)}[stage]


static func _numbers() -> Dictionary:
	var out := {"times": SP811.integer(tune().times), "tiles": SP811.integer(tiles()), "boxes": SP811.integer(boxes()), "soap": SP811.integer(tune().soap), "water": SP811.integer(tune().water)}
	for stage: String in ASKED:
		out[stage + "_right"] = SP811.integer(right_for(stage))
		out[stage + "_used"] = SP811.integer(used(stage))
	out.over = SP811.integer(used("soap") - right_for("soap"))
	return out


static func hint(stage: String, value: float) -> String:
	for wrong: Array in tune()["wrong_" + stage]:
		if absf(value - wrong[0]) <= tune().off:
			return line(wrong[1], _numbers())
	return line(stage + "_other", _numbers())


## How much of the foam is left in the yard, 0 to 1.
static func foam(farm: Node) -> float:
	if ButtonQuest.all_on(farm):
		return 1.0
	match row_of(farm).stage:
		"", "plug":
			return 1.0
		"home", "chosen":
			return 0.0
	return tune().foam_left


# --- The rules --------------------------------------------------------------------

func costs(_value: float) -> bool:
	return true


static func is_at_washer(farm: Node, who: String) -> bool:
	return TryoutCorner.standing(farm, who).distance_to(FRONT) <= REACH_M + LAG_M


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or not (TryoutCorner.is_at(farm, who) if stage == "" else is_at_washer(farm, who)):
		return no
	if act == "step":
		return "" if STEPS.has(stage) and STEPS[stage][0] == arg else no
	if act == "choose":
		return "" if stage == "home" and arg in PICKS else no
	if act != "answer":
		return no
	# A side is covered or it isn't, so there is nothing to get wrong. Its number is below zero, so it can't
	# be taken for cups of soap when a friend covers the side at the same moment.
	if stage == "tiles":
		return "" if arg == -float(tiles()) else no
	if stage not in ASKED or arg <= 0.0:
		return no
	# Two players may answer at the same moment. The second answer is not about the water.
	if stage == "water" and absf(arg - right_for("soap")) <= tune().off:
		return line("soap_done")
	var row: Dictionary = farm.side_state[ID]
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""


func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	var old: String = row.stage
	row.stage = STEPS[old][1]
	row.found = 0
	row.value = 0.0
	return {"row": row, "line": line({"talk": "go", "open": "pulled", "play": "filled"}[action])}


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var stage: String = row.stage
	if stage == "tiles" or absf(value - right_for(stage)) <= tune().off:
		return {"right": true, "found": 0, "value": 0.0, "stage": {"tiles": "soap", "soap": "water", "water": "fill"}[stage], "line": line(stage + "_right", _numbers())}
	return {"right": false, "line": "", "hint": hint(stage, value), "hint_bit": HINT}


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("end_" + pick)}


# --- The page ---------------------------------------------------------------------

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step", "cost": row.stage in ASKED}
	var with: Dictionary = _numbers()
	match row.stage:
		"":
			page.lines = [line("intro", with), line("tried", with), line("ask")]
			page.choices = {"talk": line("start")}
		"plug":
			page.lines = [line("plug_first")]
		"tiles":
			page.lines = [line("roz_soap", with), line("walls"), line("question_tiles")]
			page.extra = {line("lay_row"): func(ui: SideCardUI) -> void: ui._drawn.lay_row()}
		"soap", "water":
			page.lines = [line("tiles_right", with) if row.stage == "soap" else line("roz_water", with), line("question_" + row.stage, with)]
			page.unit = line("unit_" + row.stage)
			if row.found & HINT:
				page.explanation = hint(row.stage, row.value)
				page.lines.push_front(page.explanation)
		"fill":
			page.lines = [line("water_right", with), line("swapped", with), line("fill_it", with)]
		"home":
			page.lines = [line("clean"), line("note"), line("decide")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"chosen":
			page.lines = [line("end_" + row.pick)]
	return page
