class_name ElevatorSheetUI
extends CanvasLayer
## The card, paper strip and this player's unfiled answer.

const BODY: int = 18
const PAPER: Color = Color("#fff1d3")
var _blocked_before: bool
var _focus_before: Control
var _busy: bool = false
var _side: int = 1
var _selected: String = "f1"
var _order: Array[String] = []
var _heights: Dictionary[String, int] = {}
var _wrong_answer: Variant = null
var _floor_buttons: Dictionary[String, Button] = {}
var _height_labels: Dictionary[String, Label] = {}
var _order_text: Label
var _selected_label: Label
var _message: Label
var _pair_label: Label
var _work_label: Label
var _strip: Control
var _take: Button
var _file: Button
var _turn: Button
var _order_box: VBoxContainer
var _height_box: VBoxContainer


static func open_for(scene: WalkAreaScene) -> void:
	if not QuestsUI.other_panel_open(scene.get_tree()):
		scene.add_child(ElevatorSheetUI.new())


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
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(Color("#243337"), ScopeTheme.ENAMEL_LIP, 3, 12, 16))
	panel.custom_minimum_size = Vector2(minf(1160.0, get_viewport().get_visible_rect().size.x - 32.0), 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 5)
	panel.add_child(column)
	column.add_child(_label(ElevatorRoom.say("card"), 16, ScopeTheme.INK))
	column.add_child(_label(_word("sheet_title"), 28, ScopeTheme.INK))
	var main := HBoxContainer.new()
	main.add_theme_constant_override(&"separation", 12)
	column.add_child(main)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 560
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(left)
	_order_box = VBoxContainer.new()
	left.add_child(_order_box)
	_order_text = _label(_word("order"), BODY, ScopeTheme.INK)
	_order_box.add_child(_order_text)
	for place: String in ElevatorCase.FLOORS:
		var button := _button("tag:" + place, _floor_name(place))
		PadPlace.tag(button, "tag:" + place)
		button.pressed.connect(_hang.bind(place))
		_order_box.add_child(button)
		_floor_buttons[place] = button
	_height_box = VBoxContainer.new()
	left.add_child(_height_box)
	for place: String in ElevatorCase.FLOORS:
		var row := HBoxContainer.new()
		_height_box.add_child(row)
		row.add_child(_label(_floor_name(place), BODY, ScopeTheme.INK))
		var value := _label("0 m", BODY, ScopeTheme.AMBER)
		row.add_child(value)
		_height_labels[place] = value
		for delta: int in [-100, -10, -1, 1, 10, 100]:
			var nudge := _button("n:%s:%d" % [place, delta], "%+d" % delta)
			PadPlace.tag(nudge, "n:%s:%d" % [place, delta])
			nudge.pressed.connect(_nudge.bind(place, delta))
			row.add_child(nudge)
			_floor_buttons["n:%s:%d" % [place, delta]] = nudge
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 530
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(right)
	_pair_label = _label("", BODY, ScopeTheme.INK)
	right.add_child(_pair_label)
	_selected_label = _label("", BODY, ScopeTheme.AMBER)
	right.add_child(_selected_label)
	_work_label = _label("", BODY, ScopeTheme.INK)
	right.add_child(_work_label)
	_strip = Control.new()
	_strip.custom_minimum_size = Vector2(460, 170)
	_strip.draw.connect(_draw_strip)
	right.add_child(_strip)
	_turn = _button("turn", _word("turn"))
	_turn.pressed.connect(_turn_strip)
	right.add_child(_turn)
	_take = _button("take", _word("take"))
	_take.pressed.connect(_take_strip)
	right.add_child(_take)
	_message = _label("", BODY, ScopeTheme.AMBER)
	column.add_child(_message)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	_file = _button("file", _word("file"))
	PadPlace.tag(_file, "file", true)
	_file.pressed.connect(_submit)
	footer.add_child(_file)
	var close := _button("close", ElevatorCar.line("close"))
	PadPlace.tag(close, "close")
	close.pressed.connect(queue_free)
	footer.add_child(close)
	GameState.elevator_changed.connect(_changed)
	_changed()
	_focus_first()


func _exit_tree() -> void:
	if GameState.elevator_changed.is_connected(_changed):
		GameState.elevator_changed.disconnect(_changed)
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _word(key: String) -> String:
	return str(DataManager.get_value(ElevatorCase.TABLE, "site/pages/" + key, key))


func _label(text: String, size: int, color: Color) -> Label:
	var label := PlanBoardUI._label(text, color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(key: String, text: String) -> Button:
	var button := PlanBoardUI._button(text)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = 36
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("elevator_key", key)
	return button


func _floor_name(place: String) -> String:
	return str(DataManager.get_value(ElevatorCase.TABLE, "names/" + place, place))


func _changed() -> void:
	var stage: String = str(GameState.elevator_state.stage)
	var measured: bool = stage in ["measured", "agreed", "counted", "top"]
	_order_box.visible = stage == "running"
	_height_box.visible = stage == "ordered"
	_order_text.visible = stage == "running"
	_selected_label.text = "Working on %s" % _floor_name(_selected)
	for place: String in ElevatorCase.FLOORS:
		_floor_buttons[place].text = "%d. %s" % [_order.find(place) + 1, _floor_name(place)] if place in _order else _floor_name(place)
		_floor_buttons[place].disabled = _busy
		_floor_buttons[place].visible = stage == "running"
		PadPlace.tag(_floor_buttons[place], "tag:" + place)
		_floor_buttons[place].tooltip_text = "Select %s" % _floor_name(place)
		_height_labels[place].text = "%s m" % SP811.integer(_heights.get(place, 0))
		for child: Node in _height_labels[place].get_parent().get_children():
			if child is Button:
				(child as Button).disabled = _busy
		for delta: int in [-100, -10, -1, 1, 10, 100]:
			_floor_buttons["n:%s:%d" % [place, delta]].visible = stage == "ordered"
			_floor_buttons["n:%s:%d" % [place, delta]].disabled = _busy
		_file.text = _word("file") if stage in ["running", "ordered"] else "Filed already."
	_file.disabled = _busy or measured
	if not measured and _wrong_answer != null:
		var current: Variant = _order.duplicate() if stage == "running" else _heights.duplicate(true)
		_file.disabled = _busy or current == _wrong_answer
	PadPlace.off_grey(_order_box if stage == "running" else _height_box, _file)
	_turn.disabled = _busy
	_take.disabled = _busy
	var pair: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings.duplicate(true), _selected, ElevatorCase.ORDER_MIN if stage == "running" else ElevatorCase.SHEET_MIN)
	if pair.is_empty():
		_pair_label.text = _word("no_pair")
		var all: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings.duplicate(true), _selected, ElevatorCase.MAX_MINUTE)
		if all.is_empty():
			_pair_label.text += " " + _word("missing_bottom") + " " + _word("missing_top")
		else:
			_pair_label.text = _word("apart").format({"minutes": SP811.integer(all.apart)})
		_work_label.text = ""
	else:
		var bottom: float = ElevatorCase.fair_pa(pair.bottom)
		var top: float = ElevatorCase.fair_pa(pair.top)
		var share: float = top / bottom
		var height: float = ElevatorCase.height_m(bottom, top, ElevatorCase.SCALE_M if _side == 0 else ElevatorCase.EARTH_M)
		_pair_label.text = "%s: %s Pa (%s)\nLobby: %s Pa (%s)\n%d minutes apart" % [
			_floor_name(_selected), SP811.integer(pair.top.pa), pair.top.meter,
			SP811.integer(pair.bottom.pa), pair.bottom.meter, pair.apart]
		_work_label.text = "%s Pa / %s Pa = %.3f\n%s m" % [SP811.integer(roundi(bottom)), SP811.integer(roundi(top)), share, SP811.integer(roundi(height / 10.0) * 10)]
	_take.visible = stage == "ordered"
	_turn.visible = stage == "ordered"
	_pair_label.visible = stage in ["running", "ordered"]
	_work_label.visible = stage in ["running", "ordered"]
	_selected_label.visible = stage in ["running", "ordered"]
	if measured:
		_pair_label.visible = false
		_work_label.visible = false
		_take.visible = false
		_turn.visible = false
		_order_box.visible = false
		_height_box.visible = true
	_strip.queue_redraw()
	if measured:
		for place: String in ElevatorCase.FLOORS:
			_height_labels[place].text = "%s m" % SP811.integer(GameState.elevator_state.sheet.get(place, 0))


func _draw_strip() -> void:
	var box := Rect2(Vector2(8, 8), _strip.size - Vector2(16, 16))
	_strip.draw_rect(box, PAPER)
	var heading: String = "MARS, 11.1 km" if _side == 0 else "EARTH, 8.4 km"
	_strip.draw_string(ThemeDB.fallback_font, Vector2(20, 34), heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ScopeTheme.CARD_INK)
	_strip.draw_line(Vector2(24, 80), Vector2(_strip.size.x - 24, 80), ScopeTheme.CARD_INK, 2.0)
	var pair: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings.duplicate(true), _selected, ElevatorCase.ORDER_MIN if GameState.elevator_state.stage == "running" else ElevatorCase.SHEET_MIN)
	if not pair.is_empty():
		var share: float = ElevatorCase.fair_pa(pair.top) / ElevatorCase.fair_pa(pair.bottom)
		var x: float = lerpf(24.0, _strip.size.x - 24.0, clampf((1.0 - share) / 0.5, 0.0, 1.0))
		_strip.draw_line(Vector2(x, 64), Vector2(x, 98), Color("#c0503f"), 4.0)
		var h: float = ElevatorCase.height_m(ElevatorCase.fair_pa(pair.bottom), ElevatorCase.fair_pa(pair.top), ElevatorCase.SCALE_M if _side == 0 else ElevatorCase.EARTH_M)
		_strip.draw_string(ThemeDB.fallback_font, Vector2(x + 6, 128), "%s m" % SP811.integer(roundi(h / 10.0) * 10), HORIZONTAL_ALIGNMENT_LEFT, 140.0, 18, ScopeTheme.CARD_INK)


func _turn_strip() -> void:
	_side = 1 - _side
	_changed()


func _take_strip() -> void:
	var pair: Dictionary = ElevatorCase.pair(GameState.elevator_state.readings.duplicate(true), _selected, ElevatorCase.SHEET_MIN)
	if pair.is_empty():
		return
	var bottom: float = ElevatorCase.fair_pa(pair.bottom)
	var top: float = ElevatorCase.fair_pa(pair.top)
	_heights[_selected] = roundi(ElevatorCase.height_m(bottom, top, ElevatorCase.SCALE_M if _side == 0 else ElevatorCase.EARTH_M) / 10.0) * 10
	_changed()


func _hang(place: String) -> void:
	_selected = place
	if place not in _order:
		_order.append(place)
	_wrong_answer = null
	_changed()


func _nudge(place: String, by: int) -> void:
	_heights[place] = clampi(_heights.get(place, 0) + by, 0, 9999)
	_wrong_answer = null
	_selected = place
	_changed()


func _submit() -> void:
	if _busy:
		return
	var what: String = "order" if GameState.elevator_state.stage == "running" else "sheet"
	var values: Variant = _order.duplicate() if what == "order" else _heights.duplicate(true)
	var rows: Dictionary = PadPlace.note(_order_box if what == "order" else _height_box)
	_busy = true
	_message.text = _word("waiting")
	_changed()
	var answer: Variant = await FarmCommands.request(&"elevator_answer", [what, values])
	if not is_inside_tree():
		return
	_busy = false
	_message.text = str(answer)
	if answer == "Filed.":
		_order.clear()
		_heights.clear()
		_wrong_answer = null
	else:
		_wrong_answer = values.duplicate(true)
	_changed()
	PadPlace.put_back(_order_box if what == "order" else _height_box, rows, _file, _busy)


func _focus_first() -> void:
	if GameState.elevator_state.stage == "running":
		_floor_buttons[ElevatorCase.FLOORS[0]].grab_focus()
	else:
		_file.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
