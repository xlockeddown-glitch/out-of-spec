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
const FRONT := Vector3(90, 0, 0)
const WEST := Vector3(0, 90, 0)


static func build(things: ElevatorFloorProps) -> void:
	RoundKit.node(things, "TopArt", "elevator_top_art", _draw)


static func _draw(k: RoundKit) -> void:
	_covers(k)
	_dressing(k)


static func _covers(k: RoundKit) -> void:
	# The inside faces are at x = -7 and z = -4. The first click boxes start
	# 0.20 m in. The horn and tea shelf sit between stations.
	k.frame = RoundKit.pose(Vector3(-7, 0, 1), WEST)
	_stair_door(k)
	_door_frame(k)
	k.frame = RoundKit.pose(Vector3(2.3, 1.8, -4))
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


## Everything after the old fittings needs its own clearance from the operator.
static func _dressing(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0, 0, -4))
	_joinery(k)
	k.frame = RoundKit.pose(Vector3(-7, 0, 0), WEST)
	_cornice(k, -3.96, -0.12)
	_post(k, -3.899)
	k.frame = RoundKit.pose(Vector3(-3.5, 2.04, -4)).scaled_local(Vector3.ONE * 0.74)
	_tea_shelf(k)
	k.frame = RoundKit.pose(Vector3(-2.615, 2.235, -4)).scaled_local(Vector3.ONE * 0.8)
	_gloves(k)
	k.frame = RoundKit.pose(Vector3(3.13, 2.23, -4)).scaled_local(Vector3.ONE * 0.7)
	_pencil(k)
	k.frame = RoundKit.pose(Vector3(-7, 2.12, 2.968), WEST).scaled_local(Vector3.ONE * 0.57)
	_postcard(k)
	# The rail is 0.275 m out from the window, the arch nearly 0.21 m.
	k.frame = RoundKit.pose(Vector3(-6.71, 2.017, -0.16), WEST).scaled_local(Vector3.ONE * 0.55)
	_window_flower(k)
	k.frame = RoundKit.pose(Vector3(4, 0, -1.2))
	_quilt(k)


## A board facing into the room, rounded in elevation as well as in depth.
static func _board(k: RoundKit, at: Vector3, width: float, height: float,
		depth: float, bend: float, color: Color) -> void:
	k.box(Vector3(width, depth, height), color, at, FRONT, bend, minf(depth * 0.34, bend * 0.7))


static func _stud(k: RoundKit, at: Vector3, radius: float, color: Color) -> void:
	k.ball(Vector3(2.0, 2.0, 1.15) * radius, color, at, Vector3.ZERO, 6 if radius < 0.04 else 8)


## Opposite tips of a six-sided pad reach the wall and the back of the trim.
static func _pad(k: RoundKit, x: float, y: float) -> void:
	k.ball(Vector3(0.086, 0.092, 0.044), WALNUT, Vector3(x, y, 0.022), Vector3.ZERO, 6)


## The dark slab stays as the reveal. A round dawn over three courses of canyon
## rock echoes the real view on the other side of this jamb.
static func _stair_door(k: RoundKit) -> void:
	_board(k, Vector3(0, 1.164, 0.065), 1.16, 1.82, 0.05, 0.11, PLUM)
	for i: int in 5:
		var x: float = (i - 2) * 0.214
		_board(k, Vector3(x, 1.185, 0.095), 0.205, 1.68, 0.042, 0.078,
			MULBERRY if i % 2 == 0 else Color("#89516a"))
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
		_board(k, Vector3(x, 1.18, 0.135), 0.108, 2.12, 0.085, 0.05, WOOD)
		_board(k, Vector3(x, 0.235, 0.128), 0.11, 0.33, 0.116, 0.052, WALNUT)
		k.rod(Vector3(x, 0.382, 0.171), Vector3(x, 2.19, 0.171), 0.016, WORN, 8)
		for y: float in [0.41, 2.1]:
			_board(k, Vector3(x, y, 0.152), 0.11, 0.08, 0.075, 0.035, PEG)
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


## A short loop holds the grease pencil beside the top corner of the plate.
static func _pencil(k: RoundKit) -> void:
	k.can(0.049, 0.038, 0.113, WOOD, Vector3.ZERO, FRONT, 10)
	_stud(k, Vector3(0, 0, 0.113), 0.042, PEG)
	k.tube(RoundKit.curve([
		Vector3(0, 0.005, 0.095), Vector3(0.045, 0.008, 0.097),
		Vector3(0.063, -0.02, 0.101), Vector3(0.058, -0.074, 0.107),
	], 4), 0.009, PLUM)
	k.lathe([
		Vector2(0, 0), Vector2(0.013, 0.041), Vector2(0.027, 0.098), Vector2(0.027, 0.314),
		Vector2(0.032, 0.318), Vector2(0.032, 0.358), Vector2(0.023, 0.368), Vector2(0, 0.37),
	], [INK, PEG, DAWN, WALNUT, PEG, WORN, WOOD], Vector3(0.021, -0.43, 0.106), Vector3(0, 0, -6), 10)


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
	], [WALNUT, WOOD, WORN, PEG, LINEN, PEG, WALNUT, INK],
		Vector3(0, 1.2, 0.14), Vector3(60, 0, 0), 20)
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
		var z: float = 0.059 + side * 0.004
		k.tube(RoundKit.curve([
			Vector3(0, 0.299, z), Vector3(side * 0.165, 0.205, z),
			Vector3(side * 0.171, -0.073, z), Vector3(side * 0.128, -0.243, z),
			Vector3(0, -0.318, z),
		], 4), 0.052, WOOD, 8)
		k.ball(Vector3(0.222, 0.088, 0.069), SAGE,
			Vector3(side * 0.078, -0.293, 0.088), Vector3(0, 0, side * 32), 10)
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
		Vector3(-0.098, 0.175, 0.072), Vector3(-0.032, 0.106, 0.063),
		Vector3(0.022, 0.041, 0.034), Vector3(0.026, 0, 0),
	]:
		var row := PackedVector3Array()
		for i: int in 20:
			var a: float = TAU * i / 20.0
			var fold: float = 1.0 + 0.093 * sin(a * 6.0) * maxf(0.0, -tier.x)
			row.append(Vector3(-0.28 + tier.y * cos(a), tier.x, 0.098 + sin(a) * tier.z * fold))
		rows.append(row)
	k.skin(rows, [PLUM, PLUM, PEG, CLAY, CLAY, PEACH, CLAY, WALNUT, WOOD])
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.149, 0.476, 0.14), CLAY,
			Vector3(-0.28 + side * 0.189, -0.344, 0.098), Vector3(0, 0, side * 12), 10)
		k.ball(Vector3(0.138, 0.103, 0.126), PLUM,
			Vector3(-0.28 + side * 0.229, -0.523, 0.099), Vector3(0, 0, side * 12), 8)
		k.ball(Vector3(0.175, 0.093, 0.061), LINEN,
			Vector3(-0.28 + side * 0.065, -0.107, 0.142), Vector3(0, 0, side * 33), 10)
	k.rod(Vector3(-0.28, -0.168, 0.166), Vector3(-0.28, -0.727, 0.171), 0.015, PLUM)


## Shallow wainscot clear of the sill, kettle and landing. The deeper
## panels sit above the operator, between the hanging things.
static func _joinery(k: RoundKit) -> void:
	_wainscot(k, -6.54, -4.016, 4)
	_wainscot(k, -2.99, -1.23, 3)
	_wainscot(k, 1.23, 6.966, 9)
	# One picture rail each side of the landing. It passes behind the tube, the
	# lamp and the pencil's string, and clears the top of the written plate.
	for span: Vector2 in [Vector2(-6.54, -1.23), Vector2(1.23, 6.966)]:
		_picture_rail(k, span.x, span.y)
	_cornice(k, -6.876, -1.22)
	_cornice(k, 1.226, 3.932)
	_cornice(k, 4.068, 6.978)
	for x: float in [-6.443, -4.108, -2.904, -1.322, 1.308, 3.5, 4.574, 6.847]:
		_post(k, x)


## Straight boards with a narrow reveal. The cap projects furthest at 28 mm.
static func _wainscot(k: RoundKit, left: float, right: float, count: int) -> void:
	var width: float = (right - left) / count
	for i: int in count:
		var x: float = left + (i + 0.5) * width
		var depth: float = 0.018 + (i % 3) * 0.002
		k.square_box(Vector3(width - 0.016, 0.4, depth), WOOD if i % 2 == 0 else CLAY,
			Vector3(x, 0.35, depth * 0.5))
	var mid: float = (right + left) * 0.5
	k.square_box(Vector3(right - left, 0.12, 0.026), WALNUT, Vector3(mid, 0.1, 0.013))
	k.square_box(Vector3(right - left, 0.076, 0.028), WORN, Vector3(mid, 0.58, 0.014))


## A single run of moulding: dark back, rounded face and a pale bead on top.
static func _picture_rail(k: RoundKit, left: float, right: float) -> void:
	var mid: float = (right + left) * 0.5
	k.box(Vector3(right - left, 0.1, 0.046), WALNUT, Vector3(mid, 2.232, 0.023), Vector3.ZERO, 0.02)
	k.box(Vector3(right - left - 0.03, 0.062, 0.07), WOOD, Vector3(mid, 2.236, 0.036), Vector3.ZERO, 0.03)
	k.rod(Vector3(left + 0.03, 2.27, 0.046), Vector3(right - 0.03, 2.27, 0.046), 0.018, WORN, 8)


## Short posts under the cornice. The operator's hood and pack can reach
## right through the wall when the capsule is against it.
static func _post(k: RoundKit, x: float) -> void:
	var foot: float = 2.22
	_board(k, Vector3(x, (2.52 + foot) * 0.5, 0.047), 0.136, 2.52 - foot, 0.084, 0.065, WOOD)
	k.rod(Vector3(x, foot + 0.059, 0.086), Vector3(x, 2.414, 0.086), 0.017, WORN)
	_pad(k, x, foot + 0.116)
	_stud(k, Vector3(x, 2.354, 0.108), 0.053, PEG)


## Leave the cutaway open. The ceiling ends in a rolled rim with a cloth
## scallop between each pair of fasteners.
static func _cornice(k: RoundKit, left: float, right: float) -> void:
	var mid: float = (right + left) * 0.5
	k.box(Vector3(right - left, 0.183, 0.179), WOOD, Vector3(mid, 2.503, 0.094), Vector3.ZERO, 0.071)
	k.rod(Vector3(left + 0.075, 2.541, 0.155), Vector3(right - 0.075, 2.541, 0.155), 0.034, WORN, 10)
	var count: int = roundi((right - left) / 0.949)
	var width: float = (right - left - 0.13) / count
	for i: int in count + 1:
		var x: float = left + 0.065 + i * width
		if i == 0 or i == count:
			_pad(k, x, 2.49)
		_stud(k, Vector3(x, 2.46, 0.17), 0.036, LINEN)
		if i == count:
			continue
		var rows: Array[PackedVector3Array] = []
		for j: int in 8:
			var u: float = j / 7.0
			var drop: float = sin(PI * u)
			var at := Vector3(x + u * width, 2.428, 0.115 + 0.013 * cos(6.0 * PI * u))
			var bottom: float = 0.031 + 0.115 * drop
			var row := PackedVector3Array()
			for side: Vector2 in [
				Vector2(0.026, 0.018), Vector2(-bottom + 0.03, 0.026), Vector2(-bottom + 0.021, 0.035),
				Vector2(-bottom + 0.008, 0.035), Vector2(-bottom, 0.018),
				Vector2(-bottom, -0.018), Vector2(0.026, -0.018),
			]:
				row.append(at + Vector3(0, side.x, side.y) if j > 0 and j < 7 else at)
			rows.append(row)
		var cloth: Color = SAGE if i % 2 == 0 else MOSS
		k.skin(rows, [cloth, SHADE, LINEN, LINEN, SHADE, MOSS, MOSS],
			true, RoundKit.MATTE, false, false, true)


## Suspended over the stove, above even the longest curl of steam. A jar of
## leaves, and two sugars on a little dish, one for each of them.
static func _tea_shelf(k: RoundKit) -> void:
	k.box(Vector3(0.908, 0.079, 0.268), WORN, Vector3(0, -0.0395, 0.139), Vector3.ZERO, 0.087)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.324
		_pad(k, x, -0.188)
		k.tube([Vector3(x, -0.208, 0.029), Vector3(x, -0.137, 0.086), Vector3(x, -0.053, 0.213)],
			0.024, WALNUT, 8)
	k.lathe([
		Vector2(0, -0.006), Vector2(0.088, 0.004), Vector2(0.112, 0.046), Vector2(0.119, 0.207),
		Vector2(0.105, 0.247), Vector2(0.072, 0.266), Vector2(0.075, 0.294), Vector2(0, 0.296),
	], [MOSS, SAGE, SAGE, LINEN, SAGE, MOSS, WALNUT], Vector3(-0.191, 0, 0.135), Vector3.ZERO, 14)
	k.can(0.064, 0.073, 0.056, WORN, Vector3(-0.191, 0.289, 0.135), Vector3.ZERO, 10)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.096, 0.047, 0.037), LINEN,
			Vector3(-0.19 + side * 0.033, 0.127, 0.242), Vector3(0, 0, side * 42), 8)
	k.lathe([
		Vector2(0, -0.005), Vector2(0.067, 0.003), Vector2(0.113, 0.034), Vector2(0.12, 0.055),
		Vector2(0.111, 0.066), Vector2(0.081, 0.036), Vector2(0, 0.03),
	], [PLUM, MULBERRY, PLUM, LINEN, SHADE, LINEN], Vector3(0.182, 0, 0.139), Vector3.ZERO, 12)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.071, 0.072, 0.069), LINEN,
			Vector3(0.183 + side * 0.047, 0.065, 0.14 + side * 0.009),
			Vector3(5, side * 12, side * 7), 0.015, 0.011)


## Her gloves come off at the sixth notch.
static func _gloves(k: RoundKit) -> void:
	_pad(k, 0, 0)
	k.can(0.041, 0.029, 0.119, WOOD, Vector3(0, 0, 0.015), FRONT, 8)
	_stud(k, Vector3(0, 0, 0.139), 0.047, PEG)
	for side: float in [-1.0, 1.0]:
		var x: float = 0.089 * side
		var y: float = -0.09 - 0.028 * side
		k.tube([Vector3(0, 0.018, 0.089), Vector3(x * 0.8, -0.044, 0.095), Vector3(x, y, 0.098)],
			0.011, WALNUT)
		k.ball(Vector3(0.163, 0.298, 0.108), PLUM,
			Vector3(x, y - 0.113, 0.098), Vector3(0, 0, 5 * side), 10)
		k.ball(Vector3(0.076, 0.142, 0.091), MULBERRY,
			Vector3(1.79 * x, y - 0.089, 0.119), Vector3(0, 0, 31 * side), 8)
		k.ball(Vector3(0.177, 0.106, 0.137), LINEN, Vector3(x, y, 0.099), Vector3.ZERO, 8)
		_stud(k, Vector3(x, y, 0.157), 0.022, WORN)


## The view Merritt sent downstairs, pressed in layers over the books.
static func _postcard(k: RoundKit) -> void:
	_pad(k, 0, 0.45)
	_stud(k, Vector3(0, 0.45, 0.044), 0.049, WORN)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(0, 0.45, 0.041), Vector3(side * 0.382, 0.308, 0.049), 0.014, WALNUT, 6)
	_board(k, Vector3(0, 0, 0.046), 1.097, 0.687, 0.066, 0.087, WOOD)
	_board(k, Vector3(0, 0, 0.08), 1.018, 0.608, 0.044, 0.055, LINEN)
	_board(k, Vector3(0, 0, 0.106), 0.901, 0.505, 0.024, 0.04, DAWN)
	k.can(0.111, 0.11, 0.023, LINEN, Vector3(0.121, 0.068, 0.109), FRONT, 14)
	for i: int in 3:
		var x: float = (i - 1) * 0.191
		k.ball(Vector3(0.483, 0.228, 0.062), [PEACH, CLAY, PLUM][i],
			Vector3(x, -0.072 - 0.038 * i, 0.127 + i * 0.014),
			Vector3(0, 0, 13 - i * 14), 10)
	for i: int in 2:
		_stud(k, Vector3(-0.212 + i * 0.087, -0.055, 0.154), 0.034 - i * 0.009, LINEN)


## The pot clips onto the brass curtain rail, clear of a passing pack.
static func _window_flower(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(0, 0.026, side * 0.045), Vector3(0, -0.029, side * 0.045), 0.012, WORN)
	k.lathe([
		Vector2(0, 0), Vector2(0.072, 0.007), Vector2(0.086, 0.032), Vector2(0.101, 0.127),
		Vector2(0.111, 0.136), Vector2(0.109, 0.163),
		Vector2(0.095, 0.172), Vector2(0.087, 0.145), Vector2(0, 0.151),
	], [WALNUT, PLUM, MULBERRY, PLUM, PEACH, LINEN, CLAY, WALNUT], Vector3.ZERO, Vector3.ZERO, 12)
	k.tube([Vector3(0, 0.142, 0), Vector3(0.018, 0.237, 0), Vector3(0.076, 0.322, 0.007)],
		0.017, MOSS, 7, 0.66)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.212, 0.09, 0.124), SAGE,
			Vector3(0.068 * side, 0.223, 0.013), Vector3(0, 0, 37 * side), 10)
		k.ball(Vector3(0.134, 0.064, 0.081), MOSS,
			Vector3(0.047 * side, 0.189, 0.058), Vector3(0, 0, 15 * side), 8)
	for i: int in 5:
		var a: float = TAU * i / 5.0
		k.ball(Vector3(0.123, 0.085, 0.066), LINEN,
			Vector3(0.077 + 0.057 * cos(a), 0.326 + 0.057 * sin(a), 0.016),
			Vector3(0, 0, i * 72), 8)
	_stud(k, Vector3(0.077, 0.326, 0.054), 0.049, PEACH)


## A padded patchwork quilt, one band for each floor below. Each band sits on its
## 0.126 m stripe in prop541b_top.bed, puffs up in every square, pinches at the
## seams and hangs over both sides of the bed.
static func _quilt(k: RoundKit) -> void:
	var bands: Array[Color] = [SAGE, PEG, CLAY, DAWN, MULBERRY]
	var half: Array[Vector3] = RoundKit.curve([
		Vector3(0, 0.596, 0), Vector3(0.3, 0.594, 0), Vector3(0.6, 0.586, 0), Vector3(0.75, 0.572, 0),
		Vector3(0.818, 0.53, 0), Vector3(0.842, 0.45, 0), Vector3(0.842, 0.32, 0), Vector3(0.838, 0.18, 0),
	], 6)
	var square: float = 0.215
	for i: int in 5:
		var z: float = -0.017 + i * 0.125
		var rows: Array[PackedVector3Array] = []
		var tints: Array[Color] = []
		for step: int in 45:
			var along: float = (step - 22) * 0.25
			var at: Vector3 = _along(half, absf(along) * square)
			var next: Vector3 = _along(half, absf(along) * square + 0.02)
			var out: Vector3 = Vector3(at.y - next.y, next.x - at.x, 0).normalized()
			var side: float = -1.0 if along < 0.0 else 1.0
			at.x *= side
			out.x *= side
			# The hanging squares are thinner, so they stay over the bed's own frame.
			var puff: float = lerpf(0.04, 0.021, smoothstep(0.7, 0.83, absf(at.x)))
			var pinch: float = 0.45 + 0.55 * sqrt(absf(cos(PI * along)))
			var wide: float = 0.062 if step % 44 != 0 else 0.0
			var row := PackedVector3Array()
			for j: int in 6:
				var a: float = TAU * j / 6.0
				row.append(at + out * (puff * pinch * sin(a) / sin(TAU / 6.0) if wide > 0.0 else 0.0) + Vector3(0, 0, z + wide * cos(a)))
			rows.append(row)
			var patch: int = roundi(along - 0.01 + 0.125) + i
			tints.append(bands[i] if patch % 2 == 0 else bands[i].lerp(LINEN, 0.38))
		k.skin(rows, tints, true, RoundKit.MATTE, false, false, false)
		if i == 0:
			continue
		# A knot of thread where four squares meet.
		for knot: int in 6:
			var at: Vector3 = _along(half, absf(knot - 2.5) * square)
			k.ball(Vector3(0.036, 0.022, 0.036), LINEN,
				Vector3(at.x * signf(knot - 2.5), at.y + 0.012, z - 0.0625), Vector3.ZERO, 5)


## The point `far` metres along a line.
static func _along(line: Array[Vector3], far: float) -> Vector3:
	for i: int in line.size() - 1:
		var piece: float = line[i].distance_to(line[i + 1])
		if far <= piece:
			return line[i].lerp(line[i + 1], far / piece)
		far -= piece
	return line[-1] + (line[-1] - line[-2]).normalized() * far
