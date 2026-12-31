class_name FlagRopeQuest
extends SideRules

const ID: String = "a_hands_width"
const PICKS: Array[String] = ["knot", "pompom", "pocket"]
const BOTH: int = 3
const HINT: int = 1 << 7
# Negative button codes cannot be mistaken for a length if two players answer together.
const SHORT: float = -1.0
const LONG: float = -2.0
const COUNT: float = -3.0

func stages() -> Array[String]:
	return ["asked", "hung", "why", "worked", "tied"]

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["worked", "tied"] else []

static func tape() -> Dictionary:
	return DataManager.get_value(&"side_quests", "steel_tape")

static func loss_mm(degrees: float) -> float:
	var t := tape()
	# Compute in micrometers so both inclusive tolerance limits survive rounding.
	return roundf(degrees * t.mm_per_degree * t.reading_m * 1000 / t.reference_m) / 1000

static func shortage() -> float:
	return loss_mm(tape().true_c - tape().cold_c)

static func span() -> float:
	return tape().reading_m - shortage() / 1000.0

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var t := tape()
	return words.format({"warm": SP811.integer(t.true_c), "cold": SP811.integer(t.cold_c),
		"ref": SP811.integer(t.reference_m), "length": SP811.integer(t.reading_m),
		"rate": SP811.number(t.mm_per_degree), "drop": SP811.integer(t.true_c - t.cold_c),
		"example": SP811.integer(t.example_degrees), "loss": SP811.number(loss_mm(t.example_degrees), 1),
		"mm": SP811.number(shortage(), 0), "slack": SP811.number(shortage() / 10, 1),
		"actual": SP811.number(span(), 3)})

static func post() -> Vector3:
	# On the corner where the way in leaves the landing, clear of the camp and the hut.
	return TunnelRock.at_in(PolarDepth.hub_grid(), Vector2i(12, 14)) + Vector3(1.1, 0, 1.8)

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not offered(farm) or not QuestEngine.is_done(farm, TuneQuest.ID):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and TuneQuest.at_chair(farm, who) else no
	if not at_hub_stop(farm, who, PolarDepth.ZONE, post()):
		return line("go")
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"asked":
			return "" if act == "step" and arg == "open" else no
		"hung":
			if act == "read" and arg in [0, 1]:
				return ""
			if act != "answer" or arg not in [SHORT, LONG, COUNT] or row.found & BOTH != BOTH:
				return no
		"why":
			if act != "answer":
				return no
			if arg < 0:
				return line("negative")
		"worked":
			return "" if act == "choose" and arg in PICKS else no
		_:
			return no
	return hint(arg) if row.found & HINT and row.value == arg else ""

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = "asked" if action == "talk" else "hung"
	return {"row": row, "line": line("warm" if action == "talk" else "snow")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": line("slack" if thing == 0 else "cold")}

static func hint(value: float) -> String:
	if value < 0:
		return line("long_hint" if value == LONG else "count_hint")
	return line("low" if value < shortage() else "high")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var why: bool = row.stage == "hung"
	var right: bool = value == SHORT if why else absf(value - shortage()) <= tape().tolerance_mm
	if not right:
		return {"right": false, "line": "", "hint": hint(value), "hint_bit": HINT}
	return {"right": true, "stage": "why" if why else "worked", "found": BOTH, "line": line("reason" if why else "result")}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "tied"
	return {"row": row, "line": line("tied_" + pick)}

static func _chat(page: Node) -> void:
	page.tree_exited.connect(Callable(page.get_parent(), &"_talk_to_nana"), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	page.queue_free()

static func card(row: Dictionary, home: bool = false) -> Dictionary:
	var page: Dictionary = {"title": line("title"), "again": line("again"), "lines": [], "choices": {}}
	if home:
		page.extra = {line("chat"): _chat}
	if home and row.stage != "":
		page.lines = [line("warm"), line("go")]
		return page
	match row.stage:
		"":
			page.lines = [line("intro"), line("flags"), line("count")]
			page.action = &"side_step"
			page.choices = {"talk": line("take")}
		"asked":
			page.lines = [line("post"), line("radio")]
			page.action = &"side_step"
			page.choices = {"open": line("hang")}
		"hung":
			page.lines = [line("snow"), line("wool")] if row.found == 0 else [line("label")]
			page.action = &"side_read"
			for i: int in 2:
				if row.found & (1 << i):
					page.lines.append(line("slack" if i == 0 else "cold"))
				else:
					page.choices[i] = line("ruler" if i == 0 else "probe")
			if page.choices.is_empty():
				page.lines.append(line("why"))
				page.action = &"side_answer"
				page.choices = {SHORT: line("short"), LONG: line("long"), COUNT: line("wrong")}
		"why":
			page.lines = [line("reason"), line("example"), line("work")]
			page.unit = "mm"
		"worked":
			page.lines = [line("result"), line("fix")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"tied":
			page.lines = [line("tied_" + row.pick), line("close")]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.lines.push_front(hint(row.value))
	return page
