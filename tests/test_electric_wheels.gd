extends RefCounted

const Stall := preload("res://tests/test_bram_stall.gd")
const Network := preload("res://tests/test_coop_walkers.gd")
const HOST := "player_1"
const FRIEND := "player_2"
const E := "electric"
const BUY := &"buy_electric_scooter"
const REPLY := "Battery's full, Doc. She sips from the wall every night."


func test_two_buyers_on_foot() -> String:
	return await Stall.new()._at_stall(func(ui: BramStallUI) -> String:
		var bay: Vector3 = BramBay.pose().origin
		GameState.park_rover(GameState.rover_for(HOST), Transform3D(Basis.IDENTITY, bay + Vector3.RIGHT * 60))
		for who: String in [HOST, FRIEND]:
			CoopWalkers.out[who] = [bay.x, 0.0, bay.z, 0.0, 0.0]
			GameState.add_skill_xp(who, "driving", GameState.xp_for_level(4))
			GameState._give_ride(who, "board")
		ui.refresh()
		if not ui._shown.filter(func(row: Dictionary) -> bool: return row.id == E).is_empty():
			return "Electric shown before the kick scooter."
		GameState.add_skill_xp(HOST, "driving", GameState.xp_for_level(5))
		if FarmCommands.execute(HOST, BUY, []) == "":
			return "Skipped the kick scooter."
		for who: String in [HOST, FRIEND]:
			GameState._give_ride(who, "scooter")
		if FarmCommands.execute(FRIEND, BUY, []) != "Needs Driving 5":
			return "Level 4 bought it."
		GameState.add_skill_xp(FRIEND, "driving", GameState.xp_for_level(5))
		GameState.credits = 239
		if FarmCommands.execute(FRIEND, BUY, []) != "Short on credits." or GameState.credits != 239:
			return "Bought too cheaply."
		GameState.credits = 240
		CoopWalkers.out[FRIEND][0] += 60
		if FarmCommands.execute(FRIEND, BUY, []) == "":
			return "Distant sale."
		CoopWalkers.out[FRIEND][0] = bay.x
		if FarmCommands.execute(FRIEND, BUY, []) != "" or FarmCommands.execute(HOST, BUY, []) != "Short on credits.":
			return "Two buyers spent the same money or the walker needed a rover."
		if GameState.credits != 0 or GameState.rides[HOST].owned != ["board", "scooter"]:
			return "Wrong price or buyer."
		GameState.credits = 500
		return "" if FarmCommands.execute(FRIEND, BUY, []) != "" and GameState.credits == 500 and GameState.rides[FRIEND].owned == ["board", "scooter", E] else "Duplicate sale or lost ride.")


func test_unanswered_sale() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		GameState._give_ride(HOST, "scooter")
		ui.refresh()
		if ui._shown.back().why != "Needs Driving 5" or stall._press(ui, E):
			return "Missing level note."
		GameState.add_skill_xp(HOST, "driving", GameState.xp_for_level(5))
		ui.refresh()
		var problem: String = await stall.check_layout(ui)
		if problem != "":
			return problem
		return await stall._as_guest(func() -> String:
			for answer: String in ["Short on credits.", "", "lost"]:
				if not stall._press(ui, E) or ui.armed != E or ui.busy or not stall._lose(ui, E):
					return "Need two presses and a lock."
				GameState.credits -= 10
				ui.refresh()
				if not ui._uncertain.has(E) or stall._press(ui, E):
					return "A friend's spending unlocked an unanswered purchase."
				if answer == "lost":
					GameState._give_ride(HOST, E)
					ui.refresh()
					return "" if not ui._unknown.has(E) and not ui._uncertain.has(E) and ui._shown.back().id != E else "Stale sale."
				CoopSession.late_answer.emit(BUY, [], answer)
				CoopSession.late_answer.emit(BUY, [], "Duplicate")
				if ui.hint != (REPLY if answer == "" else answer) or ui._uncertain.has(E):
					return "Wrong late reply."
			return "No lost reply."))


func test_save_charge() -> String:
	var farm := preload("res://tests/test_save_state.gd").new()._make_state()
	farm.guest_ids["guest"] = FRIEND
	farm.next_player_number = 3
	farm._give_ride(FRIEND, "board")
	farm._give_ride(FRIEND, "scooter")
	var old: Dictionary = farm.farm_to_dict().duplicate(true)
	old.erase("ride_used")
	farm._give_ride(FRIEND, E)
	farm.drain_ride(FRIEND, 77.5)
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var ok: bool = farm.farm_from_dict(old) == "" and farm.ride_used.is_empty() and farm.rides[FRIEND].owned == ["board", "scooter"]
	ok = ok and farm.farm_from_dict(saved) == "" and farm.ride_used.get(FRIEND) == 77.5
	for used: Dictionary in [{HOST: 1.0}, {"unknown": 1.0}, {FRIEND: -0.1}, {FRIEND: 2000.1}, {FRIEND: 2}, {FRIEND: NAN}]:
		ok = ok and farm.farm_dict_problem(saved.merged({"ride_used": used}, true)) != ""
	for ids: Array in [[E, E], ["board", "scooter", E, "car"]]:
		var bad: Dictionary = saved.duplicate(true)
		bad.rides[FRIEND].owned = ids
		ok = ok and farm.farm_dict_problem(bad) != ""
	farm._forget_a_guest([HOST] as Array[String])
	ok = ok and farm.rides.is_empty() and farm.ride_used.is_empty()
	farm.free()
	return "" if ok else "Old or invalid save, charge round trip or forgetting failed."


func test_overnight_charge() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	var readings: Array[int] = []
	w.farm.ride_charge_changed.connect(func() -> void: readings.append(w.farm.ride_percent(HOST)))
	w.stand(HOST, Vector3.ZERO)
	for kind: String in ["board", "scooter", E]:
		w.farm._give_ride(HOST, kind)
		w._set_ride(HOST, kind)
		if kind != E:
			w._count_walk(HOST, Vector3.RIGHT, Vector3.ZERO)
	if w.farm.ride_charge(HOST) != 1.0:
		return net._end_with("Other rides drained the pack.")
	var open := Vector3(-103, 0, 71)
	w._count_walk(HOST, open + Vector3.RIGHT * 99, open)
	w.roads[HOST].next_ms = -1
	w.farm.stone_pieces[Terrain.cell_at(Vector2.ZERO)] = StonePieces.PAD
	for step: int in 19:
		w._count_walk(HOST, Vector3.RIGHT * 100, Vector3.ZERO)
	if w.farm.ride_used.get(HOST) != 1999.0 or w.farm.ride_percent(HOST) != 10 or w.farm.rides[HOST].xp != 30:
		return net._end_with("Lost distance, rounded down or wrong XP cap.")
	for step: int in 2:
		w._count_walk(HOST, Vector3.RIGHT, Vector3.ZERO)
	if w.farm.ride_used[HOST] != 2000.0 or readings != range(90, -1, -10):
		return net._end_with("Wrong empty distance or signals: %s" % [readings])
	w.farm._give_ride(FRIEND, E)
	w.farm.drain_ride(FRIEND, 500.0)
	w.farm._on_day_started(2)
	return net._end_with("" if w.farm.ride_used.is_empty() and readings.back() == 100 else "Overnight fill missed a rider.")


func test_host_limits_and_empty_grace() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	w.stand(FRIEND, Vector3.ZERO, 0)
	var fast: Array = [1.0, 0.0, 0.0, 0.0, 13.0, "@electric"]
	w._on_walked(FRIEND, fast, 100)
	if w.rolling.has(FRIEND) or w.out[FRIEND][0] != 0.0:
		return net._end_with("Unowned tag.")
	for kind: String in ["board", "scooter", E]:
		w.farm._give_ride(FRIEND, kind)
	w._on_walked(FRIEND, [1.0, 0.0, 0.0, 0.0, 15.0, "@electric"], 200)
	w._on_walked(FRIEND, [2.0, 0.0, 0.0, 0.0, 11.0, "@board"], 300)
	if w.out[FRIEND][0] != 0.0:
		return net._end_with("Fast board or electric.")
	w._on_walked(FRIEND, net._pose(0.0) + ["@board"], 400)
	w._reach[FRIEND] = [0.0, 400]
	fast[0] = 10.0
	w._on_walked(FRIEND, fast, 1400)
	if w.out[FRIEND][0] != 0.0 or w.rolling.get(FRIEND) != "board":
		return net._end_with("Changing rides earned a faster refill.")
	fast[0] = 9.5
	w._on_walked(FRIEND, fast, 1400)
	w.farm.ride_used[FRIEND] = 1999.0
	fast[0] = 10.5
	w._on_walked(FRIEND, fast, 1600)
	fast[0] = 11.5
	w._on_walked(FRIEND, fast, 1800)
	if w.out[FRIEND][0] != 11.5 or w.farm.ride_charge(FRIEND) != 0.0 or w.rolling.get(FRIEND) != E:
		return net._end_with("Guest snapped back before hearing the battery was flat.")
	fast[0] = 12.5
	w._on_walked(FRIEND, fast, 6600)
	if w.out[FRIEND][0] != 11.5:
		return net._end_with("Still allowed 13 m/s five seconds after empty.")
	w.farm._on_day_started(2)
	if w._flat_until.has(FRIEND):
		return net._end_with("Overnight charge kept the old grace time.")
	w._count_walk(FRIEND, Vector3.RIGHT * 155, Vector3.ZERO)
	w.session.player_left.emit(FRIEND)
	if w.rolling.has(FRIEND) or w.out.has(FRIEND) or w._flat_until.has(FRIEND) or w.last_ride.has(FRIEND):
		return net._end_with("Guest ride survived leaving.")
	w.stand(FRIEND, Vector3.ZERO)
	if w.rolling.has(FRIEND) or w.farm.ride_used.get(FRIEND) != 155.0:
		return net._end_with("Rejoining changed charge or mounted.")
	for room: String in ["town", "mine"]:
		if room == "town":
			w.in_area[FRIEND] = {"area": room}
		else:
			w.in_zone[FRIEND] = {"zone": room}
		w._on_walked(FRIEND, net._pose(1.0) + ["@electric"])
		if w.rolling.has(FRIEND):
			return net._end_with("Riding in " + room)
		w.in_area.clear()
		w.in_zone.clear()
	w._set_ride(FRIEND, E)
	w.session.lost.emit()
	if not w.rolling.is_empty() or not w.last_ride.is_empty():
		return net._end_with("Still riding after the host left.")
	return net._end_with("")


## A guest who owns the electric, standing on the farm at time 0.
func _rider(net: RefCounted) -> Node:
	var w: Node = net._walkers(net._session())
	w.stand(FRIEND, Vector3.ZERO, 0)
	w.farm._give_ride(FRIEND, E)
	return w


func _say(w: Node, x: float, speed: float, tag: String, now: int) -> bool:
	var pose: Array = [x, 0.0, 0.0, 0.0, speed]
	w._on_walked(FRIEND, pose + [tag] if tag != "" else pose, now)
	return w.out[FRIEND][0] == x


func test_drain_ignores_reported_speed() -> String:
	for speed: float in [0.0, 0.06, 13.0]:
		var net := Network.new()
		var w: Node = _rider(net)
		for step: int in range(1, 21):
			if not _say(w, step * 1.25, speed, "@electric", step * 100):
				return net._end_with("Refused an honest distance.")
		if not is_equal_approx(w.farm.ride_used.get(FRIEND, 0.0), 25.0):
			return net._end_with("25 m at a reported %s m/s drained %s." % [speed, w.farm.ride_used.get(FRIEND)])
		if _say(w, 60.0, 13.0, "@electric", 2100) or not is_equal_approx(w.farm.ride_used[FRIEND], 25.0):
			return net._end_with("A refused pose drained.")
		# The step off pays for its own pose, then walking is free.
		if not _say(w, 26.0, 4.0, "", 2200) or not _say(w, 26.5, 4.0, "", 2300) or not _say(w, 27.0, 4.0, "", 2400):
			return net._end_with("Refused a walk after stepping off.")
		var problem: String = net._end_with("" if is_equal_approx(w.farm.ride_used[FRIEND], 26.0) else "Walking drained: %s" % w.farm.ride_used[FRIEND])
		if problem != "":
			return problem
	return ""


func test_alternating_tags_pay_for_the_distance() -> String:
	var net := Network.new()
	var w: Node = _rider(net)
	for step: int in range(1, 21):
		if not _say(w, step * 1.25, 8.0, "@electric" if step % 2 else "", step * 100):
			return net._end_with("Refused an alternating pose.")
	if not is_equal_approx(w.farm.ride_used.get(FRIEND, 0.0), 25.0):
		return net._end_with("Alternating tags drained %s of 25 m." % w.farm.ride_used.get(FRIEND))
	net._end_with("")
	# Wait on the electric for its faster refill, then spend it on foot.
	net = Network.new()
	w = _rider(net)
	w._reach[FRIEND] = [0.0, 0]
	var x: float = 0.0
	for turn: int in range(1, 11):
		_say(w, x, 0.0, "@electric", turn * 1000 - 990)
		if turn == 5:
			w.take_finder(FRIEND)  # off by a command instead of a pose
			w.finders.erase(FRIEND)
			w._set_ride(FRIEND, E)
		_say(w, x, 0.0, "@electric", turn * 1000 - 20)
		if turn == 7:
			w.step_off(FRIEND)
		_say(w, x, 0.0, "", turn * 1000 - 10)
		if _say(w, x + 13.0, 4.0, "", turn * 1000):
			x += 13.0
		elif _say(w, x + 8.0, 4.0, "", turn * 1000):
			x += 8.0
	return net._end_with("" if x > 50.0 and x <= 90.0 and w.farm.ride_used.get(FRIEND, 0.0) == 0.0 else "Walked %s m in 10 s on the electric's refill." % x)


## Stepping off by a command between two waits does not pass the refill on to the walk.
func test_a_step_off_does_not_keep_the_refill() -> String:
	var net := Network.new()
	var w: Node = _rider(net)
	w._reach[FRIEND] = [0.0, 0]
	_say(w, 0.0, 0.0, "@electric", 10)
	_say(w, 0.0, 0.0, "@electric", 980)
	w.step_off(FRIEND)
	_say(w, 0.0, 0.0, "", 990)
	return net._end_with("Walked 13 m on the electric's refill." if _say(w, 13.0, 4.0, "", 1000) else "")


func test_empty_battery_stays_slow_after_remount_and_rejoin() -> String:
	var net := Network.new()
	var w: Node = _rider(net)
	w.farm.drain_ride(FRIEND, 1999.5)
	if not _say(w, 1.0, 13.0, "@electric", 100) or w.farm.ride_charge(FRIEND) != 0.0 or not _say(w, 2.0, 13.0, "@electric", 200):
		return net._end_with("No grace when the battery ran out.")
	if not _say(w, 2.1, 1.0, "", 300) or _say(w, 3.0, 9.1, "@electric", 400) or not _say(w, 3.0, 8.9, "@electric", 500) or _say(w, 4.0, 9.1, "@electric", 600):
		return net._end_with("Remounting renewed the grace.")
	w.session.player_left.emit(FRIEND)
	w.stand(FRIEND, Vector3.ZERO, 700)
	if _say(w, 1.0, 9.1, "@electric", 800) or not _say(w, 1.0, 8.9, "@electric", 900) or _say(w, 2.0, 9.1, "@electric", 1000):
		return net._end_with("Rejoining renewed the grace.")
	return net._end_with("" if w.rolling.get(FRIEND) == E and w.farm.ride_charge(FRIEND) == 0.0 else "Lost the ride or charged it.")


func test_charge_reaches_guests() -> String:
	return preload("res://tests/test_farm_sync.gd").new()._as_guest(func(host: Node, guest: Node, _bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		host.guest_ids["guest"] = FRIEND
		host.next_player_number = 3
		host._give_ride(FRIEND, E)
		host.drain_ride(FRIEND, 500.0)
		var bytes: PackedByteArray = FarmSync.capture(host)
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		FarmCommands.guest = true
		var problem: String = FarmSync.join(bytes, guest)
		if problem != "" or guest.ride_used.get(FRIEND) != 500.0:
			return "A joining guest got %s. %s" % [guest.ride_used, problem]
		var heard: Array[int] = []
		guest.ride_charge_changed.connect(func() -> void: heard.append(guest.ride_percent(FRIEND)))
		FarmCommands.guest = false
		host.drain_ride(FRIEND, 1100.0)
		var taken: Dictionary = FarmSync.snapshot(host)
		var part: PackedByteArray = FarmSync.part(taken, FarmSync.marks_of(taken), marks, [], host)
		FarmCommands.guest = true
		problem = FarmSync.update_part(part, guest)
		return "" if problem == "" and guest.ride_used.get(FRIEND) == 1600.0 and heard == [20] else "A connected guest got %s, shown %s. %s" % [guest.ride_used, heard, problem])


func test_coast_to_a_push() -> String:
	for kind: String in FirstWheels.SPEEDS:
		if FirstWheels.powered(kind) != (kind in [E, "trail", "atv", "motorcycle"]):
			return "Wrong powered ride: " + kind
	if FirstWheels.speed(E, true, 0.0) != 13.0 or FirstWheels.speed(E, false, 0.0) != 8.0:
		return "Wrong electric speeds."
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		GameState._give_ride(HOST, E)
		CoopWalkers.toggle_ride(HOST, E)
		var walker: Walker = farm._walkers._own
		var saved: Dictionary = MealBuffs._active.duplicate(true)
		MealBuffs.apply(HOST, MealBuffs.MOVE_SPEED, 0.15, 60)
		Input.action_press(&"walk_run")
		GameState.stone_pieces[Terrain.cell_at(Vector2(-18, 0))] = StonePieces.PAD
		walker.walk(Vector3.FORWARD, 1.2)
		Input.action_release(&"walk_run")
		MealBuffs._active = saved
		if walker.running or not is_equal_approx(absf(walker.velocity.z), 13.0):
			return "Run or meal changed electric speed."
		farm._show_tools({})
		var notes: Array[int] = []
		farm._toolbar.battery_flat.connect(func() -> void: notes.append(1))
		GameState.drain_ride(HOST, 2000.0)
		farm._show_tools({})
		farm._show_tools({})
		if notes.size() != 1 or farm._hover_hint.text != "Battery's flat. It fills up overnight.":
			return "Missing or repeated flat message."
		walker.walk(Vector3.FORWARD, 0.1)
		if absf(walker.velocity.z) >= 13.0 or absf(walker.velocity.z) <= 4.0:
			return "Did not coast to a push."
		CoopWalkers.step_off(HOST)
		CoopWalkers.toggle_ride(HOST, E)
		if not CoopWalkers.rolling.has(HOST) or FirstWheels.speed(E, false, 35.0, true) != 4.0:
			return "Cannot push uphill."
		walker.walk(Vector3.FORWARD, 1.2)
		return "" if is_equal_approx(absf(walker.velocity.z), 4.0) else "Wrong pushing speed.")


const Tool = FarmTools.Tool
const Toolbar := preload("res://tests/test_toolbar.gd")
const Tractor := preload("res://tests/test_earn_tractor.gd")


func test_electric_toolbar_and_mouse() -> String:
	return Tractor.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, _toolbar)


func _toolbar(farm: Node) -> String:
	var bar: FarmToolbar = farm._toolbar
	var keys := Toolbar.new()
	var area := Rect2(0, 0, 960, 720)
	bar.sync(false)
	GameState._give_ride(HOST, E)
	bar.sync(false)
	if bar._new != [Tool.ELECTRIC] or not bar.tools.refresh(false).is_empty():
		return "Announce the electric once."
	for cab: bool in [true, false]:
		var loaded := FarmTools.new()
		if not loaded.refresh(cab).is_empty() or not loaded.refresh(false).is_empty() or not loaded.slots.has(Tool.ELECTRIC):
			return "A loaded electric was announced or hidden."
	bar.tools.pick(Tool.HANDS)
	var key: InputEventKey = keys._key(KEY_9)
	if bar.switch(key, area, true) or bar.tools.picked() != Tool.HANDS or not key.is_action("buy_9"):
		return "The bay lost 9."
	if not bar.switch(key, area, false) or bar.tools.picked() != 9 or CoopWalkers.rolling.has(HOST):
		return "9 should only pick the electric."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_X
	for event: InputEvent in [stick, keys._wheel(MOUSE_BUTTON_WHEEL_UP, area.get_center())]:
		bar.tools.pick(Tool.HANDS)
		# Back from the hands: the shovel is last, the electric just before it.
		for tool: Tool in [Tool.SHOVEL, Tool.ELECTRIC]:
			stick.axis_value = 0.0
			bar.switch(stick, area, false)
			stick.axis_value = -0.9
			if not bar.switch(event, area, false) or bar.tools.picked() != tool:
				return "Stick or wheel missed the %s." % FarmTools.NAMES[tool]
	bar.tools.pick(Tool.HANDS)
	GameState.ride_used[HOST] = 600.0
	farm._show_tools({})
	var line: String = bar._line
	GameState.ride_used[HOST] = 1600.0
	farm._show_tools({})
	if bar._charge != 20 or bar._line != line:
		return "The unselected slot missed a low battery."
	GameState.ride_used[HOST] = 600.0
	farm._show_tools({})
	var at: Vector2 = bar.get_global_transform() * bar.slot_rect(bar._slots.find(Tool.ELECTRIC)).get_center()
	var click: InputEventMouseButton = keys._wheel(MOUSE_BUTTON_LEFT, at)
	farm._input(click)
	farm._show_tools({})
	if bar._charge != 70 or not bar._line.ends_with("Ride electric, 70 %") or CoopWalkers.rolling.has(HOST):
		return "Wrong electric slot or banner after click."
	if not farm._use_tool({}) or CoopWalkers.rolling.get(HOST) != E:
		return "Interact did not mount."
	GameState.ride_used[HOST] = 1600.0
	farm._show_tools({})
	if not bar._line.ends_with("Step off, 20 % low"):
		return "Missing low charge."
	RoverController.input_blocked = true
	bar._process(0.016)
	RoverController.input_blocked = false
	if CoopWalkers.rolling.has(HOST):
		return "A screen kept the electric rolling."
	GameState.ride_used[HOST] = 2000.0
	farm._show_tools({})
	if bar._charge != 0:
		return "The electric slot missed an empty battery."
	GameState.ride_used[HOST] = 600.0
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 23)
	GameState.gnat_jars[HOST] = {"day": 4, "mask": 0, "seen": 0}
	farm._gnats.refresh()
	farm._gnats._process(0.016)
	CoopWalkers.moved(ForageView._ground(farm._gnats.spots[0]), 0.0, 0.0)
	var camera: Camera3D = farm._world_camera
	var fly: Vector3 = farm._gnats.flies[0].position
	camera.global_transform = Transform3D(Basis.IDENTITY, fly + Vector3.BACK * 2.0)
	click.position = farm._world_view.position + camera.unproject_position(fly)
	if farm.verb_target().get("gnat") != 0 or not farm._use_tool({}) or not CoopWalkers.rolling.has(HOST):
		return "Could not ride beside the gnat."
	farm._input(click)
	if CoopWalkers.rolling.has(HOST):
		return "Clicking a gnat kept rolling."
	farm._forage.refresh()
	CoopWalkers.moved(ForageView._ground(farm._forage.left[0].at), 0.0, 0.0)
	if not farm.verb_target().has("forage") or not farm._use_tool({}) or not CoopWalkers.rolling.has(HOST):
		return "Could not ride beside the pickup."
	farm._verb_prompt.show()
	click.position = farm._verb_prompt.get_global_rect().get_center()
	farm._input(click)
	return "Clicking a pickup prompt kept rolling." if CoopWalkers.rolling.has(HOST) else ""


func test_feet_grips_and_flat_kick() -> String:
	var figures := FarmWalkers.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(figures)
	var own := WalkerModel.new(HOST)
	figures.add_child(own)
	var why: String = ""
	var reduced: bool = GameSettings.reduced_effects()
	var used: Dictionary = GameState.ride_used
	GameState.ride_used = {}
	for who: String in [HOST, FRIEND]:
		GameSettings.set_reduced_effects(false)
		CoopWalkers._set_ride(who, E)
		if who == FRIEND:
			figures._show_friend(who, [0.0, 0.0, 0.0, 0.0, 4.0], 0.1)
		var model: WalkerModel = own if who == HOST else figures._friends[who]
		model.show_gear(who)
		model.speed_mps = 4.0
		model._process(0.1)
		if model._wheels.size() != 2 or not is_equal_approx(model._wheels[0].rotation.x, -0.4 / 0.17):
			why = "Wrong wheel radius."
		for side: int in 2:
			var sole: AABB = model._legs[side].global_transform * model._soles[side]
			var grip := Vector3(-0.35 if side == 0 else 0.35, 1.085, -0.485)
			if absf(sole.position.y - 0.2) > 0.01 or model._hands[side].global_position.distance_to(grip) > 0.07 or model._motion._kick > 0.0:
				why = "Foot or hand off for %s: %s, %s" % [who, sole.position, model._hands[side].global_position]
		GameState.ride_used[who] = 2000.0
		model._process(0.1)
		var kick: float = model._legs[1].rotation.z
		GameSettings.set_reduced_effects(true)
		model.rotation.y += 0.5
		model._motion.bump_s = 0.25
		model._process(0.1)
		if kick <= 0.0 or model._legs[1].rotation.z >= kick or model._motion._lean != 0.0 or model._ride_slot.position.y != 0.0:
			why = "Missing kick or reduced motion."
		CoopWalkers.step_off(who)
		model.show_gear(who)
		if not model._ride_slot.visible or not is_equal_approx(model._stem.rotation.x, PI / 2.0):
			why = "The handle did not fold."
		for part: MeshInstance3D in model._ride_slot.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = part.global_transform * part.get_aabb()
			if box.position.y <= 0.0 or box.end.y >= 1.35:
				why = "The folded scooter reaches the ground or hood: %s" % box
		CoopWalkers.last_ride.erase(who)
	figures._show_friends({}, 0.1)
	GameState.ride_used = used
	GameSettings.set_reduced_effects(reduced)
	var gone: bool = figures._friends.is_empty()
	figures.free()
	return why if gone else "The friend stayed behind."


func test_motor_follows_the_wheels() -> String:
	var suite := preload("res://tests/test_farm_sounds.gd").new()
	return await suite._on_farm(func(_farm: Node, sounds: FarmSounds) -> String:
		var ear: Vector3 = sounds._ear()
		CoopWalkers.out[FRIEND] = [ear.x, ear.y, ear.z, 0.0, 6.0]
		CoopWalkers._set_ride(FRIEND, E)
		suite._step(sounds, 0.5)
		var ok: bool = sounds._wheels.playing and sounds._hum.playing and sounds._hum.volume_db < FarmSounds.MOTOR_DB
		for mode: String in ["still", "flat", "gone"]:
			CoopWalkers.out[FRIEND][4] = 0.0 if mode == "still" else 6.0
			GameState.ride_used[FRIEND] = 2000.0 if mode == "flat" else 0.0
			if mode == "gone":
				suite._step(sounds, 0.5)
				ok = ok and sounds._hum.playing
				CoopWalkers._on_player_left(FRIEND)
			suite._step(sounds, 0.5)
			ok = ok and not sounds._hum.playing
		GameState.ride_used.erase(FRIEND)
		return "" if ok and not sounds._wheels.playing else "Motor missed a start or stop.")


func test_hum_beside_a_louder_kick_scooter() -> String:
	var suite := preload("res://tests/test_farm_sounds.gd").new()
	return await suite._on_farm(func(_farm: Node, sounds: FarmSounds) -> String:
		var ear: Vector3 = sounds._ear()
		var third := "player_3"
		CoopWalkers.out[FRIEND] = [ear.x, ear.y, ear.z, 0.0, 4.0]
		CoopWalkers.out[third] = [ear.x, ear.y, ear.z, 0.0, 7.0]
		CoopWalkers._set_ride(FRIEND, E)
		CoopWalkers._set_ride(third, "scooter")
		suite._step(sounds, 0.5)
		var why: String = ""
		var share: float = FarmSounds.motor_loudness(4.0, 0.0, false)
		if not sounds._hum.playing or not is_equal_approx(sounds._hum_share, share) or sounds._wheel_share <= share:
			why = "A louder kick scooter hid the hum."
		CoopWalkers.step_off(FRIEND)
		sounds._step_wheels(ear, 0.02)
		if why == "" and (not sounds._hum.playing or sounds._hum_share >= share):
			why = "The hum stopped without a fade."
		suite._step(sounds, 0.5)
		if why == "" and (sounds._hum.playing or not sounds._wheels.playing):
			why = "The hum followed the kick scooter."
		for who: String in [FRIEND, third]:
			CoopWalkers._on_player_left(who)
		return why)
