class_name HygrometerCaseUI
extends CanvasLayer
## Greenhouse Four's case (What the Hygrometer Said): what's known, the old hygrometer, that night's
## log and the finding. It shows only the shared state, so a guest sees what the host sees; every job
## is a command to the host. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"hygrometer_case_screen"
const PAGES: Array[String] = ["room", "check", "night", "finding"]
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const BODY: int = 24
const SMALL: int = 22

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel := PanelContainer.new()
var _tabs := HBoxContainer.new()
var _page := VBoxContainer.new()
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
## The page on screen: one of PAGES.
var page: String = "room"


static func line(key: String) -> String:
	return HygrometerCase.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.hygro_stage == "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(HygrometerCaseUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_text(column, line("ui_title"), 30, ScopeTheme.INK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tabs.add_theme_constant_override(&"separation", 10)
	column.add_child(_tabs)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override(&"separation", 10)
	column.add_child(_page)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.custom_minimum_size = Vector2(900, 94)  # Three lines, so a long reply moves nothing.
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	page = _first_page()
	get_viewport().size_changed.connect(_fit)
	GameState.hygro_changed.connect(_changed)
	_fit()
	_refresh()


## The first page with something left to do, or the finding.
func _first_page() -> String:
	var state: Dictionary = GameState.hygro_state
	match GameState.hygro_stage:
		"ready":
			return "room"
		"open":
			return "check" if state.lin and state.paper else "room"
		"clues", "tied":
			return "night"
	return "finding"


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1424, 884)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(parent: Control, title: String, share: float = 1.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = share
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 6)
	if title != "":
		_text(column, title, 26)
	return column


func _text(parent: Control, said: String, size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, live: bool = true) -> Button:
	var button: Button = PlanBoardUI._button(PlayerText.glue(caption))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", INK)
	button.set_meta(&"station_key", key)
	button.disabled = not live
	button.pressed.connect(_job.bind(key))
	parent.add_child(button)
	if live:
		_stops.append(button)
	return button


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	parent.add_child(row)
	return row


## Draws the page afresh from the state. Focus stays on the same job, or the one in its place.
func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.hygro_stage
	if stage == "":
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var index: int = _stops.find(focused)
	var was: String = str(focused.get_meta(&"station_key", "")) if index >= 0 else ""
	_stops.clear()
	for box: Control in [_tabs, _page]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if stage == "ready":
		var card: VBoxContainer = _card(_page, line("ui_panel"))
		_text(card, line("ui_panel_text"))
		_button(card, "open", line("ui_open"))
	else:
		for id: String in PAGES:
			_button(_tabs, "page:" + id, line("ui_" + id), id != page)
		var body: HBoxContainer = _row(_page)
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		match page:
			"room":
				_build_room(body)
			"check":
				_build_check(body)
			"night":
				_build_night(body, stage)
			"finding":
				_build_finding(body, stage)
	_stops.append(_close)
	var next: Button = button_for(was)
	if next == null:
		next = _first_job() if index < 0 or was.begins_with("page:") else _stops[clampi(index, 0, _stops.size() - 1)]
	next.grab_focus()


## The first job on the page, past the tabs.
func _first_job() -> Button:
	for button: Button in _stops:
		if not str(button.get_meta(&"station_key", "")).begins_with("page:"):
			return button
	return _close


func _build_room(body: Control) -> void:
	var state: Dictionary = GameState.hygro_state
	var lin: VBoxContainer = _card(body, line("ui_lin"))
	if state.lin:
		for said: String in HygrometerCase.lines("lin"):
			_text(lin, said)
	else:
		_button(lin, "clue:lin", line("ui_ask_lin"))
	var paper: VBoxContainer = _card(body, line("ui_file"))
	if not state.paper:
		_button(paper, "clue:paper", line("ui_pull"))
		return
	_text(paper, HygrometerCase.record_line())
	_text(paper, line("refusal"))
	_text(paper, line("blame"))
	if not state.door.is_empty():
		_text(paper, HygrometerCase.door_line(state))


func _build_check(body: Control) -> void:
	var state: Dictionary = GameState.hygro_state
	var what: VBoxContainer = _card(body, line("ui_h4"), 0.72)
	_text(what, line("ui_sticker"))
	_text(what, line("ui_limit") % HygrometerCase.say(HygrometerCase.num("limit"), 1))
	_text(what, line("ui_ref") % HygrometerCase.say(HygrometerCase.budget().tur, 1))
	_text(what, line("ui_as_found"))
	var work: VBoxContainer = _card(body, line("ui_points"))
	for point: String in HygrometerCase.POINTS:
		if state.points.has(point):
			_text(work, HygrometerCase.point_line(state, point))
		else:
			_button(work, "check:" + point, line("ui_point") % point)
	if state.points.size() == HygrometerCase.POINTS.size():
		_text(work, line("shape"), BODY)


func _build_night(body: Control, stage: String) -> void:
	var state: Dictionary = GameState.hygro_state
	if not state.paper:
		_text(_card(body, line("ui_night")), line("ui_need_file"))
		return
	var drawn: VBoxContainer = _card(body, "", 0.9)
	var chart := NightChart.new()
	chart.state = state
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawn.add_child(chart)
	var work: VBoxContainer = _card(body, "")
	match stage:
		"open":
			_text(work, HygrometerCase.log_line())
			_text(work, line("ui_night_wait"))
		"clues":
			_text(work, line("door_found"))
			_text(work, line("tie_ask"))
			for id: String in HygrometerCase.TIES:
				_button(work, "tie:" + id, line("tie_" + id))
		"tied":
			_text(work, HygrometerCase.tied_line(state))
			_text(work, HygrometerCase.fix_line(state))
			var tried: Dictionary = HygrometerCase.sample(state)
			for id: String in HygrometerCase.FIXES:
				_button(work, "fix:" + id, line("fix_" + id) % HygrometerCase.say(tried[id]))
		_:
			_text(work, HygrometerCase.vent_line(state))
			_text(work, HygrometerCase.ends_line(state))
			_text(work, HygrometerCase.wide_line(state))


func _build_finding(body: Control, stage: String) -> void:
	match stage:
		"open", "clues", "tied":
			_text(_card(body, line("ui_finding")), line({ "open": "need_clues", "clues": "need_tie", "tied": "need_fix" }[stage]))
		"fixed":
			_build_question(body, "cause", HygrometerCase.CAUSES)
		"named":
			_build_question(body, "catch", HygrometerCase.CATCHES)
		"done":
			var card: VBoxContainer = _card(body, line("cert_title"))
			for said: String in HygrometerCase.certificate_lines(GameState.hygro_state):
				_text(card, said)


func _build_question(body: Control, job: String, answers: Array[String]) -> void:
	var card: VBoxContainer = _card(body, line(job + "_ask"))
	if job == "catch":
		_text(card, line("cause_said"))
	for id: String in answers:
		_button(card, "%s:%s" % [job, id], line("%s_%s" % [job, id]))


# --- Doing --------------------------------------------------------------------------

## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	return null


## Lock the jobs while the host answers.
func _job(key: String) -> void:
	if _busy or _closing or button_for(key) == null:
		return
	var parts: PackedStringArray = key.split(":")
	if parts[0] == "page":
		page = parts[1]
		_message.text = ""
		_refresh()
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant
	match parts[0]:
		"open":
			answer = await FarmCommands.request(&"hygro_open", [])
		"clue":
			answer = await FarmCommands.request(&"hygro_clue", [parts[1]])
		"check":
			answer = await FarmCommands.request(&"hygro_check", [parts[1]])
		"tie":
			answer = await FarmCommands.request(&"hygro_tie", [parts[1]])
		"fix":
			answer = await FarmCommands.request(&"hygro_fix", [parts[1]])
		"cause":
			answer = await FarmCommands.request(&"hygro_cause", [parts[1]])
		"catch":
			answer = await FarmCommands.request(&"hygro_catch", [parts[1]])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


func _changed() -> void:
	if not _busy:
		_refresh()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


# --- Keys and pad -------------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	for back: StringName in [&"ui_up", &"ui_left", &"ui_focus_prev"]:
		if event.is_action_pressed(back):
			direction = -1
	for ahead: StringName in [&"ui_down", &"ui_right", &"ui_focus_next"]:
		if direction == 0 and event.is_action_pressed(ahead):
			direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


## That night hour by hour: the screen's line and, once the log is corrected, the room's line with its
## uncertainty as a band. Each line carries its own name, so colour is never the only clue.
class NightChart extends Control:
	const TOP_PCT: float = 90.0
	const BOTTOM_PCT: float = 20.0
	const SIZE: int = 20
	const SCREEN_LINE := Color("#126056")
	const ROOM_LINE := Color("#943e2b")
	const FAINT := Color(0.25, 0.2, 0.15, 0.22)

	var state: Dictionary

	func _init() -> void:
		custom_minimum_size = Vector2(520, 300)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _area() -> Rect2:
		return Rect2(Vector2(58, 10), size - Vector2(76, 46))

	func spot(hour: float, pct: float) -> Vector2:
		var area: Rect2 = _area()
		return Vector2(area.position.x + area.size.x * hour / (HygrometerCase.HOURS - 1),
			area.position.y + area.size.y * (TOP_PCT - pct) / (TOP_PCT - BOTTOM_PCT))

	func _say(at: Vector2, said: String, color: Color = ScopeTheme.CARD_INK) -> void:
		draw_string(get_theme_default_font(), at, said, HORIZONTAL_ALIGNMENT_LEFT, -1, PhoneZoom.drawn(self, SIZE), color)

	func _draw() -> void:
		var last: int = HygrometerCase.HOURS - 1
		for pct: int in range(int(BOTTOM_PCT), int(TOP_PCT) + 1, 20):
			draw_line(spot(0, pct), spot(last, pct), FAINT, 1.0)
			_say(spot(0, pct) + Vector2(-54, 7), "%d %%" % pct)
		for hour: int in range(0, last + 1, 3):
			_say(spot(hour, BOTTOM_PCT) + Vector2(-26, 28), HygrometerCase.hour_name(hour))
		var mister: float = HygrometerCase.num("mister")
		draw_dashed_line(spot(0, mister), spot(last, mister), ScopeTheme.CARD_INK, 2.0, 8.0)
		var vent: int = HygrometerCase.vent_hour()
		draw_dashed_line(spot(vent, TOP_PCT), spot(vent, BOTTOM_PCT), ScopeTheme.CARD_INK, 2.0, 4.0)
		_say(spot(vent, TOP_PCT) + Vector2(8, 18), HygrometerCase.line("ui_chart_vent"))
		if state.fixed:
			_draw_room(last)
		_say(spot(0, mister) + Vector2(6, 25), HygrometerCase.line("ui_chart_mister") % HygrometerCase.say(mister))
		var points := PackedVector2Array()
		for hour: int in last + 1:
			points.append(spot(hour, state.log[hour]))
		draw_polyline(points, SCREEN_LINE, 3.0, true)
		for at: Vector2 in points:
			draw_circle(at, 4.0, SCREEN_LINE)
		_say(points[4] + Vector2(4, -12), HygrometerCase.line("ui_chart_screen"), SCREEN_LINE)

	func _draw_room(last: int) -> void:
		var middle := PackedVector2Array()
		var band := PackedVector2Array()
		var under := PackedVector2Array()
		for hour: int in last + 1:
			var found: Dictionary = HygrometerCase.room_at(state, hour)
			middle.append(spot(hour, found.room))
			band.append(spot(hour, found.room + found.u))
			under.append(spot(hour, found.room - found.u))
		under.reverse()
		draw_colored_polygon(band + under, Color(ROOM_LINE, 0.22))
		draw_polyline(middle, ROOM_LINE, 3.0, true)
		for at: Vector2 in middle:
			draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), ROOM_LINE)
		_say(middle[last - 1] + Vector2(-40, 58), HygrometerCase.line("ui_chart_room"), ROOM_LINE)
