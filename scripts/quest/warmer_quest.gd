class_name WarmerQuest
extends SideRules

const ID := "warm_for_six_hours"
const STAGES: Array[String] = ["asked", "ran", "hours", "why", "moved", "boxed"]
const PICKS: Array[String] = ["pocket", "ice", "both"]
const READINGS := ["test", "cold", "stopped", "empty"]
const HINT := 1 << 4
# Fizz asks these two himself, so he takes the answers at his stand as well as by radio.
const TALKS: Array[String] = ["hours", "moved"]
# Disjoint button values keep a late answer from solving the next question.
const MORE := -1.0
const LESS := -2.0
const OFF := -3.0
const COAT := -4.0
const CUFF := -5.0
const TWO := -6.0

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["moved", "boxed"] else ([] as Array[String])

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "warmer")

static func stop() -> Vector3:
	var rail: Array = tune().rail_m
	return Vector3(rail[0], 0, rail[1])

static func hours(inside: bool) -> float:
	var d := tune()
	return float(d.full_wh if inside else d.cold_wh) / d.power_w

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var d := tune()
	return words.format({"warm": SP811.integer(d.warm_c), "cold": SP811.integer(d.cold_c),
		"full": SP811.integer(d.full_wh), "used": SP811.integer(d.cold_wh),
		"double": SP811.integer(d.cold_wh * 2), "twice": SP811.integer(roundi(hours(false) * 2)), "power": SP811.integer(d.power_w),
		"short": SP811.number(hours(false), 1), "long": SP811.number(hours(true), 0)})

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, GlowQuest.ID) and PolarDepth.ZONE in farm.zones_unlocked

## Whether Fizz has something to ask whoever comes to his stand.
static func wants_talk(farm: Node) -> bool:
	return offered(farm) and (farm.side_state[ID].stage == "" or farm.side_state[ID].stage in TALKS)

static func _by_fizz(farm: Node, who: String) -> bool:
	if who in farm._in_transit or who in farm._beds().in_bed or farm._walkers().is_riding(who):
		return false
	var pose := FarStop.pose(farm, who, Shuttle.HULLABALOO, 0)
	return not pose.is_empty() and TownRounds.in_reach(Hullabaloo.FIZZ, Vector2(pose[0], pose[2]), HullabalooHub.NEAR_M + 0.5)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and _by_fizz(farm, who) else no
	if not (stage in TALKS and _by_fizz(farm, who)) and not at_hub_stop(farm, who, PolarDepth.ZONE, stop(), tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	# A friend may press for a reading that was just taken.
	if act == "read" and stage in ["asked", "ran"]:
		var before: int = (1 << arg) - 1
		return "" if arg < READINGS.size() and (row.found & before) == before else no
	if stage == "moved":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["ran", "hours", "why"]:
		return no
	if (stage == "hours" and arg not in [MORE, LESS, OFF]) or (stage == "why" and arg not in [COAT, CUFF, TWO]):
		return no
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _action: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("away")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == READINGS.size() - 1:
		row.stage = "ran"
	return {"row": row, "line": line(READINGS[thing])}

static func hint(stage: String, value: float) -> String:
	if stage == "ran":
		return line("six" if value == hours(true) else "divide")
	if stage == "hours":
		return line("steady" if value == MORE else "alone")
	return line("double" if value == TWO else "sleeve")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var next := ""
	match row.stage:
		"ran":
			if absf(value - hours(false)) <= tune().slip_h + 1e-9:
				next = "hours"
		"hours":
			if value == LESS:
				next = "why"
		"why":
			if value == COAT:
				next = "moved"
	if next == "":
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": next, "found": row.found & ~HINT,
		"line": line({"hours": "time", "why": "reason", "moved": "result"}[next])}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "boxed"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "lines": [], "choices": {}}
	page.in_person = home
	if home and row.stage not in ["", "boxed"] + TALKS:
		page.lines = [line("away")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("claim")]
			page.action = &"side_step"
			page.choices["talk"] = line("ask")
		"asked":
			page.action = &"side_read"
			match row.found:
				0:
					page.lines = [line("start")]
					page.choices[0] = line("card")
				1:
					page.lines = [line("test"), line("clip")]
					page.choices[1] = line("probe")
				3:
					page.lines = [line("cold")]
					page.bench = {"id": "watch", "kind": "run", "key": line("run"), "run_key": line("stop"), "read": 2,
						"low": line("early"), "art": HandPictures.gloves}.merged(tune().watch)
				7:
					page.lines = [line("cold"), line("stopped")]
					page.choices[3] = line("meter")
		"ran":
			page.lines = [line("empty"), line("hours")]
			page.unit = "h"
		"hours":
			page.lines = [line("compare"), line("time")]
			page.action = &"side_answer"
			page.choices = {MORE: line("more"), LESS: line("less"), OFF: line("off")}
		"why":
			page.lines = [line("reason")]
			page.action = &"side_answer"
			page.choices = {TWO: line("two"), COAT: line("coat"), CUFF: line("cuff")}
		"moved":
			page.lines = [line("result"), line("box")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"boxed":
			if row.pick in PICKS:
				page.lines = [line(row.pick), line("end_" + row.pick)]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.lines.push_front(hint(row.stage, row.value))
	return page
