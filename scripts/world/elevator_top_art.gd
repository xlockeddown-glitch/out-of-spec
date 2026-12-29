class_name ElevatorTopArt
extends RefCounted
## Constance's room. The fittings slip over the old hardware, leaving the working
## faces, the lettering and all the moving parts in their original nodes.

const WALNUT := Color("#623c39")
const WOOD := Color("#985737")
const WORN := Color("#d28b5c")
const PEG := Color("#edbe8b")
const LINEN := Color("#f5e4c5")
const SHADE := Color("#cda787")
const CLAY := Color("#ba674b")
const PEACH := Color("#e29575")
const PLUM := Color("#683e58")
const MULBERRY := Color("#965e74")
const INK := Color("#392939")
const SAGE := Color("#829765")
const MOSS := Color("#536748")
const DAWN := Color("#7296bf")
const SKY := Color("#b4cde3")
const FRONT := Vector3(90, 0, 0)
const WEST := Vector3(0, 90, 0)


static func build(things: ElevatorFloorProps) -> void:
	RoundKit.node(things, "TopArt", "elevator_top_art", _draw)


static func _draw(k: RoundKit) -> void:
	# The inside faces are at x = -7 and z = -4. The first click boxes start
	# 0.20 m in. Only the speaking horn, between stations, needs a deeper lip.
	k.frame = RoundKit.pose(Vector3(-7, 0, 1), WEST)
	_stair_door(k)
	_door_frame(k)
	k.frame = RoundKit.pose(Vector3(2, 1.8, -4))
	_plate(k)
	k.frame = RoundKit.pose(Vector3(4, 0, -4))
	_speaking_tube(k)
	k.frame = RoundKit.pose(Vector3(-6, 1.3, -4))
	_weather_port(k)
	k.frame = RoundKit.pose(Vector3(-2, 1.5, -4))
	_gauge(k)
	k.frame = RoundKit.pose(Vector3(6, 1.25, -4))
	_call(k)
	k.frame = RoundKit.pose(Vector3(-4.75, 1.55, -4))
	_coat(k)


## A board facing into the room, rounded in elevation as well as in depth.
static func _board(k: RoundKit, at: Vector3, width: float, height: float, depth: float, bend: float, color: Color) -> void:
	k.box(Vector3(width, depth, height), color, at, FRONT, bend, minf(depth * 0.34, bend * 0.7))


static func _stud(k: RoundKit, at: Vector3, radius: float, color: Color) -> void:
	k.ball(Vector3(2.0, 2.0, 1.15) * radius, color, at, Vector3.ZERO, 8)


## Opposite tips of a six-sided pad reach the wall and the back of the trim.
static func _pad(k: RoundKit, x: float, y: float) -> void:
	k.ball(Vector3(0.086, 0.092, 0.044), WALNUT, Vector3(x, y, 0.022), Vector3.ZERO, 6)


## The dark slab stays as the reveal. A round dawn over three courses of canyon
## rock echoes the real view on the other side of this jamb.
static func _stair_door(k: RoundKit) -> void:
	_board(k, Vector3(0, 1.164, 0.065), 1.16, 1.82, 0.05, 0.11, PLUM)
	for i: int in 5:
		var x: float = (i - 2) * 0.214
		_board(k, Vector3(x, 1.185, 0.095), 0.205, 1.68, 0.042, 0.078, MULBERRY if i % 2 == 0 else Color("#89516a"))
	_board(k, Vector3(0, 0.405, 0.12), 1.085, 0.154, 0.039, 0.07, WORN)
	for side: float in [-1.0, 1.0]:
		_stud(k, Vector3(side * 0.464, 0.405, 0.14), 0.025, PEG)
	var hub := Vector3(0, 1.53, 0.105)
	k.can(0.403, 0.397, 0.038, WALNUT, hub, FRONT, 24)
	k.can(0.349, 0.35, 0.021, DAWN, hub + Vector3.BACK * 0.027, FRONT, 24)
	k.ring(0.355, 0.036, PEG, hub + Vector3.BACK * 0.041, FRONT, 24)
	_stud(k, Vector3(-0.056, 1.547, 0.139), 0.092, LINEN)
	for i: int in 3:
		var y: float = 1.414 - i * 0.067
		var half: float = 0.305 - 0.046 * i
		var ridge: Array[Vector3] = [
			Vector3(-half, y, 0.15), Vector3(-0.106, y + 0.039, 0.15),
			Vector3(0.068, y - 0.008, 0.15), Vector3(half, y + 0.046, 0.15),
		]
		k.tube(RoundKit.curve(ridge, 3), 0.038, [PEACH, CLAY, PLUM][i], 8)
	# Turned ends on the pull.
	for y: float in [0.752, 1.05]:
		k.can(0.063, 0.046, 0.044, WALNUT, Vector3(0.397, y, 0.107), FRONT, 10)
	k.tube(RoundKit.curve([
		Vector3(0.397, 0.752, 0.137), Vector3(0.397, 0.798, 0.167),
		Vector3(0.397, 1.004, 0.167), Vector3(0.397, 1.05, 0.137),
	], 3), 0.021, PEG, 8)


## Cap the two old square jambs. Stop above the steps and leave the full
## 1.2 m opening between the uprights.
static func _door_frame(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.66
		_board(k, Vector3(x, 1.18, 0.135), 0.12, 2.12, 0.085, 0.057, WOOD)
		_board(k, Vector3(x, 0.235, 0.128), 0.119, 0.33, 0.116, 0.055, WALNUT)
		k.rod(Vector3(x, 0.382, 0.171), Vector3(x, 2.19, 0.171), 0.016, WORN, 8)
		for y: float in [0.41, 2.1]:
			_board(k, Vector3(x, y, 0.152), 0.118, 0.08, 0.075, 0.035, PEG)
	_board(k, Vector3(0, 2.236, 0.122), 1.565, 0.174, 0.094, 0.08, WALNUT)
	k.tube(RoundKit.curve([
		Vector3(-0.69, 2.235, 0.151), Vector3(-0.34, 2.314, 0.151),
		Vector3(0, 2.336, 0.151), Vector3(0.34, 2.314, 0.151), Vector3(0.69, 2.235, 0.151),
	], 4), 0.035, WORN, 8)
	# Six stops. The last fastening has been polished pale.
	for i: int in 6:
		_stud(k, Vector3((i - 2.5) * 0.185, 2.218, 0.165), 0.033, LINEN if i == 5 else PEG)


static func _plate(k: RoundKit) -> void:
	# Old face +0.060, inset +0.065, original Label3D +0.070.
	_board(k, Vector3(0, 0, 0.024), 1.355, 0.641, 0.04, 0.135, WALNUT)
	_board(k, Vector3(0, 0, 0.044), 1.295, 0.59, 0.029, 0.117, WORN)
	_board(k, Vector3(0, 0, 0.057), 1.195, 0.51, 0.016, 0.076, LINEN)
	for side: float in [-1.0, 1.0]:
		for top: float in [-1.0, 1.0]:
			_stud(k, Vector3(side * 0.611, top * 0.207, 0.056), 0.023, PEG)
	# The grease pencil hangs from a long cord, just outside the writing.
	k.can(0.049, 0.038, 0.082, WOOD, Vector3(0.646, 0.067, 0.031), FRONT, 10)
	_stud(k, Vector3(0.646, 0.067, 0.113), 0.042, PEG)
	k.tube(RoundKit.curve([
		Vector3(0.646, 0.072, 0.095), Vector3(0.718, 0.06, 0.097),
		Vector3(0.792, -0.058, 0.101), Vector3(0.782, -0.316, 0.107),
	], 4), 0.009, PLUM)
	k.lathe([
		Vector2(0, 0), Vector2(0.013, 0.041), Vector2(0.027, 0.098), Vector2(0.027, 0.314),
		Vector2(0.032, 0.318), Vector2(0.032, 0.358), Vector2(0.023, 0.368), Vector2(0, 0.37),
	], [INK, PEG, DAWN, WALNUT, PEG, WORN, WOOD], Vector3(0.747, -0.672, 0.106), Vector3(0, 0, -6), 10)


## A turned mouthpiece over the two brass drums, with a tethered stopper for
## the end of a conversation with Mrs. Penhallow.
static func _speaking_tube(k: RoundKit) -> void:
	_board(k, Vector3(0, 1.327, 0.033), 0.49, 0.652, 0.057, 0.225, WALNUT)
	_board(k, Vector3(0, 1.327, 0.068), 0.434, 0.579, 0.046, 0.19, CLAY)
	for height: float in [1.55, 2.287]:
		_board(k, Vector3(0, height, 0.041), 0.428, 0.129, 0.071, 0.06, WOOD)
		for side: float in [-1.0, 1.0]:
			_stud(k, Vector3(0.151 * side, height, 0.075), 0.026, PEG)
		k.can(0.084, 0.082, 0.105, WORN, Vector3(0, height - 0.05, 0.092), Vector3.ZERO, 16)
		k.ring(0.081, 0.01, PEG, Vector3(0, height, 0.092), Vector3.ZERO, 16)
	k.lathe([
		Vector2(0, -0.04), Vector2(0.121, -0.037), Vector2(0.127, 0.006),
		Vector2(0.155, 0.055), Vector2(0.157, 0.075), Vector2(0.145, 0.087),
		Vector2(0.126, 0.087), Vector2(0.118, 0.081), Vector2(0, 0.076),
	], [WALNUT, WOOD, WORN, PEG, LINEN, PEG, WALNUT, INK], Vector3(0, 1.2, 0.14), Vector3(60, 0, 0), 20)
	k.tube(RoundKit.curve([
		Vector3(0.17, 1.22, 0.085), Vector3(0.245, 1.045, 0.099),
		Vector3(0.212, 0.871, 0.106), Vector3(0.128, 0.809, 0.106),
	], 3), 0.01, PEG)
	k.lathe([
		Vector2(0, 0), Vector2(0.081, 0.009), Vector2(0.09, 0.074), Vector2(0.095, 0.085),
		Vector2(0.091, 0.11), Vector2(0.034, 0.125), Vector2(0.022, 0.152), Vector2(0, 0.155),
	], [WOOD, SHADE, WALNUT, PLUM, MULBERRY, WORN, PEG], Vector3(0.127, 0.66, 0.105), Vector3.ZERO, 12)


## An insulated collar for the outside air and a little rest under the tap.
static func _weather_port(k: RoundKit) -> void:
	k.ring(0.221, 0.055, MOSS, Vector3(0, 0, 0.055), FRONT, 20)
	k.ring(0.24, 0.019, SAGE, Vector3(0, 0, 0.1), FRONT, 20)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.181, -0.148, 0.055), Vector3(side * 0.181, -0.36, 0.08), 0.023, WOOD)
	k.box(Vector3(0.512, 0.071, 0.18), WORN, Vector3(0, -0.37, 0.095), Vector3.ZERO, 0.076)
	k.box(Vector3(0.441, 0.025, 0.129), WALNUT, Vector3(0, -0.34, 0.095), Vector3.ZERO, 0.059)


## The needle stopped here. Leave the dial and its stem entirely uncovered.
static func _gauge(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		_pad(k, side * 0.313, 0)
		var bow: Array[Vector3] = []
		for i: int in 15:
			var a: float = i * 0.202
			bow.append(Vector3(side * (0.022 + 0.292 * sin(a)), 0.312 * cos(a), 0.065))
		k.tube(bow, 0.064, PLUM, 10, 0.75)
		_stud(k, bow[-1], 0.05, WORN)
		for mark: int in [3, 7, 11]:
			_stud(k, bow[mark] + Vector3.BACK * 0.055, 0.032, LINEN if mark == 3 else PEG)
	_stud(k, Vector3(0, 0.308, 0.094), 0.067, WORN)


## A finger-worn scallop around the call switch. Two leaves meet below it.
static func _call(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		_pad(k, side * 0.171, 0)
		k.tube(RoundKit.curve([
			Vector3(0, 0.299, 0.052), Vector3(side * 0.165, 0.205, 0.052),
			Vector3(side * 0.171, -0.073, 0.052), Vector3(side * 0.128, -0.243, 0.052),
			Vector3(0, -0.318, 0.052),
		], 4), 0.052, WOOD, 8)
		k.ball(Vector3(0.222, 0.088, 0.069), SAGE, Vector3(side * 0.078, -0.293, 0.088), Vector3(0, 0, side * 32), 10)
	_stud(k, Vector3(0, 0.3, 0.097), 0.057, PEG)
	_stud(k, Vector3(0, -0.347, 0.097), 0.041, LINEN)


## Give the hanging cloth a back, shoulders and sleeves. Keep the second hook free.
static func _coat(k: RoundKit) -> void:
	_board(k, Vector3(0, 0, 0.025), 1.071, 0.243, 0.04, 0.109, WALNUT)
	_board(k, Vector3(0, 0, 0.047), 1.016, 0.192, 0.029, 0.084, WORN)
	for side: float in [-1.0, 1.0]:
		_stud(k, Vector3(side * 0.445, 0, 0.058), 0.022, PEG)
	var rows: Array[PackedVector3Array] = []
	# Hem to neck, with the folds pinched in under the hook.
	for tier: Vector3 in [
		Vector3(-0.786, 0, 0), Vector3(-0.782, 0.2, 0.07), Vector3(-0.744, 0.232, 0.081),
		Vector3(-0.693, 0.223, 0.082), Vector3(-0.39, 0.195, 0.079), Vector3(-0.165, 0.191, 0.075),
		Vector3(-0.098, 0.175, 0.072), Vector3(-0.032, 0.106, 0.063), Vector3(0.022, 0.041, 0.034), Vector3(0.026, 0, 0),
	]:
		var row := PackedVector3Array()
		for i: int in 20:
			var a: float = TAU * i / 20.0
			var fold: float = 1.0 + 0.093 * sin(a * 6.0) * maxf(0.0, -tier.x)
			row.append(Vector3(-0.28 + tier.y * cos(a), tier.x, 0.098 + sin(a) * tier.z * fold))
		rows.append(row)
	k.skin(rows, [PLUM, PLUM, PEG, CLAY, CLAY, PEACH, CLAY, WALNUT, WOOD])
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.149, 0.476, 0.14), CLAY, Vector3(-0.28 + side * 0.189, -0.344, 0.098), Vector3(0, 0, side * 12), 10)
		k.ball(Vector3(0.138, 0.103, 0.126), PLUM, Vector3(-0.28 + side * 0.229, -0.523, 0.099), Vector3(0, 0, side * 12), 8)
		k.ball(Vector3(0.175, 0.093, 0.061), LINEN, Vector3(-0.28 + side * 0.065, -0.107, 0.142), Vector3(0, 0, side * 33), 10)
	k.rod(Vector3(-0.28, -0.168, 0.166), Vector3(-0.28, -0.727, 0.171), 0.015, PLUM)
