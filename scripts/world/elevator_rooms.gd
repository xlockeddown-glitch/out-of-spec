class_name ElevatorRooms
extends RefCounted
## The Slowest Elevator's eight rooms on foot (slice 531), data only, with no hazards and nothing
## saved. An id is PREFIX and ElevatorCase's name for the place; the car has one of its own.
## Only the lobby has a way out. ElevatorCar.ways supplies the doors that move with the car.
## Words: data/elevator.json, "site". Cells, sizes and colors are [PLACEHOLDER].

const PREFIX: String = "elevator_"
const CAR: String = "car"
const LOBBY_ID: String = "elevator_lobby"
const CAR_ID: String = "elevator_car"
const IDS: Array[String] = ["elevator_lobby", "elevator_car", "elevator_f1", "elevator_f2",
	"elevator_f3", "elevator_f4", "elevator_f5", "elevator_top"]
## In cells, walls included.
const SIZES: Dictionary[String, Vector2i] = {
	"elevator_lobby": Vector2i(11, 6), "elevator_car": Vector2i(5, 5), "elevator_f1": Vector2i(9, 6),
	"elevator_f2": Vector2i(11, 7), "elevator_f3": Vector2i(9, 6), "elevator_f4": Vector2i(9, 6),
	"elevator_f5": Vector2i(9, 6), "elevator_top": Vector2i(9, 6),
}
const FLOOR_CELLS: Dictionary = {
	"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(5, 1), "call": Vector2i(7, 1),
}
## Where each thing is used from, room by room. The stairs are in the area's own `stairs`.
const CELLS: Dictionary[String, Dictionary] = {
	"elevator_lobby": {"card": Vector2i(3, 1), "gate": Vector2i(5, 1), "port": Vector2i(7, 1), "tubes": Vector2i(9, 1), "rack": Vector2i(1, 2)},
	"elevator_car": {"bell": Vector2i(1, 1), "keys": Vector2i(1, 3), "port": Vector2i(3, 2), "lever": Vector2i(1, 2), "stool": Vector2i(2, 3)},
	# Ansel's trunk is used only from stage "top" on (ElevatorLasts; ElevatorFurniture.KEEP_FREE).
	"elevator_f1": {"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(5, 1), "call": Vector2i(7, 1), "tube": Vector2i(6, 1),
		"trunk": Vector2i(7, 3)},
	"elevator_f2": {"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(7, 1), "call": Vector2i(9, 1), "desk": Vector2i(6, 3)},
	"elevator_f3": {"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(5, 1), "call": Vector2i(7, 1), "case": Vector2i(5, 3)},
	"elevator_f4": {"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(5, 1), "call": Vector2i(7, 1), "tube": Vector2i(6, 1)},
	"elevator_f5": FLOOR_CELLS,
	# The top has FLOOR_CELLS and the seat by the window (slice 538a; ElevatorFurniture.KEEP_FREE).
	"elevator_top": {"port": Vector2i(1, 1), "gauge": Vector2i(3, 1), "plate": Vector2i(5, 1), "call": Vector2i(7, 1),
		"seat": Vector2i(2, 2)},
}
## [floor, wall]
const COLORS: Dictionary[String, Array] = {
	"elevator_lobby": ["#b8934a", "#f0e2bd"], "elevator_car": ["#8a5a34", "#a9713f"],
	"elevator_f1": ["#5f8a58", "#8fbf7f"], "elevator_f2": ["#9c7a2e", "#d8b44a"],
	"elevator_f3": ["#7f4536", "#b5624a"], "elevator_f4": ["#4f6a94", "#7d9cc4"],
	"elevator_f5": ["#6f5a92", "#a58cc4"], "elevator_top": ["#a9713f", "#f1eee6"],
}
## Where the car's stairs door and the floors' service stairs put a walker in the lobby.
const STEP_OUT := Vector2i(2, 1)
const FROM_CAR := Vector2i(5, 2)
const FROM_FLOOR := Vector2i(9, 3)
## On these floors the furniture stands a step before the landing (slice 543): whoever leaves the car stays on it.
const ON_LANDING: Array[String] = ["elevator_f1", "elevator_f4"]


static func has(area_id: String) -> bool:
	return area_id in IDS


## ElevatorCase's name for the place, or "car".
static func place_of_id(area_id: String) -> String:
	return area_id.trim_prefix(PREFIX)


static func gate_cell(area_id: String) -> Vector2i:
	return Vector2i(SIZES[area_id].x / 2, 1)


## Where the car's gate puts a walker on this floor.
static func out_of_car(area_id: String) -> Vector2i:
	return gate_cell(area_id) + (Vector2i.ZERO if area_id in ON_LANDING else Vector2i.DOWN)


static func word(key: String) -> String:
	return str(DataManager.get_value(ElevatorCase.TABLE, "site/" + key, ""))


static func title(area_id: String) -> String:
	var place: String = place_of_id(area_id)
	if place == CAR:
		return word("car").to_upper()
	var named: String = ElevatorCase.floor_name(place)
	if place == ElevatorCase.SWAP_AT and ElevatorMeeting.agreed(GameState.elevator_state):
		return named.to_upper()
	var room: String = word("rooms/" + place)
	return (named if room == "" else "%s: %s" % [named, room]).to_upper()


static func build(area_id: String) -> WalkArea:
	var area := WalkArea.new()
	area.id = area_id
	area.title = title(area_id)
	var size: Vector2i = SIZES[area_id]
	var rows := PackedStringArray([WalkArea.WALL.repeat(size.x)])
	for row: int in size.y - 2:
		rows.append(WalkArea.WALL + WalkArea.FLOOR.repeat(size.x - 2) + WalkArea.WALL)
	rows.append(WalkArea.WALL.repeat(size.x))
	area.rows = rows
	var floor_tint := Color(str(COLORS[area_id][0]))
	area.look = {"floor": floor_tint, "wall": Color(str(COLORS[area_id][1])),
		"ambient": Color("#ffeedd"), "ambient_energy": 0.9, "bg": Color("#2c2430")}
	if area_id == LOBBY_ID:
		area.spawn_cell = Vector2i(2, 4)
		area.hatch_cell = Vector2i(1, 4)
		area.exit_scene = SceneSwitcher.VALLES_SCENE
		area.exit_text = word("exit")
		area.hub_place = VallesDepth.ZONE
		area.near_hub = ElevatorDoor.near_hub
		return area
	var car: bool = area_id == CAR_ID
	area.spawn_cell = Vector2i(3, 3) if car else Vector2i(size.x / 2, size.y - 2)
	area.hatch_cell = area.spawn_cell
	area.stairs = [{"id": "out" if car else "down", "cell": STEP_OUT if car else Vector2i(1, 3), "to_area": LOBBY_ID,
		"to_cell": FROM_CAR if car else FROM_FLOOR}]
	return area
