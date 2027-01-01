extends RefCounted
## The ship's radio and its hand set (slice 460): the call, the choice, the row of knitting,
## the two dials of the chase, and what it says when it is over.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case: GDScript = preload("res://tests/test_nana_case.gd")
const SEED: int = 460
const WINDOW := Vector2i(1280, 720)
## Text size 1.0, and 1.25: the same window drawn as a smaller layout.
const LOGICALS: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1536, 864)]
const BY_RADIO: Vector2 = NanaCase.RADIO_AT + Vector2(0.8, 0.6)
## Every state the screen has a face for: see _to().
const FACES: Array[String] = ["call", "choose", "park", "park_some", "park_short", "park_gone", "park_again", "park_look", "park_cave", "park_done",
		"chase", "aim", "aim_short", "aim_wide", "chase_look", "chase_away", "chase_set", "chase_set_aim", "chase_cave", "chase_done"]

var _tree: SceneTree
var _holder: Button
var _screen: NanaUI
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
		GameState.quest_state[NanaCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		_stand(BY_RADIO)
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
	if not NanaUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [NanaUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(NanaUI.GROUP) as NanaUI
	if _screen == null:
		_screen = NanaUI.new()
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
	return NanaCase.of(GameState.second_state)


## Does one thing by the rules, as the host, standing where it is done.
func _do(what: Callable) -> void:
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	_stand(NanaCase.here(_book()))
	var said: Dictionary = what.call()
	if not said.ok:
		_problems.append("The test's own step was refused: %s" % said.line)
	FarmCommands.guest = guest


func _listens(count: int) -> void:
	for _i: int in count:
		_do(GameState.nana_listen)


func _fixed() -> void:
	_do(GameState.nana_listen)
	_do(GameState.nana_aim.bind(NanaCase.right_ahead(int(_book().gone)), Case._circle(GameState)))


## Puts the errand where players have got to, by the rules themselves, and leaves the local
## player where that face of the screen is used.
func _to(face: String) -> void:
	GameState.second_state.erase(NanaCase.KEY)
	GameState.second_secret.erase(NanaCase.KEY)
	var stand: Vector2 = BY_RADIO
	if face != "call":
		_do(GameState.nana_call)
	if face.begins_with("park"):
		_do(GameState.nana_choose.bind("park"))
		var full: int = NanaCase.park_min() / NanaCase.STITCH_PINGS
		match face:
			"park_some":
				_listens(3)
			"park_short":
				_listens(2)
				_do(GameState.nana_fix)
			"park_gone", "park_again":
				_listens(int(GameState.second_secret[NanaCase.KEY].row) / NanaCase.STITCH_PINGS + 1)
				if face == "park_again":
					_listens(1)
			"park_look", "park_cave", "park_done":
				_listens(full)
				_do(GameState.nana_fix)
				if face != "park_look":
					_do(GameState.nana_look)
				if face == "park_done":
					_do(GameState.nana_look)
	elif face.begins_with("chase") or face.begins_with("aim"):
		_do(GameState.nana_choose.bind("chase"))
		match face:
			"aim":
				_do(GameState.nana_listen)
			"aim_short":
				_do(GameState.nana_listen)
				_do(GameState.nana_aim.bind(0, Case._circle(GameState)))
			"aim_wide":
				_do(GameState.nana_listen)
				_do(GameState.nana_aim.bind(NanaCase.right_ahead(int(_book().gone)), NanaCase.GIVE_MAX_M))
			"chase_look":
				_fixed()
			"chase_away", "chase_set", "chase_set_aim":
				_fixed()
				_do(GameState.nana_look)
				if face == "chase_set_aim":
					_do(GameState.nana_listen)
				if face != "chase_away":
					stand = NanaCase.here(_book())
			"chase_cave", "chase_done":
				for _i: int in NanaCase.FIXES:
					_fixed()
					_do(GameState.nana_look)
				if face == "chase_done":
					_do(GameState.nana_look)
	_stand(stand)
	if FarmCommands.guest:
		GameState.second_secret.erase(NanaCase.KEY)


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	_open()
	NanaUI.open_for(_holder)
	if _tree.get_nodes_in_group(NanaUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _shows(NanaCase.line("ui_call_text")) or _button("call") == null or not _button("call").has_focus():
		_problems.append("Before anybody answers, the radio says it is blinking and starts on its one button.")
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
	_stand(NanaCase.RADIO_AT + Vector2(0.0, NanaCase.REACH_M + NanaUI.REACH_SLACK + 1.0))
	await _frames()
	if is_instance_valid(_screen) or NanaUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	_stand(BY_RADIO)
	CoopWalkers.out.erase(GameState.local_player_id)
	if NanaUI.open_for(_holder) or NanaUI.reach_problem() != NanaCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(BY_RADIO)
	GameState.quest_state.erase(NanaCase.QUEST_ID)
	if NanaUI.open_for(_holder) or NanaUI.reach_problem() != NanaCase.line("not_asked"):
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


func _focus_to(key: String, by_pad: bool = true) -> void:
	for i: int in 14:
		var focused: Control = _tree.root.gui_get_focus_owner()
		if focused != null and str(focused.get_meta(&"station_key", "")) == key:
			return
		if by_pad:
			_pad(JOY_BUTTON_DPAD_DOWN)
		else:
			_key(KEY_DOWN)
	_problems.append("Couldn't step to " + key)


## Turns the dial `key` by `clicks`.
func _dial(key: String, clicks: int, by_pad: bool) -> void:
	_focus_to(key, by_pad)
	for i: int in absi(clicks):
		if by_pad:
			_pad(JOY_BUTTON_DPAD_RIGHT if clicks > 0 else JOY_BUTTON_DPAD_LEFT)
		else:
			_key(KEY_RIGHT if clicks > 0 else KEY_LEFT)


func test_the_park_road_by_keyboard() -> String:
	return await _run(_parking.bind(false))


func test_the_park_road_by_pad() -> String:
	return await _run(_parking.bind(true))


func _parking(by_pad: bool) -> void:
	_open()
	await _go("call", by_pad)
	if GameState.nana_stage != "talk" or _button("choose_park") == null or _button("choose_chase") == null or not _shows(NanaCase.line("ui_choose_text")):
		_problems.append("Once answered, both roads are offered and the screen says neither is wrong.")
	await _go("choose_park", by_pad)
	if str(_book().road) != "park" or _button("choose_chase") != null or _button("listen") == null or _button("fix") != null:
		_problems.append("Parked: there is listening to do, and no fix to call with nothing heard.")
	if _screen.find_child("Knit", true, false) == null or _screen.find_child("Pings", true, false) == null or not _shows(NanaCase.line("ui_park_none")):
		_problems.append("Parked: the row of knitting and the strip of pings are drawn.")
	await _go("listen", by_pad)
	if (_book().reads as Array).size() != NanaCase.STITCH_PINGS or _button("fix") == null:
		_problems.append("One press is three stitches, and then there is a fix to call.")
	var before: float = GameClock.elapsed_days
	await _go("fix", by_pad)
	if str(_book().miss) != "short" or not _shows(NanaCase.line("miss_short").get_slice("%s", 0)) or GameClock.elapsed_days <= before or int(_book().fixes) != 0:
		_problems.append("A fix called too soon should cost a little time and get the hint: %s" % _screen._message.text)
	for _i: int in NanaCase.park_min() / NanaCase.STITCH_PINGS - 1:
		await _go("listen", by_pad)
	var view: Dictionary = NanaCase.view(GameState)
	if (_book().reads as Array).size() != NanaCase.park_min() or not _shows(str(view.lines[-1])) or str(_book().miss) != "":
		_problems.append("The average and what it is good to are said as the pings pile up.")
	await _go("fix", by_pad)
	if int(_book().fixes) != 1 or _button("listen") != null or not _shows(NanaCase.line("ui_look") % NanaCase.line("name_post")) or _screen._stops != [_screen._close]:
		_problems.append("Once the fix is called the screen says where to go, and only Close is left: %s" % _screen._message.text)
	_do(GameState.nana_look)
	await _frames()
	if not is_instance_valid(_screen) or not _shows(NanaCase.line("ui_cave")):
		_problems.append("After the post, the screen sends the player to the cave.")
	_do(GameState.nana_look)
	_stand(BY_RADIO)
	await _frames()
	if GameState.nana_stage != "done" or not _shows(NanaCase.line("ui_done_park")) or not _shows(str(NanaCase.view(GameState).today)):
		_problems.append("At the end the radio has something to say today, and says what stays.")


func test_the_chase_road_by_keyboard() -> String:
	return await _run(_chasing.bind(false))


func test_the_chase_road_by_pad() -> String:
	return await _run(_chasing.bind(true))


func _chasing(by_pad: bool) -> void:
	_open()
	await _go("call", by_pad)
	await _go("choose_chase", by_pad)
	for fix: int in NanaCase.FIXES:
		if fix > 0:
			# The hand set is used from the place she has just left.
			if not _shows(NanaCase.line("ui_look") % NanaCase.name_of(fix - 1, "chase")):
				_problems.append("Fix %d: the screen should say where to look." % fix)
			_do(GameState.nana_look)
			_stand(BY_RADIO)
			await _frames()
			if _button("quick") != null or not _shows(NanaCase.line("ui_go_set") % NanaCase.name_of(fix - 1, "chase")):
				_problems.append("Fix %d: back at the ship, the radio sends the player out with the hand set." % fix)
			_screen.free()
			_stand(NanaCase.here(_book()))
			_open()
			if not _shows(NanaCase.line("ui_set_title")):
				_problems.append("Fix %d: out there it is the hand set." % fix)
		if _button("quick") == null or _button("aim") != null or not _shows(str(NanaCase.view(GameState).head)):
			_problems.append("Fix %d: first there is a quick fix to take." % fix)
		await _go("quick", by_pad)
		if (_book().reads as Array).size() != NanaCase.QUICK_PINGS or _button("ahead") == null or _button("give") == null or _screen.find_child("Aim", true, false) == null:
			_problems.append("Fix %d: the quick fix brings the two dials and the line." % fix)
		var gone: int = int(_book().gone)
		if _screen._ahead != 0 or not _shows(str(NanaCase.view(GameState).lines[1])):
			_problems.append("Fix %d: the dial starts at the fix, and the time gone is said." % fix)
		if fix == 0:
			var before: float = GameClock.elapsed_days
			await _go("aim", by_pad)
			if str(_book().miss) != "ahead_short" or not _shows(NanaCase.miss_line(_book())) or GameClock.elapsed_days <= before or int(_book().fixes) != 0:
				_problems.append("Aiming at where she was should cost a little time and get the hint: %s" % _screen._message.text)
		_dial("ahead", NanaCase.right_ahead(gone) / NanaCase.AHEAD_STEP_M, by_pad)
		_dial("give", Case._circle(GameState) - _screen._give, by_pad)
		if not _shows(NanaCase.line("ui_holds") % SP811.integer(roundi(100.0 * NanaCase.holds(float(Case._circle(GameState)), gone)))):
			_problems.append("Fix %d: the screen should say how often a circle this wide holds her." % fix)
		await _go("aim", by_pad)
		if int(_book().fixes) != fix + 1 or str(_book().miss) != "" or _button("aim") != null:
			_problems.append("Fix %d: aimed right, the search party should find where she was: %s" % [fix, _screen._message.text])
	_do(GameState.nana_look)
	_do(GameState.nana_look)
	_stand(BY_RADIO)
	_open()
	if GameState.nana_stage != "done" or not _shows(NanaCase.line("ui_done_chase")) or _screen._stops != [_screen._close]:
		_problems.append("At the end the radio says what stays, and only Close is left.")


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments.slice(0, LatePress.TAKES.get(action, arguments.size()))])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("call")
	await _frames()
	for step: Array in [["choose", "choose_chase"], ["park", "listen"], ["park_some", "fix"], ["chase", "quick"]]:
		_to(step[0])
		GameState.second_changed.emit()
		await _frames()
		_press(step[1])
		await _frames()
	_to("aim")
	GameState.second_changed.emit()
	await _frames()
	_button("ahead").grab_focus()
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_button("give").grab_focus()
	_key(KEY_LEFT)
	var give: int = roundi(NanaCase.fix_give(NanaCase.QUICK_PINGS)) - 1
	_press("aim")
	await _frames()
	var want: Array = [[&"nana_call", []], [&"nana_choose", ["chase"]], [&"nana_listen", []], [&"nana_fix", []], [&"nana_listen", []], [&"nana_aim", [2 * NanaCase.AHEAD_STEP_M, give]]]
	if _asked != want:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or GameState.second_secret.has(NanaCase.KEY) or int(_book().fixes) != 0:
		_problems.append("The guest should see the host's reply, hold no secret and decide nothing.")
	_to("chase_done")
	GameState.second_changed.emit()
	await _frames()
	if not _shows(NanaCase.line("ui_done_chase")):
		_problems.append("The guest should see how it ended when the host says so.")


func test_close_is_reached_while_busy() -> String:
	return await _run(_waiting)


func _waiting() -> void:
	FarmCommands.guest = true
	_to("aim")
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		while not answer[0]:
			await _tree.process_frame
		return { "ok": true, "line": "" }
	_open()
	_press("aim")
	if not _screen._busy:
		_problems.append("The radio should wait for the host.")
	var shown: String = _button("ahead").text
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	if _button("ahead").text != shown:
		_problems.append("The dial should not turn while waiting.")
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("aim").disabled:
		_problems.append("The radio should be free once the host answers.")


func test_the_dials_stop_at_their_ends_and_the_side_buttons_work() -> String:
	return await _run(_dials)


func _dials() -> void:
	_to("aim")
	_open()
	for dial: Array in [["ahead", NanaCase.AHEAD_MAX_M / NanaCase.AHEAD_STEP_M + 1, NanaCase.AHEAD_MAX_M], ["give", NanaCase.GIVE_MAX_M - NanaCase.GIVE_MIN_M + 1, NanaCase.GIVE_MAX_M]]:
		var main: Button = _button(dial[0])
		for key: String in [dial[0] + "_less", dial[0] + "_more"]:
			if _button(key) == null or _button(key) in _screen._stops or _button(key).focus_mode != Control.FOCUS_NONE:
				_problems.append("%s is for the mouse: left and right do the same from the dial." % key)
		for i: int in 30:
			_button(dial[0] + "_less").pressed.emit()
		var low: String = main.text
		_button(dial[0] + "_less").pressed.emit()
		if main.text != low:
			_problems.append("The %s dial should stop at its low end." % dial[0])
		var seen: Dictionary = { low: true }
		for i: int in 40:
			_button(dial[0] + "_more").pressed.emit()
			seen[main.text] = true
		if seen.size() != int(dial[1]) or not main.text.contains(SP811.integer(int(dial[2]))):
			_problems.append("The %s dial should have %d clicks and stop at its high end: %s" % [dial[0], dial[1], main.text])
	if not _shows(NanaCase.line("ui_step_hint")):
		_problems.append("The dials should say how to turn them.")
	# What the dials stand at is kept while the pings come and go, and forgotten for the next fix.
	_button("ahead_less").pressed.emit()
	var held: int = _screen._ahead
	GameState.second_changed.emit()
	_screen._refresh()
	if _screen._ahead != held or not _button("ahead").text.contains(SP811.integer(held)):
		_problems.append("A redraw should leave the dials where they were.")


## One push of a stick and back to the centre, as a pad sends it: a run of small moves.
func _stick(axis: JoyAxis, way: float) -> void:
	for value: float in [0.2, 0.45, 0.62, 0.8, 0.95, 1.0, 1.0, 0.9, 0.7, 0.55, 0.4, 0.2, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = axis
		motion.axis_value = value * way
		_tree.root.push_input(motion)


func test_one_push_of_the_stick_is_one_click() -> String:
	return await _run(_sticks)


func _sticks() -> void:
	_to("aim")
	_open()
	_focus_to("give")
	var start: int = _screen._give
	_stick(JOY_AXIS_LEFT_X, 1.0)
	if _screen._give != start + 1:
		_problems.append("One push right should be one meter more, got %d from %d." % [_screen._give, start])
	_stick(JOY_AXIS_LEFT_X, 1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	_stick(JOY_AXIS_LEFT_X, -1.0)
	if _screen._give != start - 1:
		_problems.append("Two pushes right and three left should end one lower, got %d from %d." % [_screen._give, start])
	# Straight through the centre to the other side, with no rest between: two clicks.
	for value: float in [0.7, 1.0, 0.2, -0.7, -1.0, -0.8, 0.0]:
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_X
		motion.axis_value = value
		_tree.root.push_input(motion)
	if _screen._give != start - 1:
		_problems.append("Right then left should end where it began, got %d." % (_screen._give - start + 1))
	_focus_to("ahead")
	_stick(JOY_AXIS_LEFT_X, 1.0)
	if _screen._ahead != NanaCase.AHEAD_STEP_M:
		_problems.append("One push right should be one click of the aim, got %d." % _screen._ahead)
	# Up and down walk the buttons one at a time, and never turn a dial.
	var stops: Array = _screen._stops
	var at: int = stops.find(_tree.root.gui_get_focus_owner())
	_stick(JOY_AXIS_LEFT_Y, 1.0)
	if stops.find(_tree.root.gui_get_focus_owner()) != posmod(at + 1, stops.size()):
		_problems.append("One push down should move on one button.")
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	if stops.find(_tree.root.gui_get_focus_owner()) != at or _screen._ahead != NanaCase.AHEAD_STEP_M:
		_problems.append("One push up should come back one button and leave the dial alone.")
	# The same on the park road: one push is one button, and one press is three stitches.
	_to("park")
	_open()
	_stick(JOY_AXIS_LEFT_Y, 1.0)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	_pad(JOY_BUTTON_A)
	await _frames()
	if (_book().reads as Array).size() != NanaCase.STITCH_PINGS:
		_problems.append("Down, up and A should listen once, heard %d." % (_book().reads as Array).size())


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws one layout and stretches it to the window; a bigger text size
	# is a smaller layout.
	for logical: Vector2i in LOGICALS:
		for face: String in FACES:
			_to(face)
			var viewport := SubViewport.new()
			viewport.size = WINDOW
			viewport.size_2d_override = logical
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := NanaUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = PlayerText.glue(NanaCase.line("heard") % [SP811.integer(NanaCase.ROW_MAX), SP811.number(NanaCase.fix_give(NanaCase.ROW_MAX), 1)])
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [face, logical, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: NanaUI, viewport: SubViewport) -> String:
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
