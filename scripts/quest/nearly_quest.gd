class_name NearlyQuest
extends SideRules
## Slice 1265: what the four quests in the village of Nearly share. Each has one book row, an order of stages,
## and for every stage the place where it goes on and what may be asked for there.

const AREA := preload("res://scripts/world/nearly.gd")
## In `found`: the last try or answer was wrong, and `value` says what it was. The bits below are the quest's own.
const HINT: int = 1 << 5
## The numbers that stand for reasons. Only a wrong one of these, or a number worked out on paper, takes an hour.
const REASONS: int = 900000

## "" and every stage but the last: {"at": [spots], "act": what the page sends}.
var plan: Dictionary = {}
var id: String


static func row_of(farm: Node, quest: String) -> Dictionary:
	return farm.side_state[quest]


static func offers(farm: Node, quest: String) -> bool:
	return farm.quest_state.has(quest) and not QuestEngine.is_done(farm, quest)


static func words_of(quest: String, key: String, more: Dictionary = {}) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/%s/%s" % [quest, key])).format(more)


static func tune(part: String) -> Variant:
	return DataManager.get_value(&"side_quests", "nearly/" + part)


static func n(value: float) -> String:
	return SP811.number(value, 0 if is_equal_approx(value, roundf(value)) else 1)


## Near enough to use `spot` in the village, with a little room for a guest whose steps arrive late.
static func near(farm: Node, who: String, spot: String) -> bool:
	var walkers: Node = farm._walkers()
	if farm.is_camping(who) or farm._in_transit.has(who) or not walkers.is_in_area(who, AREA.ID):
		return false
	var at: Vector3 = walkers.spot(walkers.area_poses(AREA.ID)[who])
	return at.is_finite() and at.distance_to(WalkArea.get_area(AREA.ID).cell_to_world(AREA.CELLS[spot])) <= WalkArea.REACH_M + 0.5


func stages() -> Array[String]:
	var out: Array[String] = []
	for stage: String in plan:
		if stage != "":
			out.append(stage)
	return out


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	var now: Dictionary = plan.get(stage, {})
	if not offers(farm, id) or now.get("act", "") != act:
		return no
	var spots: Array = now.at
	if act == "read" and spots.size() > 1:  # Each thing to look at is in a place of its own.
		if arg >= spots.size():
			return no
		spots = [spots[arg]]
	if not near(farm, who, spots[0]):
		return no
	return trouble(farm.side_state[id], arg)


## Why the quest itself says no here. The same wrong answer again gets the same help and takes no time.
func trouble(row: Dictionary, arg: Variant) -> String:
	if row.found & HINT and arg is float and row.value == arg and costs(arg):
		return why_not(row.stage, arg)
	return ""


## The words for a wrong answer that takes an hour.
func why_not(_stage: String, _value: float) -> String:
	return ""


func next(stage: String) -> String:
	var order: Array = plan.keys()
	return order[order.find(stage) + 1]


## A free try that did not work. The world shows it until the next one.
static func tried(row: Dictionary, value: float, line: String) -> Dictionary:
	return {"right": true, "found": row.found | HINT, "value": value, "stage": row.stage, "line": line}


func solved(row: Dictionary, value: float, line: String) -> Dictionary:
	return {"right": true, "found": 0, "value": value, "stage": next(row.stage), "line": line}


func missed(stage: String, value: float) -> Dictionary:
	return {"right": false, "line": "", "hint": why_not(stage, value), "hint_bit": HINT}


## Whether `stage` of `quest` goes on at `spot`. An ending can be read anywhere.
static func goes_on_at(quest: String, stage: String, spot: String) -> bool:
	return spot in SideCase.rules(quest).plan.get(stage, {}).get("at", [spot])


## Opens the page of quest script `quest` at `spot` unless another page is open. When the next step is done
## somewhere else, the page only says where.
static func open_page(scene: Node, quest: GDScript, spot: String) -> bool:
	if not offers(GameState, quest.ID) or QuestsUI.other_panel_open(scene.get_tree()):
		return false
	var page := SideCardUI.new()
	page.quest = quest.ID
	page.set_meta(&"spot", spot)
	page.describe = func(row: Dictionary) -> Dictionary:
		if goes_on_at(quest.ID, row.stage, spot):
			return quest.card(row)
		var said: String = quest.says(GameState)
		return {"title": quest.line("title"), "lines": [said if said != "" else quest.line("way_" + row.stage)], "choices": {}}
	scene.add_child(page)
	return true
