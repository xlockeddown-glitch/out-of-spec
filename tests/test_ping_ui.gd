extends RefCounted
## The ping set's map (slice 455): the rings, the one knob, the mark and the posts, by mouse,
## keyboard and pad.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case: GDScript = preload("res://tests/test_ping_case.gd")
const SEED: int = 455
const LOGICAL := Vector2i(1920, 1080)
const POD := Vector2(51, 39)

var _tree: SceneTree
var _holder: Button
var _screen: PingUI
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
		GameState.second_secret = SecondCase.draw_secret(SEED).merged({ PingCase.KEY: Case._secret(POD) })
		GameState.second_state = SecondCase.clean()
		GameState.quest_state[PingCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		_at(0)
		_stand(PingCase.CASE_AT)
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
	if not PingUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [PingUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(PingUI.GROUP) as PingUI
	if _screen == null:
		_screen = PingUI.new()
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


## Puts the set where a player has got to: so many posts, the knob, a mark, a miss.
func _at(posts: int, delay: float = PingCase.PLATE_US, mark: Array = [], miss: String = "") -> void:
	var state: Dictionary = PingCase.clean()
	state.lent = true
	state.posts = Case._posts(Case._secret(POD), Case.CORNERS.slice(0, posts))
	state.delay = delay
	state.mark = mark
	if miss != "":
		state.miss = miss
		state.sand = [[-40.0, -40.0]]
		state.tries = 1
	GameState.second_state[PingCase.KEY] = state


func _rings() -> Dictionary:
	return PingCase.of(GameState.second_state)


# --- Tests ------------------------------------------------------------------------

func test_opens_with_the_set_in_hand_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	if SecondCase.problem(GameState.second_state) != "":
		_problems.append("The test's own state is off: " + SecondCase.problem(GameState.second_state))
	_open()
	PingUI.open_for(_holder)
	if _tree.get_nodes_in_group(PingUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if _button("put") == null or not _button("put").has_focus() or _button("mark") != null or _button("knob_1") != null or not _shows(PingCase.line("rings_none")):
		_problems.append("With no post down there is one thing to do, and it has the focus.")
	_key(KEY_ESCAPE)
	await _frames()
	if is_instance_valid(_screen) or RoverController.input_blocked or not _holder.has_focus():
		_problems.append("Escape should close it and give the focus back.")
	_open()
	_pad(JOY_BUTTON_B)
	await _frames()
	if is_instance_valid(_screen):
		_problems.append("B should close it.")
	_stand(Vector2(-10, 60))
	if not PingUI.open_for(_holder):
		_problems.append("It should open anywhere on foot.")
	_screen = _tree.get_first_node_in_group(PingUI.GROUP) as PingUI
	_screen.free()
	CoopWalkers.out.erase(GameState.local_player_id)
	if PingUI.open_for(_holder) or PingUI.reach_problem() != PingCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(PingCase.CASE_AT)
	GameState.second_state.erase(PingCase.KEY)
	if PingUI.open_for(_holder) or PingUI.reach_problem() != PingCase.line("borrow_first"):
		_problems.append("It should not open before the set is lent.")
	GameState.quest_state.erase(PingCase.QUEST_ID)
	if PingUI.open_for(_holder) or PingUI.reach_problem() != PingCase.line("not_asked"):
		_problems.append("It should not open before Ondine asks.")


func _go(key: String, by_pad: bool) -> void:
	for i: int in 16:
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


func _in_screen() -> bool:
	var focused: Control = _tree.root.gui_get_focus_owner()
	return focused != null and _screen.is_ancestor_of(focused)


func test_arrows_in_a_note_leave_the_cross_alone() -> String:
	return await _run(func() -> void:
		_at(3)
		_open()
		_screen._start_marking()
		var start: Vector2 = _screen._cross
		PlaytestNotes._open()
		Input.action_press(&"ui_right")
		_screen._process(PingUI.HOLD_S + 0.1)
		Input.action_release(&"ui_right")
		PlaytestNotes._close(false)
		PlaytestNotes._closing = false
		if _screen._cross != start or _screen._held != 0.0:
			_problems.append("An arrow in the note moved the cross or started its repeat."))


func test_all_of_it_by_keyboard_and_pad() -> String:
	return await _run(_solving)


func _solving() -> void:
	_open()
	for i: int in 3:
		_stand(Case.CORNERS[i])
		await _go("put", i % 2 == 1)
		if _rings().posts.size() != i + 1 or not _in_screen():
			_problems.append("Post %d should be down, with the focus on the screen." % (i + 1))
	if _shows(PingCase.line("rings_meet")) or not _shows(PingCase.line("rings_plate")):
		_problems.append("With the plate's delay the rings don't meet, and the map says so.")
	var want: float = Case._best_knob(_rings().posts)
	for i: int in 20:
		if want - float(_rings().delay) > 0.045:
			await _go("knob_5", i % 2 == 0)
		elif want - float(_rings().delay) > 0.005:
			await _go("knob_1", i % 2 == 0)
	if not is_equal_approx(float(_rings().delay), want) or not _shows(PingCase.line("rings_meet")):
		_problems.append("Turned to the right delay the rings meet: %s" % [_rings().delay])
	await _go("mark", true)
	if not _screen._marking or not _in_screen():
		_problems.append("The cross should be out.")
	var goal: Vector2 = PingCase.crossing(_rings().posts, want).at
	for i: int in 200:
		var off: Vector2 = goal - _screen._cross
		if absf(off.x) > PingUI.STEP_M * 0.6:
			_pad(JOY_BUTTON_DPAD_RIGHT if off.x > 0.0 else JOY_BUTTON_DPAD_LEFT)
		elif absf(off.y) > PingUI.STEP_M * 0.6:
			_key(KEY_DOWN if off.y > 0.0 else KEY_UP)
		else:
			break
	_pad(JOY_BUTTON_A)
	await _frames()
	if _rings().mark.is_empty() or PingCase._at(_rings().mark).distance_to(goal) > PingUI.STEP_M or _screen._marking or not _in_screen():
		_problems.append("A should mark the crossing: %s for %s, %s" % [_rings().mark, goal, _screen._message.text])
	await _go("mark", false)
	_key(KEY_ESCAPE)
	await _frames()
	if not is_instance_valid(_screen) or _screen._marking:
		_problems.append("Escape should put the cross away, not the map.")
	_stand(Case.CORNERS[3])
	await _go("put", true)
	if _rings().posts.size() != 4 or _button("put") != null or not _shows(PingCase.check_line(_rings())) or PingCase.check_line(_rings()) == "":
		_problems.append("The fourth post checks the mark.")
	_stand(Vector2(0, 90))
	await _go("move_3", false)
	if PingCase._at(_rings().posts[3]).distance_to(Vector2(0, 90)) > 0.2:
		_problems.append("The fourth post should move to where the player stands.")
	await _go("close", true)
	if is_instance_valid(_screen) and not _screen._closing:
		_problems.append("Close should close it.")


func test_a_click_on_the_map_marks_it() -> String:
	return await _run(_clicking)


func _click(at: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = _screen._map.to_px(at)
	_screen._map_clicked(click)


func _clicking() -> void:
	_at(2)
	_open()
	await _frames()
	_click(Vector2(20, 30))
	if not _rings().mark.is_empty() or _screen._message.text != PingCase.line("need_three"):
		_problems.append("With two rings a click only says what is missing.")
	_at(3, 0.68)
	GameState.second_changed.emit()
	_click(Vector2(20, 30))
	await _frames()
	if _rings().mark.is_empty() or PingCase._at(_rings().mark).distance_to(Vector2(20, 30)) > 0.2:
		_problems.append("A click should mark the spot: %s" % [_rings().mark])


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	_at(3, 0.6)
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	for key: String in ["put", "knob_5", "move_1", "mark", "place"]:
		_press(key)
		await _frames()
	var actions: Array = _asked.map(func(row: Array) -> StringName: return row[0])
	if actions != [&"ping_post", &"ping_knob", &"ping_post", &"ping_mark"] or _asked[0][1] != [PingCase.NEXT] or _asked[2][1] != [1]:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or not GameState.second_secret.is_empty() or _rings().posts.size() != 3:
		_problems.append("The guest should see the host's reply, draw no secret and decide nothing.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_busy)


func _busy() -> void:
	_at(1)
	FarmCommands.guest = true
	GameState.second_secret = {}
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("put")
	if not _screen._busy:
		_problems.append("The map should wait for the host.")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("put").disabled:
		_problems.append("The map should be free once the host answers.")


func test_the_screen_never_says_where_the_pod_is() -> String:
	return await _run(_neutral)


func _neutral() -> void:
	_at(4, 0.6)
	_open()
	var before: String = _all_text()
	var view: String = str(PingCase.view(GameState))
	GameState.second_secret[PingCase.KEY] = Case._secret(Vector2(-20, 70), 0.12, 5)
	GameState.second_changed.emit()
	if _all_text() != before or str(PingCase.view(GameState)) != view:
		_problems.append("The map should be drawn from what everybody has, not from the secret.")


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws a 1920x1080 layout and stretches it to the window.
	for window: Vector2i in [Vector2i(1280, 720), LOGICAL]:
		for step: Array in [[0], [2], [3], [4, 0.68, [51.0, 39.0]], [4, 0.6, [], "plate"], [3, 0.6, [], "line"], [3, 0.68, [51.0, 39.0]], [3, 0.6, [51.0, 39.0], "knob"]]:
			_at.callv(step)
			var viewport := SubViewport.new()
			viewport.size = window
			viewport.size_2d_override = LOGICAL
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := PingUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = PingCase.line("sand") if step.size() > 3 else PingCase.line("all_out")
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [step, window, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: PingUI, viewport: SubViewport) -> String:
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
