extends RefCounted
## The car keeps no timer of its own. Move just the farm clock, including across a save.

const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const Site: GDScript = preload("res://tests/test_elevator_site.gd")
const CAR: String = ElevatorRooms.CAR_ID
const LOBBY: String = ElevatorRooms.LOBBY_ID
const HOST: String = GameState.HOST_PLAYER_ID
const MINUTE: float = 1.0 / 1440.0

var _books: Books = Books.new()


func test_the_ride_table_and_both_ends_of_each_ride() -> String:
	# From, to, game minutes, real seconds, halfway in meters.
	for row: Array in [
		["lobby", "f1", 9.6, 4.8, 400.0], ["lobby", "f3", 22.8, 11.4, 950.0],
		["lobby", "f2", 31.2, 15.6, 1300.0], ["lobby", "f4", 44.4, 22.2, 1850.0],
		["lobby", "f5", 55.92, 27.96, 2330.0], ["lobby", "top", 60.0, 30.0, 2500.0],
		["f3", "f2", 8.4, 4.2, 2250.0], ["f5", "top", 4.08, 2.04, 4830.0],
		["top", "f5", 4.08, 2.04, 4830.0],
	]:
		var days: float = ElevatorCase.ride_days(row[0], row[1])
		var car: Dictionary = { "from": row[0], "to": row[1], "left": 7.25 }
		var end: float = car.left + row[2] * MINUTE
		if not is_equal_approx(days / MINUTE, row[2]) or not is_equal_approx(days * GameClock.DEFAULT_SECONDS_PER_DAY, row[3]):
			return "The ride %s took %s days." % [row, days]
		if not is_equal_approx(ElevatorCase.car_height(car, car.left + days / 2.0), row[4]):
			return "Wrong height halfway through %s." % [row]
		for now: float in [car.left, end - 1.0e-7, end, end + 1.0e-7]:
			if ElevatorCar.stands_at(car, now) != ("" if now < end else row[1]):
				return "Wrong stop on %s at %s." % [row, now]
	return ""


func _with_farm(check: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Array = [FarmCommands.guest, GameClock.morning_waits, SaveGame.open_scene, WalkAreaScene.area_id,
		WalkAreaScene.arrive_cell, ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from, GameState.local_player_id]
	FarmCommands.guest = false
	GameClock.morning_waits = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameState.local_player_id = HOST
	GameState.rover_zone = VallesDepth.ZONE
	GameState.rover_depth = 0
	GameState._set_place(HOST, VallesDepth.ZONE, 0)
	GameState.elevator_state = ElevatorCase.clean()
	GameState.elevator_state.stage = "running"
	GameState.elevator_state.weights = 1200
	var result: Variant = check.call()
	CoopWalkers.forget()
	GameState.local_player_id = before[8]
	var restored: String = SaveGame.restore(held)
	FarmCommands.guest = before[0]
	GameClock.morning_waits = before[1]
	SaveGame.open_scene = before[2]
	WalkAreaScene.area_id = before[3]
	WalkAreaScene.arrive_cell = before[4]
	ZoneDepth.arrive_at = before[5]
	ZoneDepth.arrive_pending = before[6]
	ZoneDepth.arrive_from = before[7]
	return restored + (result if result is String else "The check stopped early.")


func _stand(room: String, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	CoopWalkers.enter_area(HOST, room, [at.x, at.y, at.z, 0.0, 0.0])


func _by_control(calling: bool, place: String) -> void:
	var room: String = ElevatorRooms.PREFIX + place if calling else CAR
	var station: String = ("gate" if room == LOBBY else "call") if calling else "lever"
	_stand(room, ElevatorRooms.CELLS[room][station])


func _press(calling: bool, place: String, who: String = HOST) -> Dictionary:
	return GameState.elevator_call(place, who) if calling else GameState.elevator_go(place, who)


func _refused(calling: bool, place: String, why: String, who: String = HOST) -> String:
	var before: Dictionary = GameState.elevator_state.duplicate(true)
	var now: float = GameClock.elapsed_days
	var credits: int = GameState.credits
	var reply: Dictionary = _press(calling, place, who)
	if reply.get("ok", true) or reply.get("line", "") != why or why == "":
		return "Call %s to %s should say '%s', got %s." % [calling, place, why, reply]
	if before != GameState.elevator_state or now != GameClock.elapsed_days or credits != GameState.credits:
		return "A refusal changed the book, time or credits: %s." % reply
	return ""


func test_two_presses_in_the_departure_tick() -> String:
	return _with_farm(func() -> String:
		_by_control(false, "")
		var now: float = GameClock.elapsed_days
		var reply: Dictionary = GameState.elevator_go("f1")
		var car: Dictionary = GameState.elevator_state.car
		if not reply.ok or car != { "from": "lobby", "to": "f1", "left": now } or GameClock.elapsed_days != now:
			return "The first press should just start the ride: %s, %s." % [reply, car]
		if not ElevatorCar.moving(car, now) or ElevatorCase.car_place(car, now) != "lobby":
			return "Moving starts at the old height."
		return _refused(false, "f2", ElevatorCar.line("moving"))
	)


func test_refusals_are_free_and_the_short_ride_fits() -> String:
	return _with_farm(func() -> String:
		for calling: bool in [false, true]:
			var why: String = _check_refusals(calling)
			if why != "":
				return why
		return ""
	)


func _check_refusals(calling: bool) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	var problems := PackedStringArray()
	_by_control(calling, "f1")
	for stage: String in ["", "called"]:
		GameState.elevator_state = _books._state(stage)
		problems.append(_refused(calling, "f1", ElevatorCar.line("out")))
	GameState.elevator_state = _books._state("agreed")
	_by_control(calling, "top")
	problems.append(_refused(calling, "top", ElevatorCar.line("locked")))
	GameState.elevator_state = _books._state("counted")
	GameState.elevator_state.car = ElevatorCase.clean().car
	problems.append(_refused(calling, "top", ElevatorCar.line("not_yet")))
	GameState.elevator_state = _books._state("top")
	GameState.elevator_state.car = ElevatorCase.clean().car
	if not _press(calling, "top").ok:
		return "The sixth notch should work at top."
	GameState.elevator_state.car = ElevatorCase.clean().car
	_by_control(not calling, "f1")
	problems.append(_refused(calling, "f1", ElevatorCar.line("wrong_room" if calling else "get_in")))
	_stand("elevator_f1" if calling else CAR, Vector2i(1, 4) if calling else Vector2i(3, 3))
	problems.append(_refused(calling, "f1", ElevatorCar.line("near_call" if calling else "near_lever")))
	_by_control(calling, "lobby")
	problems.append(_refused(calling, "lobby", ElevatorCar.line("here")))
	problems.append(_refused(calling, "roof", ElevatorCar.line("unknown")))
	problems.append(_refused(calling, "lobby", ElevatorCar.line("players_only"), GameState.MANAGER_ID))
	problems.append(_refused(calling, "lobby", ElevatorCar.line("players_only"), "missing"))
	FarmCommands.guest = true
	problems.append(_refused(calling, "lobby", ElevatorCar.line("not_host")))
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.75)
	_by_control(calling, "f2")
	problems.append(_refused(calling, "f2", GameState.NO_TIME_TONIGHT))
	_by_control(calling, "f1")
	if not _press(calling, "f1").ok:
		problems.append("The trip to Floor 1 fits before morning.")
	problems.append(_refused(calling, "f1", ElevatorCar.line("moving")))
	return "\n".join(problems).strip_edges()


func test_ways_follow_the_car_and_land_on_free_floor() -> String:
	var rooms: Array[String] = ElevatorRooms.IDS.duplicate()
	rooms.append(VallesDepth.ZONE)
	for stage: String in ["", "running", "counted"]:
		for place: String in ElevatorCase.PLACES:
			for moving: bool in [false, true]:
				var state: Dictionary = _books._state(stage)
				var from: String = "f1" if place == "lobby" else "lobby"
				state.car = { "from": from if moving else place, "to": place, "left": 2.0 }
				for room: String in rooms:
					var problem: String = _check_ways(state, room, moving)
					if problem != "":
						return "%s, %s, %s: %s" % [stage, state.car, room, problem]
	return ""


func _check_ways(state: Dictionary, room: String, moving: bool) -> String:
	var expected: Dictionary = {}
	var floor_id: String = "elevator_" + str(state.car.to)
	var allowed: bool = state.stage != "" and (state.car.to != "top" or state.stage == "counted")
	if room == VallesDepth.ZONE:
		expected.lobby = LOBBY
	elif room == CAR:
		if state.stage == "":
			expected.out = LOBBY
		elif allowed and not moving:
			expected.out = floor_id
	else:
		if room != LOBBY:
			expected.down = LOBBY
		if allowed and not moving and room == floor_id:
			expected["in"] = CAR
	var ways: Array[Dictionary] = ElevatorCar.ways(state, room, 2.0)
	for way: Dictionary in ways:
		if expected.get(way.id) != way.to_area:
			return "Unexpected way %s." % way
		expected.erase(way.id)
		var dest: WalkArea = WalkArea.get_area(way.to_area)
		if dest.is_solid(way.to_cell) or dest.targets().any(func(t: Array) -> bool: return t[2] == way.to_cell):
			return "Blocked arrival %s." % way
	if not expected.is_empty():
		return "Missing %s." % expected
	# Even if the gate is shut now, two steps will do once a legal ride ends.
	if room == CAR and allowed:
		var after: Array[Dictionary] = ElevatorCar.ways(state, room, 2.1)
		if after.size() != 1 or after[0].to_area != floor_id:
			return "Step out must lead to %s after arrival." % floor_id
		if floor_id != LOBBY and ElevatorCar.ways(state, floor_id, 2.1)[0].to_area != LOBBY:
			return "The service stairs must lead home."
	return ""


func test_save_halfway_and_call_the_empty_car_after_loading() -> String:
	var early: Dictionary = _books._state("called")
	early.car = { "from": "f2", "to": "f2", "left": 0.0 }
	if ElevatorCase.problem(early) == "":
		return "A car away from the lobby before running was accepted."
	return _with_farm(func() -> String:
		_by_control(false, "")
		if not GameState.elevator_go("f2").ok:
			return "Could not start the ride."
		GameClock.elapsed_days += 15.6 * MINUTE
		var tree: SceneTree = Engine.get_main_loop()
		var previous: Node = tree.current_scene
		var scene := Node.new()
		scene.scene_file_path = WalkAreaScene.SCENE_PATH
		tree.root.add_child(scene)
		tree.current_scene = scene
		# The same between two rooms, while the screen is still the car's.
		var shown: String = WalkAreaScene.area_id
		WalkAreaScene.area_id = CAR
		CoopWalkers.leave_area(HOST)
		var between: String = SaveGame.snapshot().scene
		WalkAreaScene.area_id = shown
		_by_control(false, "")
		var saved: Dictionary = SaveGame.snapshot()
		tree.current_scene = previous
		scene.free()
		if between != SceneSwitcher.VALLES_SCENE:
			return "A save between two rooms opened " + between
		var problem: String = SaveGame.restore(bytes_to_var(var_to_bytes(saved)))
		if problem != "" or SaveGame.open_scene != SceneSwitcher.VALLES_SCENE or not CoopWalkers.area_poses(CAR).is_empty():
			return "The ride should open empty in the canyon. " + problem
		var car: Dictionary = GameState.elevator_state.car
		if not is_equal_approx(ElevatorCase.car_height(car, GameClock.elapsed_days), 1300.0):
			return "The saved car lost its height."
		GameState._set_place(HOST, VallesDepth.ZONE, 0)
		GameClock.elapsed_days += 15.6 * MINUTE
		_by_control(true, "lobby")
		return "" if ElevatorCar.stands_at(car, GameClock.elapsed_days) == "f2" and GameState.elevator_call("lobby").ok else "The empty car never returned."
	)


func test_gate_bell_and_silent_sixth_swing() -> String:
	return _with_farm(func() -> String:
		var site: Site = Site.new()
		var car: WalkAreaScene = site._scene(CAR)
		var problem: String = _ride_in_scene(car)
		car.free()
		if problem != "":
			return problem
		var late: WalkAreaScene = site._scene("elevator_f5")
		var floor_room: ElevatorRoom = late._elevator
		late._update_elevator(0.15)
		if floor_room.landing.opened != 1.0 or floor_room.bell.lifted != 0.0 or floor_room.bell._struck >= 0.0 or late._hint.text.contains("bell"):
			problem = "A screen opened after arrival should find an open door and a quiet bell."
		late.free()
		return problem
	)


func _ride_in_scene(scene: WalkAreaScene) -> String:
	var room: ElevatorRoom = scene._elevator
	if room.car.opened != 1.0 or room.lever.notched != 0.0:
		return "The idle car should be open."
	var paths: Array[String] = []
	scene.change_scene = func(path: String) -> void: paths.append(path)
	scene.walker.position = scene.area.cell_to_world(Vector2i(1, 2))
	_by_control(false, "")
	scene.use_nearest()
	var page: ElevatorCarUI
	for child: Node in scene.get_children():
		if child is ElevatorCarUI:
			page = child
	if page == null or page._buttons.size() != 7 or page._buttons.top.text != "" or not page._buttons.top.disabled:
		return "The sixth notch should be blank and still."
	page._buttons.f5.pressed.emit()
	if not page.is_queued_for_deletion():
		return "The lever page should close at departure."
	scene.refresh()
	scene.use_stairs("out")
	if room.car.opened != 0.0 or room.lever.notched != 5.0 or not paths.is_empty() or scene._hint.text != "The car is still moving.":
		return "The gate and exit must be shut from the first tick."
	GameClock.elapsed_days += 27.96 * MINUTE
	scene.refresh()
	if not is_equal_approx(room.shaft.height_m, 2330.0):
		return "The shaft stopped at %s." % room.shaft.height_m
	GameClock.elapsed_days += 27.96 * MINUTE
	scene.refresh()
	if room.car.opened != 1.0 or room.lever.notched != 0.0 or scene._hint.text != "The bell strikes five times...and the hammer lifts again.":
		return "Floor 5 arrived with '%s'." % scene._hint.text
	var strikes: int = 0
	var raised: int = 0
	var was_up: bool = false
	for tick: int in 300:
		var up: bool = room.bell.lifted > 0.0
		if up and not was_up:
			raised += 1
		was_up = up
		room.bell.advance(0.01)
		scene._update_elevator(0.01)
		if room.bell._struck == 0.0:
			strikes += 1
	if strikes != 5 or raised != 6 or room.bell.lifted != 0.0 or not GameState.elevator_state.seen.is_empty():
		return "Expected five strikes, six swings and no mark, got %d and %d." % [strikes, raised]
	# A guest's clock may step back a little: the same arrival rings once.
	scene._toast("quiet")
	GameClock.elapsed_days -= MINUTE
	scene.refresh()
	GameClock.elapsed_days += MINUTE
	scene.refresh()
	if scene._hint.text != "quiet":
		return "The same arrival rang twice."
	scene.walker.position = scene.area.cell_to_world(Vector2i(2, 1))
	scene.use_nearest()
	if paths != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != "elevator_f5" or WalkAreaScene.arrive_cell != Vector2i(4, 2):
		return "Stepping out should reach Floor 5."
	return ""


func test_landing_lamp_and_two_second_ride() -> String:
	return _with_farm(func() -> String:
		GameState.elevator_state = _books._state("top")
		GameState.elevator_state.car = { "from": "f5", "to": "top", "left": GameClock.elapsed_days }
		var scene: WalkAreaScene = Site.new()._scene("elevator_top")
		var room: ElevatorRoom = scene._elevator
		var lamp: MeshInstance3D = room.button.parts.lamp
		var lit: Material = lamp.material_override
		var shut: bool = room.landing.opened == 0.0 and not scene._landing.enabled
		GameClock.elapsed_days += 4.08 * MINUTE
		scene.refresh()
		var open: bool = room.landing.opened == 1.0 and scene._landing.enabled and lit != lamp.material_override
		var rang: bool = scene._hint.text == "The bell strikes six times."
		scene.free()
		return "" if shut and open and rang else "The top must light, open and ring even on the shortest trip."
	)
