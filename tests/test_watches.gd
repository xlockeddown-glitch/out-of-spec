extends RefCounted

const Q := preload("res://scripts/quest/watches_quest.gd")
const ID: String = Q.ID
const Loads := preload("res://tests/test_load_offers.gd")
const Beds := preload("res://tests/test_beds_case.gd")

static func stand(farm: Node, cell: Vector2i, area: String = QuietHouse.ID, who: String = GameState.HOST_PLAYER_ID) -> void:
	var at: Vector3 = WalkArea.get_area(area).cell_to_world(cell)
	farm._walkers().enter_area(who, area, [at.x, at.y, at.z, 0.0, 0.0])

func _free(farm: Node, action: String, arg: Variant, word: String) -> bool:
	var before: float = GameClock.elapsed_days
	var old: Dictionary = farm.side_state[ID].duplicate()
	var reply: Dictionary = farm.call("side_" + action, ID, arg)
	return not reply.ok and word in reply.line and old == farm.side_state[ID] and GameClock.elapsed_days == before

func _play(farm: Node, plan: String, pick: String) -> String:
	farm.side_quests()
	if farm.quest_state.has(ID):
		return "Offered before the shelter settled."
	Loads._before_watches(farm)
	farm.quiet_state.beds.plan = plan
	farm.side_quests()
	var log_rows: Array = QuestLog.of(farm, farm.local_player_id).open
	if not log_rows.any(func(item: Dictionary) -> bool: return item.id == ID and QuestLog.title_text(item).begins_with("PHILIPPA: Seven Watches")):
		return "The log lost Philippa."
	if not farm.letters.any(func(item: Dictionary) -> bool: return item.who == "Philippa" and "Seven Watches" in item.text):
		return "The phone lost Philippa."
	stand(farm, QuietHouse.CELLS.philippa)
	var xp: int = farm.lab_xp
	var cr: int = farm.credits
	var points: int = QuestEngine.points_of(farm, farm.local_player_id)
	if not Q.offered(farm) or farm.side_step(ID, "talk").line != Q.line("talk"):
		return "Missing offer or talk."
	stand(farm, WinterGarden.CLOCK)
	for i: int in [5, 6, 2, 0, 1, 4, 3]:
		if not _free(farm, "answer", 3, Q.line("missing") % Q.missing(farm.side_state[ID]).size()) or farm.side_read(ID, i).line != Q.reading(i):
			return "Bad tag or early answer at %d." % i
	if farm.side_choose(ID, pick).ok or not farm.side_answer(ID, 3).ok or not farm.side_answer(ID, 225 if plan == "one" else 250).ok:
		return "Counting, choice gate or inclusive seconds failed."
	stand(farm, WinterGarden.CELLS.noon, WinterGarden.ID)
	if not _free(farm, "read", 7, Q.line("snow")):
		return "Read through the snow."
	stand(farm, WinterGarden.CELLS.crank, WinterGarden.ID)
	if not farm.side_step(ID, "open").ok:
		return "Crank stuck."
	stand(farm, WinterGarden.CELLS.noon, WinterGarden.ID)
	for hour: float in [10.99, 13.01]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, hour)
		if not _free(farm, "read", 7, Q.line("sun")):
			return "Wrong noon window."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 11 if plan == "one" else 13)
	if farm.side_read(ID, 7).line != Q.line("proof"):
		return "Missing proof."
	stand(farm, WinterGarden.CELLS.radio, WinterGarden.ID)
	for hour: float in [13.99, 15]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, hour)
		if not _free(farm, "step", "play", Q.line("flight")):
			return "Radio outside its hour."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(11, 14)
	if farm.side_step(ID, "play").line != Q.line("play"):
		return "Missed flight did not return the next day."
	stand(farm, WinterGarden.CLOCK)
	var right: Dictionary = farm.side_state[ID].duplicate()
	right.merge({"stage": "chosen", "pick": "set"}, true)
	if Q.card(right, farm).lines != ([Q.line("right")] as Array[String]):
		return "A clock that was set right is still called slow."
	if not Q.card(farm.side_state[ID], farm).lines[0].begins_with(Q.line("printed" if plan == "one" else "voice")):
		return "Wrong Hush."
	for choice: String in ["card" if pick == "set" else "set", pick]:
		if not farm.side_choose(ID, choice).ok:
			return "Choice locked too soon."
	var row: Dictionary = farm.side_state[ID]
	if not QuestEngine.is_done(farm, ID) or row.pick != pick or row.wait_until != 11 or BedsCase.lived(farm.quiet_state) != plan:
		return "Lost ending."
	if farm.lab_xp != xp + 100 or farm.credits != cr or QuestEngine.points_of(farm, farm.local_player_id) != points + 1:
		return "Wrong reward."
	for days: int in [0, 6, 7, 8, 14, 700]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(11 + days, 14)
		var today: bool = days in [7, 14, 700]
		if Q.philippa_in_garden(farm) != today or Q.argues_today(row, 11 + days) != today:
			return "Wrong argument day %d." % days
		if today and Q.later(row, 11 + days) != Q.line("post" if days == 7 else "ignored"):
			return "Argument repeated."
	return "Changed yesterday's choice." if farm.side_choose(ID, "card").ok else ""

func test_each_shelter_and_clock_and_the_next_flight() -> String:
	for plan: String in BedsCase.PLANS:
		for pick: String in Q.OPTIONS:
			var why: String = Beds.new()._with_farm(func(farm: Node, _walkers: Node) -> String: return _play(farm, plan, pick))
			if why != "":
				return why
	return ""

func test_the_three_averages() -> String:
	var total: float = Q.WATCHES.reduce(func(a: int, b: int) -> int: return a + b)
	return "" if roundi(total / 7) == 68 and total / 3 == 159 and (Q.WATCHES[5] + Q.WATCHES[6]) * 0.5 == 238.5 else "Wrong watches."

func test_hints_survive_a_load_and_cost_an_hour() -> String:
	return Beds.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		Loads._before_watches(farm)
		farm.side_quests()
		stand(farm, WinterGarden.CLOCK)
		farm.side_state[ID].merge({"stage": "asked", "found": 127}, true)
		for item: Array in [[0, "pile"], [7, "seven"], [2, "two"], [8, "pile"], [3, ""],
				[68, "average"], [3, "pair"], [159, "trial"], [4, "minutes"], [-240, "behind"],
				[60, "pair"], [224, "pair"], [251, "pair"]]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8)
			var reply: Dictionary = farm.side_answer(ID, item[0])
			if item[1] == "":
				if not reply.ok or Q.card(farm.side_state[ID]).lines.back() != Q.line("counted") or not _free(farm, "answer", 3, Q.line("counted")):
					return "Count carried a hint into seconds."
				continue
			var hint: String = Q.line(item[1])
			if reply.ok or hint not in reply.line or not is_equal_approx(GameClock.get_hour(), 9):
				return "Expected one hour and %s for %s, got %s." % [hint, item[0], reply]
			if not _free(farm, "answer", item[0], hint):
				return "A second press charged again."
			var loaded: Node = Loads.new()._farm()
			var why: String = loaded.farm_from_dict(Loads.new()._saved(farm))
			var lines: Array = Q.card(loaded.side_state[ID], loaded).lines
			loaded.free()
			if why != "" or hint not in lines:
				return "Lost hint %s on load. %s" % [hint, why]
		return "")

func test_before_the_watches_at_zero_elapsed_days() -> String:
	return Beds.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		GameClock.elapsed_days = 0
		var save: Dictionary = Loads.new()._saved(farm)
		save.side_state.erase(ID)
		var why: String = farm.farm_from_dict(save)
		return "" if why == "" and farm.side_state[ID] == SideCase.EMPTY and not Q.philippa_in_garden(farm) else "Old farm failed. " + why)

func test_one_philippa_at_every_hour_boundary_and_the_hands() -> String:
	var rooms := preload("res://tests/test_winter_garden.gd").new()
	return await rooms.held(func() -> String:
		var house: WalkAreaScene = rooms.yard._scene(QuietHouse.ID)
		var garden: WalkAreaScene = rooms.yard._scene(WinterGarden.ID)
		var lounge: QuietHouseRoom = house.find_child("QuietHouseRoom", true, false)
		var glass: WinterGardenRoom = garden.find_child("WinterGardenRoom", true, false)
		var row: Dictionary = GameState.side_state[ID]
		var why: String = ""
		house.walker.position = house.area.cell_to_world(QuietHouse.CELLS.philippa)
		var here: NameTag = lounge._people.philippa.get_node("NameTag")
		var there: NameTag = glass._philippa.get_node("NameTag")
		for stage: String in [""] + Q.new().stages():
			row.merge({"stage": stage, "wait_until": 2}, true)
			GameState.side_changed.emit()
			for minute: int in [839, 840, 899, 900]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(9, minute / 60.0)
				lounge._process(0)
				glass._process(0)
				var away: bool = stage in ["proved", "chosen"] and minute in [840, 899]
				var prompt: String = house._hint_target(0).hint
				if here.is_visible_in_tree() == away or there.is_visible_in_tree() != away or here.text != there.text or not here.text.begins_with("Philippa"):
					why = "Wrong name tag at %s, minute %d." % [stage, minute]
				if house._interactions["quiet_house:philippa"][1].hint != prompt or Q.philippa_in_garden(GameState) != away or lounge._people.philippa.visible == away or glass._philippa.visible != away or (prompt == Q.line("away")) != away or "Philippa" not in prompt:
					why = "Philippa misplaced at %s, minute %d." % [stage, minute]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12)
		for pick: String in ["", "card", "set"]:
			row.pick = pick
			GameState.side_changed.emit()
			var angle: float = 0 if pick == "set" else TAU / 15
			if absf(angle_difference(angle, lounge._hands[1].rotation.z)) > 0.0001 or lounge._kind.visible != (pick == "card"):
				why = "Wrong clock at " + pick
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12 + 17.0 / 3600)
			lounge._tick()
			var seconds: float = 43217 if pick == "set" else 42977
			for i: int in 3:
				var expected: float = -TAU * seconds / [43200.0, 3600.0, 60.0][i]
				if absf(angle_difference(expected, lounge._hands[i].rotation.z)) > 0.0001:
					why = "Hand %d is off at %s." % [i, pick]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12)
		house.free()
		garden.free()
		return why)

func test_talk_from_each_input_and_quick_second_press() -> String:
	var rooms := preload("res://tests/test_winter_garden.gd").new()
	var input := preload("res://tests/test_side_card_ui.gd").new()
	input.root = (Engine.get_main_loop() as SceneTree).root
	var save: Dictionary = SaveGame.snapshot()
	var device: Controls.Device = Controls.last_device
	var why: String = await rooms.held(func() -> String:
		for mode: String in ["key", "pad", "stick", "mouse"]:
			Loads._before_watches(GameState)
			GameState.quest_state.erase(ID)
			GameState.side_state[ID] = SideCase.EMPTY.duplicate()
			GameState.side_quests()
			var scene: WalkAreaScene = rooms.yard._scene(QuietHouse.ID, QuietHouse.CELLS.philippa)
			CoopWalkers.area_moved(QuietHouse.ID, scene.walker.position, 0, 0)
			scene.use_nearest()
			await rooms.yard._tree().process_frame
			await rooms.yard._tree().process_frame
			var page := scene.get_child(-1) as SideCardUI
			if page == null:
				scene.free()
				return "No offer for " + mode
			if mode == "mouse":
				var at: Vector2 = page._stops[1].get_global_rect().get_center()
				for down: bool in [true, false, true, false]:
					var event := InputEventMouseButton.new()
					event.button_index = MOUSE_BUTTON_LEFT
					event.position = at
					event.global_position = at
					event.pressed = down
					input.root.push_input(event, true)
			else:
				if mode == "stick":
					input._push(JOY_AXIS_LEFT_Y, [0.8, 1.0, 0.9, 0.0])
				else:
					input._press(KEY_DOWN, JOY_BUTTON_DPAD_DOWN if mode == "pad" else -1)
				for i: int in 2:
					input._press(KEY_ENTER, JOY_BUTTON_A if mode in ["pad", "stick"] else -1)
			var ok: bool = GameState.side_state[ID].stage == "asked" and not page.is_queued_for_deletion()
			scene.free()
			if not ok:
				return "Failed talk or accidental close on " + mode
		return "")
	Controls.last_device = device
	var restore: String = SaveGame.restore(save)
	return restore + why

func test_lounge_visits_clock_and_storm() -> String:
	var rooms := preload("res://tests/test_winter_garden.gd").new()
	var save: Dictionary = SaveGame.snapshot()
	var why: String = await rooms.held(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12)
		var scene: WalkAreaScene = rooms.yard._scene(QuietHouse.ID, WinterGarden.CLOCK)
		var room: QuietHouseRoom = scene.find_child("QuietHouseRoom", true, false)
		scene.use_nearest()
		var ok: bool = scene._hint.text == "11:56:00" and not room._watches.visible
		var row: Dictionary = GameState.side_state[ID]
		for stage: String in ["", "asked", "chosen"]:
			if stage != "":
				Loads._before_watches(GameState)
				GameState.side_quests()
			row.stage = stage
			GameState.side_changed.emit()
			scene.walker.position = scene.area.cell_to_world(QuietHouse.CELLS.philippa)
			scene.use_nearest()
			var old := rooms.yard._tree().get_first_node_in_group(QuietUI.GROUP) as QuietUI
			ok = ok and old != null and old.station == "philippa"
			if old != null:
				old.free()
		scene.walker.position = scene.area.cell_to_world(WinterGarden.CLOCK)
		scene.use_nearest()
		var page := scene.get_child(-1) as SideCardUI
		ok = ok and page != null and "11:56:00" in page._shell.title.text
		row.pick = "set"
		GameState.side_changed.emit()
		ok = ok and page != null and "12:00:00" in page._shell.title.text
		if page != null:
			page.free()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 14)
		row.stage = "proved"
		GameState.side_changed.emit()
		scene.walker.position = scene.area.cell_to_world(QuietHouse.CELLS.philippa)
		scene.use_nearest()
		ok = ok and scene._hint.text == Q.line("away") and not QuestsUI.other_panel_open(scene.get_tree())
		for plan: String in BedsCase.PLANS:
			GameState.quiet_state.beds.merge({"night": 2, "given": false, "plan": plan}, true)
			GameState.quiet_changed.emit()
			ok = ok and room._people.philippa.visible == (plan == "one") and not Q.philippa_in_garden(GameState)
			ok = ok and not room._clock.enabled and not scene._side_door_clicks[WinterGarden.DOOR].enabled
			ok = ok and BedsCase.line("station_night") in scene.nearest_target().hint
		scene.free()
		return "" if ok else "Wrong lounge page, clock reading or storm target.")
	return SaveGame.restore(save) + why
