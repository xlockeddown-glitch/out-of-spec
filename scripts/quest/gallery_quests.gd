class_name GalleryQuests
extends SideRules

const ID: String = "colder_said_the_robot"
const POSTS: String = "ABC"
const TOGETHER_MS: int = 1000
# Zero is a real guess. A correct factor cannot be a previous miss in "agreed".
const NO_GUESS: float = 2.0
static var _last_farm: int
static var _last_ms: int
static var _last_stage: String
static var _last_who: String
var _sender: String

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

func stages() -> Array[String]:
	return ["agreed", "halved", "bolted", "found"]

static func breakfast(farm: Node) -> bool:
	return farm.breakfast_stage in ["offered", "read_one", "read_two"]

static func second(farm: Node) -> int:
	return SideCase.seeded(farm, ID, hash("second")).randi_range(2, 9)

static func meters(post: String, spot: String) -> float:
	return LowerGallery.CELLS[post].distance_to(LowerGallery.CELLS[spot]) * WalkArea.CELL_M

static func said(post: String, spot: String) -> int:
	return roundi(meters(post, spot) / 2.0)

static func first_bit(stage: String) -> int:
	return 5 if stage == "bolted" else 2

static func readings(row: Dictionary, farm: Node) -> Dictionary[String, int]:
	var heard: Dictionary[String, int] = {}
	if row.stage in ["halved", "bolted"]:
		for i: int in 3:
			if row.found & (1 << (first_bit(row.stage) + i)):
				heard[POSTS[i]] = said(POSTS[i], "1" if row.stage == "halved" else str(second(farm)))
	return heard

static func _next_stage(stage: String) -> String:
	return "halved" if stage == "agreed" else "bolted" if stage == "halved" else "found"

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var why: String = _problem(farm, who, stage, act, arg)
	# A friend's right answer just moved the quest on, so an answer meant for the old round meets the
	# generic refusal or the "posts" line here. It is told a friend did it instead, with no turn spent
	# and nothing said about its number. An answer that fits the new round is judged as usual.
	if why in [SideCase.words("refused"), line("posts")] and act == "answer" and stage != "" and stage == _next_stage(_last_stage) \
			and _last_farm == farm.get_instance_id() and who != _last_who and Time.get_ticks_msec() - _last_ms < TOGETHER_MS:
		return line("together")
	return why

func _problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID) or not QuestEngine.is_done(farm, SomewhereCase.QUEST_ID):
		return no
	var together: bool = act == "answer" and _last_farm == farm.get_instance_id() and who != _last_who \
		and Time.get_ticks_msec() - _last_ms < TOGETHER_MS
	if QuestEngine.is_done(farm, ID):
		return line("together") if together and _last_stage == "bolted" else no
	var area: String = SingingCave.ID if stage == "" else LowerGallery.ID
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, area):
		return no
	var row: Dictionary = farm.side_state[ID]
	var cell: Vector2i = LowerGallery.RADIO
	if stage == "" and act == "step" and arg == "talk":
		cell = LowerGallery.RADIO
	elif stage == "agreed" and (act == "answer" or (act == "read" and arg in [0, 1])):
		cell = LowerGallery.CELLS["lamp" if act == "read" and arg == 0 else "A"]
	elif stage in ["halved", "bolted"] and act == "read" and arg in range(first_bit(stage), first_bit(stage) + 3):
		cell = LowerGallery.CELLS[POSTS[arg - first_bit(stage)]]
	elif stage in ["halved", "bolted"] and act == "answer" and arg is float and arg == floorf(arg) and arg >= 1 and arg <= 9:
		cell = LowerGallery.CELLS[str(int(arg))]
	else:
		return no
	var at: Vector3 = walkers.spot(walkers.area_poses(area)[who])
	if not at.is_finite() or at.distance_to(WalkArea.get_area(area).cell_to_world(cell)) > WalkArea.REACH_M + 0.5:
		return no
	if stage == "" and breakfast(farm):
		return line("busy")
	if act == "answer":
		if stage == "agreed" and row.found & 3 != 3:
			return line("missing")
		if stage != "agreed" and readings(row, farm).size() < 2:
			return line("posts")
		if together and stage == _last_stage:
			return line("together")
		if arg == row.value and (stage != "agreed" or row.value != NO_GUESS):
			return hint(row, arg, farm)
		_sender = who
	return ""

func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "agreed"
	return {"row": row, "line": line("agreed") + "\n" + line("fixed")}

static func lamp_reading() -> String:
	var number: int = said("A", "lamp")
	return line("six") if number == 6 else str(number)

static func measure(thing: int) -> String:
	return line("tape") % meters("A", "lamp") if thing == 0 else line("measurement") % lamp_reading()

func read(farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing < 2:
		row.value = NO_GUESS
		return {"row": row, "line": measure(thing)}
	var post: String = POSTS[(thing - 2) % 3]
	var heard: Dictionary = readings(row, farm)
	if heard.size() == 1:
		row.value = 0.0 # Clear the previous answer before a nook can be tried.
	return {"row": row, "line": line("report") % [post, heard[post]]}

static func hint(row: Dictionary, value: float, farm: Node) -> String:
	if row.stage == "agreed":
		if value >= 0.4 and value <= 0.6:
			return line("half")
		if value == 1:
			return line("one") % [lamp_reading(), meters("A", "lamp")]
		return line("more" if value == 6 else "ratio")
	var worst: float = -1.0
	var text: String = ""
	var heard: Dictionary = readings(row, farm)
	for post: String in heard:
		var distance: float = meters(post, str(int(value)))
		var error: float = absf(distance - 2 * heard[post])
		if error > worst:
			worst = error
			text = line("miss") % [int(value), distance, post, heard[post], 2 * heard[post]]
	return text

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_who = _sender
	_last_stage = row.stage
	_last_ms = Time.get_ticks_msec()
	var next: String = "halved" if row.stage == "agreed" else "bolted" if row.stage == "halved" else "found"
	var right: bool = value >= 1.9 and value <= 2.1 if next == "halved" else value == (1 if next == "bolted" else second(farm))
	if right:
		return {"right": true, "stage": next, "line": line(next)}
	return {"right": false, "line": "", "hint": hint(row, value, farm)}

static func card(row: Dictionary, spot: String = "A", farm: Node = GameState) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines}
	if row.stage == "":
		lines.append(line("ask"))
		page.action = &"side_step"
		page.choices = {"talk": line("yes")}
	elif row.stage == "agreed":
		for i: int in 2:
			if row.found & (1 << i):
				lines.append(measure(i))
		lines.append(line("factor" if row.found == 3 else "missing"))
		if spot == "A":
			page.unit = "meters"
		if row.found == 3 and row.value != NO_GUESS:
			lines.append(hint(row, row.value, farm))
	elif row.stage in ["halved", "bolted"]:
		var heard: Dictionary = readings(row, farm)
		for post: String in heard:
			lines.append(line("report") % [post, heard[post]])
		lines.append(line("posts" if heard.size() < 2 else "halved"))
		if heard.get("A") == 5 and heard.get("B") == 4:
			lines.append(line("apart") % [heard.A, heard.B, meters("A", "B")])
		if heard.size() >= 2 and row.value >= 1 and row.value <= 9:
			lines.append(hint(row, row.value, farm))
		if spot.is_valid_int():
			lines.append(line("hour"))
			page.action = &"side_answer"
			page.choices = {float(spot): line("look")}
	else:
		lines.append(line("hours"))
	return page

static func pim_in_gallery(farm: Node) -> bool:
	var stage: String = farm.side_state[ID].stage
	if stage != "found":
		return stage in ["agreed", "halved", "bolted"]
	var day: int = GameClock.get_day_index()
	return not breakfast(farm) and GameClock.elapsed_days >= GameClock.elapsed_at_hour(day, 10) and GameClock.elapsed_days < GameClock.elapsed_at_hour(day, 16)

static func daily_nook(farm: Node, day: int) -> int:
	# Rotate between three groups so adjacent days can never draw the same curtain.
	return 1 + posmod(day, 3) + 3 * SideCase.seeded(farm, ID, day).randi_range(0, 2)
