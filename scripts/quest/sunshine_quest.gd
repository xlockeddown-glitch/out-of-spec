class_name SunshineQuest
extends NearlyQuest
## Slice 1265, Mabs: a mirror turns light twice as far as it turns itself. The player turns it, reads how far
## the patch of sun went, and then has to set it with the shutter shut.

const ID := "sunshine_for_lunch"
const PICKS: Array[String] = ["bench", "garden", "window"]
const WHY: Array[String] = ["round", "both", "sun"]
const TEN: Array[float] = [10.0, 20.0, 40.0]


func _init() -> void:
	id = ID
	plan = {
		"": {"at": ["mabs"], "act": "step"},
		"ten": {"at": ["mirror"], "act": "answer"},
		"turn": {"at": ["mirror"], "act": "answer"},
		"why": {"at": ["mirror"], "act": "answer"},
		"where": {"at": ["mabs"], "act": "choose"},
		"lit": {},
	}


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["where", "lit"] else ([] as Array[String])


static func line(key: String, more: Dictionary = {}) -> String:
	return words_of(ID, key, more)


## How many degrees the light moves when the mirror turns by `turn`.
static func light(turn: float) -> float:
	return turn * 2.0


static func far() -> float:
	return tune("mirror/far")


static func lands(turn: float) -> bool:
	return absf(light(turn) - far()) <= tune("mirror/off")


## How far the mirror in the square is turned, in degrees.
static func turned(row: Dictionary) -> float:
	match str(row.stage):
		"", "ten":
			return 0.0
		"turn":
			return clampf(row.value, 0, tune("mirror/most")) if row.found & HINT else 0.0
	return far() / 2.0


static func shines(farm: Node) -> bool:
	return row_of(farm, ID).stage in ["why", "where", "lit"]


static func pick_of(farm: Node) -> int:
	var row: Dictionary = row_of(farm, ID)
	return maxi(PICKS.find(row.pick), 0) if row.stage == "lit" else -1


func costs(value: float) -> bool:
	return value >= REASONS


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "ten"
	return {"row": row, "line": line("thanks")}


func why_not(_stage: String, value: float) -> String:
	return line({0: "no_round", 2: "no_sun"}.get(int(value) - REASONS, "no_sun"))


## What a try says: where the sun went.
static func said_of(turn: float) -> String:
	var with := {"turn": n(turn), "light": n(light(turn)), "far": n(far())}
	if lands(turn):
		return line("turn_right", with)
	if light(turn) < far():
		return line("short", with)
	return line("cabbage" if light(turn) >= tune("mirror/cabbages") else "past", with)


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	match row.stage:
		"ten":
			if is_equal_approx(value, light(10)):
				return solved(row, 0, line("ten_right"))
			return tried(row, value, line("ten_wrong"))
		"turn":
			var turn: float = clampf(roundf(value), 0, tune("mirror/most"))
			return solved(row, turn, said_of(turn)) if lands(turn) else tried(row, turn, said_of(turn))
	return solved(row, value, line("why_right")) if int(value) == REASONS + WHY.find("both") else missed(row.stage, value)


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "lit"
	return {"row": row, "line": line("end_" + pick)}


## What Mabs says when the work is somewhere else. "" when she has a page of her own.
static func says(farm: Node) -> String:
	match str(row_of(farm, ID).stage):
		"ten":
			return line("way")
		"turn":
			return line("way_far")
		"why":
			return line("way_why")
		"lit":
			return line("after")
	return ""


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": row.stage == "why"}
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("melted"), line("ask")]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"ten":
			page.lines = [line("ten"), line("ten_ask")]
			for degrees: float in TEN:
				page.choices[degrees] = line("degrees", {"n": n(degrees)})
		"turn":
			page.lines = [line("shutter"), line("turn", {"far": n(far())}), line("turn_do")]
			page.extra = {line("open"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
			if row.found & HINT:
				page.notice = said_of(row.value)
		"why":
			page.lines = [line("drawing"), line("writing"), line("why")]
			for nth: int in WHY.size():
				page.choices[float(REASONS + nth)] = line("why_" + WHY[nth])
			if row.found & HINT:
				page.explanation = SunshineQuest.new().why_not(row.stage, row.value)
		"where":
			page.lines = [line("where")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"lit":
			page.lines = [line("end")]
	return page
