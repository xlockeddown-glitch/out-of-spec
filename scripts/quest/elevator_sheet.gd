class_name ElevatorSheet
extends RefCounted
## Host rules for the pressure readings and the commissioning card.

const NO_ROOM: String = "You are not in an elevator room."
const RUNNING: String = "The elevator has not started yet."
const TOO_FAR: String = "Stand by the station first."


static func has_meter(_state: Dictionary, _who: String, _place: String, meter: String) -> bool:
	return meter == ElevatorCase.FIRST


static func read(farm: Node, who: String, meter: String, port: bool) -> Variant:
	if FarmCommands.guest:
		return ElevatorCar.line("not_host")
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return ElevatorCar.line("players_only")
	var room: String = walkers._area_of(who)
	if not ElevatorRooms.has(room):
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/wrong_room", NO_ROOM))
	var state: Dictionary = farm.elevator_state
	if room == ElevatorRooms.CAR_ID and ElevatorCar.moving(state.car, GameClock.elapsed_days):
		return ElevatorCar.line("moving")
	var station: String = "port" if port else "gauge"
	var entry: Dictionary = walkers.in_area[who]
	var target: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	if walkers.spot(entry.pose).distance_to(target) > WalkArea.REACH_M:
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/too_far", TOO_FAR))
	if not ElevatorCar.runs(state):
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/running", RUNNING))
	if meter not in ElevatorCase.METERS:
		return "There is no such barometer."
	if not has_meter(state, who, ElevatorRooms.place_of_id(room), meter):
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/second", "The second barometer is still in the drum house."))
	var place: String = ElevatorCar.stands_at(state.car, GameClock.elapsed_days) if room == ElevatorRooms.CAR_ID else ElevatorRooms.place_of_id(room)
	if not port:
		if place in [ElevatorCase.LOBBY, ElevatorRooms.CAR]:
			return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/no_gauge", "There is no wall gauge here."))
		if place == ElevatorCase.TOP and not ElevatorCar.counted(state):
			return ElevatorCar.line("locked")
	var minute: int = ElevatorCase.minute_at(GameClock.elapsed_days)
	for old: Dictionary in state.readings:
		if old.place == place and old.meter == meter and old.port == port and old.at == minute:
			return old.duplicate(true)
	var row: Dictionary = {"place": place, "meter": meter, "port": port,
		"pa": ElevatorCase.read_pa(int(farm.world_seed), place, meter, port, minute, int(state.front_from)),
		"at": minute, "by": who}
	ElevatorCase.add_reading(state.readings, row)
	farm.elevator_changed.emit()
	return row.duplicate(true)


static func answer(farm: Node, who: String, what: String, values: Variant) -> Variant:
	if FarmCommands.guest:
		return ElevatorCar.line("not_host")
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return ElevatorCar.line("players_only")
	if walkers._area_of(who) != ElevatorRooms.LOBBY_ID:
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/wrong_room", NO_ROOM))
	var entry: Dictionary = walkers.in_area[who]
	var target: Vector3 = WalkArea.get_area(ElevatorRooms.LOBBY_ID).cell_to_world(ElevatorRooms.CELLS[ElevatorRooms.LOBBY_ID].card)
	if walkers.spot(entry.pose).distance_to(target) > WalkArea.REACH_M:
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/too_far", TOO_FAR))
	if what not in ["order", "sheet"]:
		if what in ["swap", "left", "stop"]:
			return str(DataManager.get_value(ElevatorCase.TABLE, "site/answer/not_yet", "Not yet."))
		return "The card is not asking for that."
	var stage: String = str(farm.elevator_state.stage)
	if stage in ["measured", "agreed", "counted", "top"]:
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/answer/filed", "Filed already."))
	if (what == "order" and stage != "running") or (what == "sheet" and stage != "ordered"):
		return str(DataManager.get_value(ElevatorCase.TABLE, "site/reading/running", RUNNING))
	if what == "order":
		if not values is Array or (values as Array).size() != ElevatorCase.FLOORS.size():
			return "Write each floor once."
		for place: String in ElevatorCase.FLOORS:
			if (values as Array).count(place) != 1:
				return "Write each floor once."
		for value: Variant in values:
			if typeof(value) != TYPE_STRING or value not in ElevatorCase.FLOORS:
				return "Write each floor once."
	else:
		if not values is Dictionary or (values as Dictionary).size() != ElevatorCase.FLOORS.size() or not (values as Dictionary).has_all(ElevatorCase.FLOORS):
			return "Write one height for each floor."
		for place: String in ElevatorCase.FLOORS:
			var value: Variant = values[place]
			if typeof(value) != TYPE_INT or value < 0 or value > 9999:
				return "Use whole numbers from 0 to 9\u202f999."
	if GameClock.waits_within(1.0 / 24.0):
		return GameState.NO_TIME_TONIGHT
	var slip: Dictionary = {}
	if what == "order":
		slip = ElevatorCase.order_slip(farm.elevator_state.readings, values)
	else:
		slip = ElevatorCase.sheet_slip(farm.elevator_state, values)
	if not slip.is_empty() and slip.slip in ["room", "late", "missing", "unmatched"]:
		return ElevatorCase.hint(what, slip)
	if slip.is_empty():
		if what == "order":
			farm.elevator_state.stage = "ordered"
		else:
			farm.elevator_state.sheet = values.duplicate(true)
			farm.elevator_state.front_from = -1
			farm.elevator_state.stage = "measured"
			# Slice 535 sets matched before this card can be filed in play.
		farm.elevator_changed.emit()
		return "Filed."
	farm.elevator_state.miss = mini(ElevatorCase.MAX_MISS, farm.elevator_state.miss + 1)
	farm.elevator_changed.emit()
	GameClock.advance(1.0 / 24.0)
	return ElevatorCase.hint(what, slip)
