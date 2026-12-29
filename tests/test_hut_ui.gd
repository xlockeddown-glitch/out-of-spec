extends RefCounted
## Give or Take, part 2: the hut's screen, from the radio to the notebook.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Rules: GDScript = preload("res://tests/test_hut_case.gd")

var _tree: SceneTree
var _holder: Button
var _screen: HutUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` with the hut open, before the first shift.
func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	var places: Dictionary = GameState.player_places.duplicate(true)
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		_forget()
		GameState.quest_state.clear()
		if HutUI.open_for(_holder):
			_problems.append("There is no hut before part 1 is done.")
		Rules.open_hut(GameState)
		HutUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(HutUI.GROUP) as HutUI
		if not is_instance_valid(_screen):
			return "Couldn't open the hut."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	_forget()
	GameState.player_places = places
	GameClock.morning_waits = old_waits
	RoverController.input_blocked = old_block
	return result


func _forget() -> void:
	GameState.hut_state = HutCase.clean()
	GameState.hut_secret = {}
	GameState.hut_holder = ""


func _press(key: String, replies: bool = true) -> void:
	var button: Button = _screen.button_for(key)
	if button == null:
		_problems.append("Missing or locked: " + key)
		return
	button.grab_focus()
	_screen._message.text = ""
	button.pressed.emit()
	await _tree.process_frame
	await _tree.process_frame
	if replies and _screen._message.text == "":
		_problems.append("No reply to " + key)


func _check_fit(when: String) -> void:
	await _tree.process_frame
	await _tree.process_frame
	var panel: Rect2 = _screen._panel.get_global_rect()
	if panel.size.x > 1256 or panel.size.y > 696:
		_problems.append("The panel overflows 1280 by 720 at %s: %s." % [when, panel])
	for control: Control in _screen.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		if not panel.encloses(control.get_global_rect()) or control.get_theme_font_size(&"font_size") < 22:
			_problems.append("Doesn't fit at %s: %s." % [when, control.text])
		if control.text.contains("%s") or control.text.contains("%%") or control.text.contains("[PLACEHOLDER]"):
			_problems.append("Unfilled text at %s: %s." % [when, control.text])


func _check_focus(when: String) -> void:
	var button: Button = _tree.root.gui_get_focus_owner() as Button
	if button == null or not _screen.is_ancestor_of(button) or button == _screen.button_for("lever"):
		_problems.append("Focus is lost or on the lever at %s." % when)


func _send(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_screen._input(event)


## A step of the rules' own list, as the button that does it.
static func _key(step: Array) -> String:
	var word: String = str(step[0]).trim_prefix("hut_")
	return word if step[1].is_empty() else "%s:%s" % [word, step[1][0]]


## Every step by its button, wrong answers too, with the lever pulled in each shift.
func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit("the start")
		if _screen.button_for("lever") != null or _screen.button_for("start") == null:
			_problems.append("Before a shift: a way in, and no lever.")
		var keys: Array[String] = []
		for step: Array in Rules.steps(GameState):
			keys.append(_key(step))
		# Wrong ones go in just before the right one.
		for extra: Array in [["scale:zero", ["scale:tin", "scale:all"]], ["sum:six", ["sum:none", "sum:one", "lever", "start"]],
				["bag:1", ["fan:fine", "fan:up"]], ["fan:duct", ["lever", "start"]], ["mark:mark", ["mark:top", "lever", "start"]], ["door", ["lever", "start"]]]:
			var at: int = keys.find(extra[0])
			for i: int in extra[1].size():
				keys.insert(at + i, extra[1][i])
		for key: String in keys:
			if key in ["scale:tin", "scale:all"] and _screen.button_for(key) == null:
				continue  # Weighed before the zero.
			var stage: String = GameState.hut_stage
			if HutUI.on_shift() and _screen._at != stage and stage in HutUI.ORDER:
				await _check_fit("the end of " + _screen._at)
				await _press("at:" + stage, false)
				if _screen._at != stage:
					_problems.append("It should go to " + stage)
			await _press(key)
			await _check_fit(key)
			_check_focus(key)
		if GameState.hut_stage != "done" or _screen.button_for("start") != null or _screen.button_for("lever") != null:
			_problems.append("It should be over, but it is at %s." % GameState.hut_stage)
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_keys_reach_everything_and_cancel_ends_the_shift() -> String:
	return await _run(func() -> void:
		if _tree.root.gui_get_focus_owner() != _screen.button_for("start"):
			_problems.append("The way in should have the focus.")
		await _press("start")
		var seen: Dictionary = {}
		for i: int in 20:
			seen[_tree.root.gui_get_focus_owner()] = true
			_send(&"ui_down")
		for button: Button in _screen._stops:
			if not seen.has(button):
				_problems.append("Can't reach %s with the keys." % button.text)
		_send(&"ui_cancel")
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Cancel should close it and give the focus back.")
		if GameState.hut_holder != "":
			_problems.append("Closing the screen should free the seat."))


## Later shifts show only his guess, and the finished ones their sum.
func test_every_spot_has_a_page() -> String:
	return await _run(func() -> void:
		await _press("start")
		await _press("at:dish", false)
		if _screen.button_for("turn:5") != null or _screen.button_for("at:soup") == null:
			_problems.append("The dish waits for its shift.")
		Rules.play_to(GameState, "dish")
		await _press("at:soup", false)
		if _screen.button_for("sum:six") != null or not _shows(HutCase.soup_work(GameState.hut_state)[0]):
			_problems.append("The soup should show its sum.")
		await _press("at:book", false)
		for said: String in HutCase.notebook(GameState.hut_state):
			if not _shows(said):
				_problems.append("Not in the notebook: " + said))


func _shows(said: String) -> bool:
	return _screen.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return _plain(label.text) == _plain(said))


static func _plain(said: String) -> String:
	return said.replace("\u00a0", " ").replace("\u2060", "")


## Someone else has the boots: the notebook, no jobs, and the way in once they are back.
func test_the_notebook_while_someone_else_is_on_shift() -> String:
	return await _run(func() -> void:
		var players: Array = CoopSession.players.duplicate()
		CoopSession.players.assign([GameState.local_player_id, "partner"])
		GameState.player_places["partner"] = [ZonePresence.DOME, 0]
		GameState.hut_start("partner")
		if _screen.button_for("start") != null or _screen.button_for("lever") != null or not _shows(HutUI.line("ui_taken") % "Partner"):
			_problems.append("It should say who is on shift, and offer nothing.")
		_check_focus("someone else's shift")
		GameState.hut_leave("partner")
		if _screen.button_for("start") == null:
			_problems.append("The boots are free again.")
		CoopSession.players.assign(players))


## Chet walks to a spot on his own feet, and that opens its page.
func test_walking_opens_the_page() -> String:
	return await _run(func() -> void:
		await _press("start")
		var room: HutRoom = _screen._room
		_screen.set_process(false)
		room.stand_at("soup")
		room.steer = Vector2.RIGHT
		for i: int in 200:
			if _screen._at == "air":
				break
			room._process(0.02)
		if _screen._at != "air":
			_problems.append("Walking right from the soup should reach the fan.")
		room.steer = Vector2(1, 1)
		for i: int in 400:
			room._process(0.02)
		if not HutRoom.FLOOR.grow(0.01).has_point(Vector2(room.chet.position.x, room.chet.position.z)):
			_problems.append("Chet walked through a wall.")
		if HutUI._walk_keys(&"rover_forward").is_empty():
			_problems.append("There should be a key to walk with."))


func test_writing_a_note_keeps_chet_still() -> String:
	return await _run(func() -> void:
		await _press("start")
		var before: Array = [Pads.active, Pads.claimed, Pads.list, Controls.last_device]
		Pads.active = true
		Pads.claimed = 0
		Pads.list = func() -> Array[int]: return [0]
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 0.9
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		_screen._process(0.1)
		var walked: bool = _screen._room.steer.x > 0.0
		PlaytestNotes._open()
		_screen._process(0.1)
		if not walked or _screen._room.steer != Vector2.ZERO:
			_problems.append("A note should stop Chet even while the stick is held.")
		stick.axis_value = 0.0
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		PlaytestNotes._close(false)
		PlaytestNotes._closing = false
		Pads.active = before[0]
		Pads.claimed = before[1]
		Pads.list = before[2]
		Controls.last_device = before[3])


func test_the_radio_leads_to_the_hut() -> String:
	return await _run(func() -> void:
		_screen.free()
		var chet: Dictionary = GameState.chet_state
		GameState.chet_state = ChetCase.clean()
		const Call: GDScript = preload("res://tests/test_chet_case.gd")
		Call.open_call(GameState)
		Call.play(GameState, Call.STEPS.size())
		Rules.open_hut(GameState)
		ChetRadioUI.open_for(_holder)
		var radio: ChetRadioUI = _tree.get_first_node_in_group(ChetRadioUI.GROUP) as ChetRadioUI
		if radio == null or radio.button_for("hut") == null:
			_problems.append("The radio should offer a shift.")
		else:
			radio.button_for("hut").pressed.emit()
			await _tree.process_frame
			_screen = _tree.get_first_node_in_group(HutUI.GROUP) as HutUI
			if _screen == null or _tree.get_first_node_in_group(ChetRadioUI.GROUP) != null:
				_problems.append("The hut should take the radio's place.")
			elif _screen != null:
				_check_focus("the radio's button")
		GameState.chet_state = chet)


## _run() at 1280 by 720.
func _run_small(body: Callable) -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await body.call()
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


## The older farm: once he has told them about the new job, he owns up to it. Not before.
func test_the_opening_when_he_has_the_new_job() -> String:
	return await _run_small(func() -> void:
		var held: Dictionary = GameState.certainty_state
		for stage: String in ["", "called", "heard"]:
			var bought: bool = stage == "heard"
			GameState.certainty_state = {} if stage == "" else CertaintyCase.begin(3).merged({ "heard": bought }, true)
			_screen._refresh()
			await _check_fit("the offer, stage '%s'" % stage)
			if _shows(HutUI.line("ui_offer_bought")) != bought or _shows(HutUI.line("ui_offer")) == bought:
				_problems.append("The wrong opening at stage '%s'." % stage)
		GameState.certainty_state = held)


## The other right sum, with the scale's own reading taken off, fits and says why it is less sure.
func test_the_sum_without_zeroing() -> String:
	return await _run_small(func() -> void:
		await _press("start")
		for key: String in ["scale:look", "scale:tin", "scale:all"]:
			await _press(key)
		for i: int in Rules.odd_tins(GameState.hut_secret):
			await _press("odd:%d" % i)
		await _press("sum:scale")
		await _press("at:soup", false)
		await _check_fit("the sum without zeroing")
		if not _shows(HutCase.soup_work(GameState.hut_state)[0]) or not HutCase.soup_work(GameState.hut_state)[0].contains("0.12"):
			_problems.append("It should show the sum, good to 0.12 kg: %s" % [HutCase.soup_work(GameState.hut_state)]))


## A guest closes while the host is still answering, the take or a job: the leave goes out, last.
func test_a_guest_closing_mid_command_still_leaves() -> String:
	var held: Array = [FarmCommands.guest, FarmCommands.remote, FarmCommands._waiting, FarmCommands._waiting_side]
	var out: Array[String] = []
	for key: String in ["start", "scale:look"]:
		var why: String = await _run(func() -> void:
			if key != "start":
				GameState.hut_start()
			var sent: Array[StringName] = []
			FarmCommands._waiting = false
			FarmCommands._waiting_side = {}
			FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
				sent.append(action)
				await _tree.create_timer(0.1).timeout
				return { "ok": true, "line": "" }
			FarmCommands.guest = true
			_screen.button_for(key).pressed.emit()
			_screen.free()
			await _tree.create_timer(0.2).timeout
			FarmCommands.guest = held[0]
			if sent != [StringName("hut_" + key.get_slice(":", 0)), &"hut_leave"]:
				_problems.append("Closing during %s sent %s." % [key, sent]))
		if why != "":
			out.append(why)
	FarmCommands.guest = held[0]
	FarmCommands.remote = held[1]
	FarmCommands._waiting = held[2]
	FarmCommands._waiting_side = held[3]
	return "\n".join(out)
