class_name DipstickQuest
extends SideRules

const ID: String = "the_honest_dipstick"
const STAGES: Array[String] = ["asked", "looked", "caught", "marked", "known", "given"]

const TANK_L: int = 2000
const TANK_CM: int = 120
const CAN_L: int = 100
const POUR_L: int = 2 * CAN_L
const MARKS: int = TANK_L / (2 * POUR_L)
const QUARTER: float = 0.25
const HINT: int = 1 << 7
const PATCH := Vector2(-87.2, 81.4)
const REACH: float = 2.8
static var _last_farm: int
static var _last_ms: int
static var _last_act: String

func stages() -> Array[String]:
	return STAGES

static func litres(x: float) -> float:
	var chord: float = 1.0 - 2.0 * x
	return (acos(chord) - 2.0 * chord * sqrt(x * (1.0 - x))) / PI * TANK_L

static func height(mark: int) -> float:
	if mark == 0: return 0.0
	var low: float = 0.0
	var high: float = 1.0
	for i: int in 32:
		var middle: float = (low + high) / 2
		if litres(middle) < mark * POUR_L: low = middle
		else: high = middle
	return TANK_CM * (low + high) / 2

static func line(key: String, mark: int = 0) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"): return words
	var even: int = roundi(TANK_L * QUARTER)
	var actual: int = roundi(litres(QUARTER))
	return words.format({"true": SP811.integer(actual), "even": SP811.integer(even),
		"gap": SP811.integer(even - actual), "upper": SP811.integer(roundi(litres(1 - QUARTER))),
		"upper_even": SP811.integer(TANK_L - even), "across": SP811.integer(TANK_CM),
		"height": SP811.number(height(mark), 1) if mark else SP811.number(TANK_CM * QUARTER, 0),
		"liters": SP811.integer(mark * POUR_L), "can": SP811.integer(CAN_L)})

static func marks(row: Dictionary) -> int:
	var count: int = 0
	while count < MARKS and row.found & (1 << (count + 2)): count += 1
	return count

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and QuestEngine.is_done(farm, PatchQuests.ID) and not QuestEngine.is_done(farm, ID)

static func at_tank(farm: Node, who: String) -> bool:
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, NumberNought.ID): return false
	var pose: Array = walkers.area_poses(NumberNought.ID).get(who, [])
	var at: Vector3 = WalkArea.get_area(NumberNought.ID).cell_to_world(NumberNought.CELLS.tank)
	return not pose.is_empty() and Vector2(pose[0], pose[2]).distance_to(Vector2(at.x, at.z)) <= WalkArea.REACH_M + 0.5

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	var talk: bool = act == "step" and arg == "talk"
	var row: Dictionary = farm.side_state[ID]
	var job: String = "read%d" % arg if act == "read" else act
	var together: bool = job == _last_act and _last_farm == farm.get_instance_id() and row.by != who \
		and Time.get_ticks_msec() - _last_ms < PatchQuests.TOGETHER_MS
	if not offered(farm):
		return PatchQuests.line("together") if together and talk and stage == "given" and at_tank(farm, who) else no
	if talk and PatchQuests.on_patch(farm, who) and ClaimCase.foot_of(farm, who).distance_to(PATCH) <= REACH and not farm.forage_night():
		if stage == "": return ""
		if stage in ["asked", "looked"]: return line("calm")
	if not at_tank(farm, who): return no
	if act == "answer" and (arg < 0.0 or arg > TANK_L): return no
	if together: return PatchQuests.line("together")
	if act == "answer" and stage == "marked" and (row.found & (HINT - 1)) == HINT - 1: return ""
	if talk and stage == "looked": return "" if farm.forage_night() else line("day")
	if talk and stage == "known": return ""
	if act == "read":
		if stage == "asked" and arg in [0, 1]: return ""
		if stage == "caught" and arg == marks(row) + 2 and arg < MARKS + 2: return ""
	return no

static func _remember(farm: Node, job: String) -> void:
	_last_act = job
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()

func step(farm: Node, row: Dictionary, _step: String) -> Dictionary:
	_remember(farm, "step")
	row.stage = {"": "asked", "looked": "caught", "known": "given"}[row.stage]
	var said: String = line(row.stage)
	if row.stage == "caught": said += "\n" + line("eyes") + "\n" + line("empty")
	if row.stage == "given": said += "\n" + line("roz")
	return {"row": row, "line": said}

func read(farm: Node, row: Dictionary, thing: int) -> Dictionary:
	_remember(farm, "read%d" % thing)
	var said: String = line("book" if thing == 0 else "dip") if thing < 2 else line("pour", thing - 1)
	if thing < 2 and (row.found & 3) == 3:
		row.stage = "looked"
		said += "\n" + line("looked")
	elif thing == MARKS + 1:
		row.stage = "marked"
		said += "\n" + line("marked")
	return {"row": row, "line": said}

static func hint(value: float) -> String:
	var even: float = QUARTER * TANK_L
	if absf(value - even) <= 1.0: return line("even")
	if absf(value - (even - roundi(litres(QUARTER)))) <= 1.0: return line("gap")
	return line("wide")

func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	_remember(farm, "answer")
	if value >= POUR_L * 1.9 and value <= POUR_L * 2:
		return {"right": true, "stage": "known", "line": line("known") + "\n" + line("half")}
	return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}

static func location(farm: Node) -> String:
	var stage: String = farm.side_state[ID].stage
	if stage != "given" and not offered(farm): return ""
	if stage in ["caught", "marked", "known"]: return "tank"
	if farm.forage_night(): return "jar" if stage == "looked" else ""
	return "seat" if stage == "given" else "patch"

static func wanted(farm: Node, who: String, other: Dictionary) -> Dictionary:
	if location(farm) not in ["patch", "seat"] or not PatchQuests.on_patch(farm, who): return other
	var at: Vector2 = ClaimCase.foot_of(farm, who)
	var distance: float = at.distance_to(PATCH)
	if distance > REACH or distance >= at.distance_to(ClaimCase.ROZ_AT): return other
	if other and distance >= at.distance_to(other.at): return other
	return {"at": PATCH, "job": "edda", "verb": line("talk")}

static func card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines, "again": line("again")}
	if row.stage in ["asked", "looked"]:
		page.choices = {}
		page.action = &"side_read"
		for i: int in 2:
			if row.found & (1 << i): lines.append(line("book" if i == 0 else "dip"))
			else: page.choices[i] = line("read" if i == 0 else "measure")
		if row.stage == "looked":
			lines.append(line("looked"))
			page.action = &"side_step"
			page.choices = {"talk": line("visit")}
	elif row.stage in ["caught", "marked"]:
		var count: int = marks(row)
		if row.stage == "caught":
			if count == 0: lines.append_array([line("caught"), line("eyes"), line("empty")])
			page.action = &"side_read"
			page.choices = {count + 2: line("fill")}
		for i: int in range(1, count + 1): lines.append(line("pour", i))
		if row.stage == "marked":
			lines.append_array([line("marked"), line("question")])
			page.unit = "L"
			if row.found & HINT: lines.append(hint(row.value))
	elif row.stage == "known":
		lines.append_array([line("known"), line("half")])
		page.action = &"side_step"
		page.choices = {"talk": line("give")}
	elif row.stage == "given":
		lines.append_array([line("speaker"), line("given"), line("hatch"), line("roz")])
	return page
