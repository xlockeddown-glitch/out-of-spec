class_name BurrowLastUi
extends CanvasLayer
## One reader's copy. Only the camera hears from this panel. Times and sizes are [PLACEHOLDER].

signal looking(place: String)
const WAIT_S := 0.3
const HOLD_S := 1.6  # The last picture stays a moment after the last line.

var steps: Array[Dictionary] = []
var index: int = 0
var _replies: Array = []
var _age: float = 0.0
var _closing: bool = false
var _hold: float = 0.0
var _pushed: Dictionary[int, bool] = {}
var _blocked_before: bool
var _focus_before: Control
var _panel := PanelContainer.new()
var _speaker: Label
var _words: Label
var _buttons: Array[Button] = []


func _ready() -> void:
	layer = 90
	_blocked_before = RoverController.input_blocked
	_focus_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.theme = ScopeTheme.theme()
	screen.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(screen)
	screen.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override(&"panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_panel.add_child(column)
	_speaker = PlanBoardUI._label("", ScopeTheme.AMBER, BurrowBedUI.SMALL)
	column.add_child(_speaker)
	_words = PlanBoardUI._label("", ScopeTheme.INK, BurrowBedUI.BODY)
	_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_words)
	for i: int in 3:
		var button: Button = PlanBoardUI._button("")
		button.theme_type_variation = ScopeTheme.PHONE_KEY
		button.add_theme_font_size_override(&"font_size", BurrowBedUI.SMALL)
		button.custom_minimum_size.y = 48
		button.pressed.connect(advance.bind(i))
		column.add_child(button)
		_buttons.append(button)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_show_step()


func _fit() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var margin: float = maxf(16.0, (size.x - 1260.0) * 0.5)
	_panel.offset_left = margin
	_panel.offset_right = -margin
	_panel.offset_top = -minf(256.0, size.y / 3.0)
	_panel.offset_bottom = -10.0


func _show_step() -> void:
	if index >= steps.size():
		_closing = true
		_hold = HOLD_S
		_panel.hide()
		return
	_age = 0.0
	var step: Dictionary = steps[index] if _replies.is_empty() else _replies.front()
	if step.has("look"):
		looking.emit(step["look"])
	var answers: Array = step.get("answers", [])
	_speaker.text = step.get("who", BurrowCase.line("visit/you"))
	_words.visible = answers.is_empty()
	_words.text = PlayerText.glue(step.get("line", ""))
	for i: int in _buttons.size():
		var button: Button = _buttons[i]
		button.visible = i == 0 or i < answers.size()
		if button.visible:
			button.text = BurrowCase.line("visit/go") if answers.is_empty() else answers[i]["say"]
	_buttons[0].grab_focus()


func _process(delta: float) -> void:
	_age += delta
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			close()


func advance(choice: int) -> void:
	if _closing or _age < WAIT_S:
		return
	if not _replies.is_empty():
		_replies.pop_front()
	elif steps[index].has("answers"):
		_replies = steps[index]["answers"][choice]["then"].duplicate(true)
	if _replies.is_empty():
		index += 1
	_show_step()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	# A playtest note may be written over the talk.
	if PlaytestNotes.is_open() or (event is InputEventKey and event.physical_keycode == KEY_F11):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event is InputEventJoypadMotion:
		# A held stick sends many events, on both axes. Each push moves the focus once.
		if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			return
		var held: bool = absf(event.axis_value) >= 0.5
		if held == _pushed.get(event.axis, false):
			return
		_pushed[event.axis] = held
		if not held or _pushed.values().count(true) > 1:
			return  # Let go, or a second axis joining the same push.
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focus: int = maxi(0, PadPlace.button_index(_buttons, get_viewport().gui_get_focus_owner()))
	var count: int = _buttons.size() if _buttons[1].visible else 1
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		_buttons[posmod(focus - 1, count)].grab_focus()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		_buttons[(focus + 1) % count].grab_focus()
	elif event.is_action_pressed(&"ui_accept"):
		advance(focus)


func close() -> void:
	_closing = true
	queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if not is_instance_valid(_focus_before) or not _focus_before.is_inside_tree() or not _focus_before.is_visible_in_tree():
		return
	if PlaytestNotes.is_open():
		PlaytestNotes.return_focus_to(_focus_before)
	else:
		_focus_before.grab_focus()
