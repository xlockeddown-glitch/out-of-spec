extends RefCounted
## Orin's survey board screen (slice 406): the map, the readings, the question and the page.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 406
const LOGICAL := Vector2i(1920, 1080)

var _tree: SceneTree
var _holder: Button
var _screen: SurveyUI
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
		GameState.survey_secret = SurveyCase.draw_secret(SEED)
		GameState.survey_state = SurveyCase.clean()
		GameState.quest_state[SurveyCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		_stand(SurveyCase.cross_at(SurveyCase.BURIED))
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
	if not SurveyUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [SurveyUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(SurveyUI.GROUP) as SurveyUI
	if _screen == null:
		_screen = SurveyUI.new()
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


func _sight(pins: int) -> void:
	var secret: Dictionary = SurveyCase.draw_secret(SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var sights: Array = []
	for pin: int in SurveyCase.FLAGGED.slice(0, pins):
		sights.append(SurveyCase.read(pin, SurveyCase.true_pin(secret, pin), rng))
	GameState.survey_state.sights = sights


func _mark(kind: String) -> void:
	var spot: Dictionary = SurveyCase.fit(kind, SurveyCase.kept(GameState.survey_state))
	GameState.survey_state.answer = { "kind": kind, "at": spot.at, "radius": spot.radius }


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	_open()
	SurveyUI.open_for(_holder)
	if _tree.get_nodes_in_group(SurveyUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _screen._close.has_focus() or not _shows(SurveyCase.line("verdict_none")):
		_problems.append("With nothing sighted the board explains itself and starts on Close.")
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
	_stand(SurveyCase.cross_at(SurveyCase.BURIED) + Vector2(SurveyCase.REACH_M + SurveyUI.REACH_SLACK + 1.0, 0.0))
	await _frames()
	if is_instance_valid(_screen) or SurveyUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	CoopWalkers.out.erase(GameState.local_player_id)
	if SurveyUI.open_for(_holder) or SurveyUI.reach_problem() != SurveyCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(SurveyCase.cross_at(SurveyCase.BURIED))
	GameState.quest_state.erase(SurveyCase.QUEST_ID)
	if SurveyUI.open_for(_holder) or SurveyUI.reach_problem() != SurveyCase.line("not_asked"):
		_problems.append("It should not open before Orin asks.")


func test_the_question_waits_for_four_arrows() -> String:
	return await _run(_waiting)


func _waiting() -> void:
	for pins: int in [1, 2, 3]:
		_sight(pins)
		_open()
		if _button(SurveyCase.RIGHT_KIND) != null or _button("pin_1") != null:
			_problems.append("With %d arrows there is nothing to answer yet." % pins)
		if pins < 3 and not _shows("Sight another flag" if pins == 1 else "Sight one more flag"):
			_problems.append("With %d arrows the board should ask for another flag." % pins)
		if _screen._map.view.pins.filter(func(row: Dictionary) -> bool: return row.sighted).size() != pins:
			_problems.append("The map should have %d arrows." % pins)
	_sight(4)
	GameState.survey_changed.emit()
	if _button(SurveyCase.RIGHT_KIND) == null or _button("pin_3") == null or not _shows(SurveyCase.line("ask_kind")):
		_problems.append("With four arrows the open board should ask the question.")


## The whole answer without a mouse: a wrong one, Roz's pin, then the right one.
func test_answer_by_keyboard_and_pad() -> String:
	return await _run(_answering)


func _go(key: String, by_pad: bool) -> void:
	for i: int in 12:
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
	_sight(4)
	_open()
	await _go("scale", false)
	var state: Dictionary = GameState.survey_state
	if str(state.answer.get("kind", "")) != "scale" or not _screen._map.view.has("mark") or _screen._message.text != PlayerText.glue(SurveyCase.line("marked")):
		_problems.append("A wrong answer is marked like any other, and doesn't say it's wrong: '%s'" % _screen._message.text)
	if _button("scale") == null or not _button("scale").disabled or _button("scale") in _screen._stops:
		_problems.append("The answer that is marked should be locked.")
	if not _screen._close.has_focus():
		_problems.append("With an answer marked, no other answer should be lit up.")
	_open()
	if not _screen._close.has_focus():
		_problems.append("Opened again with an answer marked, no other answer should be lit up.")
	await _go("pin_3", true)
	if not (state.left_out as Array).is_empty() or _screen._message.text != PlayerText.glue(SurveyCase.line("need_reason") % "3"):
		_problems.append("Leaving a pin out needs a look at its foot: '%s'" % _screen._message.text)
	state.feet = [1, 3]
	GameState.survey_changed.emit()
	await _go("pin_1", false)
	if not (state.left_out as Array).is_empty() or _screen._message.text != PlayerText.glue(SurveyCase.line("no_reason") % "1"):
		_problems.append("Hard ground is no reason: '%s'" % _screen._message.text)
	await _go("pin_3", true)
	if state.left_out != [3] or not (state.answer as Dictionary).is_empty() or _button("pin_3").text != SurveyCase.line("put_in") % "3":
		_problems.append("Fresh dirt is a reason, and the mark goes with the old sums.")
	if _tree.root.gui_get_focus_owner() != _button("pin_3"):
		_problems.append("The focus should stay on the pin's button.")
	await _go(SurveyCase.RIGHT_KIND, false)
	if str(state.answer.get("kind", "")) != SurveyCase.RIGHT_KIND or float(state.answer.radius) > SurveyCase.HOLE_M:
		_problems.append("The right answer should fit within a hole.")
	if not _shows(SurveyCase.verdict(state)):
		_problems.append("The board should say how well it fits.")


func test_after_an_empty_hole_the_board_says_why() -> String:
	return await _run(_missed)


func _missed() -> void:
	_sight(4)
	GameState.survey_state.holes = [[10.0, 20.0]]
	GameState.survey_state.tries = 1
	for why: String in ["scatter", "scale", "turn", "moved_pin"]:
		GameState.survey_state.miss = why
		_open()
		if not _shows(SurveyCase.line("miss_" + why)) or (_screen._map.view.holes as Array).size() != 1:
			_problems.append("The board should have the hole and its hint: " + why)


func test_the_page_names_orin_only_after_the_call() -> String:
	return await _run(_page)


func _page() -> void:
	_sight(4)
	GameState.survey_state.feet = [3]
	GameState.survey_state.left_out = [3]
	_mark(SurveyCase.RIGHT_KIND)
	GameState.survey_state.found = true
	_open()
	if not _shows(SurveyCase.line("page_name")) or _shows(SurveyCase.line("page_name_told")) or not _shows(SurveyCase.line("page_next")):
		_problems.append("Before the call the name is smudged and the page says where to go.")
	if _button(SurveyCase.RIGHT_KIND) != null or _button("pin_1") != null:
		_problems.append("With the log found there is nothing left to answer.")
	GameState.survey_state.told = true
	GameState.survey_changed.emit()
	if not _shows(SurveyCase.line("page_name_told")) or _shows(SurveyCase.line("page_name")) or _shows(SurveyCase.line("page_next")):
		_problems.append("After the call the name is spelled out.")


## Nothing on the board may settle whose map is wrong, at any step.
func test_the_board_never_says_which_map_is_wrong() -> String:
	return await _run(_neutral)


func _neutral() -> void:
	_sight(4)
	GameState.survey_state.feet = [1, 2, 3, 4]
	var seen: Array[String] = []
	_open()
	seen.append(_all_text())
	GameState.survey_state.left_out = [3]
	_mark(SurveyCase.RIGHT_KIND)
	GameState.survey_changed.emit()
	seen.append(_all_text())
	GameState.survey_state.found = true
	GameState.survey_state.told = true
	GameState.survey_changed.emit()
	seen.append(_all_text())
	for text: String in seen:
		for word: String in ["colony is", "off by", "wrong place", "your map is", "map is wrong,"]:
			if text.to_lower().contains(word):
				_problems.append("The board says '%s'." % word)


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	_sight(4)
	GameState.survey_state.feet = [3]
	FarmCommands.guest = true
	GameState.survey_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("pin_3")
	await _frames()
	_press("turn")
	await _frames()
	if _asked != [[&"survey_leave_out", [3, true]], [&"survey_answer", ["turn"]]]:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or not GameState.survey_secret.is_empty():
		_problems.append("The guest should see the host's reply and draw no secret.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_busy)


func _busy() -> void:
	_sight(4)
	FarmCommands.guest = true
	GameState.survey_secret = {}
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("turn")
	if not _screen._busy:
		_problems.append("The board should wait for the host.")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("scale").disabled:
		_problems.append("The board should be free once the host answers.")


## With only Close to focus, up and down still read the whole board.
func test_notes_scroll_when_there_is_nothing_to_step_through() -> String:
	return await _run(_scrolling)


func _scrolling() -> void:
	_sight(2)
	_open()
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(10.0, 4000.0)
	_screen._side.get_child(0).add_child(tall)
	await _frames(3)
	_key(KEY_DOWN)
	_pad(JOY_BUTTON_DPAD_DOWN)
	if _screen._side.scroll_vertical != 2 * SurveyUI.SCROLL_PX:
		_problems.append("Down should scroll the notes, got %d." % _screen._side.scroll_vertical)
	_key(KEY_UP)
	if _screen._side.scroll_vertical != SurveyUI.SCROLL_PX:
		_problems.append("Up should scroll them back, got %d." % _screen._side.scroll_vertical)


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws a 1920x1080 layout and stretches it to the window.
	for window: Vector2i in [Vector2i(1280, 720), LOGICAL]:
		for stage: String in ["", "sighting", "sighted", "marked", "found", "told"]:
			GameState.survey_state = SurveyCase.clean()
			_sight(0 if stage == "" else (2 if stage == "sighting" else 4))
			if stage in ["sighted", "marked", "found", "told"]:
				GameState.survey_state.feet = [1, 2, 3, 4]
			if stage in ["marked", "found", "told"]:
				GameState.survey_state.left_out = [3]
				_mark(SurveyCase.RIGHT_KIND)
			GameState.survey_state.found = stage in ["found", "told"]
			GameState.survey_state.told = stage == "told"
			var viewport := SubViewport.new()
			viewport.size = window
			viewport.size_2d_override = LOGICAL
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := SurveyUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = SurveyCase.line("need_reason") % "4"
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why == "" and GameState.survey_stage != stage:
				why = "the stage is %s" % GameState.survey_stage
			if why != "":
				_problems.append("'%s' (%s): %s" % [stage, window, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: SurveyUI, viewport: SubViewport) -> String:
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
	return "" if screen._map.size.x >= 300.0 else "the map is too small"
