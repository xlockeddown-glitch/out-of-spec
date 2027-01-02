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
		GameState.gem_state.erase(ShownFirst.KEY)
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
	if _of("Farm").get("place") != "farm" or GameState.harvest_crop(cell, HOST).is_empty() or _of("Farm").get("id") == "crop":
		return "A ripe crop was missing or stayed after harvest."
	GameState.quest_state.clear()
	var pick: Dictionary = _of("Little")
	var find: Dictionary = ZoneDepth.find_in(Forage.current(GameState.world_seed), str(pick.get("id")))
	if find.is_empty() or pick.place != "" or not pick.why.contains(WhatNow._side(find)):
		return "A lost thing has words for its side of the farm and no arrow: %s" % [pick]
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
		var button: Button = hud._idea_buttons[i]
		if button.disabled:
			if button.focus_mode != Control.FOCUS_NONE:
				return "A row that does nothing takes the focus."
			continue
		keys._action(hud, &"ui_down")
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
	var opening: String = hud._pinned_label.text
	var at: int = hud._ideas.find_custom(func(row: Dictionary) -> bool: return row.kind == "Little")
	if at < 0:
		return "No little thing to follow."
	hud._choose(at)
	if guide._place != "" or not hud._ideas[at].why.contains("Try the "):
		return "An arrow gave a lost thing away."
	var goal: String = "NEXT: " + str(hud._choice.text)
	if hud._pinned_label.text != PlayerText.glue(goal):
		return "Choosing an idea must change the open phone at once."
	hud._toggle()
	var watch: String = hud.strip.priority.text + hud.strip.suggestion.text
	hud._toggle()
	if watch != goal or not hud._pinned_label.visible or hud._pinned_label.text != PlayerText.glue(goal) or hud._tasks_pinned_label.text != hud._pinned_label.text:
		return "The phone and watch must show the chosen idea: %s, %s" % [hud._pinned_label.text, watch]
	hud._choose(at)
	if hud._pinned_label.text != opening or guide._place != "soil_probe":
		return "Letting go must restore the opening quest on the phone and arrow."
	GameClock.elapsed_days += 1.0
	hud._refresh_ideas()
	at = hud._ideas.find_custom(func(row: Dictionary) -> bool: return row.kind == "Little" and row.place != "")
	if at < 0:
		return "No known place to follow."
	hud._choose(at)
	if hud._pinned_label.text != PlayerText.glue("NEXT: " + str(hud._ideas[at].text)):
		return "The phone should name the idea with a bearing."
	if guide._place != hud._ideas[at].place or not QuestGuide.showing(guide._place, Vector2(120, 120)).has("at"):
		return "A known place needs a real bearing."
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
	GameClock.elapsed_days += 40.0  # Through day 40 the top idea would take the line.
	hud._refresh_ideas()
	if not hud._choice.is_empty() or hud._pinned_label.visible:
		return "The choice or its phone line outlived its day."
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
	GameState.tractor_job = GameState.TRACTOR_JOB_WALK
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
	sheet._show_all()
	await world._frames(2)
	var menu: String = ActionsMenuUI.CHORD_TEXT if Controls.shown_pad() else Controls.prompt(&"open_actions")
	if sheet._lines.size() != 7 or sheet._lines[6].text != "Not sure what to do next? Open the menu with %s and choose WHAT NOW?" % menu \
			or Text.new()._outside(sheet) != "":
		return "The sheet did not fit or name the actions menu."
	if not sheet._lines[2].text.contains(Controls.prompt(&"rover_dig")) or not sheet._lines[5].text.contains(EndDayPage.TITLE):
		return "The sheet lost the dig key or the bedtime menu entry."
	var field: String = sheet._lines[2].text
	if not field.begins_with("Fit the drive coupling first. Dig") or field.find("plant and") < field.find("dig") \
			or not field.contains(Controls.prompt(&"rover_till")):
		return "Explain the repair and the seat before the field keys: " + field
	if field.contains("cistern") or not sheet._lines[3].text.contains("pay for each seed when you plant it") or not sheet._lines[3].text.contains("cistern"):
		return "Seeds and water need their own line, with when seeds are paid for: " + sheet._lines[3].text
	# The host still needs the coupling, so this is the longest version of the digger row.
	var room := Vector2(GameSettings.drawn_size()) / 1.25
	var paper := sheet._close.get_parent().get_parent() as PanelContainer
	var line: Label = sheet._lines[2]
	var device := Controls.last_device
	var connected := Controls.pad_present_override
	var fit := ""
	Controls.pad_present_override = true
	for pad: bool in [false, true]:
		Controls.last_device = Controls.Device.PAD if pad else Controls.Device.KEY
		await world._frames(4)
		if sheet._pad != pad or not line.text.contains(Controls.prompt(&"rover_dig")):
			fit = "The dig key did not follow the input device."
		elif paper.size.x > room.x or paper.size.y > room.y:
			fit = "First days needs %s in %s." % [paper.size, room]
		elif not paper.get_global_rect().encloses(line.get_global_rect()) or line.size.y < line.get_minimum_size().y \
				or line.get_line_count() == 0 or line.get_visible_line_count() < line.get_line_count():
			fit = "Digger text shows %d of %d lines in %s." % [line.get_visible_line_count(), line.get_line_count(), line.size]
	Controls.pad_present_override = connected
	Controls.last_device = device
	if fit != "":
		return fit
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
		GameState.local_player_id = GUEST if pad else HOST
		GameState.tractor_job = GameState.TRACTOR_JOB_WALK if pad else GameState.TRACTOR_JOB_DONE
		guide.open()
		(guide._buttons.get_child(1) as Button).pressed.emit()
		await world._frames(4)
		sheet = layer.get_child(-1) as QuickStart
		if sheet == null or guide.visible:
			return "No sheet from the controls."
		if not sheet._lines[2].text.begins_with("Dig ["):
			return "A guest or a driver was sent for a coupling."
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


## A new farm on day 1 at 11:00, the host on foot, and a phone.
func _farm_phone(body: Callable, factor: float = 1.0) -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot().duplicate(true)
		GameState.new_farm()
		GameState.gem_state.erase(ShownFirst.KEY)
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		GameState.quest_state = {}
		GameState.player_quest_state = {HOST: {}}
		GameState.job_board.clear()
		GameState.fishing_poles.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 11)
		Guide.new()._stand(Vector2.ZERO)
		var keys: Phone = Phone.new()
		var hud: FieldPhoneHUD = keys._hud()
		hud.set_driving(false)
		var out: Variant = await body.call(keys, hud)
		if is_instance_valid(hud):
			keys._free(hud)
		SaveGame.restore(saved)
		return out if out is String else "The test stopped early.")


func test_first_days_menu_route_focuses_tasks_from_either_phone_state() -> String:
	return await _farm_phone(func(keys: Phone, hud: FieldPhoneHUD) -> String:
		GameSettings.set_reduced_effects(true)
		var menu := ActionsMenuUI.new([&"install_spool"] as Array[StringName])
		hud.get_parent().add_child(menu)
		var problem: String = ""
		var local: String = GameState.local_player_id
		for away: bool in [false, true]:
			GameState.local_player_id = GUEST if away else HOST
			if GameSettings.put_away() != away:
				GameSettings.toggle_phone()
			await keys._wait()
			menu.open()
			await keys._wait()
			menu._pick(ActionsMenuUI.PHONE_PAGES)
			await keys._wait()
			if keys._focus(hud) != hud._page_buttons[0]:
				problem = "Turn pages should focus DRIVE."
			keys._key(hud, KEY_RIGHT)
			await keys._wait()
			if hud.current_page() != FieldPhoneHUD.Page.TASKS or keys._focus(hud) != hud._page_buttons[1]:
				problem = "Right should focus TASKS."
			keys._key(hud, KEY_LEFT)
			await keys._wait()
			keys._key(hud, KEY_ESCAPE)
			await keys._wait()
		GameState.local_player_id = local
		menu.free()
		return problem)


func _tick(hud: FieldPhoneHUD) -> void:
	hud._process(2.0)


## Presses the row itself. False when it isn't there.
func _take(hud: FieldPhoneHUD, id: String) -> bool:
	hud._refresh_ideas()
	for i: int in hud._ideas.size():
		if hud._ideas[i].id == id:
			hud._idea_buttons[i].pressed.emit()
			return hud._choice.get("id") == id
	return false


func _shown(hud: FieldPhoneHUD) -> Array:
	return hud._ideas.map(func(row: Dictionary) -> String: return row.id)


func _ripe() -> void:
	GameState.till(Vector3i.ZERO, HOST)
	GameState.plant_crop(Vector3i.ZERO, "", 0, HOST)
	GameState.plantings[Vector3i.ZERO].days_grown = 100


func _ask_for(id: String) -> void:
	QuestEngine.accept_offer(GameState, DataManager.get_record(&"quests", id, "quests"), HOST)


## Each choice outlasts what would push it off the list, and goes once it is done.
func test_every_kind_of_choice_stays_until_done() -> String:
	return await _farm_phone(_every_kind)


func _every_kind(_keys: Phone, hud: FieldPhoneHUD) -> String:
	hud._toggle()
	var entry: Dictionary = Guide.new()._entry()
	var group: String = GameState.animal_group_ids()[0]
	var little: Array[String] = []
	# A lab that can take jobs.
	GameState.lab_gates_kept = GameState.all_lab_gate_ids()
	GameState.credibility = 60
	GameState.lab_size = GameState.lab_sizes().size() - 1
	for discipline: Variant in GameState.job_disciplines():
		GameState.lab_areas[str(discipline)] = GameState.lab_area_spaces_needed("large")
	var jobs: Array[Dictionary] = GameState._job_templates().filter(func(row: Dictionary) -> bool: return GameState.job_accept_problem(row) == "")
	if jobs.is_empty():
		return "No job to test with."
	var job: Dictionary = jobs[0].duplicate(true)
	GameState.job_board.append(job.duplicate(true))
	if GameState.accept_job(0) != "":
		return "Could not take the job."
	var bench: Dictionary = GameState.active_jobs[-1]
	GameState.active_jobs.clear()
	GameState.job_board.clear()
	var cases: Array[Array] = [
		["feed/" + group, func() -> void: GameState.feed_bin = {"radish": 9}, _ripe,
			func() -> void: GameState.animal_groups[group] = GameState.animal_state(group).merged({"fed_today": true}, true)],
		["missing_blocks/find", func() -> void: GameState.player_quest_state[HOST]["missing_blocks"] = entry.duplicate(true),
			func() -> void: GameState.quest_state["first_water"] = entry.duplicate(true),
			func() -> void: GameState.player_quest_state[HOST].erase("missing_blocks")],
		["daily_tibby_hello/talk", _ask_for.bind("daily_tibby_hello"), _ask_for.bind("daily_roz_holes"),
			func() -> void: GameState.talk_to_npc("kestrel", HOST); GameState.talk_to_npc("bram", HOST); GameState.talk_to_npc("lin", HOST); GameState.update_quests([HOST], false)],
		["job/" + job.id, func() -> void: GameState.job_board.append(job), _ask_for.bind("daily_roz_holes"),
			func() -> void: GameState.job_board.clear()],
		["bench/" + bench.job_id, func() -> void: GameState.active_jobs.append(bench), _ask_for.bind("daily_roz_holes"),
			func() -> void: GameState.active_jobs.clear()],
	]
	for case: Array in cases:
		GameState.quest_state = {}
		GameState.player_quest_state = {HOST: {}}
		GameState.plantings.clear()
		GameState.feed_bin = {}
		case[1].call()
		if not _take(hud, case[0]):
			return "%s was not there to choose: %s, %s" % [case[0], _shown(hud), GameState.job_accept_problem(job)]
		hud._toggle()
		_tick(hud)
		var watch: String = hud.strip.priority.text + hud.strip.suggestion.text
		hud._toggle()
		if not watch.contains("NEXT: " + hud._choice.text):
			return "The watch does not name the choice '%s': '%s'." % [hud._choice.text, watch]
		case[2].call()
		_tick(hud)
		if hud._choice.get("id") != case[0] or case[0] not in _shown(hud):
			return "%s was dropped for something newer: %s" % [case[0], _shown(hud)]
		case[3].call()
		_tick(hud)
		if not hud._choice.is_empty() or not GameState._idea_choice.is_empty():
			return "%s stayed after it was done." % case[0]
	# A little thing keeps its place under a full list.
	GameState.quest_state = {}
	GameState.player_quest_state = {HOST: {}}
	_tick(hud)
	little.assign(hud._ideas.filter(func(row: Dictionary) -> bool: return row.kind == "Little").map(func(row: Dictionary) -> String: return row.id))
	if little.is_empty() or not _take(hud, little[0]):
		return "No little thing: %s" % [_shown(hud)]
	GameState.quest_state["first_water"] = entry.duplicate(true)
	_ask_for("daily_roz_holes")
	_ripe()
	_tick(hud)
	if hud._choice.get("id") != little[0] or little[0] not in _shown(hud) or hud._ideas.size() != 3:
		return "A full list dropped the little thing: %s" % [_shown(hud)]
	return ""


func test_a_choice_goes_to_the_next_scene_but_not_to_a_loaded_farm() -> String:
	return await _farm_phone(func(keys: Phone, hud: FieldPhoneHUD) -> String:
		var group: String = GameState.animal_group_ids()[0]
		GameState.feed_bin = {"radish": 9}
		if not _take(hud, "feed/" + group):
			return "No feeding to choose: %s" % [_shown(hud)]
		keys._free(hud)
		for place: String in [ZonePresence.DOME, GameState.TUNNELS_ZONE, ZonePresence.FARM]:
			GameState.player_places[HOST] = [place, 0]
			var next: FieldPhoneHUD = keys._hud()
			next._refresh_ideas()
			_tick(next)
			var kept: bool = next._choice.get("id") == "feed/" + group
			keys._free(next)
			if not kept:
				return "The choice was lost on the way to %s." % place
		var data: Dictionary = GameState.farm_to_dict().duplicate(true)
		if data.has("_idea_choice") or data.has("_tank_refused"):
			return "The choice is in the save."
		GameState._tank_refused = 5
		var problem: String = GameState.farm_from_dict(data)
		var fresh: FieldPhoneHUD = keys._hud()
		fresh._refresh_ideas()
		var empty: bool = fresh._choice.is_empty() and GameState._idea_choice.is_empty() and GameState._tank_refused == 0
		keys._free(fresh)
		if problem != "" or not empty:
			return "A loaded farm kept the old choice. " + problem
		return "")


## An ask done under the ground is listed there too, and not in another place away from home.
func test_asks_are_listed_where_they_are_done() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		_ask_for("daily_orin_vents")
		for place: String in [GameState.TUNNELS_ZONE, ZonePresence.DOME]:
			GameState.player_places[HOST] = [place, 0]
			var quest: Dictionary = DataManager.get_record(&"quests", "daily_orin_vents", "quests")
			if not QuestEngine.offer_holds(GameState, quest.offer, [HOST], HOST):
				return "The vents can't be tried: the offer does not hold."
			if (_of("Today").get("id") == "daily_orin_vents/samples") != (place == GameState.TUNNELS_ZONE):
				return "In %s: %s" % [place, _of("Today")]
		return "")


## Sets the true litres, and the gauge's error so that it reads `shown`.
func _tank(liters: float, shown: float) -> void:
	GameState.rover_fuel[GameState.ROVER] = liters
	GameState.get_sensor(GameState.FUEL_GAUGE_ID).error = shown - liters


func _is_fuel() -> bool:
	return _of("Farm").get("id") == "fuel"


func test_the_fuel_row_goes_by_the_gauge() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		GameState.fuel_in_hand[HOST] = RoverFuel.CAN_L
		_tank(1.0, 1.0)
		if not _is_fuel():
			return "A low tank has no row: %s" % [_of("Farm")]
		_tank(1.0, 2.5)
		if _is_fuel():
			return "The row knows the true litres behind a high reading."
		_tank(3.0, 1.5)
		if not _is_fuel():
			return "A low reading has no row: %s" % [_of("Farm")]
		_tank(1.0, 1.0)
		if GameState.set_tag_out(GameState.FUEL_GAUGE_ID, true) != "":
			return "Could not tag the gauge."
		if _is_fuel():
			return "The row reads a gauge that is tagged out."
		return "")


func test_the_tractor_lock_hides_its_rows() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		GameState.mine_gate_open = true
		GameState.fuel_in_hand[HOST] = RoverFuel.CAN_L
		_tank(1.0, 1.0)
		var ids: Callable = func() -> Array:
			var out: Array = []
			for id: String in ["crop", "fuel", "mine"]:
				if WhatNow._has(WhatNow.shortlist(GameState, HOST, [id], id), id):
					out.append(id)
			return out
		_ripe()
		if ids.call() != ["crop", "fuel", "mine"]:
			return "Not all the tractor rows are there: %s" % [ids.call()]
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		for counter: String in ["blocks_found", "dig"]:
			if not WhatNow._ready_now(GameState, HOST, {}, {"counter": counter}, 1):
				return "The shovel is ready while the tractor is locked."
		if ids.call() != []:
			return "Rows for a locked tractor: %s" % [ids.call()]
		return "")


## Away from home a choice waits, even while it is blocked, and goes as soon as it is done.
func test_a_choice_done_while_away_is_cleared() -> String:
	return await _farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		hud._toggle()
		var group: String = GameState.animal_group_ids()[0]
		var fed: Callable = func(on: bool) -> void:
			GameState.animal_groups[group] = GameState.animal_state(group).merged({"fed_today": on}, true)
		var none: Callable = func() -> void: pass
		var cases: Array[Array] = [
			["missing_blocks/find", func() -> void: GameState.player_quest_state[HOST]["missing_blocks"] = Guide.new()._entry(), none,
				func() -> void:
					for x: int in 3:
						GameState.found_blocks[Vector2i(x, 0)] = true
					GameState.update_quests([HOST], false)],
			["fuel", func() -> void: GameState.fuel_in_hand[HOST] = RoverFuel.CAN_L; _tank(1.0, 1.0),
				func() -> void: GameState.set_tag_out(GameState.FUEL_GAUGE_ID, true),
				func() -> void: GameState.set_tag_out(GameState.FUEL_GAUGE_ID, false); _tank(11.0, 11.0)],
			["feed/" + group, func() -> void: GameState.feed_bin = {"radish": 9}; fed.call(false),
				func() -> void: GameState.feed_bin = {}, fed.bind(true)],
			["crop", _ripe, func() -> void: GameState.tractor_job = GameState.TRACTOR_JOB_RUN,
				func() -> void: GameState.plantings.clear()],
			["mine", func() -> void: GameState.tractor_job = GameState.TRACTOR_JOB_DONE; GameState.mine_gate_open = true,
				func() -> void: GameState.mine_gate_open = false,
				func() -> void:
					var mine: WalkAreaState = GameState.walk_area_state(MineCrawl.ID)
					mine.node_taken_days["stone_seam"] = floori(GameClock.elapsed_days)
					GameState.save_walk_area(MineCrawl.ID, mine)],
		]
		# What is lying about today, whichever kind it is.
		var lost: String = str(_of("Little").get("id"))
		cases.append([lost, none, none,
			func() -> void: GameState.forage_taken = {"day": GameClock.get_day_index(), "ids": [lost]}])
		for case: Array in cases:
			GameState.player_places[HOST] = [ZonePresence.FARM, 0]
			GameState.player_quest_state = {HOST: {}}
			case[1].call()
			# As if it had come up on this day's list.
			hud._choice = {"id": case[0], "kind": "Little"} if case[0] == "mine" else {}
			hud._refresh_ideas()
			if hud._choice.get("id") != case[0] and not _take(hud, case[0]):
				return "%s was not there to choose: %s" % [case[0], _shown(hud)]
			GameState.player_places[HOST] = [GameState.TUNNELS_ZONE, 0]
			case[2].call()
			_tick(hud)
			var row: Array[Dictionary] = hud._ideas.filter(func(idea: Dictionary) -> bool: return idea.id == case[0])
			# The newest open quest is the goal down there too (slice 1142).
			var why: String = "The Missing Blocks" if case[0] == "missing_blocks/find" else "Choose again to let go."
			if hud._choice.get("id") != case[0] or row.size() != 1 or row[0].why != why:
				return "%s does not wait in the tunnels: %s" % [case[0], hud._ideas]
			case[3].call()
			_tick(hud)
			if not hud._choice.is_empty() or case[0] in _shown(hud):
				return "%s stayed after it was done: %s" % [case[0], hud._ideas]
		return "")


func test_the_errand_leads_the_arrow_and_the_watch() -> String:
	return await Guide.new()._on_farm(func(farm: Node, guide: QuestGuide) -> String:
		var hud: FieldPhoneHUD = farm.find_children("*", "FieldPhoneHUD", true, false)[0]
		GameState.feed_bin = {"radish": 9}
		# A storm warning outranks the errand on the watch, so take a calm day.
		while Weather.storm_on(GameState.world_seed, GameClock.get_day_index()):
			GameClock.elapsed_days += 1.0
		hud.set_storm_badge(StormForecast.badge_now())
		hud._ideas.assign([{"id": "talk/bram", "text": "Talk to Bram", "why": "You haven't talked today.", "place": "bram", "kind": "Little"}])
		hud._idea_buttons[0].pressed.emit()
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		if not hud.put_away:
			hud._toggle()
		guide._refresh_place()
		hud._refresh_strip()
		var arrow: String = str(QuestGuide.showing(guide._place, Vector2(0, 40)).get("text", ""))
		var watch: String = hud.strip.priority.text + hud.strip.suggestion.text
		if not arrow.begins_with(PlaceBearing.ERRAND_LABEL) or not watch.contains(PlaceBearing.ERRAND_LABEL) or watch.contains("Bram"):
			return "Two targets on the errand: arrow '%s', watch '%s'." % [arrow, watch]
		for job: int in range(GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_DONE):
			GameState.tractor_job = job
			arrow = str(QuestGuide.showing(guide._place, Vector2(0, 40)).get("text", ""))
			if arrow != "" and not arrow.begins_with(QuestGuide.errand_words()):
				return "Step %d: arrow '%s', watch '%s'." % [job, arrow, QuestGuide.errand_words()]
		return "")


func test_a_row_that_does_nothing_never_has_the_focus() -> String:
	return await _farm_phone(func(keys: Phone, hud: FieldPhoneHUD) -> String:
		GameState.quest_state = {"read_the_probe": Guide.new()._entry()}
		hud._toggle()
		await keys._wait()
		hud.enter_keys()
		keys._action(hud, &"ui_right")
		await keys._wait(5)
		keys._action(hud, &"ui_down")
		await keys._wait()
		if keys._focus(hud) != hud._idea_buttons[0]:
			return "The first row is not the first stop."
		QuestPin.pin("read_the_probe")
		_tick(hud)
		await keys._wait()
		for step: int in 12:
			var held: Control = keys._focus(hud)
			if held == null or held in hud._idea_buttons or not held.is_visible_in_tree():
				return "After %d steps the focus is on a dead row: %s" % [step, held]
			keys._action(hud, &"ui_down" if step < 6 else &"ui_up")
			await keys._wait()
		return "")


const Water: GDScript = preload("res://tests/test_water_plant_ui.gd")


func _running_plant(water: Water, tank: float) -> void:
	water._ready_pump()
	GameState.river_secret["plant"] = {"clog": 0.04, "stuck": false, "urv": 60.0, "gain": 0.0, "tank": tank, "dir": 1}
	var plant: Dictionary = GameState.river_state.plant
	plant.filter.ok = true
	plant.panel.ok = true
	plant.level.ok = true
	plant.balance = {"in": 100.0, "clean": 70.0, "waste": 30.0, "gap": 0.0, "ok": true}


func _is_water() -> bool:
	return _of("Farm").get("id") == "water"


## The dry cistern comes after what is sure. A tank that said no is dropped until the player can see a change.
func test_the_clean_tank_row() -> String:
	return await Guide.new()._apart(func() -> String:
		var water: Water = Water.new()
		return await water._run(func() -> void:
			var say: Callable = func(problem: String) -> void: water._problems.append(problem)
			GameState.quest_state = {}
			GameState.player_quest_state = {HOST: {}}
			GameState.plantings.clear()
			GameState.till(Vector3i.ZERO, HOST)
			GameState.plant_crop(Vector3i.ZERO, "", 0, HOST)
			GameState.cistern_liters = 0.0
			GameState.feed_bin = {}
			for id: String in GameState.unit_ids():
				GameState.get_sensor(id).cal_due_day = GameClock.get_day_index() + 30
			_running_plant(water, 21.0 - 0.5)
			if not _is_water():
				say.call("No tank row on a dry farm: %s" % [_of("Farm")])
				return
			var row: Dictionary = _of("Farm")
			GameState.river_secret["plant"]["tank"] = 250.0
			if row != _of("Farm"):
				say.call("The row shows what is in the tank.")
			GameState.feed_bin = {"radish": 9}
			if not str(_of("Farm").id).begins_with("feed/"):
				say.call("The tank came before feeding.")
			GameState.feed_bin = {}
			GameState.river_secret["plant"]["tank"] = 20.5
			_stand_at_tank()
			water._screen = WaterPlantUI.new()
			water._tree.root.add_child(water._screen)
			water._screen._liters = 20
			await water._screen._deliver("farm")
			if GameState._tank_refused == 0 or _is_water():
				say.call("The tank said no and is suggested again: %s" % [_of("Farm")])
			GameState.river_secret["plant"]["tank"] = 250.0
			if _is_water():
				say.call("The row came back on a hidden change.")
			GameState.river_state.plant.level["shown"] = float(GameState.river_state.plant.level.get("shown", 0.0)) + 40.0
			if not _is_water():
				say.call("The gauge moved and the row stayed away.")
			GameState._tank_refused = WhatNow.tank_mark(GameState)
			GameClock.elapsed_days += 1.0
			if not _is_water() and not str(_of("Farm").get("id")).begins_with("cal/"):
				say.call("The row stayed away the next day.")))


func _stand_at_tank() -> void:
	Guide.new()._stand(WaterPlant.TANK_AT)


func test_reading_with_the_mine_open_changes_nothing() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		GameState.mine_gate_open = true
		_ask_for("daily_roz_seam")
		var before: Dictionary = SaveGame.snapshot().duplicate(true)
		var seen: Array[Dictionary] = WhatNow.shortlist(GameState, HOST, ["mine"])
		if not WhatNow._mine(GameState, HOST) or not WhatNow._has(seen, "daily_roz_seam/mine"):
			return "The open mine is not listed: %s" % [seen]
		for i: int in 20:
			WhatNow.shortlist(GameState, HOST, ["mine"])
		if var_to_bytes(before) != var_to_bytes(SaveGame.snapshot()):
			return "Reading the mine changed the farm."
		GameState.mine_gate_open = false
		if WhatNow._has(WhatNow.ideas(GameState, HOST), "daily_roz_seam/mine"):
			return "Roz's seam is behind the closed mine gate."
		GameState.mine_gate_open = true
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		if WhatNow._has(WhatNow.ideas(GameState, HOST), "daily_roz_seam/mine"):
			return "Roz's seam needs a free tractor."
		return "")


const Shelf: GDScript = preload("res://tests/test_farm_shelf.gd")


## The real button on the title asks for the sheet, and a joining guest never sees it.
func test_a_new_farm_asks_for_the_sheet() -> String:
	var held: Array = [QuickStart.offer_next, SceneSwitcher.swap_hook, SceneSwitcher._busy, CoopScenes._leaving]
	SceneSwitcher.swap_hook = func(_path: String) -> void: pass
	QuickStart.offer_next = false
	var shelf: Shelf = Shelf.new()
	var problem: String = shelf._on_a_shelf(func() -> String:
		var title: Node = shelf.TitleScript.new()
		Guide.new()._tree().root.add_child(title)
		(title._confirm_buttons.get_child(0) as Button).pressed.emit()
		title.free()
		return "" if QuickStart.offer_next else "A new farm does not ask for the first-days sheet.")
	QuickStart.offer_next = held[0]
	SceneSwitcher.swap_hook = held[1]
	SceneSwitcher._busy = held[2]
	CoopScenes._leaving = held[3]
	return problem


## Slice 1071: a guest who is new gets it (test_guest_first_days.gd). One the farm knows does not.
func test_a_guest_the_farm_knows_gets_no_sheet() -> String:
	return await Guide.new()._apart(func() -> String:
		var held: Array = [QuickStart.path, QuickStart.offer_next, RoverController.input_blocked, FarmCommands.guest]
		QuickStart.path = "user://test_what_now_guest.cfg"
		DirAccess.remove_absolute(QuickStart.path)
		RoverController.input_blocked = false
		var world: Guide = Guide.new()
		world._stand(Vector2.ZERO)
		var layer := CanvasLayer.new()
		world._tree().root.add_child(layer)
		QuickStart.offer_next = true
		FarmCommands.guest = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 11)
		layer.add_child(ControlsGuideUI.new())
		await world._frames(6)
		var problem: String = "A guest the farm knows got the sheet." if layer.get_child_count() != 1 or QuickStart.seen() else ""
		layer.free()
		DirAccess.remove_absolute(QuickStart.path)
		QuickStart.path = held[0]
		QuickStart.offer_next = held[1]
		RoverController.input_blocked = held[2]
		FarmCommands.guest = held[3]
		return problem)


const Link: GDScript = preload("res://tests/test_pucker_fishing_coop.gd")


## A catch by someone with no cast on record, then leaving, then the host's next look at the farm.
func test_a_guest_leaves_after_a_catch() -> String:
	var link: RefCounted = Link.new()
	return link._play(func(farm: Node, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		farm.fishing_poles[who] = {"kind": "spare"}
		farm.downstream_state.marks.append("fish")
		Fishing._set_landed(farm, who, Fishing.WEST_RIVER, GameClock.get_day_index(), 15)
		var wanted: Array[String] = ["fish"]
		if WhatNow._little(farm, who, GameClock.get_day_index(), wanted, "fish").get("id") == "fish":
			return "A resting river should be left off the list."
		farm.fish_tired.clear()
		link._walk(who, WestRiver.bridge_at())
		var bite: Variant = link._ask(guest, &"fish_bite", [Fishing.WEST_RIVER])
		if not bite is Dictionary or not bite.get("ok", false):
			return "No bite: %s" % [bite]
		# A plain fish, never junk or a slip.
		farm._fish_bites[who].merge({"species": "red_mud_minnow", "style": "steady"}, true)
		farm._fish_bites[who]["t"] -= Fishing.MIN_REEL_MSEC
		var got: Variant = link._ask(guest, &"fish_reel", [750])
		if not got is Dictionary or not got.get("ok", false) or got.get("spot") != Fishing.WEST_RIVER:
			return "No catch: %s" % [got]
		copy._angling.clear()
		Fishing.apply_reply(copy, who, got)
		var entry: Dictionary = copy._angling.get(who, {})
		if not entry.has("caught_day") or not entry.has("streak") or not entry.has("spot"):
			return "The guest's catch left half an entry: %s" % [entry]
		var walkers: Node = guest.commands.walkers
		walkers.tick(Time.get_ticks_msec())
		guest.leave()
		if not link._both(func() -> bool: return who not in link._host_end.players):
			return "The guest never left."
		if walkers._is_guest():
			return "The guest's farm still thinks it is visiting."
		# With the catch as it was kept, then with half an entry.
		walkers.tick(Time.get_ticks_msec() + 1000)
		copy._angling[who] = {"caught_day": 1}
		walkers.tick(Time.get_ticks_msec() + 2000)
		link._stopped.clear()
		return "")


func test_a_long_recal_choice_waits_for_its_own_step() -> String:
	const Recal: GDScript = preload("res://tests/test_long_recal.gd")
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		var problem: String = Recal.begin(GameState)
		if problem != "":
			return problem
		GameState.quest_state[RecoveryChain.QUEST] = Guide.new()._entry(["take"])
		var choice: Dictionary = _of("Goal")
		if not str(choice.get("id")).begins_with(RecoveryChain.QUEST + "/chain/"):
			return "The Long Recal was not there to choose: %s" % [choice]
		GameState.player_places[HOST] = [GameState.TUNNELS_ZONE, 0]
		if not WhatNow.waits(GameState, HOST, choice):
			return "Its own step does not wait: %s" % [choice]
		# The standards go up, so the next step is another one in the same quest step.
		GameState.player_places[HOST] = [ZonePresence.DOME, 0]
		if not GameState.recal_send(HOST).ok:
			return "Could not send the standard."
		GameState.player_places[HOST] = [GameState.TUNNELS_ZONE, 0]
		if WhatNow.waits(GameState, HOST, choice):
			return "Still waits on %s when the next step is %s." % [choice.id, RecoveryChain.next_step(GameState)]
		return "")


func test_a_chosen_find_stays_while_it_is_reserved_but_needs_room() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		var layout: Dictionary = Forage.current(GameState.world_seed)
		var id: String = ""
		for find: Dictionary in layout.finds:
			if find.kind == "stone" and GameState.forage_site_problem(find.id, find, layout, []) == "":
				id = find.id
				break
		if id == "":
			return "No stone to look for today."
		var none: Array[String] = []
		var keep: Array[String] = [id]
		var listed: Callable = func(chosen: String) -> bool:
			return WhatNow._has(WhatNow.shortlist(GameState, HOST, keep if chosen == "" else none, chosen), id)
		if not listed.call(id) or not listed.call(""):
			return "The free stone was not listed."
		var problem: String = ""
		for who: String in [HOST, GUEST]:
			GameState._foraging = {}
			GameState._foraging[who] = {"id": id}
			if not listed.call(id):
				problem = "The choice was dropped while %s was on it." % who
			elif listed.call(""):
				problem = "A find reserved by %s is still offered." % who
			if problem == "":
				GameState.stone = StonePieces.MAX_STONE
				if listed.call(id):
					problem = "It leads to a stone there is no room for."
				GameState.stone = 0
			if problem != "":
				break
		GameState._foraging.clear()
		return problem)


func test_saved_west_river_landing_finishes_todays_idea() -> String:
	var helper := preload("res://tests/test_fish_market.gd").new()
	var farm := helper._farm()
	farm.fishing_poles[HOST] = {"kind": "spare"}
	var wanted: Array[String] = ["fish"]
	var problems: Array[String] = []
	var day: int = GameClock.get_day_index()
	for key: String in [Fishing.WEST_RIVER, "west_river_lake"]:
		farm.fish_tired.clear()
		if WhatNow._little(farm, HOST, day, wanted, "").get("id") != "fish":
			problems.append("No river outing before the catch.")
		Fishing._note_landed(farm, HOST, key)
		if farm.farm_from_dict(farm.farm_to_dict().duplicate(true)) != "":
			problems.append("The farm did not reload.")
		elif WhatNow._little(farm, HOST, day, wanted, "").get("id") == "fish":
			problems.append("Another outing after a catch at " + key)
		elif not WhatNow._done(farm, HOST, {"id": "fish"}):
			problems.append("A chosen outing stayed open at " + key)
	return helper._done(farm, problems)


func test_one_game_last_each_day_after_the_usual_little_idea() -> String:
	return await _farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameState.set_world_seed(384)
		GameState.hygrometer.cal_due_day = 5
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		for day: int in [1, 2, 3]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 11)
			hud._refresh_ideas(true)
			var games := hud._ideas.filter(func(row: Dictionary) -> bool: return row.id.begins_with(TodaySpots.PREFIX))
			if games.size() != 1 or hud._ideas.back() != games[0] or games[0].kind != "Little":
				return "Expected one game last on day %d: %s" % [day, _shown(hud)]
			var little := _of("Little")
			if little == games[0] or little.id not in _shown(hud):
				return "The game took the other little idea's place."
			if day == 1 and ZoneDepth.find_in(Forage.current(GameState.world_seed), little.id).is_empty():
				return "The opening find was hidden."
			if day == 2 and not little.id.begins_with("talk/"):
				return "The hello was hidden."
		GameState.quest_state = {"read_the_probe": Guide.new()._entry()}
		hud._refresh_ideas()
		if hud._ideas.size() != 3 or hud._ideas.back() != WhatNow._game(GameState, HOST, 3):
			return "Keeping the old rows put the game ahead of a new goal."
		return "")


func test_the_same_button_chooses_and_lets_go_of_a_game_after_refresh() -> String:
	return await _farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameState.set_world_seed(384)
		GameState.hygrometer.cal_due_day = 5
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 11)
		_ripe()
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		var before := _shown(hud)
		if before.size() != 3 or before[0] != "crop" or hud._ideas[1].kind != "Little" or not before[2].begins_with(TodaySpots.PREFIX):
			return "Expected a crop, a little idea and a game: %s" % [before]
		var game: Dictionary = hud._ideas[2]
		var button: Button = hud._idea_buttons[2]
		button.pressed.emit()
		hud._refresh_ideas()
		if _shown(hud) != before or hud._choice.get("id") != game.id:
			return "Choosing the game changed the rows: %s" % [_shown(hud)]
		if hud._idea_buttons[2] != button or not button.text.contains(game.text):
			return "The game moved to a different button."
		button.pressed.emit()
		return "" if hud._choice.is_empty() else "Pressing the same button did not let go of the game.")


func test_a_game_with_no_place_gives_way_to_the_next_open_game() -> String:
	return await _farm_phone(func(_keys: Phone, _hud: FieldPhoneHUD) -> String:
		GameState.set_world_seed(384)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 11)
		var pots := TodaySpots.row(GameState, HOST, 8, "today/pollen_puffs")
		if pots.is_empty() or WhatNow._game(GameState, HOST, 8).get("id") != pots.id:
			return "Expected pollen puffs first on day eight."
		for slot: int in pots.places:
			var at := Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, pots.places[slot]))
			GameState.carts["player_%d" % (slot + 1)] = {"at": at, "used": 0.0}
		GameState.carts_changed.emit()
		if not TodaySpots.row(GameState, HOST, 8, pots.id).is_empty():
			return "The carts should cover every pot."
		var eggs := TodaySpots.row(GameState, HOST, 8, "today/egg_runs")
		if eggs.is_empty() or WhatNow._game(GameState, HOST, 8).get("id") != eggs.id:
			return "No egg catchers after the pots were covered."
		GameState.egg_runs = {"day": 8, "done": {HOST: eggs.places.keys()}}
		if WhatNow._game(GameState, HOST, 8).get("id") != "today/dew_trays":
			return "The search did not wrap past the finished egg catchers."
		return "")


func test_a_chosen_game_leads_until_its_last_turn() -> String:
	return await _farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameState.set_world_seed(384)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 9)
		var idea: Dictionary = WhatNow.ideas(GameState, HOST).back()
		if not str(idea.get("id")).begins_with(TodaySpots.PREFIX) or idea.place != idea.id:
			return "No game to follow on the third day."
		var guest := WhatNow._game(GameState, GUEST, 3)
		if guest.id == idea.id:
			return "These two players should start on different games."
		var game := TodaySpots.row(GameState, HOST, 3, idea.id)
		if idea.text != game.name or idea.why != game.line or game.left < 2:
			return "The phone and the map disagree."
		var guide := QuestGuide.make(hud, null)
		hud.add_child(guide)
		if not _take(hud, idea.id) or guide._place != idea.place:
			return "Picking the game did not start the guide."
		var slot := TodaySpots.nearest(game, Vector2.ZERO)
		var at: Vector2 = game.places[slot]
		if guide._fixed.get("at") != at:
			return "The game did not lead to the nearest spot."
		var book: String = idea.id.trim_prefix(TodaySpots.PREFIX)
		var done: Array = [slot]
		GameState.set(book, {"day": 3, "done": {HOST: done}})
		guide._process(0.05)
		var left := TodaySpots.row(GameState, HOST, 3, idea.id)
		var next := TodaySpots.nearest(left, Vector2.ZERO)
		if guide._place != idea.place or guide._fixed.get("slot") != next or guide._fixed.get("at") != left.places[next]:
			return "The arrow did not move to the nearest remaining turn."
		for hour: int in [11, 17, 22]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour)
			hud._refresh_ideas()
			if hud._choice != idea or WhatNow._done(GameState, HOST, idea):
				return "Time or one turn changed the day's game."
		done.assign(game.places.keys())
		guide._process(0.05)
		hud._refresh_ideas()
		if not WhatNow._done(GameState, HOST, idea) or not hud._choice.is_empty() or guide._place == idea.place:
			return "The old idea or its arrow stayed."
		var offered: Dictionary = hud._ideas.back()
		if offered.id == idea.id or TodaySpots.row(GameState, HOST, 3, offered.id).is_empty():
			return "Finishing the day's game should offer another open game last."
		if WhatNow._game(GameState, GUEST, 3) != guest:
			return "A friend's suggestion moved too."
		for row: Dictionary in TodaySpots.read(GameState, HOST, 3).rows:
			GameState.set(row.id.trim_prefix(TodaySpots.PREFIX), {"day": 3, "done": {HOST: row.places.keys()}})
		if WhatNow.ideas(GameState, HOST).any(func(row: Dictionary) -> bool: return row.id.begins_with(TodaySpots.PREFIX)):
			return "The phone offered a game after the last turn."
		return "")


func test_a_game_never_displaces_a_quest_or_a_ripe_crop() -> String:
	return await _farm_phone(func(_keys: Phone, hud: FieldPhoneHUD) -> String:
		GameState.set_world_seed(384)
		GameState.hygrometer.cal_due_day = 5
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 11)
		var game := WhatNow._game(GameState, HOST, 3)
		hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		var guide := QuestGuide.make(hud, null)
		hud.add_child(guide)
		if game.is_empty() or not _take(hud, game.id) or guide._fixed.is_empty():
			return "Expected a game before the work arrived."
		var target: Vector2 = guide._fixed.at
		GameState.quest_state = {"read_the_probe": Guide.new()._entry()}
		_ripe()
		var page := WhatNow.ideas(GameState, HOST)
		if page.size() != 3 or page[0].kind != "Goal" or page[1].id != "crop" or page[2].kind != "Little" or page[2].id == game.id:
			return "An unchosen game took the little idea's place: %s" % [page]
		hud._refresh_ideas()
		page = hud._ideas
		if page.size() != 3 or page[0].kind != "Goal" or page[1].id != "crop" or page[2].id != game.id:
			return "The chosen game should follow the goal and the crop: %s" % [page]
		_ask_for("daily_roz_holes")
		var keep: Array[String] = [game.id]
		for chosen: String in ["", game.id]:
			page = WhatNow.shortlist(GameState, HOST, keep, chosen)
			if page.size() != 3 or page[0].kind != "Goal" or page[1].id != "crop" or page[2].id != "daily_roz_holes/dig":
				return "A game pushed a job off the page: %s" % [page]
		hud._refresh_ideas()
		guide._process(0.05)
		if hud._ideas.size() != 3 or hud._choice != game or GameState._idea_choice.get("row") != game:
			return "A full page lost the chosen game or hid a job."
		for row: Dictionary in page:
			if row.id not in _shown(hud):
				return "The chosen game hid " + row.id
		if guide._place != game.id or guide._fixed.get("at") != target:
			return "The hidden game lost its arrow."
		var slots: Array = TodaySpots.row(GameState, HOST, 3, game.id).places.keys()
		GameState.set(game.id.trim_prefix(TodaySpots.PREFIX), {"day": 3, "done": {HOST: slots}})
		hud._refresh_ideas()
		if not hud._choice.is_empty() or not GameState._idea_choice.is_empty() or guide._place == game.id:
			return "The hidden choice survived its final turn."
		return "")
