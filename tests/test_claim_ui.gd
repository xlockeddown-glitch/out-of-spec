extends RefCounted
## Roz's claim board screen (slice 381): the hook scale page and the map page.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const SEED: int = 381
const LOGICAL := Vector2i(1920, 1080)

var _tree: SceneTree
var _holder: Button
var _screen: ClaimUI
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
		GameState.claim_secret = ClaimCase.draw_secret(SEED)
		GameState.claim_state = ClaimCase.clean()
		_stand(ClaimCase.BOARD_AT)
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


## Seam 0 of this seed, known to the test even when a guest's farm has no secret.
func _seam() -> Vector2:
	var seams: Array = ClaimCase.draw_secret(SEED).seams
	return Vector2(seams[0][0], seams[0][1])


func _open(view: String) -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not ClaimUI.open_for(_holder, view):
		_problems.append("Couldn't open %s: '%s', panel open %s" % [view, ClaimUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(ClaimUI.GROUP) as ClaimUI
	if _screen == null:
		_screen = ClaimUI.new()
		_screen._view = view
		_tree.root.add_child(_screen)


func _press(prefix: String) -> void:
	var button: Button = _helper._find_button(_screen, prefix)
	if button == null or button.disabled:
		_problems.append("Missing or disabled: " + prefix)
		return
	button.grab_focus()
	button.pressed.emit()


func _shows(text: String) -> bool:
	for label: Label in _screen.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and text in label.text:
			return true
	return false


func _all_text() -> String:
	var said: PackedStringArray = []
	for node: Node in _screen.find_children("*", "", true, false):
		if node is Label:
			said.append((node as Label).text)
		elif node is Button:
			said.append((node as Button).text)
	return "\n".join(said)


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


## Met, scooped and (when asked) both readings and weighed.
func _ready_to(stage: String) -> void:
	var state: Dictionary = GameState.claim_state
	state.called = true
	state.met = true
	if stage == "met":
		return
	state.scooped = true
	if stage == "scooped":
		return
	var secret: Dictionary = GameState.claim_secret
	state.hook = ["empty", "tin"]
	state.readings = { "empty": secret.hook_offset_kg, "tin": snappedf(secret.wax_kg + secret.hook_offset_kg, 0.01) }
	if stage == "read":
		return
	state.weighed = true


func _line(seam: Vector2, true_bearing: float, distance: float, error: float) -> Dictionary:
	var from: Vector2 = seam - OrePocket.way(true_bearing) * distance
	return { "from": [from.x, from.y], "bearing": fposmod(true_bearing + error, 360.0) }


## Two lines on `seam` from `distance`, `apart` deg apart, with these encoder errors.
func _lines(apart: float, error_a: float, error_b: float, distance: float = 18.0) -> Array:
	var seam: Vector2 = _seam()
	var toward: float = OrePocket.bearing_deg(seam, ClaimCase.CENTER) + 180.0
	return [_line(seam, toward + apart * 0.5, distance, error_a), _line(seam, toward - apart * 0.5, distance, error_b)]


## Puts the stake as the host's plant does.
func _plant(lines: Array, at: Vector2) -> Dictionary:
	var seam: Vector2 = _seam()
	var result: Dictionary = ClaimCase.judge(at, lines, seam)
	var placed: Dictionary = { "at": [at.x, at.y], "miss": result.miss, "cause": result.cause, "good": result.good }
	if result.good:
		placed.seam = [seam.x, seam.y]
		placed.true_bearings = lines.map(func(row: Dictionary) -> float:
			return OrePocket.bearing_deg(Vector2(row.from[0], row.from[1]), seam))
	var state: Dictionary = GameState.claim_state
	state.lines = lines
	state.stake = placed
	state.tries = int(state.tries) + 1
	return placed


## A stake that the host would judge `cause`: "" for a good one.
func _stake_for(cause: String) -> Dictionary:
	for step: int in range(1, 40):
		var e: float = step * 0.25
		var lines: Array = []
		var shift := Vector2.ZERO
		match cause:
			"":
				lines = _lines(90.0, 0.05, 0.05)
			"planted":
				lines = _lines(90.0, 0.0, 0.0)
				shift = Vector2(e + 1.0, 0.0)
			"mixed":
				lines = _lines(90.0, e, -e)
			"shallow":
				lines = _lines(160.0, e, e)  # from opposite sides, nearly facing
			"encoder":
				lines = _lines(90.0, e, e)
		var cross: Vector2 = ClaimCase.crossing(lines)
		if not cross.is_finite():
			continue
		var at: Vector2 = cross + shift
		var judged: Dictionary = ClaimCase.judge(at, lines, _seam())
		if judged.cause == cause and (cause == "") == bool(judged.good):
			return _plant(lines, at)
	_problems.append("Couldn't build a stake for cause '%s'." % cause)
	return {}


# --- Tests ------------------------------------------------------------------------

func test_pages_open_focus_and_close() -> String:
	return await _run(_pages)


func _pages() -> void:
	_ready_to("scooped")
	for view: String in ClaimUI.VIEWS:
		RoverController.input_blocked = view == "board"
		var blocked: bool = RoverController.input_blocked
		_open(view)
		ClaimUI.open_for(_holder, "hook")
		if _tree.get_nodes_in_group(ClaimUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree):
			_problems.append("Expected one modal for " + view)
		if not RoverController.input_blocked:
			_problems.append("Movement not blocked on " + view)
		var first: Button = _screen._stops.front()
		if _tree.root.gui_get_focus_owner() != first:
			_problems.append("No first focus on " + view)
		if view == "hook" and first.text != ClaimCase.line("ui_read_empty"):
			_problems.append("The hook page should start on the empty hook.")
		if view == "board" and first != _screen._close:
			_problems.append("The board page should start on Close.")
		if view == "hook":
			_pad(JOY_BUTTON_B)
		else:
			_key(KEY_ESCAPE)
		await _frames()
		if is_instance_valid(_screen) or RoverController.input_blocked != blocked or not _holder.has_focus():
			_problems.append("Didn't close and restore for " + view)
	if not ClaimUI.open_for(_holder, "board"):
		_problems.append("Board should open by the post.")
	_screen = _tree.get_first_node_in_group(ClaimUI.GROUP) as ClaimUI
	_stand(ClaimCase.BOARD_AT + Vector2(ClaimCase.BOARD_M + ClaimUI.REACH_SLACK + 1.0, 0.0))
	await _frames()
	if is_instance_valid(_screen):
		_problems.append("The screen stayed open after walking away.")
	if ClaimUI.open_for(_holder, "board"):
		_problems.append("Opened from too far away.")
	CoopWalkers.out.erase(GameState.local_player_id)
	if ClaimUI.open_for(_holder, "hook"):
		_problems.append("Opened from the rover.")
	_stand(ClaimCase.BOARD_AT)
	if ClaimUI.open_for(_holder, "nowhere"):
		_problems.append("Opened a page that isn't there.")


func test_hook_by_keyboard_and_pad() -> String:
	return await _run(_hook_keys)


func _hook_keys() -> void:
	_ready_to("met")
	GameState.claim_state.scooped = false
	_open("hook")
	if not _shows(ClaimCase.line("need_scooped")) or not _helper._find_button(_screen, ClaimCase.line("ui_hang_tin")).disabled:
		_problems.append("The scale should wait for a scoop.")
	GameState.claim_state.scooped = true
	_open("hook")
	if not _shows(ClaimCase.line("ui_no_reading")) or _screen._dial.shown:
		_problems.append("The dial should start empty.")
	_key(KEY_ENTER)
	var empty: float = GameState.claim_secret.hook_offset_kg
	if GameState.claim_state.hook != ["empty"]:
		_problems.append("Enter didn't read the empty hook.")
		return
	if not _screen._dial.shown or not is_equal_approx(_screen._dial.reading, empty) \
			or not _shows(ClaimCase.line("ui_reading_empty") % SP811.number(empty, 2)):
		_problems.append("The dial or readout doesn't show the empty hook.")
	if is_zero_approx(empty):
		_problems.append("The empty hook must not read zero.")
	_key(KEY_TAB)
	_pad(JOY_BUTTON_A)
	if GameState.claim_state.hook != ["empty", "tin"]:
		_problems.append("Tab and pad A didn't hang the tin.")
		return
	var tin: float = GameState.claim_state.readings.tin
	if not is_equal_approx(_screen._dial.reading, tin) or not _shows(ClaimCase.line("weigh_question")):
		_problems.append("The dial should move to the tin and ask the question.")
	var answers: int = 0
	for button: Button in _screen._stops:
		if str(button.get_meta(&"station_key", "")).begins_with("answer_"):
			answers += 1
	if answers != 3:
		_problems.append("Expected three answers, got %d." % answers)


func test_weigh_wrong_then_right() -> String:
	return await _run(_weighing)


func _weighing() -> void:
	_ready_to("read")
	_open("hook")
	var options: Array[Dictionary] = ClaimCase.weigh_options(GameState.claim_state, SEED)
	for option: Dictionary in options:
		if option.kind == ClaimCase.RIGHT_WEIGH:
			continue
		_press(SP811.number(float(option.kg), 2) + " kg")
		if bool(GameState.claim_state.weighed) or _screen._message.text != ClaimCase.line("weigh_hint_" + str(option.kind)):
			_problems.append("A wrong answer should give its hint and not weigh: " + str(option.kind))
	for option: Dictionary in options:
		if option.kind == ClaimCase.RIGHT_WEIGH:
			_press(SP811.number(float(option.kg), 2) + " kg")
			var right: String = SP811.number(float(option.kg), 2)
			if not bool(GameState.claim_state.weighed) or not _shows(ClaimCase.line("ui_weighed") % right) \
					or _screen._message.text != ClaimCase.line("ui_weigh_right"):
				_problems.append("The right answer should weigh and say so.")
	if _helper._find_button(_screen, ClaimCase.line("ui_read_empty")) == null or _all_text().contains(ClaimCase.line("weigh_question")):
		_problems.append("After weighing the readings stay and the question goes.")


func test_board_steps_and_every_cause() -> String:
	return await _run(_causes)


func _causes() -> void:
	_ready_to("scooped")
	_open("board")
	if not _shows(ClaimCase.line("ui_not_yet")) or not _shows(ClaimCase.line("ui_next_weigh")):
		_problems.append("Before weighing the board should say to weigh.")
	_ready_to("weighed")
	GameState.claim_changed.emit()
	if not _shows(ClaimCase.line("ui_no_lines")) or not _shows(ClaimCase.line("ui_next_lines") % Controls.prompt(&"survey")):
		_problems.append("No lines: should say to shoot.")
	var two: Array = _lines(90.0, 1.0, 1.0)
	GameState.claim_state.lines = [two[0]]
	GameState.claim_changed.emit()
	if not _shows(ClaimCase.line("ui_next_one") % Controls.prompt(&"survey")) \
			or not _shows(ClaimCase.line("ui_line") % ["1", SP811.number(float(two[0].bearing), 1)]):
		_problems.append("One line: should show it and ask for another.")
	GameState.claim_state.lines = two
	GameState.claim_changed.emit()
	var angle: String = SP811.number(ClaimCase.crossing_angle_deg(two), 0)
	if not _shows(ClaimCase.line("ui_next_plant") % Controls.prompt(&"interact")) or not _shows(ClaimCase.line("ui_angle") % angle) \
			or _screen._map.view.crossing.is_empty():
		_problems.append("Crossing lines: should show the angle, the ring and say to plant.")
	GameState.claim_state.lines = _lines(5.0, 0.0, 0.0)
	GameState.claim_changed.emit()
	if not _shows(ClaimCase.line("no_cross")):
		_problems.append("Lines that don't cross should say so.")
	for cause: String in ClaimCase.CAUSES:
		GameState.claim_state.stake = {}
		var stake: Dictionary = _stake_for(cause)
		if stake.is_empty():
			continue
		GameState.claim_changed.emit()
		var miss: String = SP811.number(float(stake.miss), 1)
		if not _shows(ClaimCase.stake_line(stake)) or not _shows(miss) or not _shows(ClaimCase.line("ui_fix_" + cause)):
			_problems.append("Cause %s: missing the miss, why or what next." % cause)
		if (cause in ["encoder", "mixed"]) != _shows(ClaimCase.line("try_post")):
			_problems.append("Cause %s: the check post hint is wrong." % cause)
		if not _screen._map.view.stake.has("at") or _hidden_leak(stake) != "":
			_problems.append("Cause %s: %s" % [cause, _hidden_leak(stake)])
	GameState.claim_state.stake = {}
	var good: Dictionary = _stake_for("")
	GameState.claim_changed.emit()
	if not _shows(ClaimCase.stake_line(good)) or not _shows(ClaimCase.line("ui_next_done")):
		_problems.append("A good stake should be celebrated.")
	var view: Dictionary = _screen._map.view
	if view.seam.is_empty() or (view.true_bearings as Array).size() != 2:
		_problems.append("After a good stake the map shows the seam and the true bearings.")
	for i: int in 2:
		var truth: String = SP811.number(float(good.true_bearings[i]), 1)
		if not _all_text().contains("true " + truth + "°") or not _all_text().contains(ClaimCase.line("clockwise")):
			_problems.append("Line %d: the true bearing and the encoder's lean are missing." % (i + 1))


## Why the screen gives the seam away before a good stake, or "".
func _hidden_leak(stake: Dictionary) -> String:
	var view: Dictionary = _screen._map.view
	if not (view.seam as Array).is_empty() or not (view.true_bearings as Array).is_empty() or not (view.encoder as Array).is_empty():
		return "the map has the seam before a good stake."
	var text: String = _all_text()
	var seam: Vector2 = _seam()
	for row: Dictionary in GameState.claim_state.lines:
		var truth: String = SP811.number(OrePocket.bearing_deg(Vector2(row.from[0], row.from[1]), seam), 1)
		if truth != SP811.number(float(row.bearing), 1) and text.contains(truth + "°"):
			return "a true bearing is on screen."
	for said: String in [ClaimCase.line("clockwise"), ClaimCase.line("anticlockwise"), ClaimCase.line("map_seam")]:
		if text.contains(said):
			return "the encoder's lean or the seam is named."
	if text.contains(SP811.number(seam.x, 1)) or text.contains(SP811.number(seam.y, 1)) or stake.has("seam"):
		return "the seam's place is on screen."
	return ""


func test_guest_sees_the_shared_view() -> String:
	return await _run(_guest)


func _guest() -> void:
	_ready_to("read")
	var options: Array[Dictionary] = ClaimCase.weigh_options(GameState.claim_state, SEED)
	FarmCommands.guest = true
	GameState.claim_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> String:
		_asked.append([action, arguments])
		return ""
	_open("hook")
	if not _shows(ClaimCase.line("ui_reading_tin") % SP811.number(float(GameState.claim_state.readings.tin), 2)):
		_problems.append("The guest should see the shared readings.")
	_press(ClaimCase.line("ui_read_empty"))
	await _frames()
	_press(SP811.number(float(options[0].kg), 2) + " kg")
	await _frames()
	if _asked != [[&"claim_hook", ["empty"]], [&"claim_weigh", [0]]]:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if not GameState.claim_secret.is_empty():
		_problems.append("The guest's screen drew a secret.")
	GameState.claim_secret = ClaimCase.draw_secret(SEED)
	_ready_to("weighed")
	var stake: Dictionary = _stake_for("encoder")
	GameState.claim_secret = {}
	_open("board")
	if not _shows(ClaimCase.stake_line(stake)) or _hidden_leak(stake) != "":
		_problems.append("The guest's board is wrong: " + _hidden_leak(stake))
	GameState.claim_secret = ClaimCase.draw_secret(SEED)
	GameState.claim_state.stake = {}
	_stake_for("")
	GameState.claim_secret = {}
	GameState.claim_changed.emit()
	if (_screen._map.view.seam as Array).is_empty():
		_problems.append("After a good stake the guest sees the seam too.")


func test_texts_fit_at_1280x720() -> String:
	return await _run(_fits)


func _fits() -> void:
	_ready_to("read")
	var cases: Array[Array] = [["hook", ""], ["board", "encoder"], ["board", ""], ["board", "mixed"]]
	# The project always draws a 1920x1080 layout and stretches it to the window.
	for window: Vector2i in [Vector2i(1280, 720), LOGICAL]:
		for row: Array in cases:
			var view: String = row[0]
			if view == "board":
				_ready_to("weighed")
				GameState.claim_state.stake = {}
				_stake_for(row[1])
			else:
				GameState.claim_state.weighed = false
			var viewport := SubViewport.new()
			viewport.size = window
			viewport.size_2d_override = LOGICAL
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := ClaimUI.new()
			screen._view = view
			viewport.add_child(screen)
			if view == "hook":
				screen._message.text = ClaimCase.line("weigh_hint_shown")
			await _frames(4)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s %s (%s): %s" % [view, row[1], window, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut or off the panel, or "".
func _clipped(screen: ClaimUI, viewport: SubViewport) -> String:
	var area := Rect2(Vector2.ZERO, viewport.get_visible_rect().size)
	var panel: Rect2 = screen._panel.get_global_rect()
	if not area.encloses(panel):
		return "the panel %s is off the screen %s" % [panel, area]
	if screen._side != null:
		var inside: Control = screen._side.get_child(0) as Control
		if inside.size.y > screen._side.size.y + 0.5:
			return "the notes need %s px but have %s" % [inside.size.y, screen._side.size.y]
	for node: Node in screen.find_children("*", "", true, false):
		if not node is Control or not (node as Control).is_visible_in_tree():
			continue
		var control: Control = node
		var rect: Rect2 = control.get_global_rect()
		if (control is Label or control is Button) and not panel.grow(1.0).encloses(rect):
			return "'%s' sits outside the panel" % _caption(control)
		if control is Label:
			var label: Label = control
			if label.text != "" and label.get_minimum_size().y > label.size.y + 0.5:
				return "'%s' is cut" % label.text
			if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.get_minimum_size().x > label.size.x + 0.5:
				return "'%s' is cut" % label.text
		if control is Button and control.get_combined_minimum_size().y > control.size.y + 0.5:
			return "'%s' is cut" % _caption(control)
	if screen._map != null and screen._map.size.x < 300.0:
		return "the map is too small"
	return ""


func _caption(control: Control) -> String:
	if control is Label:
		return (control as Label).text
	if control is Button:
		return (control as Button).text
	return control.name


func test_up_and_down_scroll_the_board() -> String:
	return await _run(_scrolling)


func _scrolling() -> void:
	_ready_to("weighed")
	_open("board")
	var tall := Control.new()
	tall.custom_minimum_size = Vector2(10.0, 4000.0)
	_screen._side.get_child(0).add_child(tall)
	await _frames(3)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	if _screen._side.scroll_vertical != 2 * ClaimUI.SCROLL_PX:
		_problems.append("Down twice should scroll the notes %d px, got %d." % [2 * ClaimUI.SCROLL_PX, _screen._side.scroll_vertical])
	_key(KEY_UP)
	if _screen._side.scroll_vertical != ClaimUI.SCROLL_PX:
		_problems.append("Up should scroll the notes back, got %d." % _screen._side.scroll_vertical)
	_pad(JOY_BUTTON_DPAD_DOWN)
	if _screen._side.scroll_vertical != 2 * ClaimUI.SCROLL_PX:
		_problems.append("The pad should scroll the notes too, got %d." % _screen._side.scroll_vertical)


func test_close_is_reached_while_busy() -> String:
	return await _run(_busy_focus)


func _busy_focus() -> void:
	_ready_to("scooped")
	FarmCommands.guest = true
	GameState.claim_secret = {}
	var answer: Array[bool] = [false]
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> String:
		while not answer[0]:
			await _tree.process_frame
		return ""
	_open("hook")
	_key(KEY_ENTER)
	if not _screen._busy:
		_problems.append("The screen should wait for the host.")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	answer[0] = true
	await _frames(3)
	if _screen._busy:
		_problems.append("The screen should be free once the host answers.")
