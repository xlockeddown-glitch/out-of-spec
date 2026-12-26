class_name FizzSurvey
extends SideRules

const ID := "nine_out_of_ten"
const PEOPLE := 11
const CUPS := 3
const RIGHT := 4
const CLEAR := 8
const WALL := Vector2(-0.1, -5.5)
const TABLE := Vector2(-5.46, -0.19)
const REACH := 3.2
const STAGES: Array[String] = ["asked", "seen", "shuffled", "tasted", "judged", "chosen"]
const POSTERS: Array[String] = ["worse", "four"]
const MISS := 2  # Zero people is a real guess too.
static var _last_farm: int
static var _last_ms: int = -1000
static var _last_question: String

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

# Start with nobody right. Each successive term moves one miss to the other pile.
static func tail(minimum: int) -> float:
	var p := 1.0 / CUPS
	var term := pow(1.0 - p, PEOPLE)
	var total := 0.0
	for k: int in PEOPLE + 1:
		if k >= minimum:
			total += term
		term *= (PEOPLE - k) * p / ((k + 1) * (1.0 - p))
	return total

static func result(key: String) -> String:
	return line(key).format({"people": PEOPLE, "cups": CUPS, "right": RIGHT, "clear": CLEAR,
		"mean": "%.1f" % (float(PEOPLE) / CUPS), "chance": roundi(100 * tail(RIGHT)), "limit": ceili(100 * tail(CLEAR))})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	if stage in ["judged", "chosen"]:
		return POSTERS
	return []

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if HullabalooCase._guard(farm, who) != "" or not farm.quest_state.has(ID) or not QuestEngine.is_done(farm, GoatPrint.ID):
		return no
	var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
	if pose.size() < 3 or not pose[0] is float or not pose[2] is float:
		return no
	var here := Vector2(pose[0], pose[2])
	var row: Dictionary = farm.side_state[ID]
	# A friend's right answer has already turned the page.
	if act == "answer" and _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < 1000 \
			and row.by != who and _near(here, WALL if _last_question == "asked" else TABLE):
		return line("together")
	if QuestEngine.is_done(farm, ID):
		return no
	if act == "answer" and (arg < 0 or arg > 10 or arg != floorf(arg)):
		# Counting questions get a kind word; the free-for-all of the tasting only takes its three buttons.
		if stage != "asked" or not (row.found & 1) or not _near(here, WALL):
			return no
		return line("other") if arg is float and arg > 10 and arg == floorf(arg) else line("whole")
	if stage == "" and act == "step" and arg == "talk" and TownRounds.in_reach(Hullabaloo.OTTO, here, HullabalooHub.NEAR_M + 0.5):
		return ""
	if _near(here, WALL):
		if stage == "asked" and ((act == "read" and arg == 0) or (act == "answer" and row.found & 1)):
			return ""
		if stage == "judged" and act == "choose" and arg in POSTERS:
			return ""
	if _near(here, TABLE):
		if stage == "seen" and act == "step" and arg == "serve":
			return line("first")
		if act == "step" and ((stage == "seen" and arg == "open") or (stage == "shuffled" and arg == "serve")):
			return ""
		if stage == "tasted" and act == "answer" and arg in [1.0, 2.0, 3.0]:
			return ""
	return no

static func _near(here: Vector2, at: Vector2, reach: float = REACH) -> bool:
	var spot := HullabalooTown.spot(at)
	return here.distance_to(Vector2(spot.x, spot.z)) <= reach + 0.5

func step(_farm: Node, row: Dictionary, verb: String) -> Dictionary:
	row.stage = {"talk": "asked", "open": "shuffled", "serve": "tasted"}[verb]
	return {"row": row, "line": result("otto" if verb == "talk" else row.stage)}

func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	return {"row": row, "line": line("photos")}

static func hint(stage: String, value: float) -> String:
	if stage == "tasted":
		return result("guess" if value == 1 else "proof")
	return line({10: "horns", 9: "hats", 2: "goat"}.get(int(value), "other"))

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	_last_question = row.stage
	var count: bool = row.stage == "asked"
	if value == (1 if count else 2):
		var next := "seen" if count else "judged"
		return {"right": true, "stage": next, "line": line(next), "found": 1}
	return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": MISS}

func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("chosen")}

static func card(row: Dictionary, wall: bool) -> Dictionary:
	var lines: Array[String] = []
	var page := {"title": line("title"), "lines": lines, "again": line("again")}
	if wall:
		lines.append(line(row.pick if row.stage == "chosen" and row.pick in POSTERS else "old"))
		if row.stage == "asked":
			if row.found & 1:
				lines.append_array([line("photos"), line("count")])
				page.unit = ""
			else:
				page.action = &"side_read"
				page.choices = {0: line("look")}
		elif row.stage == "judged":
			lines.append(line("poster"))
			page.choices = {"worse": line("worse"), "four": line("four")}
		elif row.stage != "" and row.stage != "chosen":
			lines.append(line("seen"))
	elif row.stage in ["tasted", "judged", "chosen"]:
		for key: String in ["tasted", "mean", "chance", "clear"]:
			lines.append(result(key))
		if row.stage == "tasted":
			lines.append(line("question"))
			page.action = &"side_answer"
			page.choices = {1.0: line("tell"), 2.0: line("unsure"), 3.0: line("same")}
		else:
			lines.append(line("judged"))
	else:
		lines.append(line("test"))
		if row.stage in ["seen", "shuffled"]:
			page.action = &"side_step"
			if row.stage == "seen":
				page.choices = {"open": line("shuffle"), "serve": line("pour")}
			else:
				lines.append(line("shuffled"))
				page.choices = {"serve": line("pour")}
	if page.has("unit") or page.get("action") == &"side_answer":
		lines.append(line("risk"))
		if row.found & MISS:
			lines.append(hint(row.stage, row.value))
	return page
