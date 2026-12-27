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
	for bad: Array in [[15.0, 0.0, -9.0, 0.0, 13.0, "@cart"], [500.0, 0.0, -8.0, 0.0, 0.0, "@cart"], [15.0, 0.0, -9.0, 0.0, 0.0, "@board"]]:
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
	if CoopWalkers.ON_FOOT.size() != 308:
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
		GameState.dug[Terrain.cell_at(GolfCart.flat(start) + Vector2.UP)] = 1
		walker.walk(Vector3.FORWARD, 0.05)
		return "" if walker.cart_speed == 0 else "Entered a pit.")
