extends RefCounted
## Shift+Tab is also ui_focus_next unless the match is exact. These screens used to step forward.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _tab(shift: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_TAB
	event.physical_keycode = KEY_TAB
	event.shift_pressed = shift
	event.pressed = true
	_root().push_input(event)


func _focus_steps(back: Control, here: Control, ahead: Control) -> String:
	here.grab_focus()
	_tab(true)
	if _root().gui_get_focus_owner() != back:
		return "Shift+Tab did not move back one."
	here.grab_focus()
	_tab(false)
	if _root().gui_get_focus_owner() != ahead:
		return "Tab did not move forward one."
	return ""


func test_daily_dial_shift_tab_moves_back_one() -> String:
	var blocked: bool = RoverController.input_blocked
	var page := DailyDialUI.new()
	page.dial = DailyDials.row("camp_glass")
	_root().add_child(page)
	var problem: String = "The dial has nowhere to move." if page.buttons.size() < 3 else _focus_steps(page.buttons[0], page.buttons[1], page.buttons[2])
	page.free()
	RoverController.input_blocked = blocked
	return problem


func test_phone_cards_shift_tab_moves_back_one() -> String:
	var phones := preload("res://tests/test_phone_cards.gd").new()
	return await phones._own(func() -> String:
		var page = phones._page()
		var problem: String = "The phone page has nowhere to move." if page.stops.size() < 3 else _focus_steps(page.stops[0], page.stops[1], page.stops[2])
		page.free()
		return problem)


func test_farm_map_shift_tab_moves_back_one() -> String:
	var maps := preload("res://tests/test_farm_map.gd").new()
	return await maps._clean(func() -> String:
		GameState.player_places = {GameState.local_player_id: [ZonePresence.FARM, 0]}
		if not QuestGuide.lead_to("bram_bay"):
			return "Could not start a lead."
		return await maps._with_map(func(ui: FarmMapUI) -> String:
			for row: Dictionary in ui._rows:
				if row.get("present", false):
					ui.select_place(str(row.id))
					break
			ui._refresh_controls()
			var foot: Array[Button] = ui._footer_buttons()
			if foot.size() < 3:
				return "The map footer has %d keys." % foot.size()
			return _focus_steps(foot[0], foot[1], foot[2])))


func test_ping_shift_tab_moves_back_one() -> String:
	var ping := preload("res://tests/test_ping_ui.gd").new()
	return await ping._run(func() -> void:
		ping._open()
		if ping._screen == null:
			ping._problems.append("The map did not open.")
			return
		ping._screen._start_marking()
		var stops: Array[Button] = ping._screen._stops
		if stops.size() < 3:
			ping._problems.append("The mark has nowhere to move.")
			return
		var problem: String = _focus_steps(stops[0], stops[1], stops[2])
		if problem != "":
			ping._problems.append(problem))


func test_side_card_shift_tab_moves_back_one() -> String:
	var cards := preload("res://tests/test_side_card_ui.gd").new()
	return await cards._run(func() -> String:
		var stops: Array[Control] = cards.page._stops
		if stops.size() < 3:
			return "The card has nowhere to move."
		return _focus_steps(stops[0], stops[1], stops[2]))


func test_lamp_repair_shift_tab_moves_back_one() -> String:
	var page = preload("res://scripts/ui/lamp_repair.gd").new()
	_root().add_child(page)
	page.set_process(false)
	var problem: String = ""
	if page.job.dead.is_empty():
		problem = "The board opened with no dead lamp."
	else:
		page.testing = true
		page.index = 8
		page.board.grab_focus()
		_tab(false)
		if page.testing or page.index != 7 or not page.board.has_focus():
			problem = "Tab did not move forward one."
		else:
			page.testing = false
			page.index = 7
			page.board.grab_focus()
			_tab(true)
			if not page.testing or page.index != 8 or not page.board.has_focus():
				problem = "Shift+Tab did not move back one."
	page.free()
	return problem
