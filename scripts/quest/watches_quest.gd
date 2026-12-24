class_name WatchesQuest
extends SideRules

const ID: String = "seven_watches"
const SLOW: int = 240
const WATCHES: Array[int] = [1, -2, 0, 2, -1, 232, 245]
const ALL: int = (1 << 7) - 1
# Reading 7 is the noon proof. Reading 8 is the paid hint for the current question.
const HINT: int = 1 << 8
const OPTIONS: Array[String] = ["set", "card"]
const TOGETHER_MS: int = 1000
static var _last_farm: int = 0
static var _last_ms: int = -TOGETHER_MS

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

## What the key does here, with the key in front.
static func key_hint(key: String) -> String:
	return "[%s] %s" % [Controls.prompt(&"interact"), line(key)]

func stages() -> Array[String]:
	return ["asked", "counted", "timed", "clear", "proved", "spoken", "chosen"]

func picks(stage: String) -> Array[String]:
	if stage in ["spoken", "chosen"]:
		return OPTIONS
	return []

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and QuestEngine.is_done(farm, BedsCase.QUEST)

static func argues_today(row: Dictionary, day: int) -> bool:
	return row.stage == "chosen" and day > row.wait_until and (day - int(row.wait_until)) % 7 == 0

static func philippa_in_garden(farm: Node) -> bool:
	var row: Dictionary = farm.side_state[ID]
	var day: int = GameClock.get_day_index()
	return not BedsCase.is_night(farm.quiet_state) and (row.stage == "proved" or argues_today(row, day)) \
		and GameClock.elapsed_days >= GameClock.elapsed_at_hour(day, 14) and GameClock.elapsed_days < GameClock.elapsed_at_hour(day, 15)

static func noon_window() -> bool:
	var day: int = GameClock.get_day_index()
	return GameClock.elapsed_days >= GameClock.elapsed_at_hour(day, 11) and GameClock.elapsed_days <= GameClock.elapsed_at_hour(day, 13)

## What the garden radio says while there is nothing to play on it.
static func radio_line(row: Dictionary) -> String:
	if row.stage == "spoken":
		return line("hums")
	if row.stage != "chosen":
		return line(row.stage)
	var day: int = GameClock.get_day_index()
	if argues_today(row, day) and GameClock.elapsed_days < GameClock.elapsed_at_hour(day, 14):
		return line("flight")
	return line("quiet")

static func later(row: Dictionary, day: int) -> String:
	return line("post" if (day - int(row.wait_until)) % 14 == 7 else "ignored")

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not offered(farm) or BedsCase.is_night(farm.quiet_state):
		return no
	var row: Dictionary = farm.side_state[ID]
	# The one thing still editable after payment is today's choice.
	if QuestEngine.is_done(farm, ID) and not (stage == "chosen" and act == "choose" and row.wait_until == GameClock.get_day_index()):
		return no
	var area: String = QuietHouse.ID
	var cell: Vector2i = WinterGarden.CLOCK
	if stage == "" and act == "step" and arg == "talk":
		cell = QuietHouse.CELLS.philippa
	elif (act == "read" and arg == 7) or (act == "step" and arg in ["open", "play"]):
		area = WinterGarden.ID
		cell = WinterGarden.CELLS[{"open": "crank", 7: "noon", "play": "radio"}[arg]]
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, area):
		return no
	var pose: Array = walkers.area_poses(area).get(who, [])
	if pose.is_empty() or CoopWalkers.spot(pose).distance_to(WalkArea.get_area(area).cell_to_world(cell)) > WalkArea.REACH_M + 0.5:
		return no
	match act:
		"step":
			if arg == "play" and stage == "proved":
				return "" if philippa_in_garden(farm) else line("flight")
			if (arg == "talk" and stage == "") or (arg == "open" and stage == "timed"):
				return ""
		"read":
			if arg < 7 and stage == "asked":
				return ""
			if arg == 7 and stage == "timed":
				return line("snow")
			if arg == 7 and stage == "clear":
				return "" if noon_window() else line("sun")
		"answer":
			if stage in ["asked", "counted"]:
				if (row.found & ALL) != ALL:
					return line("missing") % missing(row).size()
				if _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < TOGETHER_MS:
					if row.by != who:
						return line("together")
					if row.value == arg:
						return hint(stage, arg) if row.found & HINT else line(stage)
				return ""
		"choose":
			if arg in picks(stage):
				return ""
	return no

func step(_farm: Node, row: Dictionary, job: String) -> Dictionary:
	row.stage = {"talk": "asked", "open": "clear", "play": "spoken"}[job]
	return {"row": row, "line": line(job)}

static func reading(i: int) -> String:
	if i == 7:
		return line("proof")
	return line("tag") % [line("owners/%d" % i), SP811.signed(WATCHES[i], 0) if WATCHES[i] else "0", line("sources/%d" % maxi(0, i - 4))]

func read(_farm: Node, row: Dictionary, i: int) -> Dictionary:
	if i == 7:
		row.stage = "proved"
	return {"row": row, "line": reading(i)}

static func hint(stage: String, value: float) -> String:
	if stage == "asked":
		return line("seven" if value == 7 else "two" if value == 2 else "pile")
	if value >= 66 and value <= 70:
		return line("average")
	if value >= 157 and value <= 161:
		return line("trial")
	if value >= 3.7 and value <= 4.2:
		return line("minutes")
	return line("behind" if value < 0 else "pair")

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	var counting: bool = row.stage == "asked"
	var right: bool = value == 3 if counting else value >= 225 and value <= 250
	var next: String = "counted" if counting else "timed"
	return {"right": right, "stage": next, "line": line(next if right else "wrong"), "hint": hint(row.stage, value),
		"found": row.found & ~HINT if right else row.found | HINT}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "chosen"
	return {"row": row, "line": line("kind" if pick == "card" else "right")}

static func missing(row: Dictionary) -> Dictionary:
	var choices: Dictionary = {}
	for i: int in WATCHES.size():
		if not (row.found & (1 << i)):
			choices[i] = line("owners/%d" % i)
	return choices

static func card(row: Dictionary, farm: Node = GameState) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines}
	match row.stage:
		"":
			lines.append(line("dust"))
			page.action = &"side_step"
			page.choices = {"talk": line("ask")}
		"asked", "counted":
			for i: int in WATCHES.size():
				if row.found & (1 << i):
					lines.append(reading(i))
			var left: Dictionary = missing(row)
			if not left.is_empty():
				lines.append(line("missing") % left.size())
				page.action = &"side_read"
				page.choices = left
			else:
				lines.append(line(row.stage))
				page.unit = line("clocks" if row.stage == "asked" else "seconds")
				if row.found & HINT:
					lines.append(hint(row.stage, row.value))
		"spoken", "chosen":
			if row.pick != "set":  # Once it is right it is not slow.
				lines.append(line("printed" if BedsCase.is_plain(farm.quiet_state) else "voice") + " " + line("hush"))
			if row.pick != "":
				lines.append(line("kind" if row.pick == "card" else "right"))
			if row.pick == "" or GameClock.get_day_index() == row.wait_until:
				page.choices = {"set": line("set"), "card": line("card")}
		_:
			lines.append(line(row.stage))
	return page
