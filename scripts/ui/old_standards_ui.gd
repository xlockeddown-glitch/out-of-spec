class_name OldStandardsUI
extends CanvasLayer
## The old standards tray in the dome (R-1 Reads Light): a page for each old standard and one
## for R-1's record. It shows only the shared state, so a guest sees what the host sees; every
## job is a command to the host. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"old_standards_screen"
const RECORD: String = "record"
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
## The page on screen: one of OldStandards.ITEMS or RECORD.
var page: String = "mass"


static func line(key: String) -> String:
	return OldStandards.line(key)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or GameState.old_std_stage == "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(OldStandardsUI.new())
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
	GameState.old_std_changed.connect(_changed)
	GameState.cooking_changed.connect(_changed)  # The farm's store, where the finds are, on a guest.
	_fit()
	_refresh()


## The first page with something left to do, or R-1's record.
func _first_page() -> String:
	for item: String in OldStandards.ITEMS:
		if not GameState.old_std_state.calls.has(item) and OldStandards.holds(GameState, item):
			return item
	return RECORD


func _fit() -> void:
	_panel.custom_minimum_size = get_viewport().get_visible_rect().size.min(Vector2(1424, 884)) - Vector2.ONE * 24


# --- Building -----------------------------------------------------------------------

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 12))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = _column(panel, 6)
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
	var stage: String = GameState.old_std_stage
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
		_build_offer()
	else:
		for id: String in OldStandards.ITEMS + [RECORD]:
			_button(_tabs, "page:" + id, line("ui_record") if id == RECORD else OldStandards.text(id, "tab"), id != page)
		if page == RECORD:
			_build_record(stage)
		else:
			_build_item(page)
	_stops.append(_close)
	var next: Button = button_for(was)
	if next == null:
		next = _stops[clampi(index, 0, _stops.size() - 1)] if index >= 0 else _first_job()
	next.grab_focus()


## The first job on the page, past the tabs.
func _first_job() -> Button:
	for button: Button in _stops:
		if not str(button.get_meta(&"station_key", "")).begins_with("page:"):
			return button
	return _close


func _build_offer() -> void:
	var card: VBoxContainer = _card(_page, line("ui_bram"))
	_text(card, line("ui_offer"))
	_button(card, "hear", line("ui_hear"))


func _build_item(item: String) -> void:
	var state: Dictionary = GameState.old_std_state
	var held: bool = OldStandards.holds(GameState, item)
	var called: bool = state.calls.has(item)
	var units: String = OldStandards.unit(item)
	var body: HBoxContainer = _row(_page)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var what: VBoxContainer = _card(body, OldStandards.text(item, "name"))
	(what.get_parent() as Control).size_flags_stretch_ratio = 0.72
	if not held:
		_text(what, line("not_held"))
		return
	_text(what, OldStandards.text(item, "against"))
	_text(what, line("ui_ref_u") % [OldStandards.say(item, OldStandards.spec(item, "ref_u")), units, OldStandards.say_k(OldStandards.spec(item, "ref_k"))])
	_text(what, line("ui_limit") % [OldStandards.say(item, OldStandards.spec(item, "limit")), units])
	_text(what, OldStandards.text(item, "scope"))
	var work: VBoxContainer = _card(body, line("ui_passes"))
	for pass_id: String in OldStandards.PASSES:
		if state.runs[item].has(pass_id):
			_text(work, OldStandards.pass_line(state, item, pass_id))
		else:
			_button(work, "run:%s:%s" % [item, pass_id], OldStandards.text(item, pass_id))
	if state.runs[item].is_empty():
		return
	_text(work, OldStandards.result_line(state, item))
	if called:
		_text(work, OldStandards.call_line(state, item), BODY)
		return
	_text(work, line("ui_say"), BODY)
	var answers: HBoxContainer = _row(work)
	for verdict: String in OldStandards.CALLS:
		_button(answers, "call:%s:%s" % [item, verdict], line("ui_" + verdict))


func _build_record(stage: String) -> void:
	var card: VBoxContainer = _card(_page, line("ui_record"))
	if stage in ["heard", "mass"]:
		_text(card, line("ui_wait"))
		return
	if stage == "judged":
		_text(card, line("ui_effect"))
		var answers: HBoxContainer = _row(card)
		for answer: String in OldStandards.EFFECTS:
			_button(answers, "effect:" + answer, line("ui_" + answer))
		return
	if stage == "done":
		_text(card, OldStandards.record_line(GameState.old_std_state))
		_text(card, line("agrees"))
		if OldStandards.has_read(GameState, OldStandards.LAST_LOG):
			_text(card, line("weigh_twice"))
	for said: String in OldStandards.effect_lines(GameState):
		_text(card, said)
	if stage == "effect":
		_button(card, "file", line("ui_file"))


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
		"hear":
			answer = await FarmCommands.request(&"old_std_hear", [])
		"run":
			answer = await FarmCommands.request(&"old_std_run", [parts[1], parts[2]])
		"call":
			answer = await FarmCommands.request(&"old_std_call", [parts[1], parts[2]])
		"effect":
			answer = await FarmCommands.request(&"old_std_effect", [parts[1]])
		"file":
			answer = await FarmCommands.request(&"old_std_file", [])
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

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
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
