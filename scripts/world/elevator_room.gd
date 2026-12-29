class_name ElevatorRoom
extends Node3D
## The moving pieces follow the shared clock. Only a room that saw a trip rings for it.

signal arrival(words: String)

const BEAT_S: float = 0.44
const DRAW_S: float = 0.10
const CHIME: AudioStream = preload("res://assets/sounds/cave_chime.wav")

var car: ElevatorProps
var shaft: ElevatorProps
var lever: ElevatorProps
var bell: ElevatorProps
var landing: ElevatorProps
var button: ElevatorProps
var rack: ElevatorProps
var second_barometer: ElevatorProps
var recorder: ElevatorProps
## This floor's set (slice 543). Null in the lobby and the car. Later slices use furniture.piece(id).
var furniture: ElevatorFloorProps = null
## Slice 538a: the last stop's own light. Null on every other floor.
var top: ElevatorTopRoom = null
var _plate_words: Label3D = null
## Slice 536b: on Floor 3, seen once Mrs. Bell was left in peace.
var wreath: Node3D = null
var _place: String
var _card_on_gate: MeshInstance3D
var _sound := AudioStreamPlayer.new()
var _expected: Dictionary = {}
## The trip already rung for: a guest's clock may step back a little after the arrival.
var _rung: Dictionary = {}
var _strikes_left: int = 0
var _again: bool = false
var _beat: float = -1.0
var _raised: bool = false
## Slice 539: the figures standing here, by name -> [the figure, whose mood it shows].
var _people: Dictionary[String, Array] = {}
var _scene: WalkAreaScene
## Slice 538b: the trio's music. Null outside the car.
var _music: ElevatorMusic = null
## Bodies that are no wall yet, because you may be standing in them -> their footprint.
var _open_solids: Dictionary[StaticBody3D, Rect2] = {}

## Along the car's free side, clear of port, stool and spawn. Name, x, z, length and model. [PLACEHOLDER]
## A step from the low wall and open towards it, or it would hide the linings from the camera.
const TRIO: Array[Array] = [
	["Case1", 2.35, 1.0, 0.8, "horn_case"], ["Case2", 2.25, -1.15, 1.2, "slide_case"],
	["Case3", 2.25, -2.2, 0.6, "fiddle_case"], ["MusicStand", 2.72, 0.0, 0.4, "music_stand"],
]
const TRIO_DEPTH: float = 0.46

const TURN_RATE: float = 5.0
const WALL_M: float = 2.6
const LOBBY_SHAFT_DEPTH: float = 0.65
const LOBBY_SHAFT_HEIGHT: float = 1.8
## The room's camera looks as steeply down as it looks along z. So what stands behind the car's gate wall
## is hidden by it as long as its height less its z is smaller than this, m: the wall's top edge has 6.15.
const CAR_SHAFT_SIGHT: float = 6.1
## A thinner slice of rock than this is left out, m.
const THIN_ROCK: float = 0.03
const RIM_M: float = 0.2
const BRASS := Color("#d8a540")
const CREAM := Color("#fff0ce")
const WOOD := Color("#935435")
const DARK := Color("#3a2a33")
const STEEL := Color("#9fb0b4")
const LEAF := Color("#4f7a4a")
## The wreath's middle, on the floor before the luggage desk and beside whoever looks into the case. [PLACEHOLDER]
const WREATH_AT := Vector3(3.9, 0.28, -0.42)
## Her lamp while she is left in peace. [PLACEHOLDER]
const LAMP_LOW: float = 0.25


static func hint(station: String) -> String:
	if ElevatorCar.runs(GameState.elevator_state) and station in ["port", "gauge", "card"]:
		return ElevatorRooms.word("prompts/" + station) % Controls.prompt(&"interact")
	return "%s: press %s to look." % [ElevatorRooms.word("things/" + station), Controls.prompt(&"interact")]


static func say(station: String) -> String:
	return ElevatorRooms.word("says/" + station)


static func stairs_hint(area_id: String) -> String:
	var kind: String = "car" if area_id == ElevatorRooms.CAR_ID else "floor"
	return "%s: press %s." % [ElevatorRooms.word("stairs/" + kind), Controls.prompt(&"interact")]


func build(scene: WalkAreaScene) -> void:
	name = "ElevatorRoom"
	_scene = scene
	var area: WalkArea = scene.area
	# Half the floor, m.
	var half := Vector2(float(area.width() - 2), float(area.height() - 2)) * (WalkArea.CELL_M / 2.0)
	# The whole room fits. Keep it still as the player walks.
	scene.camera.target = self
	scene.camera.follow_smoothing = 0.0
	scene.camera.v_offset = 1.4
	scene.camera.show_height(half.y * 2.0 + 7.0)
	_place = ElevatorRooms.place_of_id(area.id)
	_sound.stream = CHIME
	_sound.volume_db = -9.0
	_sound.max_polyphony = 3
	add_child(_sound)
	if area.id == ElevatorRooms.CAR_ID:
		_inside()
		return
	_walls(half, area.look["wall"])
	var cells: Dictionary = ElevatorRooms.CELLS[area.id]
	var at: Dictionary[String, Vector3] = {}
	for station: String in cells:
		var spot: Vector3 = area.cell_to_world(cells[station])
		at[station] = Vector3(spot.x, 0.0, -half.y) if (cells[station] as Vector2i).y == 1 else spot
	if area.id == ElevatorRooms.LOBBY_ID:
		_lobby_gate(at["gate"])
		_drum_house(Vector3(area.cell_to_world(Vector2i(1, 1)).x, 0.0, -half.y))
		_card(at["card"])
		_port(at["port"])
		_tubes(at["tubes"])
		# Against the side wall, behind whoever uses it, and clear of the way out's sign.
		rack = _piece(_thing("Rack", Vector3(-half.x + 0.4, 0.0, at["rack"].z - 0.25)), "weight_rack")
		rack.rotation.y = PI / 2.0
		return
	for stair: Dictionary in area.stairs:
		_stairs(Vector3(-half.x, 0.0, area.cell_to_world(stair["cell"]).z))
	var gate := Vector3(0.0, 0.0, -half.y + 0.25)
	landing = _piece(_thing("Landing", gate), "landing")
	bell = _piece(_thing("Bell", gate + Vector3(1.47, 2.36, 0.0)), "bell")
	_tube(Vector3((at["plate"].x + at["call"].x) / 2.0, 0.0, -half.y))
	_port(at["port"])
	_gauge(at["gauge"])
	_plate(at["plate"] + Vector3.RIGHT * 0.3)  # Clear of the bell beside the landing.
	button = _piece(_thing("Call", at["call"] + Vector3.UP * 1.25), "call_button")
	furniture = ElevatorFurniture.furnish(self, _place)
	if _place == ElevatorCase.TOP:
		top = ElevatorTopRoom.new(furniture, _plate_words)


## The far walls stand; the near ones are only a rim, so the room is seen into.
func _walls(half: Vector2, tint: Color) -> void:
	if _place == ElevatorCase.LOBBY:
		# Leave the width of the lattice clear so the car is visible behind it.
		var gap: float = ElevatorProps.GATE_M
		var wide: float = half.x + 0.2 - gap
		for side: float in [-1.0, 1.0]:
			_box(self, Vector3(wide, WALL_M, 0.2), Vector3(side * (gap + wide / 2.0), WALL_M / 2.0, -half.y - 0.1), tint)
		var back := _thing("ShaftBacking", Vector3(0.0, LOBBY_SHAFT_HEIGHT / 2.0, -half.y - LOBBY_SHAFT_DEPTH))
		_box(back, Vector3(2.0 * (gap + LOBBY_SHAFT_DEPTH), LOBBY_SHAFT_HEIGHT, 0.2), Vector3.ZERO, DARK)
	else:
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


func _piece(parent: Node, id: String) -> ElevatorProps:
	var prop: ElevatorProps = ElevatorProps.make(id)
	prop.name = "Piece"
	parent.add_child(prop)
	return prop


func _inside() -> void:
	car = ElevatorProps.make("car")
	add_child(car)
	shaft = ElevatorProps.make("shaft")
	shaft.position = ElevatorProps.SHAFT_AT
	add_child(shaft)
	shaft.parts["body"].hide()
	_tuck_shaft()
	_thing("Stairs", Vector3(0.0, 0.0, ElevatorProps.GATE_Z))
	# The car supplies the wall markers and the stool.
	lever = _piece(car.get_node("Lever"), "lever")
	bell = _piece(car.get_node("Bell"), "bell")
	_piece(car.get_node("Port"), "port")
	_piece(car.get_node("Barometer"), "barometer")
	var keys: Node = car.get_node("Keys")
	keys.name = "KeyBoard"
	_piece(keys, "key_board")
	_music = ElevatorMusic.new()
	add_child(_music)


## The shaft piece keeps its full stack for other uses. In the car the courses above the gate would show over
## the wall: each is pressed towards the gate just far enough to stay out of sight, and the highest are left out.
## The rock still fills the gate up to its top.
func _tuck_shaft() -> void:
	for part: MeshInstance3D in shaft._rock:
		part.visible = _tuck(part)
	for part: MeshInstance3D in shaft._stop:
		part.visible = part.visible and _tuck(part)


## Keeps the front of the piece where it is. False when nothing of it can stay.
func _tuck(part: MeshInstance3D) -> bool:
	var box: AABB = part.get_aabb()
	var farthest: float = part.position.y + box.end.y - CAR_SHAFT_SIGHT - shaft.position.z
	var deep: float = minf(box.end.z - farthest, box.size.z)
	if deep < THIN_ROCK:
		return false
	part.scale.z = deep / box.size.z
	part.position.z = box.end.z * (1.0 - part.scale.z)
	return true


func _lobby_gate(at: Vector3) -> void:
	# A shallow view into the car, facing the lobby.
	car = _piece(_thing("Car", at), "car")
	car.get_node("Port").name = "CarPort"
	car.rotation.y = PI
	car.scale.z = 0.28
	car.position.z = ElevatorProps.GATE_Z * car.scale.z + 0.16
	bell = _piece(car.get_node("Bell"), "bell")
	_card_on_gate = TunnelLook.part(TunnelLook.box(Vector3(0.6, 0.35, 0.03)), at + Vector3(0.0, 1.3, 0.2), TunnelLook.flat_mat(CREAM))
	add_child(_card_on_gate)


func update_car(state: Dictionary, now: float, delta: float) -> void:
	var trip: Dictionary = state.car
	var running: bool = ElevatorCar.runs(state)
	var moving: bool = running and ElevatorCar.moving(trip, now)
	var inside: bool = _place == ElevatorRooms.CAR
	var here: bool = inside or trip.to == _place
	var opened: float = 1.0 if running and here and not moving else 0.0
	if car != null:
		car.gate(opened)
		# Once the last stop is counted Merritt has its lamp out, until the car may go there.
		car.lamps(state.stage != "counted")
	if rack != null:
		rack.plates(int(state.weights) / ElevatorCase.PLATE_KG)
	if second_barometer != null:
		second_barometer.visible = state["second_at"] != ""
		# The one that stayed down hangs here: only the second one has the scuffs.
		second_barometer.second(ElevatorSwap.bottom_meter(state) == ElevatorCase.SECOND)
	if recorder != null:
		recorder.visible = state["second_at"] != ""
		recorder.run(int(state["recorder_from"]) >= 0)
	if inside:
		shaft.height(ElevatorCase.car_height(trip, now))
		_tuck_shaft()
		lever.notch(ElevatorCase.PLACES.find(trip.to) if moving else 0)
	elif landing != null:
		landing.open(opened)
		button.lamp(moving and here)
	else:
		_card_on_gate.visible = not running
		car.parts["body"].visible = not moving and here
	_update_meeting(state)
	if top != null:
		top.update(state, delta)
	if moving and here:
		_expected = trip
	elif not _expected.is_empty():
		if running and here and _expected == trip and _rung != trip:
			_rung = trip.duplicate()
			_ring(trip.to, ElevatorCar.counted(state))
		_expected = {}
	_advance_bell(delta)
	_update_lasts(state)


## Slice 538b: what stays from the last stop on. Called every frame, so that it comes and goes while
## somebody stands here, on every screen.
func _update_lasts(state: Dictionary) -> void:
	var lasts: bool = ElevatorLasts.lasts(state)
	if _place == ElevatorRooms.CAR:
		var playing: bool = ElevatorLasts.music(state, GameClock.get_hour())
		if playing != has_node(^"MusicStand"):
			_show_trio(playing)
		_music.hushed = _beat >= 0.0 or _sound.playing
	elif ElevatorLasts.has_sign(_place):
		if lasts != has_node(^"HeightSign"):
			if lasts:
				_height_sign()
			else:
				_clear("HeightSign")
		if _place == "f1" and lasts != has_node(^"SeedTrunk"):
			if lasts:
				_seed_trunk()
			else:
				_clear("SeedTrunk")
	_close_solids()


func _clear(node_name: String) -> void:
	var thing: Node = get_node(node_name)
	for body: StaticBody3D in _open_solids.keys():
		if thing.is_ancestor_of(body):
			_open_solids.erase(body)
	thing.free()


## A body for a thing that comes while people are about. It is no wall until you are out of it, so
## nobody is caught inside.
func _solid(thing: Node3D, size: Vector3) -> void:
	var body: StaticBody3D = _scene._box_body(str(thing.name) + "Body", size, Vector3.UP * (size.y / 2.0))
	body.input_ray_pickable = false
	body.collision_layer = 0
	thing.add_child(body)
	_open_solids[body] = Rect2(thing.position.x - size.x / 2.0, thing.position.z - size.z / 2.0, size.x, size.z)


func _close_solids() -> void:
	if _open_solids.is_empty():
		return
	var at: Vector3 = to_local(_scene.walker.global_position)
	for body: StaticBody3D in _open_solids.keys():
		if not _open_solids[body].grow(Walker.FREE_M).has_point(Vector2(at.x, at.z)):
			body.collision_layer = 1
			_open_solids.erase(body)


## The true height under the old plate, which stays as it is.
func _height_sign() -> void:
	var board: Node3D = _thing("HeightSign", (get_node(^"Plate") as Node3D).position + Vector3.UP * 1.19)
	_box(board, Vector3(1.24, 0.74, 0.03), Vector3(0.0, 0.0, 0.015), BRASS)
	_box(board, Vector3(1.16, 0.66, 0.05), Vector3(0.0, 0.0, 0.025), CREAM)
	var letters := Label3D.new()
	letters.name = "Words"
	# On one line it would run behind the hotel's key rack.
	letters.text = ElevatorLasts.sign_words(_place).replace(" ±", "\n±")
	letters.position = Vector3(0.0, 0.0, 0.055)
	letters.line_spacing = -14.0
	letters.pixel_size = 0.006
	letters.font_size = 48
	letters.outline_size = 0
	letters.modulate = DARK
	board.add_child(letters)


## Ansel's, shut, with its front to the room.
func _seed_trunk() -> void:
	var foot: Vector2 = ElevatorFurniture.TRUNK_SIZE
	var trunk: Node3D = _thing("SeedTrunk", Vector3(ElevatorFurniture.TRUNK_AT.x, 0.0, ElevatorFurniture.TRUNK_AT.y))
	_stand(trunk, "seed_trunk", -PI / 2.0)
	_solid(trunk, Vector3(foot.x, 0.70, foot.y))


func _stand(thing: Node3D, id: String, turned: float) -> void:
	var piece: ElevatorFloorProps = ElevatorFloorProps.make(id)
	piece.name = "Model"
	piece.rotation.y = turned
	thing.add_child(piece)


## Three open cases and a music stand along the car's free wall. The men are away: see the stool's line.
func _show_trio(playing: bool) -> void:
	for spot: Array in TRIO:
		var node_name: String = spot[0]
		if not playing:
			_clear(node_name)
			continue
		var thing: Node3D = _thing(node_name, Vector3(spot[1], 0.0, spot[2]))
		_stand(thing, spot[4], PI / 2.0)
		_solid(thing, Vector3(TRIO_DEPTH, 0.8, spot[3]))


## Slice 536b: Mrs. Bell's pose, her lamp and the wreath, and the hotel's sign, each from the shared
## clock and book. Called every frame, so only what differs is touched. The lid never opens.
func _update_meeting(state: Dictionary) -> void:
	if furniture == null:
		return
	if _place == ElevatorCase.SWAP_AT:
		_show_sign(ElevatorMeeting.agreed(state))
		var title: String = ElevatorRooms.title(_scene.area.id)
		if _scene.area.title != title:
			if is_instance_valid(_scene._hint) and _scene._hint.text == _scene.area.title:
				_scene._hint.text = title
			_scene.area.title = title
	elif _place == "f3":
		var day: int = GameClock.get_day_index()
		var bell_case: ElevatorFloorProps = furniture.piece("bell_case")
		var tenant := bell_case.get_node(^"Soil/CaseTenant") as MrsBell
		var pose: String = ElevatorMeeting.pose_for(state, day, GameClock.get_hour())
		if tenant.pose_id != pose:
			tenant.pose(pose)
		var resting: bool = ElevatorMeeting.resting(state, day)
		if wreath == null:
			_make_wreath()
		elif wreath.visible == resting:
			return
		wreath.visible = resting
		bell_case.dim(LAMP_LOW if resting else 1.0)


## Two lines need smaller letters: the board stays as it is.
func _show_sign(halfway: bool) -> void:
	var words: Node3D = furniture.piece("hotel_sign").get_node(^"Words")
	if words.has_node(^"Under") == halfway:
		return
	var name_line := words.get_node(^"Letter") as Label3D
	name_line.text = ElevatorRooms.word("halfway" if halfway else ElevatorFurniture.SIGN_KEY)
	name_line.font_size = 30 if halfway else 40
	name_line.position.y = 0.05 if halfway else 0.0
	if not halfway:
		words.get_node(^"Under").free()
		return
	var under := name_line.duplicate() as Label3D
	under.name = "Under"
	under.text = ElevatorRooms.word("halfway_under")
	under.font_size = 20
	under.position.y = -0.075
	words.add_child(under)


## Leopold's small one: green, with a few flowers, leaning on the front of the desk.
func _make_wreath() -> void:
	wreath = _thing("Wreath", WREATH_AT)
	wreath.rotation_degrees.x = -14.0
	var ring := TorusMesh.new()
	ring.inner_radius = 0.15
	ring.outer_radius = 0.27
	wreath.add_child(TunnelLook.part(ring, Vector3.ZERO, TunnelLook.flat_mat(LEAF), Vector3(90.0, 0.0, 0.0)))
	for index: int in 5:
		var turn: float = TAU * index / 5.0
		wreath.add_child(TunnelLook.part(TunnelLook.sphere(0.045), Vector3(sin(turn) * 0.21, cos(turn) * 0.21, 0.06),
			TunnelLook.flat_mat(CREAM if index % 2 == 0 else BRASS)))


func _ring(place: String, counted: bool) -> void:
	_strikes_left = maxi(1, ElevatorCase.PLACES.find(place))
	_again = place == "f5" and not counted
	_beat = DRAW_S
	_raised = true
	bell.lift(1.0)
	arrival.emit(ElevatorCar.line("bell/" + ("again" if _again else str(_strikes_left))))


func _advance_bell(delta: float) -> void:
	if _beat < 0.0:
		return
	_beat -= delta
	while _beat <= 0.0:
		if not _raised:
			_beat += DRAW_S if _strikes_left > 0 else BEAT_S
			_raised = true
			bell.lift(1.0)
		elif _strikes_left > 0:
			bell.strike()
			_sound.play()
			_raised = false
			_strikes_left -= 1
			_beat += BEAT_S - DRAW_S
			if _strikes_left == 0 and not _again:
				_beat = -1.0
				return
		else:
			bell.lift(0.0)
			_beat = -1.0
			return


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
	_piece(_thing("Port", at + Vector3.UP * 1.3), "port")
	if _place == ElevatorCase.LOBBY:
		second_barometer = _piece(_thing("SecondBarometer", at + Vector3(-0.45, 1.3, 0.0)), "barometer")
		second_barometer.second(true)
		second_barometer.visible = false
		recorder = _piece(_thing("Recorder", at + Vector3(0.55, 0.0, 0.35)), "recorder")
		recorder.visible = false


func _gauge(at: Vector3) -> void:
	_piece(_thing("Gauge", at + Vector3.UP * 1.5), "gauge").needle(1.0)  # Stopped at TOP.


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
	_plate_words = letters


func _tube(at: Vector3) -> void:
	var tube: Node3D = _thing("Tube", at)
	_round(tube, 0.06, 1.4, Vector3(0.0, 1.9, 0.08), BRASS)
	_round(tube, 0.12, 0.14, Vector3(0.0, 1.2, 0.14), BRASS, Vector3(60.0, 0.0, 0.0))


## The stairs door, on the left wall.
func _stairs(at: Vector3) -> void:
	var stairs: Node3D = _thing("Stairs", at)
	_box(stairs, Vector3(0.05, 2.1, 1.2), Vector3(0.025, 1.05, 0.0), DARK)
	for side: float in [-0.66, 0.66]:
		_box(stairs, Vector3(0.14, 2.2, 0.12), Vector3(0.07, 1.1, side), WOOD)
	_box(stairs, Vector3(0.14, 0.12, 1.44), Vector3(0.07, 2.24, 0.0), WOOD)
	for step: int in 3:
		_box(stairs, Vector3(0.2, 0.1, 1.1), Vector3(0.6 - 0.2 * step, 0.05 + 0.06 * step, 0.0), STEEL)


## Slice 539: the figures of ElevatorTalk's `id`, at that place.
func stand_person(id: String, place: Dictionary) -> void:
	for who: String in place["figures"]:
		var figure: NpcFigure = NpcFigure.make(who)
		figure.name = "Person" + who.capitalize()
		figure.position = place["figures"][who][0]
		figure.rotation.y = place["figures"][who][1]
		add_child(figure)
		# The name as in the Quiet House, with the mood kept as far above it as it was.
		var tag := figure.get_node("NameTag") as Label3D
		(figure.get_node("MoodIcon") as Node3D).position.y += 1.94 - tag.position.y
		tag.pixel_size = 0.01
		tag.position.y = 1.94
		_people[who] = [figure, id, figure.rotation.y]
	if not GameState.npc_moods_changed.is_connected(_show_moods):
		GameState.npc_moods_changed.connect(_show_moods)
	_show_moods()


func remove_person(id: String) -> void:
	for who: String in _people.keys():
		if _people[who][1] == id:
			(_people[who][0] as Node).free()
			_people.erase(who)


func _show_moods() -> void:
	for row: Array in _people.values():
		(row[0] as NpcFigure).set_mood(NpcTalk.mood_of(row[1]))


## Each looks at whoever is nearest: `walkers` are you and the friends here.
func turn_people(walkers: Array[Node3D], delta: float) -> void:
	for row: Array in _people.values():
		var figure: NpcFigure = row[0]
		var nearest: Vector3 = walkers[0].position - figure.position
		for walker: Node3D in walkers:
			var offset: Vector3 = walker.position - figure.position
			if offset.length_squared() < nearest.length_squared():
				nearest = offset
		if nearest.length_squared() <= 0.01:
			continue
		var to: float = atan2(-nearest.x, -nearest.z)
		# Merritt came up for the view. She looks round only at somebody who is near enough to talk.
		if _place == ElevatorCase.TOP and Vector2(nearest.x, nearest.z).length() > WalkArea.REACH_M:
			to = row[2]
		figure.rotation.y = lerp_angle(figure.rotation.y, to, 1.0 - exp(-TURN_RATE * delta))
