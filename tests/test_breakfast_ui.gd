extends RefCounted
## Play through Ondine's actual topics and Pim's console in each canvas size.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case := preload("res://tests/test_breakfast.gd")
var _helper := StateHelper.new()
var _tree: SceneTree
var _holder: Button
var _screen: BreakfastUI
var _problems: Array[String] = []


func _stand(crew: String) -> void:
	var at := SecondCase.spot(crew)
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0, at.y))


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	_tree.root.push_input(event)


func _tab(shift: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.shift_pressed = shift
	event.pressed = true
	_tree.root.push_input(event)


func _pad(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	_tree.root.push_input(event)


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = button.global_position + button.size * Vector2(0.5, 0.25)
	event.global_position = event.position
	var move := InputEventMouseMotion.new()
	move.position = event.position
	move.global_position = event.position
	_tree.root.push_input(move, true)
	event.pressed = true
	_tree.root.push_input(event, true)
	event.pressed = false
	_tree.root.push_input(event, true)


func _frames() -> void:
	for i: int in 4:
		await _tree.process_frame


func _fits() -> void:
	await _frames()
	var panel := _screen._panel.get_global_rect()
	if not _tree.root.get_visible_rect().grow(1).encloses(panel):
		_problems.append("Panel %s outside %s at %s" % [panel, _tree.root.get_visible_rect(), GameState.breakfast_stage])
	var seen: Array[Rect2] = []
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var rect := control.get_global_rect()
		var words: String = control.get("text")
		if words.is_empty():
			continue
		if not panel.grow(1).encloses(rect) or control.get_combined_minimum_size().x > rect.size.x + 1 \
				or control.get_combined_minimum_size().y > rect.size.y + 1 or words.contains(PlayerText.TAG):
			_problems.append("Clipped or unclean text: " + words)
		for other: Rect2 in seen:
			if other.intersects(rect):
				_problems.append("Overlap at " + words)
		seen.append(rect)


func _talk(key: String) -> void:
	_stand("ondine")
	if not ConversationUI.open_for(_holder, "ondine"):
		_problems.append("Ondine wouldn't talk.")
		return
	var talk := _tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
	await _frames()
	var topic := _helper._find_button(talk, BreakfastCase.line(key))
	var why := await _helper._press(topic)
	if why != "":
		_problems.append(why)
	talk.free()


func _play(by_pad: bool) -> String:
	GameState.second_state = SecondCase.clean()
	GameState.second_state.met.assign(SecondCase.CREW)
	GameState.second_state.done = true
	GameState.breakfast_stage = ""
	Case.offer(GameState)
	await _talk("talk")
	_stand("pim")
	if not BreakfastUI.open_for(_holder):
		return "The log did not open at Pim."
	_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
	if not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		return "The galley log didn't block the farm."
	await _fits()
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)
	await _fits()
	if GameState.breakfast_stage != "read_one" or _screen._readings[1].visible:
		return "Expected just the first signal."
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)
	await _fits()
	if not _screen._answers.visible or not _screen._readings[1].text.contains(SP811.number(88787, 0)):
		return "The log didn't show the spare count."
	_click(_screen._dials[0].keys[4])
	if _screen._dials[0].answer() != 1.0:
		return "Clicking a wheel did not turn it. Wheel %s, panel %s, viewport %s." % [_screen._dials[0].keys[4].get_global_rect(), _screen._panel.get_global_rect(), _tree.root.get_visible_rect()]
	_screen._check.pressed.emit()
	await _fits()
	if _screen._message.text != BreakfastCase.hint(1, 0):
		return "Missing answer-specific hint: " + _screen._message.text
	if by_pad:
		for digits: Array in [[2, 3, 7, 5], [0, 0, 1, 2]]:
			for digit: int in digits:
				_pad(JOY_BUTTON_DPAD_RIGHT)
				for i: int in digit:
					_pad(JOY_BUTTON_DPAD_UP)
			_pad(JOY_BUTTON_A)
		_pad(JOY_BUTTON_A)
	else:
		for code: Key in [KEY_2, KEY_3, KEY_7, KEY_5, KEY_ENTER, KEY_1, KEY_2, KEY_ENTER, KEY_ENTER]:
			_key(code)
	await _fits()
	if GameState.breakfast_stage != "solved" or _screen._message.text != BreakfastCase.verdict():
		return "Could not solve: %s, %s" % [_screen._dials[0].answer(), _screen._dials[1].answer()]
	if by_pad:
		_pad(JOY_BUTTON_B)
	else:
		_key(KEY_ESCAPE)
	await _frames()
	if is_instance_valid(_screen) or not _holder.has_focus():
		return "Cancel didn't restore focus."
	var ship := QuillShip.build()
	_tree.root.add_child(ship)
	await _talk("tell")
	if GameState.breakfast_stage != "told" or not ship._sign.text.contains(GameClock.format_now().right(5)):
		_problems.append("No colony time at the ship.")
	ship.free()
	return "\n".join(_problems)


func _run(by_pad: bool) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var scale := _tree.root.content_scale_factor
	var old_out := CoopWalkers.out.duplicate(true)
	var old_block := RoverController.input_blocked
	var old_waits := GameClock.morning_waits
	GameClock.morning_waits = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_problems.clear()
	var why := ""
	for size: float in [1.0, 1.15, 1.25]:
		_tree.root.content_scale_factor = size
		_holder.grab_focus()
		why = await _helper._with_state(_play.bind(by_pad))
		if is_instance_valid(_screen):
			_screen.free()
		if why != "":
			why = "At %s: %s" % [size, why]
			break
	_tree.root.content_scale_factor = scale
	_holder.free()
	CoopWalkers.out = old_out
	RoverController.input_blocked = old_block
	GameClock.morning_waits = old_waits
	return why


func test_keyboard_and_mouse_at_all_sizes() -> String:
	return await _run(false)


func test_pad_at_all_sizes() -> String:
	return await _run(true)


signal host_replied(reply: Dictionary)


func test_guest_waits_for_the_host_and_follows_friends() -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out := CoopWalkers.out.duplicate(true)
	var remote := FarmCommands.remote
	var result := await _helper._with_state(func() -> String:
		Case.offer(GameState)
		GameState.breakfast_stage = "read_two"
		_stand("pim")
		var requests := []
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			requests.append([action, args])
			return await host_replied
		FarmCommands.guest = true
		if not BreakfastUI.open_for(_tree.root):
			return "The guest could not see the log."
		_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		_screen._check.pressed.emit()
		_screen._check.pressed.emit()
		GameState.curios_changed.emit()
		var locked := _screen._check.disabled
		host_replied.emit({"ok": true, "line": BreakfastCase.hint(0, 0)})
		var unchanged := GameState.breakfast_stage == "read_two" and _screen._message.text == BreakfastCase.hint(0, 0)
		GameState.breakfast_stage = "solved"
		GameState.breakfast_changed.emit()
		GameClock.elapsed_days += 1
		GameClock.guest_time_shown.emit()
		var followed := not _screen._answers.visible and _screen._message.text == BreakfastCase.verdict()
		_screen.free()
		if not locked or requests != [[&"breakfast_answer", [0.0, 0.0]]] or not unchanged or not followed:
			return "A guest must wait for one answer and follow the farm. %s" % [requests]
		return "")
	FarmCommands.remote = remote
	CoopWalkers.out = old_out
	return result


func test_shift_tab_moves_back_one() -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out := CoopWalkers.out.duplicate(true)
	var old_block := RoverController.input_blocked
	_holder = Button.new()
	_tree.root.add_child(_holder)
	var result := await _helper._with_state(func() -> String:
		Case.offer(GameState)
		GameState.breakfast_stage = "read_two"
		_stand("pim")
		if not BreakfastUI.open_for(_holder):
			return "The log did not open."
		_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		if _screen._stops.size() < 3:
			return "The log has nowhere to move."
		_screen._stops[1].grab_focus()
		_tab(true)
		if _tree.root.gui_get_focus_owner() != _screen._stops[0]:
			return "Shift+Tab did not move back one."
		_screen._stops[1].grab_focus()
		_tab(false)
		if _tree.root.gui_get_focus_owner() != _screen._stops[2]:
			return "Tab did not move forward one."
		_screen.free()
		return "")
	_holder.free()
	CoopWalkers.out = old_out
	RoverController.input_blocked = old_block
	return result
