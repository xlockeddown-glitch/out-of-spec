class_name ElevatorRoom
extends Node3D
## What an elevator room looks like and says (slice 531). Plain boxes and cylinders: each thing is
## one named node built by one small function, so later art can take its place. A wall thing is
## built at the back wall, coming out toward +z. Sizes and colours are [PLACEHOLDER].

const WALL_M: float = 2.6
const RIM_M: float = 0.2
const BRASS := Color("#d8a540")
const CREAM := Color("#fff0ce")
const WOOD := Color("#935435")
const DARK := Color("#3a2a33")
const STEEL := Color("#9fb0b4")
const RED := Color("#c0503f")


static func hint(station: String) -> String:
	return "%s: press %s to look." % [ElevatorRooms.word("things/" + station), Controls.prompt(&"interact")]


static func say(station: String) -> String:
	return ElevatorRooms.word("says/" + station)


static func stairs_hint(area_id: String) -> String:
	var kind: String = "car" if area_id == ElevatorRooms.CAR_ID else "floor"
	return "%s: press %s." % [ElevatorRooms.word("stairs/" + kind), Controls.prompt(&"interact")]


func build(scene: WalkAreaScene) -> void:
	name = "ElevatorRoom"
	var area: WalkArea = scene.area
	# Half the floor, m.
	var half := Vector2(float(area.width() - 2), float(area.height() - 2)) * (WalkArea.CELL_M / 2.0)
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(half.y * 2.0 + 7.0)
	_walls(half, area.look["wall"])
	var cells: Dictionary = ElevatorRooms.CELLS[area.id]
	var at: Dictionary[String, Vector3] = {}
	for station: String in cells:
		var spot: Vector3 = area.cell_to_world(cells[station])
		at[station] = Vector3(spot.x, 0.0, -half.y) if (cells[station] as Vector2i).y == 1 else spot
	if area.id == ElevatorRooms.LOBBY_ID:
		_car(at["gate"])
		_drum_house(Vector3(area.cell_to_world(Vector2i(1, 1)).x, 0.0, -half.y))
		_card(at["card"])
		_port(at["port"])
		_tubes(at["tubes"])
		return
	for stair: Dictionary in area.stairs:
		_stairs(Vector3(-half.x, 0.0, area.cell_to_world(stair["cell"]).z))
	if area.id == ElevatorRooms.CAR_ID:
		_bell(at["bell"])
		_key_board(at["keys"])
		_port(at["port"])
		_lever(at["lever"])
		_stool(at["stool"])
		return
	# Between the gauge and the plate, and between the plate and the call button.
	_landing(Vector3((at["gauge"].x + at["plate"].x) / 2.0, 0.0, -half.y))
	_tube(Vector3((at["plate"].x + at["call"].x) / 2.0, 0.0, -half.y))
	_port(at["port"])
	_gauge(at["gauge"])
	_plate(at["plate"])
	_call(at["call"])


## The far walls stand; the near ones are only a rim, so the room is seen into.
func _walls(half: Vector2, tint: Color) -> void:
	_box(self, Vector3(half.x * 2.0 + 0.4, WALL_M, 0.2), Vector3(0.0, WALL_M / 2.0, -half.y - 0.1), tint)
	_box(self, Vector3(0.2, WALL_M, half.y * 2.0), Vector3(-half.x - 0.1, WALL_M / 2.0, 0.0), tint.darkened(0.1))
	_box(self, Vector3(half.x * 2.0 + 0.4, RIM_M, 0.2), Vector3(0.0, RIM_M / 2.0, half.y + 0.1), tint.darkened(0.25))
	_box(self, Vector3(0.2, RIM_M, half.y * 2.0), Vector3(half.x + 0.1, RIM_M / 2.0, 0.0), tint.darkened(0.25))


func _thing(node_name: String, at: Vector3) -> Node3D:
	var thing := Node3D.new()
	thing.name = node_name
	thing.position = at
	add_child(thing)
	return thing


func _box(into: Node3D, size: Vector3, at: Vector3, tint: Color) -> void:
	into.add_child(TunnelLook.part(TunnelLook.box(size), at, TunnelLook.flat_mat(tint)))


## A cylinder; `turn` in degrees lays it over.
func _round(into: Node3D, radius: float, long: float, at: Vector3, tint: Color, turn: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = long
	into.add_child(TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn))


## The shut gate, and the car behind it.
func _car(at: Vector3) -> void:
	var car: Node3D = _thing("Car", at)
	_box(car, Vector3(1.8, 2.3, 0.04), Vector3(0.0, 1.15, 0.02), DARK)
	for bar: int in 6:
		_box(car, Vector3(0.06, 2.3, 0.06), Vector3(-0.85 + 0.34 * bar, 1.15, 0.12), BRASS)
	_box(car, Vector3(2.0, 0.14, 0.2), Vector3(0.0, 2.37, 0.1), BRASS)
	_box(car, Vector3(0.6, 0.35, 0.03), Vector3(0.0, 1.3, 0.17), CREAM)


func _drum_house(at: Vector3) -> void:
	var house: Node3D = _thing("DrumHouse", at)
	_box(house, Vector3(1.8, 0.3, 0.8), Vector3(0.0, 0.15, 0.4), WOOD)
	_round(house, 0.55, 1.3, Vector3(0.0, 0.85, 0.45), STEEL, Vector3(0.0, 0.0, 90.0))
	for side: float in [-0.7, 0.7]:
		_round(house, 0.65, 0.1, Vector3(side, 0.85, 0.45), BRASS, Vector3(0.0, 0.0, 90.0))


func _card(at: Vector3) -> void:
	var card: Node3D = _thing("Card", at)
	_box(card, Vector3(0.9, 0.7, 0.04), Vector3(0.0, 1.45, 0.02), BRASS)
	_box(card, Vector3(0.76, 0.56, 0.02), Vector3(0.0, 1.45, 0.05), CREAM)


func _tubes(at: Vector3) -> void:
	var tubes: Node3D = _thing("Tubes", at)
	for index: int in 5:
		var x: float = -0.6 + 0.3 * index
		_round(tubes, 0.07, 1.6, Vector3(x, 1.8, 0.1), BRASS)
		_round(tubes, 0.13, 0.14, Vector3(x, 1.05, 0.16), BRASS, Vector3(60.0, 0.0, 0.0))


func _port(at: Vector3) -> void:
	var port: Node3D = _thing("Port", at)
	_round(port, 0.4, 0.12, Vector3(0.0, 1.3, 0.06), BRASS, Vector3(90.0, 0.0, 0.0))
	_round(port, 0.28, 0.14, Vector3(0.0, 1.3, 0.08), DARK, Vector3(90.0, 0.0, 0.0))


func _gauge(at: Vector3) -> void:
	var gauge: Node3D = _thing("Gauge", at)
	_round(gauge, 0.36, 0.1, Vector3(0.0, 1.5, 0.05), BRASS, Vector3(90.0, 0.0, 0.0))
	_round(gauge, 0.29, 0.12, Vector3(0.0, 1.5, 0.06), CREAM, Vector3(90.0, 0.0, 0.0))
	_box(gauge, Vector3(0.04, 0.26, 0.02), Vector3(0.0, 1.62, 0.13), RED)


func _plate(at: Vector3) -> void:
	var plate: Node3D = _thing("Plate", at)
	_box(plate, Vector3(1.0, 0.45, 0.06), Vector3(0.0, 1.8, 0.03), BRASS)
	var letters := Label3D.new()
	letters.text = ElevatorRooms.word("plate")
	letters.position = Vector3(0.0, 1.8, 0.07)
	letters.pixel_size = 0.006
	letters.font_size = 48
	letters.outline_size = 0
	letters.modulate = DARK
	plate.add_child(letters)


func _call(at: Vector3) -> void:
	var button: Node3D = _thing("Call", at)
	_box(button, Vector3(0.3, 0.45, 0.06), Vector3(0.0, 1.15, 0.03), BRASS)
	_round(button, 0.08, 0.08, Vector3(0.0, 1.15, 0.09), RED, Vector3(90.0, 0.0, 0.0))


func _tube(at: Vector3) -> void:
	var tube: Node3D = _thing("Tube", at)
	_round(tube, 0.06, 1.4, Vector3(0.0, 1.9, 0.08), BRASS)
	_round(tube, 0.12, 0.14, Vector3(0.0, 1.2, 0.14), BRASS, Vector3(60.0, 0.0, 0.0))


## Where the car would stop: an open frame with the dark of the shaft in it.
func _landing(at: Vector3) -> void:
	var landing: Node3D = _thing("Landing", at)
	_box(landing, Vector3(1.0, 2.2, 0.03), Vector3(0.0, 1.1, 0.015), DARK)
	for side: float in [-0.56, 0.56]:
		_box(landing, Vector3(0.12, 2.3, 0.14), Vector3(side, 1.15, 0.07), BRASS)
	_box(landing, Vector3(1.24, 0.12, 0.14), Vector3(0.0, 2.33, 0.07), BRASS)


## The stairs door, on the left wall.
func _stairs(at: Vector3) -> void:
	var stairs: Node3D = _thing("Stairs", at)
	_box(stairs, Vector3(0.05, 2.1, 1.2), Vector3(0.025, 1.05, 0.0), DARK)
	for side: float in [-0.66, 0.66]:
		_box(stairs, Vector3(0.14, 2.2, 0.12), Vector3(0.07, 1.1, side), WOOD)
	_box(stairs, Vector3(0.14, 0.12, 1.44), Vector3(0.07, 2.24, 0.0), WOOD)
	for step: int in 3:
		_box(stairs, Vector3(0.2, 0.1, 1.1), Vector3(0.6 - 0.2 * step, 0.05 + 0.06 * step, 0.0), STEEL)


func _bell(at: Vector3) -> void:
	var bell: Node3D = _thing("Bell", at)
	_box(bell, Vector3(0.08, 0.08, 0.3), Vector3(0.0, 1.95, 0.15), WOOD)
	var dome := CylinderMesh.new()
	dome.top_radius = 0.06
	dome.bottom_radius = 0.22
	dome.height = 0.3
	bell.add_child(TunnelLook.part(dome, Vector3(0.0, 1.75, 0.28), TunnelLook.flat_mat(BRASS)))


func _key_board(at: Vector3) -> void:
	var board: Node3D = _thing("KeyBoard", at)
	_box(board, Vector3(1.1, 0.8, 0.06), Vector3(0.0, 1.4, 0.03), WOOD)
	for index: int in 8:
		_box(board, Vector3(0.06, 0.14, 0.08), Vector3(-0.39 + 0.26 * (index % 4), 1.6 - 0.36 * (index / 4), 0.09), BRASS)


func _lever(at: Vector3) -> void:
	var lever: Node3D = _thing("Lever", at)
	_box(lever, Vector3(0.45, 0.6, 0.45), Vector3(0.0, 0.3, 0.0), BRASS)
	_round(lever, 0.05, 0.9, Vector3(0.0, 0.95, 0.12), STEEL, Vector3(18.0, 0.0, 0.0))
	_round(lever, 0.1, 0.16, Vector3(0.0, 1.4, 0.27), RED, Vector3(18.0, 0.0, 0.0))


func _stool(at: Vector3) -> void:
	var stool: Node3D = _thing("Stool", at)
	_round(stool, 0.3, 0.1, Vector3(0.0, 0.55, 0.0), RED)
	_round(stool, 0.06, 0.5, Vector3(0.0, 0.25, 0.0), WOOD)
	_round(stool, 0.22, 0.05, Vector3(0.0, 0.025, 0.0), WOOD)
