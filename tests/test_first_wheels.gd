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
