class_name SpeedingQuest
extends SideRules

const ID := "nana_was_not_speeding"
const PICKS: Array[String] = ["dial", "card", "frame"]
const HINT := 1 << 2
## The reading for the drive past Ballast.
const DRIVE := 3

func stages() -> Array[String]:
	return ["asked", "read", "rolled", "turn", "speed", "cleared"]

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["speed", "cleared"] else []

static func tape() -> Dictionary:
	return DataManager.get_value(&"side_quests", "speedometer")

static func length_m() -> float:
	return tape().distance_m / tape().turns

static func speed() -> float:
	return tape().dial_kmh * length_m() / tape().old_m

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var t := tape()
	return words.format({"dial": SP811.integer(t.dial_kmh), "limit": SP811.integer(t.limit_kmh),
		"turns": SP811.integer(t.turns), "distance": SP811.number(t.distance_m, 1),
		"old": SP811.number(t.old_m, 1), "small": SP811.number(length_m(), 1), "real": SP811.number(speed(), 0)})

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, TuneQuest.ID) and farm.echo_stage == "done"

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who) or not TuneQuest.at_chair(farm, who):
		return no
	match stage:
		"":
			return "" if act == "step" and arg == "talk" else no
		"asked", "read":
			return "" if act == "read" and arg == int(stage == "read") else no
		"rolled", "turn":
			if act == "answer":
				var row: Dictionary = farm.side_state[ID]
				return hint(stage, arg) if row.found & HINT and row.value == arg else ""
		"speed":
			if act == "read":
				return "" if arg == DRIVE else no
			return "" if act == "choose" and arg in PICKS and farm.side_state[ID].found & 1 << DRIVE else no
	return no

func step(_farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("asked")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == DRIVE:
		return {"row": row, "line": line("speed")}
	row.stage = "read" if thing == 0 else "rolled"
	return {"row": row, "line": line("plate" if thing == 0 else "tape")}

static func hint(stage: String, value: float) -> String:
	var t := tape()
	if stage == "rolled":
		return line("whole" if is_equal_approx(value, t.distance_m) else "divide")
	return line("reverse" if is_equal_approx(value, t.dial_kmh * t.old_m / length_m()) else "scale")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var wheel: bool = row.stage == "rolled"
	var target := length_m() if wheel else speed()
	var slip: float = tape().slip_m if wheel else tape().slip_kmh
	# The upper end of the wheel range rounds just below its decimal value.
	if absf(value - target) > slip + 1e-9:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	var stage := "turn" if wheel else "speed"
	return {"right": true, "stage": stage, "found": row.found & ~HINT, "line": line(stage)}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "cleared"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "choices": {}}
	match row.stage:
		"":
			page.lines = [line("intro")]
			page.action = &"side_step"
			page.choices["talk"] = line("ask")
		"asked":
			page.lines = [line("asked"), line("untouched")]
			page.action = &"side_read"
			page.choices[0] = line("inspect")
		"read":
			page.lines = [line("plate"), line("chalk")]
			page.bench = {"id": "roll", "kind": "hold", "key": line("roll"), "off_key": line("roll_off"), "read": 1,
				"low": line("short"), "high": line("past"), "art": HandPictures.roll}.merged(tape().roll)
		"rolled":
			page.lines = [line("tape"), line("turn_q")]
			page.unit = "m"
		"turn":
			page.lines = [line("smaller"), line("turn"), line("speed_q")]
			page.unit = "km/h"
		"speed":
			if row.found & 1 << DRIVE:
				page.lines = [line("speed")]
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
			else:
				page.lines = [line("sum"), line("radar")]
				page.bench = {"id": "drive", "kind": "keep", "key": line("drive"), "off_key": line("drive_off"), "read": DRIVE,
					"high": line("fast"), "art": HandPictures.drive}.merged(tape().drive)
		"cleared":
			page.lines = [line("end_" + row.pick)]
			if row.pick == "dial":
				page.lines.append_array([line("limit"), line("grumble")])
			elif row.pick == "card":
				page.lines.append(line("kept"))
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.explanation = hint(row.stage, row.value)
		if row.stage == "turn":
			page.lines.pop_front()  # The hint takes the place of what Nana said.
		page.lines.append(page.explanation)
	return page
