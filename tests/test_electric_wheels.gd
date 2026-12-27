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
