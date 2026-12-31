class_name FrostlineClockQuest
extends SideRules
## The Clock at Frostline Base. Wendell stays in B Shift. The clock, the log,
## the sum and the choice are all at the hub, on the way in, with no hatch.

const ID: String = "the_frostline_clock"
const STAGES: Array[String] = ["asked", "read", "trip", "offset", "set", "ahead", "heard", "pair"]
const PICKS: Array[String] = ["ahead", "heard", "pair"]
const ENDINGS: Dictionary = {"ahead": "end_ahead", "heard": "end_heard", "pair": "end_pair"}
const BUTTONS: Dictionary = {"ahead": "pick_ahead", "heard": "pick_heard", "pair": "pick_pair"}
const CLOCK_BIT: int = 1
const LOG_BIT: int = 1 << 1
const HINT_TRIP: int = 1 << 4
const HINT_OFFSET: int = 1 << 5
const SLOW: float = 0.0
const FAST: float = 1.0
const RIGHT: float = 2.0
const ZONE: String = Shuttle.OUTER_MOONS

## Keep the focus outline clear of the button text.
class Page extends SideCardUI:
	var home: bool = false
	var older: Button

	func _ordinary() -> void:
		if Time.get_ticks_msec() < _hold_until:
			return
		var scene: Node = get_parent()
		queue_free()
		await tree_exited  # this page gives the controls back before the next takes them
		if is_instance_valid(scene):
			SticksUI.open_for(scene, "wendell")

	func _fit() -> void:
		super._fit()
		_size_targets()

	func _size_targets() -> void:
		var window := get_tree().root
		var units: Vector2 = window.get_visible_rect().size
		var scale: float = minf(window.size.x / units.x, window.size.y / units.y)
		var minimum: float = ceilf(48.0 / scale)
		# Keep the keypad on one row, including Clear, with room for the focus ring.
		var right := _phone_right()
		var view := get_viewport().get_visible_rect().size
		var room := view.x * right
		room -= PHONE_GAP + 16.0 if right < 1.0 else 32.0
		_shell.panel.custom_minimum_size.x = minf(room, maxf(1040.0, 15.0 * minimum + 120.0))
		var height := maxf(540.0, minimum * 5.5) if _stops.size() - int(older != null) > 3 else maxf(230.0, minimum * 3.0)
		_scroll.custom_minimum_size.y = minf(view.y - 330.0, height)
		var body_size := maxi(22, ceili(13.0 / scale))
		for label: Label in _lines.get_children():
			label.add_theme_font_size_override("font_size", body_size)
		_shell.note.add_theme_font_size_override("font_size", body_size)
		for stop: Control in _stops:
			stop.custom_minimum_size = Vector2(minimum, minimum)
			stop.add_theme_font_size_override("font_size", 50 if scale < 0.55 else 25)
			if stop.get_parent() is HFlowContainer:
				stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_instance_valid(_number):
			var unit := _number.get_parent().get_child(1) as Label
			unit.add_theme_font_size_override("font_size", body_size)
			_number.add_theme_font_size_override("font_size", body_size)

	func _refresh() -> void:
		super._refresh()
		if home:
			if older == null:
				older = _shell.key(FrostlineClockQuest.line("older"), _ordinary)
				_shell.footer.move_child(older, 1)
				_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
			if older not in _stops:
				_stops.append(older)
		_size_targets()
		var row: Dictionary = GameState.side_state[quest]
		if row.found & (HINT_TRIP | HINT_OFFSET) and _said.size() > 1:
			_lines.get_child(-1).add_theme_color_override("font_color", ScopeTheme.AMBER)
		var ring := ScopeTheme.focus_box()
		ring.shadow_size = 0
		for stop: Control in _stops:
			stop.add_theme_stylebox_override("focus", ring)


static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func tune(key: String) -> int:
	return int(DataManager.get_value(&"side_quests", "frostline/" + key))

static func one_way() -> int:
	return tune("one_way_min")

static func slip() -> int:
	return tune("slip_min")

static func sent_min() -> int:
	return tune("sent_h") * 60 + tune("sent_m")

static func round_trip() -> int:
	return one_way() * 2

static func received_min() -> int:
	return sent_min() + round_trip()

static func true_min() -> int:
	return received_min() + one_way()

static func nights() -> int:
	return Shuttle.haul_nights(ZONE)

static func clock_text(total: int) -> String:
	var day: int = posmod(total, 24 * 60)
	@warning_ignore("integer_division")
	return "%s:%s" % [SP811.integer(day / 60).pad_zeros(2), SP811.integer(day % 60).pad_zeros(2)]

static func facts() -> Dictionary:
	return {
		"n": SP811.integer(one_way()),
		"nights": SP811.integer(nights()),
		"sent": clock_text(sent_min()),
		"shown": clock_text(received_min()),
		"packed": clock_text(true_min()),
		"left": clock_text(received_min()),
	}

static func hint() -> String:
	return line("clock_hint")

static func kept_label(pick: String) -> String:
	if pick == "ahead":
		return line("card_ahead").format(facts())
	if pick == "heard":
		return line("sign_heard")
	if pick == "pair":
		return line("sign_pair")
	return ""


func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage == "set" or stage in PICKS else ([] as Array[String])

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not offered(farm):
		return no
	var row: Dictionary = farm.side_state[ID]
	if stage == "":
		if act != "step" or arg != "talk" or not _at_wendell(farm, who):
			return line("at_home") if act == "step" and arg == "talk" else no
		return ""
	if stage == "asked" and act == "step" and arg == "open":
		return "" if _at_clock(farm, who) else line("at_base")
	if stage == "read" and act == "read" and (arg == 0 or (arg == 1 and row.found & CLOCK_BIT)):
		if not _at_clock(farm, who):
			return line("at_base")
		return ""
	if stage == "trip" and act == "answer":
		if not _at_clock(farm, who):
			return line("at_base")
		if row.found & HINT_TRIP and row.value == arg:
			return _why_trip(arg)
		return ""
	if stage == "offset" and act == "answer" and arg in [SLOW, FAST, RIGHT]:
		if not _at_clock(farm, who):
			return line("at_base")
		if row.found & HINT_OFFSET and row.value == arg:
			return _why_offset(arg)
		return ""
	if stage == "set" and act == "choose" and arg in PICKS:
		return "" if _at_clock(farm, who) else line("at_base")
	return no


func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.stage = "asked" if row.stage == "" else "read"
	if row.stage == "read":
		row.found |= CLOCK_BIT  # opening the clock is reading it
	var said: String = "asked_line" if row.stage == "asked" else "clock_line"
	return {"row": row, "line": line(said).format(facts())}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if (row.found & (CLOCK_BIT | LOG_BIT)) == (CLOCK_BIT | LOG_BIT):
		row.stage = "trip"
	var said: String = "clock_line" if thing == 0 else "log_line"
	return {"row": row, "line": line(said).format(facts())}

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	if row.stage == "trip":
		if absf(value - float(one_way())) <= float(slip()):
			return {"right": true, "stage": "offset", "found": row.found & ~HINT_TRIP,
				"line": line("one_way").format(facts())}
		return {"right": false, "line": "", "hint": _why_trip(value), "hint_bit": HINT_TRIP}
	if row.stage == "offset" and value == SLOW:
		return {"right": true, "stage": "set", "found": row.found & ~HINT_OFFSET,
			"line": line("slow_yes").format(facts())}
	if row.stage == "offset":
		return {"right": false, "line": "", "hint": _why_offset(value), "hint_bit": HINT_OFFSET}
	return {}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = pick
	return {"row": row, "line": line(ENDINGS[pick]).format(facts())}


static func _why_trip(value: float) -> String:
	if is_equal_approx(value, float(round_trip())):
		return line("why_round")
	if value == 0.0:
		return line("why_zero")
	return line("why_gap")

static func _why_offset(value: float) -> String:
	return line("why_fast" if value == FAST else "why_right").format(facts())

static func _at_wendell(farm: Node, who: String) -> bool:
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, BShift.ID) or BirthdayQuest.is_below(farm, "wendell"):
		return false
	var poses: Dictionary = walkers.area_poses(BShift.ID)
	if not poses.has(who):
		return false
	var at: Vector3 = walkers.spot(poses[who])
	var distance: float = at.distance_to(WalkArea.get_area(BShift.ID).cell_to_world(BShift.CELLS.wendell))
	return is_finite(distance) and distance <= WalkArea.REACH_M + 0.5

static func _at_clock(farm: Node, who: String) -> bool:
	return FarStop.at(farm, who, ZONE, FrostlineClock.AT, 0, PhobosHub.REACH_M + 0.5)


static func card(row: Dictionary, at_base: bool = false) -> Dictionary:
	var lines: Array[String] = []
	var choices: Dictionary = {}
	var page: Dictionary = {"title": line("title"), "lines": lines, "again": line("again"),
		"choices": choices, "extra": {}}
	if not at_base and RulerQuest.offered(GameState):
		page.extra[RulerQuest.line("ruler")] = RulerQuest.switch.bind(RulerQuest.open)
	var numbers: Dictionary = facts()
	match str(row.stage):
		"":
			lines.append(line("intro"))
			page.action = &"side_step"
			choices["talk"] = line("ask")
		"asked":
			lines.append(line("asked_line").format(numbers))
			lines.append(line("trip_note").format(numbers))
			if at_base:
				page.action = &"side_step"
				choices["open"] = line("read_clock")
		"read":
			if row.found & CLOCK_BIT:
				lines.append(line("clock_line").format(numbers))
			if row.found & LOG_BIT:
				lines.append(line("log_line").format(numbers))
			page.action = &"side_read"
			if not row.found & CLOCK_BIT:
				choices[0] = line("read_clock")
			elif not row.found & LOG_BIT:
				choices[1] = line("read_log")
		"trip":
			if row.found & LOG_BIT:
				lines.append(line("log_line").format(numbers))
			lines.append(line("immediate"))
			lines.append(line("trip_q"))
			page.unit = line("unit")
		"offset":
			lines.append(line("signal"))
			lines.append(line("one_way").format(numbers))
			lines.append(line("offset_q").format(numbers))
			page.action = &"side_answer"
			choices[SLOW] = line("slow").format(numbers)
			choices[FAST] = line("fast").format(numbers)
			choices[RIGHT] = line("right")
		"set":
			lines.append(line("slow_yes").format(numbers))
			lines.append(line("set_q"))
			lines.append(line("set_ways").format(numbers))
			for pick: String in PICKS:
				choices[pick] = line(BUTTONS[pick])
		"ahead", "heard", "pair":
			lines.append(line(ENDINGS[str(row.stage)]).format(numbers))
	if not at_base and str(row.stage) in ["read", "trip", "offset", "set"]:
		lines.clear()
		choices.clear()
		page.erase("unit")
		lines.append(line("radio").format(numbers))
	elif row.stage == "trip" and row.found & HINT_TRIP:
		lines.append(_why_trip(row.value))
	elif row.stage == "offset" and row.found & HINT_OFFSET:
		lines.append(_why_offset(row.value))
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	return page


static func _open(from: Node, at_base: bool) -> void:
	if QuestsUI.other_panel_open(from.get_tree()):
		return
	var page := Page.new()
	page.quest = ID
	page.describe = card.bind(at_base)
	page.home = not at_base
	from.add_child(page)

static func open_home(from: Node) -> bool:
	if not offered(GameState) or BirthdayQuest.is_below(GameState, "wendell"):
		return false
	var stage: String = str(GameState.side_state[ID].stage)
	if stage not in ["", "asked"]:  # later stages are done at the clock
		return false
	_open(from, false)
	return true

static func open_clock(from: Node) -> void:
	if QuestEngine.is_done(GameState, ID):
		var kept: String = kept_label(str(GameState.side_state[ID].get("pick", "")))
		from._toast(kept if kept != "" else line("clock_line").format(facts()))
		return
	var stage: String = str(GameState.side_state.get(ID, {}).get("stage", ""))
	if not offered(GameState) or stage == "":
		from._toast(line("clock_line").format(facts()))
		return
	_open(from, true)
