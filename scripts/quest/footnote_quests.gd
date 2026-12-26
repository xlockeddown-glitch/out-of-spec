extends SideRules

const ID: String = "twelve_hundred_tall"
const POLE_M: float = 1.50
const SHADE_M: float = 1.35
const TAPE_M: float = 9.0
const WIDTH_M: float = 3.6
const TIP := Vector2(13.87, -39.09)
const HEIGHT_M: float = (TAPE_M + WIDTH_M / 2.0) * POLE_M / SHADE_M
const OPTIONS: Array[String] = ["paint", "footnote"]

# Two friends can guess before either has read the other's hint: only the first one pays.
const TOGETHER_MS: int = 1000
static var _last_farm: int = 0
static var _last_ms: int = -TOGETHER_MS

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func said(farm: Node, key: String) -> String:
	return line(KnobCase.edition(farm.hullabaloo_state) + "/" + key)

func stages() -> Array[String]:
	return ["asked", "solved", "found", "chosen"]

func picks(stage: String) -> Array[String]:
	if stage in ["found", "chosen"]:
		return OPTIONS
	return []

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if HullabalooCase._guard(farm, who) != "" or not farm.quest_state.has(ID) or QuestEngine.is_done(farm, ID) \
			or not QuestEngine.is_done(farm, KnobCase.QUEST_ID):
		return no
	var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
	if pose.is_empty():
		return no
	var spots: Array[Vector2] = []
	var here := Vector2(pose[0], pose[2])
	var reach := HullabalooHub.NEAR_M + 0.5
	var row: Dictionary = farm.side_state[ID]
	if stage == "" and act == "step" and arg == "talk":
		return "" if TownRounds.in_reach(Hullabaloo.BUNTING, here, reach) else no
	elif stage == "asked" and act == "read" and arg in [0, 1]:
		if arg == 0:
			return "" if TownRounds.in_reach(Hullabaloo.OTTO, here, reach) else no
		spots.append(Footnotes.POLE)
	elif act == "read" and ((stage == "asked" and arg == 2) or (stage == "solved" and arg == 3)):
		spots.assign([TIP, Footnotes.TOWER])
	elif stage == "asked" and act == "answer":
		if (row.found & 7) != 7:
			return line("missing")
		if _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < TOGETHER_MS and row.by != who:
			return line("together")
		spots.append(Footnotes.TOWER)
	elif stage == "found" and act == "choose" and arg in OPTIONS:
		spots.append(Footnotes.TOWER)
	for spot: Vector2 in spots:
		var at: Vector3 = HullabalooTown.spot(spot)
		if here.distance_to(Vector2(at.x, at.z)) <= reach:
			return ""
	return no

func step(farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": said(farm, "bunting")}

static func reading(farm: Node, thing: int) -> String:
	match thing:
		0: return said(farm, "otto")
		1: return line("pole") % [POLE_M, SHADE_M]
		2: return line("tape") % [TAPE_M, WIDTH_M]
	return line("note")

func read(farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == 3:
		row.stage = "found"
	return {"row": row, "line": reading(farm, thing)}

func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	if value >= snappedf(HEIGHT_M - 0.2, 0.1) and value <= snappedf(HEIGHT_M + 0.2, 0.1):
		return {"right": true, "stage": "solved", "line": said(farm, "right")}
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	return {"right": false, "line": line("wrong"), "hint": hint(value)}

static func hint(value: float) -> String:
	if value >= 9.8 and value <= 10.2:
		return line("wall")
	if value >= 1080 and value <= 1320:
		return line("meters")
	return line("compare") % [SHADE_M, TAPE_M]

func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("thanks")}

static func card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	for i: int in 4:
		if row.found & (1 << i):
			lines.append(reading(GameState, i))
	var page: Dictionary = {"title": "Twelve Hundred Tall", "lines": lines}
	if row.stage == "asked":
		lines.append(line("question") if row.found == 7 else line("missing"))
		# The hint cost an hour, so it is still there when the card is opened again.
		if row.value != 0.0:
			lines.append(hint(row.value))
		page.unit = "m"
	elif row.stage == "solved":
		lines.append(line("seek"))
	elif row.stage == "found":
		page.choices = {"paint": line("paint"), "footnote": line("footnote")}
	else:
		lines.append(line("thanks"))
	return page
