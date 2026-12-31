extends RefCounted
## Where a guest has to be before the host answers: the field pad, the rover mini-game and Lin's bay.

const Commands := preload("res://scripts/autoload/FarmCommands.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Session := preload("res://scripts/autoload/CoopSession.gd")
const Rovers := preload("res://scripts/autoload/CoopRovers.gd")
const GUEST: String = "player_2"
const FAR := Vector3(49.0, 0.0, 49.0)
const BENCH: String = "Use the calibration bench in the dome."
const BAY: String = "Drive your rover into Bram's bay first."
const ON_FOOT: String = "Stand on foot beside the rover."


## Runs `body` with a fresh host farm that has one guest, whose rover is far from everything.
func _with_guest(body: Callable) -> String:
	var clock_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.5
	var commands := Commands.new()
	var farm := Farm.new()
	var walkers := Walkers.new()
	var session := Session.new()
	var rovers := Rovers.new()
	farm.local_player_id = "player_1"
	farm.set_world_seed(424242)
	farm.build_registry()
	farm.ensure_player_rover(GUEST)
	farm.guest_ids["reach-guest".sha256_text()] = GUEST
	farm.walkers_node = walkers
	farm.rovers_node = rovers
	session.players.assign(["player_1", GUEST])
	walkers.farm = farm
	walkers.session = session
	walkers.rovers = rovers
	rovers.session = session
	rovers.farm = farm
	commands.rovers = rovers
	commands.state = farm
	commands.walkers = walkers
	commands.session = session
	_park(farm, farm.rover_for(GUEST), FAR)
	_park(farm, Farm.ROVER, FAR)
	var said: String = body.call(commands, farm, walkers)
	for node: Node in [commands, walkers, rovers, session, farm]:
		node.free()
	GameClock.elapsed_days = clock_day
	return said


func _park(farm: Node, rover: String, at: Vector3) -> void:
	farm.rover_transforms[rover] = Transform3D(Basis.IDENTITY, at)


func _calibrate(commands: Node, id: String) -> Dictionary:
	return commands.execute(GUEST, &"calibrate_at_bench", [id])


func _pad() -> Vector3:
	return Vector3(StationLayout.FIELD_CAL_PAD.x, 0.0, StationLayout.FIELD_CAL_PAD.y)


func test_the_field_pad_takes_only_its_own_instruments() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		if farm.phone_loom_problem() == "":
			return "The Loom should be locked on a new farm."
		_park(farm, farm.rover_for(GUEST), _pad())
		for id: String in [Farm.TIRE_ID, Farm.STEERING_ID]:
			farm.owned_standards.get_or_add(farm.get_sensor(id).calibrated_by, GameClock.get_day_index())
			var record: Dictionary = _calibrate(commands, id)
			if record.is_empty() or record.get("refused", false):
				return "%s was refused on the pad: %s" % [id, record]
		var other: Dictionary = _calibrate(commands, Farm.HYGROMETER_ID)
		return "" if other.get("reason", "") == BENCH else "The pad took a hygrometer: %s" % other)


func test_the_field_pad_needs_the_rover_on_it() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		for at: Vector3 in [Vector3.ZERO, FAR]:
			_park(farm, farm.rover_for(GUEST), at)
			var record: Dictionary = _calibrate(commands, Farm.TIRE_ID)
			if record.get("reason", "") != BENCH:
				return "A rover at %s should be refused: %s" % [at, record]
		return "")


func test_the_phone_loom_calibrates_from_the_farm() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		farm.lab_gates_kept.append(Farm.LOOM_GATE)
		farm.quest_state[Farm.GOSSAMER_QUEST_ID] = {"done": 0}
		if farm.phone_loom_problem() != "":
			return "The Loom should be open: " + farm.phone_loom_problem()
		var record: Dictionary = _calibrate(commands, Farm.HYGROMETER_ID)
		return "" if not record.is_empty() and not record.get("refused", false) else "The Loom was refused: %s" % record)


func test_the_rover_game_starts_from_the_seat_or_beside_any_rover() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		var ask := func() -> Dictionary: return commands.execute(GUEST, &"start_minigame", [CoopWatch.ROVER, ""])
		var seated: Dictionary = ask.call()
		if not seated.get("ok", false):
			return "Refused from the driver's seat: %s" % seated
		walkers.stand(GUEST, Vector3.ZERO, 0)
		var alone: Dictionary = ask.call()
		if alone.get("reason", "") != ON_FOOT:
			return "Standing far from every rover should be refused: %s" % alone
		_park(farm, Farm.ROVER, Vector3(1.0, 0.0, 0.0))
		var beside: Dictionary = ask.call()
		return "" if beside.get("ok", false) else "Refused beside the host's rover: %s" % beside)


func test_lin_buys_from_the_rover_the_guest_is_driving() -> String:
	return _with_guest(func(commands: Node, farm: Node, walkers: Node) -> String:
		farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		var bay: Vector3 = BramBay.pose().origin
		walkers.borrowed[GUEST] = Farm.ROVER
		_park(farm, farm.rover_for(GUEST), bay)
		var why: String = commands._guest_reach_reason(GUEST, &"sell_harvest_to_lin", [])
		if why != BAY or commands.execute(GUEST, &"sell_harvest_to_lin", []) != 0 or farm.harvest_bin.size() != 1:
			return "Only their own parked rover is in the bay, so nothing should sell. It said: " + why
		_park(farm, farm.rover_for(GUEST), FAR)
		_park(farm, Farm.ROVER, bay)
		farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		if commands._guest_reach_reason(GUEST, &"sell_harvest_to_lin", []) != BAY:
			return "A guest inside the dome cannot sell in the bay."
		farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		var paid: int = commands.execute(GUEST, &"sell_harvest_to_lin", [])
		return "" if paid > 0 and farm.harvest_bin.is_empty() else "The borrowed rover is in the bay, but the sale paid %d." % paid)


func test_a_guest_reads_why_lin_did_not_buy() -> String:
	return _with_guest(func(commands: Node, farm: Node, _walkers: Node) -> String:
		# On the guest's own copy they are the local player, and the host's answer is only 0.
		farm.local_player_id = GUEST
		var why: String = commands.reach_reason(GUEST, &"sell_harvest_to_lin", [])
		if commands.nothing_sold_text(why, GUEST) != "No sale confirmed. " + BAY:
			return "The guest reads: " + commands.nothing_sold_text(why, GUEST)
		_park(farm, farm.rover_for(GUEST), BramBay.pose().origin)
		return "" if commands.reach_reason(GUEST, &"sell_harvest_to_lin", []) == "" else "A rover in the bay has no problem.")
