extends RefCounted

const Stall := preload("res://tests/test_bram_stall.gd")
const Saves := preload("res://tests/test_save_state.gd")
const ME := "player_1"
const FRIEND := "player_2"


func test_dials() -> String:
	for world: int in 500:
		var readings: Array[Vector2i] = FirstWheels.wheels(world, ME)
		var gaps: Array[int] = []
		var right: int = 0
		var big: int = 0
		for dial: Vector2i in readings:
			gaps.append(dial.y - dial.x)
			if FirstWheels.hint(dial) == "":
				right += 1
			elif FirstWheels.hint(dial) == FirstWheels.BIG:
				big += 1
				if dial.x <= 35:
					return "The high wheel is not bigger."
		gaps.sort()
		if right != 1 or big != 1 or gaps[3] < 2 * gaps[2] or readings != FirstWheels.wheels(world, ME):
			return "Bad dials for seed %d." % world
	return ""


func test_two_presses_hour_night_and_board() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		if not stall._press(ui, "deck") or not ui.message.has_focus():
			return "Opening the deck should focus the question."
		var dials: Array[Vector2i] = FirstWheels.wheels(GameState.world_seed, ME)
		var right: int = 0
		var wrong: int = 0
		for i: int in 4:
			if FirstWheels.hint(dials[i]) == "":
				right = i
			else:
				wrong = i
		var before: float = GameClock.elapsed_days
		if not stall._press(ui, "wheel%d" % wrong) or ui.message.text != "A wrong pick costs an hour." or GameClock.elapsed_days != before:
			return "Missing confirmation."
		if not stall._press(ui, "wheel%d" % wrong) or not is_equal_approx((GameClock.elapsed_days - before) * 1440, 60.0) or GameState.rides.has(ME):
			return "Wrong wheel must cost exactly one hour."
		ui.close()
		ui.open()
		if not stall._press(ui, "deck") or ui.message.text != FirstWheels.hint(dials[wrong]):
			return "Paid hint vanished."
		var held: bool = GameClock.morning_waits
		GameClock.morning_waits = true
		GameClock.elapsed_days = 0.99
		var late: String = GameState.check_board_wheel(wrong, ME)
		GameClock.morning_waits = held
		if late != GameState.NO_TIME_TONIGHT or GameClock.elapsed_days != 0.99 or GameState.rides.has(ME):
			return "The night refusal cost something."
		if not stall._press(ui, "wheel%d" % right) or not stall._press(ui, "wheel%d" % right):
			return "Could not choose the right wheel."
		return "" if FirstWheels.owns(GameState.rides, ME, "board") and ui.message.text == FirstWheels.FIXED else "Missing board or reply.")


func test_wheels_fit() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		stall._press(ui, "deck")
		return await stall.check_layout(ui))


func test_host_sells_only_to_ready_guest_here_once() -> String:
	return await Stall.new()._at_stall(func(_ui: BramStallUI) -> String:
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[FRIEND] = [bay.x, 0.0, bay.z, 0.0, 0.0]
		if FarmCommands.execute(FRIEND, &"buy_scooter", []) != "Needs Driving 3":
			return "Missing level check."
		GameState.add_skill_xp(FRIEND, "driving", GameState.xp_for_level(3))
		GameState.credits = 79
		if FarmCommands.execute(FRIEND, &"buy_scooter", []) == "" or GameState.credits != 79:
			return "Short wallet paid."
		GameState.credits = 200
		CoopWalkers.out[FRIEND][0] += 60.0
		if FarmCommands.execute(FRIEND, &"buy_scooter", []) == "" or FarmCommands.execute(FRIEND, &"check_board_wheel", [0]) == "":
			return "Distant guest used the stall."
		CoopWalkers.out[FRIEND][0] = bay.x
		if FarmCommands.execute(FRIEND, &"buy_scooter", []) != "" or FarmCommands.execute(FRIEND, &"buy_scooter", []) == "":
			return "Guest must be able to buy once."
		return "" if GameState.credits == 120 and GameState.rides[FRIEND].owned == ["scooter"] and not GameState.rides.has(ME) else "Wrong wallet or owner.")


func test_save_old_farm_bad_data_and_forgetting() -> String:
	var farm := Saves.new()._make_state()
	var old: Dictionary = farm.farm_to_dict()
	old.erase("rides")
	old.erase("_ride_m_left")
	farm.guest_ids["guest"] = FRIEND
	farm.next_player_number = 3
	farm._give_ride(FRIEND, "board")
	farm._give_ride(FRIEND, "scooter")
	farm.add_ride_distance(71.5, FRIEND)
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var ok: bool = farm.farm_from_dict(old) == "" and farm.rides.is_empty() and farm._ride_m_left.is_empty()
	ok = ok and farm.farm_from_dict(saved) == "" and farm.rides == saved.rides and farm._ride_m_left.get(FRIEND) == 21.5
	for change: Dictionary in [{"owned": ["board", "board"]}, {"owned": ["car"]}, {"day": -1}, {"xp": 1.5}, {"xp": 31}]:
		var bad: Dictionary = saved.duplicate(true)
		bad.rides[FRIEND].merge(change, true)
		ok = ok and farm.farm_dict_problem(bad) != ""
	farm._forget_a_guest([ME] as Array[String])
	ok = ok and farm.rides.is_empty() and farm._ride_m_left.is_empty()
	farm.free()
	return "" if ok else "Ride save, validation or cleanup failed."


func test_daily_driving_cap() -> String:
	var farm := Saves.new()._make_state()
	var day: float = GameClock.elapsed_days
	farm._give_ride(ME, "board")
	farm.add_ride_distance(1599.0, ME)
	farm.add_ride_distance(51.0, ME)
	var ok: bool = farm.skill_xp("driving", ME) == 30 and farm.rides[ME].xp == 30
	GameClock.elapsed_days += 1.0
	farm.add_ride_distance(49.0, ME)
	ok = ok and farm.skill_xp("driving", ME) == 30 and farm.rides[ME].xp == 30
	farm.add_ride_distance(1.0, ME)
	ok = ok and farm.skill_xp("driving", ME) == 31 and farm.rides[ME].xp == 1
	GameClock.elapsed_days = day
	farm.free()
	return "" if ok else "Driving cap or next day carry failed."


const Network := preload("res://tests/test_coop_walkers.gd")
const Tractor := preload("res://tests/test_earn_tractor.gd")
const Toolbar := preload("res://tests/test_toolbar.gd")


func test_tag_requires_ownership_and_speed_budget() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	w.stand(FRIEND, Vector3.ZERO, 0)
	var fast: Array = [1.0, 0.0, 0.0, 0.0, 10.0, "@scooter"]
	w._on_walked(FRIEND, fast, 100)
	if w.rolling.has(FRIEND) or w.out[FRIEND][0] != 0.0:
		return net._end_with("Host believed a borrowed tag.")
	w._on_walked(FRIEND, net._pose(1.0) + ["@scooter"], 200)
	if w.rolling.has(FRIEND) or w.out[FRIEND][0] != 1.0:
		return net._end_with("An unowned tag at walking speed must be stripped.")
	w.farm._give_ride(FRIEND, "scooter")
	w._on_walked(FRIEND, [2.0, 0.0, 0.0, 0.0, 10.0], 300)
	w._on_walked(FRIEND, [3.0, 0.0, 0.0, 0.0, 12.0, "@scooter"], 400)
	if w.out[FRIEND][0] != 1.0:
		return net._end_with("Host accepted a fast walker or 12 m/s scooter.")
	w._reach[FRIEND] = [0.0, 400]
	fast[0] = 11.0
	w._on_walked(FRIEND, fast, 1400)
	if w.out[FRIEND][0] != 1.0:
		return net._end_with("Time on foot refilled at riding speed.")
	fast[0] = 10.0
	w._on_walked(FRIEND, fast, 1400)
	fast[0] = 20.0
	w._on_walked(FRIEND, fast, 2400)
	if w.out[FRIEND][0] != 20.0 or w._tagged(FRIEND, w.out[FRIEND]) != fast:
		return net._end_with("Owned scooter needs the faster refill and tag.")
	w._on_walked(FRIEND, net._pose(20.0) + ["@finder"], 2500)
	if not w.finders.has(FRIEND) or w.rolling.has(FRIEND) or w.is_shape(fast + ["@finder"]):
		return net._end_with("Finder and scooter shared one pose.")
	for room: String in ["town", "mine"]:
		w.stand(FRIEND, Vector3.ZERO)
		if room == "town":
			w.in_area[FRIEND] = {"area": "town"}
		else:
			w.in_zone[FRIEND] = {"zone": "mine"}
		fast[0] = 1.0
		w._on_walked(FRIEND, fast)
		if w.rolling.has(FRIEND):
			return net._end_with("Riding in " + room)
		w.in_area.clear()
		w.in_zone.clear()
	return net._end_with("")


func test_guest_keeps_own_ride() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	w.session.commands.guest = true
	w.stand(ME, Vector3.ZERO)
	w._set_ride(ME, "board")
	w._on_told({ME: net._pose(0.0) + ["@finder"], FRIEND: [1.0, 0.0, 0.0, 0.0, 10.0, "@scooter"]})
	var ok: bool = w.rolling.get(ME) == "board" and w.rolling.get(FRIEND) == "scooter" and w.out[FRIEND].size() == 5
	w._on_told({ME: net._pose(0.0)})
	return net._end_with("" if ok and not w.rolling.has(FRIEND) else "Guest lost their pick or kept a missing rider.")


func test_boarding_tractor_steps_off() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	w.farm.tractor_job = GameState.TRACTOR_JOB_DONE
	w.stand(ME, Vector3.RIGHT)
	w.farm._give_ride(ME, "board")
	w.toggle_ride(ME, "board")
	var ok: bool = w.rolling.has(ME) and w.get_in(ME) == "" and not w.rolling.has(ME)
	return net._end_with("" if ok else "Boarding a tractor must put the board away.")


func test_step_off_for_hands_and_travel() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	var ways: Dictionary = {
		"passenger": w.went_riding.bind("rover_2"), "inside": w.went_in,
		"tunnel": w._put_in_zone.bind(ME, ZoneDepth.ZONE, 1, net._pose(0.0)),
		"mine": w._put_in_zone.bind(ME, MineDepth.ZONE, 1, net._pose(0.0)),
		"town": w.enter_area.bind(ME, MaybeShed.ID), "dome": w.went_in,
		"moon": w.moon_moved.bind(w.moon_rooms().keys()[0], Vector3.ZERO, 0.0, 0.0),
		"fishing": w.fishing_pose.bind(ME, "cast"), "foraging": w.mining_pose.bind(ME, "forage", "", "pick"),
		"mining": w.mining_pose.bind(ME, "mine", "", "ready"), "drinking": w.coffee_paid.bind(ME),
		"petting": w.pet_pose.bind(ME, "curlyhair", "lean"), "taming": w.pet_pose.bind(ME, "curlyhair", "meet"),
		"finder": w.take_finder.bind(ME), "prune": w._on_rover_place, "load": w.forget,
	}
	for way: String in ways:
		w.forget()
		w.stand(ME, Vector3.ZERO)
		w._set_ride(ME, "board")
		ways[way].call()
		if w.rolling.has(ME):
			return net._end_with("Did not step off for " + way)
	return net._end_with("")


func test_speeds_slope_paving_and_surface_cost() -> String:
	if FirstWheels.SPEEDS.trail != {"path": 10.5, "open": 9.5, "limit": 11.5}:
		return "Wrong trail speeds."
	var road := FirstWheels.new()
	var open := Vector2(-103, 71)
	var pad: Dictionary = {Terrain.cell_at(open): StonePieces.PAD}
	road.sample(open, {}, 0)
	if road.path or road.sample(open, pad, 200) or road.sample(open, pad, 399) or not road.sample(open, pad, 400):
		return "The path edge must hold for 0.2 s."
	for kind: String in ["board", "scooter"]:
		var top: float = 8.5 if kind == "board" else 10.0
		road.pace = 0.0
		if not is_equal_approx(road.coast(kind, 1.0, 0.0, 0.6), top / 2.0) or road.coast(kind, 1.0, 12.0, 0.6) != top:
			return "Wrong acceleration on " + kind
		if FirstWheels.speed(kind, true, 35.0) != top * 0.5 or FirstWheels.speed(kind, true, 23.5) != top * 0.75 or FirstWheels.speed(kind, true, -40.0) != top:
			return "Wrong slope on " + kind
		if FirstWheels.speed(kind, false, 0.0) != (5.0 if kind == "board" else 6.0) or road.coast(kind, 0.0, 0.0, 0.7) > 0.001:
			return "Wrong open speed or braking."
	var start: int = Time.get_ticks_usec()
	for i: int in 2000:
		FirstWheels.smooth(Vector2(i % 200 - 100, i % 177 - 88), GameState.stone_pieces)
	print("First wheels surface: %.2f us per sample" % ((Time.get_ticks_usec() - start) / 2000.0))
	return ""


func test_ride_distance_only_on_path_and_never_walking() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	w.farm._give_ride(ME, "board")
	w.stand(ME, Vector3.ZERO)
	w._set_ride(ME, "board")
	var open := Vector3(-103, 0, 71)
	w._count_walk(ME, open + Vector3.RIGHT * 50.0, open)
	var ok: bool = w.farm.skill_xp("driving", ME) == 0
	w.roads[ME].next_ms = -1
	w.farm.stone_pieces[Terrain.cell_at(Vector2.ZERO)] = StonePieces.PAD
	w._count_walk(ME, Vector3.RIGHT * 50.0, Vector3.ZERO)
	ok = ok and w.farm.skill_xp("driving", ME) == 1 and not w.farm._walk_m_left.has(ME)
	return net._end_with("" if ok else "Wrong riding or walking XP.")


func test_toolbar_keys_stick_interact_panel_talk_run_meal_and_water() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var bar: FarmToolbar = farm._toolbar
		var keys := Toolbar.new()
		var world := Rect2(0, 0, 960, 720)
		bar.sync(false)
		for code: Key in [KEY_7, KEY_8]:
			GameState._give_ride(ME, "board" if code == KEY_7 else "scooter")
			bar.sync(false)
			var key: InputEventKey = keys._key(code)
			if bar.switch(key, world, true) or not key.is_action("buy_%d" % (code - KEY_0)):
				return "Bram lost a shop key."
			if not bar.switch(key, world, false) or bar.tools.picked() != code - KEY_0 or CoopWalkers.rolling.has(ME):
				return "Picking must not mount."
			if not farm._use_tool({}) or not CoopWalkers.rolling.has(ME):
				return "Interact did not mount."
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_RIGHT_X
		for number: int in [7, 8]:
			stick.axis_value = -0.9 if number == 7 else 0.9
			if not bar.switch(stick, world, false) or bar.tools.picked() != number or CoopWalkers.rolling.has(ME):
				return "Stick missed a slot or switching kept rolling."
			stick.axis_value = 0.0
			bar.switch(stick, world, false)
		farm._use_tool({})
		var walker: Walker = farm._walkers._own
		var saved: Dictionary = MealBuffs._active.duplicate(true)
		MealBuffs.apply(ME, MealBuffs.MOVE_SPEED, 0.15, 60)
		Input.action_press(&"walk_run")
		GameState.stone_pieces[Terrain.cell_at(Vector2(-18, 0))] = StonePieces.PAD
		walker.walk(Vector3.FORWARD, 1.2)
		Input.action_release(&"walk_run")
		MealBuffs._active = saved
		if walker.running or not is_equal_approx(absf(walker.velocity.z), 10.0):
			return "Run or meal changed scooter speed."
		var talk := {"action": &"interact", "at": Vector3.ZERO, "verb": "Talk"}
		if farm._use_tool(talk) or CoopWalkers.rolling.has(ME):
			return "Talk must win."
		farm._use_tool({})
		RoverController.input_blocked = true
		walker._physics_process(0.016)
		RoverController.input_blocked = false
		if CoopWalkers.rolling.has(ME):
			return "Screen kept riding."
		farm._use_tool({})
		walker.global_position = Vector3(63, 1.3, 10)
		walker.walk(Vector3.ZERO, 0.016)
		CoopWalkers.moved(walker.global_position, 0.0, 0.0)
		farm._use_tool({})
		if CoopWalkers.rolling.has(ME) or CoopWalkers.ride_problem(ME) == "":
			return "Wading must step off and prevent mounting."
		bar.sync(true)
		return "" if not bar.tools.slots.has(7) and not bar.tools.slots.has(8) else "Rides appeared in rover.")


func test_only_a_new_ride_is_news() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(_farm: Node) -> String:
		GameState._give_ride(ME, "board")
		for driving: bool in [true, false]:
			var tools := FarmTools.new()
			if not tools.refresh(driving).is_empty() or tools.refresh(false).has(FarmTools.Tool.BOARD):
				return "An old board was announced. First look driving: %s" % driving
			if not tools.slots.has(FarmTools.Tool.BOARD):
				return "The board has no slot."
			if driving:
				continue
			GameState._give_ride(ME, "scooter")
			var news: Array[FarmTools.Tool] = tools.refresh(false)
			if news.size() != 1 or news[0] != FarmTools.Tool.SCOOTER:
				return "A new scooter was not announced."
		return "")


func test_a_screen_stops_the_ride_with_the_walker_paused() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var bar: FarmToolbar = farm._toolbar
		GameState._give_ride(ME, "board")
		bar.sync(false)
		bar.tools.pick(FarmTools.Tool.BOARD)
		farm._use_tool({})
		if not CoopWalkers.rolling.has(ME):
			return "Did not mount."
		bar._process(0.016)
		if not CoopWalkers.rolling.has(ME):
			return "Stepped off with no screen open."
		RoverController.input_blocked = true
		bar._process(0.016)
		RoverController.input_blocked = false
		return "The toolbar kept the ride going." if CoopWalkers.rolling.has(ME) else "")


func test_friend_pose_deck_contact_turning_and_pack() -> String:
	var figures := FarmWalkers.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(figures)
	var why: String = ""
	for kind: String in ["board", "scooter"]:
		CoopWalkers._set_ride(FRIEND, kind)
		figures._show_friend(FRIEND, [0.0, 0.0, 0.0, 0.0, 8.0], 0.1)
		var model: WalkerModel = figures._friends[FRIEND]
		model._process(0.1)
		if model._wheels.size() != (4 if kind == "board" else 2) or is_zero_approx(model._wheels[0].rotation.x):
			why = "Missing spinning wheels on " + kind
		model.speed_mps = 4.0
		model._process(0.1)
		for side: int in 2:
			var foot: AABB = model._legs[side].global_transform * model._soles[side]
			if absf(foot.position.y - (0.30 if kind == "board" else 0.20)) > 0.01:
				why = "Foot off %s at %s." % [kind, foot.position]
			if kind == "scooter":
				var grip := Vector3(-0.35 if side == 0 else 0.35, 1.085, -0.485)
				if model._hands[side].global_position.distance_to(grip) > 0.07:
					why = "Hand off grip at %s." % model._hands[side].global_position
		CoopWalkers.step_off(FRIEND)
		model.show_gear(FRIEND)
		if not model._ride_slot.visible or model._ride_slot.position.z <= 0.0:
			why = "No ride on the pack."
		CoopWalkers.take_finder(FRIEND)
		model.show_gear(FRIEND)
		if model._ride_slot.visible:
			why = "Finder needs the pack."
		CoopWalkers.finders.erase(FRIEND)
	CoopWalkers.last_ride.erase(FRIEND)
	figures.free()
	return why


func test_wheel_sound_follows_a_friend() -> String:
	var suite := preload("res://tests/test_farm_sounds.gd").new()
	return await suite._on_farm(func(_farm: Node, sounds: FarmSounds) -> String:
		var ear: Vector3 = sounds._ear()
		CoopWalkers.out[FRIEND] = [ear.x, ear.y, ear.z, 0.0, 6.0]
		CoopWalkers._set_ride(FRIEND, "board")
		suite._step(sounds, 0.5)
		var pitch: float = sounds._wheels.pitch_scale
		var ok: bool = sounds._wheels.playing and sounds._wheels.volume_db < FarmSounds.ROLL_DB
		CoopWalkers._set_ride(FRIEND, "scooter")
		suite._step(sounds, 0.5)
		ok = ok and sounds._wheels.pitch_scale > pitch
		CoopWalkers.out[FRIEND][0] += 50.0
		suite._step(sounds, 1.0)
		CoopWalkers.step_off(FRIEND)
		CoopWalkers.last_ride.erase(FRIEND)
		CoopWalkers.out.erase(FRIEND)
		return "" if ok and not sounds._wheels.playing else "Friend's wheels missed pitch, volume or distance.")
