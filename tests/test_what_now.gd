extends RefCounted

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const HOST: String = "player_1"
const GUEST: String = "player_2"


func _of(kind: String, who: String = HOST) -> Dictionary:
	for row: Dictionary in WhatNow.ideas(GameState, who):
		if row.kind == kind:
			return row
	return {}


func test_actions() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		var result: String = _actions()
		SaveGame.restore(saved)
		return result)


func _actions() -> String:
	var guide: Guide = Guide.new()
	GameState.quest_state = {"first_water": guide._entry()}
	GameState.player_quest_state = {HOST: {"missing_blocks": guide._entry()}}
	GameState.job_board.clear()
	GameState.fishing_poles.clear()
	guide._stand(Vector2.ZERO)
	var before: Dictionary = SaveGame.snapshot().duplicate(true)
	var first: Array[Dictionary] = WhatNow.ideas(GameState, HOST)
	for i: int in 100:
		if first != WhatNow.ideas(GameState, HOST):
			return "Ideas changed without an action."
	if before != SaveGame.snapshot():
		return "Reading changed the save."
	GameState.get_sensor(GameState.SOIL_PROBE_ID).error += 1.0
	if first != WhatNow.ideas(GameState, HOST):
		return "A hidden fault changed the list."
	if first[0].place != "farm" or first.size() > 3:
		return "Expected the opening goal: %s" % [first]
	var cell := Vector3i.ZERO
	GameState.till(cell, HOST)
	if GameState.plant_crop(cell, "", 0, HOST) != "":
		return "Could not plant."
	GameState.update_quests([HOST], false)
	if _of("Goal").get("id") != "missing_blocks/find" or _of("Goal").place != "":
		return "A find should have words alone: %s" % [_of("Goal")]
	GameState.plantings[cell].days_grown = 100
	if _of("Farm").get("place") != "farm" or GameState.harvest_crop(cell, HOST).is_empty() or str(_of("Farm").get("id")).begins_with("crop/"):
		return "A ripe crop was missing or stayed after harvest."
	GameState.quest_state.clear()
	var pick: Dictionary = _of("Little")
	if not str(pick.get("place")).begins_with("forage/"):
		return "No free find: %s" % [pick]
	var find: Dictionary = ZoneDepth.find_in(Forage.current(GameState.world_seed), pick.id)
	guide._stand(find.at)
	var style: String = ForageBar.choose(GameState.world_seed, 1, pick.id, GameState.skill_level("scavenging", HOST))
	if style == "pick":
		if GameState.take_forage(pick.id, 1, HOST) not in ["", GameState.SHARP_EYES]:
			return "Could not pick up a plain find."
	else:
		var got: Dictionary = GameState.forage_start(pick.id, 1, MinigameSettings.Mode.OFF, false, HOST)
		if not got.ok or not GameState.forage_finish(got.ticket, MiningBar.OFF_SCORE, HOST).ok:
			return "Could not finish gathering."
	if _of("Little").get("id") == pick.id:
		return "A gathered find stayed."
	GameClock.elapsed_days += 1.0
	var talk: Dictionary = _of("Little")
	if not str(talk.get("id")).begins_with("talk/"):
		return "Tomorrow did not turn to a talk: %s" % [talk]
	QuestEngine.accept_offer(GameState, DataManager.get_record(&"quests", "daily_tibby_hello", "quests"), HOST)
	if _of("Today").get("id") != "daily_tibby_hello/talk" or not _of("Today", GUEST).is_empty():
		return "The ask belongs only to its player."
	if GameState.talk_to_npc(talk.place, HOST) != "" or _of("Little").get("id") == talk.id or _of("Little", GUEST).get("id") != talk.id:
		return "A hello should count once for just this player."
	GameState.talk_to_npc("bram", HOST)
	GameState.update_quests([HOST], false)
	if not QuestEngine.daily_done(GameState, HOST) or not _of("Today").is_empty():
		return "The daily ask stayed after both talks."
	for day: int in range(3, 12):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 11)
		if _of("Little").get("id") in ["fish", "mine", "fetch", "gnats"]:
			return "A locked activity slipped through."
	return ""


const Text: GDScript = preload("res://tests/test_text_size.gd")
const Phone: GDScript = preload("res://tests/test_phone_keys.gd")


func test_rows_and_watch() -> String:
	return await Guide.new()._apart(func() -> String:
		var keys: Phone = Phone.new()
		for factor: float in GameSettings.TEXT_SIZES:
			var issue: String = await Text.new()._at(factor, func() -> String:
				var hud: FieldPhoneHUD = keys._hud()
				var problem: String = await _phone(keys, hud)
				keys._free(hud)
				return problem)
			if issue != "":
				return "%s: %s" % [factor, issue]
		return "")


func _phone(keys: Phone, hud: FieldPhoneHUD) -> String:
	GameSettings.set_reduced_effects(true)
	hud.set_driving(false)
	hud._toggle()
	await keys._wait()
	var watch: Control = hud.strip
	var height: float = watch.size.y
	watch.suggest("")
	watch._flow()
	hud._refresh_strip()
	if watch.size.y != height or not watch.suggestion.is_visible_in_tree() or not watch.suggestion.text.begins_with("NEXT: "):
		return "NEXT changed the watch height or was missing."
	GameState.quest_state = {"first_water": Guide.new()._entry()}
	GameState.quests_changed.emit()
	hud.enter_keys()
	keys._action(hud, &"ui_right")
	await keys._wait(5)
	for i: int in hud._ideas.size():
		keys._action(hud, &"ui_down")
		var button: Button = hud._idea_buttons[i]
		var scroll: int = hud._page_scroll.scroll_vertical
		hud._refresh_ideas()
		await keys._wait()
		if not button.has_focus() or hud._page_scroll.scroll_vertical != scroll:
			return "Refresh lost focus or scroll."
		if not hud._row_in_view(button) or button.size.y < button.get_minimum_size().y or not button.text.contains(hud._ideas[i].why):
			return "A row was cut off: " + button.text
		keys._action(hud, &"ui_accept")
		if hud._choice.get("id") != hud._ideas[i].id:
			return "Could not choose a row."
		keys._action(hud, &"ui_accept")
		if not hud._choice.is_empty():
			return "Could not let go."
	GameState.quest_state.clear()
	return ""


func test_choice_yields_to_a_pin() -> String:
	return await Guide.new()._apart(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		GameState.quest_state = {"read_the_probe": Guide.new()._entry()}
		var keys: Phone = Phone.new()
		var hud: FieldPhoneHUD = keys._hud()
		var guide: QuestGuide = QuestGuide.make(hud, null)
		hud.add_child(guide)
		var problem: String = _directions(hud, guide)
		keys._free(hud)
		return problem)


func _directions(hud: FieldPhoneHUD, guide: QuestGuide) -> String:
	var at: int = hud._ideas.find_custom(func(row: Dictionary) -> bool: return row.kind == "Little")
	if at < 0:
		return "No little thing to follow."
	hud._choose(at)
	if guide._place != hud._ideas[at].place or not QuestGuide.showing(guide._place, Vector2(120, 120)).has("at"):
		return "A chosen site needs a real bearing."
	var chosen: String = hud._choice.id
	GameState.player_quest_state = {HOST: {"daily_tibby_hello": Guide.new()._entry()}}
	hud._refresh_ideas()
	if hud._choice.get("id") != chosen:
		return "A new daily ask displaced the chosen outing."
	GameState.player_quest_state.clear()
	hud._refresh_ideas()
	QuestPin.pin("read_the_probe")
	hud._choose(at)
	if guide._place != "soil_probe" or not hud._choice.is_empty():
		return "The choice beat a pin."
	QuestPin.unpin()
	hud._choose(0)
	GameClock.elapsed_days += 1.0
	hud._refresh_ideas()
	if not hud._choice.is_empty():
		return "The choice outlived its day."
	return ""


func test_first_days() -> String:
	return await Guide.new()._apart(func() -> String:
		var path: String = QuickStart.path
		var pending: bool = QuickStart.offer_next
		var blocked: bool = RoverController.input_blocked
		QuickStart.path = "user://test_what_now_seen.cfg"
		DirAccess.remove_absolute(QuickStart.path)
		RoverController.input_blocked = false
		var layer := CanvasLayer.new()
		Guide.new()._tree().root.add_child(layer)
		var problem: String = await Text.new()._at(1.25, _sheet.bind(layer))
		layer.free()
		RoverController.input_blocked = blocked
		DirAccess.remove_absolute(QuickStart.path)
		QuickStart.path = path
		QuickStart.offer_next = pending
		return problem)


func _sheet(layer: CanvasLayer) -> String:
	var world: Guide = Guide.new()
	world._stand(Vector2.ZERO)
	QuickStart.offer_next = false
	var old := ControlsGuideUI.new()
	layer.add_child(old)
	await world._frames()
	if layer.get_child_count() != 1 or QuickStart.seen():
		return "An old farm got the sheet."
	old.free()
	var other := Control.new()
	other.add_to_group(QuestsUI.MODAL_GROUP)
	layer.add_child(other)
	QuickStart.offer_next = true
	var guide := ControlsGuideUI.new()
	layer.add_child(guide)
	await world._frames()
	if QuickStart.seen():
		return "First days opened over a panel."
	CoopWalkers.out.erase(HOST)
	other.free()
	await world._frames()
	if QuickStart.seen():
		return "First days opened while driving."
	world._stand(Vector2.ZERO)
	await world._frames(6)
	var sheet := layer.get_child(-1) as QuickStart
	if not QuickStart.seen() or sheet == null or not sheet._close.has_focus():
		return "No first sheet on foot."
	if sheet._lines.size() != 6 or not sheet._lines[5].text.contains(Controls.prompt(&"phone_toggle")) or Text.new()._outside(sheet) != "":
		return "The sheet did not fit or use the phone binding."
	if not sheet._lines[2].text.contains(Controls.prompt(&"rover_dig")) or not sheet._lines[4].text.contains(EndDayPage.TITLE):
		return "The sheet lost the dig key or the bedtime menu entry."
	var book: RefCounted = preload("res://tests/test_handbook.gd").new()
	layer.get_viewport().push_input(book._key(KEY_ESCAPE))
	await world._frames()
	if RoverController.input_blocked or layer.get_child_count() != 1:
		return "Escape left the farm blocked."
	guide.free()
	QuickStart.offer_next = true
	guide = ControlsGuideUI.new()
	layer.add_child(guide)
	await world._frames()
	if layer.get_child_count() != 1:
		return "The sheet opened twice."
	for pad: bool in [true, false]:
		guide.open()
		(guide._buttons.get_child(1) as Button).pressed.emit()
		await world._frames(4)
		sheet = layer.get_child(-1) as QuickStart
		if sheet == null or guide.visible:
			return "No sheet from the controls."
		if pad:
			layer.get_viewport().push_input(book._pad(JOY_BUTTON_B))
		else:
			for pressed: bool in [true, false]:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = pressed
				click.position = sheet._close.get_global_rect().get_center()
				layer.get_viewport().push_input(click, true)
		await world._frames()
		if not guide.visible or not guide._close_button.has_focus() or not RoverController.input_blocked:
			return "Closing lost the controls."
		guide.close()
	return "Controls left the rover blocked." if RoverController.input_blocked else ""
