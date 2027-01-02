class_name LiftCrackQuest
extends SideRules

const ID := "ravis_lift_crack"
const STAGES: Array[String] = ["slide", "align", "morning", "evening", "explain", "kept"]
const HINT := 1
const MOVE := 10
const RECORD := 20
const EXPLAIN := 30

static func line(key: String, facts: Dictionary = {}) -> String:
	return TunnelBench.line(ID, key).format(facts)

static func tune() -> Dictionary:
	return TunnelBench.tune(ID)

static func mm(tenths: int) -> String:
	return SP811.number(tenths / 10.0, 1)

## The small ticks are 0.9 mm apart. Tick i meets a fixed tick when the fraction is i / 10.
static func marks(tenths: int, i: int) -> Vector2:
	return Vector2(floorf(tenths / 10.0) + i, tenths / 10.0 + i * 0.9)

static func daily_reading(day: int) -> int:
	var changes: Array = tune().daily_tenths
	return changes[posmod(day - 1, changes.size())]

static func waiting(row: Dictionary) -> bool:
	var d := tune()
	var hour := GameClock.get_hour()
	if row.stage == "morning":
		return (GameClock.elapsed_days < row.wait_until or hour < GameClock.DAY_START_HOUR
			or hour >= d.morning_end_hour)
	return (row.stage == "evening" and (GameClock.elapsed_days < row.wait_until
		or hour >= GameClock.DAY_START_HOUR and hour < d.evening_hour))

func stages() -> Array[String]:
	return STAGES

func mended(row: Dictionary) -> void:
	if row.stage == "align":
		row.value = float(clampi(int(row.value), 0, 9))

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not TunnelBench.in_reach(farm, who, ID):
		return line("near")
	if act == "step":
		if (stage == "" and arg == "talk") or (stage == "slide" and arg == "play"):
			return ""
		if stage in ["morning", "evening"] and arg == "play":
			return line("wait_" + stage) if waiting(farm.side_state[ID]) else ""
	if act == "answer":
		var row: Dictionary = farm.side_state[ID]
		if stage == "align" and arg in [float(MOVE), float(MOVE + 1), float(RECORD + int(row.value))]:
			return line("wrong_tick") if int(row.found) & HINT and arg >= RECORD else ""
		if stage == "explain" and arg in [float(EXPLAIN), float(EXPLAIN + 1), float(EXPLAIN + 2)]:
			return line("wrong_trend") if int(row.found) & (1 << (int(arg) - EXPLAIN)) else ""
	return no

func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	row.stage = {"": "slide", "slide": "align", "morning": "evening", "evening": "explain"}[row.stage]
	if row.stage == "evening":
		row.wait_until = GameClock.elapsed_at_hour(GameClock.get_day_index(), tune().evening_hour)
	return {"row": row, "line": line(row.stage, facts())}

func costs(value: float) -> bool:
	return value >= RECORD

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var d := tune()
	var arg := int(value)
	if row.stage == "align":
		if arg < RECORD:
			return {"right": true, "stage": row.stage, "value": float(posmod(int(row.value) + (1 if arg == MOVE else -1), 10)),
				"found": 0, "line": ""}
		if arg - RECORD == int(d.first_tenths) % 10:
			return {"right": true, "stage": "morning", "found": 0, "wait_until": float(GameClock.get_day_index()),
				"line": line("first", facts())}
		return {"right": false, "value": row.value, "hint_bit": HINT, "line": "", "hint": line("wrong_tick")}
	if arg == EXPLAIN:
		return {"right": true, "stage": "kept", "found": 0, "line": line("thanks")}
	return {"right": false, "hint_bit": 1 << (arg - EXPLAIN), "line": "", "hint": line("wrong_trend")}

static func facts() -> Dictionary:
	var d := tune()
	return {"first": mm(d.first_tenths), "warm": mm(d.warm_tenths), "cool": mm(d.cool_tenths),
		"daily": mm(daily_reading(GameClock.get_day_index())), "whole": SP811.integer(floori(d.first_tenths / 10.0))}

static func card(row: Dictionary) -> Dictionary:
	var stage: String = row.stage
	var values := facts()
	var reading: int = tune().first_tenths
	var page := {"title": line("title"), "lines": [], "choices": {}, "in_person": true, "action": &"side_step"}
	match stage:
		"":
			page.lines = [line("intro", values), line("ask")]
			page.choices["talk"] = line("start")
		"slide":
			page.lines = [line("slide")]
			page.choices["play"] = line("move_scale")
		"align":
			page.lines = [line("align", values)]
			page.cost = true
			page.action = &"side_answer"
			page.choices = {float(MOVE + 1): line("left"), float(MOVE): line("right")}
			if (int(row.found) & HINT) == 0:
				page.choices[float(RECORD + int(row.value))] = line("record", {"reading": mm(floori(reading / 10.0) * 10 + int(row.value))})
		"morning", "evening":
			reading = tune().warm_tenths if stage == "evening" else reading
			page.lines = [line(stage, values)]
			page.notice = line("wait_" + stage) if waiting(row) else ""
			if not waiting(row):
				page.choices["play"] = line("take_" + stage)
		"explain":
			page.lines = [line("explain", values)]
			page.action = &"side_answer"
			for i: int in 3:
				if (int(row.found) & (1 << i)) == 0:
					page.choices[float(EXPLAIN + i)] = line(["lamps", "wider", "still"][i])
		"kept":
			reading = daily_reading(GameClock.get_day_index())
			page.lines = [line("daily", values)]
	# Once the gauge has been read, the picture keeps the pair of marks that gave the number.
	var slid := stage not in ["", "slide"]
	page.station = {"reading": reading, "slid": slid,
		"mark": int(row.value) if stage == "align" else reading % 10 if slid else -1}
	return page
