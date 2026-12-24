extends RefCounted
## Give or Take, part 1: the radio call's screen, and the radio in the dome that opens it.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Rules: GDScript = preload("res://tests/test_chet_case.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")

var _tree: SceneTree
var _holder: Button
var _screen: ChetRadioUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` with the call open.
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
		GameState.chet_state = ChetCase.clean()
		GameState.chet_secret = {}
		GameState.quest_state.clear()
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		if ChetRadioUI.open_for(_holder):
			_problems.append("Nobody is on the radio yet.")
		Rules.open_call(GameState)
		ChetRadioUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(ChetRadioUI.GROUP) as ChetRadioUI
		if not is_instance_valid(_screen):
			return "Couldn't open the call."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameState.chet_state = ChetCase.clean()
	GameState.chet_secret = {}
	GameState.player_places = places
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
		if control.text.contains("%s") or control.text.contains("[PLACEHOLDER]"):
			_problems.append("Unfilled text at %s: %s." % [when, control.text])


## Focus is on a button of the screen, and not on the red lever unless it was put there.
func _check_focus(when: String) -> void:
	var button: Button = _tree.root.gui_get_focus_owner() as Button
	if button == null or not _screen.is_ancestor_of(button) or button == _screen.button_for("lever"):
		_problems.append("Focus is lost or on the lever at %s." % when)


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit("the start")
		if _screen.button_for("lever") != null:
			_problems.append("No lever before the call.")
		for key: String in ["hear", "guess:can", "guess:kettle", "guess:bucket", "name:plus", "name:random", "name:times",
				"use:kilos", "use:both", "use:liters", "judge:yes", "judge:no", "judge:probably", "judge:unsure",
				"measure", "judge:yes", "lever", "hear", "notch", "judge:probably", "judge:unsure", "judge:yes"]:
			var button: Button = _screen.button_for(key)
			if button != null:
				button.grab_focus()
			await _press(key)
			await _check_fit(key)
			_check_focus(key)
		if GameState.chet_stage != "done" or _screen.button_for("lever") != null or _screen.button_for("judge:yes") != null:
			_problems.append("It should be settled.")
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_keys_move_and_cancel_closes() -> String:
	return await _run(func() -> void:
		if _tree.root.gui_get_focus_owner() != _screen.button_for("hear"):
			_problems.append("The first job should have the focus.")
		for step: Array in [[&"ui_down", "close"], [&"ui_up", "hear"]]:
			_send(step[0])
			if _tree.root.gui_get_focus_owner() != _screen.button_for(step[1]):
				_problems.append("%s should reach %s." % step)
		# Every button can be reached by going down.
		Rules.play(GameState, 8)
		var seen: Dictionary = {}
		for i: int in 12:
			seen[_tree.root.gui_get_focus_owner()] = true
			_send(&"ui_down")
		for key: String in ["notch", "judge:yes", "judge:no", "judge:probably", "judge:unsure", "lever", "close"]:
			if not seen.has(_screen.button_for(key)):
				_problems.append("Can't reach %s with the keys." % key)
		_send(&"ui_cancel")
		await _tree.process_frame
		await _tree.process_frame
		if is_instance_valid(_screen) or _tree.root.gui_get_focus_owner() != _holder:
			_problems.append("Cancel should close it and give the focus back."))


func _send(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_screen._input(event)


func test_a_partners_step_reaches_the_open_screen() -> String:
	return await _run(func() -> void:
		GameState.chet_hear()
		if _screen.button_for("hear") != null or _screen.button_for("guess:can") == null:
			_problems.append("The open screen should move on.")
		_check_focus("a partner's step"))


## The radio is there only once Chet calls, and opens the screen from the dome.
func test_the_stand_in_the_dome() -> String:
	var why: String = await _dome_problem()
	if why != "":
		return why
	# Reopened after a settings reset, on a farm whose call is already settled.
	GameSettings.reset()
	return await _settled_dome_problem()


## A dome built after the call was answered: the radio reads out the notebook from the start.
func _settled_dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		Rules.play(GameState, Rules.STEPS.size())
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var radio: ChetRadio = dome.get_node("ChetRadio")
		if not radio.visible or not radio.click.enabled or radio.click.verb != ChetCase.line("verb_look"):
			_problems.append("A settled call: the radio should read out the notebook.")
		radio.click.activate()
		_screen = _tree.get_first_node_in_group(ChetRadioUI.GROUP) as ChetRadioUI
		if _screen == null:
			_problems.append("A settled call: using the radio should open the notebook.")
		else:
			_screen.free()
		dome.free())


func _dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var radio: ChetRadio = dome.get_node("ChetRadio")
		if not radio.visible or not radio.click.enabled or radio.click.verb != ChetCase.line("verb_call"):
			_problems.append("The radio should offer to answer.")
		radio.click.activate()
		_screen = _tree.get_first_node_in_group(ChetRadioUI.GROUP) as ChetRadioUI
		if _screen == null:
			_problems.append("Using the radio should open the call.")
		else:
			_screen.free()
		Rules.play(GameState, Rules.STEPS.size())
		if radio.click.verb != ChetCase.line("verb_look"):
			_problems.append("Afterwards it reads out the notebook.")
		GameState.chet_state = ChetCase.clean()
		var kept: Dictionary = GameState.quest_state.duplicate(true)
		GameState.quest_state.clear()
		GameState.quests_changed.emit()
		if radio.visible or radio.click.enabled:
			_problems.append("No call, no radio.")
		GameState.quest_state.assign(kept)
		GameState.quests_changed.emit()
		if not radio.visible or not radio.click.enabled:
			_problems.append("News of the quests should bring the radio to a guest in the dome.")
		dome.free())


## Nobody's round goes through it, and it stands clear of what is beside it.
func test_the_stand_is_out_of_the_way() -> String:
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var at: Vector3 = (dome.get_node("ChetRadio") as Node3D).position
	var size: Vector3 = ChetRadio.TABLE_SIZE
	var own := Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z)
	var problem: String = ""
	for stand_name: String in ["SpinnerStand", "TerracottaStand", "SentinelStand"]:
		var other: CSGBox3D = dome.get_node(stand_name)
		if own.intersects(Rect2(other.position.x - other.size.x / 2.0, other.position.z - other.size.z / 2.0, other.size.x, other.size.z)):
			problem = "It stands in " + stand_name
	var tray: Vector3 = (dome.get_node("OldStandardsStand") as Node3D).position
	var tray_size: Vector3 = OldStandardsStand.TABLE_SIZE
	if own.intersects(Rect2(tray.x - tray_size.x / 2.0, tray.z - tray_size.z / 2.0, tray_size.x, tray_size.z)):
		problem = "It stands in the old standards' table."
	dome.free()
	for id: String in NpcRounds.ids():
		var route: Array = NpcRounds.route_points(id)
		for i: int in route.size():
			var a: Vector2 = route[i]["at"]
			var b: Vector2 = route[(i + 1) % route.size()]["at"]
			if route[i]["zone"] != NpcRounds.DOME or route[(i + 1) % route.size()]["zone"] != NpcRounds.DOME:
				continue
			for step: int in 21:
				if own.grow(NpcDetours.BODY_M).has_point(a.lerp(b, step / 20.0)):
					problem = "%s walks through it." % id
	return problem
