class_name MaybeRoomArt
extends RefCounted
## Things Tibby has pinned up, put aside or fired into the rafters.

const CREAM := Color("#fff0ce")
const PAPER := Color("#f4d9b1")
const BISCUIT := Color("#d4a078")
const CLAY := Color("#c66d50")
const RUSSET := Color("#924c37")
const OAK := Color("#a96643")
const WALNUT := Color("#673c30")
const INK := Color("#382b3a")
const PLUM := Color("#81516e")
const ROSE := Color("#df9088")
const SAGE := Color("#94af73")
const MOSS := Color("#526b4e")
const SLATE := Color("#56637b")
const SKY := Color("#98acc7")
const FRONT := Vector3(90, 0, 0)


## The board's origin is the station. The west wall is 1 m behind it and the click
## starts 0.8 m behind it. The whole pinboard, even the heads of the pins, fits here.
static func case_board(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "CaseBoardArt", "maybe_case_evidence", _evidence, at)


static func _evidence(k: RoundKit) -> void:
	var board := RoundKit.pose(Vector3(-1, 1.53, 0.15), Vector3(0, 90, 0))
	k.frame = board
	k.box(Vector3(2.22, 0.068, 2.08), WALNUT, Vector3(0, 0, 0.034), FRONT, 0.18, 0.018)
	k.box(Vector3(2.12, 0.04, 1.96), OAK, Vector3(0, 0, 0.075), FRONT, 0.14, 0.015)
	k.box(Vector3(1.98, 0.026, 1.72), BISCUIT, Vector3(0, 0, 0.095), FRONT, 0.1, 0.008)
	var pins: Array[Vector3] = []
	for i: int in 3:
		var side: int = i - 1
		var page := RoundKit.pose(Vector3(side * 0.63, 0.04 - 0.12 * absi(side), 0.113), Vector3(0, 0, side * -6))
		k.frame = board * page
		k.box(Vector3(0.535, 0.018, 1.05), CREAM, Vector3.ZERO, FRONT, 0.045, 0.006)
		var pin := Vector3(0, 0.41, 0.038)
		pins.append(page * pin)
		k.ball(Vector3(0.113, 0.113, 0.078), PLUM, pin, Vector3.ZERO, 8)
		for row: int in 2:
			var y: float = -0.29 - row * 0.092
			k.rod(Vector3(-0.18, y, 0.018), Vector3(0.18 - row * 0.1, y, 0.018), 0.014, OAK, 6)
		match i:
			0: # A wrapped parcel.
				k.box(Vector3(0.38, 0.038, 0.32), CLAY, Vector3(0, 0.04, 0.025), FRONT, 0.05, 0.01)
				k.rod(Vector3(0, -0.12, 0.049), Vector3(0, 0.21, 0.049), 0.015, PAPER)
				k.rod(Vector3(-0.19, 0.05, 0.046), Vector3(0.19, 0.05, 0.046), 0.014, CREAM)
				for x: float in [-0.055, 0.055]:
					k.ring(0.049, 0.013, OAK, Vector3(x, 0.23, 0.031), FRONT, 8)
			1: # The ticking was a kitchen timer.
				k.can(0.19, 0.18, 0.04, MOSS, Vector3(0, 0.04, 0.006), FRONT)
				k.can(0.15, 0.15, 0.018, PAPER, Vector3(0, 0.04, 0.04), FRONT)
				k.tube([Vector3(-0.086, 0.105, 0.061), Vector3(0, 0.04, 0.061), Vector3(0, 0.172, 0.061)], 0.014, INK)
				for x: float in [-0.11, 0.11]:
					k.ball(Vector3(0.14, 0.09, 0.06), SAGE, Vector3(x, 0.215, 0.03), Vector3(0, 0, -x * 260), 8)
			2: # Bram gets a tuft of grass so he knows which end is down.
				for blade: int in range(-2, 3):
					k.tube([Vector3(0, -0.095, 0.024), Vector3(blade * 0.04, 0.05, 0.03),
						Vector3(blade * 0.095, 0.25 - 0.064 * absi(blade), 0.024)], 0.034, MOSS if blade % 2 != 0 else SAGE, 6, 0.12)
				k.ball(Vector3(0.42, 0.08, 0.046), OAK, Vector3(0, -0.11, 0.023), Vector3.ZERO, 8)
	k.frame = board
	for i: int in 2:
		k.tube(RoundKit.curve([pins[i], (pins[i] + pins[i + 1]) * 0.5 + Vector3(0, -0.12, 0), pins[i + 1]], 3), 0.014, PLUM)
	for x: float in [-0.88, 0.88]:
		k.ball(Vector3(0.075, 0.075, 0.032), PAPER, Vector3(x, -0.92, 0.094), Vector3.ZERO, 6)


## The second nose goes on the same canvas. The wood round the canvas stays
## with the portrait when the painter rolls aside or disappears on a new farm.
static func easel(parent: Node3D) -> void:
	RoundKit.node(parent, "PaintBox", "maybe_paint_box", _paint_box)


static func _paint_box(k: RoundKit) -> void:
	# Wall at local -0.10, canvas back at zero.
	k.can(1.195, 1.22, 0.108, WALNUT, Vector3(0, 0, -0.10), FRONT, 32)
	k.ring(1.184, 0.052, OAK, Vector3(0, 0, 0.018), FRONT, 32)
	k.box(Vector3(1.69, 0.115, 0.27), OAK, Vector3(0, -1.205, 0.035), Vector3.ZERO, 0.055, 0.026)
	k.box(Vector3(1.72, 0.09, 0.06), WALNUT, Vector3(0, -1.16, 0.15), Vector3.ZERO, 0.024, 0.014)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.105, 0.2, 0.144), WALNUT, Vector3(side * 0.64, -1.34, -0.028))
	# Two paint pots, one with a brush left in it.
	for i: int in 2:
		var x: float = -0.72 + i * 0.205
		var tint: Color = PLUM if i == 0 else ROSE
		k.lathe([Vector2(0, 0), Vector2(0.074, 0), Vector2(0.085, 0.13), Vector2(0.094, 0.16),
			Vector2(0.08, 0.178), Vector2(0.066, 0.156), Vector2(0, 0.156)],
			[WALNUT, tint, PAPER, CREAM, BISCUIT, tint], Vector3(x, -1.15, 0.061), Vector3.ZERO, 10)
	k.rod(Vector3(-0.72, -1.01, 0.08), Vector3(-0.84, -0.77, 0.104), 0.021, BISCUIT)
	k.ball(Vector3(0.074, 0.14, 0.07), PLUM, Vector3(-0.86, -0.73, 0.107), Vector3(0, 0, 24), 8)


## The cutaway leaves just the first run of roof timbers. Two continue over the
## machine to catch the four parcel pegs at y = 3.33 .. 3.37.
static func workshop(parent: Node3D) -> void:
	RoundKit.node(parent, "WorkshopTimbers", "maybe_timbers", _timbers)


static func _timbers(k: RoundKit) -> void:
	# The short ribs stop on the skirting. Nothing projects farther than 0.16 m
	# below head height from the ribs and pencil pocket.
	for x: float in [-2.34, 0.24, 0.83, 3.43, 4.82]:
		k.box(Vector3(0.14, 3.02, 0.084), OAK, Vector3(x, 1.655, -5.958))
		k.box(Vector3(0.20, 0.21, 0.13), WALNUT, Vector3(x, 0.24, -5.935))
		k.box(Vector3(0.23, 0.16, 0.145), BISCUIT, Vector3(x, 3.056, -5.9275))
	for z: float in [-3.92, -1.62, 2.24, 3.91]:
		k.box(Vector3(0.059, 3, 0.13), OAK, Vector3(-6.9705, 1.64, z))
		k.box(Vector3(0.15, 0.22, 0.18), WALNUT, Vector3(-6.925, 0.25, z))
	# Rails behind the Wall of Sorry. Its cork overhangs the return at z = 4.
	for z: float in [2.54, 3.69]:
		k.box(Vector3(0.39, 0.15, 0.19), WALNUT, Vector3(-6.805, 2.31, z))
	k.box(Vector3(9.9, 0.18, 0.2), WALNUT, Vector3(0, 3.19, -5.88))
	k.box(Vector3(0.18, 0.17, 7.92), WALNUT, Vector3(-6.89, 3.19, 0))
	for x: float in [-4.72, -2.34, 0.24, 0.83, 2.25, 3.55, 4.45]:
		var deep: float = 1.56 if x > 3.0 else 0.55
		k.box(Vector3(0.16, 0.16, deep), OAK, Vector3(x, 3.35, -5.98 + deep * 0.5))
		k.box(Vector3(0.2, 0.15, 0.087), BISCUIT, Vector3(x, 3.35, -5.99 + deep))
		k.ball(Vector3(0.065, 0.065, 0.04), WALNUT, Vector3(x, 3.35, -5.951 + deep), Vector3.ZERO, 6)
	# A bent copper feed to the lamp, with linen bindings at the joints.
	k.tube([Vector3(0.56, 2.86, -5.95), Vector3(0.56, 3.01, -5.92),
		Vector3(0.75, 3.055, -5.835), Vector3(4.59, 3.055, -5.835),
		Vector3(4.74, 2.96, -5.86), Vector3(4.74, 2.77, -5.96)], 0.051, CLAY, 8)
	for x: float in [0.88, 2.28, 3.5, 4.4]:
		k.can(0.069, 0.069, 0.095, PAPER, Vector3(x, 3.055, -5.835), Vector3(0, 0, 90), 8)
	_vent(k)
	_pencils(k)
	_valance(k)


## The beans stick to three cross rails. These come and go with CeilingBeans,
## so no cross rail cuts through an Air Mail parcel.
static func bean_rails(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "BeanRails", "maybe_bean_rails", func(k: RoundKit) -> void:
		for z: float in [-0.6, 0.0, 0.6]:
			for x: float in [-0.45, 0.45]:
				k.rod(Vector3(x, 0.11, z), Vector3(x, 0.32, minf(z, 0.48)), 0.026, WALNUT)
			k.box(Vector3(1.85, 0.10, 0.12), OAK, Vector3(0, 0.076, z), Vector3.ZERO, 0.04, 0.024),
		at + Vector3.UP * 3.0)


## Dr. Lin passes Friday's flowers through the vent.
static func _vent(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(-6.13, 1.62, -4))
	k.box(Vector3(1.26, 0.068, 1.13), OAK, Vector3(0, 0, 0.034), FRONT, 0.17, 0.02)
	k.box(Vector3(1.15, 0.04, 1.02), WALNUT, Vector3(0, 0, 0.07), FRONT, 0.14, 0.014)
	for i: int in 5:
		k.box(Vector3(1.06, 0.102, 0.105), BISCUIT, Vector3(0, 0.37 - i * 0.184, 0.109), Vector3(-18, 0, 0))
	for i: int in 3:
		var side: int = i - 1
		var tip := Vector3(side * 0.325, 0.26 - absi(side) * 0.155, 0.205)
		k.tube([Vector3(-0.05, -0.32, 0.08), Vector3(0, -0.21, 0.175), tip], 0.021, MOSS)
		k.leaf(0.255, 0.146, SAGE, Vector3(0, -0.21, 0.178), Vector3(0, 0, i * 68 + 22))
		for petal: int in 5:
			var angle: float = TAU * petal / 5 + i
			k.ball(Vector3(0.207, 0.14, 0.083), ROSE if i != 1 else CREAM,
				tip + Vector3(cos(angle), sin(angle), 0) * 0.095, Vector3(0, 0, rad_to_deg(angle)), 7)
		k.ball(Vector3(0.146, 0.146, 0.08), PAPER if i != 1 else CLAY, tip + Vector3.BACK * 0.031, Vector3.ZERO, 8)
	k.ball(Vector3(0.16, 0.095, 0.082), PLUM, Vector3(0, -0.21, 0.196), Vector3.ZERO, 8)


## The pencil finder has both of them.
static func _pencils(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(-7, 1.39, -1.17), Vector3(0, 90, 0))
	k.box(Vector3(0.51, 0.05, 0.73), MOSS, Vector3(0, 0, 0.025), FRONT, 0.11, 0.016)
	k.box(Vector3(0.46, 0.081, 0.4), SAGE, Vector3(0, -0.12, 0.082), FRONT, 0.106, 0.025)
	k.rod(Vector3(-0.21, 0.052, 0.112), Vector3(0.21, 0.052, 0.112), 0.022, MOSS)
	for i: int in 6:
		var x: float = -0.15 + i * 0.06
		k.rod(Vector3(x, -0.252, 0.123), Vector3(x + 0.034, -0.232, 0.123), 0.009, CREAM, 5)
	for side: float in [-1.0, 1.0]:
		k.lathe([Vector2(0, 0), Vector2(0.044, 0), Vector2(0.044, 0.43), Vector2(0.014, 0.52), Vector2(0, 0.56)],
			[WALNUT, PLUM if side < 0 else CLAY, PAPER, INK], Vector3(0.087 * side, -0.048, 0.075), Vector3(0, 0, -side * 9), 6)


## A folded shade over the round window, hung on two button ends.
static func _valance(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(-1.05, 3.04, -5.8))
	k.rod(Vector3(-1.14, 0, 0), Vector3(1.14, 0, 0), 0.039, WALNUT)
	for x: float in [-1.06, 1.06]:
		k.rod(Vector3(x, 0.122, -0.084), Vector3(x, 0, 0), 0.036, OAK)
		k.ball(Vector3(0.16, 0.16, 0.16), CLAY, Vector3(x, 0, 0), Vector3.ZERO, 8)
	for i: int in 7:
		var x: float = (i - 3) * 0.274
		var drop: float = 0.183 + absf(x) * 0.36
		k.box(Vector3(0.29, 0.073, drop), SAGE if i % 2 == 0 else MOSS,
			Vector3(x, -drop * 0.5, 0.021 * (i % 2)), FRONT, 0.136, 0.024)
		k.ball(Vector3(0.098, 0.068, 0.046), CREAM, Vector3(x, 0.066 - drop, 0.033 + 0.021 * (i % 2)), Vector3.ZERO, 6)
