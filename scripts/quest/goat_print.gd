class_name GoatPrint
extends SideRules

const ID := "the_goat_ate_the_small_print"
const STAGES: Array[String] = ["loose", "closer", "turning", "home", "first_back", "second_back", "mended"]
const UNDO: Array[String] = ["open", "serve", "play"]
const HEIGHT: Array[float] = [0.5, 0.8, 1.2]
const SIGN: Array[float] = [1.2, 1.2, 0.8]
const START: Array[Vector2] = [Vector2(6, -38), Vector2(10, -38), Vector2(15, -38)]
const TEMPT: Array[Vector2] = [Vector2(18, -38), Vector2(19, -38), Vector2(20, -38)]
const PADS: Array[Array] = [
	[START[1], Vector2(11.5, -38 - sqrt(5.75))],
	[Vector2(16.4, -38 - sqrt(8.04)), START[2]],
	[Vector2(20.6, -33.8), Vector2(15, -30)]]
const STAND := Vector2(8, -37)
const REACH := 0.88

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

func stages() -> Array[String]:
	return STAGES

static func beats(height: float, distance: float, sign_height: float, sign_distance: float) -> bool:
	# Use decimeters so the 0.8 m and 1.2 m faces tie exactly at the boundary.
	return (height * 10) * sign_distance > (sign_height * 10) * distance

static func wins(q: int, option: int) -> bool:
	if q >= 3:
		var pieces := line("scrap%d" % option).split("…")
		var note := line("note%d" % (q - 3))
		return note.begins_with(pieces[0]) and note.ends_with(pieces[1])
	return beats(HEIGHT[q], START[q].distance_to(PADS[q][option]), SIGN[q], START[q].distance_to(TEMPT[q]))

# A code only means something among the options still on this page.
static func options(q: int) -> Array:
	return range(2) if q < 3 else range(q - 3, 3)

static func miss(row: Dictionary) -> int:
	var q := STAGES.find(row.stage)
	if q >= 0 and q < 6:
		for i: int in options(q):
			var code := (q + 1) * 10.0 + i + 1
			if fmod(absf(row.value), 100.0) == code and not wins(q, i):
				return i
	return -1

static func pending(row: Dictionary) -> int:
	return miss(row) if row.value > 0 else -1

static func answer(row: Dictionary, i: int) -> float:
	# Keep the last two digits for the question and choice. Two rollbacks must
	# not make the first roll valid again while a friend still has the old page.
	var offset := 0.0
	if row.value < 0 and miss(row) >= 0:
		offset = fmod((floorf(-row.value / 100.0) + 1) * 100.0, SideCase.MAX_VALUE)
	return (STAGES.find(row.stage) + 1) * 10.0 + i + 1 + offset

static func hint(q: int, i: int) -> String:
	if q >= 3:
		return "%s %s" % [line("scrap%d" % i), line("wrong")]
	var d := START[q].distance_to(PADS[q][i])
	var s := START[q].distance_to(TEMPT[q])
	return line("sums") % [HEIGHT[q], d, HEIGHT[q] / d, SIGN[q], s, SIGN[q] / s]

static func result(q: int) -> String:
	return line(["next", "next", "home", "fixed", "fixed", "done"][q])

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if HullabalooCase._guard(farm, who) != "" or who not in farm.players_present() or not farm.quest_state.has(ID) \
			or not QuestEngine.is_done(farm, "twelve_hundred_tall"):
		return no
	var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
	if pose.size() < 3 or not pose[0] is float or not pose[2] is float or not is_finite(pose[0]) or not is_finite(pose[2]):
		return no
	var row: Dictionary = farm.side_state[ID]
	var q := STAGES.find(stage)
	var at: Vector2
	var reach := HullabalooHub.NEAR_M
	if stage != "":
		if q < 0 or act not in ["answer", "step"]:
			return no
		if act == "answer" and q > 0:
			for previous: int in options(q - 1):
				var code := q * 10.0 + previous + 1
				if fmod(arg, 100.0) == code:
					return result(q - 1)
		if q == 6:
			return no
		var i := pending(row)
		if i >= 0:
			if act == "answer":
				return hint(q, i)
			if arg != UNDO[q % 3]:
				return no
		elif act == "answer" and arg is float:
			for option: int in options(q):
				if arg == answer(row, option):
					i = option
			if i < 0:
				return no
		else:
			return no
		at = PADS[q][i] if q < 3 else STAND
		reach = REACH if q < 3 else 2.5
	elif act != "step" or arg != "talk":
		return no
	if QuestEngine.is_done(farm, ID):
		return no
	var here := Vector2(pose[0], pose[2])
	if stage == "":
		return "" if TownRounds.in_reach(Hullabaloo.PRU, here, reach + 0.5) else no
	var world := HullabalooTown.spot(at)
	if here.distance_to(Vector2(world.x, world.z)) > reach + 0.5:
		return no
	return ""

func step(_farm: Node, row: Dictionary, verb: String) -> Dictionary:
	if verb == "talk":
		row.stage = "loose"
	else:
		row.value = -row.value
	return {"row": row, "line": line("pru" if verb == "talk" else "retry")}

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var q := STAGES.find(row.stage)
	for i: int in options(q):
		if answer(row, i) == value:
			var right := wins(q, i)
			return {"right": right, "stage": STAGES[q + 1], "line": result(q) if right else (line("miss") if q < 3 else ""),
				"hint": "" if right else hint(q, i)}
	return {}

# Each pad keeps its own page. A friend's next roll is at a different station.
static func card(row: Dictionary, station: int) -> Dictionary:
	var lines: Array[String] = []
	var choices: Dictionary = {}
	var page := {"title": line("title"), "lines": lines, "choices": choices, "again": line("again"), "action": &"side_answer"}
	var q := STAGES.find(row.stage)
	if q < 0:
		lines.append(SideCase.words("refused"))
		return page
	var lost := miss(row)
	if q < 3:
		lines.append(line("rule"))
		lines.append(line("sizes") % [HEIGHT[q], START[q].distance_to(PADS[q][0]), START[q].distance_to(PADS[q][1]),
			SIGN[q], START[q].distance_to(TEMPT[q])])
		if station not in [2 * q, 2 * q + 1]:
			lines.append(line("next"))
		elif pending(row) < 0:
			choices[answer(row, station % 2)] = line("roll") % "AB"[station % 2]
	elif station != 6:
		lines.append(line("home"))
	else:
		lines.append(line("fizz"))
		for i: int in q - 3:
			lines.append(line("claim%d" % i) + "\n" + line("note%d" % i))
		if q == 6:
			lines.append(line("done"))
			return page
		lines.append(line("mend") % line("claim%d" % (q - 3)))
		if pending(row) < 0:
			for i: int in [2, 0, 1]:
				if i in options(q):
					choices[answer(row, i)] = line("scrap%d" % i)
	if lost >= 0:
		if pending(row) >= 0:
			if q < 3:
				lines.append(line("miss"))
				lines.append(line("return") % "AB"[lost])
			if station == (q * 2 + lost if q < 3 else 6):
				page.action = &"side_step"
				choices[UNDO[q % 3]] = line("back" if q < 3 else "lift")
		lines.append(hint(q, lost))
	if not choices.is_empty() and page.action == &"side_answer":
		lines.append(line("risk"))
	return page
