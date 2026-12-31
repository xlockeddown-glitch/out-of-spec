class_name GlowQuest
extends SideRules

const ID := "thousand_year_glow"
const ZONE := Shuttle.OUTER_MOONS
const AT := Vector3(-12, 0, 12.4)
const STAGES: Array[String] = ["asked", "read", "clean", "halved", "lasts", "boxed"]
const PICKS: Array[String] = ["years", "half", "boots"]
const READINGS := 7
const HINT := 8

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "glow")

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func brightness() -> int:
	return int(tune().lit_lux - tune().cap_lux)

static func half_years() -> float:
	return tune().age_years / log(tune().new_lux / brightness()) * log(2.0)

static func years_left() -> float:
	return half_years() * log(brightness() / tune().min_lux) / log(2.0)

static func words(key: String) -> String:
	var d := tune()
	return line(key).format({"new": SP811.integer(d.new_lux), "lit": SP811.integer(d.lit_lux),
		"cap": SP811.integer(d.cap_lux), "now": SP811.integer(brightness()), "min": SP811.integer(d.min_lux),
		"mid": SP811.integer(int(d.new_lux * 0.5)), "age": SP811.number(d.age_years, 1),
		"half": SP811.number(half_years(), 1), "left": SP811.number(years_left(), 1),
		"whole": SP811.integer(floori(years_left()))})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["lasts", "boxed"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, FizzSurvey.ID) and farm.lab_gate_open("expedition_permit")

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or who in farm._beds().in_bed or farm._walkers().is_riding(who):
		return no
	if stage == "":
		var pose := FarStop.pose(farm, who, Shuttle.HULLABALOO, 0)
		if act != "step" or arg != "talk" or pose.is_empty():
			return no
		return "" if TownRounds.in_reach(Hullabaloo.FIZZ, Vector2(pose[0], pose[2]), HullabalooHub.NEAR_M + 0.5) else no
	if not FarStop.at(farm, who, ZONE, AT, 0, tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	if stage == "asked":
		return "" if act == "read" and arg < 3 and row.found == (1 << arg) - 1 else no
	if stage == "lasts":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["read", "clean", "halved"]:
		return no
	return why(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _verb: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("away")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == READINGS:
		row.stage = "read"
	return {"row": row, "line": words(["stamp", "beside", "covered"][thing])}

static func why(stage: String, value: float) -> String:
	if stage == "read":
		return line("total" if value == tune().lit_lux else "subtract")
	if stage == "clean":
		return words("age" if value == tune().age_years else "divide")
	return words("count")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var index := STAGES.find(row.stage) - 1
	var target: float = [brightness(), half_years(), years_left()][index]
	var slip: float = [0.0, tune().half_slip, tune().lasts_slip][index]
	if absf(value - target) > slip + 1e-9:
		return {"right": false, "line": "", "hint": why(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[index + 2], "found": READINGS,
		"line": words(["lamp", "rate", "box"][index])}

static func ending(pick: String) -> String:
	return words("end_%s" % pick)

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "boxed"
	return {"row": row, "line": ending(pick)}

static func card(row: Dictionary, at_base: bool) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "again": line("again"), "choices": {}}
	if row.stage == "":
		page.lines = [line("intro"), line("claim")]
		page.action = &"side_step"
		page.choices["talk"] = line("ask")
	elif not at_base:
		page.lines = [line("tube"), line("away")]
	elif row.stage == "asked":
		page.action = &"side_read"
		match row.found:
			0:
				page.lines = [line("tube")]
				page.choices[0] = line("date")
			1:
				page.lines = [words("stamp"), line("stock")]
				page.choices[1] = line("meter")
			3:
				page.lines = [words("stamp"), words("beside")]
				page.choices[2] = line("cap")
	elif row.stage == "lasts":
		page.lines = [words("box")]
		for pick: String in PICKS:
			page.choices[pick] = words(pick)
	elif row.stage == "boxed":
		page.lines = [words(row.pick), ending(row.pick)]
	else:
		match row.stage:
			"read": page.lines = [words("beside"), words("covered"), line("clean")]
			"clean": page.lines = [words("lamp"), line("halved")]
			"halved": page.lines = [words("rate"), words("lasts")]
		page.unit = "lux" if row.stage == "read" else "years"
		if row.found & HINT:
			page.lines.append(why(row.stage, row.value))
	return page
