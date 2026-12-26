class_name SupperQuest
extends SideRules

const ID: String = "soup_for_two"
const LEG_M: int = 30
const LEGS: int = 3
const COUNT_ERROR_M: int = 1
const COUNT_LOT_M: int = 10
const LOTS: int = int(float(LEG_M) / COUNT_LOT_M)
const COMPASS_ERROR_DEG: int = 2
const LANTERN_M: int = 3
const WALK: Array[String] = ["planned", "first", "second"]
const GIFTS: Array[String] = ["bread", "lemon", "spoons"]
const BEARINGS: Array[int] = [180, 90, 0]
static var _last_farm: int
static var _last_ms: int
static var _last_who: String
var _sender: String
var _miss: String

func stages() -> Array[String]:
	return ["called", "packed", "planned", "first", "second", "arrived", "eaten", "home"]

func picks(stage: String) -> Array[String]:
	return GIFTS if stage in stages() else []

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func errors(meters: float) -> Vector2:
	return Vector2(sqrt(meters / COUNT_LOT_M) * COUNT_ERROR_M, meters * tan(deg_to_rad(COMPASS_ERROR_DEG)))

static func answers() -> Array[float]:
	var all: Vector2 = errors(LEG_M * LEGS)
	return [roundf(errors(LEG_M).length() * 10) / 10, roundf(all.y * 10) / 10, roundf(all.length() * 10) / 10]

static func bias(farm: Node) -> int:
	return -SideCase.seeded(farm, ID, 0).randi_range(1, COMPASS_ERROR_DEG)

static func lots(farm: Node, leg: int) -> Array[int]:
	# The middle crossing needs the extra pace. The two outer legs end against solid snow.
	var odd: int = SideCase.seeded(farm, ID, leg).randi_range(0, LOTS - 1)
	return pattern(odd, leg)

static func pattern(odd: int, leg: int) -> Array[int]:
	var result: Array[int] = []
	for i: int in LOTS:
		result.append(-COUNT_ERROR_M if (i == odd) != (leg == 2) else COUNT_ERROR_M)
	return result

static func count(meters: float, slips: Array[int]) -> int:
	var total: float = meters
	var lots_walked: float = fmod(meters, LEG_M) / COUNT_LOT_M
	for i: int in slips.size():
		total += slips[i] * (floorf(meters / LEG_M) + clampf(lots_walked - i, 0, 1))
	return roundi(total)

static func hint(value: float) -> String:
	return line("one" if value == answers()[0] else "alone")

static func card(row: Dictionary) -> Dictionary:
	var page: Dictionary = {"title": line("title"), "again": line("again"), "lines": [], "choices": {}}
	match row.stage:
		"called":
			page.lines = [line("called"), line("bring")]
			for pick: String in GIFTS:
				page.choices[pick] = line(pick)
		"packed":
			for key: String in ["packed", "chet", "count", "compass", "light", "legs", "question"]:
				page.lines.append(line(key))
			if row.value != 0:
				page.lines.append(hint(row.value))
			page.action = &"side_answer"
			for answer: float in answers():
				page.choices[answer] = "%.1f m" % answer
		"eaten":
			page.lines = [line("table"), line("ate_" + row.pick), line("eaten")]
		"planned":
			page.lines = [line("planned")]
	return page

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID) or QuestEngine.is_done(farm, ID) or not QuestEngine.is_done(farm, HutCase.QUESTS[0]):
		return no
	var area: String = RelayHut.ID if stage == "arrived" else WhiteWalk.ID
	var walkers: Node = farm._walkers()
	var entry: Dictionary = walkers.in_area.get(who, {})
	if entry.get("area") != area or not walkers.is_pose(entry.get("pose")):
		return no
	var at: Vector3 = walkers.spot(entry.pose)
	var row: Dictionary = farm.side_state[ID]
	var together: bool = act == "answer" and arg in answers() and _last_farm == farm.get_instance_id() \
		and _last_who != who and Time.get_ticks_msec() - _last_ms < 1000
	if stage in WALK:
		var leg: int = WALK.find(stage) + 1
		# The number identifies the round, never a claim about the walker's position.
		if act != "answer" or arg != float(leg):
			# Or a friend's card answer, still on its way when the right one landed.
			return line("together") if together else no
		var here := Vector2(at.x, at.z)
		var gap: Vector2 = WhiteWalk.lantern(leg) - here
		if gap.length() <= LANTERN_M:
			return ""
		var start: Vector2 = WhiteWalk.mark(leg - 1)
		var distance: int = count(here.distance_to(start), lots(farm, leg))
		if here.distance_to(start) <= 2 or here.distance_to(WhiteWalk.lantern(leg - 1)) <= 2:
			return line("distance").format({"n": distance})
		var across: float = absf(gap.y if leg == 2 else gap.x)
		_miss = line("side").format({"bearing": BEARINGS[leg - 1]}) if across > LANTERN_M else line("short").format({"n": distance})
		return _miss if row.found else ""
	var cell: Vector2i = RelayHut.CELLS.table if area == RelayHut.ID else WhiteWalk.ROUTE[0]
	if at.distance_to(WalkArea.get_area(area).cell_to_world(cell)) > WalkArea.REACH_M + 0.5:
		return no
	if stage == "packed" and act == "answer" and arg in answers():
		if row.value == arg:
			return hint(arg)
		if together:
			return line("together")
		_sender = who
		return ""
	if stage == "called" and act == "choose":
		return ""
	return "" if act == "step" and {"": "open", "arrived": "serve", "eaten": "talk"}.get(stage) == arg else no

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = {"open": "called", "serve": "eaten", "talk": "home"}[action]
	return {"row": row, "line": line(row.stage)}

func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
	row.stage = "packed"
	return {"row": row, "line": line("packed")}

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "packed":
		_last_farm = farm.get_instance_id()
		_last_who = _sender
		_last_ms = Time.get_ticks_msec()
		if value != answers()[2]:
			return {"right": false, "line": "", "hint": hint(value)}
		return {"right": true, "line": line("planned"), "stage": "planned"}
	if _miss != "":
		return {"right": false, "line": line("miss"), "hint": _miss, "hint_bit": 1}
	var last: bool = value == LEGS
	return {"right": true, "found": 0, "stage": "arrived" if last else WALK[int(value)], "line": line("arrived" if last else "found")}
