extends RefCounted
## Slice 534: the first two elevator quests, the look and the rack. Played by FarmCommands on a new
## farm loaded into GameState, which the car's harness saves first and puts back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const Car: GDScript = preload("res://tests/test_elevator_car.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const HOST: String = GameState.HOST_PLAYER_ID
const UP: String = ElevatorQuests.QUEST_ID
const FLOOR: String = "floor_by_floor"
const HOUR: float = 1.0 / 24.0
const RIGHT: Array = ["f1", "f3", "f2", "f4", "f5"]
const WRONG: Array = [[900, "no_load"], [1500, "all_load"], [450, "mars_weight"], [1150, "light"], [1250, "heavy"]]

var _books: Books = Books.new()
var _car: Car = Car.new()


# --- The farm and the hands -------------------------------------------------------

func _farm(level: int, check: Callable) -> String:
	return _car._with_farm(func() -> Variant:
		var fresh: Node = GameStateScript.new()
		fresh._set_up_farm(534)
		var why: String = _load(fresh.farm_to_dict())
		fresh.free()
		if why != "":
			return why
		GameState.elevator_state = ElevatorCase.clean()
		GameState.lab_xp = GameState.xp_for_level(level)
		return check.call())


## Mornings until Going Up has had its turn: it shares them with the other quests of a new farm.
func _morning_of_up() -> void:
	for _day: int in 30:
		_morning()
		if _taken(UP):
			return


func _load(saved: Dictionary) -> String:
	var why: String = GameState.farm_from_dict(bytes_to_var(var_to_bytes(saved)))
	GameState.local_player_id = HOST
	GameState.rover_zone = VallesDepth.ZONE
	GameState.rover_depth = 0
	GameState._set_place(HOST, VallesDepth.ZONE, 0)
	return why


func _morning() -> void:
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0
	GameState._on_day_started(GameClock.get_day_index())
	GameClock.elapsed_days += 2.0 * HOUR


func _room_with(station: String) -> String:
	for room: String in ElevatorRooms.CELLS:
		if (ElevatorRooms.CELLS[room] as Dictionary).has(station):
			return room
	return ""


func _at(room: String, station: String) -> void:
	_car._stand(room, ElevatorRooms.CELLS[room][station])


func _do(action: StringName, args: Array) -> Dictionary:
	return FarmCommands.execute(HOST, action, args)


func _look(room: String, what: String) -> Dictionary:
	_at(room, what)
	return _do(&"elevator_look", [what])


func _weigh(kg: int) -> Dictionary:
	_at(LOBBY, "rack")
	return _do(&"elevator_weigh", [kg])


## All five floors by car, each plate read there. "" or what went wrong.
func _ride_and_read_the_plates() -> String:
	for place: String in ElevatorCase.FLOORS:
		_at(CAR, "lever")
		var got: Dictionary = _do(&"elevator_go", [place])
		if not got.ok:
			return "The ride to %s was refused: %s." % [place, got]
		GameClock.elapsed_days += 1.5 * HOUR
		got = _look(ElevatorRooms.PREFIX + place, "plate")
		if not got.ok or place not in GameState.elevator_state.stops:
			return "The plate of %s didn't count: %s." % [place, got]
	return ""


## The book read at both ends and the tags hung, by the commands.
func _read_and_hang() -> String:
	for place: String in ElevatorCase.FLOORS:
		for room: String in [ElevatorRooms.PREFIX + place, LOBBY]:
			_at(room, "port")
			var row: Dictionary = _do(&"elevator_read", ["first", true])
			if not row.ok:
				return "No reading in %s: %s." % [room, row]
	_at(LOBBY, "card")
	var got: Dictionary = _do(&"elevator_answer", ["order", ElevatorSheet.packed(RIGHT)])
	return "" if got.ok else "The order was refused: %s." % got


func _taken(id: String) -> bool:
	return GameState.quest_state.has(id)


func _done(id: String) -> bool:
	return _taken(id) and int(GameState.quest_state[id]["done"]) >= 0


func _steps(id: String) -> Array:
	return GameState.quest_state[id]["steps_done"] if _taken(id) else []


func _points(id: String) -> int:
	return int((GameState.quest_points.get(HOST, {}) as Dictionary).get(id, 0))


func _step(quest: String, id: String) -> Dictionary:
	var row: Dictionary = DataManager.get_record(QuestEngine.TABLE, quest, QuestEngine.SECTION)
	for step: Dictionary in row.get("steps", []):
		if step["id"] == id:
			return step
	return {}


func _holds(quest: String, step: String) -> bool:
	return QuestEngine.check_value(GameState, _step(quest, step), GameState.players_present()) > 0


func _all() -> String:
	return var_to_str([GameState.elevator_state, GameClock.elapsed_days, GameState.credits])


func _hint(slip: String) -> String:
	return ElevatorCase.hint("weigh", { "slip": slip })


# --- The two quests -----------------------------------------------------------------

func test_both_quests_by_commands_on_a_new_farm() -> String:
	return _farm(11, func() -> String:
		_morning()
		if _taken(UP) or _taken(FLOOR):
			return "Lab 11 should get nothing."
		_look(LOBBY, "gate")
		if GameState.elevator_stage != "":
			return "Without the quest the card changes nothing."
		GameState.lab_xp = GameState.xp_for_level(12)
		_look(LOBBY, "gate")
		if _taken(UP):
			return "The quest comes in the morning, not on top of a command."
		_morning_of_up()
		if not _taken(UP) or _taken(FLOOR):
			return "Lab 12 should bring Going Up alone."
		if not GameState.phone_log.any(func(line: String) -> bool: return line.begins_with("ORIN: ") and line.contains("Going Up")):
			return "Orin should have phoned: %s." % [GameState.phone_log.slice(-3)]
		_look(LOBBY, "gate")
		if GameState.elevator_stage != "called" or "door" not in _steps(UP):
			return "The gate should call the elevator: %s, %s." % [GameState.elevator_stage, _steps(UP)]
		var got: Dictionary = _weigh(ElevatorCase.WEIGHT_RIGHT)
		if not got.ok or "weight" not in _steps(UP):
			return "The right weight should run the car: %s." % got
		var why: String = _ride_and_read_the_plates()
		if why != "":
			return why
		if "ride" not in _steps(UP) or _done(UP):
			return "Five plates should leave only the telling: %s." % [_steps(UP)]
		var credits: int = GameState.credits
		var xp: int = GameState.lab_xp
		_look(LOBBY, "tubes")
		if not _done(UP) or GameState.credits != credits or GameState.lab_xp - xp != 70 or _points(UP) != 1:
			return "Going Up pays 0 CR, 70 lab XP and 1 point: %d, %d, %d." % [GameState.credits - credits, GameState.lab_xp - xp, _points(UP)]
		xp = GameState.lab_xp
		_look(LOBBY, "tubes")
		if GameState.lab_xp != xp or _points(UP) != 1:
			return "Told twice, paid once."
		_morning()  # The first audit pays lab XP of its own.
		GameState.lab_xp = GameState.xp_for_level(15)
		_morning()
		if GameState.lab_level() != 15 or _taken(FLOOR):
			return "Not at lab 15: level %d, %s." % [GameState.lab_level(), GameState.phone_log.slice(-4)]
		GameState.lab_xp = GameState.xp_for_level(16)
		_morning()
		if not _taken(FLOOR) or _done(FLOOR):
			return "Lab 16 should bring Floor by Floor."
		xp = GameState.lab_xp
		credits = GameState.credits
		why = _read_and_hang()
		if why != "":
			return why
		if not _done(FLOOR) or GameState.credits != credits or GameState.lab_xp - xp != 90 or _points(FLOOR) != 1:
			return "Floor by Floor pays 0 CR, 90 lab XP and 1 point: %s, %d." % [_steps(FLOOR), GameState.lab_xp - xp]
		return "" if GameState.elevator_state.seen.is_empty() else "Nobody looked at a clue.")


func test_floor_by_floor_waits_for_going_up() -> String:
	return _farm(16, func() -> String:
		_morning_of_up()
		_morning()
		return "" if _taken(UP) and not _taken(FLOOR) else "Only Going Up should be open.")


func test_each_step_holds_from_its_own_stage_on() -> String:
	return _farm(16, func() -> String:
		var order: Array = ElevatorCase.ORDER
		for row: Array in [[UP, "door", "called"], [UP, "weight", "running"], [FLOOR, "order", "ordered"]]:
			for stage: String in order:
				GameState.elevator_state.stage = stage
				if _holds(row[0], row[1]) != (order.find(stage) >= order.find(row[2])):
					return "Step %s is wrong at '%s'." % [row[1], stage]
		for stage: String in order.slice(order.find("running")):
			GameState.elevator_state = ElevatorCase.clean()
			GameState.elevator_state.stage = stage
			var stops: Array = GameState.elevator_state.stops
			for place: String in ElevatorCase.FLOORS:
				if _holds(UP, "ride") or _holds(UP, "told"):
					return "Too few plates at '%s': %s." % [stage, stops]
				stops.append(place)
			if not _holds(UP, "ride") or _holds(UP, "told"):
				return "Five plates should be the ride at '%s'." % stage
			stops.append(ElevatorCase.LOBBY)
			if not _holds(UP, "ride") or not _holds(UP, "told"):
				return "Told should hold both at '%s'." % stage
		for stage: String in order:
			GameState.elevator_state = ElevatorCase.clean()
			GameState.elevator_state.stage = stage
			if _holds(FLOOR, "read") != (order.find(stage) >= order.find("ordered")):
				return "With no readings, 'read' is wrong at '%s'." % stage
			GameState.elevator_state.readings = _books._rows()
			if not _holds(FLOOR, "read"):
				return "Every floor has its pair at '%s'." % stage
		return "")


func test_a_farm_already_ahead_finishes_both_once() -> String:
	for stage: String in ["running", "ordered", "top"]:
		var why: String = _farm(16, func() -> String:
			# A book of slices 530 to 533, which had no stops and nothing that came later.
			var book: Dictionary = _books._state(stage)
			for later: String in ["stops", "wrong", "up", "swap_wrong", "rested", "left", "left_wrong", "why", "stop_wrong", "tea_day", "seeds"]:
				book.erase(later)
			book.car = { "from": "lobby", "to": "lobby", "left": 0.0 }
			GameState.elevator_state = book
			var problem: String = _load(GameState.farm_to_dict())
			if problem != "":
				return "The old save should load: %s." % problem
			if GameState.elevator_state.get("stops") != [] or _taken(UP) or _taken(FLOOR):
				return "It should load with no stops and no quest."
			_morning()
			if not _taken(UP) or "weight" not in _steps(UP):
				return "Going Up should come with the car already running: %s." % [_steps(UP)]
			problem = _ride_and_read_the_plates()
			if problem != "":
				return problem
			var xp: int = GameState.lab_xp
			_look(LOBBY, "tubes")
			if not _done(UP) or GameState.lab_xp - xp != 70:
				return "Going Up should finish for 70 lab XP: %s." % [_steps(UP)]
			_morning()
			if not _taken(FLOOR):
				return "Floor by Floor should come."
			if not _done(FLOOR):
				problem = _read_and_hang()
				if problem != "":
					return problem
			if not _done(FLOOR):
				return "Floor by Floor should be finished: %s." % [_steps(FLOOR)]
			var paid: Array = [GameState.quest_state[UP]["done"], GameState.quest_state[FLOOR]["done"], _points(UP), _points(FLOOR)]
			_morning()
			_morning()
			xp = GameState.lab_xp
			_look(LOBBY, "tubes")
			if paid.slice(2) != [1, 1] or GameState.lab_xp != xp \
					or paid != [GameState.quest_state[UP]["done"], GameState.quest_state[FLOOR]["done"], _points(UP), _points(FLOOR)]:
				return "Each should be paid once: %s." % [paid]
			return "")
		if why != "":
			return "At '%s': %s" % [stage, why]
	return ""


# --- The rack -------------------------------------------------------------------------

func test_each_wrong_total_costs_one_hour_once() -> String:
	return _farm(12, func() -> String:
		GameState.elevator_state.stage = "called"
		var said: Array[String] = []
		for row: Array in WRONG:
			var want: String = _hint(row[1])
			if want == "" or want in said:
				return "Each total wants its own hint: %s." % [row]
			said.append(want)
			var now: float = GameClock.elapsed_days
			var miss: int = GameState.elevator_state.miss
			var credits: int = GameState.credits
			var got: Dictionary = _weigh(row[0])
			var state: Dictionary = GameState.elevator_state
			if got.ok or got.line != want or state.weights != row[0] or state.miss != mini(miss + 1, ElevatorCase.MAX_MISS) \
					or not is_equal_approx(GameClock.elapsed_days, now + HOUR) or GameState.credits != credits or state.stage != "called":
				return "%s gave %s, %s." % [row, got, state]
			var before: String = _all()
			got = _weigh(row[0])
			if got.ok or got.line != want or _all() != before:
				return "The same total again should be free: %s." % [row]
		var before_days: float = GameClock.elapsed_days
		var money: int = GameState.credits
		var right: Dictionary = _weigh(ElevatorCase.WEIGHT_RIGHT)
		if not right.ok or right.line != ElevatorQuests.line("set") or GameState.elevator_stage != "running" \
				or GameState.elevator_state.weights != ElevatorCase.WEIGHT_RIGHT or GameClock.elapsed_days != before_days or GameState.credits != money:
			return "1200 should run the car, free: %s." % right
		var held: String = _all()
		for kg: int in [900, ElevatorCase.WEIGHT_RIGHT]:
			var late: Dictionary = _weigh(kg)
			if not late.ok or late.line != ElevatorQuests.line("already_set") or _all() != held:
				return "A late word changes nothing: %s." % late
		return "")


func test_rack_refusals_are_free() -> String:
	return _farm(12, func() -> String:
		var refused: Callable = func(kg: int, want: String, who: String) -> String:
			var before: String = _all()
			var got: Dictionary = GameState.elevator_weigh(kg, who)
			return "" if not got.ok and got.line == want and _all() == before else "%s by %s gave %s." % [kg, who, got]
		_at(LOBBY, "rack")
		var why: String = refused.call(ElevatorCase.WEIGHT_RIGHT, ElevatorRoom.say("gate"), HOST)
		if why != "":
			return why
		GameState.elevator_state.stage = "called"
		for bad: int in [925, -50, 2050, 1201, 9223372036854775807]:
			why = refused.call(bad, ElevatorQuests.line("bad_weight"), HOST)
			if why != "":
				return why
		# Anything but a whole number is turned away before the rules see it.
		for bad: Variant in [1200.0, true, null, "1200", [1200], 1e300, INF, NAN]:
			var before: String = _all()
			var got: Dictionary = _do(&"elevator_weigh", [bad])
			if got.get("ok", true) or _all() != before:
				return "%s gave %s." % [bad, got]
		why = refused.call(1200, ElevatorCar.line("players_only"), GameState.MANAGER_ID)
		if why != "":
			return why
		FarmCommands.guest = true
		why = refused.call(1200, ElevatorQuests.line("not_host"), HOST)
		FarmCommands.guest = false
		if why != "":
			return why
		var area: Object = WalkArea.get_area(LOBBY)
		var rack: Vector3 = area.cell_to_world(ElevatorRooms.CELLS[LOBBY]["rack"])
		var far: String = ""
		for station: String in ElevatorRooms.CELLS[LOBBY]:
			if area.cell_to_world(ElevatorRooms.CELLS[LOBBY][station]).distance_to(rack) > WalkArea.REACH_M:
				far = station
		if far == "":
			return "No station is out of the rack's reach."
		_at(LOBBY, far)
		why = refused.call(1200, ElevatorQuests.line("near"), HOST)
		if why != "":
			return why
		_at(CAR, "lever")
		return refused.call(1200, ElevatorQuests.line("wrong_room"), HOST))


func test_a_full_evening_says_the_same_for_right_and_wrong() -> String:
	return _farm(12, func() -> String:
		GameState.elevator_state.stage = "called"
		_at(LOBBY, "rack")
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - GameClock.BEFORE_MORNING_DAYS - HOUR / 2.0
		var before: String = _all()
		for kg: int in [ElevatorCase.WEIGHT_RIGHT, 900, 1500]:
			var got: Dictionary = _do(&"elevator_weigh", [kg])
			if got.ok or got.line != GameState.NO_TIME_TONIGHT or _all() != before:
				return "%d late in the evening gave %s." % [kg, got]
		return "")


func test_the_hint_survives_a_save() -> String:
	return _farm(12, func() -> String:
		GameState.elevator_state.stage = "called"
		if ElevatorQuests.last_hint(GameState.elevator_state) != "":
			return "A fresh card shows no hint, though the rack stands at 900."
		_weigh(900)
		var why: String = _load(GameState.farm_to_dict())
		if why != "":
			return why
		return "" if ElevatorQuests.last_hint(GameState.elevator_state) == _hint("no_load") else "The hint was lost.")


# --- Looking ----------------------------------------------------------------------------

func test_the_gate_plates_and_tubes() -> String:
	return _farm(12, func() -> String:
		var count: Array = [0]
		var tally: Callable = func() -> void: count[0] += 1
		GameState.elevator_changed.connect(tally)
		var why: String = _check_looks(count)
		GameState.elevator_changed.disconnect(tally)
		return why)


func _check_looks(count: Array) -> String:
	_morning_of_up()
	count[0] = 0
	var first: Dictionary = _look(LOBBY, "gate")
	var again: Dictionary = _look(LOBBY, "gate")
	if GameState.elevator_stage != "called" or not first.ok or again != first or count[0] != 1:
		return "The gate should call once: %s, %s, %d." % [first, again, count[0]]
	GameState.elevator_state.stage = "running"
	GameState.elevator_state.weights = ElevatorCase.WEIGHT_RIGHT
	var before: String = _all()
	# Refusals: a stop that isn't one, the wrong room, out of reach, not on foot, the guest's side.
	_at(LOBBY, "tubes")
	for refusal: Array in [["top", "wrong_room", HOST], ["plate", "wrong_room", HOST], ["gate", "near", HOST]]:
		var got: Dictionary = GameState.elevator_look(refusal[0], refusal[2])
		if got.ok or got.line != ElevatorQuests.line(refusal[1]) or _all() != before:
			return "%s should be refused: %s." % [refusal, got]
	if GameState.elevator_look("tubes", GameState.MANAGER_ID).ok:
		return "The Manager is not on foot."
	FarmCommands.guest = true
	var no: Dictionary = GameState.elevator_look("tubes", HOST)
	FarmCommands.guest = false
	if no.ok or no.line != ElevatorQuests.line("not_host") or _all() != before:
		return "A guest's own game should not look: %s." % no
	count[0] = 0
	first = _look("elevator_f1", "plate")
	again = _look("elevator_f1", "plate")
	if GameState.elevator_state.stops != ["f1"] or again != first or first.line != ElevatorQuests.line("plates/1") or count[0] != 1:
		return "One plate, one stop: %s, %s." % [GameState.elevator_state.stops, first]
	var top: String = ElevatorRooms.PREFIX + "top"
	if (ElevatorRooms.CELLS.get(top, {}) as Dictionary).has("plate"):
		_look(top, "plate")
	for place: String in ["f2", "f3", "f4"]:
		_look(ElevatorRooms.PREFIX + place, "plate")
	var short: Dictionary = _look(LOBBY, "tubes")
	if short.line != ElevatorQuests.line("ride") or GameState.elevator_state.stops != ["f1", "f2", "f3", "f4"]:
		return "Four floors are not all: %s, %s." % [short, GameState.elevator_state.stops]
	_look("elevator_f5", "plate")
	count[0] = 0
	first = _look(LOBBY, "tubes")
	again = _look(LOBBY, "tubes")
	if ElevatorCase.LOBBY not in GameState.elevator_state.stops or GameState.elevator_state.stops.size() != 6 \
			or first.line != ElevatorQuests.line("told") or again != first or count[0] != 1:
		return "Telling should be kept once: %s, %s." % [GameState.elevator_state.stops, first]
	return ""


func test_the_clues_are_remembered_and_never_pointed_out() -> String:
	return _farm(16, func() -> String:
		var bell: String = _room_with("bell")
		var keys: String = _room_with("keys")
		GameState.elevator_state.stage = "called"
		for what: String in ["lever", "bell", "keys"]:
			_look(_room_with(what), what)
		if not GameState.elevator_state.seen.is_empty():
			return "Nothing is remembered before the car runs."
		GameState.elevator_state.stage = "running"
		GameState.elevator_state.car = { "from": "lobby", "to": "f1", "left": GameClock.elapsed_days - 1.0 }
		var got: Dictionary = _look(bell, "bell")
		if got.line != ElevatorRoom.say("bell") or not GameState.elevator_state.seen.is_empty():
			return "Away from Floor 5 the bell has its old words: %s." % got
		GameState.elevator_state.car = { "from": "lobby", "to": "f5", "left": GameClock.elapsed_days - 1.0 }
		var first: Dictionary = _look(bell, "bell")
		var held: String = _all()
		if first.line != ElevatorQuests.line("bell") or _look(bell, "bell") != first or _all() != held:
			return "The bell should count at Floor 5, once: %s." % first
		if _look(keys, "keys").line != ElevatorQuests.line("hook"):
			return "The key board has its line."
		GameState.elevator_state.car = { "from": "lobby", "to": "f5", "left": GameClock.elapsed_days }
		got = _look(CAR, "lever")
		if not got.ok or got.line != ElevatorQuests.line("notch"):
			return "The notch should count in a moving car: %s." % got
		var seen: Array = GameState.elevator_state.seen.duplicate()
		seen.sort()
		if seen != ["bell", "hook", "notch"]:
			return "Three clues: %s." % [seen]
		var values: Callable = func() -> Array:
			var out: Array = []
			for row: Array in [[UP, "door"], [UP, "weight"], [UP, "ride"], [UP, "told"], [FLOOR, "read"], [FLOOR, "order"]]:
				out.append(_holds(row[0], row[1]))
			return out
		var with_clues: Array = values.call()
		GameState.elevator_state.seen.clear()
		return "" if values.call() == with_clues else "No step may depend on a clue.")
