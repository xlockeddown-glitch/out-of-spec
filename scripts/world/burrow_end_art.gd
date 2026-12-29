class_name BurrowEndArt
extends RefCounted
## Taddy's old glasshouse. One cached mesh per still piece, with separate parts for
## the two paints the room lights up. All distances are in the piece's own meters.

const OAK := Color("#b87449")
const EDGE := Color("#e4ac76")
const WALNUT := Color("#74432f")
const BARK := Color("#52302c")
## The room's own floor colour (BurrowEnd.look).
const FLOOR := Color("#7a5a45")
const LINEN := Color("#ffedcb")
const FLAX := Color("#dbbc91")
const CLAY := Color("#ce754e")
const ROSE := Color("#d59283")
const SAGE := Color("#91ad7a")
const MOSS := Color("#576e4b")
const PLUM := Color("#794d62")
const MAUVE := Color("#ac7986")
const INK := Color("#37232f")
const IRON := Color("#46404c")
const PEWTER := Color("#786b72")
const COPPER := Color("#ce9061")
const FRONT := Vector3(90, 0, 0)  # Turn a lathe's +Y toward the camera side of a wall.
const FIREBOX := Vector3(0, 0, 0.055)
const WINDOW_ANGLES: Array[int] = [45, 135, 225, 315]


static func mesh(id: String, part: String = "body") -> ArrayMesh:
	var key: String = "burrow_end_" + id + "_" + part
	match id:
		"chair1", "chair2":
			return RoundKit.made(key, _chair.bind(id))
		"cards":
			return RoundKit.made(key, _cards)
		"stove":
			return RoundKit.made(key, _fire if part == "fire" else _stove)
		"bench":
			return RoundKit.made(key, _bench)
		"bay", "porch":
			var made: ArrayMesh = RoundKit.made(key, _bay if id == "bay" else _porch)
			# Only matte wood and glass, in RoundKit order. Use the house's clear
			# pane paint so people can still be seen through the airlock.
			if made.surface_get_material(1) != BurrowEndDoor.pane_paint():
				made.surface_set_material(1, BurrowEndDoor.pane_paint())
			return made
		"red_lamp":
			return RoundKit.made(key, _bulb if part == "bulb" else _lamp)
		"shell":
			return RoundKit.made(key, _shell)
	return null  # The outdoor house and its fittings still use their files.


## A cushion sewn from two bulging halves. The narrower middle row is the welt.
## Ring points follow a rounded rectangle so the corners have stuffing too.
static func _cushion(k: RoundKit, at: Vector3, size: Vector3, cloth: Color, cord: Color, turn: Vector3 = Vector3.ZERO) -> void:
	var rows: Array[PackedVector3Array] = []
	var pose: Transform3D = RoundKit.pose(at, turn)
	for step: Vector2 in [Vector2(0, -1), Vector2(0.77, -0.95), Vector2(0.99, -0.48),
			Vector2(1, -0.13), Vector2(1, 0.13), Vector2(0.98, 0.52), Vector2(0.78, 0.94), Vector2(0, 1)]:
		var row := PackedVector3Array()
		for j: int in 16:
			var a: float = TAU * (j + 0.5) / 16.0
			var x: float = signf(cos(a)) * sqrt(absf(cos(a)))
			var z: float = signf(sin(a)) * sqrt(absf(sin(a)))
			row.append(pose * (Vector3(x * step.x, step.y, z * step.x) * size * 0.5))
		rows.append(row)
	var low: Color = cloth.darkened(0.22)
	k.skin(rows, [low, low, cloth, cord, cloth, cloth.lightened(0.08), cloth.lightened(0.12)])


static func _foot(k: RoundKit, x: float, z: float, h: float) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.044, 0), Vector2(0.058, 0.033), Vector2(0.039, h * 0.6),
			Vector2(0.061, h * 0.82), Vector2(0.055, h), Vector2(0, h)],
			[BARK, WALNUT, OAK, WALNUT, EDGE, OAK], Vector3(x, 0, z), Vector3.ZERO, 7)


static func footstool(parent: Node3D, id: String) -> void:
	var top: float = BurrowEndVisit.STOOLS[id]
	var cloth: Color = CLAY if id == "chair1" else SAGE
	RoundKit.node(parent, "Body", "burrow_end_stool_" + id, func(k: RoundKit) -> void:
		for x: float in [-0.153, 0.153]:
			for z: float in [-0.079, 0.079]:
				_foot(k, x, z, 0.134)
		_cushion(k, Vector3(0, 0.15, 0), Vector3(0.54, 0.13, 0.31), cloth.darkened(0.25), FLAX)
		_cushion(k, Vector3(0, (top + 0.19) * 0.5, 0.025), Vector3(0.58, top - 0.19, 0.31), cloth, LINEN)
		# Where two boots keep polishing the wool.
		if id == "chair1":
			for x: float in [-0.11, 0.11]:
				k.ball(Vector3(0.14, 0.031, 0.18), EDGE, Vector3(x, top - 0.011, 0), Vector3.ZERO, 8),
		Vector3(0, 0, BurrowEndVisit.STOOL_Z))


static func _chair(k: RoundKit, id: String) -> void:
	var old: bool = id == "chair1"
	var cloth: Color = CLAY if old else SAGE
	var dark: Color = cloth.darkened(0.28)
	var seat: float = BurrowEndVisit.SEATS[id]
	# Keep the turn already accounted for by the room and the visit poses.
	k.frame = Transform3D(Basis(Vector3.UP, 0.95), Vector3.ZERO)
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.26, 0.26]:
			_foot(k, x, z, 0.17)
	_cushion(k, Vector3(0, 0.224, 0), Vector3(0.81, 0.19, 0.73), dark, WALNUT)
	_cushion(k, Vector3(0, (seat + 0.272) * 0.5, 0.077), Vector3(0.59, seat - 0.272, 0.61), cloth, LINEN)
	_cushion(k, Vector3(0, 0.603, -0.27), Vector3(0.76, 0.22, 0.775), dark, FLAX, Vector3(81, 0, 0))
	_cushion(k, Vector3(0, 0.68, -0.178), Vector3(0.59, 0.18, 0.53), cloth, LINEN, Vector3(81, 0, 0))
	for s: float in [-1.0, 1.0]:
		var high: float = 0.557 if old and s < 0 else 0.592
		_cushion(k, Vector3(s * 0.35, 0.402, 0.021), Vector3(0.148, 0.315, 0.64), dark, cloth)
		_cushion(k, Vector3(s * 0.35, high, 0.04), Vector3(0.187, 0.154, 0.645), cloth, LINEN)
		k.ball(Vector3(0.086, 0.086, 0.04), FLAX, Vector3(s * 0.35, high, 0.35), Vector3.ZERO, 8)
		k.ball(Vector3(0.056, 0.056, 0.03), dark, Vector3(s * 0.117, 0.693, -0.09), Vector3.ZERO, 7)
	if old:
		# The side a hand rests on has been darned. Taddy's striped shawl folds
		# over the other shoulder and hangs down the back, toward the wide camera.
		k.box(Vector3(0.116, 0.026, 0.19), PLUM, Vector3(-0.35, 0.629, 0.12), Vector3.ZERO, 0.032)
		for i: int in 4:
			var z: float = 0.05 + i * 0.045
			k.rod(Vector3(-0.411, 0.635, z), Vector3(-0.38, 0.646, z + 0.013), 0.007, LINEN, 5)
		_shawl(k)
	else:
		# Dr. Lin's book stays shut in the pocket. The marker is still on page one.
		k.box(Vector3(0.247, 0.064, 0.29), PLUM, Vector3(-0.077, 0.62, -0.391), Vector3(-99, 0, -8), 0.026)
		k.box(Vector3(0.213, 0.042, 0.278), FLAX, Vector3(-0.07, 0.64, -0.394), Vector3(-99, 0, -8), 0.012)
		k.rod(Vector3(-0.029, 0.775, -0.412), Vector3(-0.018, 0.821, -0.422), 0.014, ROSE, 6)
		_cushion(k, Vector3(-0.07, 0.516, -0.38), Vector3(0.381, 0.143, 0.265), MOSS, LINEN, Vector3(-98, 0, 0))


static func _shawl(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(0.70, -0.079), Vector2(0.86, -0.121), Vector2(0.962, -0.216),
			Vector2(1.009, -0.326), Vector2(0.97, -0.419), Vector2(0.855, -0.444),
			Vector2(0.697, -0.427), Vector2(0.635, -0.425), Vector2(0.594, -0.426)]:
		var row := PackedVector3Array()
		for i: int in 11:
			var fold: float = cos(i * 1.8)
			row.append(Vector3(-0.08 + i * 0.029, p.x + 0.01 * fold, p.y + 0.012 * fold))
		rows.append(row)
	k.cloth(rows, func(i: int, j: int) -> Color:
		if i == 1 or i == 6 or j == 1 or j == 8:
			return LINEN
		return PLUM if j % 3 == 0 else MAUVE)
	for i: int in 6:
		var start: Vector3 = rows[-1][i * 2]
		k.rod(start, start + Vector3(0.01, -0.069, -0.012), 0.011, FLAX, 5)


# --- The keeper's wall ------------------------------------------------------------

## A board with clipped corners, a bevel and a paler worn lip. Cheap enough to use
## in the long runs of woodwork as well as around all nine little pictures.
static func _board(k: RoundKit, at: Vector3, size: Vector3, tint: Color, radius: float, turn: Vector3 = Vector3.ZERO) -> void:
	var half: Vector3 = size * 0.5
	var edge: float = minf(half.y * 0.68, radius * 0.55)
	var pose: Transform3D = RoundKit.pose(at, turn)
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(-1, -half.y), Vector2(0, -half.y), Vector2(0, half.y - edge),
			Vector2(edge, half.y), Vector2(-1, half.y)]:
		var row := PackedVector3Array()
		for s: Vector2 in [Vector2.ONE, Vector2(-1, 1), -Vector2.ONE, Vector2(1, -1)]:
			var a := Vector3(s.x * (half.x - p.x), p.y, s.y * (half.z - radius))
			var b := Vector3(s.x * (half.x - radius), p.y, s.y * (half.z - p.x))
			if p.x < 0.0:
				a = Vector3.UP * p.y
				b = a
			row.append(pose * (a if s.x == s.y else b))
			row.append(pose * (b if s.x == s.y else a))
		rows.append(row)
	k.skin(rows, [tint.darkened(0.24), tint.darkened(0.12), tint.lightened(0.16), tint], true, RoundKit.MATTE, false, false, false, true)


static func _cards(k: RoundKit) -> void:
	var yarn: Array[Color] = [PLUM, MOSS, CLAY, WALNUT, MAUVE, IRON, OAK, PLUM]
	var i: int = 0
	for column: int in [-2, -1, 1, 2]:
		for y: float in [-0.4, 0.4]:
			k.frame = RoundKit.pose(Vector3(column * 1.05, y, 0), Vector3(0, 0, 1.8 if i % 3 == 0 else -1.2))
			_board(k, Vector3(0, 0, -0.018), Vector3(0.76, 0.084, 0.54), OAK if i % 2 == 0 else EDGE, 0.071, FRONT)
			_board(k, Vector3(0, 0, 0.024), Vector3(0.625, 0.03, 0.405), LINEN, 0.045, FRONT)
			_spider(k, yarn[i], 1.0)
			i += 1
	# A heavier double frame for the player's card, hung by its own loop.
	k.frame = Transform3D.IDENTITY
	k.tube([Vector3(-0.27, 0.427, -0.024), Vector3(0, 0.616, -0.027), Vector3(0.27, 0.427, -0.024)], 0.018, FLAX)
	k.rod(Vector3(0, 0.608, -0.06), Vector3(0, 0.608, 0.01), 0.041, COPPER)
	k.box(Vector3(1.145, 0.086, 0.91), WALNUT, Vector3(0, 0, -0.017), FRONT, 0.115, 0.027)
	_board(k, Vector3(0, 0, 0.02), Vector3(1.025, 0.034, 0.791), EDGE, 0.09, FRONT)
	_board(k, Vector3(0, 0, 0.036), Vector3(0.915, 0.02, 0.69), LINEN, 0.076, FRONT)
	_spider(k, PLUM, 1.52)
	for s: float in [-1.0, 1.0]:
		for y: float in [-0.21, 0.21]:
			k.ball(Vector3(0.113, 0.053, 0.026), SAGE, Vector3(s * 0.328, y, 0.05), Vector3(0, 0, s * y * 154), 6)


## Taddy draws the eight legs in cord. A high forehead, two bright eyes and
## a plump, differently colored abdomen stand proud of the paper.
static func _spider(k: RoundKit, yarn: Color, scale_xy: float) -> void:
	var s: float = scale_xy
	for side: float in [-s, s]:
		for i: int in 4:
			var y: float = (i - 1.5) * 0.066 * s
			var end: float = 0.254 - 0.038 * absf(i - 1.5)
			k.tube([Vector3(0.06 * side, y * 0.62, 0.05), Vector3(0.164 * side, y * 1.24, 0.052),
					Vector3(end * side, y * 1.38 - 0.019, 0.039)], 0.014, yarn.darkened(0.21), 5, 0.74)
	k.ball(Vector3(0.212 * s, 0.188 * s, 0.055), yarn, Vector3(0, 0.069 * s, 0.051), Vector3.ZERO, 8)
	k.ball(Vector3(0.257 * s, 0.198 * s, 0.062), yarn.lightened(0.25), Vector3(0, -0.055 * s, 0.054), Vector3.ZERO, 8)
	for side: float in [-s, s]:
		var eye := Vector3(0.054 * side, -0.062 * s, 0.081)
		k.ball(Vector3(0.065 * s, 0.079 * s, 0.027), INK, eye, Vector3.ZERO, 7)
		k.ball(Vector3(0.021 * s, 0.024 * s, 0.011), LINEN, eye + Vector3(0.008, 0.015, 0.012), Vector3.ZERO, 5)


# --- The low fire and the tea Taddy makes -----------------------------------------

static func _fire(k: RoundKit) -> void:
	for angle: int in WINDOW_ANGLES:
		k.frame = RoundKit.pose(FIREBOX, Vector3(0, angle, 0))
		k.can(0.166, 0.161, 0.024, LINEN, Vector3(0, 0.556, 0.425), FRONT, 8, 0.0)


static func _stove(k: RoundKit) -> void:
	_board(k, Vector3(0, 0.05, 0), Vector3(1.11, 0.1, 1.03), FLAX, 0.15)
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.23, 0.23]:
			k.tube([Vector3(x, 0.252, z), Vector3(x * 1.24, 0.162, z * 1.24), Vector3(x * 1.29, 0.115, z * 1.29)], 0.062, IRON, 7)
			k.ball(Vector3(0.18, 0.083, 0.164), PEWTER, Vector3(x * 1.29, 0.135, z * 1.29), Vector3.ZERO, 7)
	k.lathe([Vector2(0, 0.183), Vector2(0.32, 0.183), Vector2(0.406, 0.215), Vector2(0.427, 0.27),
			Vector2(0.406, 0.295), Vector2(0.379, 0.31), Vector2(0.427, 0.497), Vector2(0.411, 0.673),
			Vector2(0.355, 0.716), Vector2(0.44, 0.747), Vector2(0.445, 0.805), Vector2(0.403, 0.831), Vector2(0, 0.831)],
			[INK, IRON, PEWTER, COPPER, IRON, IRON, IRON, PEWTER, INK, IRON, COPPER, IRON], FIREBOX, Vector3.ZERO, 20)
	# Four barred windows. Only the one facing the camera opens.
	for angle: int in WINDOW_ANGLES:
		k.frame = RoundKit.pose(FIREBOX, Vector3(0, angle, 0))
		k.can(0.234, 0.218, 0.093, IRON, Vector3(0, 0.556, 0.336), FRONT, 8, 0.0)
		k.ring(0.175, 0.028, COPPER, Vector3(0, 0.556, 0.438), FRONT, 8)
		for x: float in [-0.06, 0.06]:
			k.rod(Vector3(x, 0.401, 0.46), Vector3(x, 0.715, 0.46), 0.017, IRON, 6)
	k.frame = RoundKit.pose(FIREBOX, Vector3(0, WINDOW_ANGLES[0], 0))
	k.tube([Vector3(0.175, 0.535, 0.43), Vector3(0.234, 0.541, 0.47), Vector3(0.256, 0.54, 0.439)], 0.02, PEWTER)
	k.ball(Vector3(0.097, 0.094, 0.084), WALNUT, Vector3(0.258, 0.54, 0.439), Vector3.ZERO, 8)
	# The flue sits beside the kettle. Slide the damper toward the room's open side.
	k.frame = RoundKit.pose(Vector3(0.206, 0, 0.09))
	k.lathe([Vector2(0, 0.82), Vector2(0.188, 0.82), Vector2(0.175, 0.908), Vector2(0.12, 0.98),
			Vector2(0.112, 1.62), Vector2(0.142, 1.65), Vector2(0.14, 1.715), Vector2(0.112, 1.73),
			Vector2(0.112, 2.59), Vector2(0.16, 2.62), Vector2(0.166, 2.681), Vector2(0.076, 2.75), Vector2(0, 2.75)],
			[INK, PEWTER, COPPER, IRON, INK, COPPER, PEWTER, IRON, PEWTER, IRON, PEWTER, INK],
			Vector3.ZERO, Vector3.ZERO, 12)
	k.rod(Vector3(0, 1.42, 0.083), Vector3(0, 1.42, 0.242), 0.019, COPPER)
	k.ball(Vector3(0.073, 0.069, 0.069), OAK, Vector3(0, 1.42, 0.246), Vector3.ZERO, 7)
	# Swollen enamel kettle, rolled lid and an upturned spout.
	k.frame = RoundKit.pose(Vector3(-0.144, 0.827, 0.189), Vector3(0, 23, 0))
	k.lathe([Vector2.ZERO, Vector2(0.121, 0), Vector2(0.165, 0.055), Vector2(0.181, 0.123),
			Vector2(0.152, 0.19), Vector2(0.112, 0.222), Vector2(0.126, 0.235), Vector2(0.087, 0.26), Vector2(0, 0.263)],
			[MOSS, MOSS, SAGE, SAGE, LINEN, MOSS, SAGE, SAGE], Vector3.ZERO, Vector3.ZERO, 14)
	k.tube([Vector3(-0.116, 0.093, 0), Vector3(-0.207, 0.123, 0), Vector3(-0.254, 0.211, 0), Vector3(-0.297, 0.237, 0)], 0.066, SAGE, 8, 0.44)
	k.tube(RoundKit.curve([Vector3(0, 0.166, -0.135), Vector3(0, 0.356, -0.115),
			Vector3(0, 0.394, 0), Vector3(0, 0.356, 0.115), Vector3(0, 0.166, 0.135)], 3), 0.019, WALNUT)
	k.ball(Vector3(0.085, 0.066, 0.085), OAK, Vector3(0, 0.282, 0), Vector3.ZERO, 8)


# --- The potting bench ------------------------------------------------------------

static func _bench(k: RoundKit) -> void:
	# Keep the worktop low and the tall things against the far edge. Both the
	# bench and Taddy have a click box on this side of it.
	k.frame = RoundKit.pose(Vector3(0.126, 0, 0))
	for z: float in [-2.43, 0.0, 2.43]:
		for x: float in [-0.377, 0.377]:
			k.lathe([Vector2.ZERO, Vector2(0.108, 0), Vector2(0.113, 0.074), Vector2(0.076, 0.128),
					Vector2(0.067, 0.385), Vector2(0.104, 0.43), Vector2(0.087, 0.488), Vector2(0.09, 0.655), Vector2(0, 0.655)],
					[BARK, WALNUT, OAK, WALNUT, OAK, EDGE, WALNUT, OAK], Vector3(x, 0, z), Vector3.ZERO, 8)
		_board(k, Vector3(0, 0.576, z), Vector3(0.878, 0.13, 0.13), WALNUT, 0.034)
	_board(k, Vector3(0, 0.199, 0), Vector3(0.806, 0.096, 5.08), WALNUT, 0.086)
	for i: int in 3:
		k.box(Vector3(0.345, 0.122, 5.37), OAK.lightened(i * 0.074), Vector3((i - 1) * 0.35, 0.666, 0), Vector3.ZERO, 0.094, 0.026)
	# The drawers open toward the walk. Little curved handles fit a gloved hand.
	for z: float in [-1.19, 1.19]:
		_board(k, Vector3(0, 0.471, z), Vector3(0.8, 0.294, 2.12), OAK, 0.088)
		for x: float in [-0.425, 0.425]:
			_board(k, Vector3(x, 0.475, z), Vector3(0.218, 0.068, 1.98), EDGE, 0.058, Vector3(0, 0, -signf(x) * 90))
		k.tube([Vector3(-0.45, 0.48, z - 0.18), Vector3(-0.504, 0.455, z - 0.13),
				Vector3(-0.504, 0.455, z + 0.13), Vector3(-0.45, 0.48, z + 0.18)], 0.025, IRON, 7)
	_board(k, Vector3(0.184, 0.753, -1.195), Vector3(0.605, 0.065, 2.064), WALNUT, 0.106)
	var z_pot: float = -2.18
	for i: int in 5:
		var r: float = 0.125 + 0.022 * i
		z_pot += r
		k.frame = RoundKit.pose(Vector3(0.315, 0.782, z_pot))
		_pot(k, r, i % 2 == 1)
		z_pot += r + 0.064
	# Lean a task lamp over the seedlings.
	k.frame = RoundKit.pose(Vector3(0.465, 0.724, -2.442))
	k.can(0.154, 0.091, 0.071, MOSS)
	k.tube(RoundKit.curve([Vector3(0, 0.045, 0), Vector3(-0.029, 0.575, 0),
			Vector3(0, 0.828, 0.11), Vector3(-0.024, 0.787, 0.374)], 3), 0.025, IRON)
	k.lathe([Vector2(0, 0), Vector2(0.192, 0), Vector2(0.193, 0.031), Vector2(0.101, 0.154),
			Vector2(0.056, 0.185), Vector2(0, 0.185)], [LINEN, FLAX, SAGE, MOSS, SAGE],
			Vector3(-0.024, 0.624, 0.374), Vector3.ZERO, 12)
	k.ball(Vector3(0.142, 0.138, 0.142), LINEN, Vector3(-0.024, 0.612, 0.374), Vector3.ZERO, 8)
	# A trowel nested in a groove, and Taddy's two long thermometer leads.
	k.frame = RoundKit.pose(Vector3(-0.16, 0.724, -1.407))
	_board(k, Vector3(0, 0.036, 0), Vector3(0.314, 0.076, 1.168), WALNUT, 0.074)
	k.ball(Vector3(0.241, 0.072, 0.491), PEWTER, Vector3(0, 0.098, -0.292), Vector3.ZERO, 10)
	k.rod(Vector3(0, 0.104, -0.253), Vector3(0, 0.111, 0.227), 0.041, IRON)
	k.ball(Vector3(0.14, 0.114, 0.449), SAGE, Vector3(0, 0.12, 0.302), Vector3.ZERO, 8)
	k.frame = RoundKit.pose(Vector3(0, 0.724, 0))
	for z: float in [0.084, 0.292]:
		k.rod(Vector3(-0.296, 0.034, z), Vector3(0.12, 0.034, z), 0.035, LINEN)
		k.rod(Vector3(0.083, 0.037, z), Vector3(0.315, 0.037, z), 0.041, COPPER)
		k.tube([Vector3(0.286, 0.048, z), Vector3(0.447, 0.036, z), Vector3(0.529, 0.02, z + 0.087)], 0.023, IRON)
	_bark_sack(k)
	# Folded towels at the near end.
	k.frame = Transform3D.IDENTITY
	for i: int in 3:
		var cloth: Color = [PLUM, LINEN, SAGE][i]
		_cushion(k, Vector3(0.232, 0.772 + 0.087 * i, 2.193), Vector3(0.66, 0.114, 0.614), cloth, FLAX, Vector3(0, i * 4, 0))


static func _pot(k: RoundKit, r: float, planted: bool) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.62 * r, 0), Vector2(0.73 * r, 0.039), Vector2(0.87 * r, 1.24 * r),
			Vector2(r, 1.29 * r), Vector2(r, 1.57 * r), Vector2(0.91 * r, 1.65 * r),
			Vector2(0.77 * r, 1.59 * r), Vector2(0.72 * r, 1.36 * r), Vector2(0, 1.36 * r)],
			[WALNUT, OAK, CLAY, WALNUT, ROSE if planted else CLAY, EDGE, FLAX, WALNUT, BARK],
			Vector3.ZERO, Vector3.ZERO, 12)
	if planted:
		for i: int in 6:
			k.leaf(r * 1.32, r * 0.71, SAGE if i % 2 == 0 else MOSS, Vector3.UP * (1.33 * r), Vector3(0, 60 * i, 29 + 16 * (i % 3)))


static func _bark_sack(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0.32, 0.724, 1.119), Vector3(0, -8, 0)).scaled_local(Vector3.ONE * 0.7)
	var rows: Array[PackedVector3Array] = []
	# Full belly, pinched neck, cuff turned back out. A different crease on each side.
	for step: Vector2 in [Vector2.ZERO, Vector2(0.294, 0), Vector2(0.402, 0.094), Vector2(0.433, 0.263),
			Vector2(0.351, 0.432), Vector2(0.408, 0.456), Vector2(0.415, 0.532),
			Vector2(0.367, 0.57), Vector2(0.311, 0.546), Vector2(0.299, 0.456), Vector2(0, 0.452)]:
		var row := PackedVector3Array()
		for i: int in 18:
			var a: float = TAU * i / 18.0
			var r: float = step.x * (1.0 + 0.074 * sin(a * 5.0 + step.y))
			row.append(Vector3(cos(a) * r, step.y * (1.0 + r * 0.106 * cos(a * 3.0)), sin(a) * r * 1.19))
		rows.append(row)
	k.skin(rows, [WALNUT, OAK, FLAX, FLAX, WALNUT, LINEN, LINEN, FLAX, OAK, BARK])
	for i: int in 10:
		var a: float = i * 2.4
		var r: float = 0.063 * sqrt(i)
		k.ball(Vector3(0.165, 0.116, 0.117), WALNUT if i % 2 == 0 else OAK,
				Vector3(r * cos(a), 0.502 - r * 0.174, 1.27 * r * sin(a)), Vector3(16, i * 43, 15), 6)


# --- All six beds share one frame -------------------------------------------------

static func _bay(k: RoundKit) -> void:
	# Inner faces at 1.935, clear of the 1.90 soil and the label's slant.
	# Keep each pane unbroken. The old heating pipe curls around the foot.
	for i: int in 4:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 90 * i, 0))
		_board(k, Vector3(0, 0.166, 1.944), Vector3(3.856, 0.092, 0.308), OAK, 0.067, FRONT)
		k.rod(Vector3(-1.917, 0.296, 1.948), Vector3(1.917, 0.296, 1.948), 0.046, COPPER)
		k.square_box(Vector3(3.804, 0.228, 0.022), LINEN, Vector3(0, 0.421, 1.946), RoundKit.GLASS)
		k.rod(Vector3(-1.916, 0.544, 1.946), Vector3(1.916, 0.544, 1.946), 0.049, LINEN)
		k.rod(Vector3(0, 0.306, 1.946), Vector3(0, 0.541, 1.946), 0.029, FLAX, 6)
		# Short, turned corner pegs with acorn tops.
		k.lathe([Vector2.ZERO, Vector2(0.096, 0), Vector2(0.085, 0.302), Vector2(0.06, 0.35),
				Vector2(0.066, 0.51), Vector2(0.095, 0.555), Vector2(0.095, 0.588),
				Vector2(0.073, 0.594), Vector2(0.062, 0.65), Vector2(0, 0.68)],
				[WALNUT, WALNUT, OAK, OAK, EDGE, MOSS, MOSS, SAGE, FLAX], Vector3(1.903, 0, 1.903), Vector3.ZERO, 8)
	k.frame = Transform3D.IDENTITY
	# Water goes in at the bottom. A flared fill cup clips to the walk-side post.
	k.tube([Vector3(1.811, 0.146, -1.937), Vector3(1.753, 0.154, -1.818),
			Vector3(1.735, 0.287, -1.755), Vector3(1.735, 0.427, -1.755)], 0.055, COPPER, 7)
	k.lathe([Vector2(0, 0.4), Vector2(0.071, 0.4), Vector2(0.115, 0.476),
			Vector2(0.126, 0.537), Vector2(0.092, 0.545), Vector2(0.062, 0.463), Vector2(0, 0.439)],
			[WALNUT, MOSS, SAGE, LINEN, MOSS, INK], Vector3(1.735, 0, -1.755), Vector3.ZERO, 10)


# --- The quiet entrance -----------------------------------------------------------

static func _porch(k: RoundKit) -> void:
	# Through the west wall, seen from inside. The wool muffles the knocker.
	k.frame = RoundKit.pose(Vector3(-13, 0, 0), Vector3(0, 90, 0))
	_board(k, Vector3(0, 1.096, 0.031), Vector3(1.8, 0.062, 2.192), WALNUT, 0.196, FRONT)
	for i: int in 5:
		var x: float = (i - 2) * 0.29
		_board(k, Vector3(x, 1.044, 0.066), Vector3(0.277, 0.066, 2.072), OAK.lightened(0.06 * (i % 3)), 0.064, FRONT)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(s * 0.793, 0, 0.092), Vector3(s * 0.793, 2.139, 0.092), 0.088, LINEN)
	k.tube(RoundKit.curve([Vector3(-0.793, 2.092, 0.097), Vector3(-0.684, 2.227, 0.097),
			Vector3(0, 2.297, 0.097), Vector3(0.684, 2.227, 0.097), Vector3(0.793, 2.092, 0.097)], 3), 0.091, LINEN, 8)
	k.ring(0.228, 0.048, FLAX, Vector3(0, 1.581, 0.109), FRONT, 14)
	k.can(0.218, 0.216, 0.044, IRON, Vector3(0, 1.581, 0.079), FRONT, 14, 0.0)
	k.rod(Vector3(-0.211, 1.581, 0.13), Vector3(0.211, 1.581, 0.13), 0.02, EDGE)
	k.rod(Vector3(0, 1.362, 0.132), Vector3(0, 1.799, 0.132), 0.026, EDGE)
	k.ball(Vector3(0.164, 0.154, 0.104), COPPER, Vector3(0.531, 1.0, 0.136), Vector3.ZERO, 8)
	k.ball(Vector3(0.25, 0.31, 0.105), PLUM, Vector3(0, 0.892, 0.127), Vector3.ZERO, 8)
	for s: float in [-1.0, 1.0]:
		k.ball(Vector3(0.148, 0.066, 0.049), ROSE, Vector3(s * 0.06, 1.004, 0.161), Vector3(0, 0, s * 21), 7)
	# The existing letters are 0.12 out from the plaster.
	k.frame = RoundKit.pose(Vector3(-10, 1.7, -7))
	k.box(Vector3(4.55, 0.105, 1.34), EDGE, Vector3(0, 0, 0.0525), FRONT, 0.18, 0.034)
	_board(k, Vector3(0, 0, 0.096), Vector3(4.32, 0.034, 1.162), BARK, 0.102, FRONT)
	for x: float in [-2.184, 2.184]:
		for y: float in [-0.495, 0.495]:
			k.ball(Vector3(0.097, 0.097, 0.048), COPPER, Vector3(x, y, 0.107), Vector3.ZERO, 7)
	k.frame = Transform3D.IDENTITY
	for side: float in [-1.0, 1.0]:
		_airlock(k, side)


static func _airlock(k: RoundKit, side: float) -> void:
	# Keep a full two meters between the posts. Glass above the wooden kick plate.
	var x: float = -6.0
	k.square_box(Vector3(0.029, 1.814, 5.8), LINEN, Vector3(x, 1.261, 4 * side), RoundKit.GLASS)
	_board(k, Vector3(x, 0.202, side * 4), Vector3(5.826, 0.38, 0.119), OAK, 0.042, Vector3(0, 90, 0))
	k.rod(Vector3(x, 2.194, 1.082 * side), Vector3(x, 2.194, 6.932 * side), 0.079, LINEN)
	k.rod(Vector3(x, 0.381, 1.091 * side), Vector3(x, 0.381, 6.918 * side), 0.047, EDGE)
	for z: float in [1.091, 3.0, 5.0, 6.925]:
		k.rod(Vector3(x, 0, z * side), Vector3(x, 2.12, z * side), 0.062, FLAX)
		k.can(0.074, 0.071, 0.142, OAK, Vector3(x, 2.065, z * side), Vector3.ZERO, 7, 0)
	# Drawn back and belted. The hem is just above the kick plate.
	var rows: Array[PackedVector3Array] = []
	for p: Vector2 in [Vector2(0, 0.399), Vector2(0.202, 0.406), Vector2(0.076, 1.067),
			Vector2(0.083, 1.17), Vector2(0.218, 2.062), Vector2(0.207, 2.182), Vector2(0, 2.186)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a: float = TAU * i / 16.0
			var r: float = p.x * (1.0 + 0.166 * cos(4.0 * a))
			row.append(Vector3(x - 0.046 + 0.52 * r * cos(a), p.y, side * 1.29 + r * sin(a)))
		rows.append(row)
	k.skin(rows, [WALNUT, PLUM, FLAX, MAUVE, PLUM, WALNUT])
	k.ball(Vector3(0.143, 0.141, 0.143), EDGE, Vector3(x, 2.291, 1.091 * side), Vector3.ZERO, 8)


static func _lamp(k: RoundKit) -> void:
	# The swan neck reaches from the west wall to the light at the origin.
	_board(k, Vector3(-2.957, 0, 0), Vector3(0.595, 0.086, 0.242), WALNUT, 0.094, Vector3(0, 0, -90))
	k.tube(RoundKit.curve([Vector3(-2.925, -0.052, 0), Vector3(-2.601, 0.071, 0),
			Vector3(-2.226, 0.421, 0), Vector3(-1.314, 0.493, 0), Vector3(-0.7, 0.505, 0),
			Vector3(-0.239, 0.487, 0), Vector3(0, 0.336, 0), Vector3(0, 0.149, 0)], 3), 0.042, IRON, 7)
	k.tube([Vector3(-2.929, 0.194, 0), Vector3(-2.659, 0.328, 0), Vector3(-2.218, 0.415, 0)], 0.035, COPPER)
	# An enamel shade with a rolled lip, and a wire basket around the night bulb.
	k.lathe([Vector2(0, 0.052), Vector2(0.277, 0.025), Vector2(0.3, 0.051), Vector2(0.298, 0.08),
			Vector2(0.213, 0.11), Vector2(0.132, 0.204), Vector2(0.067, 0.221), Vector2(0.069, 0.271), Vector2(0, 0.28)],
			[FLAX, LINEN, LINEN, PLUM, MAUVE, PLUM, COPPER, IRON], Vector3.ZERO, Vector3.ZERO, 14)
	for i: int in 5:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 72 * i, 0))
		k.tube([Vector3(0.224, 0.058, 0), Vector3(0.239, -0.093, 0), Vector3(0.175, -0.213, 0), Vector3(0.082, -0.256, 0)], 0.014, PEWTER, 5)
	k.frame = Transform3D.IDENTITY
	k.can(0.082, 0.13, 0.072, COPPER, Vector3(0, -0.314, 0), Vector3.ZERO, 10, 0.012)


static func _bulb(k: RoundKit) -> void:
	k.ball(Vector3(0.374, 0.389, 0.374), LINEN, Vector3(0, -0.063, 0), Vector3.ZERO, 12)


## The top and front edge of one floor board. The rest is never seen.
static func _plank(k: RoundKit, left: float, right: float, z: float, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for x: float in [left, right]:
		rows.append(PackedVector3Array([Vector3(x, -0.031, z + 0.235), Vector3(x, -0.001, z + 0.235), Vector3(x, -0.001, z - 0.235)]))
	k.skin_from(rows, [tint], Vector3((left + right) * 0.5, -3, z - 1))


## Boards cut as CrawlGround cuts them: four to a cell, each in two lengths.
static func _floor(k: RoundKit, part: Rect2) -> void:
	var middle: Vector2 = part.get_center()
	k.square_box(Vector3(part.size.x - 0.01, 0.03, part.size.y - 0.01), FLOOR.darkened(0.3), Vector3(middle.x, -0.03, middle.y))
	for row: int in int(part.size.y * 2):
		var z: float = part.position.y + row * 0.5 + 0.25
		for cell: int in int(part.size.x * 0.5):
			if part.size.x == 12 and cell > 0 and row > 0 and row < 7:
				continue  # The growing beds cover these.
			var x: float = part.position.x + cell * 2
			var pick: int = posmod(row * 3 + cell + int(part.position.x), 4)
			var cut: float = 0.5 + 0.25 * pick
			_plank(k, x + 0.015, x + cut - 0.015, z, FLOOR.lightened(0.03 * pick))
			_plank(k, x + cut + 0.015, x + 1.985, z, FLOOR.darkened(0.03 * ((pick + row) % 3)))


# --- The cutaway glasshouse -------------------------------------------------------

static func _shell(k: RoundKit) -> void:
	# CrawlGround lays the walkable boards. The same boards carry on under the
	# beds, airlock, bench, keeper and seats, so the floor reads as one.
	for part: Rect2 in [Rect2(-5, -7, 12, 4), Rect2(-5, 3, 12, 4), Rect2(-7, -7, 2, 6), Rect2(-7, 1, 2, 6),
			Rect2(11, -5, 2, 8), Rect2(7, 5, 6, 2)]:
		_floor(k, part)
	# The same curving rafters on both high walls. The ceiling is cut short
	# so it never hides a walker, the words or the keeper.
	k.frame = RoundKit.pose(Vector3(0, 0, -7))
	_eaves(k, 25.97, 3.085, [-12.59, -7.41, -5.0, -1.0, 3.0, 7.0, 12.69])
	# One continuous sill over the three beds, clear of their 0.68 m finials.
	_board(k, Vector3(1, 0.76, 0.078), Vector3(12.046, 0.138, 0.119), EDGE, 0.051, FRONT)
	for x: float in [-3.0, 1.0, 5.0]:
		_fanlight(k, x)
	for x: float in [-10.0, 10.0]:
		_board(k, Vector3(x, 0.546, 0.082), Vector3(5.237, 0.142, 0.148), EDGE, 0.046, FRONT)
		for i: int in 6:
			_board(k, Vector3(x - 2.14 + i * 0.856, 0.258, 0.043), Vector3(0.836, 0.076, 0.516),
					WALNUT if i % 2 else OAK, 0.057, FRONT)
	_vine(k)
	k.frame = RoundKit.pose(Vector3(-13, 0, 0), Vector3(0, 90, 0))
	# The west beams fit one step below the north ones at the corner.
	_eaves(k, 13.94, 3.055, [-6.57, -3.92, -1.066, 1.066, 3.92, 6.57])
	for side: float in [-1.0, 1.0]:
		_board(k, Vector3(3.952 * side, 0.407, 0.042), Vector3(5.888, 0.072, 0.809), OAK, 0.071, FRONT)
		_board(k, Vector3(3.963 * side, 0.831, 0.093), Vector3(5.905, 0.162, 0.116), EDGE, 0.055, FRONT)
		# Worn panels inset between the uprights. Leave the lamp brackets bare.
		for x: float in [2.49, 5.239]:
			_board(k, Vector3(side * x, 1.549, 0.021), Vector3(2.42, 0.042, 1.419), FLAX, 0.157, FRONT)
	_slippers(k)
	_tea_shelf(k)
	_satchel(k)


static func _eaves(k: RoundKit, width: float, beam_y: float, posts: Array[float]) -> void:
	_board(k, Vector3(0, beam_y, 0.097), Vector3(width, 0.208, 0.182), WALNUT, 0.06)
	var end: float = width * 0.5 - 0.06
	k.rod(Vector3(-end, beam_y + 0.03, 0.188), Vector3(end, beam_y + 0.03, 0.188), 0.074, EDGE)
	for x: float in posts:
		# The four center ribs spring from the sill above the beds.
		var low: float = 0.724 if width > 20.0 and x >= -5.0 and x <= 7.0 else 0.0
		_board(k, Vector3(x, 1.547 + low * 0.5, 0.084), Vector3(0.206, 0.168, 3.094 - low), OAK, 0.065, FRONT)
		k.tube([Vector3(x, 2.413, 0.111), Vector3(x, 2.682, 0.183), Vector3(x, 2.936, 0.437),
				Vector3(x, 3.037, 0.737)], 0.103, LINEN, 7)
		k.rod(Vector3(x, beam_y - 0.022, 0.1), Vector3(x, beam_y - 0.022, 0.765), 0.125, OAK)


## Old whitewashed panes under a fan of bent wood, echoing the gable outside.
static func _fanlight(k: RoundKit, x: float) -> void:
	var shade: Color = PLUM if x == 1.0 else MOSS
	_board(k, Vector3(x, 1.409, 0.012), Vector3(3.78, 0.024, 1.398), FLAX, 0.126, FRONT)
	var arch: Array[Vector3] = []
	for i: int in 13:
		var a: float = PI * i / 12.0
		var at := Vector3(x + 1.913 * cos(a), 2.018 + 0.882 * sin(a), 0.099)
		arch.append(at)
		if i in [3, 6, 9]:
			k.rod(Vector3(x, 2.009, 0.057), at, 0.041, FLAX, 6)
	k.tube(arch, 0.091, LINEN, 7)
	k.rod(Vector3(x - 1.947, 2.014, 0.099), Vector3(x + 1.947, 2.014, 0.099), 0.091, OAK)
	k.ball(Vector3(0.53, 0.416, 0.215), EDGE, Vector3(x, 2.081, 0.109), Vector3.ZERO, 10)
	# Scalloped roller shade. The fabric bows out between its battens.
	var rows: Array[PackedVector3Array] = []
	for i: int in 5:
		var row := PackedVector3Array()
		for j: int in 17:
			var tuck: float = absf(sin(j * PI / 4.0))
			var y: float = 1.973 - i * (0.079 + 0.043 * tuck)
			row.append(Vector3(x + (j - 8) * 0.234, y, 0.071 + 0.058 * tuck + 0.035 * sin(i * PI / 4.0)))
		rows.append(row)
	k.cloth(rows, func(i: int, j: int) -> Color:
		if i == 2:
			return LINEN
		return shade.lightened(0.16) if j % 4 in [1, 2] else shade)


# --- What Taddy keeps by the walls ------------------------------------------------

## A cutting from the old cucumber vines, trained along the ceiling beam. All
## leaves and fruit start on the same line, well above the tags and the glass.
static func _vine(k: RoundKit) -> void:
	var stem: Array[Vector3] = RoundKit.curve([Vector3(-4.99, 2.587, 0.133), Vector3(-4.52, 2.914, 0.242),
			Vector3(-3.31, 2.989, 0.231), Vector3(-2.67, 2.76, 0.254), Vector3(-1.84, 2.683, 0.266)], 3)
	k.tube(stem, 0.038, MOSS, 6, 0.44)
	for i: int in [1, 2, 4, 6, 8, 9, 11, 12]:
		k.leaf(0.467, 0.306, SAGE if i % 2 == 1 else MOSS, stem[i], Vector3(0, -21, -39 if i % 2 else -127))
	for i: int in [3, 10]:
		k.ball(Vector3(0.186, 0.471, 0.177), SAGE, stem[i] + Vector3(0.043, -0.199, 0), Vector3(0, 0, 13), 8)


## She lends out soft shoes at the entrance.
static func _slippers(k: RoundKit) -> void:
	k.rod(Vector3(2.536, 2.12, 0.029), Vector3(2.536, 2.12, 0.161), 0.067, OAK)
	for s: float in [-1.0, 1.0]:
		var x: float = 2.536 + s * 0.188
		k.rod(Vector3(2.536, 2.14, 0.116), Vector3(x, 1.843, 0.092), 0.02, WALNUT, 5)
		k.ball(Vector3(0.308, 0.591, 0.146), PLUM, Vector3(x, 1.61, 0.099), Vector3(0, 0, s * 11), 10)
		k.ball(Vector3(0.209, 0.21, 0.07), INK, Vector3(x, 1.739, 0.131), Vector3.ZERO, 7)
		k.ball(Vector3(0.315, 0.297, 0.137), MAUVE, Vector3(x + s * 0.021, 1.485, 0.119), Vector3.ZERO, 8)
		k.rod(Vector3(x - 0.134, 1.586, 0.139), Vector3(x + 0.134, 1.601, 0.139), 0.032, LINEN, 6)


## The two tea mugs hang by their handles. One is the color of each chair.
static func _tea_shelf(k: RoundKit) -> void:
	_board(k, Vector3(-5.253, 2.084, 0.081), Vector3(1.639, 0.109, 0.204), WALNUT, 0.077, FRONT)
	for s: float in [-1.0, 1.0]:
		var x: float = -5.253 + s * 0.381
		var tint: Color = CLAY if s < 0 else SAGE
		k.rod(Vector3(x, 2.076, 0.095), Vector3(x, 2.107, 0.172), 0.036, EDGE, 6)
		k.tube([Vector3(x - 0.111, 1.897, 0.117), Vector3(x - 0.105, 2.086, 0.117),
				Vector3(x, 2.154, 0.117), Vector3(x + 0.105, 2.086, 0.117), Vector3(x + 0.111, 1.897, 0.117)], 0.033, LINEN)
		# Hang on a side, with a rounded belly and a dark hollow inside the rim.
		var rows: Array[PackedVector3Array] = []
		for p: Vector2 in [Vector2(-0.194, 0), Vector2(-0.194, 0.134), Vector2(-0.136, 0.185),
				Vector2(0.13, 0.204), Vector2(0.187, 0.211), Vector2(0.187, 0.168),
				Vector2(0.117, 0.157), Vector2(0.103, 0)]:
			var row := PackedVector3Array()
			for i: int in 10:
				var a: float = TAU * i / 10.0
				row.append(Vector3(x + p.x, 1.734 + p.y * cos(a), 0.107 + 0.42 * p.y * sin(a)))
			rows.append(row)
		k.skin(rows, [tint, tint.darkened(0.2), tint, LINEN, FLAX, WALNUT, BARK])


## The retired night nurse's satchel with a flap, a big clasp and a loop on a peg.
static func _satchel(k: RoundKit) -> void:
	k.rod(Vector3(-2.389, 2.107, 0.024), Vector3(-2.389, 2.107, 0.171), 0.054, OAK)
	k.tube([Vector3(-2.805, 1.591, 0.104), Vector3(-2.534, 2.059, 0.104), Vector3(-2.389, 2.167, 0.104),
			Vector3(-2.228, 2.089, 0.104), Vector3(-1.959, 1.591, 0.104)], 0.039, WALNUT)
	k.box(Vector3(1.065, 0.128, 0.684), MOSS, Vector3(-2.382, 1.416, 0.099), FRONT, 0.154, 0.044)
	_board(k, Vector3(-2.382, 1.57, 0.149), Vector3(1.033, 0.062, 0.36), SAGE, 0.111, FRONT)
	k.ball(Vector3(0.181, 0.17, 0.06), COPPER, Vector3(-2.382, 1.405, 0.164), Vector3.ZERO, 9)
