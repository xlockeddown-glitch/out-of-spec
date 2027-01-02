class_name NightVisitorQuest
extends NearlyQuest
## Slice 1265, Osric: the width of a wheel from the spots it left. The tape is coarse, so several turns have to be
## measured together. Then the player looks for that wheel in the village.

const ID := "who_was_here_last_night"
const PICKS: Array[String] = ["lamp", "duster", "napkins"]
const SPOTS: Array[String] = ["trolley", "barrow", "hut"]


func _init() -> void:
	id = ID
	plan = {
		"": {"at": ["osric"], "act": "step"},
		"tape": {"at": ["track"], "act": "answer"},
		"width": {"at": ["track"], "act": "answer"},
		"find": {"at": SPOTS, "act": "read"},
		"door": {"at": ["hut"], "act": "step"},
		"job": {"at": ["hut"], "act": "choose"},
		"met": {},
	}


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["job", "met"] else ([] as Array[String])


## The wheel that fits leads on as soon as it is measured. Marked as measured before that, it never would.
func mended(row: Dictionary) -> void:
	for nth: int in SPOTS.size():
		if row.stage == "find" and fits(nth):
			row.found &= ~(1 << nth)


static func line(key: String, more: Dictionary = {}) -> String:
	return words_of(ID, key, more)


static func turn() -> float:
	return tune("trail/turn")


static func gaps() -> int:
	return tune("trail/gaps")


static func wide() -> float:
	return turn() / PI


static func wheel(nth: int) -> float:
	return tune("wheels/" + SPOTS[nth])


static func fits(nth: int) -> bool:
	return absf(wheel(nth) - wide()) <= tune("wide_off")


## What the coarse tape reads when it is pulled to spot `spot`, cm: the nearest line.
static func tape(spot: int) -> float:
	return roundf(spot * turn() / tune("trail/line")) * tune("trail/line")


## Whether the trail of flour lies on the square.
static func trail(farm: Node) -> bool:
	var stage: String = row_of(farm, ID).stage
	return stage in ["tape", "width", "find", "door", "job"] or (stage == "" and offers(farm, ID))


static func met(farm: Node) -> bool:
	return row_of(farm, ID).stage in ["job", "met"]


static func pick_of(farm: Node) -> int:
	var row: Dictionary = row_of(farm, ID)
	return maxi(PICKS.find(row.pick), 0) if row.stage == "met" else -1


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	if row.stage == "door":
		row.stage = "job"
		return {"row": row, "line": line("opens")}
	row.stage = "tape"
	return {"row": row, "line": line("thanks")}


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if fits(thing):
		row.stage = "door"
	return {"row": row, "line": line("wheel_%d" % thing, {"n": n(wheel(thing))})}


func why_not(stage: String, value: float) -> String:
	var near_to := func(want: float) -> bool: return absf(value - want) <= 1.0
	if stage == "tape":
		if value >= tape(1) - 4 and value <= tape(1) + 10:
			return line("tape_rough")
		if near_to.call(gaps() * turn()):
			return line("tape_all")
		return line("tape_spots" if near_to.call(gaps() * turn() / (gaps() + 1)) else "tape_wrong")
	if near_to.call(turn()):
		return line("width_edge")
	if near_to.call(turn() / 2):
		return line("width_half")
	if near_to.call(wide() / 2):
		return line("width_radius")
	return line("width_times" if near_to.call(roundf(turn() * PI)) else "width_wrong")


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "tape":
		return solved(row, value, line("tape_right", {"turn": n(turn())})) if absf(value - turn()) <= tune("trail/off") else missed("tape", value)
	return solved(row, value, line("width_right", {"wide": n(roundf(wide()))})) if absf(value - wide()) <= tune("wide_off") else missed("width", value)


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "met"
	return {"row": row, "line": line("end_" + pick)}


static func says(farm: Node) -> String:
	match str(row_of(farm, ID).stage):
		"tape", "width":
			return line("way")
		"find":
			return line("way_find", {"wide": n(roundf(wide()))})
		"door":
			return line("way_door")
		"job":
			return line("way_job")
		"met":
			return line("after")
	return ""


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_step"}
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("flour"), line("ask")]
			page.choices["talk"] = line("start")
		"tape":
			page.lines = [line("tape"), line("tape_do", {"line": n(tune("trail/line"))}), line("tape_ask")]
			page.unit = "cm"
		"width":
			page.lines = [line("width", {"turn": n(turn())}), line("width_ask")]
			page.unit = "cm"
		"find":
			page.lines = [line("find", {"wide": n(roundf(wide()))}), line("friends")]
		"door":
			page.lines = [line("door")]
			page.choices["open"] = line("knock")
		"job":
			page.lines = [line("plate"), line("job")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"met":
			page.lines = [line("end")]
	page.cost = page.has("unit")
	if page.has("unit") and row.found & HINT:
		page.explanation = NightVisitorQuest.new().why_not(row.stage, row.value)
	return page
