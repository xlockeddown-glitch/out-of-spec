extends RefCounted
## R-1 Reads Light: the screen, and the stand in the dome that opens it.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Rules: GDScript = preload("res://tests/test_old_standards.gd")
const DOME: PackedScene = preload("res://scenes/dome_interior.tscn")

var _tree: SceneTree
var _holder: Button
var _screen: OldStandardsUI
var _problems: Array[String] = []
var _helper: StateHelper = StateHelper.new()


## Runs `body` with the tray open on a farm that holds `items`.
func _run(body: Callable, items: Array = OldStandards.ITEMS) -> String:
	_tree = Engine.get_main_loop() as SceneTree
	var old_block: bool = RoverController.input_blocked
	var old_waits: bool = GameClock.morning_waits
	var held: Array = [GameState.walk_collectibles.duplicate(), GameState.walk_areas.duplicate(true), GameState.player_places.duplicate(true)]
	_holder = Button.new()
	_tree.root.add_child(_holder)
	_holder.grab_focus()
	_problems.clear()
	var result: String = await _helper._with_state(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		GameClock.morning_waits = false
		GameState.old_std_state = OldStandards.clean()
		GameState.old_std_secret = {}
		GameState.walk_collectibles.clear()
		GameState.walk_areas.clear()
		GameState.player_places[GameState.local_player_id] = [ZonePresence.DOME, 0]
		if OldStandardsUI.open_for(_holder):
			_problems.append("Nothing to open before R-1 is found.")
		Rules.found(GameState, items, ["lab_terminal", "greenhouse_terminal", "greenhouse_blight", "command_last"])
		OldStandardsUI.open_for(_holder)
		_screen = _tree.get_first_node_in_group(OldStandardsUI.GROUP) as OldStandardsUI
		if not is_instance_valid(_screen):
			return "Couldn't open the tray."
		await body.call()
		if is_instance_valid(_screen):
			_screen.free()
		return "\n".join(_problems))
	_holder.free()
	GameState.old_std_state = OldStandards.clean()
	GameState.old_std_secret = {}
	GameState.walk_collectibles.assign(held[0])
	GameState.walk_areas = held[1]
	GameState.player_places = held[2]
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


func test_play_it_through_at_1280_by_720() -> String:
	return await _run(func() -> void:
		var old_size: Vector2i = _tree.root.content_scale_size
		var old_window: Vector2i = _tree.root.size
		_tree.root.content_scale_size = Vector2i(1280, 720)
		_tree.root.size = Vector2i(1280, 720)
		_screen._fit()
		await _check_fit("the start")
		await _press("hear")
		for item: String in OldStandards.ITEMS:
			await _press("page:" + item, false) if _screen.page != item else null
			await _check_fit(item)
			if _screen.button_for("call:%s:worn" % item) != null:
				_problems.append("%s can't be called with no pass." % item)
			await _press("run:%s:b" % item)
			await _check_fit(item + " one pass")
			await _press("call:%s:worn" % item)
			await _check_fit(item + " too soon")
			await _press("run:%s:a" % item)
			var right: String = Rules.truth(GameState, item)
			await _press("call:%s:%s" % [item, Rules.OTHER[right]])
			await _check_fit(item + " wrong call")
			await _press("call:%s:%s" % [item, right])
			await _check_fit(item + " called")
		await _press("page:record", false)
		await _check_fit("the question")
		for key: String in ["effect:light", "effect:same", "effect:heavy"]:
			await _press(key)
			await _check_fit(key)
		await _press("file")
		await _check_fit("the record")
		if GameState.old_std_stage != "done" or _screen.button_for("file") != null:
			_problems.append("It should be filed.")
		_tree.root.size = old_window
		_tree.root.content_scale_size = old_size)


func test_the_page_says_when_one_is_still_in_the_hab() -> String:
	return await _run(func() -> void:
		await _press("hear")
		await _press("page:record", false)
		if _screen.button_for("effect:heavy") != null:
			_problems.append("The question waits for all three.")
		await _press("page:thermometer", false)
		if _screen.button_for("run:thermometer:a") != null:
			_problems.append("The thermometer isn't here.")
		Rules.found(GameState, ["thermometer"], [])
		GameState.old_std_found()
		if _screen.button_for("run:thermometer:a") == null:
			_problems.append("A partner's find should reach the open page."), ["mass", "block"])


func test_keys_move_and_cancel_closes() -> String:
	return await _run(func() -> void:
		var before: Control = _tree.root.gui_get_focus_owner()
		if before != _screen.button_for("hear"):
			_problems.append("The first job should have the focus.")
		for step: Array in [[&"ui_down", "close"], [&"ui_up", "hear"]]:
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


## The stand is there only once R-1 is, shows what is held, and opens the screen from the dome.
func test_the_stand_in_the_dome() -> String:
	var why: String = await _dome_problem()
	if why != "":
		return why
	# Reopened after a settings reset, on a farm where R-1 is already filed.
	GameSettings.reset()
	return await _filed_dome_problem()


## A dome built after R-1 was filed: the stand reads its mass from the start.
func _filed_dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		GameState.old_std_state = OldStandards.clean().merged({ "heard": true, "effect": true, "filed": 7, "by": "host",
			"runs": { "mass": { "a": -0.26, "b": 0.34 }, "block": {}, "thermometer": {} } }, true)
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var stand: OldStandardsStand = dome.get_node("OldStandardsStand")
		if not stand.visible or not stand.click.enabled or not stand._title.text.contains("999.700 g") or stand.click.verb != OldStandards.line("verb_look"):
			_problems.append("A filed R-1 should stand there with its mass: " + stand._title.text)
		dome.free(), ["mass", "block"])


func _dome_problem() -> String:
	return await _run(func() -> void:
		_screen.free()
		var dome: Node = DOME.instantiate()
		_tree.root.add_child(dome)
		await _tree.process_frame
		var stand: OldStandardsStand = dome.get_node("OldStandardsStand")
		if not stand.visible or not stand.click.enabled or stand.click.verb != OldStandards.line("verb_ask"):
			_problems.append("The stand should offer to ask.")
		if not stand._shapes.mass.visible or stand._shapes.thermometer.visible:
			_problems.append("It should show what is held.")
		stand.click.activate()
		_screen = _tree.get_first_node_in_group(OldStandardsUI.GROUP) as OldStandardsUI
		if _screen == null:
			_problems.append("Using the stand should open the tray.")
		else:
			_screen.free()
		var kept: Dictionary = GameState.old_std_state
		GameState.old_std_state = OldStandards.clean().merged({ "heard": true, "effect": true, "filed": 7, "by": "host",
			"runs": { "mass": { "a": -0.26, "b": 0.34 }, "block": {}, "thermometer": {} } }, true)
		GameState.old_std_changed.emit()
		if not stand._title.text.contains("999.700 g") or stand.click.verb != OldStandards.line("verb_look"):
			_problems.append("R-1 should stand there with its mass: " + stand._title.text)
		GameState.old_std_state = kept
		GameState.walk_collectibles.clear()
		GameState.old_std_changed.emit()
		if stand.visible or stand.click.enabled:
			_problems.append("No R-1, no stand.")
		GameState.walk_collectibles["old_standard_mass"] = 1
		GameState.cooking_changed.emit()
		if not stand.visible or not stand.click.enabled:
			_problems.append("News of the find should bring the stand to a guest in the dome.")
		dome.free(), ["mass", "block"])


## Nobody's round goes through it, and it stands clear of the tanks beside it.
func test_the_stand_is_out_of_the_way() -> String:
	var dome: Node = DOME.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(dome)
	var at: Vector3 = (dome.get_node("OldStandardsStand") as Node3D).position
	var size: Vector3 = OldStandardsStand.TABLE_SIZE
	var own := Rect2(at.x - size.x / 2.0, at.z - size.z / 2.0, size.x, size.z)
	var problem: String = ""
	for stand_name: String in ["SpinnerStand", "TerracottaStand", "SentinelStand"]:
		var other: CSGBox3D = dome.get_node(stand_name)
		if own.intersects(Rect2(other.position.x - other.size.x / 2.0, other.position.z - other.size.z / 2.0, other.size.x, other.size.z)):
			problem = "It stands in " + stand_name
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
