extends RefCounted
## Real sessions and the host's own beds. Guests share one process in this harness.

const Top: GDScript = preload("res://tests/test_elevator_top.gd")
const Bottom: GDScript = preload("res://tests/test_elevator_bottom.gd")
const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Beds: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CAR: String = ElevatorRooms.CAR_ID
const ROOM: String = "elevator_top"
const Q: String = ElevatorTop.QUEST_ID

var _top: Top = Top.new()
var _b: Bottom = _top._b
var _net: Net = _b._net


func _play(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var scene: String = SaveGame.open_scene
	var beds: Node = Beds.new()
	var result: String = _net._play(func(farm: Farm, guest: Node) -> String:
		GameClock.paused = false
		GameState.set_world_seed(538)
		_b._bottom_farm(farm)
		_top._ready_to_ride(farm)
		farm.credits = 500
		farm.rover_zone = VallesDepth.ZONE
		farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, Camp.position(VallesDepth.ZONE))
		farm.recall_beds = beds
		farm.recall_in_tunnels = func() -> bool: return true
		farm.recall_told = func(_id: String, _what: String) -> void: pass
		_net._host_end.player_left.connect(farm.forget_place)
		beds.start(_net._host_end, GameClock)
		GameClock.day_started.connect(farm._on_day_started)
		return body.call(farm, guest, beds))
	beds.free()
	var back: String = SaveGame.restore(held)
	SaveGame.open_scene = scene
	return result + back


func _doze(end: Node) -> bool:
	_b._stand_at(_b._id(end), CAR, "lever")
	var got: Variant = _net._ask(end, &"elevator_doze")
	return got is Dictionary and got.ok


func test_recall_takes_the_awake_friend_only() -> String:
	return _play(func(farm: Farm, friend: Node, beds: Node) -> String:
		var who: String = _b._id(friend)
		_b._stand_at(who, CAR, "stool")
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 1.0 + 59.0 / 60.0)
		if not _doze(_net._host_end) or beds.still_up() != [who] or GameClock.get_day_index() != 7:
			return "The night should wait for the friend."
		if not farm.is_camping(HOST) or farm._carry_out_due(HOST) or not farm._carry_out_due(who):
			return "Only the awake friend is due for rescue."
		var billed: Array[String] = []
		farm.recall_told = func(id: String, step: String) -> void:
			if step == TunnelRecall.RESCUE:
				billed.append(id)
		GameClock.elapsed_days = TunnelRecall.at_hour(7, 2.0)
		farm._tick_recall()
		if billed != [who] or farm.place_of(who) != ZonePresence.FARM or farm.place_of(HOST) != VallesDepth.ZONE:
			return "The rescue took the wrong player: %s." % [billed]
		if farm.elevator_stage != "top" or not farm._walkers().is_in_area(HOST, CAR) or GameClock.get_day_index() != 8:
			return "The sleeper missed the ride."
		return "" if farm._car_sleepers.is_empty() else "Dawn left a mark.")


func test_get_up_clears_the_mark_and_the_camp_still_costs_one() -> String:
	return _play(func(farm: Farm, guest: Node, beds: Node) -> String:
		var who: String = _b._id(guest)
		if not _doze(guest) or not farm._car_sleepers.has(who):
			return "No car sleeper."
		if _net._ask(guest, &"get_up") != "" or farm._car_sleepers.has(who) or who in beds.in_bed:
			return "Getting up left the car bed marked."
		farm._walkers().leave_area(who)
		farm.camps_open.append(VallesDepth.ZONE)
		farm.camp_supplies = 1
		if farm.go_to_bed(who) != "" or farm.camp_supplies != 0 or not farm.is_camping(who):
			return "The car bought a free night in the Valles."
		if beds.go_to_bed(HOST) != "" or farm.elevator_stage != "counted":
			return "An empty car went up."
		return "")


func test_leaving_the_car_and_disconnecting_forget_the_bed() -> String:
	return _play(func(farm: Farm, guest: Node, beds: Node) -> String:
		var who: String = _b._id(guest)
		if not _doze(guest):
			return "Could not doze."
		farm._walkers().leave_area(who)
		if farm._car_sleepers.has(who) or who in beds.in_bed:
			return "The guest took the bed out of the car."
		if not _doze(guest):
			return "Could not doze again."
		guest.leave()
		if not _net._both(func() -> bool: return who not in _net._host_end.players):
			return "The guest did not leave."
		if farm._car_sleepers.has(who) or who in beds.in_bed or farm.elevator_stage != "counted":
			return "The guest's bed survived the disconnect."
		return "")


## Nobody calls get_up when hosting ends: the beds are just emptied (slice 538b).
func test_a_host_who_stops_hosting_is_up_and_does_not_ride() -> String:
	return _play(func(farm: Farm, _guest: Node, beds: Node) -> String:
		if not _doze(_net._host_end) or not farm._car_sleepers.has(HOST):
			return "No car sleeper."
		beds.in_bed.clear()
		GameClock.elapsed_days += 0.01
		farm._on_time_advanced(0.01)
		if not farm._car_sleepers.is_empty():
			return "The host is up and still counts as asleep in the car."
		ElevatorTop.dawn(farm)
		return "" if farm.elevator_stage == "counted" else "The host rode up standing awake.")


func test_friend_in_a_farm_bed_and_a_late_arrival() -> String:
	return _play(func(farm: Farm, guest: Node, beds: Node) -> String:
		farm._set_place(HOST, ZonePresence.FARM, 0)
		if beds.go_to_bed(HOST) != "" or not _doze(guest) or farm.elevator_stage != "top":
			return "The friend at home should be able to sleep there."
		var late: Node = _net._join()
		if late == null:
			return "A late friend could not join."
		var book: Dictionary = late.commands.state.elevator_state
		var ways: Array[Dictionary] = ElevatorCar.ways(book, CAR, _net._days[late])
		if book != farm.elevator_state or ways.size() != 1 or ways[0].to_area != ROOM:
			return "The late friend got a different room."
		return "")


func _together(a: Node, b: Node, action: StringName, args: Array, words: String) -> String:
	var left: Array = _net._request(a, action, args)
	var right: Array = _net._request(b, action, args)
	if not _net._both(func() -> bool: return left.size() == 1 and right.size() == 1):
		return "Missing reply to %s." % action
	for result: Variant in [left[0], right[0]]:
		if not result is Dictionary or not result.ok or result.line != words:
			return "Both should hear '%s', got %s." % [words, result]
	return ""


func test_four_players_finish_top_with_two_riders_and_one_reward() -> String:
	return _play(func(farm: Farm, p2: Node, beds: Node) -> String:
		var p3: Node = _net._join()
		var p4: Node = _net._join()
		if p3 == null or p4 == null:
			return "Could not join all four."
		CoopSession.players.assign(_net._host_end.players)
		_top._ready_to_ride(farm)
		for who: String in [HOST, _b._id(p4)]:
			farm._set_place(who, ZonePresence.FARM, 0)
			if beds.go_to_bed(who) != "":
				return "Could not sleep on the farm."
		for end: Node in [p2, p3]:
			farm._set_place(_b._id(end), VallesDepth.ZONE, 0)
			_b._stand_at(_b._id(end), CAR, "lever")
		var writes: Array[String] = []
		farm.elevator_changed.connect(func() -> void: writes.append(farm.elevator_stage))
		var why: String = _together(p2, p3, &"elevator_doze", [], ElevatorTop.line("dozed"))
		if why != "" or GameClock.get_day_index() != 8 or writes != ["top"] or not farm._car_sleepers.is_empty():
			return "The car should go up once. " + why
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		_b._stand_at(_b._id(p2), ROOM, "port")
		if not _net._ask(p2, &"elevator_read", ["first", true]).ok:
			return "Could not read the port."
		for row: Array in [["plate", Top.PLATE, "written"], ["seat", Top.TEA, "tea"]]:
			for end: Node in [p2, p3]:
				_b._stand_at(_b._id(end), ROOM, row[0])
			writes.clear()
			why = _together(p2, p3, &"elevator_do", row[1], ElevatorTop.line(row[2]))
			if why != "" or writes != ["top"]:
				return "%s should be written once. %s" % [row[0], why]
		farm.update_quests([], false)
		farm.update_quests([], false)
		if farm.quest_state[Q].done < 0 or farm.lab_xp != xp + 180 or farm.credits != credits:
			return "Top did not pay exactly once."
		for who: String in farm.players_present():
			if farm.quest_points.get(who, {}).get(Q, 0) != 1:
				return "%s missed the quest point." % who
		return "")
