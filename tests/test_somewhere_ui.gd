extends RefCounted
## The page of Somewhere to Be (slice 473): the three, the dials, the pick, the stone and the choice.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case: GDScript = preload("res://tests/test_somewhere_case.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const SEED: int = 473
const WINDOW := Vector2i(1280, 720)
## Text sizes 1.0, 1.15 and 1.25: the same window drawn as a smaller layout.
const LOGICALS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1670, 939), Vector2i(1536, 864)]

var _tree: SceneTree
var _holder: Button
var _screen: SomewhereUI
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
		GameState.quest_state[SomewhereCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		_stand(SomewhereCase.spot_at("ondine"))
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
	if not SomewhereUI.open_for(_holder):
		_problems.append("Couldn't open at '%s', panel open %s" % [GameState.somewhere_stage, QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(SomewhereUI.GROUP) as SomewhereUI
	if _screen == null:
		_screen = SomewhereUI.new()
		_tree.root.add_child(_screen)


## Walks to `spot` and opens the page there.
func _visit(spot: String) -> void:
	_stand(SomewhereCase.spot_at(spot))
	_open()
	if _screen.spot != spot:
		_problems.append("Opened at '%s', not '%s'." % [_screen.spot, spot])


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
	return SomewhereCase.of(GameState.second_state)


## Puts the story where players have got to, the way the rules would have.
func _at(stage: String, choice: String = "go", delivered: int = 0) -> void:
	var at: int = SomewhereCase.STAGES.find(stage)
	if at <= 0:
		GameState.second_state.erase(SomewhereCase.KEY)
		return
	var state: Dictionary = SomewhereCase.clean()
	state.talked = true
	if at >= 2:
		for part: String in SomewhereCase.PARTS:
			(state.heard as Array).append(part)
	if at >= 3:
		state.answer = Case._answer()
	if at >= 4:
		state.improve = "stars"
	if at >= 5:
		state.stone = true
	if at >= 6:
		state.choice = choice
		state.day = GameClock.get_day_index()
		state.done = stage == "done"
		state.delivered = delivered
	GameState.second_state[SomewhereCase.KEY] = state
	if SomewhereCase.problem(state) != "" or SomewhereCase.stage(GameState.second_state) != stage:
		_problems.append("The test's own '%s' is off: %s" % [stage, SomewhereCase.problem(state)])


func _focused_key() -> String:
	var focused: Control = _tree.root.gui_get_focus_owner()
	return "" if focused == null else str(focused.get_meta(&"station_key", ""))


func _focus_to(key: String, by_pad: bool) -> void:
	for i: int in 14:
		if _focused_key() == key:
			return
		if by_pad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_key(KEY_DOWN)
	_problems.append("Couldn't step to " + key)


func _go(key: String, by_pad: bool) -> void:
	_focus_to(key, by_pad)
	if _focused_key() != key:
		return
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)
	await _frames()


func _turn(key: String, clicks: int, by_pad: bool) -> void:
	_focus_to(key, by_pad)
	for i: int in absi(clicks):
		if by_pad:
			_pad(JOY_BUTTON_DPAD_RIGHT if clicks > 0 else JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_RIGHT if clicks > 0 else KEY_LEFT)


# --- Tests ------------------------------------------------------------------------

func test_the_clock_gets_e_before_the_log_only_while_needed() -> String:
	return await _run(_at_ballast)


func _at_ballast() -> void:
	var scene: Node = load("res://scripts/main_farm.gd").new()
	GameState.quest_state[LiarCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 2 }
	var log_page := LiarCase.clean()
	log_page.done = true
	GameState.second_state[LiarCase.KEY] = log_page
	_at("talked")
	_stand(LiarCase.AT + Vector2(0.2, 1.0))
	if scene.verb_target().get("somewhere") != "ballast":
		_problems.append("The old log hid Ballast's clock.")
	GameState.somewhere_collect("clock", GameState.local_player_id)
	if scene.verb_target().get("liar") != "log":
		_problems.append("Once collected, the clock should give E back to the log.")
	_at("stone")
	_stand(SomewhereCase.STONE_AT + Vector2(0.5, 1.0))
	if scene.verb_target().get("somewhere") != "stone":
		_problems.append("E should set the stone from beside it.")
	scene.free()


func test_e_at_the_datum_sets_the_stone() -> String:
	return await _run(_by_the_use_key)


## The real farm scene and a real E: the first press sets the stone and says so without a page,
## the next one opens the stone's page.
func _by_the_use_key() -> void:
	var world: ClaimWorld = ClaimWorld.new()
	var saved: Dictionary = world._saved()
	var farm: Node = await world._open_farm()
	_at("stone")
	await world._stand(SomewhereCase.spot_at("stone"))
	await _frames(3)
	var target: Dictionary = farm.verb_target()
	if target.get("somewhere") != "stone" or GameState.somewhere_stage != "stone":
		_problems.append("E at the datum should be for the stone: %s at '%s'" % [target, GameState.somewhere_stage])
	_tree.root.push_input(world._press(KEY_E))
	await _frames(3)
	if GameState.somewhere_stage != "choice" or not _book().stone:
		_problems.append("E at the datum should set the stone: " + GameState.somewhere_stage)
	if _tree.get_first_node_in_group(SomewhereUI.GROUP) != null:
		_problems.append("Setting the stone with E needs no page.")
	var told: String = PlayerText.glue(PlayerText.clean(SomewhereCase.line("stone_set") % [SomewhereCase._n(SomewhereCase.total_m()), SomewhereCase._n(SomewhereCase.clock_s(), 3)]))
	if told not in farm._hud._log_lines:
		_problems.append("The log should say the stone is set.")
	_tree.root.push_input(world._press(KEY_E))
	await _frames(3)
	_screen = _tree.get_first_node_in_group(SomewhereUI.GROUP) as SomewhereUI
	if _screen == null or _screen.spot != "stone":
		_problems.append("Once it is set, E should open the stone's page.")
	if _screen != null:
		_screen.free()
	world._end_farm(farm)
	world._put_back(saved)


func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	_open()
	SomewhereUI.open_for(_holder)
	if _tree.get_nodes_in_group(SomewhereUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _shows(SomewhereCase.line("ui_offer")) or _button("talk") == null or not _button("talk").has_focus():
		_problems.append("At first it says what is asked, and starts on its one button.")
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
	_stand(SomewhereCase.spot_at("ondine") + Vector2(30.0, 30.0))
	await _frames()
	if is_instance_valid(_screen) or SomewhereUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	_stand(SomewhereCase.spot_at("ondine"))
	CoopWalkers.out.erase(GameState.local_player_id)
	if SomewhereUI.open_for(_holder) or SomewhereUI.reach_problem("ondine") != SomewhereCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(SomewhereCase.spot_at("ondine"))
	GameState.quest_state.erase(SomewhereCase.QUEST_ID)
	if SomewhereUI.open_for(_holder) or SomewhereUI.reach_problem("ondine") != SomewhereCase.line("not_asked"):
		_problems.append("It should not open before Ondine asks.")


func test_the_whole_story_by_keyboard_going() -> String:
	return await _run(_playing.bind(false, "go"))


func test_the_whole_story_by_pad_staying() -> String:
	return await _run(_playing.bind(true, "stay"))


func _playing(by_pad: bool, choice: String) -> void:
	_visit("ondine")
	await _go("talk", by_pad)
	if GameState.somewhere_stage != "talked":
		_problems.append("Talking should start the gathering.")
	for part: String in SomewhereCase.PARTS:
		_visit(str(SomewhereCase.WHO[part]))
		await _go("part_" + part, by_pad)
		if part != "tape" and not _shows(SomewhereCase.part_line(part)):
			_problems.append("Each give or take should be said: " + part)
	if GameState.somewhere_stage != "budget":
		_problems.append("All three should open the budget: " + GameState.somewhere_stage)
	_visit("ondine")
	if _screen.find_child("Budget", true, false) == null or _all_text().contains("5.6"):
		_problems.append("The squares are shown and the total is not.")
	for part: String in SomewhereCase.PARTS:
		if not _shows(SomewhereCase.row_line(part)):
			_problems.append("No row for " + part)
	# The dials start at 1.0: up to 8.1, the three added straight.
	var before: float = GameClock.elapsed_days
	_turn("whole", 7, by_pad)
	_turn("tenths", 1, by_pad)
	await _go("tell", by_pad)
	if GameState.somewhere_stage != "budget" or not _shows(SomewhereCase.wrong_hint(8.1)) or GameClock.elapsed_days <= before:
		_problems.append("Adding them should get its hint and cost a little time: %s" % _screen._said)
	_turn("whole", -3, by_pad)
	_turn("tenths", 5, by_pad)
	await _go("tell", by_pad)
	if GameState.somewhere_stage != "answered" or not _shows(SomewhereCase.line("ui_total_is") % "5.6"):
		_problems.append("5.6 should be taken, and then shown: %s" % _screen._said)
	await _go("improve_tape", by_pad)
	if GameState.somewhere_stage != "answered" or not _shows(SomewhereCase.improve_line("tape")):
		_problems.append("A wrong pick should say what it would be.")
	await _go("improve_stars", by_pad)
	if GameState.somewhere_stage != "stone" or not _shows(SomewhereCase.line("ui_go_set")):
		_problems.append("The stars should send them to the datum: " + GameState.somewhere_stage)
	_visit("stone")
	await _go("set", by_pad)
	if GameState.somewhere_stage != "choice" or not _shows(SomewhereCase.stone_lines()[0]):
		_problems.append("The stone should be set and readable: " + GameState.somewhere_stage)
	if is_instance_valid(_screen._clock):
		var shown: String = _screen._clock.text
		GameClock.elapsed_days += 1.0 / 24.0
		await _frames()
		if _screen._clock.text == shown:
			_problems.append("The stone's clock should follow the time.")
	else:
		_problems.append("The stone's page should carry its clock.")
	_visit("ondine")
	for pick: String in SomewhereCase.CHOICES:
		if not _shows(SomewhereCase.line("ui_%s_about" % pick)):
			_problems.append("Both sides are told before the pick: " + pick)
	await _go("choose_" + choice, by_pad)
	if str(_book().choice) != "" or _focused_key() != "back" or _button("confirm") == null:
		_problems.append("A pick asks once more, and starts on Back.")
	await _go("back", by_pad)
	if _focused_key() != "choose_" + choice:
		_problems.append("Back should return to the pick.")
	await _go("choose_" + choice, by_pad)
	await _go("confirm", by_pad)
	if str(_book().choice) != choice or GameState.somewhere_stage != "waiting" or _screen._stops != [_screen._close] or not _shows(SomewhereCase.line("ui_waiting")):
		_problems.append("Once chosen there is only waiting: " + GameState.somewhere_stage)
	var day: int = GameClock.get_day_index()
	SomewhereCase.dawn(GameState, day + 1)
	await _frames()
	if GameState.somewhere_stage != "done" or not _shows(SomewhereCase.line("ui_done_" + choice)):
		_problems.append("The morning should end it: " + GameState.somewhere_stage)
	_visit("keep")
	if not _shows(SomewhereCase.line("ui_shelf_empty")):
		_problems.append("Nothing has come yet.")
	SomewhereCase.dawn(GameState, day + 3)
	await _frames()
	if not _shows(SomewhereCase.line("%s_day_0" % choice)):
		_problems.append("The first line should be kept by the ship.")


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("talk")
	await _frames()
	_at("talked")
	_visit("ballast")
	_press("part_clock")
	await _frames()
	_at("budget")
	_visit("ondine")
	_press("tell")
	await _frames()
	_at("answered")
	_visit("ondine")
	_press("improve_clock")
	await _frames()
	_at("stone")
	_visit("stone")
	_press("set")
	await _frames()
	_at("choice")
	_visit("ondine")
	_press("choose_go")
	_press("confirm")
	await _frames()
	var want: Array = [[&"somewhere_talk", []], [&"somewhere_collect", ["clock"]], [&"somewhere_total", [1.0]], [&"somewhere_improve", ["clock"]],
		[&"somewhere_stone", []], [&"somewhere_choose", ["go"]]]
	if _asked != want:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if not _shows("The host said so.") or str(_book().choice) != "":
		_problems.append("The guest should see the host's reply and decide nothing.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_waiting)


func _waiting() -> void:
	FarmCommands.guest = true
	_at("budget")
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("tell")
	if not _screen._busy:
		_problems.append("The page should wait for the host.")
	var shown: String = _button("tell").text
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	if _button("tell").text != shown:
		_problems.append("The dial should not turn while waiting.")
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("tell").disabled:
		_problems.append("The page should be free once the host answers.")


func test_the_dials_stop_at_their_ends_and_one_push_is_one_click() -> String:
	return await _run(_dials)


func _dials() -> void:
	_at("budget")
	_open()
	for key: String in ["whole_less", "whole_more", "tenths_less", "tenths_more"]:
		if _button(key) == null or _button(key) in _screen._stops or _button(key).focus_mode != Control.FOCUS_NONE:
			_problems.append("%s is for the mouse: left and right do the same from the dial." % key)
			return
	for i: int in 40:
		_button("whole_more").pressed.emit()
		_button("tenths_more").pressed.emit()
	if not _button("tell").text.contains("29.9"):
		_problems.append("The dials should stop at their high ends: " + _button("tell").text)
	for i: int in 40:
		_button("whole_less").pressed.emit()
		_button("tenths_less").pressed.emit()
	if not _button("tell").text.contains("0.0"):
		_problems.append("The dials should stop at their low ends: " + _button("tell").text)
	if not _shows(SomewhereCase.line("ui_step_hint")):
		_problems.append("The dials should say how to turn them.")
	_focus_to("whole", true)
	# One push of a stick and back, as a pad sends it: a run of small moves.
	for value: float in [0.2, 0.45, 0.62, 0.8, 0.95, 1.0, 0.9, 0.55, 0.2, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_X
		motion.axis_value = value
		_tree.root.push_input(motion)
	if _screen._whole_m != 1:
		_problems.append("One push right should be one more meter: %d" % _screen._whole_m)


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws one layout and stretches it to the window; a bigger text size
	# is a smaller layout.
	for logical: Vector2i in LOGICALS:
		for step: Array in [["ondine", "", "go", 0], ["ondine", "talked", "go", 0], ["ondine", "budget", "go", 0], ["ondine", "answered", "go", 0],
				["ondine", "stone", "go", 0], ["stone", "stone", "go", 0], ["ondine", "choice", "go", 0], ["ondine", "choice", "stay", 0, true],
				["ondine", "choice", "go", 0, true], ["stone", "choice", "go", 0], ["ondine", "waiting", "stay", 0], ["ondine", "done", "go", 8],
				["keep", "done", "go", 8], ["keep", "done", "stay", 8], ["stone", "done", "stay", 8]]:
			_at(step[1], step[2], step[3])
			_stand(SomewhereCase.spot_at(step[0]))
			var viewport := SubViewport.new()
			viewport.size = WINDOW
			viewport.size_2d_override = logical
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := SomewhereUI.new()
			screen.spot = step[0]
			viewport.add_child(screen)
			await _frames(3)
			# The longest thing a person says back, and the second press where there is one.
			screen._said = SomewhereCase.wrong_hint(8.1)
			if step.size() > 4:
				screen._choose(step[2])
			else:
				screen._refresh()
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [step, logical, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: SomewhereUI, viewport: SubViewport) -> String:
	var panel: Rect2 = screen._panel.get_global_rect()
	if not Rect2(Vector2.ZERO, viewport.get_visible_rect().size).encloses(panel):
		return "the panel %s is off the screen" % panel
	var notes: Control = null
	for child: Node in screen._side.get_children():
		if child is VBoxContainer and not child.is_queued_for_deletion():
			notes = child
	for control: Control in screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or control.is_queued_for_deletion() or not (control is Label or control is Button):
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
