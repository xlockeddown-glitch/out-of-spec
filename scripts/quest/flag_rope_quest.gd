class_name FlagRopeQuest
extends SideRules

const ID: String = "a_hands_width"
const PICKS: Array[String] = ["knot", "pompom", "pocket"]
const Rope := preload("res://scripts/world/flag_rope.gd")
const BOTH: int = 3
const PULL: int = 2  # The reading that pulls the rope tight. Until then the ruler has nothing to measure.
const PULLED: int = 1 << PULL
const WALKING: int = 1 << 3  # `by` lists who follows the rope back, hoods down.
const HINT: int = 1 << 7
# Negative button codes cannot be mistaken for a length if two players answer together.
const SHORT: float = -1.0
const LONG: float = -2.0
const COUNT: float = -3.0
const WALK: float = -4.0
## Who is pulling the hood down. The host sets it just before `judge`.
var _who: String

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

## Whether somebody follows the rope with the hood pulled low. Only that player sees no farther than the next flag.
static func hooded(farm: Node, who: String) -> bool:
	var row: Dictionary = farm.side_state[ID]
	return row.stage == "worked" and row.found & WALKING and who in row.by.split(",", false)

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not offered(farm) or not QuestEngine.is_done(farm, TuneQuest.ID):
		return no
	if stage == "":
		return "" if act == "step" and arg == "talk" and TuneQuest.at_chair(farm, who) else no
	var walk: bool = act == "answer" and arg == WALK
	if not at_hub_stop(farm, who, PolarDepth.ZONE, Rope.red_end() if walk else post()):
		return line("far" if walk else "go")
	var row: Dictionary = farm.side_state[ID]
	match stage:
		"asked":
			return "" if act == "step" and arg == "open" else no
		"hung":
			if act == "read" and arg in [0, 1, PULL]:
				return "" if arg != 0 or row.found & PULLED else no
			if act != "answer" or arg not in [SHORT, LONG, COUNT] or row.found & BOTH != BOTH:
				return no
		"why":
			if act != "answer":
				return no
			if arg < 0:
				return line("negative")
		"worked":
			if walk:
				_who = who
				return "" if not hooded(farm, who) else no
			return "" if act == "choose" and arg in PICKS and _walked(farm, row, who) else no
		_:
			return no
	return hint(arg) if row.found & HINT and row.value == arg else ""

## Anyone who walked picks the finish. If they've all left the game, anyone can.
static func _walked(farm: Node, row: Dictionary, who: String) -> bool:
	if not row.found & WALKING:
		return false
	var walkers: PackedStringArray = row.by.split(",", false)
	var present: Array[String] = farm.players_present()
	return who in walkers or not present.any(func(id: String) -> bool: return id in walkers)

## The walkers who are still here, and the new one. A single id from an older book is already a list of one.
func _hood_by(farm: Node, row: Dictionary) -> String:
	var hoods := PackedStringArray()
	if row.found & WALKING:
		var present: Array[String] = farm.players_present()
		for walker: String in row.by.split(",", false):
			if walker in present:
				hoods.append(walker)
	hoods.append(_who)
	return ",".join(hoods)

func step(_farm: Node, row: Dictionary, action: String) -> Dictionary:
	row.stage = "asked" if action == "talk" else "hung"
	return {"row": row, "line": line("warm" if action == "talk" else "snow")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": line(["slack", "cold", "tight"][thing])}

func costs(value: float) -> bool:
	return value != WALK

static func hint(value: float) -> String:
	if value < 0:
		return line("long_hint" if value == LONG else "count_hint")
	return line("low" if value < shortage() else "high")

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	if value == WALK:
		return {"right": true, "stage": "worked", "found": BOTH | WALKING, "by": _hood_by(farm, row), "line": line("walking")}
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

static func card(row: Dictionary, home: bool = false, far: bool = false) -> Dictionary:
	var me: String = GameState.local_player_id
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
			page.action = &"side_read"
			if row.found & (1 | PULLED) == 0:
				page.lines = [line("snow"), line("wool")]
				page.bench = {"id": "pull", "kind": "hold", "art": HandPictures.rope, "key": line("pull"), "off_key": line("pull_off"),
					"read": PULL, "from": 78.0, "to": 92.0, "top": 100.0, "rate": 0.4, "low": line("loose"), "high": line("leans")}
			else:
				page.lines = [line("label")]
				if not row.found & 1:
					var alone: bool = GameState.players_present().size() < 2
					page.lines = [line("hitched" if alone else "holding" if row.by == me else "held")]
					page.choices[0] = line("ruler_self" if row.by == me and not alone else "ruler")
				else:
					page.lines.append(line("slack"))
				if row.found & 2:
					page.lines.append(line("cold"))
				elif row.found & 1:
					page.choices[1] = line("probe")
			if row.found & BOTH == BOTH:
				page.lines.append(line("why"))
				page.action = &"side_answer"
				page.choices = {COUNT: line("wrong"), LONG: line("long"), SHORT: line("short")}
		"why":
			page.lines = [line("reason"), line("example"), line("work")]
			page.unit = "mm"
		"worked":
			if far:
				page.lines = [line("walking" if hooded(GameState, me) else "hood_ask")]
				if not hooded(GameState, me):
					page.action = &"side_answer"
					page.choices = {WALK: line("hood")}
			elif _walked(GameState, row, me):
				page.lines = [line("arrived"), line("fix")]
				for pick: String in PICKS:
					page.choices[pick] = line(pick)
			else:
				page.lines = [line("friend_walks"), line("your_turn")] if row.found & WALKING else [line("result"), line("walk_ask")]
		"tied":
			page.lines = [line("tied_" + row.pick), line("close")]
	page.cost = page.has("unit") or page.get("action") == &"side_answer" and not far
	if row.found & HINT:
		page.lines.push_front(hint(row.value))
	return page
