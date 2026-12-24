class_name SideCardUI
extends CanvasLayer
## describe(row) returns {title, lines, readings: [{name, value, unit}]}.
## Add unit for a number or choices: {argument: caption} and action (default side_choose).

var quest: String
var describe: Callable
var _shell: FieldPanel
var _scroll := ScrollContainer.new()
var _lines: VBoxContainer
var _actions: VBoxContainer
var _stops: Array[Control] = []
var _close: Button
var _again: Button
var _number: LineEdit
var _busy: bool = false
var _hold_until: int = 0
var _shown: Array = []
var _said: Array = []  # The lines this page shows, as printed.
var _pushed: Dictionary[int, int] = {}
var _blocked: bool
var _before: Control

static func open_for(parent: Node, id: String, make_card: Callable) -> void:
	if QuestsUI.other_panel_open(parent.get_tree()):
		return
	var page := SideCardUI.new()
	page.quest = id
	page.describe = make_card
	parent.add_child(page)

func _ready() -> void:
	layer = 90
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	_shell = FieldPanel.build(host, "", 960.0, true)
	_shell.title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shell.body.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	var column := FieldPanel.stack(FieldPanel.ring_room(_scroll), 14)
	_lines = FieldPanel.stack(column, 8)
	_actions = FieldPanel.stack(column, 8)
	_close = _shell.close_key(SideCase.words("close"), queue_free)
	get_viewport().size_changed.connect(_fit)
	GameState.side_changed.connect(_refresh)
	_fit()
	_refresh()

func _fit() -> void:
	var size: Vector2 = get_viewport().get_visible_rect().size
	_shell.panel.custom_minimum_size.x = minf(1040.0, size.x - 32.0)
	_scroll.custom_minimum_size.y = minf(540.0, size.y - 320.0)

func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()

func _button(parent: Control, text: String, press: Callable) -> void:
	var button: Button = ScopeTheme.button(PlayerText.glue(text), 22)
	button.custom_minimum_size = Vector2(58, 50)
	button.pressed.connect(press)
	parent.add_child(button)
	_stops.append(button)

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[quest]
	var card: Dictionary = describe.call(row.duplicate())
	_shell.title.text = PlayerText.glue(card.title)
	var lines: Array = []
	for line: String in card.get("lines", []):
		lines.append(PlayerText.glue(line))
	for reading: Dictionary in card.get("readings", []):
		lines.append(PlayerText.glue(SideCase.words("reading").format(reading)))
	_said = lines
	FieldPanel.set_lines(_lines, lines, "", 22)
	var choices: Dictionary = card.get("choices", {})
	var action: StringName = card.get("action", &"side_choose")
	var again: String = card.get("again", "")
	var shown: Array = [row.stage, action, choices, card.get("unit"), again]
	if again != "":
		shown.append(row)
	if shown == _shown:
		return  # Keep the player's number while friends take readings.
	if not _shown.is_empty():
		# A friend can advance the card while our last hint is still visible.
		if _shown[0] != row.stage:
			_shell.note.text = ""
		_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	_shown = shown.duplicate(true)
	_stops = [_close]
	if again != "" or _again != null:
		_shell.note.text = ""
		_number = null
		if _again == null:
			_again = _shell.key(again, func() -> void: _scroll.scroll_vertical = 0)
			_shell.footer.move_child(_again, _close.get_index())
		_again.visible = again != ""
		if _again.visible:
			_again.text = again
			_stops.append(_again)
			_scroll.scroll_vertical = 0
	_stops.back().grab_focus()
	for child: Node in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if card.has("unit"):
		var entry := FieldPanel.side_by_side(_actions)
		_number = LineEdit.new()
		_number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(_number)
		_stops.append(_number)
		var unit := ScopeTheme.label(PlayerText.glue(card.unit), ScopeTheme.TEAL, 24)
		unit.autowrap_mode = TextServer.AUTOWRAP_OFF  # A label that wraps asks for no width in a row.
		entry.add_child(unit)
		var pad := HFlowContainer.new()
		_actions.add_child(pad)
		for digit: String in "1234567890.-":
			_button(pad, digit, func() -> void: _number.text += digit)
		_button(pad, SideCase.words("clear"), _number.clear)
		_button(_actions, SideCase.words("answer"), _answer)
	elif action in [&"side_step", &"side_read", &"side_answer", &"side_choose"]:
		for arg: Variant in choices:
			_button(_actions, choices[arg], _send.bind(action, arg))

func _answer() -> void:
	var text: String = _number.text.strip_edges()
	if not text.is_valid_float() or not is_finite(text.to_float()):
		_shell.note.text = SideCase.words("number")
		return
	_send(&"side_answer", text.to_float())

func _send(action: StringName, arg: Variant) -> void:
	if _busy or is_queued_for_deletion() or Time.get_ticks_msec() < _hold_until:
		if _again != null and _again.visible and not is_queued_for_deletion():
			_again.grab_focus()
		return
	_busy = true
	var answer: Variant = await FarmCommands.request(action, [quest, arg])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	# The farm's news can redraw this page before the reply arrives (always, for the host).
	# The reply still belongs to whoever pressed, less any line the new page already says.
	var said: String = PlayerText.glue(WellUI.said_by(answer))
	if _again != null:
		for line: String in _said:
			said = said.replace(line, "") if line != "" else said
	_shell.note.text = said.strip_edges()
	_hold_until = Time.get_ticks_msec() + ElevatorMissingUI.HOLD_MS
	(_again if _again != null and _again.visible else _close).grab_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		get_viewport().set_input_as_handled()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var previous: bool = event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev")
	var next: bool = event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next")
	var pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
	if not focused is LineEdit or pad:
		previous = previous or event.is_action_pressed(&"ui_left")
		next = next or event.is_action_pressed(&"ui_right")
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif next or previous:
		var direction: int = 1 if next else -1
		# With only footer buttons left, up and down still need to reach the
		# last lines. Left, right and Tab keep moving between the buttons.
		var scroll := _again != null and _stops.size() == 2 and _scroll.get_v_scroll_bar().visible \
			and (event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_down"))
		if _stops.size() == 1 or scroll:
			_scroll.scroll_vertical += direction * 80
		else:
			_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops:
		if focused is LineEdit:
			_answer()
		elif focused != _close or Time.get_ticks_msec() >= _hold_until:
			(focused as Button).pressed.emit()
	elif focused is LineEdit and not pad:
		return
	get_viewport().set_input_as_handled()

## A stick sends many events for one push. Only the first one moves the focus.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	var way: int = held
	if absf(motion.axis_value) < DialUI.STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= DialUI.STICK_PUSH:
		way = signi(int(signf(motion.axis_value)))
	_pushed[motion.axis] = way
	return way != 0 and way != held

func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
