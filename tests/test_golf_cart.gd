extends RefCounted

const Stall := preload("res://tests/test_bram_stall.gd")
const Network := preload("res://tests/test_coop_walkers.gd")
const HOST := "player_1"
const PAL := "player_2"
const BUY := &"buy_cart"


func test_sale() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		if FarmCommands.execute(HOST, BUY, []) == "":
			return "Skipped the electric scooter."
		GameState._give_ride(HOST, "scooter")
		GameState._give_ride(HOST, "electric")
		ui.refresh()
		if ui._shown.back().why != "Needs Driving 8" or stall._press(ui, "cart"):
			return "Missing level note."
		GameState.add_skill_xp(HOST, "driving", GameState.xp_for_level(8))
		ui.refresh()
		var issue: String = await stall.check_layout(ui)
		if issue != "":
			return issue
		issue = await stall._as_guest(func() -> String:
			if not stall._press(ui, "cart") or not stall._lose(ui, "cart"):
				return "No confirmation."
			GameState.credits -= 5
			ui.refresh()
			if stall._press(ui, "cart"):
				return "Unrelated spending unlocked a lost sale."
			CoopSession.late_answer.emit(BUY, [], "No room.")
			return "" if ui.hint == "No room." and ui._uncertain.is_empty() else "Late refusal lost.")
		if issue != "":
			return issue
		GameState.credits = 479
		if FarmCommands.execute(HOST, BUY, []) != "Short on credits.":
			return "Sold too cheaply."
		GameState.credits = 960
		CoopWalkers.stand(HOST, Vector3.ZERO)
		if FarmCommands.execute(HOST, BUY, []) == "":
			return "Sold away from the bay."
		CoopWalkers.stand(HOST, BramBay.pose().origin)
		if FarmCommands.execute(HOST, BUY, []) != "" or FarmCommands.execute(HOST, BUY, []) == "" or GameState.credits != 480:
			return "Wrong price or duplicate sale."
		var t: Transform3D = GameState.carts[HOST].at
		return "" if t.origin == Vector3(15, 0, -7.5) and GolfCart.parking(GameState, PAL) != t else "Delivery at %s" % t.origin)


func test_save_and_recovery() -> String:
	var farm := preload("res://tests/test_save_state.gd").new()._make_state()
	farm.guest_ids["guest"] = PAL
	farm.next_player_number = 3
	var t := GolfCart.parking(farm, PAL)
	farm.carts[PAL] = {"at": t, "used": 123.0}
	var book: Dictionary = farm.farm_to_dict().duplicate(true)
	var old := book.duplicate(true)
	old.erase("carts")
	var ok: bool = farm.farm_from_dict(old) == "" and farm.carts.is_empty()
	ok = ok and farm.farm_from_dict(book) == "" and farm.carts[PAL].at == t
	for bad: Variant in [[], {PAL: 3}, {"unknown": book.carts[PAL]}, {PAL: {"at": t, "used": NAN}},
			{PAL: {"at": t.scaled(Vector3.ONE * 2), "used": 0.0}}, {PAL: {"at": t.translated(Vector3.RIGHT * 500), "used": 0.0}}]:
		ok = ok and farm.farm_dict_problem(book.merged({"carts": bad}, true)) != ""
	for p: Vector2 in [Vector2(18, 7), Terrain.WASH_AT, Vector2(43, 41)]:
		book.carts[PAL].at = Transform3D(Basis.IDENTITY, GolfCart.ground(farm, p))
		if p.x == 43:
			book.dug[Terrain.cell_at(p)] = 1
		ok = ok and farm.farm_from_dict(book) == "" and GolfCart.flat(farm.carts[PAL].at.origin) != p
	farm._forget_a_guest([HOST] as Array[String])
	ok = ok and farm.carts.is_empty()
	farm.free()
	return "" if ok else "Save, recovery or guest removal."


const ID := "cart_player_2"


func _driver(w: Node) -> void:
	w.farm.walkers_node = w
	w.farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, Vector3(15, 0, -8)), "used": 0.0}
	w.stand(PAL, Vector3(14, 0, -8), 0)


func test_host_distance() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	_driver(w)
	w.stand(HOST, Vector3(15, 0, -8))
	if w.drive_cart(HOST, ID, true) == "":
		return net._end_with("Drove someone else's cart.")
	w.stand(PAL, Vector3.ZERO)
	return net._end_with("" if w.drive_cart(PAL, ID, true) != "" else "Got in from across the farm.")


func test_host_motion() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	_driver(w)
	if w.drive_cart(PAL, ID, true) != "":
		return net._end_with("Could not drive.")
	w._reach[PAL] = [1.0, 0]
	for bad: Array in [[15.0, 0.0, -9.0, 0.0, 13.0, "@cart"], [500.0, 0.0, -8.0, 0.0, 0.0, "@cart"], [15.0, 0.0, -21.0, 0.0, 0.0, "@cart"], [15.0, 0.0, -9.0, 0.0, 0.0, "@board"]]:
		w._on_walked(PAL, bad, 50)
	if w.farm.carts[PAL].used != 0.0:
		return net._end_with("Refused step drained charge.")
	w._on_walked(PAL, [15.0, 0.0, -9.0, 0.0, 0.0, "@cart"], 100)
	var ok: bool = w.farm.carts[PAL].used == 1.0
	w.farm._on_day_started(2)
	return net._end_with("" if ok and w.farm.carts[PAL].used == 0.0 and w.driving.is_empty() else "Distance or overnight charge.")


func test_work_from_seat() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	_driver(w)
	w.drive_cart(PAL, ID, true)
	w.session.commands.walkers = w
	var result: Dictionary = w.session.commands.execute(PAL, &"mine_start", ["mine", "rock", 0])
	if result.get("reason") != GolfCart.OUT:
		return net._end_with("Mining from the seat.")
	if w.session.commands.execute(PAL, &"marble_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Rolling drip marbles from the seat.")
	if w.session.commands.execute(PAL, &"cave_core_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Turning a cave core from the seat.")
	if w.session.commands.execute(PAL, &"cave_frost_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Peeling cave frost from the seat.")
	if w.session.commands.execute(PAL, &"cave_sieve_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Sifting wet grit from the seat.")
	if w.session.commands.execute(PAL, &"fetch_throw", ["hen", 1, 0.5, 0]) != GolfCart.OUT or w.session.commands.execute(PAL, &"fetch_catch", [PAL, 1]) != GolfCart.OUT:
		return net._end_with("Playing fetch from the seat.")
	for action: StringName in [&"build_ride", &"calibrate_ride"]:
		if action not in CoopWalkers.ON_FOOT or w.session.commands.execute(PAL, action, ["trail"]) != GolfCart.OUT:
			return net._end_with("Workbench from the driver seat.")
	if w.session.commands.execute(PAL, &"swing_shoe", [1, 1, 0, 0]) != GolfCart.OUT or w.session.commands.execute(PAL, &"pitch_shoe", [1, 1, 0.0, 0.6, 0, 0]) != GolfCart.OUT:
		return net._end_with("Pitching from the seat.")
	for action: StringName in [&"knock_start", &"knock_finish", &"knock_cancel", &"mug_start", &"mug_finish", &"mug_cancel", &"egg_start", &"egg_finish", &"egg_cancel", &"core_start", &"core_finish", &"core_cancel", &"frost_start", &"frost_finish", &"frost_cancel", &"asterisk_start", &"asterisk_finish", &"asterisk_cancel", &"display_start", &"display_finish", &"display_cancel", &"grit_start", &"grit_finish", &"grit_cancel", &"radio_start", &"radio_finish", &"radio_cancel", &"rabbit_start", &"rabbit_finish", &"rabbit_cancel", &"tortoise_start", &"tortoise_finish", &"tortoise_cancel", &"dew_start", &"dew_finish", &"dew_cancel",
			&"pollen_start", &"pollen_step", &"pollen_finish", &"pollen_cancel", &"bath_start", &"bath_rub", &"bath_finish", &"bath_cancel", &"wash_start", &"wash_finish", &"wash_cancel",
			&"marble_start", &"marble_finish", &"marble_cancel",
			&"cave_core_start", &"cave_core_finish", &"cave_core_cancel",
			&"cave_frost_start", &"cave_frost_finish", &"cave_frost_cancel",
			&"cave_sieve_start", &"cave_sieve_finish", &"cave_sieve_cancel",
			&"wobble_start", &"wobble_step", &"wobble_help", &"wobble_finish", &"wobble_cancel", &"puff_start", &"puff_sail", &"puff_help", &"puff_finish", &"puff_cancel"]:
		if CoopWalkers.ON_FOOT.count(action) != 1:
			return net._end_with("Expected one on-foot action for " + action)
	for action: StringName in [&"dig", &"fill"]:
		if w.session.commands.execute(PAL, action, [Vector3i(20, 0, 20)]) != GolfCart.OUT:
			return net._end_with("A cart driver used the shovel.")
	if w.session.commands.execute(PAL, &"harvest_crop", [Vector3i(20, 0, 20)]).get("reason") != GolfCart.OUT:
		return net._end_with("Harvested by hand from the driver seat.")
	for action: StringName in [&"build_digger", &"calibrate_digger"]:
		var args := [] if action == &"build_digger" else [80]
		if action not in CoopWalkers.ON_FOOT or w.session.commands.execute(PAL, action, args) != GolfCart.OUT:
			return net._end_with("Digger work from the driver seat.")
	if w.session.commands.execute(PAL, &"sell_to_buyer", ["diner", "fish:x", 1, 0, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Selling fish from the seat.")
	if w.session.commands.execute(PAL, &"frost_start", [0, 1, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Peeling from the driver seat.")
	if w.session.commands.execute(PAL, &"display_start", [0, 1, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Packing vegetables from the driver seat.")
	if w.session.commands.execute(PAL, &"radio_start", [0, 0, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Tuning from the seat.")
	if w.session.commands.execute(PAL, &"rabbit_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Helping rabbits from the driver seat.")
	if w.session.commands.execute(PAL, &"tortoise_start", [0, 3, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Warming a tortoise from the driver seat.")
	if w.session.commands.execute(PAL, &"dew_start", [0, GameClock.get_day_index(), 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Tilting a dew tray from the seat.")
	if w.session.commands.execute(PAL, &"pollen_start", [0, GameClock.get_day_index(), 3]).get("reason") != GolfCart.OUT:
		return net._end_with("Caught pollen from the seat.")
	if w.session.commands.execute(PAL, &"umbra_staff", [-18.9, 18.9, 0]).get("reason") != GolfCart.OUT:
		return net._end_with("Raising the staff from the seat.")
	if w.session.commands.execute(PAL, &"umbra_dark", [0, 0.0]).get("reason") != GolfCart.OUT:
		return net._end_with("Watching from the driver seat.")
	if w.session.commands.execute(PAL, &"gem_case_put", [""]) != GolfCart.OUT or w.session.commands.execute(PAL, &"gem_case_take", ["ruby", ""]) != GolfCart.OUT:
		return net._end_with("Used the gem case from the driver seat.")
	for pair: Array in [[&"set_gem", [1, ""]], [&"unset_gem", [1]], [&"carry_tool", [0]]]:
		if w.session.commands.execute(PAL, pair[0], pair[1]) != GolfCart.OUT:
			return net._end_with("Changed a tool or gem from the driver seat.")
	if w.session.commands.execute(PAL, &"meet_moon_animal", ["snow_weasel", 0, 0, 0]) != GolfCart.OUT:
		return net._end_with("Met a moon animal from the driver seat.")
	if w.session.commands.execute(PAL, &"grab_drifter", ["asteroid_belt:0", 0]) != GolfCart.OUT:
		return net._end_with("Grabbed a drifting lump from the driver seat.")
	for play: Array in [[&"land_long_jump", [0, 800, true]], [&"sit_seesaw", [0]], [&"push_seesaw", [1, true]], [&"leave_seesaw", []]]:
		if w.session.commands.execute(PAL, play[0], play[1]) != GolfCart.OUT:
			return net._end_with("Played on a moon from the driver seat.")
	if w.session.commands.execute(PAL, &"lab_visit_step", ["take", 1, 0, "left"]).get("reason") != GolfCart.OUT:
		return net._end_with("Took a clipboard from the driver seat.")
	if w.session.commands.execute(PAL, &"circus_enter", []).get("reason") != GolfCart.OUT:
		return net._end_with("Entering the circus tank from the seat.")
	for pair: Array in [[&"start_station_project", ["footbridge"]], [&"bring_station_project", ["footbridge", 0, "stone", 0]],
			[&"hold_station_project", ["footbridge", 0]], [&"visit_station_project", ["footbridge", 0]]]:
		if w.session.commands.execute(PAL, pair[0], pair[1]) != GolfCart.OUT:
			return net._end_with("Worked on a station project from the driver seat.")
	if CoopWalkers.ON_FOOT.size() != 436:
		return net._end_with("Review new actions for the driver's seat.")
	for action: StringName in CoopWalkers.ON_FOOT:
		if action not in FarmCommands.ACTIONS:
			return net._end_with("Unknown action " + action)
	return net._end_with("")


func test_walker_steers_and_brakes() -> String:
	return preload("res://tests/test_earn_tractor.gd").new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var walker: Walker = farm._walkers._own
		var start := Vector3(-18, 0, -3)
		GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, start), "used": 0.0}
		CoopWalkers.stand(HOST, start)
		farm._walkers._physics_process(0.016)
		if not "Drive the cart" in farm._walkers.hint() or farm.verb_target().get("action") != &"get_out_in":
			return "Missing prompt."
		farm._get_out_or_in()
		walker.walk(Vector3.RIGHT, 0.1)
		if walker.rotation.y != 0.0 or not CoopWalkers.driving.has(HOST):
			return "Pivoted in place or failed to board."
		walker.road.path = true
		walker.road.next_ms = 2147483647
		CoopWalkers.out[HOST][4] = 10.95
		walker.walk(Vector3.FORWARD, 0.016)
		if walker.cart_speed != 11.0:
			return "Path speed."
		CoopWalkers.out[HOST][4] = 4.0
		walker.walk(Vector3(1, 0, -1), 0.05)
		if not is_equal_approx(walker.rotation.y, -walker.cart_speed * 0.05 / 3):
			return "Wrong turning radius."
		RoverController.input_blocked = true
		walker._physics_process(0.3)
		RoverController.input_blocked = false
		if walker.cart_speed != 0 or not CoopWalkers.driving.has(HOST):
			return "A screen should brake in the seat."
		GameState.carts[HOST].used = 4000.0
		walker.walk(Vector3.FORWARD, 0.6)
		if walker.cart_speed != 4.0:
			return "Empty battery."
		var pose: Array = CoopWalkers.out[HOST]
		CoopWalkers.out[HOST] = [Terrain.WASH_AT.x, 0.0, Terrain.WASH_AT.y, 0.0, 0.0]
		walker.walk(Vector3.FORWARD, 0.05)
		if walker.cart_speed != 0:
			return "Entered water."
		CoopWalkers.out[HOST] = pose
		var posts: Array[StaticBody3D] = []
		for side: float in [-0.7, 0.7]:
			var post := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.2, 2, 0.2)
			shape.shape = box
			post.add_child(shape)
			post.position = start + Vector3(side, 1, -1.35)
			farm.add_child(post)
			posts.append(post)
		pose[4] = 4.0
		walker.walk(Vector3.FORWARD, 0.1)
		if walker.cart_speed != 0:
			return "Slipped between fence posts."
		pose[4] = 0.0
		walker.walk(Vector3.BACK, 0.36)
		if walker.cart_speed != -2.5:
			return "Stuck in reverse."
		for post: StaticBody3D in posts:
			post.free()
		var ahead: Vector2i = Terrain.cell_at(GolfCart.flat(CoopWalkers.spot(CoopWalkers.out[HOST]))) + Vector2i.UP * 2
		GameState.dug[ahead] = 1
		for i: int in 60:
			walker.walk(Vector3.FORWARD, 0.05)
			CoopWalkers.moved(walker.global_position, walker.rotation.y, walker.cart_speed)
		var stopped: float = walker.global_position.z
		if GolfCart.covers(walker.global_transform, ahead) or stopped > -4.0:
			return "Pit: stopped at %s." % stopped
		for i: int in 10:
			walker.walk(Vector3.BACK, 0.05)
			CoopWalkers.moved(walker.global_position, walker.rotation.y, walker.cart_speed)
		return "" if walker.global_position.z > stopped else "Stuck at a pit.")


func test_one_seat() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	_driver(w)
	w.stand(HOST, Vector3(16, 0, -8))
	w.stand("player_3", Vector3(16, 0, -8))
	if w.free_seats(GameState.ROVER) != 3 or w.ride(HOST, ID) != "" or w.free_seats(ID) != 0 or w.ride("player_3", ID) == "":
		return net._end_with("Wrong passenger count.")
	w.drive_cart(PAL, ID, true)
	w.out[PAL][4] = 3.0
	if w.hop_off(HOST, 0.0, 0.0) == "" or w.farm.standing_at(HOST) != Vector3(15, 0, -8) or w.farm.fuel_at_bram_bay(HOST):
		return net._end_with("Moving exit or wrong vehicle.")
	w.out[PAL][4] = 0.0
	return net._end_with("" if w.hop_off(HOST, 0.0, 0.0) == "" else "Cannot hop off.")


func test_park_on_departure() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	var ways := {"disconnect": w._on_player_left.bind(PAL), "dome": w.farm._set_place.bind(PAL, ZonePresence.DOME, 0),
		"shuttle": w.farm._set_place.bind(PAL, MoonDepth.ZONE, 0), "tube": w._put_in_zone.bind(PAL, ZoneDepth.ZONE, 0, net._pose(0.0)),
		"finder": w.take_finder.bind(PAL), "scene": w.park_cart.bind(PAL), "day": w.farm._on_day_started.bind(2),
		"tool": w.step_off.bind(PAL), "E": w.step_off.bind(PAL), "sleep": w.park_cart.bind(PAL)}
	for way: String in ways:
		w.forget()
		w.farm.player_places.clear()
		_driver(w)
		w.stand(HOST, Vector3(16, 0, -8))
		if w.drive_cart(PAL, ID, true) != "" or w.ride(HOST, ID) != "":
			return net._end_with("Could not sit for " + way)
		w._reach[PAL] = [1.0, 0]
		w._on_walked(PAL, [15.0, 0.0, -9.0, 0.0, 0.0, "@cart"], 100)
		ways[way].call()
		var parked: Transform3D = w.farm.farm_to_dict().carts[PAL].at
		if parked.origin.z != -9 or not w.driving.is_empty() or w.is_riding(HOST) or not w.out.has(HOST):
			return net._end_with("Did not park on " + way)
		var at: Vector3 = w.spot(w.out[HOST])
		if at.distance_to(parked.origin) > 2.8 or GolfCart.bounds(parked).has_point(GolfCart.flat(at)):
			return net._end_with("Bad drop on " + way)
	return net._end_with("")


func test_cart_figures_and_charge() -> String:
	return preload("res://tests/test_earn_tractor.gd").new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var t := Transform3D(Basis.IDENTITY, Vector3(15, 0, -8))
		GameState.carts[HOST] = {"at": t, "used": 1200.0}
		CoopWalkers.stand(HOST, t.origin)
		CoopWalkers.stand(PAL, t.origin + Vector3.RIGHT)
		var view: FarmWalkers = farm._walkers
		view._physics_process(0.016)
		var hint: String = view.hint()
		if not Controls.prompt(&"get_out_in") in hint:
			return "The boarding prompt says '%s'." % hint
		var refused: String = CoopWalkers.drive_cart(HOST, "cart_" + HOST, true) + CoopWalkers.ride(PAL, "cart_" + HOST)
		if refused != "":
			return "Seats refused: %s" % refused
		view._process(0.016)
		for who: String in [HOST, PAL]:
			var model: WalkerModel = view._riders[who]
			if not model.is_seated() or model.global_position.y < 0.5 or model._head.global_position.y > 1.8:
				return "Seat height."
			model._hero.settle()
			for foot: Node3D in model._hero.feet:
				var boot := foot.get_child(0) as MeshInstance3D
				var sole := (boot.global_transform * boot.get_aabb()).position.y
				if absf(sole - 0.42) > 0.05:
					return "Sole at %s" % sole
		for used: float in [1200.0, 4000.0]:
			GameState.carts[HOST].used = used
			farm._show_tools({})
			var bar: FarmToolbar = farm._toolbar
			if not "Cart" in bar._line or bar.banner_fit(bar._line).x > 600:
				return "Cart charge line."
		return "")
