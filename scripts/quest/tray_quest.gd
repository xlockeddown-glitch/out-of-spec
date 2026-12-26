class_name TrayQuest
extends SideRules

const ID: String = "the_tray_that_stood_still"
const STAGES: Array[String] = ["asked", "thrown", "still", "doubled", "named", "braked"]
const SPOKES: int = 6
const LAMP_FIRST: int = 24
const LAMP_SECOND: int = 16
const MOTOR_MAX: int = 12
const TURNS: int = 8
const PER_MINUTE: int = TURNS * 60
const MISS: int = 1 << 2  # A paid zero is different from an empty box.
const TRAY: String = "tea_tray"
const LAMP: String = "yard_lamp"
static var _last_farm: int = 0
static var _last_ms: int = 0

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func stage_now() -> String:
	return GameState.side_state[ID].stage

func stages() -> Array[String]:
	return STAGES

# Only the fraction of a spoke interval is visible in the next photograph.
static func offset(turns: float, blinks: int) -> float:
	var steps: float = turns * SPOKES / blinks
	return (steps - roundf(steps)) / SPOKES

static func still(turns: float, blinks: int) -> bool:
	return is_zero_approx(offset(turns, blinks))

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID):
		return no
	# The brake answer ends the quest, so a friend's reply sent in the same moment is met here.
	var together: bool = act == "answer" and _last_farm == farm.get_instance_id() and farm.side_state[ID].by != who and Time.get_ticks_msec() - _last_ms < YardQuests.TOGETHER_MS
	if QuestEngine.is_done(farm, ID):
		return YardQuests.line("together") if together else no
	var room: String = MaybeYard.ID
	var cell: Vector2i = MaybeYard.CELLS[TRAY]
	if stage == "" and act == "step" and arg == "talk":
		room = MaybeShed.ID
		cell = MaybeRoom.CELLS.tibby
	elif act == "read" and ((stage == "thrown" and arg == 0) or (stage == "still" and arg == 1)):
		cell = MaybeYard.CELLS[LAMP]
	elif act == "answer" and stage in ["doubled", "named"]:
		if arg < 0.0:
			return no
	elif stage != "asked" or act != "step" or arg != "open":
		return no
	if not farm._walkers().is_in_area(who, room):
		return no
	var pose: Array = farm._walkers().in_area[who].pose
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	if Vector2(pose[0], pose[2]).distance_to(Vector2(at.x, at.z)) > WalkArea.REACH_M + 0.5:
		return no
	if act == "answer":
		if together:
			return YardQuests.line("together")
		if is_equal_approx(arg, PER_MINUTE if stage == "doubled" else TURNS):
			return line("minute" if stage == "doubled" else "second")
	return ""

func step(_farm: Node, row: Dictionary, what: String) -> Dictionary:
	row.stage = "asked" if what == "talk" else "thrown"
	return {"row": row, "line": line(row.stage)}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	row.stage = "still" if thing == 0 else "doubled"
	return {"row": row, "line": line(row.stage) % (LAMP_FIRST if thing == 0 else LAMP_SECOND)}

static func hint(stage: String, value: float) -> String:
	if stage == "named":
		return line("low" if value < PER_MINUTE else "high")
	if value == 0.0:
		return line("zero")
	if value > MOTOR_MAX:
		return line("limit") % MOTOR_MAX
	# Exact on purpose: 0.0001 or 8.0001 creeps, it does not stand still.
	var text: String = line("jump") % [LAMP_FIRST, LAMP_SECOND] if offset(value, LAMP_FIRST) == 0.0 else line("creep") % LAMP_FIRST
	return text.format({"n": str(int(value)) if value == floorf(value) else str(value)})

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	var brake: bool = row.stage == "named"
	var fits: bool = value > 0.0 and value <= MOTOR_MAX and still(value, LAMP_FIRST) and still(value, LAMP_SECOND)
	var right: bool = is_equal_approx(value, PER_MINUTE) if brake else fits and is_equal_approx(value, TURNS)
	if right:
		var next: String = "braked" if brake else "named"
		return {"right": true, "stage": next, "line": line(next), "found": row.found & ~MISS}
	return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": MISS}

static func card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines, "pictures": [], "again": line("again")}
	if row.stage == "braked":
		lines.assign([line("braked"), line("after")])
		return page
	if row.stage not in ["doubled", "named"]:
		return page
	var missed: bool = (row.found & MISS) != 0
	if row.stage == "doubled":
		lines.assign([line("spokes") + " " + line("plate") % MOTOR_MAX, line("ask")])
		page.unit = line("per_second")
		for lamp: int in [LAMP_FIRST, LAMP_SECOND]:
			page.pictures.append({"caption": line("caption") % lamp, "turn": offset(TURNS, lamp)})
		if missed:
			page.pictures.append({"caption": line("guess") % LAMP_SECOND, "turn": 0.0, "next": offset(row.value, LAMP_SECOND)})
	else:
		lines.assign([line("named"), line("told"), line("brake")])
		page.unit = line("per_minute")
	lines.append(hint(row.stage, row.value) if missed else line("cost"))
	return page

static func talk(scene: WalkAreaScene, who: String) -> void:
	if not QuestEngine.is_done(GameState, YardQuests.ID) or not GameState.quest_state.has(ID) or stage_now() == "braked":
		await YardQuests.talk(scene, who)
	elif stage_now() == "":
		await send(scene, &"side_step", "talk")
	else:
		match stage_now():
			"asked": scene._toast(line("asked"))
			"named": scene._toast(line("told"))
			_: scene._toast(line("thrown"))

static func send(scene: WalkAreaScene, action: StringName, arg: Variant) -> void:
	if scene.has_meta(&"yard_asking"):
		return
	scene.set_meta(&"yard_asking", true)
	var reply: Variant = await FarmCommands.request(action, [ID, arg])
	if is_instance_valid(scene) and scene.is_inside_tree():
		scene.remove_meta(&"yard_asking")
		scene._toast(WellUI.said_by(reply))

static func active(spot: String) -> bool:
	return stage_now() in (["thrown", "still"] if spot == LAMP else ["asked", "doubled", "named"])

static func use_spot(scene: WalkAreaScene, spot: String) -> void:
	if not active(spot):
		scene._toast(MaybeYard.LINES[spot])
	elif spot == LAMP:
		await send(scene, &"side_read", int(stage_now() == "still"))
	elif stage_now() == "asked":
		await send(scene, &"side_step", "open")
	else:
		SideCardUI.open_for(scene, ID, card)

static func freshen(scene: WalkAreaScene) -> void:
	for spot: String in [TRAY, LAMP]:
		var words: String = line("spots/" + stage_now()) if active(spot) else MaybeYard.NAMES[spot]
		if spot == LAMP and stage_now() == "still":
			words = words % LAMP_SECOND
		scene._interactions["maybe_yard:" + spot][1].hint = "[%s] %s" % [Controls.prompt(&"interact"), words]
	scene._hint_dirty = true
