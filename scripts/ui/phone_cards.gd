extends CanvasLayer

var stops: Array[Button] = []
var reset: Button
var _before: Control
var _blocked: bool
var _held: bool = true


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
	var shell: FieldPanel = FieldPanel.build(host, "PHONE", 720, true)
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
	stops.append(shell.close_key("CLOSE", queue_free))
	stops[0].grab_focus()
	_check_stick.call_deferred()


func _name_card(button: Button) -> void:
	var id: String = button.get_meta("card")
	button.text = GameSettings.PHONE_CARDS[id] + "    " + ("Always on" if button.disabled else "On" if GameSettings.phone_card(id) else "Off")


func _pick(id: String) -> void:
	GameSettings.set_phone_card(id, not GameSettings.phone_card(id))
	_refresh()


func _restore() -> void:
	GameSettings.reset_phone_cards()
	_refresh()


func _refresh() -> void:
	for key: Button in stops:
		if key.has_meta("card"): _name_card(key)


func _check_stick() -> void:
	_held = absf(Input.get_axis(&"ui_up", &"ui_down")) > DialUI.STICK_REST


func _input(event: InputEvent) -> void:
	if event is InputEventMouse or PlaytestNotes.is_typing():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_Y: return
		if absf(event.axis_value) < DialUI.STICK_REST: _held = false
		if _held or absf(event.axis_value) < DialUI.STICK_PUSH: return
		_held = true
	var at: int = stops.find(get_viewport().gui_get_focus_owner() as Button)
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"ui_accept") and at >= 0:
		stops[at].pressed.emit()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_right"):
		stops[posmod(at + 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left"):
		stops[posmod(at - 1, stops.size())].grab_focus()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()
