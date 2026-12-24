class_name ElevatorTop
extends RefCounted
## "Top" (slice 538a): the host's rules for dozing off in the car, for the dawn that takes it up the
## sixth notch, and for the room at the top. Every reply is { ok, line }.

const QUEST_ID: String = "elevator_top"
const PLATE: String = "plate"
const TEA: String = "tea"
const SEAT: String = "seat"
## [PLACEHOLDER] Hours of the room's light: the sun comes up between these, and goes down between those.
const RISES := Vector2(4.0, 5.0)
const SETS := Vector2(19.0, 21.0)
## [PLACEHOLDER] Once there has been tea, she is by the window from the first hour to the second.
const MORNING := Vector2i(4, 10)


static func line(key: String) -> String:
	var words: String = ElevatorRooms.word("top/" + key)
	return words.format({"height": SP811.integer(ElevatorCase.TOP_M)}) if key == "written" else words


## What Merritt says on the way up, one at a time.
static func said() -> Array:
	return DataManager.get_value(ElevatorCase.TABLE, "site/top/said", [])


static func _no(why: String) -> Dictionary:
	return { "ok": false, "line": why }


static func _yes(words: String) -> Dictionary:
	return { "ok": true, "line": words }


## Whether the lever page offers the doze.
static func offered(farm: Node) -> bool:
	var stage: String = farm.elevator_state["stage"]
	return stage == ElevatorCase.TOP or (stage == "counted" and farm.quest_state.has(QUEST_ID))


static func doze_problem(farm: Node, who: String) -> String:
	if farm._walkers()._area_of(who) != ElevatorRooms.CAR_ID:
		return ElevatorQuests.line("wrong_room")
	var why: String = ElevatorQuests._problem(farm, who, "lever")
	if why != "":
		why = ElevatorQuests._problem(farm, who, "stool")
	if why != "":
		return why
	if not offered(farm):
		return line("not_yet")
	if ElevatorCar.moving(farm.elevator_state["car"], GameClock.elapsed_days):
		return ElevatorCar.line("moving")
	if GameClock.paused:
		return line("clock")
	if who in farm._beds().in_bed:
		return line("already")
	return ""


static func doze(farm: Node, who: String) -> Dictionary:
	var why: String = doze_problem(farm, who)
	if why != "":
		return _no(why)
	# Before the bed: alone, the night passes inside that call and dawn looks for the mark.
	farm._car_sleepers[who] = true
	var refused: String = farm._beds().go_to_bed(who)
	if refused != "":
		farm._car_sleepers.erase(who)
		return _no(refused)
	return _yes(line("dozed"))


## Host, as time passes: beds empty without a get_up when the session ends, and whoever is up
## again must not ride. Not on the stroke of a morning, when the beds are cleared before `dawn`.
static func forget_the_awake(farm: Node) -> void:
	for who: String in farm._car_sleepers.keys():
		if who not in farm._beds().in_bed:
			farm._car_sleepers.erase(who)


## Host, at a morning, while the marks still stand: the car went up in the night if a sleeper is in it.
static func dawn(farm: Node) -> void:
	var aboard: bool = farm._car_sleepers.keys().any(func(who: String) -> bool:
		return farm._walkers()._area_of(who) == ElevatorRooms.CAR_ID)
	farm._car_sleepers.clear()
	var state: Dictionary = farm.elevator_state
	if not aboard or not ElevatorCar.counted(state):
		return
	state["car"] = { "from": ElevatorCase.TOP, "to": ElevatorCase.TOP, "left": GameClock.elapsed_days }
	state["stage"] = ElevatorCase.TOP
	farm.elevator_changed.emit()


## The port's reading from the top, which the plate is written from.
static func port_read(state: Dictionary) -> bool:
	return (state["readings"] as Array).any(func(row: Dictionary) -> bool:
		return row["place"] == ElevatorCase.TOP and row["port"])


static func written(state: Dictionary) -> bool:
	return ElevatorCase.TOP in state["plates"]


static func act(farm: Node, who: String, what: String, choice: String) -> Dictionary:
	var why: String = ElevatorQuests._problem(farm, who, PLATE if what == PLATE else SEAT)
	if why != "":
		return _no(why)
	var state: Dictionary = farm.elevator_state
	# The other floors have a plate too.
	if state["stage"] != ElevatorCase.TOP or farm._walkers()._area_of(who) != ElevatorRooms.PREFIX + ElevatorCase.TOP:
		return _no(ElevatorQuests.line("wrong_room"))
	if what == PLATE:
		if choice != ElevatorCase.TOP:
			return _no(ElevatorQuests.line("wrong_room"))
		if not written(state):
			if not port_read(state):
				return _no(line("read_first"))
			state["plates"].append(ElevatorCase.TOP)
			farm.elevator_changed.emit()
		return _yes(line("written"))
	if not written(state):
		return _no(line("write_first"))
	if choice != "":
		return _no(ElevatorQuests.line("wrong_room"))
	# The very first sitting ends the quest, at any hour. The later ones are ElevatorLasts'.
	if state["tea_day"] != 0:
		# Friends sitting together in the same host tick hear the exchange together.
		if farm._tea_company.get("frame") == Engine.get_process_frames() and who != farm._tea_company.who:
			return _yes(line("tea"))
		return ElevatorLasts.sit(farm)
	farm._tea_company = {"frame": Engine.get_process_frames(), "who": who}
	state["tea_day"] = GameClock.get_day_index()
	farm.elevator_changed.emit()
	return _yes(line("tea"))


## The window's light at this hour: 0 night, 1 day.
static func sky(hour: float) -> float:
	if hour < RISES.x or hour >= SETS.y:
		return 0.0
	if hour < RISES.y:
		return inverse_lerp(RISES.x, RISES.y, hour)
	if hour < SETS.x:
		return 1.0
	return inverse_lerp(SETS.y, SETS.x, hour)


## Whether Merritt is upstairs at this hour. Otherwise she is in the lobby.
static func merritt_up(state: Dictionary, hour: float) -> bool:
	return state["stage"] == ElevatorCase.TOP and (int(state.get("tea_day", 0)) == 0 or (hour >= MORNING.x and hour < MORNING.y))
