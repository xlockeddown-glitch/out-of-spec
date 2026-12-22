extends RefCounted
## The clock console by Ballast (slice 408): the readings, the asks and the workings.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 408
const LOGICAL := Vector2i(1920, 1080)
const HERE: Vector2 = SecondCase.LANDING + Vector2(0.5, 5.0)  # a step in front of Ballast

var _tree: SceneTree
var _holder: Button
var _screen: ClockUI
var _problems: Array[String] = []
var _helper := StateHelper.new()
var _asked: Array = []


func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_out: Dictionary = CoopWalkers.out.duplicate(true)
	var old_remote: Callable = FarmCommands.remote
	var old_guest: bool = FarmCommands.guest
	var old_block: bool = RoverController.input_blocked
	var was_guest: bool = CoopWalkers._was_guest
	CoopWalkers._was_guest = false
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	_asked.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameState.world_seed = SEED
		GameState.second_secret = SecondCase.draw_secret(SEED)
		GameState.second_state = SecondCase.clean()
		GameState.second_state.met = SecondCase.CREW.duplicate()
		GameState.quest_state[SecondCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 9.0)
		_stand(HERE)
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	CoopWalkers.out = old_out
	CoopWalkers._was_guest = was_guest
	FarmCommands.remote = old_remote
	FarmCommands.guest = old_guest
	RoverController.input_blocked = old_block
	return result


func _stand(at: Vector2) -> void:
	CoopWalkers.stand(GameState.local_player_id, Vector3(at.x, 0.0, at.y))


func _open() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not ClockUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [ClockUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(ClockUI.GROUP) as ClockUI
	if _screen == null:
		_screen = ClockUI.new()
		_tree.root.add_child(_screen)


func _button(key: String) -> Button:
	for node: Node in _screen.find_children("*", "Button", true, false):
		if str(node.get_meta(&"station_key", "")) == key and not node.is_queued_for_deletion():
			return node as Button
	return null


func _press(key: String) -> void:
	var button: Button = _button(key)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + key)
		return
	button.grab_focus()
	button.pressed.emit()


func _all_text() -> String:
	var said: PackedStringArray = []
	for node: Node in _screen.find_children("*", "", true, false):
		if node is Label:
			said.append((node as Label).text)
		elif node is Button:
			said.append((node as Button).text)
	return "\n".join(said)


func _shows(text: String) -> bool:
	return _all_text().contains(PlayerText.glue(text))


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	_tree.root.push_input(key)


func _pad(button: JoyButton) -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = button
	pad.pressed = true
	_tree.root.push_input(pad)


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree.process_frame


## Puts the console where a player has got to: so many raw ticks, the ping, a miss, the end.
func _at(ticks: int, summary: bool = false, pinged: bool = false, miss: String = "", done: bool = false) -> void:
	var secret: Dictionary = SecondCase.draw_secret(SEED)
	var state: Dictionary = SecondCase.clean()
	state.met = SecondCase.CREW.duplicate()
	for i: int in ticks:
		(state.ticks as Array).append(SecondCase.tick_of(secret, i))
	if summary:
		state.summary = SecondCase.summary_of(secret)
	state.pinged = pinged
	state.miss = miss
	state.tries = (1 if miss != "" else 0) + (1 if done else 0)
	state.done = done
	GameState.second_state = state


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	if SecondCase.problem(GameState.second_state) != "":
		_problems.append("The test's own state is off: " + SecondCase.problem(GameState.second_state))
	_open()
	ClockUI.open_for(_holder)
	if _tree.get_nodes_in_group(ClockUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _shows(SecondCase.verdict(GameState.second_state)) or _button("ask_tick") == null or not _button("ask_summary").has_focus():
		_problems.append("With nothing read the console explains itself and starts on its first ask.")
	if _button("pick_half") != null or not _shows(SecondCase.line("ui_no_answer")):
		_problems.append("There is nothing to tell the captain before anything is read.")
	_key(KEY_ESCAPE)
	await _frames()
	if is_instance_valid(_screen) or RoverController.input_blocked or not _holder.has_focus():
		_problems.append("Escape should close it and give the focus back.")
	_open()
	_pad(JOY_BUTTON_B)
	await _frames()
	if is_instance_valid(_screen):
		_problems.append("B should close it.")
	_open()
	_stand(SecondCase.spot(SecondCase.CLOCK_KEEPER) + Vector2(0.0, SecondCase.REACH_M + ClockUI.REACH_SLACK + 1.0))
	await _frames()
	if is_instance_valid(_screen) or ClockUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	CoopWalkers.out.erase(GameState.local_player_id)
	if ClockUI.open_for(_holder) or ClockUI.reach_problem() != SecondCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(HERE)
	GameState.second_state.met = ["ondine"]
	if ClockUI.open_for(_holder) or ClockUI.reach_problem() != SecondCase.line("meet_first"):
		_problems.append("It should not open before all three are met.")
	GameState.quest_state.erase(SecondCase.QUEST_ID)
	if ClockUI.open_for(_holder) or ClockUI.reach_problem() != SecondCase.line("not_asked"):
		_problems.append("It should not open before the ship lands.")


func test_the_whole_case_by_keyboard_and_pad() -> String:
	return await _run(_answering)


func _go(key: String, by_pad: bool) -> void:
	for i: int in 14:
		var focused: Control = _tree.root.gui_get_focus_owner()
		if focused != null and str(focused.get_meta(&"station_key", "")) == key:
			if by_pad:
				_pad(JOY_BUTTON_A)
			else:
				_key(KEY_ENTER)
			await _frames()
			return
		if by_pad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_key(KEY_DOWN)
	_problems.append("Couldn't step to " + key)


func _answering() -> void:
	_open()
	await _go("ask_summary", false)
	if float(GameState.second_state.summary) <= 0.0 or _button("ask_summary") != null or not _shows(SecondCase.view(GameState).summary):
		_problems.append("Enter on the first ask should show Ballast's figure, once.")
	for i: int in SecondCase.TICKS:
		await _go("ask_tick", i % 2 == 1)
		if _tree.root.gui_get_focus_owner() == null or not _screen.is_ancestor_of(_tree.root.gui_get_focus_owner()):
			_problems.append("The focus left the console after tick %d." % (i + 1))
	if GameState.second_stage != "ticked" or _button("ask_tick") != null or not _shows(SecondCase.view(GameState).mean):
		_problems.append("Five ticks should show their mean and take the tick button away: %s" % GameState.second_stage)
	if _button("pick_none") == null or _button("pick_half") != null or _button("pick_whole") != null:
		_problems.append("Before the ping, only the mean as read and Ballast's figure can be told.")
	var before: float = GameClock.elapsed_days
	await _go("pick_none", false)
	var cost: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
	if GameState.second_state.miss != "none" or absf(cost - SecondCase.WRONG_HOURS) > 0.001 or GameState.second_state.done:
		_problems.append("Skipping the travel time should cost half an hour and end nothing: %.3f h" % cost)
	if not _shows(SecondCase.miss_line(GameState.second_state, "none")) or not _shows(SP811.number(30.0, 0) + " m"):
		_problems.append("The console should say what the skipped travel time looks like: about 30 m.")
	await _go("ask_ping", true)
	if GameState.second_stage != "pinged" or not _shows(SecondCase.view(GameState).ping) or _button("pick_whole") == null:
		_problems.append("The ping should show and open both ways of taking it off.")
	await _go("pick_half", true)
	if not GameState.second_state.done or GameState.second_stage != "done" or not _shows(SecondCase.verdict(GameState.second_state)):
		_problems.append("Half the ping should end the case and say so.")
	if not _screen._close.has_focus() or _screen._stops.size() != 1:
		_problems.append("With the case closed only Close is left, and it has the focus.")
	if not _shows("(%s ± %s) s" % [SP811.number(0.01), SP811.number(0.01)]):
		_problems.append("The answer should read (0.01 ± 0.01) s: " + SecondCase.verdict(GameState.second_state))


func test_the_console_never_says_which_map_is_wrong() -> String:
	return await _run(_neutral)


func _neutral() -> void:
	var seen: Array[String] = []
	_open()
	for step: Array in [[0, false, false, "", false], [0, true, false, "", false], [3, true, false, "", false], [5, true, false, "", false],
			[5, true, false, "summary", false], [5, true, false, "none", false], [5, true, true, "whole", false], [5, true, true, "", true]]:
		_at(step[0], step[1], step[2], step[3], step[4])
		GameState.second_changed.emit()
		seen.append(_all_text())
	for text: String in seen:
		for word: String in ["colony is", "colony's", "off by", "wrong place", "your map", "map is wrong", "pins are right", "our map"]:
			if text.to_lower().contains(word):
				_problems.append("The console says '%s'." % word)


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	_at(5, true, true)
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("pick_whole")
	await _frames()
	_press("pick_half")
	await _frames()
	if _asked != [[&"second_answer", ["whole"]], [&"second_answer", ["half"]]]:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or not GameState.second_secret.is_empty() or GameState.second_state.done:
		_problems.append("The guest should see the host's reply, draw no secret and decide nothing.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_busy)


func _busy() -> void:
	_at(2)
	FarmCommands.guest = true
	GameState.second_secret = {}
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("ask_tick")
	if not _screen._busy:
		_problems.append("The console should wait for the host.")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("ask_tick").disabled:
		_problems.append("The console should be free once the host answers.")


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws a 1920x1080 layout and stretches it to the window.
	for window: Vector2i in [Vector2i(1280, 720), LOGICAL]:
		for step: Array in [[0, false, false, "", false], [3, true, false, "", false], [5, true, false, "none", false],
				[5, true, true, "whole", false], [5, true, true, "", true]]:
			_at(step[0], step[1], step[2], step[3], step[4])
			var viewport := SubViewport.new()
			viewport.size = window
			viewport.size_2d_override = LOGICAL
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := ClockUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = SecondCase.miss_line(GameState.second_state, "whole") if step[0] == 5 else SecondCase.line("too_far")
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [step, window, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: ClockUI, viewport: SubViewport) -> String:
	var panel: Rect2 = screen._panel.get_global_rect()
	if not Rect2(Vector2.ZERO, viewport.get_visible_rect().size).encloses(panel):
		return "the panel %s is off the screen" % panel
	var notes: Control = screen._side.get_child(0) as Control
	for control: Control in screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var scrolls: bool = screen._side.is_ancestor_of(control)
		var home: Rect2 = notes.get_global_rect() if scrolls else panel
		if not home.grow(1.0).encloses(control.get_global_rect()):
			return "'%s' sits outside its place" % control.get(&"text")
		if control.get_combined_minimum_size().y > control.size.y + 0.5 or control.get_combined_minimum_size().x > control.size.x + 0.5:
			return "'%s' is cut" % control.get(&"text")
	var bar: VScrollBar = screen._side.get_v_scroll_bar()
	if notes.size.y > screen._side.size.y + 0.5:
		screen._go_to(screen._close)
		if bar.value + bar.page < notes.size.y - 1.0:
			return "Close should scroll to the end of the notes: %s of %s" % [bar.value + bar.page, notes.size.y]
	if notes.size.x > screen._side.size.x + 0.5:
		return "the notes are wider than their place"
	return ""
