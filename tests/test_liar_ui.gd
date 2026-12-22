extends RefCounted
## Ballast's log (slice 456): the page, the readings, the two dials and the choice.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case: GDScript = preload("res://tests/test_liar_case.gd")
const SEED: int = 456
const WINDOW := Vector2i(1280, 720)
## Text size 1.0, and 1.25: the same window drawn as a smaller layout.
const LOGICALS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1536, 864)]
const BY_BALLAST: Vector2 = LiarCase.AT + Vector2(0.6, 0.8)

var _tree: SceneTree
var _holder: Button
var _screen: LiarUI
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
	var old_waits: bool = GameClock.morning_waits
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
		GameState.quest_state[LiarCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		_stand(BY_BALLAST)
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameClock.morning_waits = old_waits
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
	if not LiarUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [LiarUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(LiarUI.GROUP) as LiarUI
	if _screen == null:
		_screen = LiarUI.new()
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
		if node.is_queued_for_deletion():
			continue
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


func _book() -> Dictionary:
	return LiarCase.of(GameState.second_state)


## Puts the log where players have got to, the way the rules would have.
func _at(stage: String, choice: String = "now", miss: String = "", reads: int = 8) -> void:
	var secret: Dictionary = LiarCase.draw_secret(SEED)
	if not FarmCommands.guest:
		GameState.second_secret[LiarCase.KEY] = secret
	var at: int = LiarCase.STAGES.find(stage)
	if at <= 0:
		GameState.second_state.erase(LiarCase.KEY)
		return
	var state: Dictionary = LiarCase.clean()
	state.page = LiarCase.page_of(secret)
	if at >= 2:
		state.count = LiarCase.held(state.page, LiarCase.STATED_M)
		for index: int in reads:
			(state.reads as Array).append(LiarCase.reading(secret, index))
	if at >= 3:
		state.times = snappedf(LiarCase.estimate(state.reads), LiarCase.TIMES_STEP)
	if at >= 4:
		state.factor = float(secret.factor)
	if at >= 5:
		state.choice = choice
		state.day = GameClock.get_day_index()
		state.done = stage == "done"
	state.miss = miss
	state.tries = 1 if miss != "" else 0
	GameState.second_state[LiarCase.KEY] = state
	if LiarCase.problem(state) != "" or LiarCase.stage(GameState.second_state) != stage:
		_problems.append("The test's own '%s' is off: %s" % [stage, LiarCase.problem(state)])


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	_open()
	LiarUI.open_for(_holder)
	if _tree.get_nodes_in_group(LiarUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _shows(LiarCase.line("ui_offer")) or _button("take") == null or not _button("take").has_focus():
		_problems.append("Before the page is handed over the log says what it is, and starts on its one button.")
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
	_stand(LiarCase.AT + Vector2(0.0, LiarCase.REACH_M + LiarUI.REACH_SLACK + 1.0))
	await _frames()
	if is_instance_valid(_screen) or LiarUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	_stand(LiarCase.BOARD_AT)
	if LiarUI.reach_problem() == "" and LiarCase.BOARD_AT.distance_to(LiarCase.AT) > LiarCase.REACH_M:
		_problems.append("The board is no way in until it is up.")
	_at("done", "morning")
	if not LiarUI.open_for(_holder):
		_problems.append("Once it is all out the board opens the log too.")
	_screen = _tree.get_first_node_in_group(LiarUI.GROUP) as LiarUI
	if is_instance_valid(_screen):
		_screen.free()
	_stand(BY_BALLAST)
	CoopWalkers.out.erase(GameState.local_player_id)
	if LiarUI.open_for(_holder) or LiarUI.reach_problem() != LiarCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(BY_BALLAST)
	GameState.quest_state.erase(LiarCase.QUEST_ID)
	if LiarUI.open_for(_holder) or LiarUI.reach_problem() != LiarCase.line("not_asked"):
		_problems.append("It should not open before Ondine asks.")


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


## Turns the dial the focus is on by `clicks`, then tells it.
func _dial(key: String, clicks: int, by_pad: bool) -> void:
	for i: int in 14:
		var focused: Control = _tree.root.gui_get_focus_owner()
		if focused != null and str(focused.get_meta(&"station_key", "")) == key:
			break
		if by_pad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_key(KEY_DOWN)
	for i: int in absi(clicks):
		if by_pad:
			_pad(JOY_BUTTON_DPAD_RIGHT if clicks > 0 else JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_RIGHT if clicks > 0 else KEY_LEFT)
	await _go(key, by_pad)


func test_the_whole_log_by_keyboard_telling_the_captain() -> String:
	return await _run(_playing.bind(false, "now"))


func test_the_whole_log_by_pad_letting_ballast_tell_her() -> String:
	return await _run(_playing.bind(true, "morning"))


func _playing(by_pad: bool, choice: String) -> void:
	_open()
	await _go("take", by_pad)
	var view: Dictionary = LiarCase.view(GameState)
	if GameState.liar_stage != "page" or not _shows(str(view.known_line)) or not _shows(str(view.rows[0].text)) or not _shows(str(view.rows[LiarCase.LINES - 1].text)):
		_problems.append("The page should show the stud and all twenty lines.")
	if _screen.find_child("Page", true, false) == null or _shows(LiarCase.line("ui_gently")) or _button("read") != null:
		_problems.append("The page stage is the page and one question.")
	var real: int = LiarCase.held(_book().page, LiarCase.STATED_M)
	var start: int = LiarCase.LINES / 2
	var before: float = GameClock.elapsed_days
	# All the way up: twenty of twenty, and one click more changes nothing.
	await _dial("count_tell", LiarCase.LINES - start + 1, by_pad)
	if str(_book().miss) != "count_high" or not _shows(LiarCase.line("miss_count_high")) or GameClock.elapsed_days <= before or GameState.liar_stage != "page":
		_problems.append("Twenty of twenty should get the hint and cost a little time: %s" % _screen._message.text)
	await _dial("count_tell", real - LiarCase.LINES, by_pad)
	if GameState.liar_stage != "readings" or not _shows(str(LiarCase.view(GameState).count_line)):
		_problems.append("The right count should be taken and said back: %s" % _screen._message.text)
	if _button("times_tell") != null or _screen.find_child("Reads", true, false) == null:
		_problems.append("There is no answer to give before there are readings.")
	for i: int in LiarCase.READS_MIN:
		await _go("read", by_pad)
	if (_book().reads as Array).size() != LiarCase.READS_MIN or _button("times_tell") == null or not _shows(str(LiarCase.view(GameState).spread_line)):
		_problems.append("Six readings should show their scatter and bring the second dial: %d" % (_book().reads as Array).size())
	var clicks: int = roundi((Case._dialled(GameState) - LiarCase.TIMES_MIN) / LiarCase.TIMES_STEP)
	before = GameClock.elapsed_days
	await _dial("times_tell", -2, by_pad)
	if str(_book().miss) != "times_low" or GameClock.elapsed_days <= before or GameState.liar_stage != "readings":
		_problems.append("The dial's lowest click should be too low, and say so.")
	await _dial("times_tell", clicks, by_pad)
	if GameState.liar_stage != "found" or not _shows(str(LiarCase.view(GameState).times_line)) or _button("read") != null:
		_problems.append("The right number of times should be taken: %s" % _screen._message.text)
	if _shows(LiarCase.line("ballast_why")):
		_problems.append("Ballast says why only when asked.")
	await _go("gently", by_pad)
	if GameState.liar_stage != "owned" or not _shows(LiarCase.line("ballast_why")) or _button("choose_now") == null or _button("choose_morning") == null:
		_problems.append("Asked gently, Ballast owns up and both roads are offered.")
	if not _shows(LiarCase.line("ui_choice_note")):
		_problems.append("The choice should say neither road is wrong.")
	await _go("choose_" + choice, by_pad)
	if str(_book().choice) != choice or _button("choose_now") != null or _screen._stops != [_screen._close]:
		_problems.append("Once chosen there is nothing left to press but Close.")
	if choice == "morning":
		if GameState.liar_stage != "waiting" or not _shows(LiarCase.line("ui_waiting")):
			_problems.append("The log should say Ballast is practising for the morning.")
		LiarCase.dawn(GameState, GameClock.get_day_index() + 1)
		await _frames()
	view = LiarCase.view(GameState)
	if GameState.liar_stage != "done" or not _shows(LiarCase.line("ui_stays_" + choice)) or not _shows(str(view.today)) or not _shows(str(view.rows[0].text)):
		_problems.append("At the end the log shows the honest page and what stays.")
	if not str(view.rows[0].text).contains(SP811.number(float(view.give), 3)):
		_problems.append("Every line should carry the honest give or take now: %s" % view.rows[0].text)


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("take")
	await _frames()
	_at("page")
	GameState.second_changed.emit()
	await _frames()
	_key(KEY_LEFT)
	_press("count_tell")
	await _frames()
	_at("readings", "now", "", LiarCase.READS_MIN)
	GameState.second_changed.emit()
	await _frames()
	_press("read")
	await _frames()
	_button("times_tell").grab_focus()
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_press("times_tell")
	await _frames()
	_at("found")
	GameState.second_changed.emit()
	await _frames()
	_press("gently")
	await _frames()
	_at("owned")
	GameState.second_changed.emit()
	await _frames()
	_press("choose_morning")
	await _frames()
	var want: Array = [[&"liar_take", []], [&"liar_count", [LiarCase.LINES / 2 - 1]], [&"liar_read", []], [&"liar_factor", [LiarCase.TIMES_MIN + 2 * LiarCase.TIMES_STEP]],
			[&"liar_ask", []], [&"liar_choose", ["morning"]]]
	if _asked != want:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or not GameState.second_secret.is_empty() or str(_book().choice) != "":
		_problems.append("The guest should see the host's reply, draw no secret and decide nothing.")
	_at("done", "morning")
	GameState.second_changed.emit()
	await _frames()
	if not _shows(LiarCase.line("ui_stays_morning")):
		_problems.append("The guest should see how it ended when the host says so.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_waiting)


func _waiting() -> void:
	FarmCommands.guest = true
	GameState.second_secret = {}
	_at("readings", "now", "", LiarCase.READS_MIN)
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("read")
	if not _screen._busy:
		_problems.append("The log should wait for the host.")
	var shown: String = _button("times_tell").text
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[1].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	if _button("times_tell").text != shown:
		_problems.append("The dial should not turn while waiting.")
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("read").disabled:
		_problems.append("The log should be free once the host answers.")


func test_the_dials_stop_at_their_ends_and_the_side_buttons_work() -> String:
	return await _run(_dials)


func _dials() -> void:
	_at("readings", "now", "", LiarCase.READS_MIN)
	_open()
	var main: Button = _button("times_tell")
	for key: String in ["times_less", "times_more"]:
		if _button(key) == null or _button(key) in _screen._stops or _button(key).focus_mode != Control.FOCUS_NONE:
			_problems.append("%s is for the mouse: left and right do the same from the dial." % key)
	var low: String = main.text
	_button("times_less").pressed.emit()
	if main.text != low:
		_problems.append("The dial should stop at its low end.")
	var seen: Dictionary = { low: true }
	for i: int in 30:
		_button("times_more").pressed.emit()
		seen[main.text] = true
	var clicks: int = roundi((LiarCase.TIMES_MAX - LiarCase.TIMES_MIN) / LiarCase.TIMES_STEP) + 1
	if seen.size() != clicks or not main.text.contains(SP811.number(LiarCase.TIMES_MAX, 1)):
		_problems.append("The dial should have %d clicks and stop at its high end: %s" % [clicks, main.text])
	if not _shows(LiarCase.line("ui_step_hint")):
		_problems.append("The dial should say how to turn it.")


## One push of a stick and back to the centre, as a pad sends it: a run of small moves.
func _stick(axis: JoyAxis, way: float) -> void:
	for value: float in [0.2, 0.45, 0.62, 0.8, 0.95, 1.0, 1.0, 0.9, 0.7, 0.55, 0.4, 0.2, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = value * way
		_tree.root.push_input(motion)


func _focus_to(key: String) -> void:
	for i: int in 14:
		var focused: Control = _tree.root.gui_get_focus_owner()
		if focused != null and str(focused.get_meta(&"station_key", "")) == key:
			return
		_pad(JOY_BUTTON_DPAD_DOWN)
	_problems.append("Couldn't step to " + key)


func test_one_push_of_the_stick_is_one_click() -> String:
	return await _run(_sticks)


func _sticks() -> void:
	_at("page")
	_open()
	_focus_to("count_tell")
	var start: int = _screen._count
	_stick(JOY_AXIS_LEFT_X, 1.0)
	if _screen._count != start + 1:
		_problems.append("One push right should be one more line, got %d from %d." % [_screen._count, start])
	_stick(JOY_AXIS_LEFT_X, 1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	if _screen._count != start - 1:
		_problems.append("Two pushes right and three left should end one lower, got %d from %d." % [_screen._count, start])
	# Straight through the centre to the other side, with no rest between: two clicks.
	for value: float in [0.7, 1.0, 0.2, -0.7, -1.0, -0.8, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_X
		motion.axis_value = value
		_tree.root.push_input(motion)
	if _screen._count != start - 1:
		_problems.append("Right then left should end where it began, got %d." % (_screen._count - start + 1))
	_at("readings", "now", "", LiarCase.READS_MIN)
	_open()
	_focus_to("times_tell")
	var times: float = _screen._times
	_stick(JOY_AXIS_LEFT_X, 1.0)
	if not is_equal_approx(_screen._times, times + LiarCase.TIMES_STEP):
		_problems.append("One push right should be one click of the times dial, got %s from %s." % [_screen._times, times])
	# Up and down walk the buttons one at a time, and never turn a dial.
	var stops: Array = _screen._stops
	var at: int = stops.find(_tree.root.gui_get_focus_owner())
	_stick(JOY_AXIS_LEFT_Y, 1.0)
	if stops.find(_tree.root.gui_get_focus_owner()) != posmod(at + 1, stops.size()):
		_problems.append("One push down should move on one button.")
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	if stops.find(_tree.root.gui_get_focus_owner()) != at or not is_equal_approx(_screen._times, times + LiarCase.TIMES_STEP):
		_problems.append("One push up should come back one button and leave the dial alone.")


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws one layout and stretches it to the window; a bigger text size
	# is a smaller layout.
	for logical: Vector2i in LOGICALS:
		for step: Array in [["", "now", "", 0], ["page", "now", "", 0], ["page", "now", "count_low", 0], ["readings", "now", "", 0], ["readings", "now", "", 3],
				["readings", "now", "times_high", LiarCase.READS_MAX], ["found", "now", "", LiarCase.READS_MAX], ["owned", "now", "", 8], ["waiting", "morning", "", 8],
				["done", "now", "", 8], ["done", "morning", "", 8]]:
			_at(step[0], step[1], step[2], step[3])
			var viewport := SubViewport.new()
			viewport.size = WINDOW
			viewport.size_2d_override = logical
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := LiarUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = PlayerText.glue(LiarCase.line("reads_first") % SP811.integer(LiarCase.READS_MIN))
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [step, logical, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: LiarUI, viewport: SubViewport) -> String:
	var panel: Rect2 = screen._panel.get_global_rect()
	if not Rect2(Vector2.ZERO, viewport.get_visible_rect().size).encloses(panel):
		return "the panel %s is off the screen" % panel
	var notes: Control = screen._side.get_child(0) as Control
	for child: Node in screen._side.get_children():
		if child is VBoxContainer and not child.is_queued_for_deletion():
			notes = child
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
