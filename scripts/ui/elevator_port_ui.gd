class_name ElevatorPortUI
extends CanvasLayer
## A readable, shared notebook for the brass ports and wall gauges.

var port: bool = true
var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _dial: Control
var _reading: Label
var _rows: RichTextLabel
var _message: Label
var _read_button: Button
var _sheet_button: Button


static func open_for(scene: WalkAreaScene, outside: bool) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		var page := ElevatorPortUI.new()
		page.port = outside
		scene.add_child(page)


func _ready() -> void:
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = QuietUI.SHADE
	shade.theme = ScopeTheme.theme()
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color("#243337"), ScopeTheme.ENAMEL_LIP, 3, 14, 18))
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label(_word("title"), ScopeTheme.INK, 32))
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 18)
	column.add_child(body)
	_dial = Control.new()
	_dial.custom_minimum_size = Vector2(220, 220)
	_dial.draw.connect(_draw_dial)
	body.add_child(_dial)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(details)
	_reading = PlanBoardUI._label("", ScopeTheme.INK, 28)
	details.add_child(_reading)
	_rows = RichTextLabel.new()
	_rows.bbcode_enabled = false
	_rows.fit_content = true
	_rows.scroll_active = true
	_rows.custom_minimum_size.y = 210
	_rows.add_theme_font_size_override(&"normal_font_size", 18)
	details.add_child(_rows)
	var note := PlanBoardUI._label(_word("stairs"), ScopeTheme.AMBER, 20)
	details.add_child(note)
	_message = PlanBoardUI._label("", ScopeTheme.AMBER, 20)
	column.add_child(_message)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_read_button = PlanBoardUI._button(_word("read"))
	PadPlace.tag(_read_button, "read", true)
	_read_button.pressed.connect(_ask)
	footer.add_child(_read_button)
	_sheet_button = PlanBoardUI._button(_word("sheet"))
	PadPlace.tag(_sheet_button, "sheet")
	_sheet_button.pressed.connect(_open_sheet)
	footer.add_child(_sheet_button)
	var close := PlanBoardUI._button(ElevatorCar.line("close"))
	PadPlace.tag(close, "close")
	close.pressed.connect(queue_free)
	footer.add_child(close)
	_sheet_button.disabled = ElevatorRooms.place_of_id(WalkAreaScene.area_id) != ElevatorRooms.LOBBY_ID
	if _sheet_button.disabled:
		_sheet_button.text = _word("where")
	GameState.elevator_changed.connect(_changed)
	_changed()
	_read_button.grab_focus()


func _exit_tree() -> void:
	if GameState.elevator_changed.is_connected(_changed):
		GameState.elevator_changed.disconnect(_changed)
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _word(key: String) -> String:
	return str(DataManager.get_value(ElevatorCase.TABLE, "site/pages/" + key, key))


func _changed() -> void:
	if ElevatorRooms.place_of_id(WalkAreaScene.area_id) == ElevatorRooms.CAR and ElevatorCar.moving(GameState.elevator_state.car, GameClock.elapsed_days):
		queue_free()
		return
	var rows: Array = GameState.elevator_state.readings.duplicate(true)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.at) > int(b.at))
	var text := ""
	for row: Dictionary in rows:
		var day: int = floori(float(row.at) / 1440.0) + 1
		var hour: int = (int(row.at) % 1440) / 60 + 6
		text += "%s   DAY %s %02d:%02d   %s Pa   %s   %s\n" % [
			DataManager.get_value(ElevatorCase.TABLE, "names/" + str(row.place), row.place),
			SP811.integer(day), hour % 24, int(row.at) % 60, SP811.integer(row.pa),
			_word("outside") if row.port else _word("room"), str(row.by)]
	_rows.text = text
	_read_button.disabled = _busy
	PadPlace.off_grey(self, _read_button)
	var at_card: bool = ElevatorRooms.place_of_id(WalkAreaScene.area_id) == ElevatorCase.LOBBY
	_sheet_button.text = _word("sheet") if at_card else _word("where")
	_sheet_button.disabled = _busy or not at_card
	_reading.text = "70 000 Pa" if not port else "— Pa"
	_dial.queue_redraw()


func _draw_dial() -> void:
	var center: Vector2 = _dial.size / 2.0
	_dial.draw_arc(center, 86.0, PI, TAU, 48, Color("#d8a540"), 8.0, true)
	_dial.draw_circle(center, 72.0, Color("#fff0ce"))
	_dial.draw_string(ThemeDB.fallback_font, center + Vector2(-53, 8), "70 kPa" if not port else "PORT", HORIZONTAL_ALIGNMENT_CENTER, 106.0, 20, Color("#243337"))
	var angle: float = PI + (0.98 if not port else 0.82) * PI
	var tip: Vector2 = center + Vector2(cos(angle), sin(angle)) * 60.0
	_dial.draw_line(center, tip, Color("#c0503f"), 5.0, true)
	_dial.draw_circle(center, 7.0, Color("#c0503f"))


func _ask() -> void:
	if _busy:
		return
	_busy = true
	_message.text = _word("waiting")
	_changed()
	var answer: Variant = await FarmCommands.request(&"elevator_read", ["first", port])
	if not is_inside_tree():
		return
	_busy = false
	var focus_before: Control = get_viewport().gui_get_focus_owner()
	if answer is Dictionary and answer.has("pa"):
		var row: Dictionary = answer.duplicate(true)
		_reading.text = "%s Pa" % SP811.integer(row.pa)
		_message.text = ""
	else:
		_message.text = str(answer)
	_changed()
	if is_instance_valid(focus_before) and focus_before.is_inside_tree() and focus_before.is_visible_in_tree():
		focus_before.grab_focus()
	_dial.queue_redraw()


func _open_sheet() -> void:
	var scene: WalkAreaScene = get_parent() as WalkAreaScene
	if scene != null:
		queue_free()
		ElevatorSheetUI.open_for(scene)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
