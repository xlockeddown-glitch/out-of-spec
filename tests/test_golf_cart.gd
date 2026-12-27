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
