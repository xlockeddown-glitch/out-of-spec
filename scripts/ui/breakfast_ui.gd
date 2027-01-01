class_name BreakfastUI
extends CanvasLayer
## Pim's galley log. The readings and verdict follow the farm. Only the two
## numbers being tried and the reply to a miss belong to this screen.

const GROUP: StringName = &"breakfast_screen"

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _day := -1
var _stage := ""
var _pushed: Dictionary[int, bool] = {}
var _panel := PanelContainer.new()
var _readings: Array[Label] = []
var _message: Label
var _read: Button
var _close: Button
var _check: Button
var _map: Button
var _answers := VBoxContainer.new()
var _dials: Array[CurioWheels] = []
var _stops: Array[Button] = []


static func line(key: String) -> String:
	return BreakfastCase.line(key)


static func near(slack: float = 0.0) -> bool:
	return BreakfastCase.has_log(GameState) and BreakfastCase.reach_problem(
		GameState, GameState.local_player_id, BreakfastCase.KEEPER, slack) == ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not near():
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(BreakfastUI.new())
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
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.ENAMEL_LIP, 4, 18, 16))
	shade.add_child(_panel)
	# Give wrapping labels a width before their first height request reaches the panel.
	var space := Control.new()
	_panel.add_child(space)
	var column := VBoxContainer.new()
	space.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 12)
	var header := HBoxContainer.new()
	column.add_child(header)
	_label(header, line("title"), ScopeTheme.INK, 34)
	_map = _button(header, "close", _ask_about_map)
	var ring := ScopeTheme.focus_box()
	ring.shadow_size = 0
	_map.add_theme_stylebox_override("focus", ring)
	_close = _button(header, "close", close)
	_close.custom_minimum_size.x = 140
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(ClockUI.PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	column.add_child(paper)
	var log_book := VBoxContainer.new()
	paper.add_child(log_book)
	_label(log_book, line("intro"), ClockUI.INK)
	_label(log_book, line("dial") % SP811.number(BreakfastCase.number("earth_day_s"), 0), ClockUI.RUST)
	for index: int in 2:
		_readings.append(_label(log_book, BreakfastCase.reading(index), ClockUI.GREEN, 28))
	_read = _button(column, "read_first", _ask)
	column.add_child(_answers)
	for key: String in ["short", "gain"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		_answers.add_child(row)
		_label(row, line(key), ScopeTheme.INK, 26)
		var dial := CurioWheels.new(DataManager.get_value(BreakfastCase.TABLE, "wheels"))
		_dials.append(dial)
		row.add_child(dial)
		var unit := _label(row, line("seconds"), ScopeTheme.TEAL, 32)
		unit.autowrap_mode = TextServer.AUTOWRAP_OFF
		unit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_label(_answers, line("instructions") % Shuttle.span_text(BreakfastCase.number("wrong_hours")), ScopeTheme.INK)
	_check = _button(_answers, "check", _ask)
	_message = _label(column, "", ScopeTheme.AMBER)
	get_viewport().size_changed.connect(_fit)
	GameState.breakfast_changed.connect(_refresh)
	GameState.curios_changed.connect(_refresh)
	GameState.side_changed.connect(_refresh)
	GameClock.day_started.connect(_new_day)
	GameClock.guest_time_shown.connect(_new_day)
	_refresh()


func _label(parent: Control, words: String, color: Color, size_px: int = 24) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(words), color, size_px)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, action: Callable) -> Button:
	var button := PlanBoardUI._button(line(key))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", 24)
	button.custom_minimum_size.y = 52
	button.set_meta(&"station_key", key)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _fit() -> void:
	if not is_inside_tree():
		return
	var extent := get_viewport().get_visible_rect().size
	var height := 760.0 if _answers.visible else 440.0
	var units_per_pixel := 1.0 / get_viewport().get_screen_transform().get_scale().y if _map.visible else 1.0
	for key: Button in [_map, _read, _close]:
		key.custom_minimum_size.y = maxf(52, ceilf(48 * units_per_pixel))
		key.add_theme_font_size_override(&"font_size", maxi(24, ceili(14 * units_per_pixel)))
	height += (_map.custom_minimum_size.y - 52) * (2 if _read.visible else 1)
	_panel.size = Vector2(1080, height).min(extent - Vector2(24, 24))
	_panel.position = (extent - _panel.size) / 2


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if not near(ClockUI.REACH_SLACK):
		close()


func _new_day(_index: int = 0) -> void:
	if _day != GameClock.get_day_index():
		_refresh()


func _refresh() -> void:
	if _closing or not is_inside_tree() or _busy:
		return
	_day = GameClock.get_day_index()
	if not BreakfastCase.has_log(GameState):
		close()
		return
	var changed := _stage != GameState.breakfast_stage
	_stage = GameState.breakfast_stage
	_readings[0].visible = _stage != "offered"
	_readings[1].visible = _stage in ["read_two", "solved"]
	_read.visible = not _readings[1].visible
	_read.text = line("read_first" if _stage == "offered" else "read_next")
	_answers.visible = _stage == "read_two"
	_map.visible = PimMapQuest.can_ask(GameState) or IceEchoQuest.can_ask(GameState)
	_map.text = IceEchoQuest.line("verb") if IceEchoQuest.can_ask(GameState) else PimMapQuest.line("verb")
	_stops.clear()
	if _read.visible:
		_stops.append(_read)
	elif _answers.visible:
		for dial: CurioWheels in _dials:
			_stops.append_array(dial.keys)
		_stops.append(_check)
	if _map.visible:
		_stops.append(_map)
	_stops.append(_close)
	if changed:
		_message.text = ""
		if _stage == "read_one":
			_message.text = PlayerText.glue(line("counts"))
		elif _stage == "solved":
			_message.text = PlayerText.glue(BreakfastCase.verdict())
		_stops[0].grab_focus()
	_fit()


## Pim's map is offered from the log too, so an unfinished log never hides it.
func _ask_about_map() -> void:
	var scene := get_parent()
	_closing = true
	scene.remove_child(self)  # first, so this page gives the controls back before the map takes them
	queue_free()
	if IceEchoQuest.can_ask(GameState):
		IceEchoQuest.open(scene, false)
	else:
		PimMapUI.show_page(scene)


func _ask() -> void:
	if _busy or _closing or _stage == "solved":
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var reply: Dictionary
	if _stage == "read_two":
		reply = await FarmCommands.request(&"breakfast_answer", [_dials[0].answer(), _dials[1].answer()])
	else:
		reply = await FarmCommands.request(&"breakfast_read", [_stage])
	if not is_inside_tree() or _closing:
		return
	_busy = false
	for button: Button in _stops:
		button.disabled = false
	_message.text = PlayerText.glue(WellUI.said_by(reply))
	if _stage == "read_two":
		for dial: CurioWheels in _dials:
			dial.retry()
		_dials[0].keys[0].grab_focus()
	_refresh()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < CurioBenchUI.STICK_REST:
			_pushed.erase(event.axis)
		if absf(event.axis_value) < CurioBenchUI.STICK_PUSH or _pushed.has(event.axis):
			return
		_pushed[event.axis] = true
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var accept := event.is_action_pressed(&"ui_accept")
	if _busy:
		_close.grab_focus()
		if accept and focused == _close:
			close()
		return
	var vertical := int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
	var horizontal := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	for dial: CurioWheels in _dials:
		if focused not in dial.keys:
			continue
		if event is InputEventKey and dial.type_key(event, focused):
			return
		if vertical != 0:
			dial.turn(focused, -vertical)
			return
		if horizontal != 0:
			dial.moved()
		if accept:
			(_check if dial == _dials[1] else _dials[1].keys[0]).grab_focus()
			return
	var step := int(event.is_action_pressed(&"ui_focus_next", false, true)) - int(event.is_action_pressed(&"ui_focus_prev", false, true))
	if step == 0:
		step = vertical if vertical != 0 else horizontal
	if step != 0:
		_stops[posmod(_stops.find(focused) + step, _stops.size())].grab_focus()
	elif accept and focused in _stops:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
