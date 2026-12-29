class_name OfferSheet
extends ColorRect
## Shared paper and input for the two lists at Bram's bay.

var sheet := PaperPanel.new()
var message: Label = PaperPanel.label("", 20)
var scroll := ScrollContainer.new()
var rows := VBoxContainer.new()
var dismiss: Button = PaperPanel.button("CLOSE", close)
var busy: bool = false
var hint: String = ""
var visit: int = 0
var _book: int = 0
var _before: Control
var _blocked: bool
var _held: Dictionary[int, int] = {}
var _elapsed: float = 0.0
var _shown: Array[Dictionary] = []
var _uncertain: Dictionary[String, String] = {}
## What each unanswered row asked and what the farm looked like then (see _mark).
var _unknown: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	hide()
	color = PaperPanel.SHADE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_to_group(QuestsUI.MODAL_GROUP)
	add_child(sheet)
	sheet.title.size.x = 280
	message.size.x = 600
	for key: Button in sheet.footer.get_children():
		key.size.x = 180
	message.focus_mode = FOCUS_ALL
	message.add_theme_stylebox_override(&"normal", ScopeTheme.box(PaperPanel.PAPER, PaperPanel.PAPER, 0, 0, 9))
	PaperPanel.ring_inside(message)
	sheet.body.add_child(message)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	sheet.body.add_child(scroll)
	rows.add_theme_constant_override(&"separation", 14)
	FieldPanel.ring_room(scroll).add_child(rows)
	sheet.footer.add_child(dismiss)
	sheet.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	resized.connect(_fit)
	GameState.farm_loaded.connect(_reset)
	CoopSession.lost.connect(_reset)
	CoopSession.session_closed.connect(_reset)
	CoopSession.late_answer.connect(_late)


func _fit() -> void:
	if not visible or not is_inside_tree():
		return
	var extent: Vector2 = get_viewport_rect().size
	extent.x *= FieldPhoneHUD.left_anchor(extent)
	sheet.size = Vector2(880, 632).min(extent - Vector2(24, 24))
	sheet.position = ((extent - sheet.size) * 0.5).floor()


func can_open() -> bool:
	return false


func open() -> bool:
	if visible or not can_open() or SceneSwitcher.swap_pending() or QuestsUI.other_panel_open(get_tree()):
		return false
	_before = get_viewport().gui_get_focus_owner()
	hint = ""
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_held.clear()
	for device: int in Pads.connected():
		for axis: int in 4:
			var value: float = Pads.axis_value(device, axis as JoyAxis)
			if absf(value) >= DialUI.STICK_REST:
				_held[device * 16 + axis] = roundi(signf(value))
	show()
	_fit()
	turn()
	return true


func turn() -> void:
	message.grab_focus()
	scroll.scroll_vertical = 0
	refresh()


func close() -> void:
	if not visible:
		return
	visit += 1
	hint = ""
	hide()
	unblock()
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		if PlaytestNotes.is_open():
			PlaytestNotes.return_focus_to(_before)
		else:
			_before.grab_focus()


## Gives driving back as it was before the sheet opened, also when a game that
## began under the sheet ends after the sheet is gone.
func unblock() -> void:
	RoverController.input_blocked = _blocked


func _exit_tree() -> void:
	close()


func _reset() -> void:
	close()
	_book += 1
	busy = false
	hint = ""
	_uncertain.clear()
	_unknown.clear()


## The things a sale here changes. A row that got no answer opens again once these move.
func _mark() -> Array:
	return [GameState.credits, GameState.crystal_ore, GameState.owned_standards.size(), GameState.has_wide_treads,
		GameState.has_ice_studs, GameState.fuel_can_in_hand(GameState.local_player_id), GameState.wheels_due(), GameState.active_jobs.size(), GameState.job_board.size()]


func _settle() -> void:
	if _unknown.is_empty():
		return
	var now: Array = _mark()
	for id: String in _unknown.keys():
		if _unknown[id].mark != now:
			_uncertain.erase(id)
			_unknown.erase(id)


## The host's real answer to a press that timed out: the row may be pressed again.
func _late(action: StringName, arguments: Array, answer: Variant) -> void:
	for id: String in _unknown.keys():
		var entry: Dictionary = _unknown[id].entry
		# A wheel service may go out with a score, so only its action is compared.
		if entry.action != action or (action != &"service_wheels" and entry.get("args", []) != arguments):
			continue
		_uncertain.erase(id)
		_unknown.erase(id)
		if answer is String:
			_say(entry, answer)
			if visible:
				hint = answer if answer != "" else entry.reply
				refresh()


func _say(entry: Dictionary, answer: String) -> void:
	if answer != "":
		GameState.phone_message.emit(answer)
	elif entry.action == &"service_wheels":
		GameState.phone_message.emit("BRAM: " + str(entry.reply))


func _process(delta: float) -> void:
	if not visible:
		return
	if SceneSwitcher.swap_pending() or not can_open():
		close()
		return
	_elapsed += delta
	if _elapsed >= 0.25 and not Pads.is_mouse_down(MOUSE_BUTTON_LEFT):
		refresh()
	if not PlaytestNotes.is_open():
		scroll.scroll_vertical += roundi(Pads.scroll_axis() * 700.0 * delta)


func refresh() -> void:
	pass


func draw_list(entries: Array[Dictionary], greeting: String) -> void:
	_elapsed = 0.0
	_settle()
	message.text = FarmCommands.WAITING_TEXT if busy else (hint if hint != "" else greeting)
	for button: Button in sheet.footer.get_children():
		button.disabled = busy and button != dismiss
	for entry: Dictionary in entries:
		entry.disabled = busy or entry.get("why", "") != "" or _uncertain.has(entry.id)
	if entries == _shown:
		return
	_shown = entries
	var place: Dictionary = PadPlace.note(rows)
	var offset: int = scroll.scroll_vertical
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 14)
		rows.add_child(row)
		var tag := ColorRect.new()
		tag.custom_minimum_size.x = 12
		tag.color = NotebookSticker.COLOURS[posmod(str(entry.id).hash(), NotebookSticker.COLOURS.size())]
		row.add_child(tag)
		var words: Label = PaperPanel.label(entry.text, 20)
		words.size.x = 400
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _uncertain.has(entry.id):
			words.text += "\n" + _uncertain[entry.id]
		elif entry.get("why", "") != "":
			words.text += "\n" + str(entry.why)
		row.add_child(words)
		if not entry.has("key"):
			continue
		var button: Button = PaperPanel.button(entry.key, choose.bind(entry))
		button.disabled = entry.disabled
		button.size_flags_horizontal = SIZE_FILL
		button.custom_minimum_size.x = 174
		button.size.x = 174
		PadPlace.tag(button, entry.id, true)
		row.add_child(button)
	scroll.follow_focus = false
	PadPlace.put_back(rows, place, message, busy)
	scroll.follow_focus = true
	scroll.scroll_vertical = offset


func choose(_entry: Dictionary) -> void:
	pass


func submit(entry: Dictionary) -> void:
	if busy or not can_open() or entry.disabled:
		return
	var ticket: int = visit
	var book: int = _book
	var before: Array = _mark()
	busy = true
	refresh()
	var answer: String = await send(entry)
	if not is_inside_tree() or book != _book:
		return
	busy = false
	# A missing reply gives no permission to repeat a paid request.
	if answer in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		_uncertain[entry.id] = answer
		_unknown[entry.id] = {"entry": entry, "mark": before}
	_say(entry, answer)
	if visible:
		if ticket == visit:
			hint = answer if answer != "" else entry.reply
		refresh()


func send(entry: Dictionary) -> String:
	return await FarmCommands.request(entry.action, entry.get("args", []))


func _input(event: InputEvent) -> void:
	if not visible or not sheet.visible or PlaytestNotes.is_typing() or PlaytestNotes.is_open() or event is InputEventMouse:
		return
	if event is InputEventKey and event.physical_keycode == KEY_F11:
		return
	get_viewport().set_input_as_handled()
	if event.is_action_pressed(&"phone_toggle"):
		GameSettings.toggle_phone()
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if event.is_action_pressed(&"ui_page_up", true) or event.is_action_pressed(&"ui_page_down", true):
		scroll.scroll_vertical += int(scroll.size.y) * (-1 if event.is_action(&"ui_page_up") else 1)
		return
	if event is InputEventJoypadMotion:
		var axis: int = event.device * 16 + event.axis
		if absf(event.axis_value) < DialUI.STICK_REST:
			_held.erase(axis)
		var way: int = roundi(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_PUSH or _held.get(axis, 0) == way:
			return
		_held[axis] = way
	var stops: Array[Control] = [message]
	for button: Button in sheet.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			stops.append(button)
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = stops.find(focused)
	if event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
		stops[posmod(index - 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down"):
		stops[(index + 1) % stops.size()].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and index >= 0 and focused is Button and not focused.disabled:
		# A button scrolled out of sight is only shown first: nothing unseen is bought.
		if scroll.is_ancestor_of(focused) and not scroll.get_global_rect().has_point(focused.get_global_rect().get_center()):
			scroll.ensure_control_visible(focused)
		else:
			focused.pressed.emit()
