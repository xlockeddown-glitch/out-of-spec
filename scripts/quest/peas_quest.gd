class_name PeasQuest
extends SideRules

const ID: String = "geralds_thirty"
const PEAS: int = 40
const TESTED: int = 10
const SPROUTED: int = 8
const NEED: int = 20
const LEFT: int = PEAS - TESTED
const COOKED: int = 8
const SOME: int = LEFT - COOKED
const UP_OF_THIRTY: int = 26
const UP_OF_SOME: int = 18
const RATE: float = float(SPROUTED) / TESTED
const EXPECTED: int = roundi(RATE * LEFT)
const HINT: int = 1 << 7
const CLOTH := Vector2(-80.1, -1.35)
const DAYS: int = 3
static var _last_farm: int = 0
static var _last_ms: int = -HillQuests.TOGETHER_MS
static var _last_act: String = ""

static func give() -> int:
	var variance: float = RATE * (1.0 - RATE)
	var sample: float = LEFT * sqrt(variance / TESTED)
	var tin: float = sqrt(LEFT * variance)
	return roundi(2.0 * sqrt(sample * sample + tin * tin))

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	return words.format({"tested": SP811.integer(TESTED), "up": SP811.integer(SPROUTED),
		"left": SP811.integer(LEFT), "expected": SP811.integer(EXPECTED), "need": SP811.integer(NEED),
		"low": SP811.integer(EXPECTED - give()), "some": SP811.integer(SOME), "cooked": SP811.integer(COOKED),
		"up_all": SP811.integer(UP_OF_THIRTY), "up_some": SP811.integer(UP_OF_SOME)})

func stages() -> Array[String]:
	return ["heard", "soaking", "sprouted", "counted", "sure", "sown"]

func picks(stage: String) -> Array[String]:
	if stage in ["sure", "sown"]:
		return ["all", "some"]
	return []

static func age(row: Dictionary) -> int:
	return clampi(GameClock.get_day_index() - int(row.wait_until), 0, DAYS) if row.stage == "sown" else -1

static func at_cloth(farm: Node, who: String) -> bool:
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	var walkers: Node = farm._walkers()
	return foot.is_finite() and farm.place_of(who) == ZonePresence.FARM and not walkers.is_in_area(who) \
		and not walkers.is_riding(who) and foot.distance_to(CLOTH) <= HillQuests.TALK_M

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	var row: Dictionary = farm.side_state[ID]
	# The next reading is a different job, even if a friend does it straight away.
	var job: String = "read%d" % arg if act == "read" else act
	if job == _last_act and _last_farm == farm.get_instance_id() and row.by != who \
			and Time.get_ticks_msec() - _last_ms < HillQuests.TOGETHER_MS:
		return line("together")
	if not farm.quest_state.has(ID) or not QuestEngine.is_done(farm, HillQuests.ID):
		return no
	if act == "choose" and arg in picks(stage):
		var walkers: Node = farm._walkers()
		if not walkers.is_in_area(who, AiringCupboard.ID):
			return no
		var pose: Array = walkers.area_poses(AiringCupboard.ID).get(who, [])
		var at: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.CELLS.pea_wall)
		return "" if not pose.is_empty() and CoopWalkers.spot(pose).distance_to(at) <= WalkArea.REACH_M + HillQuests.LAG_M else no
	if QuestEngine.is_done(farm, ID):
		return no
	if act == "step" and stage == "" and arg == "talk":
		return "" if HillQuests.is_at(farm, who, "posy") else no
	if not at_cloth(farm, who):
		return no
	if act == "read":
		if stage == "heard" and arg == 0:
			return ""
		if stage == "soaking" and arg == 1:
			return "" if GameClock.get_day_index() >= row.wait_until else line("early")
	if act == "answer" and arg >= 0:
		if stage == "sprouted" or (stage == "counted" and arg in [1.0, 2.0, 3.0]):
			return ""
	return no

func step(farm: Node, row: Dictionary, _job: String) -> Dictionary:
	_remember(farm, "step")
	row.stage = "heard"
	return {"row": row, "line": line(row.stage)}

func read(farm: Node, row: Dictionary, thing: int) -> Dictionary:
	_remember(farm, "read%d" % thing)
	row.stage = "soaking" if thing == 0 else "sprouted"
	if thing == 0:
		row.wait_until = float(GameClock.get_day_index() + 1)
	return {"row": row, "line": line(row.stage)}

static func hint(stage: String, value: float) -> String:
	if stage == "counted":
		return line("lucky" if value == 1 else "only")
	if value == SPROUTED or value == RATE * 100:
		return line("cloth")
	if value == LEFT:
		return line("every")
	return line("both" if value == RATE * PEAS else "part")

static func _remember(farm: Node, act: String) -> void:
	_last_farm = farm.get_instance_id()
	_last_act = act
	_last_ms = Time.get_ticks_msec()

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_remember(farm, "answer")
	var counting: bool = row.stage == "sprouted"
	var right: bool = absf(value - EXPECTED) <= 1.0 if counting else value == 2
	var next: String = "counted" if counting else "sure"
	return {"right": right, "stage": next, "line": line(next) if right else "", "hint": hint(row.stage, value),
		"found": row.found & ~HINT if right else row.found | HINT}

func choose(farm: Node, row: Dictionary, pick: String) -> Dictionary:
	_remember(farm, "choose")
	row.stage = "sown"
	return {"row": row, "line": line("sown_" + pick)}

static func card(row: Dictionary, trough: bool = false) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines, "again": line("again")}
	if trough:
		if row.stage == "sure":
			lines.assign([AiringCupboard.line("pea_wall"), line("sure")])
		elif row.stage == "sown":
			lines.append(line("growing" if age(row) in [1, 2] else ("grown_" if age(row) == DAYS else "sown_") + row.pick))
		if row.stage == "sure" or age(row) == 0:
			page.choices = {"all": line("all") + "\n" + line("whole"), "some": line("some") + "\n" + line("gap")}
		return page
	match row.stage:
		"heard", "soaking":
			var put: bool = row.stage == "heard"
			lines.append(line(row.stage))
			page.action = &"side_read"
			page.choices = {0: line("put")} if put else {1: line("tray")}
		"sprouted", "counted":
			if row.stage == "sprouted":
				lines.assign([line("sprouted"), line("question")])
				page.unit = line("peas")
			else:
				lines.assign([line("counted"), line("promise")])
				page.action = &"side_answer"
				page.choices = {1.0: line("yes"), 2.0: line("likely"), 3.0: line("no")}
			if row.found & HINT:
				lines.append(hint(row.stage, row.value))
		"sure":
			lines.assign([line("sure"), line("tin")])
		"sown":
			lines.append(line("sown_" + row.pick))
	return page

static func open_card(parent: Node, trough: bool = false) -> void:
	if QuestsUI.other_panel_open(parent.get_tree()):
		return
	var page := PeaCard.new()
	page.quest = ID
	page.describe = card.bind(trough)
	parent.add_child(page)

class PeaCard extends SideCardUI:
	var day: int

	func _ready() -> void:
		super()
		GameState.farm_loaded.connect(_loaded)
		_pictures = PeaPictures.new()
		_pictures.views = [TESTED, LEFT]
		_lines.get_parent().add_child(_pictures)
		_lines.get_parent().move_child(_pictures, _actions.get_index())
		_refresh()

	func _process(_delta: float) -> void:
		if day != GameClock.get_day_index():
			_refresh()

	func _refresh() -> void:
		super()
		day = GameClock.get_day_index()
		if _pictures:
			_pictures.visible = GameState.side_state[quest].stage in ["soaking", "sprouted", "counted", "sure"]
			_pictures.queue_redraw()

class PeaPictures extends SideCardUI.Pictures:
	func _reduce(_on: bool) -> void:
		queue_redraw()

	func _draw() -> void:
		var step: float = minf(size.x / 19, 29.0)
		var up: bool = GameState.side_state[ID].stage != "soaking"
		for count: int in views:
			var tray: bool = count == TESTED
			var cols: int = 5 if tray else 10
			var center := Vector2(size.x * (0.25 if tray else 0.68), 54)
			var box := Vector2(cols + 0.6, 2.6 if tray else 3.6) * step
			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(16)
			style.set_border_width_all(4)
			style.border_color = ScopeTheme.TEAL if tray else ScopeTheme.AMBER
			style.bg_color = Color("#b9ebe3") if tray else ScopeTheme.ENAMEL_TOP
			draw_style_box(style, Rect2(center - box / 2, box))
			for i: int in count:
				var at := center + Vector2(i % cols - (cols - 1) * 0.5, i / cols - (0.5 if tray else 1.0)) * step
				if tray and up and i < SPROUTED:
					draw_arc(at + Vector2(0.23, -0.18) * step, step * 0.26, 0, PI, 12, Color.WHITE, 4, true)
					draw_circle(at + Vector2(0.45, -0.24) * step, step * 0.12, Color("#339563"), true, -1, true)
				draw_circle(at, step * 0.34, Color("#45832f"), true, -1, true)
				draw_circle(at - Vector2.ONE * step * 0.045, step * 0.27, Color("#98ce4e"), true, -1, true)
				draw_circle(at - Vector2.ONE * step * 0.112, step * 0.088, Color("#e9f69c"), true, -1, true)
