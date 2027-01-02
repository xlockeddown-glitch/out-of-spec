class_name TeacupsQuest
extends NearlyQuest
## Slice 1265, Bettina: everything that can swing has a speed of its own. The player sweeps the fan's speed until
## the cup shelf shakes the most, and then finds that a faster fan shakes it less.

const ID := "dancing_teacups"
const PICKS: Array[String] = ["chimes", "ribbons", "fish"]
const WHY: Array[String] = ["wind", "napkin", "rhythm"]


func _init() -> void:
	id = ID
	plan = {
		"": {"at": ["bettina"], "act": "step"},
		"sweep": {"at": ["fan"], "act": "answer"},
		"night": {"at": ["fan"], "act": "answer"},
		"why": {"at": ["fan"], "act": "answer"},
		"hang": {"at": ["bettina"], "act": "choose"},
		"quiet": {},
	}


func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["hang", "quiet"] else ([] as Array[String])


static func line(key: String, more: Dictionary = {}) -> String:
	return words_of(ID, key, more)


## How far the cups move at `speed` turns a minute, mm: a swing with a little damping that is pushed once a turn.
static func shake(speed: float) -> float:
	var r: float = speed / tune("fan/own")
	return tune("fan/push_mm") / sqrt(pow(1.0 - r * r, 2) + pow(2.0 * tune("fan/damping") * r, 2))


static func whole(speed: float) -> float:
	var step_by: float = tune("fan/step")
	return clampf(roundf(speed / step_by) * step_by, tune("fan/low"), tune("fan/high"))


## "" when the fan can run all night at this speed, or what is wrong with it.
static func trouble_at(speed: float) -> String:
	if speed < tune("fan/air"):
		return "stuffy"
	if speed > tune("fan/wind"):
		return "windy"
	return "shaky" if shake(speed) >= tune("fan/calm_mm") else ""


## The speed of the fan in the village.
static func speed_of(row: Dictionary) -> float:
	match str(row.stage):
		"":
			return 0.0
		"sweep":
			return whole(row.value) if row.found & HINT else 0.0
		"night":
			return whole(row.value)
	return night_speed(row)


## The speed the player left the fan at, or else the lowest one that is good all night. While the question is open,
## the book keeps the speed in `found`, as steps above the lowest speed, because `value` is the last answer.
static func night_speed(row: Dictionary) -> float:
	for speed: float in [tune("fan/low") + (row.found & (HINT - 1)) * tune("fan/step"), row.value]:
		if trouble_at(speed) == "":
			return whole(speed)
	var speed: float = tune("fan/air")
	while trouble_at(speed) != "" and speed < tune("fan/high"):
		speed += tune("fan/step")
	return speed


static func runs(farm: Node) -> bool:
	return row_of(farm, ID).stage in ["why", "hang", "quiet"]


static func pick_of(farm: Node) -> int:
	var row: Dictionary = row_of(farm, ID)
	return maxi(PICKS.find(row.pick), 0) if row.stage == "quiet" else -1


func costs(value: float) -> bool:
	return value >= REASONS


func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = "sweep"
	return {"row": row, "line": line("thanks")}


func why_not(_stage: String, value: float) -> String:
	return line({0: "no_wind", 1: "no_napkin"}.get(int(value) - REASONS, "no_wind"), {"worst": n(tune("fan/own"))})


static func numbers(speed: float) -> Dictionary:
	return {"n": n(speed), "mm": SP811.number(shake(speed), 1), "air": n(tune("fan/air")), "wind": n(tune("fan/wind")),
		"calm": SP811.number(tune("fan/calm_mm"), 1), "worst": n(tune("fan/own"))}


func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	match row.stage:
		"sweep":
			var speed: float = whole(value)
			if absf(speed - tune("fan/own")) < tune("fan/near"):
				return solved(row, speed, line("sweep_right", numbers(speed)))
			return tried(row, speed, line("not_worst", numbers(speed)))
		"night":
			var speed: float = whole(value)
			var why: String = trouble_at(speed)
			if why != "":
				return tried(row, speed, line(why, numbers(speed)))
			var steps: int = roundi((speed - tune("fan/low")) / tune("fan/step"))
			return solved(row, speed, line("night_right", numbers(speed))).merged({"found": steps}, true)
	if int(value) == REASONS + WHY.find("rhythm"):
		return solved(row, night_speed(row), line("why_right", {"worst": n(tune("fan/own"))}))
	return missed(row.stage, value)


func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "quiet"
	return {"row": row, "line": line("end_" + pick)}


static func says(farm: Node) -> String:
	match str(row_of(farm, ID).stage):
		"sweep", "night", "why":
			return line("way")
		"quiet":
			return line("after")
	return ""


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer", "cost": row.stage == "why"}
	var with: Dictionary = numbers(speed_of(row) if speed_of(row) > 0 else float(tune("fan/low")))
	match str(row.stage):
		"":
			page.lines = [line("intro"), line("slower"), line("ask")]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"sweep":
			page.lines = [line("sweep"), line("sweep_ask")]
			page.extra = {line("worst"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
			if row.found & HINT:
				page.notice = line("not_worst", with)
		"night":
			page.lines = [line("night", with), line("night_do", with)]
			page.extra = {line("try"): func(ui: SideCardUI) -> void: ui._send(&"side_answer", ui._drawn.value())}
			if row.found & HINT and trouble_at(whole(row.value)) != "":
				page.notice = line(trouble_at(whole(row.value)), with)
		"why":
			page.lines = [line("napkin"), line("why")]
			for nth: int in WHY.size():
				page.choices[float(REASONS + nth)] = line("why_" + WHY[nth])
			if row.found & HINT:
				page.explanation = TeacupsQuest.new().why_not(row.stage, row.value)
		"hang":
			page.lines = [line("hang")]
			page.action = &"side_choose"
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"quiet":
			page.lines = [line("end")]
	return page
