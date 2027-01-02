extends RefCounted
## Slice 1070: on a new farm's first days the player always knows a next thing to do, and the
## pages the farm opens with cost no time.

const Chooser: GDScript = preload("res://tests/helpers/chooser.gd")
const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const Now: GDScript = preload("res://tests/test_what_now.gd")
const Phone: GDScript = preload("res://tests/test_phone_keys.gd")
const Pick: GDScript = preload("res://tests/test_picker.gd")
const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Dome := preload("res://scenes/dome_interior.tscn")
const HOST: String = "player_1"


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _root().get_tree().process_frame


func test_the_clock_waits_while_a_new_farm_dresses_its_player() -> String:
	var pick: RefCounted = Pick.new()
	var snap: Dictionary = pick._snapshot()
	var was: bool = GameClock.paused
	GameClock.paused = false
	PickerUI.offer_next = true
	var picker: PickerUI = pick._picker()
	await _frames()
	var held: bool = Chooser.page() != null and GameClock.paused
	Chooser.take()
	var went_on: bool = not GameClock.paused
	picker.open()
	var later: bool = not GameClock.paused
	picker.close()
	pick._free(picker)
	PickerUI.offer_next = true
	picker = pick._picker()
	await _frames()
	Chooser.page().free()
	pick._free(picker)
	var freed: bool = not GameClock.paused
	GameClock.paused = was
	pick._restore(snap)
	if not held:
		return "The clock ran while the player chose who they are."
	if not went_on or not freed:
		return "The clock did not go on after the choice."
	return "" if later else "Changing clothes later should not stop the clock."


func test_holding_the_clock_leaves_other_stops_and_guests_alone() -> String:
	var was: bool = GameClock.paused
	var guest: bool = FarmCommands.guest
	var page := Control.new()
	_root().add_child(page)
	GameClock.paused = true
	GameClock.hold_for(page)
	page.hide()
	var kept: bool = GameClock.paused
	page.show()
	GameClock.paused = false
	FarmCommands.guest = true
	GameClock.hold_for(page)
	var free_guest: bool = not GameClock.paused
	FarmCommands.guest = guest
	GameClock.hold_for(page)
	page.hide()
	GameClock.paused = true
	page.free()
	var once: bool = GameClock.paused
	GameClock.paused = was
	if not kept:
		return "A clock somebody else stopped was started."
	if not free_guest:
		return "A guest stopped the host's clock."
	return "" if once else "A page let the clock go twice."


func test_the_clock_waits_for_the_first_days_sheet() -> String:
	return await Guide.new()._apart(func() -> String:
		var path: String = QuickStart.path
		var was: bool = GameClock.paused
		var blocked: bool = RoverController.input_blocked
		QuickStart.path = "user://test_first_days_guidance.cfg"
		GameClock.paused = false
		var layer := CanvasLayer.new()
		_root().add_child(layer)
		var guide := ControlsGuideUI.new()
		layer.add_child(guide)
		await _frames()
		var sheet: QuickStart = QuickStart.open_from(guide, true)
		var held: bool = GameClock.paused
		sheet._dismiss()
		await _frames()
		var went_on: bool = not GameClock.paused
		sheet = QuickStart.open_from(guide)
		var asked: bool = not GameClock.paused
		layer.free()
		DirAccess.remove_absolute(QuickStart.path)
		QuickStart.path = path
		GameClock.paused = was
		RoverController.input_blocked = blocked
		if not held or not went_on:
			return "The first sheet should stop the clock until it closes."
		return "" if asked else "The sheet opened from the controls page should not stop the clock.")


func test_no_dust_storm_before_day_four() -> String:
	var later: int = 0
	for farm_seed: int in 400:
		for day: int in range(1, 4):
			if Weather.storm_on(farm_seed, day):
				return "Farm %d has a dust storm on day %d." % [farm_seed, day]
		for day: int in range(4, 8):
			later += int(Weather.storm_on(farm_seed, day))
	return "" if later > 0 else "Storms should come from day 4 on."


func test_the_menu_opens_what_now_on_an_idea() -> String:
	return await Now.new()._farm_phone(func(keys: Phone, hud: FieldPhoneHUD) -> String:
		GameSettings.set_reduced_effects(true)
		var menu := ActionsMenuUI.new([&"install_spool"] as Array[StringName])
		hud.get_parent().add_child(menu)
		var problem: String = ""
		for away: bool in [false, true]:
			if GameSettings.put_away() != away:
				GameSettings.toggle_phone()
			await keys._wait()
			menu.open()
			await keys._wait()
			menu._pick(ActionsMenuUI.WHAT_NOW)
			await keys._wait()
			var on: Control = keys._focus(hud)
			if hud.current_page() != FieldPhoneHUD.Page.TASKS or not on in hud._idea_buttons or (on as Button).disabled:
				problem = "WHAT NOW? should land on the first idea, not %s." % on
			keys._key(hud, KEY_ESCAPE)
			await keys._wait()
			hud.set_page(FieldPhoneHUD.Page.DRIVE)
		var row: bool = menu.rows().any(func(entry: Dictionary) -> bool: return entry.get("action") == ActionsMenuUI.WHAT_NOW)
		menu.free()
		return problem if problem != "" or row else "The menu lost its WHAT NOW? row.")


func test_the_phone_always_names_a_next_thing_on_the_first_days() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		var guide: QuestGuide = QuestGuide.make(hud, null)
		hud.add_child(guide)
		hud._process(2.0)
		if hud.current_page() != FieldPhoneHUD.Page.DRIVE or hud._ideas.is_empty() or hud._ideas[0].kind == "Rest":
			return "The first morning has no idea to lead with: %s" % [hud._ideas]
		var first: Dictionary = hud._ideas[0]
		var line: String = hud._pinned_label.text.replace("\u00a0", " ")
		if not hud._pinned_label.visible or not line.begins_with("NEXT: ") or not first.text in line or not first.why in line:
			return "The phone does not name the next thing: '%s' for %s" % [line, first]
		if guide._place != first.place or not hud._choice.is_empty():
			return "The arrow should go to '%s' without choosing it, not '%s'." % [first.place, guide._place]
		# An opening quest still leads.
		GameState.quest_state = {"read_the_probe": Guide.new()._entry()}
		GameState.quests_changed.emit()
		hud._process(2.0)
		if QuestGuide.active_target(GameState, HOST, {}, hud.early_idea()).source != "opening":
			return "An opening quest should lead before an idea."
		GameState.quest_state = {}
		GameSettings.set_show_the_way(false)
		if not hud.early_idea().is_empty():
			return "With Show the way off no idea should lead."
		GameSettings.set_show_the_way(true)
		hud._process(2.0)
		if guide._place != hud.early_idea().place:
			return "The arrow should come back with Show the way."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(41, 11)
		hud._process(2.0)
		return "" if hud.early_idea().is_empty() and guide._place == "" else "From day 41 the player chooses, and the old arrow goes.")


func test_crops_waiting_for_lin_are_an_idea_with_a_place() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		_settle_tools()
		GameState.harvest_bin = [{"crop_id": "biscuit_reed", "in_spec": true, "out_of_band_days": 0}]
		for row: Dictionary in WhatNow.ideas(GameState, HOST):
			if row.id == "sell":
				return "" if "Bram's bay" in row.why and not QuestGuide.where_is(row.place).is_empty() else "Selling has no place: %s" % row
		return "Nothing says where a harvest is sold: %s" % [WhatNow.ideas(GameState, HOST)])


func test_selling_waits_for_the_chores_that_cannot() -> String:
	var now: Now = Now.new()
	return await now._farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		GameState.harvest_bin = [{"crop_id": "biscuit_reed", "in_spec": true, "out_of_band_days": 0}]
		GameState.fuel_in_hand[HOST] = RoverFuel.CAN_L
		now._tank(1.0, 1.0)
		if now._of("Farm").get("id") != "fuel":
			return "A full bin hid the low tank: %s" % [now._of("Farm")]
		now._tank(3.0, 3.0)
		if not str(now._of("Farm").get("id")).begins_with("cal/"):
			return "A full bin hid the overdue tool: %s" % [now._of("Farm")]
		_settle_tools()
		return "" if now._of("Farm").get("id") == "sell" else "With the chores done, nothing says to sell: %s" % [now._of("Farm")])


func test_a_chosen_sale_ends_when_the_bin_is_empty_and_names_what_is_in_it() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		_settle_tools()
		GameState.harvest_bin = [{"gift_id": "egg", "group_id": "hens", "gift_price": 12}]
		var row: Dictionary = WhatNow._farm(GameState, HOST, ["sell"] as Array[String])
		if row.get("id") != "sell" or "crops" in row.text or not "gifts" in row.text:
			return "A bin of gifts is called crops: %s" % [row]
		if WhatNow._done(GameState, HOST, row):
			return "The sale is done with the bin still full."
		GameState.harvest_bin = []
		return "" if WhatNow._done(GameState, HOST, row) else "The sale stays listed after a friend sold the bin.")


func _settle_tools() -> void:
	for id: String in GameState.unit_ids():
		GameState.get_sensor(id).cal_due_day = GameClock.get_day_index() + 30


func test_an_overdue_tool_says_where_it_is_checked() -> String:
	return await Now.new()._farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		for row: Dictionary in WhatNow.ideas(GameState, HOST):
			if row.id.begins_with("cal/"):
				return "" if "dome bench" in row.why and "readings" in row.why else "The idea does not say where or why: %s" % row
		return "A new farm's hygrometer is overdue, and no idea says so.")


func test_the_dome_names_the_bench_until_the_first_calibration() -> String:
	return await State.new()._with_state(func() -> String:
		GameState.cal_log.clear()
		var room: Node = Dome.instantiate()
		_root().add_child(room)
		await _frames()
		room.walk.hint_left = 0.0
		var before: String = room._plain_hint()
		GameState.cal_log.append({"instrument_id": "rover_steering_encoder", "traceable": false, "performed_by": "You"})
		var zeroed: String = room._plain_hint()
		GameState.cal_log.append({"instrument_id": "terrarium_hygrometer", "traceable": true, "performed_by": "You"})
		var after: String = room._plain_hint()
		var bench: Vector3 = room._bench.global_position
		var door: Vector3 = room._airlock.global_position
		GameState.cal_log.clear()
		room.free()
		if not "calibration bench" in before or not Controls.prompt(&"swap_scene") in before:
			return "The dome does not say where to start: " + before
		if bench.x <= door.x:
			return "The bench is not right of the door any more: %s %s" % [bench, door]
		if zeroed != before:
			return "The phone's steering zero took the line away: " + zeroed
		return "" if not "calibration bench" in after else "The line should go after the first calibration.")


func test_the_audit_quest_names_the_day_of_the_first_audit() -> String:
	var quest: Dictionary = DataManager.get_record(&"quests", "warmly_dispatch", "quests")
	var words: String = quest.steps[0].text
	return "" if words.contains("on day %d." % GameState.next_audit_day(1)) else "The step should say when the audit comes: " + words
