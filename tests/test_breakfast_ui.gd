extends RefCounted
## Play through Ondine's actual topics and Pim's console in each canvas size.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case := preload("res://tests/test_breakfast.gd")
const Hands := preload("res://tests/test_hand_work.gd")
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


func _work() -> HandWork:
	for node: Node in _screen._answers.get_children():
		if node is HandWork:
			return node
	return null


## Catches the signal with a real press, at the moment the lamp is lit.
func _catch(by_pad: bool) -> void:
	var work := _work()
	_screen._hold_until = 0
	while work.value < work.band().x or work.value > work.band().y:
		work.tick(0.01, false)
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)
	await _fits()


func _turn() -> void:
	_screen._hold_until = 0
	Hands._play(_work())
	await _fits()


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
	_work()._spent = 0.75  # The dot is at the far end, and the lamp is dark.
	_work().tick(0.0, false)
	_work()._pressed()
	if GameState.breakfast_stage != "offered" or _screen._message.text != PlayerText.glue(BreakfastCase.line("signal_low")):
		return "A dark lamp counted."
	await _catch(by_pad)
	if GameState.breakfast_stage != "read_one" or _screen._readings[1].visible:
		return "Expected just the first signal."
	await _catch(by_pad)
	if GameState.breakfast_stage != "read_two" or not _screen._readings[1].text.contains(SP811.number(88787, 0)):
		return "The log didn't show the spare count."
	if not _screen._relay.text.contains(SP811.number(88775, 0)):
		return "Ballast should call the relay's count to somebody alone."
	var ring := _work()
	_screen._hold_until = 0
	ring.tick(1.0, true)
	ring.tick(0.0, false)
	GameState.side_changed.emit()
	if _screen._message.text != PlayerText.glue(BreakfastCase.line("day_low")) or _work() != ring or ring.value <= 0.0:
		return "A ring that is short of the relay should stay where it is."
	await _turn()
	if _screen._turned != 1 or _screen._message.text != PlayerText.glue(BreakfastCase.turned("day")):
		return "The day ring would not turn."
	await _turn()
	if _screen._turned != 2 or _work() != null or _screen._stops.size() < 3:
		return "No question after both screws."
	_screen._stops[1].pressed.emit()
	if GameState.breakfast_stage != "read_two" or _screen._busy:
		return "A press straight after the last job should not answer yet."
	_screen._hold_until = 0
	_click(_screen._stops[0])
	await _fits()
	if _screen._message.text != PlayerText.glue(BreakfastCase.line("wrong") % ["12", "6"]):
		return "The small fault got no reply: " + _screen._message.text
	if by_pad:
		_pad(JOY_BUTTON_DPAD_DOWN)
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_DOWN)
		_key(KEY_ENTER)
	await _fits()
	if GameState.breakfast_stage != "solved" or _screen._message.text != PlayerText.glue(BreakfastCase.verdict()):
		return "Could not solve: " + _screen._message.text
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
	# Without a screen the window is tiny, and the page would grow past its edges.
	var window := _tree.root.size
	_tree.root.size = Vector2i(1920, 1080)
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
	_tree.root.size = window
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
		CoopWalkers.set_process(false)  # There is no real host here to say where everybody walks.
		if not BreakfastUI.open_for(_tree.root):
			return "The guest could not see the log."
		_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		await _turn()
		await _turn()
		if not requests.is_empty():
			return "Turning the spare is not the farm's business: %s" % [requests]
		_screen._hold_until = 0
		_screen._stops[0].pressed.emit()
		_screen._stops[0].pressed.emit()
		GameState.curios_changed.emit()
		var locked := _screen._stops[0].disabled
		host_replied.emit({"ok": true, "line": "Not that one."})
		var unchanged := GameState.breakfast_stage == "read_two" and _screen._message.text == "Not that one."
		GameState.breakfast_stage = "solved"
		GameState.breakfast_changed.emit()
		GameClock.elapsed_days += 1
		GameClock.guest_time_shown.emit()
		var followed := _screen._answers.get_child_count() == 0 and _screen._message.text == PlayerText.glue(BreakfastCase.verdict())
		_screen.free()
		if not locked or requests != [[&"breakfast_answer", [12.0, 2375.0]]] or not unchanged or not followed:
			return "A guest must wait for one answer and follow the farm. %s" % [requests]
		return "")
	FarmCommands.remote = remote
	CoopWalkers.set_process(true)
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
		await _frames()
		_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		await _turn()
		await _turn()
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


## With a friend on the farm the relay's count is at Ballast, and either of the two can read it out there.
## Once the friend has gone Ballast calls it over again.
func test_a_friend_reads_the_relay_at_ballast() -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out := CoopWalkers.out.duplicate(true)
	var old_block := RoverController.input_blocked
	var main := Node.new()
	_tree.root.add_child(main)
	main.set_script(preload("res://scripts/main_farm.gd"))
	var relay := SP811.number(88775, 0)
	var result := await _helper._with_state(func() -> String:
		Case.offer(GameState)
		CoopSession.players.append("pal")
		_stand("ballast")
		for stage: String in ["offered", "read_one", "solved"]:
			GameState.breakfast_stage = stage
			if main._second_target().get("second") == "relay":
				return "Ballast read out the relay at " + stage
		GameState.breakfast_stage = "read_two"
		if main._second_target().get("second") != "relay" or not BreakfastCase.relay_call().contains(relay):
			return "The friend can't read the relay at Ballast."
		_stand("pim")
		if main._second_target().get("second") != "breakfast" or not BreakfastUI.open_for(_tree.root):
			return "The log did not open."
		_screen = _tree.get_first_node_in_group(BreakfastUI.GROUP) as BreakfastUI
		await _frames()
		if _screen._relay.text.contains(relay):
			return "The page gives away what the friend should read."
		var ring := _work()
		CoopSession.players.erase("pal")
		await _frames()
		if not _screen._relay.text.contains(relay) or _work() != ring:
			return "Alone again, and nobody calls the relay."
		_screen.free()
		_stand("ballast")
		return "" if main._second_target().get("second") != "relay" else "Ballast has nobody to read for.")
	CoopSession.players.erase("pal")
	if is_instance_valid(_screen):
		_screen.free()
	main.set_script(null)
	main.free()
	CoopWalkers.out = old_out
	RoverController.input_blocked = old_block
	return result
