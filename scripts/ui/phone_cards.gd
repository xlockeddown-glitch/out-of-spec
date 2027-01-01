extends CanvasLayer

var stops: Array[Button] = []
var reset: Button
var _before: Control
var _blocked: bool
var _held: bool
var _closing: bool


func _ready() -> void:
	add_to_group(&"phone_page")
	process_mode = PROCESS_MODE_ALWAYS
	layer = 90
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	var shell: FieldPanel = FieldPanel.build(host, "PHONE", 720, true, &"phone", PaperTheme.BLUE)
	PaperTheme.paint(shell.body, PaperTheme.BLUE)
	for id: String in GameSettings.PHONE_CARDS:
		var button: Button = FieldPanel.row_key("")
		shell.body.add_child(button)
		button.disabled = id == "clock"
		if not button.disabled:
			stops.append(button)
			button.pressed.connect(_pick.bind(id))
		button.set_meta("card", id)
		_name_card(button)
	shell.note.text = "Warnings and choices still show."
	reset = shell.key("As it came", _restore)
	stops.append(reset)
	stops.append(shell.close_key("CLOSE", _close))
	stops[0].grab_focus()
	# A stick already pushed when this opens has to come back to rest before it steps.
	for pad: int in Pads.connected():
		if absf(Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)) >= DialUI.STICK_REST:
			_held = true


## Closing twice in one frame (cancel and the CLOSE key) must restore things once.
func _close() -> void:
	if _closing:
		return
	_closing = true
	remove_from_group(&"phone_page")
	queue_free()


func _name_card(button: Button) -> void:
	var id: String = button.get_meta("card")
	button.text = GameSettings.PHONE_CARDS[id] + "    " + ("Always on" if button.disabled else "On" if GameSettings.phone_card(id) else "Off")
	PaperTheme.tint(button, PaperTheme.GREEN if GameSettings.phone_card(id) else NotebookPaper.PAPER, 14.0, 14.0)


func _pick(id: String) -> void:
	GameSettings.set_phone_card(id, not GameSettings.phone_card(id))
	_refresh()


func _restore() -> void:
	GameSettings.reset_phone_cards()
	_refresh()


func _refresh() -> void:
	for key: Button in stops:
		if key.has_meta("card"): _name_card(key)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse or Controls.for_notes(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	var at: int = stops.find(get_viewport().gui_get_focus_owner() as Button)
	if event is InputEventJoypadMotion:
		# The stick steps once per push: out past STICK_PUSH, and back under STICK_REST to go again.
		if event.axis != JOY_AXIS_LEFT_Y: return
		var lean: float = absf(event.axis_value)
		if lean < DialUI.STICK_REST:
			_held = false
		elif lean >= DialUI.STICK_PUSH and not _held:
			_held = true
			stops[posmod(at + (1 if event.axis_value > 0.0 else -1), stops.size())].grab_focus()
		return
	if event.is_action_pressed(&"ui_cancel"):
		_close()
	elif event.is_action_pressed(&"ui_accept") and at >= 0:
		stops[at].pressed.emit()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next", false, true) or event.is_action_pressed(&"ui_right"):
		stops[posmod(at + 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left"):
		stops[posmod(at - 1, stops.size())].grab_focus()


func _exit_tree() -> void:
	# Only hand the rover back if nobody else has since: a pause closing underneath keeps its own say.
	# An open pause screen needs the block only while others are connected, which may have
	# changed since this opened.
	if RoverController.input_blocked:
		RoverController.input_blocked = _blocked
		for node: Node in get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
			if node is PauseUI and node.visible:
				RoverController.input_blocked = not PauseUI.is_alone()
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
