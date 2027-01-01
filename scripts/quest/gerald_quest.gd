class_name GeraldQuest
extends SideRules

const ID := "gerald_underground"
const ZONE := OlympusDepth.ZONE
const STAGES: Array[String] = ["asked", "weighed", "percent", "why", "watered", "named"]
const PICKS: Array[String] = ["geraldine", "second", "other"]
const ALL := 15
const HINT := 16
# Separate the radio buttons from either weight or percentage, even on a late press.
const TIN := -1.0
const SALT := -2.0
const STOVE := -3.0

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "seedling")

static func stop() -> Vector3:
	var at: Array = tune().stop_m
	return Vector3(at[0], 0, at[1])

static func percent() -> float:
	var d := tune()
	return 100.0 * (d.wet_g - d.dry_g) / (d.dry_g - d.tin_g)

static func water_g() -> float:
	var d := tune()
	return (d.target_pct - percent()) / 100.0 * d.pot_kg * 1000.0

static func line(key: String) -> String:
	var words := str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))
	if not words.contains("{"):
		return words
	var d := tune()
	return words.format({"probe": SP811.integer(d.probe_pct), "wet": SP811.integer(d.wet_g),
		"dry": SP811.integer(d.dry_g), "tin": SP811.integer(d.tin_g), "actual": SP811.number(percent(), 0),
		"target": SP811.integer(d.target_pct), "kg": SP811.integer(d.pot_kg),
		"grams": SP811.integer(d.pot_kg * 1000), "add": SP811.number(water_g(), 0)})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["watered", "named"] else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) \
		and QuestEngine.is_done(farm, PeasQuest.ID) and ZONE in farm.zones_unlocked

## Posy offers the quest at her pod. Once the sample is weighed she also hears there why the probe read high.
static func can_ask() -> bool:
	return offered(GameState) and GameState.side_state[ID].stage in ["", "percent"] \
		and HillQuests.is_at(GameState, GameState.local_player_id, "posy")

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm) or who in farm._in_transit or farm.is_camping(who):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and HillQuests.is_at(farm, who, "posy") else no
	if not (stage == "percent" and HillQuests.is_at(farm, who, "posy")) and not at_hub_stop(farm, who, ZONE, stop(), tune().reach_m):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	if stage == "asked":
		return "" if act == "read" and arg < 4 and row.found == (1 << arg) - 1 else no
	if stage == "watered":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or stage not in ["weighed", "percent", "why"]:
		return no
	if (stage == "percent") != (arg in [TIN, SALT, STOVE]):
		return no
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _job: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("away")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if row.found == ALL:
		row.stage = "weighed"
	return {"row": row, "line": line(["reading", "wet", "dried", "dry"][thing])}

static func hint(stage: String, value: float) -> String:
	var d := tune()
	if stage == "percent":
		return line("no_tin" if value == TIN else "no_stove")
	if stage == "why":
		return line("total" if value == d.target_pct * d.pot_kg * 10 else "gap")
	var loss: float = d.wet_g - d.dry_g
	for weight: float in [d.dry_g, d.wet_g, d.wet_g - d.tin_g]:
		if absf(value - 100.0 * loss / weight) <= d.slip_pct:
			if weight == d.dry_g:
				return line("with_tin")
			return line("wet_tin" if weight == d.wet_g else "wet_soil")
	return line("loss")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	match row.stage:
		"weighed":
			if absf(value - percent()) <= tune().slip_pct:
				return {"right": true, "stage": "percent", "found": ALL, "line": line("result")}
		"percent":
			if value == SALT:
				return {"right": true, "stage": "why", "found": ALL, "line": line("reason")}
		"why":
			if absf(value - water_g()) <= tune().slip_g:
				return {"right": true, "stage": "watered", "found": ALL, "line": line("up")}
	return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}

static func ending(pick: String) -> String:
	return line("end_%s" % pick)

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "named"
	return {"row": row, "line": ending(pick)}

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "again": line("again")}
	page.in_person = home
	if home and row.stage not in ["", "percent"]:
		page.lines = [line("away")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("worry")]
			page.action = &"side_step"
			page.choices["talk"] = line("help")
		"asked":
			page.action = &"side_read"
			match row.found:
				0:
					page.lines = [line("arrive")]
					page.choices[0] = line("probe")
				1:
					page.lines = [line("reading"), line("stamp")]
					page.choices[1] = line("weigh")
				3:
					page.lines = [line("wet")]
					page.choices[2] = line("heat")
				7:
					page.lines = [line("wet"), line("dried")]
					page.choices[3] = line("again_weigh")
		"weighed":
			page.lines = [line("wet"), line("dry"), line("percent")]
			page.unit = "%"
		"percent":
			page.lines = [line("result"), line("clue")]
			page.action = &"side_answer"
			page.choices = {TIN: line("tin"), SALT: line("salt"), STOVE: line("stove")}
		"why":
			page.lines = [line("reason"), line("pot")]
			page.unit = "g"
		"watered":
			page.lines = [line("up")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"named":
			page.lines = [ending(row.pick)]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.lines.append(hint(row.stage, row.value))
	return page

static func open_home(parent: Node) -> void:
	if is_instance_valid(parent) and can_ask():
		SideCardUI.open_for(parent, ID, card.bind(true))
