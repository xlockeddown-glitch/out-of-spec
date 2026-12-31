extends RefCounted
## One shared car, with the claim tests' real sessions and a clock for each guest.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const LOBBY: String = ElevatorRooms.LOBBY_ID
const CAR: String = ElevatorRooms.CAR_ID
const HOUR: float = 1.0 / 24.0

var _net: Net = Net.new()


func _id(end: Node) -> String:
	return end.commands.state.local_player_id


func _start(farm: GameStateScript) -> void:
	CoopSession.players.assign(_net._host_end.players)
	farm.elevator_state = ElevatorCase.clean()
	farm.elevator_state.stage = "running"
	farm.elevator_state.weights = 1200
	for who: String in farm.players_present():
		farm._set_place(who, VallesDepth.ZONE, 0)
		farm._walkers().out.erase(who)


func _stand(who: String, room: String) -> void:
	var station: String = "lever" if room == CAR else ("gate" if room == LOBBY else "call")
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	_net._host_end.commands.walkers.enter_area(who, room, [at.x, at.y, at.z, 0.0, 0.0])


func test_simultaneous_calls_and_a_repeated_press() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest did not join."
		_start(farm)
		_stand(_id(one), "elevator_f1")
		_stand(_id(two), "elevator_f3")
		var trips: Array[String] = []
		farm.elevator_changed.connect(func() -> void: trips.append(farm.elevator_state.car.to))
		var now: float = GameClock.elapsed_days
		var first: Array = _net._request(one, &"elevator_call", ["f1"])
		var second: Array = _net._request(two, &"elevator_call", ["f3"])
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both callers should hear back."
		if first[0].ok == second[0].ok or trips != ["f1" if first[0].ok else "f3"] or now != GameClock.elapsed_days:
			return "The calls started %s: %s, %s." % [trips, first, second]
		var refused: Dictionary = second[0] if first[0].ok else first[0]
		if refused.line != ElevatorCar.line("moving"):
			return "The other caller heard %s." % refused
		GameClock.elapsed_days += HOUR
		_stand(_id(one), CAR)
		var go: Variant = _net._ask(one, &"elevator_go", ["f4"])
		var started: Dictionary = farm.elevator_state.car.duplicate()
		var repeated: Variant = _net._ask(one, &"elevator_go", ["f4"])
		if not go.ok or repeated.ok or repeated.line != ElevatorCar.line("moving") or trips.size() != 2 or started != farm.elevator_state.car:
			return "A repeated press changed the ride: %s, %s." % [go, repeated]
		return ""
	)


func test_riders_keep_the_car_until_they_leave_or_drop() -> String:
	return _net._play(func(farm: GameStateScript, caller: Node) -> String:
		var rider: Node = _net._join()
		if rider == null:
			return "The rider did not join."
		_start(farm)
		var who: String = _id(rider)
		var walkers: Node = farm._walkers()
		_stand(_id(caller), "elevator_f1")
		_stand(who, CAR)
		var held: Dictionary = farm.elevator_state.duplicate(true)
		var blocked: Variant = _net._ask(caller, &"elevator_call", ["f1"])
		if blocked.ok or blocked.line != "Someone is riding. The car will come when they get out." or held != farm.elevator_state:
			return "A rider should keep the car: %s." % blocked
		walkers.leave_area(who)
		if not _net._ask(caller, &"elevator_call", ["f1"]).ok:
			return "An empty car should come."
		GameClock.elapsed_days += HOUR
		_stand(who, CAR)
		_stand(_id(caller), LOBBY)
		if _net._ask(caller, &"elevator_call", ["lobby"]).ok:
			return "There is a rider again."
		rider.leave()
		if not _net._both(func() -> bool: return who not in _net._host_end.players):
			return "The rider never left."
		if walkers.is_in_area(who) or walkers._left_room.has(who) or farm._air_stay.has(who):
			return "A dropped rider was remembered."
		return "" if _net._ask(caller, &"elevator_call", ["lobby"]).ok else "A dropped rider kept the car."
	)


## The guest takes the door on the wire. The host takes the same door locally.
func _through(farm: GameStateScript, guest: Node, room: String, cell: Vector2i) -> bool:
	var walkers: Node = farm._walkers()
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	guest.walk([at.x, at.y, at.z, 0.0, 0.0, room])
	if not _net._both(func() -> bool: return walkers.is_in_area(_id(guest), room)):
		return false
	walkers.leave_area(farm.local_player_id)
	walkers.enter_area(farm.local_player_id, room, [at.x, at.y, at.z, 0.0, 0.0])
	return true


func test_together_to_every_floor_and_down_the_service_stairs() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		for place: String in ElevatorCase.FLOORS:
			for who: String in [farm.local_player_id, _id(guest)]:
				_stand(who, LOBBY)
			if place != "f1":
				if not _net._ask(guest, &"elevator_call", ["lobby"]).ok:
					return "The empty car could not come back before %s." % place
				GameClock.elapsed_days += HOUR
			if not _through(farm, guest, CAR, Vector2i(2, 2)):
				return "The guest missed the car for %s." % place
			var rider: Node = guest if place in ["f1", "f3", "f5"] else _net._host_end
			if not _net._ask(rider, &"elevator_go", [place]).ok or farm._walkers().area_poses(CAR).size() != 2:
				return "Both should be riding to %s." % place
			GameClock.elapsed_days += HOUR
			var cell := Vector2i(5 if place == "f2" else 4, 2)
			if not _through(farm, guest, "elevator_" + place, cell):
				return "The guest could not step out at %s." % place
			if not _through(farm, guest, LOBBY, ElevatorRooms.FROM_FLOOR):
				return "The stairs failed at %s." % place
		return ""
	)


func test_join_halfway_and_arrive_by_the_clock_alone() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		_stand(_id(guest), CAR)
		_stand(farm.local_player_id, CAR)
		if not _net._ask(guest, &"elevator_go", ["f4"]).ok:
			return "The guest could not take both riders."
		GameClock.elapsed_days += 22.2 / 1440.0
		var late: Node = _net._join()
		if late == null:
			return "The late guest did not join."
		var copy: GameStateScript = late.commands.state
		# _play holds the host's clock, so the late guest's must be the same to the last digit.
		var host_height: float = ElevatorCase.car_height(farm.elevator_state.car, GameClock.elapsed_days)
		var seen: float = ElevatorCase.car_height(copy.elevator_state.car, _net._days[late])
		if copy.elevator_state != farm.elevator_state or host_height != seen:
			return "The late guest saw %s, the host %s." % [seen, host_height]
		GameClock.elapsed_days += 22.2 / 1440.0
		_net._host_end.send_state({ "clock": FarmSync.clock(farm) })
		if not _net._both(func() -> bool: return ElevatorCar.stands_at(copy.elevator_state.car, _net._days[late]) == "f4"):
			return "The late guest never saw the arrival."
		return "" if farm._walkers().area_poses(CAR).size() == 2 else "The ride lost a passenger."
	)


func _say(who: String, room: String, cell: Vector2i, now: int) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	_net._host_end.commands.walkers.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, room], now)


func test_entry_uses_the_door_open_at_departure() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		var walkers: Node = farm._walkers()
		var who: String = _id(guest)
		var floor_id: String = "elevator_f2"
		var cell := Vector2i(5, 2)
		var now: int = Time.get_ticks_msec()
		farm.elevator_state.car = { "from": "f3", "to": "f3", "left": 0.0 }
		for from: String in ["", "elevator_f1", CAR]:
			if from != "":
				_stand(who, from)
			_say(who, floor_id, cell, now)
			if walkers._area_of(who) != from:
				return "Floor 2 let someone in from '%s'." % from
		farm.elevator_state.car = { "from": "f2", "to": "f2", "left": 0.0 }
		_say(who, floor_id, Vector2i(1, 4), now)
		if not walkers.is_in_area(who, CAR):
			return "The wrong cell was accepted."
		walkers.leave_area(who, now)
		_say(who, floor_id, cell, now + WalkersScript.ARRIVAL_MS + 1)
		if walkers.is_in_area(who):
			return "An expired door was accepted."
		_stand(who, CAR)
		walkers.leave_area(who, now)
		_stand(farm.local_player_id, LOBBY)
		if not farm.elevator_call("lobby").ok:
			return "Nobody was left in the car."
		_say(who, floor_id, cell, now + 1)
		if not walkers.is_in_area(who, floor_id):
			return "A walker who stepped out in time missed Floor 2."
		_say(who, CAR, Vector2i(2, 2), now + 2)
		if walkers.is_in_area(who, CAR):
			return "A walker boarded after departure."
		GameClock.elapsed_days += HOUR
		_stand(who, LOBBY)
		walkers.leave_area(who, now + 3)
		_stand(farm.local_player_id, CAR)
		if not farm.elevator_go("f5").ok:
			return "The host could not pull the lever."
		_say(who, CAR, Vector2i(2, 2), now + 4)
		return "" if walkers.is_in_area(who, CAR) else "A walker who boarded in time missed the ride."
	)


func test_one_hour_of_grace_across_rooms_for_host_and_guest() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		for who: String in [farm.local_player_id, _id(guest)]:
			for hours: float in [0.6, 0.3]:
				var why: String = _stay(farm, who, hours)
				if why != "":
					return why
		return ""
	)


func _stay(farm: GameStateScript, who: String, hours: float) -> String:
	var walkers: Node = farm._walkers()
	farm._set_place(who, ZonePresence.FARM, 0)
	GameClock.elapsed_days += 1.1 * HOUR
	farm._set_place(who, VallesDepth.ZONE, 0)
	GameClock.elapsed_days += 0.2 * HOUR
	var used: float = farm.cold_of(who)
	if used <= 0.0:
		return "No air used in the hub."
	for room: String in [LOBBY, CAR]:
		walkers.enter_area(who, room)
		GameClock.elapsed_days += hours * HOUR
		walkers.leave_area(who)
	var expected: float = 0.0 if hours == 0.6 else used
	if not is_equal_approx(farm.cold_of(who), expected):
		return "%s after two stays of %s h: expected %s, got %s." % [who, hours, expected, farm.cold_of(who)]
	if farm.report_place(VallesDepth.ZONE, 0, who) != "" or farm._air_stay.has(who):
		return "Back in the rover, the stay should end."
	if hours == 0.3:
		for hop: int in 10:
			walkers.enter_area(who, LOBBY)
			GameClock.elapsed_days += 0.01 * HOUR
			walkers.leave_area(who)
			if not is_equal_approx(farm.cold_of(who), used):
				return "Hop %d refilled %s's suit." % [hop, who]
			if farm.report_place(VallesDepth.ZONE, 0, who) != "":
				return "The hub report failed."
	return ""


## Walk messages can be late or lost, and a guest's clock may be a little ahead.
func test_a_late_or_lost_word_never_shuts_a_guest_out() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		var walkers: Node = farm._walkers()
		var who: String = _id(guest)
		var here := Vector2i(2, 2)
		var now: int = Time.get_ticks_msec()
		for lost: bool in [false, true]:
			# Through the lobby's gate just as the host pulls the lever.
			farm.elevator_state.car = { "from": "lobby", "to": "lobby", "left": 0.0 }
			_stand(who, LOBBY)
			_say(who, LOBBY, Vector2i(5, 1), now)
			_stand(farm.local_player_id, CAR)
			if not farm.elevator_go("f4").ok:
				return "The host could not pull the lever."
			if not lost:
				walkers.leave_area(who, now + 100)
			_say(who, CAR, here, now + 900)
			if not walkers.is_in_area(who, CAR):
				return "A guest who boarded in time was left out (word lost: %s)." % lost
			walkers.leave_area(who, now + 1000)
		# Their screen could not open the next room: back where they stood, and nowhere else.
		GameClock.elapsed_days += HOUR
		_stand(who, CAR)
		walkers.leave_area(who, now)
		_say(who, CAR, ElevatorRooms.CELLS[CAR].lever, now + 1500)
		if not walkers.is_in_area(who, CAR):
			return "A guest whose way out failed should be back in the car."
		# Their clock says the car is there; the host's is a moment behind.
		farm.elevator_state.car = { "from": "f4", "to": "f1", "left": GameClock.elapsed_days }
		var ride: float = ElevatorCase.ride_days("f4", "f1")
		GameClock.elapsed_days += ride / 2.0
		_stand(who, CAR)
		walkers.leave_area(who, now + 2000)
		_say(who, "elevator_f1", Vector2i(4, 2), now + 2001)
		if walkers.is_in_area(who):
			return "Nobody steps out halfway."
		_stand(who, CAR)
		GameClock.elapsed_days += ride / 2.0 - 1.0 / 1440.0
		walkers.leave_area(who, now + 3000)
		_say(who, "elevator_f1", Vector2i(4, 2), now + 3001)
		return "" if walkers.is_in_area(who, "elevator_f1") else "A guest a moment ahead of the host was shut out."
	)


## Poses from the old room can still come in after the lever, before the word that they went through.
func test_poses_after_the_lever_keep_the_gate_for_a_moment_only() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		var walkers: Node = farm._walkers()
		var who: String = _id(guest)
		var gate := Vector2i(5, 1)
		var grace: int = 2 * WalkersScript.STILL_MS
		var now: int = Time.get_ticks_msec()
		_stand(farm.local_player_id, CAR)
		# [when the poses after the lever come, whether the word that they left comes, may they board]
		for turn: Array in [
			[[50], true, true], [[50], false, true], [[50, 100, 1000, grace - 100], true, true],
			[[500, 1000, 1500, grace, grace + 500], true, false], [[500, 1000, 1500, grace, grace + 500], false, false],
		]:
			now += 100000
			walkers.forget_room(who)
			farm.elevator_state.car = { "from": "lobby", "to": "lobby", "left": 0.0 }
			_stand(who, LOBBY)
			_say(who, LOBBY, gate, now)
			if not farm.elevator_go("f4").ok:
				return "The host could not pull the lever."
			var last: int = now
			for after: int in turn[0]:
				last = now + after
				_say(who, LOBBY, gate, last)
				if walkers._area_at[who] != last:
					return "The pose %d ms after the lever was refused." % after
			if turn[1]:
				walkers.leave_area(who, last + 10)
			_say(who, CAR, Vector2i(2, 2), last + 20)
			if walkers.is_in_area(who, CAR) != turn[2]:
				return "Poses %s ms after the lever, word %s: boarded should be %s." % turn
		return ""
	)


# --- Slice 533: reading and answering ------------------------------------------------------

const Books: GDScript = preload("res://tests/test_elevator_case.gd")
const Sheet: GDScript = preload("res://tests/test_elevator_sheet.gd")


func _stand_at(who: String, room: String, station: String) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	_net._host_end.commands.walkers.enter_area(who, room, [at.x, at.y, at.z, 0.0, 0.0])


## A bare request with room in every link's bucket.
func _send(end: Node, action: StringName, args: Array) -> Array:
	for link: Dictionary in _net._host_end._links.values():
		link["tokens"] = float(_net.SessionScript.BURST)
	return _net._request(end, action, args)


func test_guest_and_host_read_in_the_same_frame() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		for who: String in [farm.local_player_id, _id(guest)]:
			_stand_at(who, "elevator_f3", "port")
		var first: Array = _send(guest, &"elevator_read", ["first", true])
		var second: Array = _send(_net._host_end, &"elevator_read", ["first", true])
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both should hear back."
		if not first[0].ok or not second[0].ok or first[0].row != second[0].row or farm.elevator_state.readings != [first[0].row]:
			return "One minute, one row: %s, %s." % [first, second]
		GameClock.elapsed_days += 1.0 / 1440.0
		var own: Variant = _net._ask(guest, &"elevator_read", ["first", true])
		if not own.ok or own.row.by != _id(guest) or farm.elevator_state.readings.size() != 2:
			return "The guest's own reading: %s." % own
		# In another room, of another place.
		_stand_at(_id(guest), LOBBY, "port")
		var down: Variant = _net._ask(guest, &"elevator_read", ["first", true])
		if not down.ok or down.row.place != "lobby":
			return "The guest in the lobby read %s." % down
		if _net._ask(guest, &"elevator_read", ["second", true]).ok or _net._ask(guest, &"elevator_read", ["first", false]).ok:
			return "No second barometer and no gauge there."
		if not _net._both(func() -> bool: return guest.commands.state.elevator_state == farm.elevator_state):
			return "The guest's book differs."
		var late: Node = _net._join()
		if late == null or late.commands.state.elevator_state.readings != farm.elevator_state.readings:
			return "A late guest should have every reading."
		return ""
	)


func test_the_hosts_clock_picks_the_minute() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_start(farm)
		_stand_at(_id(guest), "elevator_f1", "port")
		_net._days[guest] = GameClock.elapsed_days + 5.0 * HOUR
		var got: Variant = _net._ask(guest, &"elevator_read", ["first", true])
		return "" if got.ok and got.row.at == ElevatorCase.minute_at(GameClock.elapsed_days) else "The guest's own clock was used: %s." % got
	)


func test_answers_over_the_wire() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest did not join."
		_start(farm)
		farm.elevator_state.readings = Books.new()._rows()
		for who: String in [farm.local_player_id, _id(one), _id(two)]:
			_stand_at(who, LOBBY, "card")
		var before: Dictionary = farm.elevator_state.duplicate(true)
		var now: float = GameClock.elapsed_days
		for value: Variant in Sheet.bad_values() + Sheet.BAD_TEXTS:
			if not CoopSession.plain_arguments(["order", value]):
				continue  # The session hangs up on whoever sends that. The local test has it.
			var got: Variant = _net._ask(one, &"elevator_answer", ["order", value])
			if not got is Dictionary or got.ok or got.get("reason", "").contains("onnected") or farm.elevator_state != before or GameClock.elapsed_days != now:
				return "%s over the wire: %s." % [str(value).left(60), got]
		# The same wrong answer twice in one frame is two answers, and no more.
		var wrong: Array = ["order", ElevatorSheet.packed(["f1", "f2", "f3", "f4", "f5"])]
		var first: Array = _send(one, &"elevator_answer", wrong)
		var second: Array = _send(two, &"elevator_answer", wrong)
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both friends should hear back."
		if first[0] != second[0] or not first[0].get("cost", false) or farm.elevator_state.miss != 2 or absf(GameClock.elapsed_days - now - 2.0 * HOUR) > 1.0e-6:
			return "Two wrong answers: %s, %s, %d misses, %s h." % [first, second, farm.elevator_state.miss, (GameClock.elapsed_days - now) * 24.0]
		# Guest and host with the right one in the same frame: one files it, the other hears so.
		now = GameClock.elapsed_days
		var right: Array = ["order", ElevatorSheet.packed(["f1", "f3", "f2", "f4", "f5"])]
		first = _send(one, &"elevator_answer", right)
		second = _send(_net._host_end, &"elevator_answer", right)
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Guest and host should hear back."
		var lost: Dictionary = second[0] if first[0].ok else first[0]
		if first[0].ok == second[0].ok or lost.line != ElevatorSheet.line("filed") or farm.elevator_state.stage != "ordered" or farm.elevator_state.miss != 2 or GameClock.elapsed_days != now:
			return "One files it: %s, %s." % [first, second]
		var sheet: Array = ["sheet", ElevatorSheet.packed(Books.new()._sheet())]
		if not _net._ask(two, &"elevator_answer", sheet).line == ElevatorCase.hint("sheet", { "slip": "unmatched" }):
			return "The sheet waits for the two barometers to meet."
		farm.elevator_state.matched = true
		if not _net._ask(two, &"elevator_answer", sheet).ok or farm.elevator_state.sheet != Books.new()._sheet():
			return "The guest's right sheet should be filed."
		return "" if _net._both(func() -> bool: return two.commands.state.elevator_state == farm.elevator_state) else "The guest's book differs."
	)


# --- Slice 534: the gate, the rack and the plates -----------------------------------------


func test_the_gate_and_the_rack_over_the_wire() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest did not join."
		_start(farm)
		farm.elevator_state = ElevatorCase.clean()
		farm.quest_state[ElevatorQuests.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": -1 }
		_stand_at(_id(one), LOBBY, "gate")
		var door: Variant = _net._ask(one, &"elevator_look", ["gate"])
		if not door.ok or farm.elevator_state.stage != "called":
			return "The guest's look at the gate: %s." % door
		for who: String in [farm.local_player_id, _id(one), _id(two)]:
			_stand_at(who, LOBBY, "rack")
		var now: float = GameClock.elapsed_days
		for value: Variant in [925, -50, 2050, 1200.0, true, null, "1200", [1200], 1e300, INF, NAN]:
			if not CoopSession.plain_arguments([value]):
				continue  # The session hangs up on whoever sends that. The local test has it.
			var got: Variant = _net._ask(one, &"elevator_weigh", [value])
			if not got is Dictionary or got.ok or farm.elevator_state.miss != 0 or farm.elevator_state.weights != 900 or GameClock.elapsed_days != now:
				return "%s over the wire: %s." % [value, got]
		# The same wrong total from two friends in one frame costs one hour.
		var first: Array = _send(one, &"elevator_weigh", [1500])
		var second: Array = _send(two, &"elevator_weigh", [1500])
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both friends should hear back."
		var heavy: String = ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(1500))
		if first[0].line != heavy or second[0].line != heavy or int(first[0].get("cost", false)) + int(second[0].get("cost", false)) != 1 \
				or farm.elevator_state.miss != 1 or absf(GameClock.elapsed_days - now - HOUR) > 1.0e-6:
			return "One wrong total twice: %s, %s, %d misses." % [first, second, farm.elevator_state.miss]
		var host: Variant = _net._ask(_net._host_end, &"elevator_weigh", [1150])
		if host.ok or farm.elevator_state.miss != 2 or farm.elevator_state.weights != 1150:
			return "The host's own wrong total: %s." % host
		var late: Node = _net._join()
		if late == null:
			return "The late guest did not join."
		var copy: GameStateScript = late.commands.state
		if copy.elevator_state != farm.elevator_state or not copy.quest_state.has(ElevatorQuests.QUEST_ID) \
				or ElevatorQuests.last_hint(copy.elevator_state) != ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(1150)):
			return "A late guest sees %s." % copy.elevator_state
		# The right total from one, and another from the other just after.
		now = GameClock.elapsed_days
		var told: Array[int] = []
		farm.elevator_changed.connect(func() -> void: told.append(1))
		first = _send(one, &"elevator_weigh", [1200])
		second = _send(two, &"elevator_weigh", [450])
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both friends should hear back."
		if not first[0].ok or not second[0].ok or farm.elevator_state.stage != "running" or farm.elevator_state.weights != 1200 \
				or farm.elevator_state.miss != 2 or told.size() != 1 or GameClock.elapsed_days != now:
			return "Right, then anything: %s, %s, told %d times." % [first, second, told.size()]
		var again: Variant = _net._ask(_net._host_end, &"elevator_weigh", [1200])
		return "" if again.ok and told.size() == 1 else "The host's late word: %s." % again
	)


func test_two_friends_read_different_plates_and_all_count() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest did not join."
		_start(farm)
		_stand_at(_id(one), "elevator_f1", "plate")
		_stand_at(_id(two), "elevator_f3", "plate")
		var first: Array = _send(one, &"elevator_look", ["plate"])
		var second: Array = _send(two, &"elevator_look", ["plate"])
		if not _net._both(func() -> bool: return first.size() == 1 and second.size() == 1):
			return "Both friends should hear back."
		if not first[0].ok or not second[0].ok or farm.elevator_state.stops.size() != 2:
			return "Two plates: %s, %s, %s." % [first, second, farm.elevator_state.stops]
		_stand_at(farm.local_player_id, "elevator_f5", "plate")
		if not _net._ask(_net._host_end, &"elevator_look", ["plate"]).ok or farm.elevator_state.stops.size() != 3:
			return "The host's plate: %s." % [farm.elevator_state.stops]
		var late: Node = _net._join()
		if late == null or late.commands.state.elevator_state.stops != farm.elevator_state.stops:
			return "A late guest should have every stop."
		# What the host did itself goes out with the next tick.
		_net._now += 1000000
		_net._host_sync.tick(_net._now)
		return "" if _net._both(func() -> bool: return two.commands.state.elevator_state == farm.elevator_state) else "The guest's book differs: %s, not %s." % [two.commands.state.elevator_state, farm.elevator_state]
	)
