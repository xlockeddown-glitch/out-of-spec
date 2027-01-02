extends RefCounted

const Stall := preload("res://tests/test_bram_stall.gd")
const Net := preload("res://tests/test_coop_walkers.gd")
const Electric := preload("res://tests/test_electric_wheels.gd")
const Saves := preload("res://tests/test_save_state.gd")
const HOST := "player_1"
const PAL := "player_2"
const T := "trail"
const E := "electric"
const BUILD := &"build_ride"
const TUNE := &"calibrate_ride"


func _parts(farm: Node, who: String) -> void:
	farm.player_quest_state.get_or_add(who, {})["brams_ore_run"] = {"done": 1}
	farm.action_counts[who] = {"mine_fissure": {"count": 8, "xp": 0}, "mine_stone_seam": {"count": 4, "xp": 0}}
	farm.quest_state.to_the_click = {"done": 1, "steps_done": []}


func _owned(farm: Node, who: String) -> void:
	farm.built_rides[who] = {T: [0, 0.0]}
	farm._give_ride(who, T)


func test_sources_and_news() -> String:
	var farm := Saves.new()._make_state()
	_parts(farm, HOST)
	farm.quest_state.clear()
	farm.player_quest_state[HOST].brams_ore_run.done = -1
	farm.action_counts[HOST].mine_fissure.count = 7
	var before := BuiltWheels.progress(farm, HOST)
	var ok: bool = before == {"deck": 0, "motor": 0, "crystal": 7, "tires": 11}
	ok = ok and BuiltWheels.news({}, before).is_empty() and BuiltWheels.news(before, before).is_empty()
	farm.action_counts[PAL] = {"service_wheels": {"count": 1, "xp": 0}}
	ok = ok and BuiltWheels.progress(farm, HOST).motor == 1 and BuiltWheels.earned(BuiltWheels.progress(farm, PAL)) == 1
	farm.action_counts.erase(PAL)
	farm.quest_state.to_the_click = {"done": 0, "steps_done": []}
	farm.player_quest_state[HOST].brams_ore_run.done = 1
	farm.action_counts[HOST].mine_stone_seam.count = 2
	before = BuiltWheels.progress(farm, HOST)
	farm.mine_fissure(&"FissureA", HOST)
	var after := BuiltWheels.progress(farm, HOST)
	ok = ok and BuiltWheels.news(before, after) == ["Drive crystal earned. 3 of 4 parts for the trail board."]
	farm.add_skill_xp(HOST, "driving", 1, HandMining.NODES.lava_crawl[0].source)
	ok = ok and BuiltWheels.news(after, BuiltWheels.progress(farm, HOST)) == ["Fat tires 11 of 12"]
	farm.add_skill_xp(HOST, "driving", 1, "mine_fissure")
	ok = ok and BuiltWheels.earned(BuiltWheels.progress(farm, HOST)) == 4 and BuiltWheels.earned(BuiltWheels.progress(farm, PAL)) == 1
	farm.free()
	return "" if ok else "A source, shared motor, closed offer or one-time line was wrong."


func test_missing_part_and_place() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[PAL] = [bay.x, bay.y, bay.z, 0.0, 0.0]
		_parts(GameState, PAL)
		GameState.action_counts[PAL].mine_stone_seam.count = 3
		if FarmCommands.execute(PAL, BUILD, [T]) == "" or GameState.built_rides.has(PAL):
			return "Built without tires."
		GameState.action_counts[PAL].mine_stone_seam.count = 4
		CoopWalkers.out[PAL][0] += 60
		if FarmCommands.execute(PAL, BUILD, [T]) == "":
			return "Built away from the bench."
		CoopWalkers.out[PAL][0] = bay.x
		if FarmCommands.execute(PAL, TUNE, [T, 100]) == "" or FarmCommands.execute(PAL, BUILD, [E]) == "":
			return "Tuned an unowned ride or built a scooter."
		if FarmCommands.execute(PAL, BUILD, [T]) != "" or FarmCommands.execute(PAL, BUILD, [T]) == "":
			return "Expected exactly one build."
		if GameState.rides[PAL].owned != [T] or GameState.built_rides[PAL][T] != [0, 0.0] or GameState.rides.has(HOST):
			return "Wrong owner or starting grade."
		CoopWalkers.out[PAL][0] += 60
		return "" if FarmCommands.execute(PAL, TUNE, [T, 100]) != "" and GameState.built_rides[PAL][T][0] == 0 else "Tuned from outside.")


func test_best_grade() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		_parts(GameState, HOST)
		var xp: Dictionary = GameState.player_skill_xp.duplicate(true)
		if FarmCommands.execute(HOST, BUILD, [T]) != "":
			return "Ready board refused."
		GameState.drain_ride(HOST, 800.0, T)
		for grade: int in 4:
			var score: int = [0, 60, 80, 95][grade]
			if FarmCommands.execute(HOST, TUNE, [T, score, PAL]) != "" or GameState.built_rides[HOST][T] != [grade, 800.0]:
				return "Grade %d changed the charge or did not take." % grade
			if not is_equal_approx(GameState.ride_charge(HOST, T), 1.0 - 800.0 / (1600 + grade * 80)):
				return "Wrong range."
		for score: int in [60, -1]:
			if FarmCommands.execute(HOST, TUNE, [T, score]) != "" or GameState.built_rides[HOST][T][0] != 3:
				return "Lower round or skip cost the best grade."
		return "" if GameState.credits == 5000 and GameState.crystal_ore == 50 and xp == GameState.player_skill_xp else "Paid or spent something.")


func test_tuning_after_the_motor_guest_is_forgotten() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		_parts(GameState, HOST)
		GameState.quest_state.erase("to_the_click")
		GameState.action_counts[PAL] = {"service_wheels": {"count": 1, "xp": 0}}
		if FarmCommands.execute(HOST, BUILD, [T]) != "":
			return "Ready board refused."
		GameState.guest_ids["old"] = PAL
		GameState._forget_a_guest([HOST] as Array[String])
		if BuiltWheels.progress(GameState, HOST).motor != 0:
			return "The forgotten guest still gave the motor."
		if FarmCommands.execute(HOST, TUNE, [T, 95]) != "" or GameState.built_rides[HOST][T][0] != 3:
			return "A built board could not be tuned after its parts count fell."
		return "")


func test_independent_batteries() -> String:
	var net := Net.new()
	var w: Node = net._walkers(net._session())
	w.stand(HOST, Vector3.ZERO, 0)
	_owned(w.farm, HOST)
	w.farm._give_ride(HOST, E)
	var shown: Array[int] = []
	w.farm.built_rides_changed.connect(func() -> void: shown.append(w.farm.ride_percent(HOST, T)))
	w._set_ride(HOST, T)
	var open := Vector3(-103, 0, 71)
	w._count_walk(HOST, open + Vector3.RIGHT, open)
	if w.farm.ride_charge(HOST, E) != 1.0 or w.farm.built_rides[HOST][T][1] != 1.0 or not shown.is_empty():
		return net._end_with("Trail distance touched the scooter or showed unchanged charge.")
	w._set_ride(HOST, E)
	w._count_walk(HOST, Vector3.RIGHT, Vector3.ZERO)
	if w.farm.ride_used[HOST] != 1.0 or w.farm.built_rides[HOST][T][1] != 1.0:
		return net._end_with("Scooter touched the board.")
	w._set_ride(HOST, T)
	w.farm.stone_pieces[Terrain.cell_at(Vector2.ZERO)] = StonePieces.PAD
	for step: int in 10:
		w._count_walk(HOST, Vector3.RIGHT * 160.0, Vector3.ZERO)
	if w.farm.rides[HOST].xp != 30 or shown != range(90, -1, -10):
		return net._end_with("Daily cap or battery steps: %s" % [shown])
	w.farm._on_day_started(2)
	return net._end_with("" if w.farm.ride_charge(HOST, T) == 1 and w.farm.ride_charge(HOST, E) == 1 else "Morning missed a battery.")


func test_guest_swaps() -> String:
	var net := Net.new()
	var helper := Electric.new()
	var w: Node = helper._rider(net)
	if helper._say(w, 1, 10.5, "@trail", 10):
		return net._end_with("Unowned pose.")
	_owned(w.farm, PAL)
	w._reach[PAL] = [0.0, 0]
	helper._say(w, 0, 0, "@electric", 20)
	helper._say(w, 0, 0, "@electric", 980)
	if helper._say(w, 13, 10.5, "@trail", 1000) or not helper._say(w, 10.5, 10.5, "@trail", 1010):
		return net._end_with("Faster refill crossed the swap or a path pose was lost.")
	if not helper._say(w, 11.45, 9.5, "@trail", 1110) or helper._say(w, 11.5, 11.6, "@trail", 1120):
		return net._end_with("Open pose or speed check.")
	if not helper._say(w, 12.75, 13, "@electric", 1210) or not is_equal_approx(w.farm.ride_used[PAL], 1.3):
		return net._end_with("Wrong battery after switching back.")
	# Spend the last of the burst on the slower board, then take a full scooter step.
	w._reach[PAL] = [0.0, 1210]
	helper._say(w, 12.75, 0, "@trail", 1210)
	if not helper._say(w, 14.05, 13, "@electric", 1310):
		return net._end_with("An honest scooter step needed leftover board reach.")
	w.farm.drain_ride(PAL, 1600.0, T)
	if helper._say(w, 15, 10, "@trail", 1410) or not helper._say(w, 14.45, 4, "@trail", 1420):
		return net._end_with("Empty board speed.")
	return net._end_with("")


func test_saved_rows() -> String:
	var farm := Saves.new()._make_state()
	farm.guest_ids["guest"] = PAL
	farm.next_player_number = 3
	farm.action_counts[PAL] = {"mine_fissure": {"count": 12, "xp": 0}}
	var old: Dictionary = farm.farm_to_dict().duplicate(true)
	old.erase("built_rides")
	_owned(farm, PAL)
	farm.built_rides[PAL][T] = [2, 1759.5]
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var ok: bool = farm.farm_from_dict(old) == "" and farm.built_rides.is_empty() and BuiltWheels.earned(BuiltWheels.progress(farm, PAL)) == 2
	ok = ok and farm.farm_from_dict(saved) == "" and farm.built_rides[PAL][T] == [2, 1759.5]
	for pair: Variant in [null, [], {}, [1], [1.0, 1.0], [4, 0.0], [-1, 0.0], [1, 0], [0, NAN], [2, INF], [0, -1.0], [1, 1680.1]]:
		ok = ok and farm.farm_dict_problem(saved.merged({"built_rides": {PAL: {T: pair}}}, true)) != ""
	for bad: Dictionary in [{"built_rides": {}}, {"rides": {}}, {"built_rides": {PAL: {E: [0, 0.0]}}}, {"built_rides": []}]:
		ok = ok and farm.farm_dict_problem(saved.merged(bad, true)) != ""
	farm._forget_a_guest([HOST] as Array[String])
	ok = ok and farm.rides.is_empty() and farm.built_rides.is_empty()
	farm.free()
	return "" if ok else "Broken or old save, round trip or guest cleanup."


func test_lost_reply() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		_parts(GameState, HOST)
		stall._press(ui, "bench")
		return await stall._as_guest(func() -> String:
			if not stall._lose(ui, T):
				return "Missing build did not lock."
			GameState.credits += 1
			ui.refresh()
			if not ui._unknown.has(T) or stall._press(ui, T):
				return "Someone else's credits answered the build."
			_owned(GameState, HOST)
			ui.refresh()
			return "" if ui._unknown.is_empty() and ui._uncertain.is_empty() and not stall._press(ui, T) else "Ownership did not settle the build."))


func test_page_by_mouse_key_and_pad() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		_parts(GameState, HOST)
		var keys := preload("res://tests/test_toolbar.gd").new()
		var pad := preload("res://tests/test_panel_pad.gd").new()
		for button: Button in ui.rows.find_children("*", "Button", true, false):
			if button.get_meta(PadPlace.KEY) == "bench":
				button.grab_focus()
				# Enter only presses a row already in sight, so let the sheet scroll to it.
				await ui.get_tree().process_frame
				ui._input(keys._key(KEY_ENTER))
				break
		if ui.page != BramStallUI.WORKBENCH or not ui.message.has_focus():
			return "Keyboard did not open on safe focus."
		var error: String = await stall.check_layout(ui)
		if error != "":
			return error
		ui.turn()
		pad._pad(JOY_BUTTON_DPAD_DOWN)
		pad._pad(JOY_BUTTON_A)
		if not GameState.built_rides.has(HOST) or not ui.message.has_focus():
			return "Pad build failed or landed on another action."
		ui.calibrate = func(_kind: String) -> Array: return [80, ""]
		for frame: int in 4:
			await ui.get_tree().process_frame
		var target: Button = ui.rows.find_children("*", "Button", true, false)[0]
		for pressed: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = target.get_global_rect().get_center()
			ui.get_viewport().push_input(click, true)
		if GameState.built_rides[HOST][T][0] != 2 or "Fine" not in ui._shown[0].text or "Reference" not in ui._shown[0].text:
			return "Mouse round or next grade missing."
		ui.calibrate = func(_kind: String) -> Array: return [-1, ""]
		if not stall._press(ui, "calibrate") or ui.hint != BramStallUI.RIDES_FINE:
			return "A skip should be fine."
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
		ui.turn()
		var ok: bool = not stall._press(ui, "calibrate") and ui.message.text == BramStallUI.RIDES_FINE
		MinigameSettings.set_mode(mode)
		return "" if ok and GameState.built_rides[HOST][T][0] == 2 else "Games off changed the grade or offered a round.")


func test_a_guest_round_closes_when_the_day_changes() -> String:
	var days := GameClock._host_days
	var limit := GameClock._host_limit
	var why := await _during_round(func(farm: Node, _ui: BramStallUI) -> String:
		FarmCommands.guest = true
		GameClock.follow(GameClock.elapsed_days, GameClock.seconds_per_day, false)
		GameClock._process(0.0)
		if not farm._torque_game.is_playing():
			return "A guest frame on the same day closed the round."
		GameClock.follow(float(GameClock.get_day_index()), GameClock.seconds_per_day, false)
		GameClock._process(0.0)
		return "")
	GameClock._host_days = days
	GameClock._host_limit = limit
	return why


func test_leaving_mid_round() -> String:
	return await _during_round(func(farm: Node, ui: BramStallUI) -> String:
		farm._rover.global_position += Vector3.RIGHT * 60
		GameState.park_rover(GameState.rover_for(HOST), farm._rover.global_transform)
		ui._process(0.3)
		return "")


func _during_round(cancel: Callable) -> String:
	var saved: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		var stall := Stall.new()
		GameState.player_places[HOST] = [ZonePresence.FARM, 0]
		CoopWalkers.out.clear()
		GameState.park_rover(GameState.rover_for(HOST), Transform3D(Basis.IDENTITY, bay))
		farm._rover.global_position = bay
		_parts(GameState, HOST)
		_owned(GameState, HOST)
		RoverController.input_blocked = false
		var ui: BramStallUI = farm._stall
		if not ui.open() or not stall._press(ui, "bench") or not stall._press(ui, "calibrate"):
			return "Cannot open board round."
		if not farm._torque_game.is_playing() or ui.sheet.visible:
			return "Round did not take focus."
		var why: String = cancel.call(farm, ui)
		if why != "":
			return why
		if ui.visible or farm._torque_game.is_playing() or RoverController.input_blocked or GameState.built_rides[HOST][T][0] != 0:
			return "The round did not close and release input with the grade unchanged."
		return "")
	CoopWalkers.out = saved
	return result


func test_host_riding() -> String:
	return preload("res://tests/test_earn_tractor.gd").new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		for kind: String in ["board", "scooter", E]:
			GameState._give_ride(HOST, kind)
		_owned(GameState, HOST)
		var bar: FarmToolbar = farm._toolbar
		bar.sync(false)
		var area := Rect2(0, 0, 640, 576)
		var reasons: Dictionary[FarmTools.Tool, String] = {}
		bar.present(area, "", reasons)
		var keys := preload("res://tests/test_toolbar.gd").new()
		var zero: InputEventKey = keys._key(KEY_0)
		if FarmToolbar.ride_hint() != "Wheel or click" or bar.size.x * bar.scale.x > area.size.x or bar.switch(zero, area, false):
			return "Overflow or stole the fuel gauge key."
		var before: Dictionary = KeyBindings._changes[KeyBindings.Kind.KEY]
		KeyBindings._change_to(KeyBindings.Kind.KEY, {&"calibrate_fuel_gauge": keys._key(KEY_F8)})
		var picked: bool = FarmToolbar.ride_hint().ends_with("Trail board: 0") and bar.switch(zero, area, false) and bar.tools.picked() == 10
		KeyBindings._change_to(KeyBindings.Kind.KEY, before)
		if not picked:
			return "A free zero missed slot 10."
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		var at: Vector2 = bar.get_global_transform() * bar.slot_rect(bar._slots.find(FarmTools.Tool.TRAIL)).get_center()
		bar.tools.pick(FarmTools.Tool.HANDS)
		if not bar.switch(keys._wheel(MOUSE_BUTTON_LEFT, at), area, false) or bar.tools.picked() != FarmTools.Tool.TRAIL:
			return "A click missed the board."
		# Back from the hands, every tool comes round once: the shovel, the trail board and so on.
		var back: Array = bar._slots.duplicate()
		back.reverse()
		if back.slice(0, 2) != [FarmTools.Tool.SHOVEL, FarmTools.Tool.TRAIL]:
			return "The shovel comes last, after the trail board: %s." % [bar._slots]
		for pad: bool in [true, false]:
			bar.tools.pick(FarmTools.Tool.HANDS)
			var seen: Array = []
			for i: int in back.size():
				stick.axis_value = 0.0
				bar.switch(stick, area, false)
				stick.axis_value = -0.9
				if not bar.switch(stick if pad else keys._wheel(MOUSE_BUTTON_WHEEL_UP, area.get_center()), area, false):
					return "A step back was not taken."
				seen.append(bar.tools.picked())
			if seen != back:
				return "Pad or wheel missed a tool: %s, not %s." % [seen, back]
		CoopWalkers.toggle_ride(HOST, T)
		var walker: Walker = farm._walkers._own
		var road: FirstWheels = CoopWalkers.roads[HOST]
		for expected: float in [9.5, 10.5, 4.0]:
			road.next_ms = Time.get_ticks_msec() + 60000
			road.path = expected == 10.5
			if expected == 4.0:
				GameState.drain_ride(HOST, 1600.0, T)
			walker.walk(Vector3.FORWARD, 1.2)
			if not is_equal_approx(absf(walker.velocity.z), expected):
				return "Wrong speed at %s." % expected
		return "")


func test_next_part() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		_parts(GameState, HOST)
		var shown: Array[Dictionary] = []
		var row: Dictionary = WhatNow._trail(GameState, HOST, shown)
		if row.get("place") != "bram_bay" or row.text != "Build your trail board":
			return "No build row."
		GameState.quest_state.erase("to_the_click")
		row = WhatNow._trail(GameState, HOST, shown)
		if row.get("id") != "trail/motor" or WhatNow._done(GameState, HOST, row):
			return "Missing due nuts."
		shown.append({"id": "to_the_click/torque"})
		if not WhatNow._trail(GameState, HOST, shown).is_empty():
			return "Duplicate quest."
		shown.clear()
		GameState.wheel_meters = 0.0
		GameState.action_counts[HOST].mine_fissure.count = 7
		if WhatNow._trail(GameState, HOST, shown).get("id") != "trail/crystal":
			return "No crystal row."
		GameState.player_quest_state[HOST].brams_ore_run = preload("res://tests/test_quest_guide.gd").new()._entry()
		if WhatNow._trail(GameState, HOST, shown).get("id") != "trail/deck":
			return "Open Ore Run missed."
		for id: StringName in GameState.FISSURES:
			GameState.mined_fissures[id] = GameClock.get_day_index()
		if not WhatNow._trail(GameState, HOST, shown).is_empty():
			return "Led to a spent fissure."
		_parts(GameState, HOST)
		if not WhatNow._done(GameState, HOST, row) or FarmCommands.execute(HOST, BUILD, [T]) != "":
			return "A finished part stayed."
		return "" if WhatNow._trail(GameState, HOST, shown).is_empty() else "Asked to calibrate.")


func test_join_and_load_are_quiet() -> String:
	return await Stall.new()._at_stall(func(ui: BramStallUI) -> String:
		var got: Array[String] = []
		var quiet: Array[String] = []
		var watch := BuiltWheels.Watch.new(got.append, quiet.append)
		ui.add_child(watch)
		var remote := Saves.new()._make_state()
		remote.action_counts[HOST] = {"mine_fissure": {"count": 7, "xp": 0}}
		var bytes: PackedByteArray = FarmSync.capture(remote)
		var open: bool = SaveGame.farm_open
		FarmCommands.guest = true
		var why: String = FarmSync.join(bytes)
		FarmCommands.guest = false
		SaveGame.farm_open = open
		remote.free()
		await ui.get_tree().process_frame
		if why != "" or not got.is_empty() or not quiet.is_empty():
			return "Join announced old parts: " + why
		GameState.mine_fissure(&"FissureA", HOST)
		await ui.get_tree().process_frame
		if got.size() != 1 or "Drive crystal earned" not in got[0] or not quiet.is_empty():
			return "One find showed the wrong news: %s." % [got]
		GameState.farm_loaded.emit()
		GameState.quests_changed.emit()
		await ui.get_tree().process_frame
		return "" if got.size() == 1 and quiet.is_empty() else "Loading repeated a part.")


func test_guest_badge_updates() -> String:
	return preload("res://tests/test_farm_sync.gd").new()._as_guest(func(host: Node, guest: Node, _bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		host.guest_ids["guest"] = PAL
		host.next_player_number = 3
		_owned(host, PAL)
		host.drain_ride(PAL, 15.0, T)
		var bytes: PackedByteArray = FarmSync.capture(host)
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		FarmCommands.guest = true
		if FarmSync.join(bytes, guest) != "" or guest.built_rides[PAL][T][1] != 15.0:
			return "Join lost exact meters."
		var heard: Array[int] = []
		guest.built_rides_changed.connect(func() -> void: heard.append(guest.ride_percent(PAL, T)))
		FarmCommands.guest = false
		host.drain_ride(PAL, 144.0, T)
		if marks.built_rides != FarmSync.marks_of(FarmSync.snapshot(host)).built_rides:
			return "Sent a change before the badge moved."
		host.drain_ride(PAL, 1.0, T)
		var taken: Dictionary = FarmSync.snapshot(host)
		var part: PackedByteArray = FarmSync.part(taken, FarmSync.marks_of(taken), marks, [], host)
		FarmCommands.guest = true
		var why: String = FarmSync.update_part(part, guest)
		return "" if why == "" and guest.built_rides[PAL][T][1] == 160.0 and heard == [90] else "Wrong guest charge: %s %s" % [why, heard])
