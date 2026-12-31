class_name WhichWinterQuest
extends SideRules

const ID := "which_winter"
const STAGES: Array[String] = ["asked", "counted", "checked", "why", "dated", "opened"]
const PICKS: Array[String] = ["read", "sealed", "weekly"]
const EXTRA := -1.0
const DATE := -2.0
const FLIP := -3.0
const HINT := 1

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["dated", "opened"] else []

static func core() -> Dictionary:
	return DataManager.get_value(&"side_quests", "winter_core")

static func storm() -> int:
	return core().lines.find("storm") + 1

static func age() -> int:
	return core().lines.size() - (storm() - int(core().storm_age))

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	return words.format({"age": SP811.integer(age()), "bag": SP811.integer(core().lines.size()),
		"storm": SP811.integer(storm()), "log": SP811.integer(core().storm_age)})

## Just inside the back wall of the rack alcove, opposite the last flag.
static func stop(seed_value: int) -> Vector3:
	var cell: Vector2i = PolarDepth.plan_for(seed_value).centre
	return TunnelRock.at_in(PolarDepth.hub_grid_for(seed_value), cell) + Vector3(-0.32, 0, -3.8)

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, WatchesQuest.ID) \
		and PolarDepth.ZONE in farm.zones_unlocked

static func can_ask(farm: Node) -> bool:
	return offered(farm) and farm.side_state[ID].stage == "" and not BedsCase.is_night(farm.quiet_state) \
		and not WatchesQuest.philippa_in_garden(farm)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not offered(farm):
		return no
	if stage == "":
		if act != "step" or arg != "talk" or not can_ask(farm) or farm.is_camping(who) or farm._in_transit.has(who):
			return no
		var pose: Array = farm._walkers().area_poses(QuietHouse.ID).get(who, [])
		var chair := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
		return "" if not pose.is_empty() and CoopWalkers.spot(pose).distance_to(chair) <= WalkArea.REACH_M + 0.5 else no
	if not at_hub_stop(farm, who, PolarDepth.ZONE, stop(farm.world_seed)):
		return line("near")
	if stage == "dated":
		return "" if act == "choose" and arg in PICKS else no
	if act != "answer" or arg not in answers(stage):
		return no
	var row: Dictionary = farm.side_state[ID]
	return hint(stage, arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, _job: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("go")}

## Adjacent questions share no answer codes, even if two players press together.
static func answers(stage: String) -> Array:
	match stage:
		"asked": return core().counts
		"counted": return core().storms
		"checked": return [DATE, EXTRA, FLIP]
		"why": return core().ages
	return []

static func hint(stage: String, value: float) -> String:
	match stage:
		"asked": return line("miss" if value < core().lines.size() else "rim")
		"counted": return line("date" if value == core().storm_age else "first")
		"checked": return line("logs" if value == DATE else "top")
	return line("all" if value > age() else "twice")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var i := STAGES.find(row.stage)
	if value != [core().lines.size(), storm(), EXTRA, age()][i]:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": STAGES[i + 1], "found": 0, "line": line(["log", "gap", "thaw", "truth"][i])}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "opened"
	return {"row": row, "line": line("end_" + pick)}

static func _chat(page: Node) -> void:
	page.tree_exited.connect(_talk.bind(page.get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	page.queue_free()

# `room` stays untyped: a room freed with its page cannot be passed to a Node.
static func _talk(room: Variant) -> void:
	if is_instance_valid(room):
		QuietUI.open_for(room, "philippa")

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page := {"title": line("title"), "again": line("again"), "lines": [], "choices": {}, "core": not home}
	if home:
		page.lines = [line("go")]
		if row.stage == "":
			page.lines = [line("intro"), line("crew"), line("care")]
			page.action = &"side_step"
			page.choices = {"talk": line("ask")}
		page.extra = {line("chat"): _chat}
		return page
	match row.stage:
		"asked": page.lines = [line("ice"), line("count")]
		"counted": page.lines = [line("log"), line("check")]
		"checked": page.lines = [line("gap")]
		"why": page.lines = [line("thaw"), line("when")]
		"dated":
			page.lines = [line("truth"), line("letter"), line("reply")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
			return page
		"opened":
			page.lines = [line("end_" + row.pick), line("kept")]
			# Only the player who read the letter aloud knows what it says.
			if row.pick == "read":
				page.lines.push_front(line("note"))
			return page
	page.cost = true
	page.action = &"side_answer"
	for value: float in answers(row.stage):
		page.choices[value] = line({DATE: "late", EXTRA: "extra", FLIP: "flip"}[value]) if value < 0 else SP811.integer(int(value))
	if row.found & HINT:
		page.explanation = hint(row.stage, row.value)
		page.lines.append(page.explanation)
	return page
