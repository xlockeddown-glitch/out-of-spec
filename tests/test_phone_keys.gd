extends RefCounted
## Slice 791 review: who holds the keys while the phone is out, rows that must be seen before
## they act, and what a scene change or a card setting does to the unread dot.

const PAD_ENTRY: StringName = ActionsMenuUI.PHONE_PAGES
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")

var _link: Callable
var _pages: RefCounted = preload("res://tests/test_phone_pages.gd").new()


func _own(body: Callable) -> String:
	return await _pages._own(body)


func _hud() -> FieldPhoneHUD:
	return _pages._hud()


func _free(hud: FieldPhoneHUD) -> void:
	_pages._free(hud)


func _wait(frames: int = 2) -> void:
	await _pages._wait(frames)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _send(hud: FieldPhoneHUD, event: InputEvent) -> void:
	hud.get_viewport().push_input(event, true)


func _action(hud: FieldPhoneHUD, action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		_send(hud, event)


func _key(hud: FieldPhoneHUD, code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_send(hud, event)


func _pad(hud: FieldPhoneHUD, button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		_send(hud, event)


func _stick(hud: FieldPhoneHUD, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	_send(hud, event)


func _click(hud: FieldPhoneHUD, button: Control) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.pressed = pressed
		_send(hud, event)


func _focus(hud: FieldPhoneHUD) -> Control:
	return hud.get_viewport().gui_get_focus_owner()


func _job_rows(count: int) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for i: int in count:
		offers.append({ "id": "job_%d" % i, "text": "Kestrel: a long tire pressure gauge job number %d (pressure), 150 CR, 2 days" % i, "disabled": false })
	return offers


## A phone in a small window of its own, `size` in the game's units.
func _in_view(size: Vector2i, body: Callable) -> String:
	return await _own(func() -> String:
		var viewport := SubViewport.new()
		viewport.size = size
		viewport.disable_3d = true
		_tree().root.add_child(viewport)
		var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
		viewport.add_child(hud)
		await _wait(6)
		var problem: String = await body.call(hud)
		viewport.remove_child(hud)
		hud.free()
		viewport.free()
		return problem)


func test_a_click_leaves_no_focus_behind() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.show_bram("Bring ore for treads.", 4, 5, false)
		await _wait(4)
		hud.close_bay()
		await _wait(4)
		_click(hud, hud._page_buttons[1])
		await _wait(4)
		if hud.current_page() != FieldPhoneHUD.Page.TASKS:
			return "A click turns the page."
		if _focus(hud) != null or hud.has_keys():
			return "A clicked page name keeps no focus."
		for code: Key in [KEY_RIGHT, KEY_LEFT, KEY_RIGHT, KEY_TAB, KEY_DOWN]:
			_key(hud, code)
			if _focus(hud) != null or hud.current_page() != FieldPhoneHUD.Page.TASKS:
				return "%s after a click belongs to the rover." % OS.get_keycode_string(code)
		_click(hud, hud._page_buttons[0])
		await _wait(4)
		_click(hud, hud._bay_banner_button)
		await _wait(4)
		if not hud.is_bay_open() or _focus(hud) != null:
			return "OPEN BRAM'S BAY opens by a click and keeps no focus."
		_click(hud, hud._bay_back_button)
		await _wait(4)
		if hud.is_bay_open():
			return "BACK closes the bay."
		for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT]:
			_pad(hud, button)
		_key(hud, KEY_SPACE)
		if hud.is_bay_open() or hud.current_page() != FieldPhoneHUD.Page.DRIVE or _focus(hud) != null:
			return "Pad A and Space after a click press nothing on the phone."
		return "")


func test_a_pad_reaches_every_page_from_the_menu() -> String:
	return await _own(func() -> String:
		var hud: FieldPhoneHUD = _hud()
		var menu := ActionsMenuUI.new([&"install_spool"] as Array[StringName])
		_tree().root.add_child(menu)
		# Even a phone in the pocket comes out for it.
		GameSettings.toggle_phone()
		await _wait()
		var problem: String = ""
		if menu.rows().filter(func(row: Dictionary) -> bool: return row.get("action") == PAD_ENTRY).size() != 1:
			problem = "The menu has one entry for the phone's pages."
		menu.open()
		await _wait()
		menu._pick(PAD_ENTRY)
		await _wait()
		if problem == "" and (hud.put_away or _focus(hud) != hud._page_buttons[0]):
			problem = "The phone comes out with the open page's name in focus."
		if problem == "" and not RoverController.panel_has_stick(_tree()):
			problem = "The rover waits while the pad turns pages."
		var seen: Array[int] = [int(hud.current_page())]
		for _i: int in 2:
			_pad(hud, JOY_BUTTON_DPAD_RIGHT)
			await _wait()
			seen.append(int(hud.current_page()))
		if problem == "" and seen != [0, 1, 2]:
			problem = "The pad turned to %s." % [seen]
		# One push of the stick is one page, however many events it sends.
		for value: float in [0.6, 0.8, 1.0]:
			_stick(hud, JOY_AXIS_LEFT_X, value)
		if problem == "" and hud.current_page() != FieldPhoneHUD.Page.DRIVE:
			problem = "One push turns one page, around the end: now %d." % int(hud.current_page())
		_stick(hud, JOY_AXIS_LEFT_X, 0.0)
		_pad(hud, JOY_BUTTON_B)
		await _wait()
		if problem == "" and (hud.has_keys() or _focus(hud) != null or RoverController.panel_has_stick(_tree())):
			problem = "B gives the pad back to the rover."
		# Driving on does too, and so does a panel that opens.
		hud.enter_keys()
		_stick(hud, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		if problem == "" and (hud.has_keys() or _focus(hud) != null):
			problem = "The throttle gives the pad back."
		hud.enter_keys()
		_key(hud, KEY_W)
		if problem == "" and hud.has_keys():
			problem = "W drives on."
		hud.enter_keys()
		menu.open()
		await _wait()
		if problem == "" and hud.has_keys():
			problem = "A panel that opens takes the keys."
		if problem == "" and hud.enter_keys():
			problem = "The phone does not take the keys under an open panel."
		menu.close()
		hud.enter_keys()
		GameSettings.toggle_phone()
		await _wait()
		if problem == "" and (hud.has_keys() or RoverController.panel_has_stick(_tree())):
			problem = "A phone put away gives the keys back."
		menu.free()
		_free(hud)
		return problem)


func test_the_keys_never_start_on_a_key_that_pays() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.show_jobs(PackedStringArray(), _job_rows(3), "")
		hud.show_bram("Bring ore for treads.", 4, 5, false)
		hud.open_bay(false)
		await _wait(4)
		hud.enter_keys()
		if _focus(hud) != hud._bay_back_button:
			return "In Bram's bay the keys start on BACK."
		_action(hud, &"ui_accept")
		await _wait(3)
		if hud.is_bay_open() or _focus(hud) != hud._page_buttons[hud.current_page()]:
			return "BACK by key closes the bay and passes the focus to the page name."
		return "")


## A redrawn row keeps the keys; a pinned one goes, and passes them to the next goal in the window.
func test_a_pin_by_key_keeps_the_focus() -> String:
	return await _with_goals(Vector2i(1920, 1080), _pin_by_key)


## Runs `body` on TASKS with some goals open, and puts the player's own goals and pins back.
func _with_goals(size: Vector2i, body: Callable) -> String:
	return await _in_view(size, func(hud: FieldPhoneHUD) -> String:
		var kept: Dictionary = GameState.quest_state.duplicate(true)
		var kept_pins: String = QuestPin.path
		QuestPin.path = "user://test_phone_keys_pins.cfg"
		QuestPin.reset()
		for quest: Dictionary in QuestEngine.quests():
			if str(quest.get("scope", "")) == "farm" and str(quest.get("kind", "")) in ["story", "lab"] and GameState.quest_state.size() < 4:
				GameState.quest_state[str(quest["id"])] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		hud._refresh_quests_card()
		await _wait(4)
		var problem: String = await body.call(hud)
		GameState.quest_state = kept
		DirAccess.remove_absolute(QuestPin.path)
		QuestPin.path = kept_pins
		QuestPin.reset()
		return problem)


func _pin_by_key(hud: FieldPhoneHUD) -> String:
	hud.enter_keys()
	for i: int in hud._ideas.size():
		if hud._idea_buttons[i].disabled:
			continue
		_action(hud, &"ui_down")
		if _focus(hud) != hud._idea_buttons[i]:
			return "Down missed idea %d." % i
	_action(hud, &"ui_down")
	var row: Control = _focus(hud)
	if row == null or not String(row.name).begins_with("PinQuest_"):
		return "Down goes from the page name to the first goal, not %s." % [row]
	# New words on the same row (a step done, a pin) redraw it under the player's thumb.
	var kept_name: StringName = row.name
	hud._open_quest_signature = PackedStringArray()
	hud._refresh_quests_card()
	await _wait(3)
	if _focus(hud) == null or _focus(hud).name != kept_name:
		return "A redrawn goal keeps the focus."
	# Each pin, from the first row and then from the last one, takes its own row away.
	for steps: int in [0, 3]:
		for _i: int in steps:
			_action(hud, &"ui_down")
			await _wait()
		kept_name = _focus(hud).name
		var scrolled: int = hud._page_scroll.scroll_vertical
		_action(hud, &"ui_accept")
		await _wait(6)
		if QuestPin.pinned() != String(kept_name).trim_prefix("PinQuest_"):
			return "The key pins the goal %s, not %s." % [kept_name, QuestPin.pinned()]
		row = _focus(hud)
		if hud._open_quests_box.get_children().any(func(child: Node) -> bool: return child.name == kept_name):
			return "This test needs the pinned goal's row to go."
		if row == null or not hud.has_keys() or row.get_parent() != hud._open_quests_box:
			return "Pinning by key passes the keys to a goal beside it, not %s." % [row]
		if not hud._row_in_view(row) or hud._page_scroll.scroll_vertical != scrolled:
			return "The goal with the keys is in view and the page did not jump: %d to %d." % [scrolled, hud._page_scroll.scroll_vertical]
	return ""


func test_a_goal_out_of_the_window_is_shown_before_it_pins() -> String:
	return await _with_goals(Vector2i(1200, 640), func(hud: FieldPhoneHUD) -> String:
		hud.show_jobs(PackedStringArray(), _job_rows(5), "")
		await _wait(6)
		for press: Callable in _presses():
			hud.enter_keys()
			for _i: int in 3 + hud._ideas.filter(func(idea: Dictionary) -> bool: return idea.kind != "Rest").size():
				_action(hud, &"ui_down")
				await _wait()
			var row: Control = _focus(hud)
			if row == null or row != hud._open_quests_box.get_child(-1):
				return "This test needs the keys on the last goal, not %s." % [row]
			var goal: String = String(row.name).trim_prefix("PinQuest_")
			var acted: Callable = func() -> bool: return QuestPin.pinned() == goal
			var problem: String = await _shown_then_acts(hud, row, press, acted)
			if problem != "":
				return "A goal: " + problem
			hud.leave_keys()
			await _wait()
		return "")


func test_sell_out_of_the_window_is_shown_before_it_sells() -> String:
	return await _in_view(Vector2i(1200, 640), func(hud: FieldPhoneHUD) -> String:
		hud.show_bram("Bring ore for treads. ".repeat(40), 4, 5, false)
		var bin: Array[Dictionary] = GameState.harvest_bin.duplicate(true)
		GameState.harvest_bin.assign([{"gift_id": "egg"}])
		GameState.crops_changed.emit()
		var sold: Array[bool] = []
		hud.sell_pressed.connect(func() -> void: sold.append(true))
		var acted: Callable = func() -> bool: return not sold.is_empty()
		var trouble: String = ""
		for press: Callable in _presses():
			sold.clear()
			hud.open_bay(false)
			await _wait(8)
			hud.enter_keys()
			trouble = await _shown_then_acts(hud, hud._sell_key, press, acted)
			if trouble != "":
				break
			hud.leave_keys()
		GameState.harvest_bin.assign(bin)
		if trouble != "":
			return "SELL: " + trouble
		# The keys that start in a bay scrolled past BACK start with it in view.
		hud.open_bay(false)
		await _wait(8)
		hud.enter_keys()
		for _i: int in 12:
			_action(hud, &"ui_down")
			await _wait()
		_pad(hud, JOY_BUTTON_B)
		await _wait()
		if hud.has_keys() or hud._row_in_view(hud._bay_back_button):
			return "This test needs a bay left scrolled past BACK."
		hud.enter_keys()
		await _wait()
		return "" if _focus(hud) == hud._bay_back_button and hud._row_in_view(hud._bay_back_button) else "The keys start on BACK, in view.")


func test_the_arrow_key_out_of_the_window_is_shown_before_it_acts() -> String:
	return await _with_goals(Vector2i(1200, 360), func(hud: FieldPhoneHUD) -> String:
		hud.set_uplink(true, 0.8, 0.05)
		hud.set_relay(true, false, "2", false)
		hud.set_driving(true)
		hud.set_speed(3.0)
		hud.set_battery(0.8)
		hud.set_drift(3.2, DriftingSensor.Band.OUT_OF_TOLERANCE)
		QuestPin.pin(str(GameState.quest_state.keys()[0]))
		hud._refresh_pinned()
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		await _wait(8)
		for press: Callable in _presses():
			hud.enter_keys()
			_action(hud, &"ui_down")
			await _wait()
			if _focus(hud) != hud._goal_button:
				return "This test needs the keys on the arrow's key, not %s." % [_focus(hud)]
			var before: bool = GameSettings.show_the_way()
			var acted: Callable = func() -> bool: return GameSettings.show_the_way() != before
			var problem: String = await _shown_then_acts(hud, hud._goal_button, press, acted)
			if problem != "":
				return "The arrow: " + problem
			hud.leave_keys()
			await _wait()
		return "")


func _presses() -> Array[Callable]:
	return [
		func(hud: FieldPhoneHUD) -> void: _pad(hud, JOY_BUTTON_A),
		func(hud: FieldPhoneHUD) -> void: _key(hud, KEY_SPACE),
		func(hud: FieldPhoneHUD) -> void: _key(hud, KEY_ENTER),
	]


## Down past the last key scrolls `stop`, which has the focus, out of the window. One press then
## only shows it, the next one acts.
func _shown_then_acts(hud: FieldPhoneHUD, stop: Control, press: Callable, acted: Callable) -> String:
	for _i: int in 12:
		_action(hud, &"ui_down")
		await _wait()
	if _focus(hud) != stop or hud._row_in_view(stop):
		return "this test needs it focused and out of the window, not %s at %s in %s." % [_focus(hud), stop.get_global_rect(), hud._page_scroll.get_global_rect()]
	press.call(hud)
	await _wait(3)
	if acted.call():
		return "a press out of the window acted unseen."
	if _focus(hud) != stop or not hud._row_in_view(stop):
		return "the first press brings it into view."
	press.call(hud)
	await _wait(4)
	return "" if acted.call() else "in view, the press acts."


func test_a_scrolled_out_row_is_shown_before_it_acts() -> String:
	return await _in_view(Vector2i(1200, 640), func(hud: FieldPhoneHUD) -> String:
		hud.set_credibility("TRUSTED, 40 % to ACCREDITED", "Finish 2 jobs", "Level 2")
		hud.show_jobs(PackedStringArray(["JOB-0001 Lin: a soil probe, due day 7, 100 CR"]), _job_rows(5), "")
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		await _wait(8)
		if hud._row_in_view(hud._job_buttons[4]):
			return "This test needs a fifth offer below the window."
		if not hud.reveal(&"job", 4):
			return "The page is open but the fifth offer is not in view: the first press only shows it."
		await _wait(6)
		if not hud._row_in_view(hud._job_buttons[4]):
			return "The first press brings the fifth offer into view."
		if hud.reveal(&"job", 4):
			return "In view, the key takes the offer."
		# The same for Bram's rows, both ways.
		hud.show_bram("Bring ore for treads. " .repeat(12), 4, 5, false)
		var standards: Array[Dictionary] = []
		for i: int in 9:
			standards.append({ "id": "std_%d" % i, "text": "A reference standard with a long name, number %d, 900 CR" % i, "disabled": false })
		hud.show_standards(standards, "Bram's note")
		hud.open_bay(false)
		await _wait(8)
		for step: Array in [[&"buy", 8], [&"trade", 0]]:
			if not hud.reveal(step[0], step[1]):
				return "%s is scrolled out: the first press only shows it." % step[0]
			await _wait(6)
			if hud.reveal(step[0], step[1]):
				return "%s is in view now: the key acts." % step[0]
		return "")


## Up and down scroll a page past its last key, so a pad can read all five offers.
func test_the_keys_scroll_to_the_fifth_offer() -> String:
	return await _in_view(Vector2i(1200, 640), func(hud: FieldPhoneHUD) -> String:
		hud.show_jobs(PackedStringArray(), _job_rows(5), "")
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		await _wait(8)
		if hud._row_in_view(hud._job_buttons[4]):
			return "This test needs a fifth offer below the window."
		hud.enter_keys()
		for _i: int in 20:
			_action(hud, &"ui_down")
			await _wait()
		if not hud._row_in_view(hud._job_buttons[4]):
			return "Down never reaches the fifth offer."
		for _i: int in 30:
			_action(hud, &"ui_up")
			await _wait()
		if hud._page_scroll.scroll_vertical != 0 or _focus(hud) != hud._page_buttons[1]:
			return "Up goes back to the page name."
		return "")


## 1280 x 720 with text size 1.25 is a screen of 1536 x 864 game units.
func test_big_text_fits_with_footer_bay_and_scroll_end() -> String:
	return await _in_view(Vector2i(1280, 720), func(hud: FieldPhoneHUD) -> String:
		var viewport := hud.get_viewport() as SubViewport
		viewport.size_2d_override = Vector2i(1536, 864)
		viewport.size_2d_override_stretch = true
		hud.set_uplink(true, 0.8, 0.05)
		hud.set_relay(false, false, "1", true)
		hud.set_drift(3.2, DriftingSensor.Band.OUT_OF_TOLERANCE)
		hud.show_jobs(PackedStringArray(["JOB-0001 Lin: a soil probe, due day 7, 100 CR"]), _job_rows(5), "")
		hud.show_bram("Bring ore for treads. ".repeat(12), 4, 5, false)
		hud.show_wheel_service("Wheel service, 40 CR", true)
		for i: int in 12:
			hud.push_log("VANCE: Audit tomorrow morning, line %d. Bring every certificate you own." % i)
		var view := Rect2(Vector2.ZERO, Vector2(1536, 864))
		for page: int in 4:
			if page == 3:
				hud.open_bay(false)
			else:
				hud.set_page(page as FieldPhoneHUD.Page, false)
			await _wait(10)
			if hud.get_viewport_rect().size != view.size:
				return "The text size did not reach the phone's window: %s." % hud.get_viewport_rect().size
			var bezel: Rect2 = hud._bezel.get_global_rect()
			var window: Rect2 = hud._page_scroll.get_global_rect()
			var footer: Rect2 = hud._slot_spool_button.get_global_rect()
			if not view.grow(1.0).encloses(bezel):
				return "Page %d: the phone runs off the screen, %s." % [page, bezel]
			if not hud._slot_spool_button.is_visible_in_tree() or not bezel.grow(1.0).encloses(footer) or footer.position.y < window.end.y - 1.0:
				return "Page %d: the bottom key is cut, %s in %s." % [page, footer, bezel]
			if page == 3 and not window.grow(1.0).encloses(hud._bay_back_button.get_global_rect()):
				return "BACK is not in view when the bay opens."
			hud._page_scroll.scroll_vertical = 1_000_000
			await _wait(3)
			var stack: Rect2 = hud._page_stack.get_global_rect()
			if stack.end.y > window.end.y + 1.0 or stack.end.x > window.end.x + 1.0:
				return "Page %d: its end cannot be read, %s in %s." % [page, stack, window]
		return "")


func test_leaving_the_bay_keeps_a_page_being_read() -> String:
	return await _in_view(Vector2i(1200, 640), func(hud: FieldPhoneHUD) -> String:
		hud.show_jobs(PackedStringArray(), _job_rows(5), "")
		hud.show_bram("Bring ore for treads.", 4, 5, false)
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		await _wait(8)
		hud._page_scroll.scroll_vertical = 40
		await _wait()
		if hud._page_scroll.scroll_vertical != 40:
			return "This test needs a page that scrolls."
		hud.hide_bram()
		await _wait(6)
		return "" if hud._page_scroll.scroll_vertical == 40 else "Driving out of the bay moved the page being read.")


func test_the_way_back_is_first_on_drive() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.set_rover_away()
		hud.set_molt("WAY BACK 120 m", true)
		await _wait(3)
		if hud.current_page() != FieldPhoneHUD.Page.DRIVE or not hud._way_label.is_visible_in_tree() or not hud._way_label.text.contains("120"):
			return "On foot in the tube DRIVE shows the way back."
		if _pages._visible_children(hud._drive_page) > 4:
			return "DRIVE has more than 4 blocks."
		hud.set_molt("SILK READY")
		await _wait(3)
		if hud._way_label.visible or not hud._molt_label.visible:
			return "Out of the tube the line goes and the tank's words come back."
		return "")


## Each card setting is checked with its page open, both ways.
func test_card_settings_on_their_pages() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.set_uplink(true, 0.8, 0.05)
		hud.set_speed(3.0)
		hud.set_battery(0.8)
		hud.set_fuel(30.0)
		hud.set_drift(0.1, DriftingSensor.Band.IN_BAND)
		hud.show_jobs(PackedStringArray(), [{ "id": "a", "text": "Lin: a soil probe", "disabled": true }], "")
		hud.push_log("SYS: The bench is free.")
		hud._attention.stop()
		var pages: Dictionary[String, Array] = {
			"weather": [0, hud._weather_label],
			"tractor": [0, hud._speed_label],
			"power": [0, hud._battery_label],
			"jobs": [1, hud._jobs_card],
			"log": [2, hud._comms_list],
		}
		for id: String in pages:
			hud.set_page(int(pages[id][0]) as FieldPhoneHUD.Page, false)
			for on: bool in [false, true]:
				GameSettings.set_phone_card(id, on)
				await _wait()
				if (pages[id][1] as Control).is_visible_in_tree() != on:
					return "The %s setting is %s but its row is not." % [id, "on" if on else "off"]
		# News of a hidden card is quiet; turned on again, it is still unread.
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		GameSettings.set_phone_card("log", false)
		hud.push_log("SYS: A chat.")
		if hud._comms_dot.visible:
			return "With the log off, a chat lights no dot."
		GameState.phone_unread_letter = true
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		if GameState.phone_unread_letter or not GameState.phone_unread_log or not hud._comms_entries[-1].unread:
			return "With the log off, opening Comms should read only the letter."
		hud.push_log("SYS: Another chat.")
		if not hud._comms_entries[-1].unread:
			return "A chat on a hidden card is unread even with Comms open."
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		GameSettings.set_phone_card("log", true)
		await _wait()
		if not hud._comms_dot.visible:
			return "With the log on again, the chat is unread."
		GameState.phone_unread_letter = true
		GameSettings.set_phone_card("messages", false)
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		if GameState.phone_unread_log or hud._comms_entries[-1].unread or not GameState.phone_unread_letter:
			return "With messages off, opening Comms should read only the log."
		hud.set_page(FieldPhoneHUD.Page.DRIVE, false)
		await _wait()
		if hud._comms_dot.visible:
			return "With messages off, a letter lights no dot."
		GameSettings.set_phone_card("messages", true)
		await _wait()
		return "" if hud._comms_dot.visible else "With messages on, the letter is unread.")


func test_turning_cards_back_on_reads_only_what_comms_shows() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		GameSettings.set_phone_card("log", false)
		GameSettings.set_phone_card("messages", false)
		hud._attention.stop()
		hud.push_log("SYS: A chat.")
		GameState.letters.append({"day": 1, "who": "Lin", "text": "Hello.", "owner": ""})
		GameState.letters_changed.emit()
		var hidden: bool = GameState.phone_unread_log and GameState.phone_unread_letter and not hud._comms_dot.visible
		GameSettings.set_phone_card("log", true)
		var read_log: bool = hud._comms_list.is_visible_in_tree() and not hud._comms_entries[-1].unread \
			and not GameState.phone_unread_log and GameState.phone_unread_letter and not hud._comms_dot.visible
		GameSettings.set_phone_card("messages", true)
		var read_letter: bool = hud._message.is_visible_in_tree() and not GameState.phone_unread_letter and not hud._comms_dot.visible
		GameState.letters.pop_back()
		return "" if hidden and read_log and read_letter else "Turning cards on in Comms left the wrong news unread.")


func test_the_spool_count_shows_as_before() -> String:
	return await _in_view(Vector2i(1920, 1080), func(hud: FieldPhoneHUD) -> String:
		hud.set_driving(true)
		hud.set_relay(true, false, "2", false)
		if not hud._spool_label.is_visible_in_tree():
			return "A driver sees the spools aboard, even with the slot full."
		GameSettings.set_phone_card("tractor", false)
		await _wait()
		if hud._spool_label.visible:
			return "With the tractor card off a spool nobody can use is put away."
		return "")


func test_times_and_unread_outlive_a_scene() -> String:
	return await _own(func() -> String:
		var gs: Node = (GameState.get_script() as GDScript).new()
		gs.phone_log.append("LIN: From an old save")
		gs.phone_count = 1
		gs.post_phone("LIN: Heard in this session")
		var problem: String = ""
		for scene: int in 2:
			var hud: FieldPhoneHUD = _hud()
			hud.replay_log(gs.phone_replay_lines(6), gs.phone_replay_times, gs.phone_replay_unread)
			var times: Array = hud._comms_entries.map(func(entry: Dictionary) -> bool: return str(entry.time) != "")
			if times != [false, true]:
				problem = "Scene %d: the old line has no time, the new one keeps its own: %s." % [scene, times]
			_free(hud)
		gs.free()
		return problem)


## A phone in a scene of its own, showing the farm's lines as the farm's scene does.
func _scene_phone() -> FieldPhoneHUD:
	var hud: FieldPhoneHUD = _hud()
	hud.replay_log(GameState.phone_replay_lines(6), GameState.phone_replay_times, GameState.phone_replay_unread)
	GameState.phone_mark_shown()
	_link = func(line: String) -> void:
		hud.push_log(line)
		GameState.phone_mark_shown()
	GameState.phone_message.connect(_link)
	return hud


func _leave_scene(hud: FieldPhoneHUD) -> void:
	GameState.phone_message.disconnect(_link)
	_free(hud)


## Runs `body` on the real farm and puts the farm, its clock and its phone back.
func _on_the_farm(body: Callable) -> String:
	return await _own(func() -> String:
		var held: Dictionary = SaveGame.snapshot().duplicate(true)
		var kept: Array = [SaveGame.farm_open, SaveGame.open_scene, GameClock.seconds_per_day, GameClock.paused]
		var problem: String = await body.call(held)
		var back: String = SaveGame.restore(held)
		SaveGame.farm_open = kept[0]
		SaveGame.open_scene = kept[1]
		GameClock.seconds_per_day = kept[2]
		GameClock.paused = kept[3]
		return problem if problem != "" else back)


## The dot goes with the lines the next scene still lists, and with nothing else.
func test_the_dot_outlives_a_scene_only_with_its_line() -> String:
	return await _on_the_farm(func(_held: Dictionary) -> String:
		var hud: FieldPhoneHUD = _scene_phone()
		hud.push_log("SYS: Saved.")
		var lit: bool = hud._comms_dot.visible
		_leave_scene(hud)
		if not lit:
			return "A new line lights the dot."
		hud = _scene_phone()
		lit = hud._comms_dot.visible
		if not lit:
			GameState.post_phone("SYS: The bench is free.")
			hud.push_log("SYS: Saved.")
		_leave_scene(hud)
		if lit:
			return "Saved. is gone with its scene, and so is its dot."
		for scene: int in 2:
			hud = _scene_phone()
			lit = hud._comms_dot.visible
			var unread: Array = hud._comms_entries.filter(func(entry: Dictionary) -> bool: return entry.unread).map(func(entry: Dictionary) -> String: return entry.raw)
			_leave_scene(hud)
			if not lit or unread != ["SYS: The bench is free."]:
				return "Scene %d: the kept line is still unread, dot %s, %s." % [scene, lit, unread]
		hud = _scene_phone()
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		await _wait()
		_leave_scene(hud)
		hud = _scene_phone()
		lit = hud._comms_dot.visible
		_leave_scene(hud)
		return "The line was read on COMMS: no dot." if lit else "")


## Another farm's lines carry the same numbers. A load and a join both start with none of this
## session's times or unread marks on them.
func test_another_farm_starts_with_no_times_and_nothing_unread() -> String:
	return await _on_the_farm(func(held: Dictionary) -> String:
		GameState.post_phone("SYS: The other farm's line")
		var number: int = GameState.phone_count
		var save: Dictionary = SaveGame.snapshot().duplicate(true)
		var bytes: PackedByteArray = FarmSync.capture(GameState)
		for way: String in ["load", "join"]:
			var problem: String = SaveGame.restore(held.duplicate(true))
			if problem != "":
				return problem
			var hud: FieldPhoneHUD = _scene_phone()
			GameState.post_phone("SYS: This farm's line")
			var lit: bool = hud._comms_dot.visible
			_leave_scene(hud)
			GameState.phone_replay_lines(6)
			if not lit or GameState.phone_count != number or GameState.phone_replay_times[-1] == "" or not GameState.phone_replay_unread[-1]:
				return "This test needs an unread line with a time and the other line's number."
			var guest: bool = FarmCommands.guest
			FarmCommands.guest = way == "join"
			problem = SaveGame.restore(save.duplicate(true)) if way == "load" else FarmSync.join(bytes)
			FarmCommands.guest = guest
			if problem != "":
				return "%s: %s" % [way, problem]
			hud = _scene_phone()
			lit = hud._comms_dot.visible
			var last: Dictionary = hud._comms_entries[-1] if not hud._comms_entries.is_empty() else {}
			_leave_scene(hud)
			if GameState.phone_count != number or last.get("raw", "") != "SYS: The other farm's line":
				return "After a %s the phone lists the other farm's line, not %s." % [way, last]
			if last.time != "" or last.unread or lit:
				return "After a %s the other farm's line has no time and is not unread: %s, dot %s." % [way, last, lit]
		return "")
