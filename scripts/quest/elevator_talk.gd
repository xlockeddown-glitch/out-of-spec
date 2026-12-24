class_name ElevatorTalk
extends RefCounted
## The Slowest Elevator's people (slice 539): where they stand, who may talk to them and the one
## line that follows the story. Rules only; ElevatorPeople draws them. A talk, a choice and a gift
## are what every character has (NpcMoods). Words: data/elevator.json, "site/people".

## In front of _interactions' keys, then the id.
const KEY: String = "elevator_person:"
## Where each one is talked to, and the figures that stand there: name -> [floor spot, yaw].
## Leopold has no id of his own to talk to: he answers in Aurelia's talk. Nothing else may
## write down where they stand. [PLACEHOLDER]
const PLACES: Dictionary[String, Dictionary] = {
	"merritt": {"area": ElevatorRooms.LOBBY_ID, "cell": Vector2i(6, 3),
		"figures": {"merritt": [Vector3(2.0, 0.0, 1.0), PI]}},
	"aurelia": {"area": "elevator_f2", "cell": Vector2i(7, 3),
		"figures": {"aurelia": [Vector3(1.8, 0.0, -2.05), PI], "leopold": [Vector3(4.2, 0.0, -2.05), PI]}},
}
## Merritt upstairs (slice 538a), by the window at the last stop. ElevatorTop.merritt_up says when.
const TOP_PLACE: Dictionary = {"area": "elevator_top", "cell": Vector2i(3, 2),
	"figures": {"merritt": [Vector3(-2.9, 0.0, -1.6), PI / 2.0]}}


static func line(key: String) -> String:
	return ElevatorRooms.word("people/" + key)


## The place at this hour, or {} while that person can't be met.
static func place_of(state: Dictionary, id: String, hour: float = GameClock.get_hour()) -> Dictionary:
	if not PLACES.has(id):
		return {}
	if id == "merritt" and state.stage == ElevatorCase.TOP:
		return TOP_PLACE if ElevatorTop.merritt_up(state, hour) else PLACES[id]
	# Merritt is a voice in the tubes until she has been told there what the plates say.
	var here: bool = ElevatorCase.LOBBY in state.get("stops", []) if id == "merritt" else ElevatorCar.runs(state)
	return PLACES[id] if here else {}


## Where `id` stands in a room that already has them: Merritt has two.
static func place_in(area_id: String, id: String) -> Dictionary:
	return TOP_PLACE if id == "merritt" and area_id == TOP_PLACE["area"] else PLACES[id]


static func talk_spot(place: Dictionary) -> Vector3:
	return WalkArea.get_area(place["area"]).cell_to_world(place["cell"])


## Every spot a talk can be started from: the talk cell and each figure. The figures may stand
## behind a desk, so the cell alone would call somebody beside them too far.
static func reach_spots(place: Dictionary) -> Array[Vector3]:
	var spots: Array[Vector3] = [talk_spot(place)]
	for who: String in place["figures"]:
		spots.append(place["figures"][who][0])
	return spots


## Whether `at` (a floor spot) is within reach of that place. The one rule that the click, the E
## prompt and the host all use.
static func in_reach(place: Dictionary, at: Vector3) -> bool:
	for spot: Vector3 in reach_spots(place):
		if Vector2(at.x - spot.x, at.z - spot.z).length() <= WalkArea.REACH_M:
			return true
	return false


## Who can be met in this room now.
static func present(state: Dictionary, area_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in PLACES:
		if place_of(state, id).get("area", "") == area_id:
			out.append(id)
	return out


## "" or why `who` can't talk to them. The host's answer counts. A guest asks its own copy only to
## open the page, and that may be a moment behind, so there it says nothing about who is in.
static func talk_problem(farm: Node, who: String, id: String) -> String:
	var walkers: Node = farm._walkers()
	if who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present() or walkers.is_riding(who):
		return ElevatorCar.line("players_only")
	var place: Dictionary = place_of(farm.elevator_state, id)
	var room: String = walkers._area_of(who)
	if room != str((PLACES[id] if place.is_empty() else place)["area"]):
		return ElevatorQuests.line("wrong_room")
	if place.is_empty():
		if not FarmCommands.guest:
			return line("nobody")
		place = PLACES[id]
	if not in_reach(place, walkers.spot(walkers.in_area[who].pose)):
		return ElevatorQuests.line("near")
	return ""


## What they say of the story so far: the line of this stage, or of the last one before it that
## has one. A list takes turns by the day.
static func now_line(state: Dictionary, id: String, day: int = GameClock.get_day_index()) -> String:
	var lines: Dictionary = DataManager.get_value(ElevatorCase.TABLE, "site/people/" + id, {})
	for at: int in range(ElevatorCase.ORDER.find(state["stage"]), -1, -1):
		var said: Variant = lines.get(ElevatorCase.ORDER[at])
		if said is Array:
			return str(said[posmod(day, (said as Array).size())])
		if said != null:
			return str(said)
	return ""
