extends RefCounted
## The star scope's screen (slice 453): the sights, the workings and the three arrows.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const Case: GDScript = preload("res://tests/test_star_case.gd")
const SEED: int = 453
const LOGICAL := Vector2i(1920, 1080)
const BY_SHIP: Vector2 = StarCase.SHIP_STAND + Vector2(0.6, 1.0)
const BY_DATUM: Vector2 = StarCase.DATUM_STAND + Vector2(0.6, 1.0)

var _tree: SceneTree
var _holder: Button
var _screen: StarUI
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
		GameState.second_secret = SecondCase.draw_secret(SEED).merged({ StarCase.KEY: StarCase.draw_secret(SEED) })
		GameState.second_state = SecondCase.clean()
		GameState.quest_state[StarCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		GameClock.elapsed_days = Case._night(GameState)
		GameClock.morning_waits = false
		_at(0)
		_stand(BY_SHIP)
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
	if not StarUI.open_for(_holder):
		_problems.append("Couldn't open: '%s', panel open %s" % [StarUI.reach_problem(), QuestsUI.other_panel_open(_tree)])
	_screen = _tree.get_first_node_in_group(StarUI.GROUP) as StarUI
	if _screen == null:
		_screen = StarUI.new()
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


## Puts the scope where a player has got to: so many sights in the rules' order, a miss, the end.
func _at(sights: int, miss: String = "", done: bool = false) -> void:
	var state: Dictionary = Case._state_of(StarCase.draw_secret(SEED), Case.ALL.slice(0, sights))
	state.miss = miss
	state.tries = (1 if miss != "" else 0) + (1 if done else 0)
	state.done = done
	GameState.second_state[StarCase.KEY] = state


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	if SecondCase.problem(GameState.second_state) != "":
		_problems.append("The test's own state is off: " + SecondCase.problem(GameState.second_state))
	_open()
	StarUI.open_for(_holder)
	if _tree.get_nodes_in_group(StarUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _shows(StarCase.verdict(StarCase.of(GameState.second_state))) or _button("sight_west") == null or not _button("sight_east").has_focus():
		_problems.append("With nothing sighted the scope explains itself and starts on its first sight.")
	if _button("pick_pairs") != null or not _shows(StarCase.line("ui_no_answer")) or not _shows(StarCase.line("sky_clear")):
		_problems.append("There is nothing to tell the captain before anything is sighted, and the sky is clear.")
	if not _shows("North to south"):
		_problems.append("One line should notice that north to south agrees.")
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
	_stand(StarCase.SHIP_STAND + Vector2(0.0, StarCase.REACH_M + StarUI.REACH_SLACK + 1.0))
	await _frames()
	if is_instance_valid(_screen) or StarUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player walks away.")
	CoopWalkers.out.erase(GameState.local_player_id)
	if StarUI.open_for(_holder) or StarUI.reach_problem() != StarCase.line("on_foot"):
		_problems.append("It should not open from the rover.")
	_stand(BY_DATUM)
	if not StarUI.open_for(_holder) or StarUI.my_spot() != "datum":
		_problems.append("It should open at the datum's stand too.")
	_screen = _tree.get_first_node_in_group(StarUI.GROUP) as StarUI
	_screen.free()
	GameState.second_state.erase(StarCase.KEY)
	if StarUI.open_for(_holder) or StarUI.reach_problem() != StarCase.line("borrow_first"):
		_problems.append("It should not open before the scope is lent.")
	GameState.quest_state.erase(StarCase.QUEST_ID)
	if StarUI.open_for(_holder) or StarUI.reach_problem() != StarCase.line("not_asked"):
		_problems.append("It should not open before Orin asks.")


func test_the_whole_night_by_keyboard_and_pad() -> String:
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
	var count: int = 0
	for spot: String in StarCase.SPOTS:
		_stand(BY_SHIP if spot == "ship" else BY_DATUM)
		GameState.second_changed.emit()
		await _frames()
		for side: String in ["west", "east"]:
			for i: int in StarCase.SIGHTS_EACH:
				await _go("sight_" + side, count % 2 == 1)
				count += 1
				if _tree.root.gui_get_focus_owner() == null or not _screen.is_ancestor_of(_tree.root.gui_get_focus_owner()):
					_problems.append("The focus left the scope after sight %d." % count)
				if StarCase.of(GameState.second_state).sights.size() != count:
					_problems.append("Sight %d was not taken." % count)
			if _button("sight_" + side) != null:
				_problems.append("With both %s sights in at this stand its button should go." % side)
		if spot == "ship" and (_button("pick_pairs") != null or _button("pick_east") != null or not _shows(StarCase.line("ui_elsewhere"))):
			_problems.append("With one stand done no working from the sights can be told, and the other stand is pointed to.")
	if GameState.star_stage != "sighted" or _button("pick_pairs") == null or _button("pick_split") == null:
		_problems.append("Eight sights should open every working: %s" % GameState.star_stage)
	for said: String in StarCase.view(GameState).spots[1].lines:
		if not _shows(said):
			_problems.append("Every sight should be on the screen: " + said)
	var before: float = GameClock.elapsed_days
	await _go("pick_east", false)
	var state: Dictionary = StarCase.of(GameState.second_state)
	var cost: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
	if state.miss != "east" or absf(cost - StarCase.WRONG_HOURS) > 0.001 or state.done:
		_problems.append("East stars only should cost half an hour and end nothing: %.3f h" % cost)
	if not _shows(StarCase.miss_line(state, "east")):
		_problems.append("The scope should say what is wrong with east stars only.")
	await _go("pick_pairs", true)
	state = StarCase.of(GameState.second_state)
	if not state.done or GameState.star_stage != "done" or not _shows(StarCase.verdict(state)):
		_problems.append("The mean of the pairs should end it and say so.")
	if not _screen._close.has_focus() or _screen._stops.size() != 1:
		_problems.append("With the answer in only Close is left, and it has the focus.")
	if not _shows(StarCase.line("after_plain")) or not _shows(StarCase.line("after_arrows_head")):
		_problems.append("The last screen should say it plainly, under the three arrows.")
	for i: int in 3:
		var track: Control = _screen.find_child("Arrow%d" % i, true, false) as Control
		if track == null or track.size.x < 200.0 or not _shows(StarCase.arrow_line(StarCase.arrows(GameState)[i])):
			_problems.append("Arrow %d should be drawn with its figure." % i)
	if not is_instance_valid(_screen) or StarUI.reach_problem(StarUI.REACH_SLACK) != "":
		_problems.append("The last screen should stay up at the datum's stand.")


func test_the_scope_never_says_who_is_lost_until_the_end() -> String:
	return await _run(_neutral)


func _neutral() -> void:
	var seen: Array[String] = []
	_open()
	for step: Array in [[0, ""], [1, ""], [4, ""], [5, "split"], [8, ""], [8, "east"], [8, "west"], [8, "split"]]:
		_at(step[0], step[1])
		GameState.second_changed.emit()
		seen.append(_all_text())
	for text: String in seen:
		for word: String in Case.SPOILERS + ["colony is", "off by", "your map", "our map"]:
			if text.containsn(word):
				_problems.append("The scope says '%s'." % word)
	_at(8, "", true)
	GameState.second_changed.emit()
	if not _all_text().contains(StarCase.line("after_plain")):
		_problems.append("With the answer in, it says so.")


func test_daylight_and_dust_lock_the_sights_and_say_why() -> String:
	return await _run(_skies)


func _skies() -> void:
	GameClock.elapsed_days = Case._night(GameState, false, 14.0)
	_open()
	if _button("sight_east") == null or not _button("sight_east").disabled or not _shows(StarCase.line("daylight") % "19:30"):
		_problems.append("By day the sight buttons are locked and the scope says when the stars come out.")
	if not _screen._close.has_focus():
		_problems.append("With every sight locked the focus should be on Close.")
	_at(8)
	GameState.second_changed.emit()
	await _frames()
	if _button("pick_pairs") == null or _button("pick_pairs").disabled:
		_problems.append("The answer can be told by day.")
	_at(2)
	GameClock.elapsed_days = Case._night(GameState, true)
	_screen._changed()
	if _button("sight_west") == null or not _button("sight_west").disabled or not _shows(StarCase.line("storm")):
		_problems.append("In a dust storm the sights are locked and the scope says so.")
	GameClock.elapsed_days = Case._night(GameState)
	_screen._changed()
	if _button("sight_west") == null or _button("sight_west").disabled or not _shows(StarCase.line("sky_clear")):
		_problems.append("On the next clear night the sights open again.")


func test_guest_presses_go_to_the_host() -> String:
	return await _run(_guest)


func _guest() -> void:
	_at(8)
	FarmCommands.guest = true
	GameState.second_secret = {}
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		_asked.append([action, arguments])
		return { "ok": true, "line": "The host said so." }
	_open()
	_press("pick_west")
	await _frames()
	_press("pick_pairs")
	await _frames()
	_at(1)
	GameState.second_changed.emit()
	_press("sight_west")
	await _frames()
	if _asked != [[&"star_answer", ["west"]], [&"star_answer", ["pairs"]], [&"star_sight", ["west"]]]:
		_problems.append("The guest's presses should go to the host: %s" % str(_asked))
	if _screen._message.text != "The host said so." or not GameState.second_secret.is_empty() or StarCase.of(GameState.second_state).done:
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
	_press("sight_east")
	if not _screen._busy:
		_problems.append("The scope should wait for the host.")
	for code: Key in [KEY_DOWN, KEY_UP, KEY_RIGHT, KEY_TAB]:
		_screen._stops[0].grab_focus()
		_key(code)
		if not _screen._close.has_focus() or _screen._close.disabled:
			_problems.append("%s should reach Close while waiting." % OS.get_keycode_string(code))
	answer[0] = true
	await _frames(3)
	if _screen._busy or _button("sight_east").disabled:
		_problems.append("The scope should be free once the host answers.")


func test_the_world_shows_where_the_scope_is_and_keeps_the_sign() -> String:
	return await _run(_world)


func _world() -> void:
	var site: StarScope = StarScope.build()
	_tree.root.add_child(site)
	var scope: Node3D = site.find_child("Scope", true, false)
	var sign: Node3D = site.find_child("PimSign", true, false)
	var ship: Node3D = site.find_child("ShipStand", true, false)
	var datum: Node3D = site.find_child("DatumStand", true, false)
	if not ship.visible or not scope.visible or not datum.visible or sign.visible or scope.position.distance_to(ship.position) > 2.0:
		_problems.append("Once it is lent both stands are out, and the scope starts by the ship.")
	GameState.second_state.erase(StarCase.KEY)
	GameState.second_changed.emit()
	if not ship.visible or not scope.visible or datum.visible or sign.visible:
		_problems.append("Before it is lent the scope waits by the ship.")
	_at(4)
	GameState.second_changed.emit()
	if not datum.visible or scope.position.distance_to(datum.position) > 2.0 or sign.visible:
		_problems.append("With the ship's sights in, the scope moves to the datum's stand.")
	_at(8, "", true)
	GameState.second_changed.emit()
	var words: Label3D = sign.find_child("Words", true, false) as Label3D
	if not sign.visible or datum.visible or words == null or words.text != StarCase.line("after_sign") or scope.position.distance_to(ship.position) > 2.0:
		_problems.append("When it is over Pim's sign stands at the datum, and the scope goes home.")
	site.free()
	# A farm loaded with the quest long done: the sign is there from the first frame.
	site = StarScope.build()
	_tree.root.add_child(site)
	if not (site.find_child("PimSign", true, false) as Node3D).visible:
		_problems.append("The sign should be there after a load.")
	GameState.quest_state.erase(StarCase.QUEST_ID)
	GameState.second_state.erase(StarCase.KEY)
	GameState.quests_changed.emit()
	if (site.find_child("ShipStand", true, false) as Node3D).visible or (site.find_child("Scope", true, false) as Node3D).visible:
		_problems.append("Before Orin asks there is no stand and no scope.")
	site.free()


func test_texts_fit_and_everything_can_be_read() -> String:
	return await _run(_fits)


func _fits() -> void:
	# The project always draws a 1920x1080 layout and stretches it to the window.
	for window: Vector2i in [Vector2i(1280, 720), LOGICAL]:
		for step: Array in [[0, "", false], [3, "", false], [8, "", false], [8, "east", false], [8, "split", false], [8, "", true]]:
			_at(step[0], step[1], step[2])
			var viewport := SubViewport.new()
			viewport.size = window
			viewport.size_2d_override = LOGICAL
			viewport.size_2d_override_stretch = true
			viewport.disable_3d = true
			_tree.root.add_child(viewport)
			var screen := StarUI.new()
			viewport.add_child(screen)
			await _frames(3)
			screen._message.text = StarCase.line("enough") % ["2", "east"] if step[0] < 8 else StarCase.line("too_far")
			await _frames(3)
			var why: String = _clipped(screen, viewport)
			if why != "":
				_problems.append("%s (%s): %s" % [step, window, why])
			screen.free()
			viewport.free()


## Why some text on `screen` is cut, off the panel or can't be scrolled to, or "".
func _clipped(screen: StarUI, viewport: SubViewport) -> String:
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
