class_name ElevatorCar
extends RefCounted
## One car for the whole farm. Only a departure changes the book.


static func runs(state: Dictionary) -> bool:
	return ElevatorCase.ORDER.find(state.stage) >= ElevatorCase.ORDER.find("running")


static func counted(state: Dictionary) -> bool:
	return ElevatorCase.ORDER.find(state.stage) >= ElevatorCase.ORDER.find("counted")


## Whether the car may be sent up there. The count only finds the stop; quest 6 opens it.
static func top_open(state: Dictionary) -> bool:
	return state.stage == ElevatorCase.TOP


## At the instant the gate closes the car is still at the old height.
static func moving(car: Dictionary, now: float) -> bool:
	return car.from != car.to and ElevatorCase._ridden(car, now) < 1.0


static func stands_at(car: Dictionary, now: float) -> String:
	return "" if moving(car, now) else car.to


static func line(key: String) -> String:
	return ElevatorRooms.word("ride/" + key)


static func go_problem(farm: Node, who: String, place: String) -> String:
	return _problem(farm, who, place, false)


static func call_problem(farm: Node, who: String, place: String) -> String:
	return _problem(farm, who, place, true)


static func _problem(farm: Node, who: String, place: String, calling: bool) -> String:
	if FarmCommands.guest:
		return line("not_host")
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return line("players_only")
	var room: String = walkers._area_of(who)
	var station: String = "lever"
	if calling:
		if not ElevatorRooms.has(room) or room == ElevatorRooms.CAR_ID or (place in ElevatorCase.PLACES and room != ElevatorRooms.PREFIX + place):
			return line("wrong_room")
		station = "gate" if room == ElevatorRooms.LOBBY_ID else "call"
	elif room != ElevatorRooms.CAR_ID:
		return line("get_in")
	var at: Vector3 = walkers.spot(walkers.in_area[who].pose)
	var target: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][station])
	if at.distance_to(target) > WalkArea.REACH_M:
		return line("near_" + station)
	var state: Dictionary = farm.elevator_state
	if not runs(state):
		return line("out")
	if place not in ElevatorCase.PLACES:
		return line("unknown")
	# Once it is counted, the refusal is Merritt's.
	if place == ElevatorCase.TOP and not top_open(state):
		return line("not_yet" if counted(state) else "locked")
	var car: Dictionary = state.car
	if moving(car, GameClock.elapsed_days):
		return line("moving")
	if car.to == place:
		return line("here")
	if calling and not walkers.area_poses(ElevatorRooms.CAR_ID).is_empty():
		return line("occupied")
	if GameClock.waits_within(ElevatorCase.ride_days(car.to, place)):
		return GameState.NO_TIME_TONIGHT
	return ""


static func start(farm: Node, who: String, place: String, calling: bool) -> Dictionary:
	ElevatorBottom.check_hold(farm)
	var why: String = call_problem(farm, who, place) if calling else go_problem(farm, who, place)
	if why != "":
		return { "ok": false, "line": why }
	farm.elevator_state.car = { "from": farm.elevator_state.car.to, "to": place, "left": GameClock.elapsed_days }
	farm.elevator_changed.emit()
	return { "ok": true, "line": line("coming" if calling else "going") }


## Destinations are free cells just inside the door. The hub also needs a parked rover.
static func ways(state: Dictionary, area_id: String, now: float) -> Array[Dictionary]:
	var open: Array[Dictionary] = []
	if area_id == VallesDepth.ZONE:
		open.append({ "id": "lobby", "to_area": ElevatorRooms.LOBBY_ID, "to_cell": WalkArea.get_area(ElevatorRooms.LOBBY_ID).spawn_cell })
		return open
	if not ElevatorRooms.has(area_id):
		return open
	var inside: bool = area_id == ElevatorRooms.CAR_ID
	if not inside and area_id != ElevatorRooms.LOBBY_ID:
		open.append({ "id": "down", "to_area": ElevatorRooms.LOBBY_ID, "to_cell": ElevatorRooms.FROM_FLOOR })
	var here: String = stands_at(state.car, now) if runs(state) else ElevatorCase.LOBBY
	if here == "" or (here == ElevatorCase.TOP and not counted(state)):
		return open
	var floor_id: String = ElevatorRooms.PREFIX + here
	if inside:
		open.append({ "id": "out", "to_area": floor_id, "to_cell": ElevatorRooms.out_of_car(floor_id) })
	elif runs(state) and area_id == floor_id:
		open.append({ "id": "in", "to_area": ElevatorRooms.CAR_ID, "to_cell": ElevatorRooms.STEP_OUT + Vector2i.DOWN })
	return open
