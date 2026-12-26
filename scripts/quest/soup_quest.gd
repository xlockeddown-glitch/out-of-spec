class_name SoupQuest
extends SideRules

const ID: String = "soup_for_a_spider"
const SPOT: String = "thimble_kitchen"
const SYRUP_J: float = 21.0
const THERMO_J: float = 4.2
const HOOK: float = 20.0
const WANTED: float = 30.0
const LIMIT: float = 1.0
const HEAT_MARGIN: float = 0.3
const MISS: int = 1 << 1  # A paid zero needs a hint too.
static var _last_farm: int = 0
static var _last_ms: int = 0

func stages() -> Array[String]:
	return ["asked", "refused", "read", "known", "set", "served"]

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func stage_now() -> String:
	return GameState.side_state[ID].stage

# Only the left thimble gives up the heat the thermometer took.
static func untouched(dial: float) -> float:
	return dial + (dial - HOOK) * THERMO_J / SYRUP_J

static func reading(soup: float, start: float = HOOK) -> float:
	return (soup * SYRUP_J + start * THERMO_J) / (SYRUP_J + THERMO_J)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID) or (act == "answer" and arg < 0.0):
		return no
	var talk: bool = act == "step" and arg == "talk"
	var room: String = MaybeShed.ID if talk else MaybeYard.ID
	if not farm._walkers().is_in_area(who, room):
		return no
	var pose: Array = farm._walkers().in_area[who].pose
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(MaybeRoom.CELLS.tibby if talk else MaybeYard.CELLS[SPOT])
	if Vector2(pose[0], pose[2]).distance_to(Vector2(at.x, at.z)) > WalkArea.REACH_M + 0.5:
		return no
	# A friend's answer can arrive after the first one has already set the dial.
	if act == "answer" and _last_farm == farm.get_instance_id() and farm.side_state[ID].by != who \
			and Time.get_ticks_msec() - _last_ms < YardQuests.TOGETHER_MS:
		return YardQuests.line("together")
	if QuestEngine.is_done(farm, ID):
		return no
	match stage:
		"": return "" if talk else no
		"asked", "set": return "" if act == "step" and arg == "serve" else no
		"refused": return "" if act == "read" and arg == 0 else no
		"read", "known": return "" if act == "answer" else no
	return no

func step(_farm: Node, row: Dictionary, what: String) -> Dictionary:
	row.stage = "asked" if what == "talk" else "refused" if row.stage == "asked" else "served"
	return {"row": row, "line": line(row.stage)}

func read(_farm: Node, row: Dictionary, _thing: int) -> Dictionary:
	row.stage = "read"
	return {"row": row, "line": line("hook") % (line("plate") % HOOK)}

static func hint(stage: String, value: float) -> String:
	if stage == "known":
		var soup: float = untouched(value)
		var key: String = "hot" if absf(value - WANTED) <= HEAT_MARGIN else "low" if soup < WANTED else "high"
		# A miss mustn't round back inside the guest's limit.
		var shown: String = "%.1f" % soup
		if absf(shown.to_float() - WANTED) <= LIMIT:
			shown = str(soup)
		return line(key).format({"true": shown})
	if absf(value - WANTED) <= HEAT_MARGIN:
		return line("left")
	if absf(value - (2.0 * WANTED - untouched(WANTED))) <= HEAT_MARGIN:
		return line("cooler")
	if absf(value - WANTED * (1.0 + THERMO_J / SYRUP_J)) <= HEAT_MARGIN:
		return line("zero")
	return line("general")

static func right(stage: String, value: float) -> String:
	if stage == "known":
		return line(stage).format({"true": "%.1f" % untouched(WANTED)})
	return line("set").format({"dial": str(value), "true": "%.1f" % untouched(value)})

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	var heat: bool = row.stage == "read"
	var fits: bool = value >= untouched(WANTED) - HEAT_MARGIN and value <= untouched(WANTED) + HEAT_MARGIN \
		if heat else value >= reading(WANTED - LIMIT) and value <= reading(WANTED + LIMIT)
	if not fits:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": MISS}
	var next: String = "known" if heat else "set"
	return {"right": true, "stage": next, "line": right(next, value), "found": row.found & ~MISS}

static func card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	# The card clears drafts on load and keeps focus on Read again between actions.
	var page: Dictionary = {"title": line("title"), "lines": lines, "pictures": [], "again": line("again")}
	match row.stage:
		"asked", "set":
			lines.append(line("table") if row.stage == "asked" else right("set", row.value))
			page.action = &"side_step"
			page.choices = {"serve": line("serve")}
		"refused":
			lines.append(line("refused"))
			page.action = &"side_read"
			page.choices = {0: line("spots/refused")}
		"read", "known":
			if row.stage == "known":
				lines.assign([right("known", row.value), line("told")])
			lines.append_array([line("syrup") % SYRUP_J, line("thermo") % THERMO_J,
				line("hook") % (line("plate") % HOOK), line("guest") % [WANTED, LIMIT]])
			lines.append(line("heat" if row.stage == "read" else "dial"))
			lines.append(hint(row.stage, row.value) if row.found & MISS else line("cost"))
			page.unit = line("unit")
		"served":
			lines.assign([line("served"), line("better").format({"second": "%.1f" % reading(WANTED, reading(WANTED))}), line("after")])
	return page

static func talk(scene: WalkAreaScene, who: String) -> void:
	if not GameState.quest_state.has(ID) or not QuestEngine.is_done(GameState, TrayQuest.ID) or stage_now() == "served":
		await TrayQuest.talk(scene, who)
	elif stage_now() != "":
		# Give each reminder once per visit, then let Tibby chat.
		var reminder: String = "told" if stage_now() in ["known", "set"] else "asked"
		if scene.get_meta(&"soup_line", "") == reminder:
			await TrayQuest.talk(scene, who)
		else:
			scene.set_meta(&"soup_line", reminder)
			scene._toast(line(reminder))
	elif not scene.has_meta(&"yard_asking"):
		scene.set_meta(&"yard_asking", true)
		var reply: Variant = await FarmCommands.request(&"side_step", [ID, "talk"])
		if is_instance_valid(scene) and scene.is_inside_tree():
			scene.remove_meta(&"yard_asking")
			if reply is Dictionary and reply.get("ok", false):
				scene.set_meta(&"soup_line", "asked")
			scene._toast(WellUI.said_by(reply))

# Keep both thimbles in view while serving. The sums need the full-height card.
class TableCard extends SideCardUI:
	func _refresh() -> void:
		super._refresh()
		_fit()

	func _fit() -> void:
		super._fit()
		var center := _shell.panel.get_parent() as CenterContainer
		var short: bool = SoupQuest.stage_now() in ["asked", "refused", "set", "served"]
		center.anchor_bottom = 0.42 if short else 1.0
		if short:
			_scroll.custom_minimum_size.y = minf(170.0, _scroll.custom_minimum_size.y)

static func use_spot(scene: WalkAreaScene, spot: String) -> void:
	if stage_now() == "":
		scene._toast(MaybeYard.LINES[spot])
	elif not QuestsUI.other_panel_open(scene.get_tree()):
		var page := TableCard.new()
		page.quest = ID
		page.describe = card
		scene.add_child(page)

static func freshen(scene: WalkAreaScene) -> void:
	var words: String = MaybeYard.NAMES[SPOT] if stage_now() == "" else line("spots/" + stage_now())
	scene._interactions["maybe_yard:" + SPOT][1].hint = "[%s] %s" % [Controls.prompt(&"interact"), words]
	scene._hint_dirty = true
