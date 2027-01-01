class_name SorryBoltQuest
extends SideRules

const ID := "sorry_bolt"
const PICKS: Array[String] = ["plank", "tractor", "bucket"]
const CARD := 1
const HINT := 2
# Keep a late choice from counting as a guess at the torque.
const EARTH := -1.0
const ROCK := -2.0
const MASS := -3.0
# The choices for the bolt that held, from left to right.
const BOLTS: Array[float] = [-4.0, -5.0, -6.0, -7.0]
# Readings 2 to 5 stand for the tightened bolts.
const FIRST := 2
const ALL := 15 << FIRST

func stages() -> Array[String]:
	return ["asked", "loose", "hung", "why", "worked", "tight"]

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["worked", "tight"] else ([] as Array[String])

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "swing")

static func stop() -> Vector3:
	var at: Array = tune().stop_m
	return Vector3(at[0], 0, at[1])

## The one bolt that hasn't turned. Every farm has its own.
static func held(farm: Node) -> int:
	return SideCase.seeded(farm, ID, 0).randi_range(0, BOLTS.size() - 1)

## Which bolts stand straight, one bit for each.
static func straight(farm: Node) -> int:
	var row: Dictionary = farm.side_state[ID]
	return 15 if row.stage == "tight" else 1 << held(farm) | (row.found >> FIRST & 15 if row.stage == "worked" else 0)

static func torque(gravity: float = MoonGravity.MARS_FALL_MPS2) -> float:
	var t := tune()
	return t.mass_kg * gravity * t.arm_m

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var t := tune()
	var earth := torque(t.earth_mps2)
	return words.format({"target": SP811.integer(t.target_nm), "mass": SP811.integer(t.mass_kg),
		"arm": SP811.number(t.arm_m, 1), "shown": SP811.integer(roundi(earth)),
		"earth": SP811.number(t.earth_mps2), "mars": SP811.number(MoonGravity.MARS_FALL_MPS2),
		"true": SP811.number(torque()), "old": SP811.number(t.target_nm * torque() / earth, 1)})

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, HillQuests.ID) \
		and OlympusDepth.ZONE in farm.zones_unlocked

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if stage == "":
		if act != "step" or arg != "talk" or who in farm._in_transit or farm.is_camping(who):
			return no
		return "" if HillQuests.is_at(farm, who, "ferro") else no
	if not at_hub_stop(farm, who, OlympusDepth.ZONE, stop(), tune().reach_m):
		return line("go")
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"asked":
			if act != "answer" or arg not in BOLTS:
				return no
		"loose":
			return "" if act == "step" and arg == "play" else no
		"hung":
			if not row.found & CARD:
				return "" if act == "read" and arg == 0 else no
			if act != "answer" or arg not in [EARTH, ROCK, MASS]:
				return no
		"why":
			if act != "answer":
				return no
			if arg < 0:
				return line("negative")
		"worked":
			if act == "read":
				return "" if arg >= FIRST and arg < FIRST + BOLTS.size() else no
			return "" if act == "choose" and arg in PICKS and row.found & ALL == ALL else no
		_:
			return no
	return hint(arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	if action == "talk":
		row.stage = "asked"
		return {"row": row, "line": line("lend")}
	row.stage = "hung"
	return {"row": row, "line": line("dial")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": line("card" if thing == 0 else "held")}

static func hint(value: float) -> String:
	if value in BOLTS:
		return line("crooked")
	if value < 0:
		return line("solid" if value == ROCK else "same")
	return line("earth_hint" if absf(value - torque(tune().earth_mps2)) <= tune().tolerance_nm else "hint")

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "asked":
		if value == BOLTS[held(farm)]:
			return {"right": true, "stage": "loose", "found": 0, "line": line("turned")}
		return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}
	var cause: bool = row.stage == "hung"
	var tolerance: float = tune().tolerance_nm
	var right := value == EARTH if cause else value >= torque() - tolerance and value <= torque() + tolerance
	if not right:
		return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}
	return {"right": true, "stage": "why" if cause else "worked", "found": CARD, "line": line("reason" if cause else "result")}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "tight"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "lines": [], "choices": {}}
	if home and row.stage != "":
		page.lines = [line("lend"), line("go")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("bolts")]
			page.action = &"side_step"
			page.choices = {"talk": line("take")}
		"asked":
			page.lines = [line("look")]
			page.action = &"side_answer"
			for i: int in BOLTS.size():
				page.choices[BOLTS[i]] = line(["first", "second", "third", "fourth"][i])
			page.bench = {"id": "bolts", "art": HandPictures.bolts.bind(straight(GameState), -1)}
		"loose":
			page.lines = [line("turned")]
			page.action = &"side_step"
			page.choices = {"play": line("hang")}
		"hung":
			page.lines = [line("dial")]
			if row.found & CARD:
				page.lines = [line("card"), line("small"), line("question")]
				page.action = &"side_answer"
				page.choices = {ROCK: line("rock"), EARTH: line("earth"), MASS: line("mass")}
			else:
				page.action = &"side_read"
				page.choices = {0: line("read")}
		"why":
			page.lines = [line("reason"), line("work")]
			page.unit = "N·m"
		"worked":
			if row.found & ALL == ALL:
				page.lines = [line("seat")]
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
			else:
				var next := FIRST
				while row.found & (1 << next):
					next += 1
				page.lines = [line("result"), line("fix")]
				page.bench = {"id": "pull%d" % next, "kind": "hold", "key": line("pull"), "off_key": line("pull_off"), "read": next,
					"low": line("loose"), "high": line("over"),
					"art": HandPictures.bolts.bind(straight(GameState), next - FIRST)}.merged(tune().pull)
		"tight":
			page.lines = [line("end_" + row.pick), line("thanks")]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.lines.push_front(hint(row.value))
	return page
