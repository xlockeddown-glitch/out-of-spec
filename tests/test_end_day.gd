extends RefCounted
## Call It a Day: END THE DAY in the actions menu, its second press, and the menu's list.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const FARM: String = "res://scenes/main_farm.tscn"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body(menu)` on day 3 at noon with the farm's own scene current (`scene_path`), so
## there is a bed or not as in play. Everything it changes is put back.
func _with_menu(scene_path: String, body: Callable) -> String:
	var tree: SceneTree = _tree()
	var held: Dictionary = { "open": SaveGame.farm_open, "scene": tree.current_scene, "block": RoverController.input_blocked,
		"in_bed": CoopBeds.in_bed.duplicate(), "solo": CoopBeds._last_solo_msec, "players": CoopSession.players.duplicate() }
	# Only its path is looked at: the farm itself takes seconds to build.
	var scene := Node.new()
	scene.scene_file_path = scene_path
	tree.root.add_child(scene)
	tree.current_scene = scene
	var sent: Array[StringName] = []
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	menu.sender = func(action: StringName) -> void: sent.append(action)
	scene.add_child(menu)
	RoverController.input_blocked = false
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		SaveGame.farm_open = true
		GameState.player_places.clear()
		GameState.plantings.clear()
		GameClock.paused = false
		GameClock.set_process(false)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
		CoopBeds._last_solo_msec = -1000000
		var out: String = await body.call(menu)
		if out == "" and not sent.is_empty():
			out = "END THE DAY must not be sent on to the scene: %s." % [sent]
		GameClock.set_process(true)
		SaveGame.farm_open = held["open"]
		return out)
	scene.free()
	tree.current_scene = held["scene"]
	SaveGame.farm_open = held["open"]
	CoopBeds.in_bed.assign(held["in_bed"])
	CoopBeds._last_solo_msec = held["solo"]
	CoopSession.players.assign(held["players"])
	RoverController.input_blocked = held["block"]
	return problem


func test_alone_it_takes_a_second_press_and_the_next_day_comes() -> String:
	return await _with_menu(FARM, func(menu: ActionsMenuUI) -> String:
		menu.open()
		var first: Button = menu.buttons()[0]
		if first.text != EndDayPage.TITLE or not first.has_focus():
			return "END THE DAY must be the first row, with the focus."
		first.pressed.emit()
		var page: EndDayPage = menu._end_day
		if GameClock.get_day_index() != 3 or not page.is_visible_in_tree() or menu._scroll.visible:
			return "The first press must only ask."
		if not page._back.has_focus() or page._go.disabled or not page._what.text.contains("06:00"):
			return "The page must say what happens and start on NOT YET, got '%s'." % page._what.text
		page._back.pressed.emit()
		if menu.visible or GameClock.get_day_index() != 3 or RoverController.input_blocked:
			return "NOT YET must close the menu and leave the day alone."
		menu.open()
		if not menu._scroll.visible or page.visible:
			return "Opened again, the menu must show its rows."
		menu.buttons()[0].pressed.emit()
		page._go.pressed.emit()
		await _tree().process_frame
		if GameClock.get_day_index() != 4 or absf(GameClock.get_hour() - 6.0) > 0.01:
			return "GO TO BED must bring the next morning, got day %d." % GameClock.get_day_index()
		if menu.visible or RoverController.input_blocked:
			return "The new day must close the menu."
		return "")


func test_off_the_farm_it_says_why_and_does_nothing() -> String:
	for path: String in [SceneSwitcher.DOME_SCENE, SceneSwitcher.TUNNELS_SCENE]:
		var problem: String = await _with_menu(path, func(menu: ActionsMenuUI) -> String:
			menu.offered = ActionsMenuUI.PANEL_ACTIONS
			menu.open()
			menu.buttons()[0].pressed.emit()
			var page: EndDayPage = menu._end_day
			if page._what.text != CoopBeds.here_refusal() or page._what.text == "" or not page._go.disabled:
				return "%s: the page must say why there is no bed, got '%s'." % [path, page._what.text]
			if not page._back.has_focus():
				return "%s: a pad needs the way back." % path
			page._go.pressed.emit()
			await _tree().process_frame
			return "" if GameClock.get_day_index() == 3 else "%s: the day must not end." % path)
		if problem != "":
			return problem
	return ""


## The host's own screen with a friend in: they lie down, the day waits, and they can get up.
func test_with_a_friend_it_puts_you_to_bed_and_the_day_waits() -> String:
	var session: Node = (load("res://scripts/autoload/CoopSession.gd") as GDScript).new()
	var real: Node = CoopBeds.session
	var out: String = await _with_menu(FARM, func(menu: ActionsMenuUI) -> String:
		var me: String = GameState.local_player_id
		_tree().root.add_child(session)
		session.host(0)
		if not session.is_hosting():
			return "Setup: the test session must host."
		session.players.assign([me, "player_2"])
		CoopBeds.session = session
		CoopSession.players.assign([me, "player_2"])
		menu.open()
		menu.buttons()[0].pressed.emit()
		var page: EndDayPage = menu._end_day
		if not page._what.text.contains("ends when everyone is in bed") or not page._what.text.contains("PLAYER 2"):
			return "It must say the day waits, and for whom: '%s'." % page._what.text
		page._go.pressed.emit()
		if not me in CoopBeds.in_bed or GameClock.get_day_index() != 3:
			return "GO TO BED must put the player to bed (%s) and leave the day (%d)." % [CoopBeds.in_bed, GameClock.get_day_index()]
		if not menu.visible or page._go.text != EndDayPage.GET_UP or not page._what.text.begins_with(EndDayPage.IN_BED):
			return "In bed the page must stay, say so and offer GET UP."
		page._go.pressed.emit()
		return "" if CoopBeds.in_bed.is_empty() else "GET UP must get the player up.")
	CoopBeds.session = real
	session.leave()
	session.free()
	GameClock.morning_waits = false
	return out


func test_the_undone_line_counts_ripe_crops_and_due_instruments() -> String:
	return await _with_menu(FARM, func(_menu: ActionsMenuUI) -> String:
		var ids: Array[String] = GameState.unit_ids()
		for id: String in ids + GameState.standard_ids():
			GameState.get_sensor(id).cal_due_day = 90
		if EndDayPage.undone_text() != "":
			return "Nothing undone must say nothing, got '%s'." % EndDayPage.undone_text()
		GameState.get_sensor(ids[0]).cal_due_day = 4
		if EndDayPage.undone_text() != "":
			return "Due tomorrow is not undone today."
		GameState.get_sensor(ids[0]).cal_due_day = 3
		var name: String = GameState.instrument_name(ids[0])
		if EndDayPage.undone_text() != "Not done today: the %s calibration." % name:
			return "One due instrument is named, got '%s'." % EndDayPage.undone_text()
		var crop: String = "dust_turnip"
		for x: int in 2:
			GameState.plantings[Vector3i(x, 0, 0)] = { "crop_id": crop, "days_grown": 99, "setpoint": 0.2, "out_of_band_days": 0 }
		GameState.plantings[Vector3i(5, 0, 0)] = { "crop_id": crop, "days_grown": 0, "setpoint": 0.2, "out_of_band_days": 0 }
		GameState.get_sensor(ids[1]).cal_due_day = 1
		var want: String = "Not done today: 2 ripe crops and 2 calibrations."
		return "" if EndDayPage.undone_text() == want else "Got '%s'." % EndDayPage.undone_text())


## A guest's clock is set by the host's and never sends day_started.
func test_the_open_page_keeps_up_with_the_farm_and_closes_on_a_new_day() -> String:
	return await _with_menu(FARM, func(menu: ActionsMenuUI) -> String:
		for id: String in GameState.unit_ids() + GameState.standard_ids():
			GameState.get_sensor(id).cal_due_day = 90
		menu.open()
		menu.buttons()[0].pressed.emit()
		var page: EndDayPage = menu._end_day
		if page._undone.visible:
			return "Nothing is undone yet, got '%s'." % page._undone.text
		GameState.plantings[Vector3i(1, 0, 0)] = { "crop_id": "dust_turnip", "days_grown": 99, "setpoint": 0.2, "out_of_band_days": 0 }
		page._process(EndDayPage.RECOUNT_S)
		if not page._undone.visible or page._undone.text != "Not done today: 1 ripe crop.":
			return "A crop that ripens while the page is up must show, got '%s'." % page._undone.text
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 6.0)
		page._process(0.0)
		return "" if not menu.visible else "The page must close when the day it asked about is over.")


func test_the_menu_is_in_groups_and_every_heading_starts_at_a_row() -> String:
	var known: Array = ActionsMenuUI.ENTRIES.map(func(entry: Dictionary) -> StringName: return entry["action"])
	for action: StringName in ActionsMenuUI.HEADINGS:
		if not action in known:
			return "The heading at %s starts at no entry." % action
	var menu := ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS)
	_tree().root.add_child(menu)
	menu.open()
	var headings: Array = menu._rows.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Label) -> String: return n.text)
	menu.close()
	menu.free()
	return "" if headings == [ActionsMenuUI.DAY_HEADING, "PANELS"] else "The dome shows only the headings it has rows for, got %s." % [headings]


## Every row the farm can ever show: the nine standards and a full job board too.
func test_the_whole_menu_fits_a_small_window_and_scrolls_with_the_focus() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		GameState.tier1_unlocked = true
		GameState.job_board.clear()
		var templates: Array[Dictionary] = GameState._job_templates()
		for i: int in ActionsMenuUI.JOB_ACTIONS.size():
			GameState.job_board.append(templates[i % templates.size()].duplicate(true))
		var held: bool = RoverController.input_blocked
		var problem: String = ""
		for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			var viewport := SubViewport.new()
			viewport.size = size
			_tree().root.add_child(viewport)
			var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
			viewport.add_child(menu)
			menu.open()
			for i: int in 3:
				await _tree().process_frame
			var panel: Control = menu.get_child(0).get_child(0)
			var window := Rect2(Vector2.ZERO, size)
			if not window.encloses(panel.get_global_rect()):
				problem = "At %s the menu runs off the window: %s." % [size, panel.get_global_rect()]
			var last: Button = menu.buttons().back()
			last.grab_focus()
			for i: int in 3:
				await _tree().process_frame
			if problem == "" and not menu._scroll.get_global_rect().grow(1.0).encloses(last.get_global_rect()):
				problem = "At %s the list must scroll to the focused row." % size
			menu.close()
			viewport.free()
		RoverController.input_blocked = held
		return problem)


func test_the_coop_panels_bed_button_needs_two_presses_alone() -> String:
	return await _with_menu(FARM, func(menu: ActionsMenuUI) -> String:
		var coop := CoopUI.new()
		menu.get_parent().add_child(coop)
		coop.open()
		coop._bed.grab_focus()
		await coop._on_bed()
		if GameClock.get_day_index() != 3 or coop._bed.text != CoopUI.BED_AGAIN:
			return "The first press must only ask, got '%s'." % coop._bed.text
		coop._close_button.grab_focus()
		coop._refresh()
		if coop._bed.text != "GO TO BED":
			return "Moving away must take the first press back."
		await coop._on_bed()
		await coop._on_bed()
		return "" if GameClock.get_day_index() == 4 else "The second press must end the day.")
