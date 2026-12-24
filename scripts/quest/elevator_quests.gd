class_name ElevatorQuests
extends RefCounted
## Host rules for the first two elevator quests (slice 534): a free look at a thing, and the
## counterweight. Every reply is { ok, line }.

const QUEST_ID: String = "going_up"
const RACK: String = "rack"
const HOUR: float = 1.0 / 24.0
## The clue each of these stations has for somebody who looks once the car runs.
const CLUE_AT: Dictionary[String, String] = { "lever": "notch", "bell": "bell", "keys": "hook" }


static func line(key: String) -> String:
	return ElevatorRooms.word("look/" + key)


## The hint the last wrong total earned, for as long as the car waits for the right one.
static func last_hint(state: Dictionary) -> String:
	if state["stage"] != "called" or state["miss"] <= 0:
		return ""
	return ElevatorCase.hint("weigh", ElevatorCase.weigh_slip(state["weights"]))


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


## Why `who` can't use the station `what` from where they are, or "". The car may be moving.
static func _problem(farm: Node, who: String, what: String) -> String:
	if FarmCommands.guest:
		return line("not_host")
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return ElevatorCar.line("players_only")
	var room: String = walkers._area_of(who)
	if not ElevatorRooms.has(room) or not (ElevatorRooms.CELLS[room] as Dictionary).has(what):
		return line("wrong_room")
	var target: Vector3 = WalkArea.get_area(room).cell_to_world(ElevatorRooms.CELLS[room][what])
	if walkers.spot(walkers.in_area[who].pose).distance_to(target) > WalkArea.REACH_M:
		return line("near")
	return ""


static func look(farm: Node, who: String, what: String) -> Dictionary:
	ElevatorBottom.check_hold(farm)
	if not (what in ["gate", "tubes", "plate", ElevatorMeeting.CASE] or CLUE_AT.has(what)):
		return _no(line("wrong_room"))
	var why: String = _problem(farm, who, what)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	if what == "gate":
		if state["stage"] == "" and farm.quest_state.has(QUEST_ID):
			state["stage"] = "called"
			farm.elevator_changed.emit()
		return _yes(ElevatorRoom.say(what))
	if not ElevatorCar.runs(state):
		return _yes(ElevatorRoom.say(what))
	var room: String = farm._walkers()._area_of(who)
	match what:
		"plate":
			return _plate(farm, ElevatorRooms.place_of_id(room))
		"tubes":
			return _tubes(farm)
		ElevatorMeeting.CASE:
			return ElevatorMeeting.look(farm)
	# A clue: remembered, and never pointed out.
	if what == "bell" and ElevatorCar.stands_at(state["car"], GameClock.elapsed_days) != "f5":
		return _yes(ElevatorRoom.say(what))
	var clue: String = CLUE_AT[what]
	if clue not in state["seen"]:
		state["seen"].append(clue)
		farm.elevator_changed.emit()
	return _yes(line(clue))


static func _plate(farm: Node, place: String) -> Dictionary:
	if place == ElevatorCase.TOP and ElevatorTop.written(farm.elevator_state):
		return _yes(ElevatorTop.line("written"))
	if place not in ElevatorCase.FLOORS:
		return _yes(ElevatorRoom.say("plate"))
	var stops: Array = farm.elevator_state["stops"]
	if place not in stops:
		stops.append(place)
		farm.elevator_changed.emit()
	var read: int = stops.size() - int(ElevatorCase.LOBBY in stops)
	return _yes(line("plates/%d" % read))


static func _tubes(farm: Node) -> Dictionary:
	var stops: Array = farm.elevator_state["stops"]
	if ElevatorCase.LOBBY not in stops:
		if stops.size() < ElevatorCase.FLOORS.size():
			return _yes(line("ride"))
		stops.append(ElevatorCase.LOBBY)
		farm.elevator_changed.emit()
	return _yes(line("told"))


static func weigh(farm: Node, who: String, kg: int) -> Dictionary:
	ElevatorBottom.check_hold(farm)
	var why: String = _problem(farm, who, RACK)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	if state["stage"] == "":
		return _no(ElevatorRoom.say("gate"))
	if kg < 0 or kg > ElevatorCase.MAX_WEIGHTS or kg % ElevatorCase.PLATE_KG != 0:
		return _no(line("bad_weight"))
	# Before the repeat: a friend whose answer arrives late isn't told off.
	if ElevatorCar.runs(state):
		return _yes(line("already_set"))
	var slip: Dictionary = ElevatorCase.weigh_slip(kg)
	var said: Dictionary = _no(ElevatorCase.hint("weigh", slip))
	if state["miss"] > 0 and kg == state["weights"] and not slip.is_empty():
		return said
	# Before the judging, right and wrong alike: a full evening gives nothing away.
	if GameClock.waits_within(HOUR):
		return _no(GameState.NO_TIME_TONIGHT)
	if slip.is_empty():
		state["weights"] = ElevatorCase.WEIGHT_RIGHT
		state["stage"] = "running"
		farm.elevator_changed.emit()
		return _yes(line("set"))
	state["weights"] = kg
	state["miss"] = mini(int(state["miss"]) + 1, ElevatorCase.MAX_MISS)
	farm.elevator_changed.emit()
	# Last, so that whoever hears of the hour can already see its hint.
	GameClock.advance(HOUR)
	said["cost"] = true
	return said
