class_name PeaLampQuest
extends SideRules

const ID := "a_lamp_for_one_pea"
const ZONE := Shuttle.OUTER_MOONS
const STAGES: Array[String] = ["asked", "pots", "seen", "leaf", "why", "hours", "lit"]
const PICKS: Array[String] = ["dot", "clover", "sunday"]
const RESULTS := ["white_lux", "pink_lux", "white_leaf", "pink_leaf"]
const READINGS := 15
const HINT := 16
const TIMER := 32
# A late choice from the radio cannot count as an answer in hours.
const DISTANCE := -1.0
const EYES := -2.0
const HEAT := -3.0
# Which pea has grown better?
const WHITE := -4.0
const PINK := -5.0

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "pea_lamp")

static func stop() -> Vector3:
	var at: Array = tune().stop_m
	return Vector3(at[0], 0, at[1])

static func hourly(rate: float) -> float:
	return rate * 3600.0 / 1e6

static func hours(rate: float) -> float:
	return tune().daily_mol / hourly(rate)

static func line(key: String) -> String:
	var words := str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))
	if not words.contains("{"):
		return words
	var d := tune()
	return words.format({"white": SP811.integer(d.white_lux), "pink": SP811.integer(d.pink_lux),
		"low": SP811.integer(d.white_umol), "high": SP811.integer(d.pink_umol),
		"dim": SP811.number(hourly(d.white_umol)), "bright": SP811.number(hourly(d.pink_umol)),
		"need": SP811.integer(d.daily_mol), "long": SP811.number(hours(d.white_umol), 0),
		"time": SP811.number(hours(d.pink_umol), 1)})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["hours", "lit"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, PeasQuest.ID) and farm.lab_gate_open("expedition_permit")

static func can_ask() -> bool:
	return offered(GameState) and GameState.side_state[ID].stage == "" \
		and HillQuests.is_at(GameState, GameState.local_player_id, "posy")

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and not farm.is_camping(who) \
			and who not in farm._in_transit and HillQuests.is_at(farm, who, "posy") else no
	if not FarStop.at(farm, who, ZONE, stop(), 0, tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	if stage in ["asked", "seen"]:
		return "" if act == "read" and arg in ([0, 1] if stage == "asked" else [2, 3]) and not row.found & (1 << arg) else no
	if stage == "hours":
		if row.found & TIMER:
			return "" if act == "choose" and arg in PICKS else no
		return "" if act == "step" and arg == "open" else no
	if act != "answer" or stage not in ["pots", "leaf", "why"] or (stage == "leaf") != (arg in [DISTANCE, EYES, HEAT]) \
			or (stage == "pots") != (arg in [WHITE, PINK]):
		return no
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, job: String) -> Dictionary:
	if job == "talk":
		row.stage = "asked"
		return {"row": row, "line": line("away")}
	row.found |= TIMER
	return {"row": row, "line": line("set")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == 3:
		row.stage = "pots"
		return {"row": row, "line": line("grown")}
	if row.found == READINGS:
		row.stage = "leaf"
		return {"row": row, "line": line("leaf")}
	return {"row": row, "line": line(RESULTS[thing])}

static func hint(stage: String, value: float) -> String:
	if stage == "pots":
		return line("leaves")
	if stage == "leaf":
		return line("distance" if value == DISTANCE else "heat")
	return line("white_time" if is_equal_approx(value, hours(tune().white_umol)) else "divide")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "pots" and value == PINK:
		return {"right": true, "stage": "seen", "found": 3, "line": line("plant")}
	if row.stage == "leaf" and value == EYES:
		return {"right": true, "stage": "why", "found": READINGS, "line": line("eyes")}
	if row.stage == "why" and absf(value - hours(tune().pink_umol)) <= tune().slip_h + 1e-9:
		return {"right": true, "stage": "hours", "found": READINGS, "line": line("time")}
	return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "lit"
	return {"row": row, "line": line("end_%s" % pick)}

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "again": line("again")}
	if home and row.stage != "":
		page.lines = [line("away")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("worry")]
			page.action = &"side_step"
			page.choices["talk"] = line("take")
		"asked", "seen":
			var base: bool = row.stage == "asked"
			page.lines = [line("base" if base else "plant")]
			page.action = &"side_read"
			for i: int in ([0, 1] if base else [2, 3]):
				if row.found & (1 << i):
					page.lines.append(line(RESULTS[i]))
				else:
					page.choices[i] = line("read_white" if i % 2 == 0 else "read_pink")
		"pots":
			page.lines = [line("white_lux"), line("pink_lux"), line("grown")]
			page.action = &"side_answer"
			page.choices = {WHITE: line("pea_white"), PINK: line("pea_pink")}
			page.bench = {"id": "peas", "art": HandPictures.peas}
		"leaf":
			page.lines = [line("lux"), line("leaf"), line("why")]
			page.action = &"side_answer"
			page.choices = {DISTANCE: line("closer"), EYES: line("sight"), HEAT: line("warm")}
		"why":
			page.lines = [line("eyes"), line("rate"), line("hours")]
			page.unit = "h"
		"hours":
			if row.found & TIMER:
				page.lines = [line("set"), line("name")]
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
			else:
				page.lines = [line("time"), line("day")]
				page.action = &"side_step"
				page.choices["open"] = line("timer")
		"lit":
			page.lines = [line("end_%s" % row.pick)]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.lines.append(hint(row.stage, row.value))
	return page

static func open_home(parent: Node) -> void:
	if is_instance_valid(parent) and can_ask():
		SideCardUI.open_for(parent, ID, card.bind(true))
