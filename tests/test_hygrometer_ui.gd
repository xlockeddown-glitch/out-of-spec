extends RefCounted
## What the Hygrometer Said: the screen, its chart, and the panel in the dome that opens it.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Rules: GDScript = preload("res://tests/test_hygrometer_case.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")

var _tree: SceneTree
var _holder: Button
var _screen: HygrometerCaseUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` with the case open on a farm that has moved into Greenhouse Four.
func _run(body: Callable) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	var chamber: DriftingSensor = GameState.get_sensor(HygrometerCase.STANDARD)
	var held: Array = [GameState.quest_state.duplicate(true), GameState.player_places.duplicate(true), chamber.cal_due_day, GameState.npc_bonds.duplicate(true)]
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.hygro_state = HygrometerCase.clean()
		GameState.hygro_secret = {}
		GameState.quest_state.erase("greenhouse_four")
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		if HygrometerCaseUI.open_for(_holder):
			_problems.append("Nothing to open before Greenhouse Four.")
		Rules.moved_in(GameState)
		HygrometerCaseUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(HygrometerCaseUI.GROUP) as HygrometerCaseUI
		if not is_instance_valid(_screen):
			return "Couldn't open the case."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameState.hygro_state = HygrometerCase.clean()
	GameState.hygro_secret = {}
	GameState.quest_state = held[0]
	GameState.player_places = held[1]
	GameState.npc_bonds = held[3]
	chamber.cal_due_day = held[2]
	GameClock.morning_waits = old_waits
	RoverController.input_blocked = old_block
	return result


func _press(key: String, replies: bool = true) -> void:
	var button: Button = _screen.button_for(key)
	if button == null:
		_problems.append("Missing or locked: " + key)
		return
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


## Every word on the screen, to check nothing is given away.
func _words() -> String:
	var out: PackedStringArray = []
	for control: Control in _screen.find_children("*", "Control", true, false):
		if control is Label or control is Button:
			out.append(control.text)
	return PlayerText.glue(" ".join(out))


func _all_pages(when: String) -> void:
	for page: String in HygrometerCaseUI.PAGES:
		if _screen.page != page:
			await _press("page:" + page, false)
		await _check_fit("%s, page %s" % [when, page])
		if GameState.hygro_state.cause == "" and _words().contains(PlayerText.glue(HygrometerCase.line("cause_said"))):
			_problems.append("The cause is on the screen too soon: %s." % when)


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit("the panel")
		await _press("open")
		await _all_pages("nothing found")
		await _press("page:check", false)
		for point: String in HygrometerCase.POINTS:
			await _press("check:" + point)
			await _check_fit("check " + point)
		await _press("page:room", false)
		await _press("clue:lin")
		await _press("clue:paper")
		await _all_pages("all found")
		for row: Array in [["night", "tie", HygrometerCase.TIES, "door"], ["night", "fix", HygrometerCase.FIXES, "off"],
				["finding", "cause", HygrometerCase.CAUSES, "high"], ["finding", "catch", HygrometerCase.CATCHES, "dry"]]:
			if _screen.page != row[0]:
				await _press("page:" + row[0], false)
			for answer: String in row[2]:
				if answer != row[3]:
					await _press("%s:%s" % [row[1], answer])
					await _check_fit("%s %s" % [row[1], answer])
			await _press("%s:%s" % [row[1], row[3]])
			await _all_pages("after " + row[1])
		if GameState.hygro_stage != "done" or not _words().contains(PlayerText.glue(HygrometerCase.line("cert_cause"))):
			_problems.append("It should end on the certificate.")
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


## The page says where the room was only once the log is corrected.
func test_the_room_is_drawn_only_when_it_is_corrected() -> String:
	return await _run(func() -> void:
		Rules.play(GameState, 7)
		await _press("page:night", false) if _screen.page != "night" else null
		var words: String = _words()
		for shown: String in [HygrometerCase.vent_line(GameState.hygro_state), HygrometerCase.ends_line(GameState.hygro_state)]:
			if words.contains(PlayerText.glue(shown)):
				_problems.append("The corrected log waits for the correction.")
		await _press("fix:off")
		if not _words().contains(PlayerText.glue(HygrometerCase.vent_line(GameState.hygro_state))):
			_problems.append("Corrected, it should say where the room was."))


func test_a_partners_find_reaches_the_open_page() -> String:
	return await _run(func() -> void:
		await _press("open")
		GameState.hygro_clue("lin")
		await _tree.process_frame
		if _screen.button_for("clue:lin") != null or not _words().contains(PlayerText.glue(HygrometerCase.lines("lin")[0])):
			_problems.append("Dr. Lin's memory should be on the page."))


func test_keys_move_and_cancel_closes() -> String:
	return await _run(func() -> void:
		var before: Control = _tree.root.gui_get_focus_owner()
		if before != _screen.button_for("open"):
			_problems.append("The first job should have the focus.")
		for step: Array in [[&"ui_down", "close"], [&"ui_up", "open"]]:
			var event := InputEventAction.new()
			event.action = step[0]
			event.pressed = true
			_screen._input(event)
			if _tree.root.gui_get_focus_owner() != _screen.button_for(step[1]):
				_problems.append("%s should reach %s." % step)
		var cancel := InputEventAction.new()
		cancel.action = &"ui_cancel"
		cancel.pressed = true
		_screen._input(cancel)
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Cancel should close it and give the focus back."))


## Dr. Lin's talk still sells and asks as before; the new line comes only afterwards.
func test_lins_talk_has_the_new_line_only_afterwards() -> String:
	return await _run(func() -> void:
		_screen.free()
		for done: bool in [false, true]:
			if done:
				Rules.play(GameState)
			var talk := ConversationUI.new()
			talk.npc_id = "lin"
			talk._character = NpcMoods.definition("lin")
			_tree.root.add_child(talk)
			await _tree.process_frame
			await _tree.process_frame
			var said: PackedStringArray = []
			for label: Label in talk.find_children("*", "Label", true, false):
				said.append(label.text)
			# Her bedding can stand behind More.
			for button: Button in talk._choices:
				if button.get_meta(&"stop") == ConversationUI.MORE:
					button.pressed.emit()
					break
			var sells: bool = talk.find_children("*", "Button", true, false).any(func(button: Button) -> bool: return button.get_meta(&"stop", "") == ConversationUI.BED)
			var line: String = PlayerText.glue(str(HygrometerCase.lines("after/lin")[0]))
			if (line in said) != done or not sells:
				_problems.append("Done %s: line %s, sells %s." % [done, line in said, sells])
			talk.free())


## The panel is there only once Greenhouse Four is done, and opens the case from the dome.
func test_the_panel_in_the_dome() -> String:
	var why: String = await _dome_problem()
	if why != "":
		return why
	# Reopened after a settings reset, on a farm whose case is already settled.
	GameSettings.reset()
	return await _settled_dome_problem()


## A dome built after the case was settled: the panel hangs there for reference from the start.
func _settled_dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		GameState.hygro_open()
		if Rules.play(GameState) != "" and GameState.hygro_stage != "done":
			_problems.append("It should play through.")
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var panel: HygrometerPanel = dome.get_node("HygrometerPanel")
		if not panel.visible or not panel.click.enabled or not panel._tag.visible or panel._sticker.visible or panel._title.text != HygrometerCase.line("stand_done"):
			_problems.append("A settled case: it should hang there for reference only.")
		dome.free())


func _dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		GameState.quest_state.erase("greenhouse_four")
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var panel: HygrometerPanel = dome.get_node("HygrometerPanel")
		if panel.visible or panel.click.enabled or panel.click.collision_layer != 0:
			_problems.append("No Greenhouse Four, no panel.")
		Rules.moved_in(GameState)
		GameState.quests_changed.emit()
		if not panel.visible or not panel.click.enabled or not panel._cover.visible or panel._behind.visible or panel.click.verb != HygrometerCase.line("verb_ready"):
			_problems.append("News of the quest should bring the panel, shut.")
		panel.click.activate()
		_screen = _tree.get_first_node_in_group(HygrometerCaseUI.GROUP) as HygrometerCaseUI
		if _screen == null:
			_problems.append("Using the panel should open the case.")
		else:
			_screen.free()
		GameState.hygro_open()
		if panel._cover.visible or not panel._behind.visible or panel._tag.visible or panel.click.verb != HygrometerCase.line("verb_open"):
			_problems.append("Open, it shows the hygrometer and its old sticker.")
		if Rules.play(GameState) != "" and GameState.hygro_stage != "done":
			_problems.append("It should play through.")
		if not panel._tag.visible or panel._sticker.visible or panel._title.text != HygrometerCase.line("stand_done"):
			_problems.append("Settled, it hangs there for reference only.")
		dome.free())


## It hangs on the wall, clear of the airlock, the plan board and everybody's rounds.
func test_the_panel_is_out_of_the_way() -> String:
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var panel: Node3D = dome.get_node("HygrometerPanel")
	var own := AABB(panel.position - HygrometerPanel.PANEL_SIZE / 2.0, HygrometerPanel.PANEL_SIZE).grow(0.05)
	var problem: String = ""
	for path: String in ["Airlock/Frame", "Airlock/Door", "PlanBoard/Frame"]:
		var other: CSGBox3D = dome.get_node(path)
		if own.intersects(AABB(other.global_position - other.size / 2.0, other.size)):
			problem = "It overlaps " + path
	dome.free()
	for id: String in NpcRounds.ids():
		for point: Dictionary in NpcRounds.route_points(id):
			if point["zone"] == NpcRounds.DOME and (point["at"] as Vector2).y < -3.5:
				problem = "%s walks into the wall." % id
	return problem
