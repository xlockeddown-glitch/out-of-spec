extends RefCounted
## Slice 483: Odile's page by pad, by keyboard and by mouse, at each text size; the way in from her
## talk; and the bucket, the meter and the count at the streams.

const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const FarmHelper := preload("res://tests/test_npc_view.gd")
const WINDOW := Vector2i(1536, 864)
## The project lays its screens out at this size, and a bigger text size is a smaller layout.
const LAYOUT := Vector2(1920, 1080)
const UP: String = "pucker_up"
const TEN: String = "ten_times_sourer"
const BY_CHAIR: Vector2 = PuckerCase.ODILE_AT + Vector2(0.6, 0.8)

var _tree: SceneTree
var _holder: Button
var _screen: PuckerBenchUI
var _problems: Array[String] = []
var _helper := StateHelper.new()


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
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		GameClock.morning_waits = false
		for id: String in [UP, TEN, PuckerCase.QUEST_STONE, PuckerCase.QUEST_LAKE]:
			GameState.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		_at("fished")
		_stand(BY_CHAIR)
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


func _at(mark: String, miss: String = "") -> void:
	GameState.pucker_state = {"mark": mark, "day": 2}
	if mark == "jars":
		GameState.pucker_state["most"] = true
	if miss != "":
		GameState.pucker_state["miss"] = miss
	if PuckerCase.problem(GameState.pucker_state) != "":
		_problems.append("The test's own state is off: %s" % GameState.pucker_state)


func _open() -> void:
	if is_instance_valid(_screen):
		_screen.free()
	if not PuckerBenchUI.open_for(_holder):
		_problems.append("Couldn't open: '%s'" % PuckerBenchUI.reach_problem())
	_screen = _tree.get_first_node_in_group(PuckerBenchUI.GROUP) as PuckerBenchUI


func _button(key: String) -> Button:
	for node: Node in _screen.find_children("*", "Button", true, false):
		if str(node.get_meta(&"station_key", "")) == key and not node.is_queued_for_deletion():
			return node as Button
	return null


func _all_text() -> String:
	var said: PackedStringArray = []
	for node: Node in _screen.find_children("*", "", true, false):
		if (node is Label or node is Button) and not node.is_queued_for_deletion():
			said.append(str(node.get(&"text")))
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


## Steps to a button and presses it, by the pad alone or by the keyboard alone.
func _go(key: String, by_pad: bool) -> void:
	for i: int in 14:
		var focused: Control = _tree.root.gui_get_focus_owner()
		if focused == null:
			break
		if str(focused.get_meta(&"station_key", "")) == key:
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


# --- Tests ------------------------------------------------------------------------

func test_opens_in_reach_and_closes() -> String:
	return await _run(_opening)


func _opening() -> void:
	RoverController.input_blocked = false
	_open()
	PuckerBenchUI.open_for(_holder)
	if _tree.get_nodes_in_group(PuckerBenchUI.GROUP).size() != 1 or not QuestsUI.other_panel_open(_tree) or not RoverController.input_blocked:
		_problems.append("Expected one modal that blocks movement.")
	if not _button("bottles_3").has_focus():
		_problems.append("The first choice should have the focus.")
	_key(KEY_ESCAPE)
	await _frames()
	if is_instance_valid(_screen) or RoverController.input_blocked or not _holder.has_focus():
		_problems.append("Escape should close it and give the focus back.")
	_open()
	_pad(JOY_BUTTON_B)
	await _frames()
	if is_instance_valid(_screen) or not _holder.has_focus():
		_problems.append("B should close it and give the focus back.")
	_open()
	_stand(PuckerCase.ODILE_AT + Vector2(0.0, PuckerCase.TALK_M + PuckerBenchUI.REACH_SLACK + 1.0))
	await _frames()
	if is_instance_valid(_screen) or PuckerBenchUI.open_for(_holder):
		_problems.append("It should close, and stay shut, when the player is out of reach.")
	_stand(BY_CHAIR)
	var other := ColorRect.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	_tree.root.add_child(other)
	if PuckerBenchUI.open_for(_holder):
		_problems.append("It should not open beside another panel.")
	other.free()
	GameState.quest_state.erase(UP)
	if PuckerBenchUI.open_for(_holder):
		_problems.append("It should not open before the quest.")
	_open_opening_quest()
	_at("jars")
	GameState.pucker_state.erase("most")
	if PuckerBenchUI.open_for(_holder):
		_problems.append("The second jar opened before the pour.")
	for mark: String in ["none", "met", "q1", "flows", "culprit", "q2", "clear", "stocked", "q7"]:
		_at(mark)
		if PuckerBenchUI.open_for(_holder):
			_problems.append("There is no page at '%s'." % mark)
	_screen = _tree.get_first_node_in_group(PuckerBenchUI.GROUP) as PuckerBenchUI


func test_all_three_pages_by_pad() -> String:
	return await _run(_playing.bind(true))


func test_all_three_pages_by_keyboard() -> String:
	return await _run(_playing.bind(false))


func _playing(by_pad: bool) -> void:
	_open()
	var hour: float = PuckerCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
	var before: float = GameClock.elapsed_days
	# The third bottle isn't taken, and says why.
	await _go("bottles_7", by_pad)
	await _go("bottles_10", by_pad)
	await _go("bottles_3", by_pad)
	if not _shows(PuckerCase.line("two_most")) or (_screen._chosen["bottles"] as Array).size() != 2:
		_problems.append("A third bottle should be refused with its words.")
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "7_10" or not _shows(PuckerCase.hint("7_10")) or not _shows(PuckerCase.line("bench_took")):
		_problems.append("7 and 10 should bring their hint: %s" % GameState.pucker_state)
	if not is_equal_approx(GameClock.elapsed_days - before, hour):
		_problems.append("The wrong answer should cost an hour.")
	# The paid miss let go of both. Picked in any order, sent in the shelf's.
	if not _screen._chosen.is_empty():
		_problems.append("A paid miss should let go of the choices: %s" % _screen._chosen)
	await _go("bottles_7", by_pad)
	await _go("bottles_3", by_pad)
	await _go("send", by_pad)
	if GameState.pucker_stage != "set" or not _shows(PuckerCase.line("set_ask")) or _button("send") == null:
		_problems.append("3 and 7 should bring the next page: %s" % GameState.pucker_state)
	await _go("lake_ph_" + PuckerCase.lake_value("7"), by_pad)
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "only_7" or not _shows(PuckerCase.hint("only_7")):
		_problems.append("The one-bottle pH should bring its hint: %s" % GameState.pucker_state)
	await _go("lake_ph_" + PuckerCase.lake_value("3+7"), by_pad)
	await _go("send", by_pad)
	if GameState.pucker_stage != "q1" or is_instance_valid(_screen):
		_problems.append("The right pH should end the quest and close the page: %s" % GameState.pucker_state)
	_at("sours")
	_open()
	await _go("stream_rust", by_pad)
	await _go("send", by_pad)
	if not _shows(PuckerCase.line("bench_pick")) or GameState.pucker_state.has("miss"):
		_problems.append("Half an answer should be asked for the rest, for free.")
	await _go("times_2", by_pad)
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "rust_2" or not _shows(PuckerCase.hint("rust_2")):
		_problems.append("Two times should bring its hint: %s" % GameState.pucker_state)
	await _go("stream_rust", by_pad)
	await _go("times_100", by_pad)
	await _go("send", by_pad)
	if GameState.pucker_stage != "culprit" or is_instance_valid(_screen):
		_problems.append("The right answer should close the page: %s" % GameState.pucker_state)


## Pressing twice where one press was meant must not answer the page that comes next.
func test_a_double_press_never_answers_the_next_page() -> String:
	return await _run(func() -> void:
		for by_pad: bool in [true, false]:
			_at("fished")
			_open()
			await _go("bottles_3", by_pad)
			await _go("bottles_7", by_pad)
			await _go("send", by_pad)
			if GameState.pucker_stage != "set" or _screen._stops[0].get_meta(&"station_key") != _focused_key():
				_problems.append("The new page should start at its first choice, not '%s'." % _focused_key())
			if by_pad:
				_pad(JOY_BUTTON_A)
			else:
				_key(KEY_ENTER)
			await _frames()
			if GameState.pucker_stage != "set":
				_problems.append("A second press answered the page unread: %s" % GameState.pucker_state)
		# The same when a friend turns the page.
		_at("fished")
		_open()
		_button("send").grab_focus()
		_at("set")
		GameState.pucker_changed.emit()
		if _screen._stops[0].get_meta(&"station_key") != _focused_key():
			_problems.append("A page turned by a friend should start at its first choice, not '%s'." % _focused_key()))


## A wrong answer costs its hour once, however fast Send is pressed again; on purpose it costs again.
func test_a_double_press_pays_for_one_wrong_answer() -> String:
	return await _run(func() -> void:
		for id: String in [PuckerCase.QUEST_STONE, PuckerCase.QUEST_LAKE]:
			GameState.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		_open_drop_quest()
		_open_fan_quest()
		_open_opening_quest()
		var answers: Dictionary = {
			"fished": ["7_10", ["bottles_7", "bottles_10"]],
			"basket": ["stone", ["why_stone"]],
			"titrated": ["loose", ["kg_" + PuckerCase.dose_choices()[0], "sure_" + PuckerCase.doubt_choices()[1]]],
			"q5": ["first", ["days_35"]],
			"drains": ["seven", ["drain_7"]],
			"q6": ["jar_c", ["jar_c"]],
			"poured": ["sum", ["kg_2.6"]],
		}
		for as_guest: bool in [false, true]:
			for way: String in ["pad", "enter", "mouse"]:
				for mark: String in answers:
					var why: String = await _miss_twice(way, mark, answers[mark][0], answers[mark][1], as_guest)
					FarmCommands.guest = false
					if why != "":
						_problems.append("%s by %s, %s: %s" % [mark, way, "guest" if as_guest else "solo", why]))


func _miss_twice(way: String, mark: String, miss: String, picks: Array, as_guest: bool) -> String:
	var viewport := SubViewport.new()
	viewport.size = WINDOW
	viewport.size_2d_override = Vector2i(LAYOUT)
	viewport.size_2d_override_stretch = true
	viewport.disable_3d = true
	_tree.root.add_child(viewport)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
	_at(mark)
	FarmCommands.guest = as_guest
	FarmCommands.remote = func(_action: StringName, arguments: Array) -> Variant:
		await _tree.process_frame
		# The host's side: its state and its clock are here before its answer.
		FarmCommands.guest = false
		var done: String = GameState.pucker_do(arguments[0], arguments[1], GameState.local_player_id)
		FarmCommands.guest = true
		return done
	_screen = PuckerBenchUI.new()
	viewport.add_child(_screen)
	await _frames(4)
	var why: String = await _miss_on_page(viewport, way, mark, miss, picks)
	if is_instance_valid(_screen):
		_screen.free()
	viewport.free()
	return why


func _miss_on_page(viewport: SubViewport, way: String, mark: String, miss: String, picks: Array) -> String:
	var start: float = GameClock.elapsed_days
	for hours: int in [1, 2]:
		for key: String in picks:
			_press_at(viewport, way, key)
			await _frames(3)
		_screen._side.ensure_control_visible(_button("send"))
		await _frames(2)
		var spot := InputEventMouseButton.new()
		spot.button_index = MOUSE_BUTTON_LEFT
		spot.position = _button("send").get_global_rect().get_center()
		spot.global_position = spot.position
		_press_at(viewport, way, "send")
		await _frames(4)
		if _screen._busy or not _screen._stops[0].has_focus() or not _screen._chosen.is_empty():
			return "After miss %d it should start over at its first choice." % hours
		# The second press, where the first one was.
		if way == "mouse":
			for down: bool in [true, false]:
				spot.pressed = down
				viewport.push_input(spot.duplicate(), true)
		else:
			_input_at(viewport, way, _screen._stops[0], true)
			_input_at(viewport, way, _screen._stops[0], false)
		await _frames(4)
		var spent: float = (GameClock.elapsed_days - start) * GameClock.HOURS_PER_DAY
		if absf(spent - hours * PuckerCase.WRONG_HOURS) > 0.05 or GameState.pucker_stage != mark or str(GameState.pucker_state.get("miss", "")) != miss:
			return "Miss %d left %.2f h spent and %s." % [hours, spent, GameState.pucker_state]
		if not _shows(PuckerCase.line("bench_took")):
			return "A second press erased the hour message."
		if not _shows(PuckerCase.hint(miss)):
			return "The hint went away after miss %d." % hours
		# Send itself, with nothing picked since: no bottles at all is an answer too, but not here.
		if _screen._chosen.is_empty():
			_press_at(viewport, way, "send")
			await _frames(4)
			if not _shows(PuckerCase.line("bench_pick")) or GameClock.elapsed_days - start > (hours + 0.05) / GameClock.HOURS_PER_DAY:
				return "Send with nothing picked should say so."
		elif way == "mouse":
			return "The second click landed on a choice: Send with nothing picked went untested."
		_screen._chosen.clear()
		_screen._refresh()
		await _frames(2)
	return ""


## On every page with a question, pressing on where it opens leaves it unanswered.
func test_the_first_stop_never_answers_a_page() -> String:
	return await _run(func() -> void:
		_open_drop_quest()
		_open_fan_quest()
		_open_opening_quest()
		for mark: String in PuckerCase.MISSES:
			_at(mark)
			_open()
			if _focused_key() in ["", "send", "close"]:
				_problems.append("'%s' should open on a choice, not '%s'." % [mark, _focused_key()])
			# A wrong answer leaves the stage alone: it costs a miss and a day.
			var before_miss: Variant = GameState.pucker_state.get("miss")
			var before_day: float = GameClock.elapsed_days
			for i: int in 3:
				_pad(JOY_BUTTON_A)
				await _frames()
				if GameState.pucker_stage != mark or GameState.pucker_state.get("miss") != before_miss or GameClock.elapsed_days != before_day:
					_problems.append("Pressing on at the first stop answered '%s': %s." % [mark, GameState.pucker_state])
					break)


func test_turning_to_each_page_keeps_first_stop_safe() -> String:
	return await _run(func() -> void:
		for id: String in [PuckerCase.QUEST_STONE, PuckerCase.QUEST_LAKE]:
			GameState.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		_open_drop_quest()
		_open_fan_quest()
		_open_opening_quest()
		for way: String in ["pad", "enter", "mouse"]:
			for mark: String in PuckerCase.MISSES:
				_at("none")
				_open_or_turn_to(mark)
				var before_day: float = GameClock.elapsed_days
				for count: int in [2, 3]:
					for _i: int in count:
						if way == "pad":
							_pad(JOY_BUTTON_A)
						elif way == "enter":
							_key(KEY_ENTER)
						else:
							(_screen._stops[0] as Button).pressed.emit()
						await _frames()
					if GameState.pucker_stage != mark or GameState.pucker_state.has("miss") or GameClock.elapsed_days != before_day:
						_problems.append("'%s' by %s (%d presses) changed %s." % [mark, way, count, GameState.pucker_state])
						break)


func _open_or_turn_to(mark: String) -> void:
	_at("fished")
	_open()
	_at(mark)
	GameState.pucker_changed.emit()


func test_quests_three_and_four_pages_by_pad() -> String:
	return await _run(_playing_q34.bind(true))


func test_quests_three_and_four_pages_by_keyboard() -> String:
	return await _run(_playing_q34.bind(false))


func _playing_q34(by_pad: bool) -> void:
	for id: String in [PuckerCase.QUEST_STONE, PuckerCase.QUEST_LAKE]:
		GameState.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	_at("basket")
	_open()
	var before: float = GameClock.elapsed_days
	await _go("why_scale", by_pad)
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "scale" or not _shows(PuckerCase.hint("scale")) or _shows(PuckerCase.line("bench_took")):
		_problems.append("Scale should show its hint with no word of an hour: %s" % GameState.pucker_state)
	if GameClock.elapsed_days != before:
		_problems.append("Scale should not move the clock.")
	await _go("why_stone", by_pad)
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "stone" or not _shows(PuckerCase.hint("stone")) or not _shows(PuckerCase.line("bench_took")):
		_problems.append("Stone should cost an hour and show its hint: %s" % GameState.pucker_state)
	await _go("why_coat", by_pad)
	await _go("send", by_pad)
	if GameState.pucker_stage != "why" or is_instance_valid(_screen):
		_problems.append("Coat should advance to why and close: %s" % GameState.pucker_state)
	_at("drops")
	_open()
	await _go("volume_275", by_pad)
	await _go("send", by_pad)
	if str(GameState.pucker_state.get("miss", "")) != "275" or not _shows(PuckerCase.hint("275")):
		_problems.append("275 should bring its hint: %s" % GameState.pucker_state)
	await _go("volume_339", by_pad)
	await _go("send", by_pad)
	if GameState.pucker_stage != "q4" or is_instance_valid(_screen):
		_problems.append("339 should advance to q4 and close: %s" % GameState.pucker_state)


func _open_drop_quest() -> void:
	GameState.quest_state[PuckerCase.QUEST_DROP] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


## Check on the press itself. A later reach check in _process would mask a stray jar page.
func test_volume_closes_before_the_jar_quest_opens() -> String:
	return await _run(func() -> void:
		GameState.quest_state.erase(PuckerCase.QUEST_DROP)
		GameState.lab_xp = GameState.xp_for_level(22)
		_at("drops")
		_open()
		_button("volume_339").pressed.emit()
		_button("send").pressed.emit()
		if GameState.pucker_stage != "q4" or PuckerCase.bench_open(GameState) or not _screen.is_queued_for_deletion():
			_problems.append("The right volume should close the bench immediately, with no jar page."))


## Press or release on this viewport. For the mouse, use the button's actual position.
func _input_at(viewport: Viewport, way: String, button: Button, down: bool) -> void:
	if way == "mouse":
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = button.get_global_rect().get_center()
		click.global_position = click.position
		if down:
			var move := InputEventMouseMotion.new()
			move.position = click.position
			move.global_position = click.position
			viewport.push_input(move, true)
		click.pressed = down
		viewport.push_input(click, true)
	elif way == "pad":
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = down
		viewport.push_input(pad)
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		viewport.push_input(key)


func _press_at(viewport: Viewport, way: String, key: String) -> void:
	var button: Button = _button(key)
	if button == null or button.disabled or not button.is_visible_in_tree():
		_problems.append("Missing or disabled button '%s'." % key)
		return
	if way == "mouse":
		_screen._side.ensure_control_visible(button)
	else:
		for i: int in _screen._stops.size():
			if button.has_focus():
				break
			if way == "pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_DPAD_DOWN
				pad.pressed = true
				viewport.push_input(pad)
			else:
				var arrow := InputEventKey.new()
				arrow.keycode = KEY_DOWN
				arrow.pressed = true
				viewport.push_input(arrow)
		if not button.has_focus():
			_problems.append("Couldn't reach %s by %s." % [key, way])
			return
	_input_at(viewport, way, button, true)
	_input_at(viewport, way, button, false)


func _play_drop(viewport: SubViewport, way: String) -> String:
	_open_drop_quest()
	_at("q4")
	_screen = PuckerBenchUI.new()
	viewport.add_child(_screen)
	await _frames(4)
	if not is_instance_valid(_screen) or not _screen.is_inside_tree() or not _shows("0.30 mL") or not _shows("pH 3.5"):
		return "The jar didn't open with its two readings."
	var start: float = GameClock.elapsed_days
	for mark: String in ["q4", "titrated", "dosed", "refuge"]:
		if not is_instance_valid(_screen) or not _screen.is_inside_tree() or _screen._page != mark:
			return "Expected the page at %s, got %s." % [mark, GameState.pucker_state]
		var first: Button = _screen._stops[0]
		if not first.has_focus():
			return "The first stop doesn't have focus at %s." % mark
		var key: String = first.get_meta(&"station_key")
		var before: Dictionary = GameState.pucker_state.duplicate()
		for i: int in 3:
			_press_at(viewport, way, key)
			await _frames(3)
			if not is_instance_valid(_screen) or not _screen.is_inside_tree() or GameState.pucker_state != before or GameClock.elapsed_days != start:
				return "Press %d at %s answered the page." % [i + 1, mark]
		var actions: Array = []
		match mark:
			"q4":
				if _screen._taps != 3 or not _shows("0.60 mL"):
					return "The three taps didn't each add one drop."
				_screen._refresh()
				await _frames(3)
				if not is_instance_valid(_screen) or not _screen.is_inside_tree() or _screen._taps != 3:
					return "A redraw emptied the jar."
				_press_at(viewport, way, "fresh")
				if _screen._taps != 0:
					return "Fresh jar didn't start over."
				# Return to the first stop, then hold it. No wall clock time passes in this loop.
				_press_at(viewport, way, "drop")
				_input_at(viewport, way, _screen._drop, true)
				for tick: int in 39:
					_screen._process(0.01)
				if _screen._taps != 2:
					return "The hold ran before 0.4 s."
				_screen._process(0.01)
				if _screen._taps != 3:
					return "The hold didn't start at 0.4 s."
				_screen._process(0.3)
				if _screen._taps != 6:
					return "The rate should stay at ten drops a second on a slow frame."
				for tick: int in 94:
					_screen._process(0.1)
				_input_at(viewport, way, _screen._drop, false)
				_screen._process(0.1)
				if _screen._holding or _screen._taps != 100 or not _shows("10.30 mL") or not _shows("pH 7.0"):
					return "At release the jar says %s." % _all_text()
				actions = ["end"]
			"titrated":
				actions = ["kg_37.7", "sure_4.6", "send"]
			"dosed":
				actions = ["home_drip", "send"]
			"refuge":
				if GameState.pucker_refuge != "drip":
					return "The second card didn't build The Drip."
				actions = ["guess_less", "send"]
		for action: String in actions:
			if not is_instance_valid(_screen) or not _screen.is_inside_tree():
				return "Closed before %s." % action
			_press_at(viewport, way, action)
			await _frames(3)
	if is_instance_valid(_screen) or GameState.pucker_state.get("guess") != "less" or GameClock.elapsed_days != start:
		return "The guess didn't close the bench for free: %s." % GameState.pucker_state
	return ""


func test_quest_five_by_each_input_at_each_size() -> String:
	return await _run(func() -> void:
		for size: float in GameSettings.TEXT_SIZES:
			for way: String in ["pad", "enter", "mouse"]:
				var viewport := SubViewport.new()
				viewport.size = WINDOW
				viewport.size_2d_override = Vector2i(LAYOUT / size)
				viewport.size_2d_override_stretch = true
				viewport.disable_3d = true
				_tree.root.add_child(viewport)
				var why: String = await _play_drop(viewport, way)
				if is_instance_valid(_screen):
					_screen.free()
				viewport.free()
				if why != "":
					_problems.append("%s at %s: %s" % [way, size, why])
					return)


func _open_fan_quest() -> void:
	GameState.quest_state[PuckerCase.QUEST_FAN] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


func _open_opening_quest() -> void:
	GameState.quest_state[PuckerCase.QUEST_OPENING] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


## Fan Nine and Opening Day: pressing on at the first stop, a wrong card and its hint, the page closed
## and opened again, then the right card.
func _play_fan(viewport: SubViewport, way: String) -> String:
	# [mark, question, wrong card, right card, next mark, miss]
	for row: Array in [
		["q5", "days", "35", "9", "log", "first"], ["drains", "drain", "7", "9", "door", "seven"],
		["q6", "jar", "d", "b", "jars", "jar_d"], ["poured", "kg", "13.2", "2.9", "clear", "whole"],
	]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
		var start: float = GameClock.elapsed_days
		_at(row[0])
		_screen = PuckerBenchUI.new()
		viewport.add_child(_screen)
		await _frames(4)
		if not is_instance_valid(_screen) or not _screen.is_inside_tree() or _screen._page != row[0]:
			return "The %s page didn't open." % row[0]
		var before: Dictionary = GameState.pucker_state.duplicate()
		var first: String = _screen._stops[0].get_meta(&"station_key")
		for i: int in 3:
			_press_at(viewport, way, first)
			await _frames(3)
			if not is_instance_valid(_screen) or not _screen.is_inside_tree() or GameState.pucker_state != before or GameClock.elapsed_days != start:
				return "Press %d on the first stop answered %s." % [i + 1, row[0]]
		for key: String in ["%s_%s" % [row[1], row[2]], "send"]:
			_press_at(viewport, way, key)
			await _frames(3)
			# A paid miss starts the page over, at its first choice.
			var want: String = first if key == "send" else key
			if not is_instance_valid(_screen) or not _screen.is_inside_tree() or not _button(want).has_focus():
				return "The focus should be on %s after %s on %s." % [want, key, row[0]]
		if GameState.pucker_state.get("miss") != row[5] or not is_equal_approx((GameClock.elapsed_days - start) * 24.0, 1.0):
			return "The wrong card at %s left %s." % [row[0], GameState.pucker_state]
		_screen.free()
		_screen = PuckerBenchUI.new()
		viewport.add_child(_screen)
		await _frames(4)
		if not is_instance_valid(_screen) or not _screen.is_inside_tree() or not _shows(PuckerCase.hint(row[5])):
			return "The hint '%s' is gone after opening again." % row[5]
		for key: String in ["%s_%s" % [row[1], row[3]], "send"]:
			if not is_instance_valid(_screen) or not _screen.is_inside_tree():
				return "The page closed before %s." % key
			_press_at(viewport, way, key)
			await _frames(3)
		if GameState.pucker_stage != row[4] or is_instance_valid(_screen):
			return "The right card at %s left %s." % [row[0], GameState.pucker_state]
	return ""


func _second_jar(viewport: SubViewport, way: String) -> String:
	_at("jars")
	_screen = PuckerBenchUI.new()
	viewport.add_child(_screen)
	await _frames(4)
	if not is_instance_valid(_screen) or not _screen.is_inside_tree() or not _shows("0.00 mL") or not _shows("pH 5.6"):
		return "The second jar didn't start at zero and pH 5.6."
	var start: float = GameClock.elapsed_days
	for i: int in 11:
		_press_at(viewport, way, "drop")
	if not _shows("1.10 mL") or not _shows("pH 7.0"):
		return "The new tube or jar shows the old curve."
	_press_at(viewport, way, "end")
	await _frames(4)
	if not is_instance_valid(_screen) or not _screen.is_inside_tree() or _screen._page != "poured" or not _button("kg_2.6").has_focus():
		return "The second tube didn't turn to the first weight."
	for i: int in 3:
		_press_at(viewport, way, "kg_2.6")
		await _frames(2)
		if not is_instance_valid(_screen) or not _screen.is_inside_tree() or GameState.pucker_stage != "poured" or GameClock.elapsed_days != start:
			return "A press after the drip answered the new page."
	return ""


func test_fan_nine_by_each_input_at_each_size() -> String:
	return await _run(func() -> void:
		_open_fan_quest()
		_open_opening_quest()
		for size: float in GameSettings.TEXT_SIZES:
			for way: String in ["pad", "enter", "mouse"]:
				var viewport := SubViewport.new()
				viewport.size = WINDOW
				viewport.size_2d_override = Vector2i(LAYOUT / size)
				viewport.size_2d_override_stretch = true
				viewport.disable_3d = true
				_tree.root.add_child(viewport)
				var why: String = await _play_fan(viewport, way)
				if why == "":
					why = await _second_jar(viewport, way)
				if is_instance_valid(_screen):
					_screen.free()
				viewport.free()
				if why != "":
					_problems.append("%s at %s: %s" % [way, size, why])
					return)


## Keep the pressed stop if it survives, otherwise return to the first card.
func _focus_safe(pressed: String, when: String) -> void:
	if not is_instance_valid(_screen) or not _screen.is_inside_tree():
		_problems.append("%s: the page closed." % when)
		return
	var key: String = _focused_key()
	var want: String = pressed if _button(pressed) != null else _screen._stops[0].get_meta(&"station_key")
	if key != want or key in ["", "close"] or (key in ["send", "end"] and pressed != key):
		_problems.append("%s: the focus is on '%s', expected '%s'." % [when, key, want])


func _again(by_pad: bool) -> void:
	if by_pad:
		_pad(JOY_BUTTON_A)
	else:
		_key(KEY_ENTER)


## `row` is [mark, question, wrong card, miss].
func _safe_on_the_host(row: Array, by_pad: bool) -> void:
	var card: String = "%s_%s" % [row[1], row[2]]
	var at: String = "%s by %s" % [row[0], "pad" if by_pad else "keys"]
	FarmCommands.guest = false
	# Changing roles makes the next walker tick forget the previous farm's visitors.
	CoopWalkers._was_guest = false
	_stand(BY_CHAIR)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
	_at(row[0])
	_open()
	await _go("send", by_pad)
	_focus_safe("send", at + ", nothing picked")
	for turn: int in 2:
		await _go(card, by_pad)
		_focus_safe(card, at + ", a card")
		await _go("send", by_pad)
		_focus_safe("", at + ", a wrong answer")
		var state: Dictionary = GameState.pucker_state.duplicate()
		var hour: float = GameClock.elapsed_days
		_again(by_pad)
		await _frames()
		if not is_instance_valid(_screen) or not _screen.is_inside_tree():
			_problems.append("%s: the second press closed the page." % at)
			return
		if GameState.pucker_state != state or GameClock.elapsed_days != hour or not _shows(PuckerCase.hint(row[3])):
			_problems.append("%s: a second press paid again: %s." % [at, GameState.pucker_state])
		if not is_equal_approx((hour - GameClock.elapsed_at_hour(7, 10.0)) * 24.0, turn + 1.0):
			_problems.append("%s: a new pick should be answered, for another hour." % at)
	if row[0] == "q5":
		_at("drains")
		GameState.pucker_changed.emit()
		await _frames()
		_focus_safe("", at + ", a page turned by a friend")


func _safe_on_a_guest(row: Array, by_pad: bool) -> void:
	var card: String = "%s_%s" % [row[1], row[2]]
	var at: String = "A guest's %s by %s" % [row[0], "pad" if by_pad else "keys"]
	var asked: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return await _host_answers
	_at(row[0])
	_open()
	await _go(card, by_pad)
	_focus_safe(card, at + ", a card")
	await _go("send", by_pad)
	_focus_safe("send", at + ", asking")
	_again(by_pad)
	await _frames()
	_focus_safe("send", at + ", repeated while asking")
	if by_pad:
		_pad(JOY_BUTTON_DPAD_DOWN)
	else:
		_key(KEY_DOWN)
	await _frames()
	_focus_safe("send", at + ", a step while asking")
	_again(by_pad)
	await _frames()
	_focus_safe("send", at + ", repeated after a step")
	# The host's state and clock are here before its answer.
	_at(row[0], row[3])
	GameState.pucker_changed.emit()
	GameClock.elapsed_days += PuckerCase.WRONG_HOURS / GameClock.HOURS_PER_DAY
	_host_answers.emit("")
	await _frames()
	_focus_safe("", at + ", after the wait")
	var state: Dictionary = GameState.pucker_state.duplicate()
	var hour: float = GameClock.elapsed_days
	_again(by_pad)
	await _frames()
	if asked.size() != 1 or GameState.pucker_state != state or GameClock.elapsed_days != hour:
		_problems.append("%s: a second press asked again: %s." % [at, asked])


func test_fan_nine_focus_stays_safe() -> String:
	return await _run(func() -> void:
		_open_fan_quest()
		_open_opening_quest()
		for by_pad: bool in [true, false]:
			for row: Array in [
				["q5", "days", "35", "first"], ["drains", "drain", "7", "seven"],
				["q6", "jar", "c", "jar_c"], ["poured", "kg", "2.6", "sum"],
			]:
				await _safe_on_the_host(row, by_pad)
				await _safe_on_a_guest(row, by_pad))


func test_a_held_drop_stops_on_focus_loss_pause_and_close() -> String:
	return await _run(func() -> void:
		_open_drop_quest()
		for way: String in ["pad", "enter", "mouse"]:
			for stop: String in ["focus", "window", "pause", "close"]:
				_at("q4")
				_open()
				await _frames(4)
				if not is_instance_valid(_screen) or not _screen.is_inside_tree():
					_problems.append("The bench closed before the hold.")
					return
				_input_at(_tree.root, way, _screen._drop, true)
				if not _screen._holding:
					_problems.append("No hold by %s." % way)
				match stop:
					"focus":
						_button("fresh").grab_focus()
					"window":
						_screen.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
					"pause":
						var paused: bool = _tree.paused
						_tree.paused = true
						_tree.paused = paused
					"close":
						_screen.close()
				for tick: int in 10:
					_screen._process(0.1)
				if _screen._holding or _screen._taps != 1:
					_problems.append("%s kept dripping after %s." % [way, stop])
				_input_at(_tree.root, way, _screen._drop, false)
				_screen.free())


func test_only_the_end_reading_leaves_a_guests_jar() -> String:
	return await _run(func() -> void:
		_open_drop_quest()
		_at("q4")
		var asked: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			asked.append([action, arguments])
			return PuckerCase.line("titrate_short")
		_open()
		_button("drop").pressed.emit()
		_button("fresh").pressed.emit()
		_button("drop").pressed.emit()
		_button("drop").pressed.emit()
		_button("end").pressed.emit()
		if asked != [[&"pucker_do", ["titrate", "0.5"]]] or not _shows(PuckerCase.line("titrate_short")) or not _shows("0.50 mL"):
			_problems.append("Send only the end reading and keep the refused jar: %s." % [asked]))


func test_odile_offers_the_other_place_until_the_pour() -> String:
	return await _run(func() -> void:
		_open_drop_quest()
		_at("refuge")
		GameState.pucker_state["refuge"] = "cove"
		for move: String in ["drip", "cove", ""]:
			if not ConversationUI.open_for(_holder, PuckerCase.NPC):
				_problems.append("Couldn't ask Odile about the refuge.")
				return
			await _frames(4)
			var talk := _tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if talk == null or not talk.is_inside_tree():
				_problems.append("Odile's talk closed early.")
				return
			for home: String in ["cove", "drip"]:
				if (_talk_button(talk, "talk_move_" + home) != null) != (move == home):
					_problems.append("Expected only a move to '%s' at %s." % [move, GameState.pucker_state])
			if move != "" and _talk_button(talk, "talk_move_" + move) != null:
				_talk_button(talk, "talk_move_" + move).pressed.emit()
				if GameState.pucker_refuge != move:
					_problems.append("The button didn't move the fish to %s." % move)
			talk.free()
			if move == "drip" and GameState.pucker_do("guess", "less") != "":
				_problems.append("Couldn't guess before the second move.")
			if move == "cove":
				_stand(PuckerCase.sound_at())
				if GameState.pucker_do("pour") != "":
					_problems.append("Couldn't pour after the second move.")
				_stand(BY_CHAIR))


func _focused_key() -> String:
	var focused: Control = _tree.root.gui_get_focus_owner()
	return str(focused.get_meta(&"station_key", "")) if focused != null else ""


func test_a_friend_answering_redraws_it() -> String:
	return await _run(func() -> void:
		_open()
		_at("fished", "none")
		GameState.pucker_changed.emit()
		if not _shows(PuckerCase.hint("none")):
			_problems.append("A friend's wrong answer should show its hint here.")
		_at("set")
		GameState.pucker_changed.emit()
		if not _shows(PuckerCase.line("set_ask")) or not _screen._chosen.is_empty():
			_problems.append("A friend's right answer should bring the next page.")
		_at("q1")
		GameState.pucker_changed.emit()
		await _frames()
		if is_instance_valid(_screen):
			_problems.append("With nothing left to answer it should close."))


func test_a_guest_asks_the_host() -> String:
	return await _run(func() -> void:
		var asked: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
			asked.append([action, arguments])
			return "The host said so."
		_open()
		# By the mouse: a click is the button's own signal.
		for key: String in ["bottles_7", "bottles_3", "send"]:
			_button(key).pressed.emit()
			await _frames()
		if asked != [[&"pucker_do", ["bottles", "3+7"]]] or not _shows("The host said so."):
			_problems.append("One request in the shelf's order should go to the host: %s" % [asked])
		if GameState.pucker_stage != "fished":
			_problems.append("A guest decides nothing."))


signal _host_answers(said: String)


## A guest's page while the host has not answered: `meanwhile` is what a friend does in that time.
func _waiting(asked: Array, meanwhile: Callable, said: String) -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		asked.append([action, arguments])
		return await _host_answers
	_at("fished")
	_open()
	for key: String in ["bottles_7", "bottles_10"]:
		_button(key).pressed.emit()
	_button("send").grab_focus()
	_pad(JOY_BUTTON_A)
	await _frames()
	if asked.size() != 1 or not _screen._busy:
		_problems.append("The page should be waiting for the host: %s" % [asked])
	meanwhile.call()
	# Pressing on, by pad, keyboard and mouse, asks nothing more.
	_pad(JOY_BUTTON_A)
	_key(KEY_ENTER)
	for key: String in ["send", "bottles_3"]:
		_button(key).pressed.emit()
	await _frames()
	if asked.size() != 1:
		_problems.append("It asked again before the answer: %s" % [asked])
	if not _tree.root.gui_get_focus_owner() in _screen._stops:
		_problems.append("The focus was lost while waiting.")
	_pad(JOY_BUTTON_DPAD_DOWN)
	if not _button("send").has_focus():
		_problems.append("While waiting, a step should stay on the pressed button.")
	_host_answers.emit(said)
	await _frames()


func test_waiting_for_the_host() -> String:
	return await _run(func() -> void:
		var asked: Array = []
		await _waiting(asked, func() -> void: pass, "The host said so.")
		if not _shows("The host said so.") or _screen._busy or _button("send").disabled or _focused_key() != "send":
			_problems.append("The answer should show and give the page back, at '%s'." % _focused_key())
		await _go("send", true)
		if asked.size() != 2:
			_problems.append("After the answer it should ask again: %s" % [asked])
		_host_answers.emit(""))


func test_a_friend_answers_while_the_host_is_asked() -> String:
	return await _run(func() -> void:
		var asked: Array = []
		# A friend's wrong answer: its hint is here once the host has answered.
		await _waiting(asked, func() -> void:
			_at("fished", "only_3")
			GameState.pucker_changed.emit(), "")
		if not _shows(PuckerCase.hint("only_3")) or _button("send").disabled or _focused_key() != "send":
			_problems.append("The friend's hint should show, with the focus kept: '%s'." % _focused_key())
		# A friend's right answer: the next page, from its first choice.
		asked.clear()
		await _waiting(asked, func() -> void:
			_at("set")
			GameState.pucker_changed.emit(), "Too late.")
		if not _shows(PuckerCase.line("set_ask")) or not _screen._chosen.is_empty() or _screen._stops[0].get_meta(&"station_key") != _focused_key():
			_problems.append("The friend's page should be here from its first choice, not '%s'." % _focused_key())
		if GameState.pucker_state.has("miss") or asked.size() != 1:
			_problems.append("Nothing pressed while waiting may answer it: %s" % [asked]))


## Closed by the player, or because a friend finished the last page.
func test_closing_before_the_host_answers() -> String:
	return await _run(func() -> void:
		await _closing_early(func() -> void: _pad(JOY_BUTTON_B))
		await _closing_early(func() -> void:
			_at("q1")
			GameState.pucker_changed.emit()))


func _closing_early(how: Callable) -> void:
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		return await _host_answers
	_at("fished")
	_open()
	_button("send").pressed.emit()
	await _frames()
	if not _screen._busy:
		_problems.append("The page should be waiting for the host.")
	how.call()
	await _frames()
	if is_instance_valid(_screen) or not _holder.has_focus():
		_problems.append("It should close while it waits, and give the focus back.")
	_host_answers.emit("Late.")
	await _frames()
	if _tree.get_first_node_in_group(PuckerBenchUI.GROUP) != null or not _holder.has_focus():
		_problems.append("A late answer should change nothing.")


func test_opening_day_while_the_host_answers() -> String:
	return await _run(func() -> void:
		_open_opening_quest()
		FarmCommands.guest = true
		var asked: Array = []
		FarmCommands.remote = func(_action: StringName, arguments: Array) -> Variant:
			asked.append(arguments)
			return await _host_answers
		_at("jars")
		_open()
		_button("end").pressed.emit()
		_host_answers.emit(PuckerCase.line("titrate_short"))
		await _frames()
		_focus_safe("", "a short second drip")
		if not is_instance_valid(_screen) or not _screen.is_inside_tree():
			return
		_again(true)
		if not _shows(PuckerCase.line("titrate_short")):
			_problems.append("A second press wiped why the drip was refused.")
		_button("end").pressed.emit()
		_at("poured")
		GameState.pucker_changed.emit()
		_host_answers.emit(PuckerCase.line("done_already"))
		await _frames()
		_focus_safe("", "a friend finished the second jar")
		if not is_instance_valid(_screen) or not _screen.is_inside_tree():
			return
		_again(false)
		if _screen._page != "poured" or _screen._message.text != "" or asked.size() != 2:
			_problems.append("A friend's page kept a stale reply or sent a weight.")
		_button("kg_13.2").pressed.emit()
		_button("send").pressed.emit()
		_host_answers.emit(GameState.NO_TIME_TONIGHT)
		await _frames()
		_focus_safe("kg_13.2", "an evening refusal")
		if not is_instance_valid(_screen) or not _screen.is_inside_tree():
			return
		_again(true)
		if asked.size() != 3 or _screen._chosen.get("kg") != ["13.2"] or not _shows(GameState.NO_TIME_TONIGHT):
			_problems.append("A second press after an evening refusal changed the card or wiped the words."))


func test_open_the_lake_returns_focus_to_close() -> String:
	return await _run(func() -> void:
		_open_opening_quest()
		for friend: bool in [false, true]:
			_at("stocked")
			if not ConversationUI.open_for(_holder, PuckerCase.NPC):
				_problems.append("Couldn't speak to Odile about opening the lake.")
				return
			await _frames(3)
			var talk := _tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI
			if not is_instance_valid(talk) or not talk.is_inside_tree():
				_problems.append("Odile's talk closed.")
				return
			var button: Button = _talk_button(talk, "talk_open")
			if button == null:
				_problems.append("No plain Open the lake button.")
				talk.free()
				return
			button.grab_focus()
			if friend:
				_at("q7")
				GameState.pucker_changed.emit()
			else:
				_again(true)
			await _frames(3)
			if not is_instance_valid(talk) or not talk.is_inside_tree():
				_problems.append("Opening closed Odile's talk.")
				return
			if GameState.pucker_stage != "q7" or talk._stops != [talk._close_button] or not talk._close_button.has_focus():
				_problems.append("Opening should leave the focus on Close.")
			talk.free())


func _odile_talk() -> ConversationUI:
	for node: Node in _tree.get_nodes_in_group(ConversationUI.GROUP):
		node.free()
	if not ConversationUI.open_for(_holder, PuckerCase.NPC):
		_problems.append("Couldn't speak to Odile.")
		return null
	await _frames(4)
	return _tree.get_first_node_in_group(ConversationUI.GROUP) as ConversationUI


## The second talk of a day starts at once, so a double press must find Close and not Open.
func test_a_double_press_does_not_open_the_lake() -> String:
	return await _run(func() -> void:
		_open_opening_quest()
		for by_pad: bool in [false, true]:
			_at("stocked")
			GameState.talk_to_npc(PuckerCase.NPC)
			var talk: ConversationUI = await _odile_talk()
			if talk == null or not GameState.talked_today(PuckerCase.NPC, GameState.local_player_id) or _talk_button(talk, "talk_open") == null:
				_problems.append("Open should be on offer in today's second talk.")
				return
			var first: Control = _tree.root.gui_get_focus_owner()
			if first == null or first == talk._close_button or first == _talk_button(talk, "talk_open") or not first.has_meta(&"safe"):
				_problems.append("The talk should start on a plain choice: %s." % first)
			_again(by_pad)
			await _frames(3)
			if GameState.pucker_stage != "stocked":
				_problems.append("A second press should not open the lake.")
				if is_instance_valid(talk):
					talk.free()
				return
			if is_instance_valid(talk):
				talk.free()
			# Meant, it is one step up.
			talk = await _odile_talk()
			talk._close_button.grab_focus()
			if by_pad:
				_pad(JOY_BUTTON_DPAD_UP)
			else:
				_key(KEY_UP)
			_again(by_pad)
			await _frames(3)
			if GameState.pucker_stage != "q7":
				_problems.append("One step up from Close should reach Open.")
			if is_instance_valid(talk):
				talk.free())


## A friend lets the trout out while a choice has the focus: it keeps the focus and its place.
func test_open_appears_without_taking_a_choices_place() -> String:
	return await _run(func() -> void:
		_open_opening_quest()
		GameState.talk_to_npc(PuckerCase.NPC)
		var text_size: float = GameSettings.text_size()
		GameState.dome_species_id = &""  # Keep all three questions beside Open.
		for size: float in [1.0, 1.25]:
			GameSettings.set_text_size(size)
			for at: int in 3:
				_at("clear")
				# Her joke for today is told, so it does not make a fourth choice.
				NpcMoods.bond(GameState, PuckerCase.NPC, GameState.local_player_id, true)["joked"] = GameClock.get_day_index()
				var talk: ConversationUI = await _odile_talk()
				if talk == null or talk._choices.size() != 3:
					_problems.append("Odile should have three things to talk about.")
					break
				var words: String = talk._choices[at].text
				talk._choices[at].grab_focus()
				await _frames()
				var places: Array[Rect2] = []
				for button: Button in talk._choices:
					places.append(button.get_global_rect())
				_at("stocked")
				GameState.pucker_changed.emit()
				await _frames(4)
				var open: Button = _talk_button(talk, "talk_open")
				var focused := _tree.root.gui_get_focus_owner() as Button
				if open == null or focused == null or focused.text != words:
					_problems.append("The focus left '%s' at size %s." % [words, size])
				for place: Rect2 in places:
					if open != null and open.get_global_rect().intersects(place):
						_problems.append("Open took a choice's place at size %s: %s over %s." % [size, open.get_global_rect(), place])
				talk.free()
		GameSettings.set_text_size(text_size)
		# At the same moment a first gift for her takes the third choice's place: Close.
		_at("clear")
		var talk: ConversationUI = await _odile_talk()
		talk._choices[2].grab_focus()
		_at("stocked")
		var bin: Array = GameState.harvest_bin.duplicate()
		GameState.harvest_bin.append({"crop_id": "biscuit_reed", "in_spec": true})
		GameState.pucker_changed.emit()
		await _frames(4)
		if _talk_button(talk, "talk_open") == null or talk._choices.size() != 3 or not "gift" in talk._choices[2].text or not talk._close_button.has_focus():
			_problems.append("With its choice gone the focus should go to Close.")
		GameState.harvest_bin.assign(bin)
		talk.free())


## Open is its own step, not a numbered choice: the number keys never reach it.
func test_open_is_not_a_number_key() -> String:
	return await _run(func() -> void:
		_open_opening_quest()
		GameState.dome_species_id = &""  # All three questions beside Open.
		_at("stocked")
		GameState.talk_to_npc(PuckerCase.NPC)
		var talk: ConversationUI = await _odile_talk()
		if talk == null or talk._choices.size() != 3 or _talk_button(talk, "talk_open") == null:
			_problems.append("Odile should have three questions and Open.")
			return
		var open: Button = _talk_button(talk, "talk_open")
		if talk._choices.has(open) or open.text.substr(0, 2).is_valid_int() or open.text.substr(1, 1) == ".":
			_problems.append("Open is numbered: '%s'." % open.text)
		var asked: Array = []
		var held: Callable = FarmCommands.remote
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			asked.append([action, args])
			return { "ok": true }
		FarmCommands.guest = true
		for code: Key in [KEY_1, KEY_2, KEY_3, KEY_4]:
			_key(code)
			await _frames(3)
			if is_instance_valid(talk) and talk._busy:
				await _frames(6)
		FarmCommands.guest = false
		FarmCommands.remote = held
		if asked.any(func(call: Array) -> bool: return call[0] == &"pucker_do" and call[1] == ["open", ""]):
			_problems.append("A number key opened the lake: %s." % [asked])
		if GameState.pucker_stage == "q7":
			_problems.append("The lake was opened by number.")
		if is_instance_valid(talk):
			talk.free())


func test_odiles_talk_leads_to_it() -> String:
	return await _run(func() -> void:
		if not ConversationUI.open_for(_holder, PuckerCase.NPC):
			_problems.append("Odile should be there to talk to.")
			return
		var talk: ConversationUI = null
		for node: Node in _holder.get_children():
			if node is ConversationUI:
				talk = node
		if talk == null:
			_problems.append("Her talk should be on the screen.")
			return
		await _frames(4)
		var button: Button = null
		for stop: Button in talk._stops:
			if stop.get_meta(&"stop", "") == PuckerCase.line("talk_meter"):
				button = stop
		if button == null:
			_problems.append("Odile's talk should offer the meter.")
			talk.free()
			return
		button.pressed.emit()
		await _frames(4)
		_screen = _tree.get_first_node_in_group(PuckerBenchUI.GROUP) as PuckerBenchUI
		if is_instance_valid(talk) or _screen == null:
			_problems.append("The talk should close and the page open.")
			return
		_key(KEY_ESCAPE)
		await _frames()
		if RoverController.input_blocked or not _holder.has_focus():
			_problems.append("After both, the player should have the keys back."))


func _talk_button(talk: ConversationUI, words: String) -> Button:
	for stop: Button in talk._stops:
		if stop.get_meta(&"stop", "") == PuckerCase.line(words):
			return stop
	return null


func _talk_says(talk: ConversationUI, text: String) -> bool:
	for node: Node in talk.find_children("*", "Label", true, false):
		if not node.is_queued_for_deletion() and PlayerText.glue(text) in (node as Label).text:
			return true
	return false


## "Go home" in Odile's talk: there only while a night is wanted; one press passes it, and with
## company she says why she won't.
func test_odiles_talk_passes_the_night() -> String:
	return await _run(func() -> void:
		var held: Array = CoopSession.players.duplicate()
		var today: int = GameClock.get_day_index()
		for row: Array in [["q2", {}, ""], ["q2", {"weighed": today}, "home"], ["q3", {}, ""], ["drum", {}, "home"], ["drum", {}, "company"]]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(today, 15.0)
			GameState.pucker_state = {"mark": row[0], "day": today}
			GameState.pucker_state.merge(row[1])
			_stand(BY_CHAIR)
			if not ConversationUI.open_for(_holder, PuckerCase.NPC):
				_problems.append("Odile should talk at %s." % [row])
				return
			var talk: ConversationUI = null
			for node: Node in _holder.get_children():
				if node is ConversationUI:
					talk = node
			await _frames(4)
			var home: Button = _talk_button(talk, "talk_wait")
			if (home != null) != (row[2] != ""):
				_problems.append("%s: the way home is %s." % [row, "missing" if home == null else "offered"])
			elif home != null:
				if row[2] == "company":
					CoopSession.players.assign([GameState.local_player_id, "player_2"])
				home.pressed.emit()
				await _frames(4)
				CoopSession.players.assign(held)
				var passed: bool = GameClock.get_day_index() == today + 1
				if passed != (row[2] == "home"):
					_problems.append("%s: the day is %d after %d." % [row, GameClock.get_day_index(), today])
				if not is_instance_valid(talk) or not _talk_says(talk, PuckerCase.line("wait_done" if row[2] == "home" else "wait_coop")):
					_problems.append("%s: Odile's answer doesn't show." % [row])
				elif row[2] == "home" and _talk_button(talk, "talk_wait") != null:
					_problems.append("%s: a second night is offered." % [row])
			if is_instance_valid(talk):
				talk.free())


func test_nothing_is_cut_at_any_text_size() -> String:
	return await _run(_fits)


func _fits() -> void:
	_open_opening_quest()
	_open_drop_quest()
	_open_fan_quest()
	for size: float in GameSettings.TEXT_SIZES:
		var logical := Vector2i(LAYOUT / size)
		for mark: String in PuckerCase.MISSES:
			for miss: String in [""] + PuckerCase.MISSES[mark]:
				_at(mark, miss)
				var viewport := SubViewport.new()
				viewport.size = WINDOW
				viewport.size_2d_override = logical
				viewport.size_2d_override_stretch = true
				viewport.disable_3d = true
				_tree.root.add_child(viewport)
				var screen := PuckerBenchUI.new()
				viewport.add_child(screen)
				# The longest things: two picked in the first question and the longest reply.
				var view: Dictionary = PuckerCase.view(GameState.pucker_state)
				for pick: Dictionary in view.picks:
					screen._chosen[pick.id] = [pick.choices[0].id, pick.choices[1].id].slice(0, int(pick.most))
				screen._message.text = PlayerText.glue(PuckerCase.line("bench_took"))
				screen._refresh()
				await _frames(4)
				var why: String = _clipped(screen, viewport)
				if why != "":
					_problems.append("%s %s at %s: %s" % [mark, miss, size, why])
				screen.free()
				viewport.free()


## Why something on `screen` is cut, off the panel, over another or can't be scrolled to, or "".
func _clipped(screen: PuckerBenchUI, viewport: SubViewport) -> String:
	var panel: Rect2 = screen._panel.get_global_rect()
	if not Rect2(Vector2.ZERO, viewport.get_visible_rect().size).encloses(panel):
		return "the panel %s is off the screen" % panel
	var page: Control = null
	for child: Node in screen._side.get_children():
		if child is HBoxContainer and not child.is_queued_for_deletion():
			page = child
	if page.size.x > screen._side.size.x + 0.5:
		return "the page is wider than its place"
	var shown: Array[Control] = []
	for control: Control in screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button or control.name in [&"Jars", &"Glass"]):
			continue
		var home: Rect2 = page.get_global_rect() if screen._side.is_ancestor_of(control) else panel
		var words: String = str(control.get(&"text"))
		if not home.grow(1.0).encloses(control.get_global_rect()):
			return "'%s' sits outside its place" % words
		var least: Vector2 = control.get_combined_minimum_size()
		if least.y > control.size.y + 0.5 or least.x > control.size.x + 0.5:
			return "'%s' is cut" % words
		if screen._side.is_ancestor_of(control):
			for other: Control in shown:
				if other.get_global_rect().grow(-1.0).intersects(control.get_global_rect()):
					return "'%s' lies over '%s'" % [words, other.get(&"text")]
			shown.append(control)
	screen._go_to(screen._close)
	var bar: VScrollBar = screen._side.get_v_scroll_bar()
	if page.size.y > screen._side.size.y + 0.5 and bar.value + bar.page < page.size.y - 1.0:
		return "Close should scroll to the end: %s of %s" % [bar.value + bar.page, page.size.y]
	return ""


func test_the_count_ends_on_the_measured_value() -> String:
	for id: String in PuckerCase.STREAMS:
		var full: String = PuckerStopwatch.shown("flow", id, 1.0)
		var seconds: int = roundi(float(DataManager.get_value(&"pucker", "streams", {})[id]["bucket_min"]) * 60.0)
		if full != "%d min %02d s" % [seconds / 60, seconds % 60]:
			return "The bucket at %s ends at '%s'." % [id, full]
		var ph: float = DataManager.get_value(&"pucker", "streams", {})[id]["ph"]
		if PuckerStopwatch.shown("ph", id, 1.0) != "pH " + SP811.number(ph, 1):
			return "The meter at %s ends at '%s'." % [id, PuckerStopwatch.shown("ph", id, 1.0)]
	return ""


func test_the_count_stands_still_while_paused() -> String:
	return await _run(func() -> void:
		var told: Array[String] = []
		var hear: Callable = func(text: String) -> void: told.append(text)
		GameState.phone_message.connect(hear)
		var held: bool = _tree.paused
		_tree.paused = false
		PuckerStopwatch.play(_holder, "flow", "rust")
		var watch: PuckerStopwatch = _tree.get_first_node_in_group(PuckerStopwatch.GROUP)
		await _frames(3)
		if watch._spent <= 0.0:
			_problems.append("The count should run before the pause.")
		_tree.paused = true
		# All but done: one more frame would end it.
		watch._spent = PuckerStopwatch.COUNT_S - 0.0001
		var shown: String = watch._clock.text
		await _frames(10)
		if not is_instance_valid(watch) or watch._spent != PuckerStopwatch.COUNT_S - 0.0001 or watch._clock.text != shown or not told.is_empty():
			_problems.append("The count went on while the game was paused.")
		_tree.paused = false
		await _frames(4)
		if is_instance_valid(watch) or told != [PuckerCase.reading_line("flow", "rust")]:
			_problems.append("After the pause it should end and tell the reading once: %s" % [told])
		_tree.paused = held
		GameState.phone_message.disconnect(hear))


## On the whole farm: E at a stream's mouth measures it at once, and the count then tells the phone.
func test_e_at_a_stream_fills_the_bucket() -> String:
	var helper: RefCounted = FarmHelper.new()
	var saved: Dictionary = helper._saved()
	var made: Array = await helper._open_farm(10.0)
	var farm: Node = made[0]
	var tree := Engine.get_main_loop() as SceneTree
	var told: Array[String] = []
	var hear: Callable = func(text: String) -> void: told.append(text)
	GameState.phone_message.connect(hear)
	GameState.quest_state[TEN] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	GameState.pucker_state = {"mark": "q1", "day": 2}
	var problem: String = ""
	var spot: Vector2 = PuckerCase.stream_at("clean")
	CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(spot))
	await helper._frames()
	var verb: String = str(farm.verb_target().get("verb", ""))
	if verb != PuckerCase.line("verb_flow"):
		problem = "At the stream E is for '%s'." % verb
	tree.root.push_input(helper._press(KEY_E))
	await helper._frames()
	if problem == "" and GameState.pucker_state.get("flows") != ["clean"]:
		problem = "The press should measure the stream at once: %s" % GameState.pucker_state
	if problem == "" and not PuckerStopwatch.running(tree):
		problem = "The count should run."
	var watch: Node = tree.get_first_node_in_group(PuckerStopwatch.GROUP)
	if watch != null:
		watch._process(PuckerStopwatch.COUNT_S)
	if problem == "" and not PuckerCase.reading_line("flow", "clean") in told:
		problem = "The phone should tell the reading: %s" % [told]
	await helper._frames()
	# By the chair, with the errand open, E is still Odile's.
	CoopWalkers.stand(GameState.local_player_id, PuckerLook.on_ground(PuckerCase.ODILE_AT + Vector2(0.0, 1.0)))
	await helper._frames()
	if problem == "" and str(farm.verb_target().get("npc", "")) != PuckerCase.NPC:
		problem = "By the chair E is for %s." % farm.verb_target()
	GameState.phone_message.disconnect(hear)
	helper._end_farm(made)
	helper._put_back(saved)
	return problem
