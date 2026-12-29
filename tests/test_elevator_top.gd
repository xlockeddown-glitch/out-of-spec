extends RefCounted
## Top through the farm's commands, including a real morning and its deferred save.

const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Offers: GDScript = preload("res://tests/test_load_offers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CAR: String = ElevatorRooms.CAR_ID
const ROOM: String = "elevator_top"
const Q: String = ElevatorTop.QUEST_ID
const PLATE: Array = ["plate", "top", ""]
const TEA: Array = ["tea", "", ""]
const PATH: String = "user://test_elevator_top.save"

var _b: Bottom = Bottom.new()


func _ready_to_ride(farm: Node) -> void:
	Offers._before_top(farm)
	farm.elevator_state.stops = ElevatorCase.STOPS.duplicate()
	farm.quest_state[Q] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {},
		"players": farm.players_present().duplicate(), "done": -1}


func _alone(body: Callable) -> String:
	var held: Array = [GameClock.paused, CoopSession.players.duplicate(), CoopBeds.in_bed.duplicate(),
		CoopBeds.cooldown_ms, CoopBeds._last_solo_msec, SaveGame.farm_open, SaveGame.open_path]
	GameClock.paused = false
	CoopSession.players.assign([HOST])
	CoopBeds.in_bed.clear()
	CoopBeds.cooldown_ms = 0
	SaveGame.farm_open = false
	var problem: String = _b._with(38, func() -> String:
		_ready_to_ride(GameState)
		_b._at(CAR, "lever")
		return body.call())
	GameClock.paused = held[0]
	CoopSession.players.assign(held[1])
	CoopBeds.in_bed.assign(held[2])
	CoopBeds.cooldown_ms = held[3]
	CoopBeds._last_solo_msec = held[4]
	SaveGame.farm_open = held[5]
	SaveGame.open_path = held[6]
	return problem


func _up(day: int) -> bool:
	return GameClock.get_day_index() == day and GameState.elevator_stage == "top" \
		and GameState.elevator_state.car == {"from": "top", "to": "top", "left": float(day - 1)} \
		and GameState._car_sleepers.is_empty() and CoopBeds.in_bed.is_empty()


func test_top_at_38_and_the_three_steps_pay_once() -> String:
	return _alone(func() -> String:
		GameState.quest_state.erase(Q)
		GameState.lab_xp = GameState.xp_for_level(37)
		_b._morning()
		if _b._taken(Q):
			return "Top came at 37."
		GameState.lab_xp = GameState.xp_for_level(38)
		_b._morning()
		if not _b._taken(Q) or _b._done(Q):
			return "No open Top at 38."
		var day: int = GameClock.get_day_index()
		_b._at(CAR, "stool")
		if not _b._do(&"elevator_doze", []).ok or not _up(day + 1) or _b._steps(Q) != ["doze"]:
			return "The morning did not bring the car and the quest up together."
		var now: float = GameClock.elapsed_days
		var xp: int = GameState.lab_xp
		var credits: int = GameState.credits
		var book: Dictionary = GameState.elevator_state
		var before: Dictionary = book.duplicate(true)
		_b._at(ROOM, "seat")
		var seat: Dictionary = _b._do(&"elevator_do", TEA)
		_b._at(ROOM, "plate")
		var plate: Dictionary = _b._do(&"elevator_do", PLATE)
		if seat.ok or seat.line != "Write it down first, dear. Then we sit." or plate.ok or plate.line != "Read the port first, dear." or book != before:
			return "The blank plate or seat changed the book or said the wrong thing."
		_b._at(ROOM, "gauge")
		if not _b._do(&"elevator_read", ["first", false]).ok:
			return "The room gauge failed."
		_b._at(ROOM, "plate")
		if _b._do(&"elevator_do", PLATE).ok:
			return "The room gauge counted as an outside reading."
		_b._at(ROOM, "port")
		if not _b._do(&"elevator_read", ["first", true]).ok:
			return "The port failed."
		_b._at(ROOM, "plate")
		for press: int in 2:
			plate = _b._do(&"elevator_do", PLATE)
			if not plate.ok or plate.line != "TOP. 5000 m. (Measured.)" or book.plates.count("top") != 1 or _b._steps(Q) != ["doze", "plate"]:
				return "Plate press %d gave %s." % [press, plate]
		_b._at(ROOM, "seat")
		seat = _b._do(&"elevator_do", TEA)
		if not seat.ok or seat.line != ElevatorTop.line("tea") or book.tea_day != day + 1 or not _b._done(Q):
			return "First tea failed: %s." % seat
		before = book.duplicate(true)
		seat = _b._do(&"elevator_do", TEA)
		GameState.update_quests([], false)
		if not seat.ok or seat.line != ElevatorLasts.line("cup") or before != book or GameClock.elapsed_days != now:
			return "Another sit should be free and quiet."
		if GameState.lab_xp != xp + 180 or GameState.credits != credits or _b._points(Q) != 1:
			return "Top should pay 180 XP, one point and no credits."
		return ElevatorCase.problem(book))


func _morning_values() -> Dictionary:
	var farm: Dictionary = GameState.farm_to_dict()
	var values: Dictionary = {"day": GameClock.get_day_index(), "clock": GameClock.elapsed_days, "sensors": GameState.sensors_to_dict()}
	for key: String in ["credits", "plantings", "harvest_bin", "molt_progress", "molt_stage", "exuvia_until_day",
			"spider_care", "enclosures", "pairing_state", "last_molts", "phone_log", "cistern_liters"]:
		values[key] = farm[key]
	return values


func test_car_and_bed_give_the_same_morning() -> String:
	return _alone(func() -> String:
		var cell := Vector3i(1, 0, 2)
		GameState.tilled_cells[cell] = true
		if GameState.plant_crop(cell) != "":
			return "Could not plant the comparison crop."
		var saved: Dictionary = SaveGame.snapshot()
		for hour: float in [8.0, 23.0, 1.0 + 59.0 / 60.0]:
			var bed: Dictionary = {}
			for in_car: bool in [false, true]:
				CoopWalkers.forget()
				var why: String = SaveGame.restore(saved.duplicate(true))
				if why != "":
					return why
				GameClock.elapsed_days = GameClock.elapsed_at_hour(7, hour)
				if in_car:
					GameState._set_place(HOST, VallesDepth.ZONE, 0)
					_b._at(CAR, "lever")
					if not _b._do(&"elevator_doze", []).ok or not _up(8):
						return "No morning in the car at %s." % hour
					var car: Dictionary = _morning_values()
					# The arrival itself is told once. All else on the phone is the same, in the same order.
					var told: String = "QUEST Top: step done. Next: Read the port at the top, then write the number on the blank plate."
					if car.phone_log.count(told) != 1 or bed.phone_log.has(told):
						return "The phone should tell the arrival once, and only after the car."
					car.phone_log.erase(told)
					for key: String in bed:
						if bed[key] != car[key]:
							return "At %s the two nights differ in %s." % [hour, key]
				else:
					GameState._set_place(HOST, ZonePresence.FARM, 0)
					if CoopBeds.go_to_bed(HOST) != "" or GameClock.get_day_index() != 8 or GameState.elevator_stage != "counted":
						return "The farm bed changed the car or missed the morning."
					bed = _morning_values()
		return "")


func test_the_car_shows_a_failed_morning_save() -> String:
	for during_ride: bool in [false, true]:
		var problem: String = _alone(func() -> String:
			var car: WalkAreaScene = preload("res://tests/test_elevator_site.gd").new()._scene(CAR)
			var warning: String = "Could not save the farm."
			SaveGame.save_failed.emit(warning)
			if car._hint.text != warning or car._toast_left <= 0.0:
				car.free()
				return "The idle car lost the save warning."
			_b._at(CAR, "lever")
			car.request_doze()
			warning = "Could not save the morning."
			if not during_ride:
				SaveGame.save_failed.emit(warning)
			car._watch_doze()
			var ride: ElevatorRideUI
			for child: Node in car.get_children():
				if child is ElevatorRideUI:
					ride = child
			if not _up(8) or ride == null:
				car.free()
				return "No morning ride in the car."
			if during_ride:
				SaveGame.save_failed.emit(warning)
			car._update_hint(ElevatorRideUI.SECONDS)
			ride._process(ElevatorRideUI.SECONDS)
			car.remove_child(ride)  # Finish the queued exit in this frame.
			var shown: bool = car._hint.is_visible_in_tree() and car._hint.text == warning and car._toast_left > 0.0
			car.free()
			return "" if shown else "The ride hid the morning save warning.")
		if problem != "":
			return problem
	return ""


## The suit's air used on the way in is not kept through a night in the car, as after any bed.
func test_a_night_in_the_car_gives_fresh_air() -> String:
	return _alone(func() -> String:
		GameState._set_place(HOST, VallesDepth.ZONE, 0)
		CoopWalkers.leave_area(HOST)
		GameState.cold_since[HOST] = GameClock.elapsed_days - 0.1
		_b._at(CAR, "lever")
		if GameState.cold_since.has(HOST) or not GameState._cold_kept.has(HOST):
			return "Setup: the car should stop the air."
		if not _b._do(&"elevator_doze", []).ok or not _up(8):
			return "No morning in the car."
		CoopWalkers.leave_area(HOST)
		if not is_equal_approx(float(GameState.cold_since.get(HOST, -1.0)), GameClock.elapsed_days):
			return "Out of the door the air should start fresh."
		return "")


func _refused(words: String) -> String:
	var before: Array = [GameState.elevator_state.duplicate(true), GameClock.elapsed_days, GameState.credits, CoopBeds.in_bed.duplicate()]
	var got: Dictionary = _b._do(&"elevator_doze", [])
	if got.ok or got.line != words or words == "" or not GameState._car_sleepers.is_empty() \
			or before != [GameState.elevator_state, GameClock.elapsed_days, GameState.credits, CoopBeds.in_bed]:
		return "Expected a free '%s', got %s." % [words, got]
	return ""


func test_free_refusals_and_rollback_when_beds_say_no() -> String:
	return _alone(func() -> String:
		var problems: Array[String] = []
		GameClock.paused = true
		problems.append(_refused("The clock is paused."))
		GameClock.paused = false
		GameState.quest_state.erase(Q)
		problems.append(_refused(ElevatorTop.line("not_yet")))
		_ready_to_ride(GameState)
		GameState.elevator_state.stage = "agreed"
		problems.append(_refused(ElevatorTop.line("not_yet")))
		GameState.elevator_state.stage = "counted"
		GameState.elevator_state.car = {"from": "lobby", "to": "f1", "left": GameClock.elapsed_days}
		problems.append(_refused(ElevatorCar.line("moving")))
		GameState.elevator_state.car = ElevatorCase.clean().car
		_b._at(ElevatorRooms.LOBBY_ID, "gate")
		problems.append(_refused(ElevatorQuests.line("wrong_room")))
		_b._car._stand(CAR, Vector2i(3, 1))
		problems.append(_refused(ElevatorQuests.line("near")))
		_b._at(CAR, "lever")
		CoopBeds.in_bed.append(HOST)
		problems.append(_refused("You are in bed already."))
		CoopBeds.in_bed.clear()
		CoopSession._links[538] = {"player": ""}
		problems.append(_refused("Someone is joining. Try again in a moment."))
		CoopSession._links.erase(538)
		CoopBeds.cooldown_ms = CoopBeds.SOLO_COOLDOWN_MS
		CoopBeds._last_solo_msec = Time.get_ticks_msec()
		problems.append(_refused("You already went to bed."))
		for problem: String in problems:
			if problem != "":
				return problem
		return "")


func test_sky_and_merritts_one_place() -> String:
	var book: Dictionary = _b._books._state("top")
	for row: Array in [[3.0 + 59.0 / 60.0, 0.0], [4.5, 0.5], [5.0, 1.0], [12.0, 1.0], [20.0, 0.5], [21.0, 0.0]]:
		if not is_equal_approx(ElevatorTop.sky(row[0]), row[1]):
			return "Wrong sky at %s." % row[0]
	if ElevatorRooms.CELLS[ROOM].seat != Vector2i(2, 2) or ElevatorRooms.CELLS[ROOM].seat != ElevatorFurniture.KEEP_FREE.top.seat:
		return "The window seat moved."
	for day: int in [0, 1]:
		book.tea_day = day
		for hour: float in [3.99, 4.0, 9.99, 10.0, 22.0]:
			var up: bool = day == 0 or (hour >= 4.0 and hour < 10.0)
			var place: Dictionary = ElevatorTalk.place_of(book, "merritt", hour)
			if place.area != (ROOM if up else ElevatorRooms.LOBBY_ID):
				return "Merritt is in %s at %s." % [place.area, hour]
			if up and (place.cell != Vector2i(3, 2) or place.figures.merritt[0] != Vector3(-2.9, 0.0, -1.6)):
				return "Merritt moved from the window."
	return ""


func test_tea_books_and_future_day() -> String:
	return _alone(func() -> String:
		var top: Dictionary = _b._books._state("top")
		for keys: Array in _b._books.NEWER:
			var old: Dictionary = _b._books._without(top.duplicate(true), keys)
			if ElevatorCase.problem(old) != "" or ElevatorCase.filled(old).tea_day != 0:
				return "The older book without %s failed." % [keys]
		for bad: Variant in [-1, 1000001, false, null, "1", 1.0, 1e300, INF, NAN]:
			if ElevatorCase.problem(top.merged({"tea_day": bad}, true)) == "":
				return "Accepted a bad tea day: %s." % bad
		var early: Dictionary = _b._books._state("counted")
		for bad: Dictionary in [early.merged({"plates": ["top"]}, true), early.merged({"tea_day": 1}, true),
				top.merged({"tea_day": 1, "plates": []}, true)]:
			if ElevatorCase.problem(bad) == "":
				return "Accepted the plate or tea too soon."
		top.tea_day = GameClock.get_day_index() + 1
		GameState.elevator_state = top
		if ElevatorCase.problem(top) != "" or not ElevatorCase.mend(GameState) or top.tea_day != GameClock.get_day_index():
			return "A future tea day should come back to today."
		var saved: Dictionary = GameState.farm_to_dict()
		for key: String in ["elevator_plate_top", "elevator_tea", "_car_sleepers", "_tea_company"]:
			if key in saved:
				return "Saved %s." % key
		var why: String = _b._quests._load(saved)
		if why != "" or GameState.elevator_plate_top != "done" or GameState.elevator_tea != "done":
			return "The written plate or tea was lost. " + why
		return "")


func test_before_the_night_and_the_mornings_own_save() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Array = [SaveGame.farm_open, SaveGame.open_path, SaveGame.open_scene, GameClock.paused,
		GameClock.seconds_per_day, CoopBeds.cooldown_ms, CoopBeds._last_solo_msec, CoopSession.players.duplicate(), FarmCommands.guest]
	FarmCommands.guest = false
	CoopSession.players.assign([HOST])
	CoopBeds.cooldown_ms = 0
	GameClock.seconds_per_day = 0.0
	GameClock.paused = false
	SaveGame.open_path = PATH
	SaveGame.farm_open = true
	var result: Variant = await _save_night()
	SaveGame.farm_open = before[0]
	SaveGame.open_path = before[1]
	SaveGame.open_scene = before[2]
	GameClock.paused = before[3]
	GameClock.seconds_per_day = before[4]
	CoopBeds.cooldown_ms = before[5]
	CoopBeds._last_solo_msec = before[6]
	CoopSession.players.assign(before[7])
	FarmCommands.guest = before[8]
	CoopWalkers.forget()
	var back: String = SaveGame.restore(held)
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(PATH + suffix)
	return back + (result if result is String else "The save test stopped early.")


func _save_night() -> String:
	GameClock.elapsed_days = 6.25
	var fresh: Farm = Farm.new()
	fresh._set_up_farm(538)
	var why: String = GameState.farm_from_dict(fresh.farm_to_dict())
	fresh.free()
	if why != "":
		return why
	_ready_to_ride(GameState)
	why = SaveGame.write(PATH)
	if why != "" or SaveGame.read(PATH) != "" or GameState.elevator_stage != "counted" or not _b._taken(Q) or _b._done(Q):
		return "Could not reopen the evening. " + why
	_b._at(CAR, "lever")
	if not _b._do(&"elevator_doze", []).ok or not SaveGame._autosave_queued:
		return "No morning autosave queued."
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	GameState.elevator_state = ElevatorCase.clean()
	if SaveGame.read(PATH) != "" or not _up(8) or _b._steps(Q) != ["doze"]:
		return "The morning save did not have the car at the top."
	return ""
