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
	for z: float in [-3.896, -1.62, 2.24, 3.898]:
		k.box(Vector3(0.059, 3, 0.13), OAK, Vector3(-6.9705, 1.64, z))
		k.box(Vector3(0.15, 0.22, 0.18), WALNUT, Vector3(-6.925, 0.25, z))
	# Rails behind the Wall of Sorry. Its cork overhangs the return at z = 4.
	for z: float in [2.54, 3.69]:
		k.box(Vector3(0.39, 0.15, 0.19), WALNUT, Vector3(-6.805, 2.31, z))
	k.box(Vector3(9.9, 0.18, 0.2), WALNUT, Vector3(0, 3.19, -5.88))
	k.box(Vector3(0.18, 0.17, 7.92), WALNUT, Vector3(-6.89, 3.19, 0))
	for x: float in [-4.72, -2.34, 0.24, 0.83, 2.25, 3.55, 4.43]:
		var deep: float = 1.56 if x > 3.0 else 0.55
		var y: float = 3.41 if x > 4.0 else 3.35
		if x > 4.0:
			k.box(Vector3(0.18, 0.12, 0.18), WALNUT, Vector3(x, 3.303, -5.88))
		k.box(Vector3(0.16, 0.16, deep), OAK, Vector3(x, y, -5.98 + deep * 0.5))
		k.box(Vector3(0.168, 0.15, 0.087), BISCUIT, Vector3(x, y, -5.99 + deep))
		k.ball(Vector3(0.065, 0.065, 0.04), WALNUT, Vector3(x, y, -5.951 + deep), Vector3.ZERO, 6)
	# A bent copper feed to the lamp, with linen bindings at the joints.
	k.tube([Vector3(0.56, 2.86, -5.95), Vector3(0.56, 3.01, -5.92),
		Vector3(0.75, 3.055, -5.835), Vector3(4.59, 3.055, -5.835),
		Vector3(4.74, 2.96, -5.86), Vector3(4.74, 2.77, -5.929)], 0.051, CLAY, 8)
	for x: float in [0.88, 2.28, 3.5, 4.4]:
		k.can(0.069, 0.069, 0.095, PAPER, Vector3(x, 3.055, -5.835), Vector3(0, 0, 90), 8)
	_vent(k)
	_pencils(k)
	_valance(k)


## The cross rails come and go with CeilingBeans, clear of the Air Mail parcels.
## The front rail ends early so the camera can see even the top of the click box.
static func bean_rails(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "Beans", "maybe_bean_rails", _rails, at)


static func _rails(k: RoundKit) -> void:
	for row: int in 3:
		var z: float = (row - 1) * 0.6
		var wide: float = 1.85 if row < 2 else 1.07
		k.frame = RoundKit.pose(Vector3(-0.925, 3, z))
		k.box(Vector3(wide, 0.10, 0.12), OAK, Vector3(wide * 0.5, 0.076, 0), Vector3.ZERO, 0.04, 0.024)
		k.rod(Vector3(0.475, 0.11, 0), Vector3(0.475, 0.32, -0.12 if row == 2 else 0.0), 0.026, WALNUT)
		if row < 2:
			k.rod(Vector3(1.355, 0.11, 0), Vector3(1.355, 0.37, 0), 0.026, WALNUT)
		for i: int in 3:
			var tint: Color = [PLUM, SAGE, CLAY][(i + row) % 3]
			var x: float = 0.145 + i * (wide - 0.32) * 0.5 + 0.055 * (row % 2)
			var angle: float = 34.0 * (row - i)
			var seed := Vector3(x, 0.018, 0.055)
			k.ball(Vector3(0.172, 0.112, 0.127), tint, seed, Vector3(0, 0, angle), 8)
			k.ball(Vector3(0.077, 0.033, 0.027), PAPER, seed + Vector3(0, -0.013, 0.052), Vector3(0, 0, angle), 6)


## Dr. Lin passes Friday's flowers through the vent.
static func _vent(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(-6.28, 2.478, -4))
	k.box(Vector3(1.03, 0.068, 1.09), OAK, Vector3(0, 0, 0.034), FRONT, 0.17, 0.02)
	k.box(Vector3(0.964, 0.04, 1.0), WALNUT, Vector3(0, 0, 0.07), FRONT, 0.14, 0.014)
	for i: int in 5:
		k.box(Vector3(0.88, 0.102, 0.105), BISCUIT, Vector3(0, 0.37 - i * 0.184, 0.109), Vector3(-18, 0, 0))
	for i: int in 3:
		var side: int = i - 1
		var tip := Vector3(side * 0.283, 0.26 - absi(side) * 0.155, 0.205)
		var knot := Vector3(side * 0.038, -0.21, 0.175)
		k.tube([Vector3(-0.05 + side * 0.054, -0.32, 0.08), knot, tip], 0.021, MOSS)
		k.leaf(0.255, 0.146, SAGE, knot, Vector3(0, 0, i * 68 + 22))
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


# --- Test Yard -----------------------------------------------------------------------

## Like JoinedParts, replace the construction meshes with one matte batch. Keep
## the groups as anchors, the signs, all the solids and the oven's glowing window.
static func yard_prop(root: Node3D, apart: Array[Node3D]) -> MeshInstance3D:
	var draw: Callable
	match String(root.name):
		"MachineHeap":
			draw = _heap.bind(root)
		"CloudOven":
			draw = _oven
		"DipBaths":
			draw = _baths.bind(root)
		"plan_umbrella", "plan_ladder", "plan_silence":
			draw = _plan.bind(root)
		_:
			return JoinedParts.solid(root, apart)
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if part not in apart:
			part.free()
	var joined: MeshInstance3D = RoundKit.node(root, "Solid", "maybe_yard_" + String(root.name), draw)
	joined.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return joined


static func _heap(k: RoundKit, root: Node3D) -> void:
	k.frame = (root.get_node("Boiler") as Node3D).transform
	_boiler(k)
	k.frame = (root.get_node("Robot") as Node3D).transform
	_stranded(k)
	k.frame = (root.get_node("Gears") as Node3D).transform
	_gears(k)


## A patched pressure tank on two saddles. The relief pipe has sprung open.
static func _boiler(k: RoundKit) -> void:
	var along := Vector3(0, 0, -90)
	k.lathe([Vector2(0, -1.18), Vector2(0.37, -1.14), Vector2(0.59, -1.04),
		Vector2(0.67, -0.88), Vector2(0.69, -0.74), Vector2(0.67, -0.69),
		Vector2(0.67, 0.69), Vector2(0.69, 0.74), Vector2(0.67, 0.88),
		Vector2(0.58, 1.04), Vector2(0.36, 1.14), Vector2(0, 1.18)],
		[OAK, BISCUIT, OAK, WALNUT, RUSSET, CLAY, RUSSET, WALNUT, OAK, BISCUIT, OAK],
		Vector3(0, 0.76, 0), along, 16)
	for x: float in [-0.76, 0.76]:
		k.box(Vector3(0.28, 0.32, 1.04), WALNUT, Vector3(x, 0.126, 0), Vector3.ZERO, 0.092, 0.05)
		k.ring(0.661, 0.037, PAPER, Vector3(x, 0.76, 0), along, 16)
	for i: int in 5:
		var a: float = -0.64 + 0.32 * i
		k.ball(Vector3.ONE * 0.086, BISCUIT, Vector3(0.86, 0.76 + 0.657 * sin(a), 0.657 * cos(a)), Vector3.ZERO, 5)
	k.lathe([Vector2(0.22, 0), Vector2(0.17, 0.13), Vector2(0.125, 0.16), Vector2(0.125, 0.32),
		Vector2(0.235, 0.4), Vector2(0.218, 0.46), Vector2(0.156, 0.445), Vector2(0, 0.32)],
		[WALNUT, BISCUIT, RUSSET, OAK, BISCUIT, WALNUT, INK], Vector3(-0.37, 1.34, 0), Vector3(0, 0, 18), 10)
	# A leather patch sewn right round the curve of the tank.
	var rows: Array[PackedVector3Array] = []
	for i: int in 6:
		var a: float = 0.24 + i * 0.14
		var row := PackedVector3Array()
		for x: float in [-0.14, 0.38]:
			var r: float = 0.643 if i in [0, 5] else 0.679
			var p := Vector3(x + a * 0.12, 0.76 + r * sin(a), r * cos(a))
			row.append(p)
			if i > 0 and i < 5:
				k.rod(p - Vector3.RIGHT * 0.042, p + Vector3.RIGHT * 0.042, 0.026, CREAM, 5)
		rows.append(row)
	k.skin_from(rows, [PLUM], Vector3(0, 0.76, 0))


## Sitting out the next test. One eye still works and the key is bent.
static func _stranded(k: RoundKit) -> void:
	var seat: Transform3D = k.frame
	k.ball(Vector3(0.89, 0.9, 0.82), PLUM, Vector3(0, 0.414, -0.12), Vector3.ZERO, 12)
	k.can(0.239, 0.221, 0.105, WALNUT, Vector3(0, 0.46, 0.20), FRONT, 12)
	k.can(0.177, 0.177, 0.043, PAPER, Vector3(0, 0.46, 0.29), FRONT, 10)
	k.rod(Vector3(0, 0.46, 0.338), Vector3(-0.11, 0.52, 0.338), 0.018, CLAY)
	k.ball(Vector3.ONE * 0.075, INK, Vector3(0, 0.46, 0.338), Vector3.ZERO, 6)
	for side: float in [-1.0, 1.0]:
		var x: float = side * 0.237
		k.box(Vector3(0.35, 0.13, 0.48), WALNUT, Vector3(x, 0.029, 0.28), Vector3.ZERO, 0.112, 0.047)
		k.ball(Vector3(0.348, 0.316, 0.49), CLAY, Vector3(x, 0.152, 0.277), Vector3.ZERO, 8)
		k.rod(Vector3(x - 0.097, 0.294, 0.272), Vector3(x + 0.097, 0.294, 0.272), 0.025, PAPER, 6)
		k.tube([Vector3(side * 0.34, 0.653, -0.10), Vector3(side * 0.487, 0.48, 0.006),
			Vector3(side * 0.469, 0.32, 0.135)], 0.092, SLATE)
		k.ball(Vector3(0.207, 0.23, 0.25), BISCUIT, Vector3(side * 0.479, 0.286, 0.16), Vector3.ZERO, 8)
	k.ring(0.31, 0.087, SAGE, Vector3(0, 0.81, -0.079), Vector3.ZERO, 12)
	k.frame = seat * RoundKit.pose(Vector3(0.012, 1.255, -0.038), Vector3(-8, 4, -9))
	k.ball(Vector3(1.10, 0.97, 0.99), PAPER, Vector3.ZERO, Vector3.ZERO, 14)
	k.ball(Vector3(0.985, 0.735, 0.49), SLATE, Vector3(0, -0.003, 0.278), Vector3.ZERO, 12)
	k.ball(Vector3(0.902, 0.65, 0.41), INK, Vector3(0, 0, 0.333), Vector3.ZERO, 12)
	k.ball(Vector3(0.16, 0.21, 0.082), CREAM, Vector3(-0.182, 0.043, 0.51), Vector3.ZERO, 9)
	k.ball(Vector3(0.081, 0.113, 0.04), SLATE, Vector3(-0.156, 0.02, 0.547), Vector3.ZERO, 7)
	k.tube([Vector3(0.105, 0.008, 0.527), Vector3(0.184, 0.047, 0.516), Vector3(0.263, 0.011, 0.49)], 0.024, CREAM)
	k.tube([Vector3(-0.063, -0.087, 0.523), Vector3(0, -0.123, 0.514), Vector3(0.073, -0.082, 0.519)], 0.018, ROSE)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.122, 0.08, 0.06), ROSE, Vector3(side * 0.257, -0.092, 0.483), Vector3.ZERO, 7)
	k.tube([Vector3(0, 0.42, 0), Vector3(0, 0.55, 0), Vector3(0.124, 0.636, 0)], 0.041, OAK)
	for x: float in [0.085, 0.266]:
		k.ring(0.099, 0.033, CLAY, Vector3(x, 0.67, 0), FRONT, 9)


## Each wheel has a single toothed outline. One tooth has worn away.
static func _gears(k: RoundKit) -> void:
	var bottom: float = -CrawlGround.RELIEF_M
	for gear: int in 3:
		var radius: float = 0.79 - 0.145 * gear
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(0, 0), Vector2(0.94, 0), Vector2(1, 0.048),
				Vector2(1, 0.224), Vector2(0.94, 0.27), Vector2(0, 0.27)]:
			var row := PackedVector3Array()
			for i: int in 32:
				var way: float = i * TAU / 32.0 + gear * 0.39
				var tooth: bool = i % 4 in [1, 2] and not (gear == 2 and i < 4)
				var r: float = (radius if tooth else radius * 0.796) * step.x
				row.append(Vector3(cos(way) * r, bottom + step.y, sin(way) * r))
			rows.append(row)
		var tint: Color = [OAK, SLATE, CLAY][gear]
		k.skin(rows, [WALNUT, tint.darkened(0.22), tint, tint.lightened(0.17), tint])
		bottom += 0.261
	k.can(0.245, 0.2, 0.13, WALNUT, Vector3(0, bottom, 0), Vector3.ZERO, 10)
	k.rod(Vector3(0.055, 0.81, 0.05), Vector3(0.144, 1.55, 0.044), 0.048, OAK)
	# The old sign's ink is at z = 0.16.
	k.frame *= RoundKit.pose(Vector3(0.14, 1.42, 0.089), Vector3(0, 0, -6))
	k.box(Vector3(1.17, 0.084, 0.53), WALNUT, Vector3.ZERO, FRONT, 0.112, 0.026)
	k.box(Vector3(1.1, 0.04, 0.46), CREAM, Vector3(0, 0, 0.042), FRONT, 0.09, 0.013)


## A worried little baker. The opening keeps the original luminous disc,
## radius 0.52 at z = 1.17. The same mast takes the storm's own string.
static func _oven(k: RoundKit) -> void:
	k.lathe([Vector2(0, -0.036), Vector2(0.98, -0.036), Vector2(1.12, 0.068), Vector2(1.17, 0.22),
		Vector2(1.14, 0.325), Vector2(1.07, 0.37), Vector2(1.074, 0.51), Vector2(1.128, 1.02),
		Vector2(1.09, 1.44), Vector2(1.03, 1.69), Vector2(0.89, 1.92), Vector2(0.61, 2.084),
		Vector2(0.28, 2.154), Vector2(0, 2.158)],
		[WALNUT, WALNUT, RUSSET, CLAY, BISCUIT, OAK, CLAY, PAPER, CREAM, CREAM, PAPER, BISCUIT, BISCUIT],
		Vector3.ZERO, Vector3.ZERO, 20)
	# Bend the bezel back around the oven so even the side studs stay in its radius.
	var bezel: Array[PackedVector3Array] = []
	for lip: Vector2 in [Vector2(0.61, 0.99), Vector2(0.668, 1.112), Vector2(0.649, 1.138),
			Vector2(0.58, 1.152), Vector2(0.511, 1.15), Vector2(0.493, 1.09)]:
		var row := PackedVector3Array()
		for i: int in 20:
			var angle: float = TAU * i / 20
			var x: float = lip.x * cos(angle)
			row.append(Vector3(x, 0.95 + lip.x * sin(angle), sqrt(lip.y * lip.y - x * x)))
		bezel.append(row)
	k.skin(bezel, [WALNUT, RUSSET, OAK, WALNUT, INK])
	for side: float in [-1.0, 1.0]:
		# Wide anxious eyes, raised towards the cloud.
		var eye := Vector3(side * 0.273, 1.69, 0.982)
		k.ball(Vector3(0.222, 0.274, 0.132), INK, eye, Vector3(-19, 0, 0), 10)
		k.ball(Vector3.ONE * 0.075, CREAM, eye + Vector3(0.033, 0.067, 0.038), Vector3.ZERO, 6)
		k.tube([Vector3(side * 0.121, 1.927, 0.848), Vector3(side * 0.24, 1.923, 0.83),
			Vector3(side * 0.371, 1.844, 0.83)], 0.045, RUSSET, 7, 0.72)
		k.ball(Vector3(0.222, 0.095, 0.081), ROSE, Vector3(side * 0.518, 1.51, 0.924), Vector3(0, side * 30, 0), 8)
		for step: int in 3:
			var a: float = 0.52 + step * 0.52
			var x: float = side * 0.584 * sin(a)
			k.ball(Vector3.ONE * 0.074, BISCUIT, Vector3(x, 0.95 + 0.584 * cos(a), sqrt(1.142 * 1.142 - x * x)), Vector3.ZERO, 6)
	k.lathe([Vector2(0.24, 0), Vector2(0.174, 0.18), Vector2(0.16, 0.41), Vector2(0.2, 0.43),
		Vector2(0.19, 0.53), Vector2(0.128, 0.545), Vector2(0.126, 0.46), Vector2(0, 0.43)],
		[RUSSET, CLAY, WALNUT, CLAY, BISCUIT, WALNUT, INK], Vector3(0.55, 1.969, -0.4), Vector3(0, 0, -9), 12)
	k.tube([Vector3(-0.68, 0.69, -0.67), Vector3(-0.76, 2.62, -0.7),
		Vector3(-0.814, 3.8, -0.78)], 0.079, WALNUT, 8)
	k.rod(Vector3(-0.872, 3.8, -0.84), Vector3(0.036, 3.8, 0.037), 0.067, OAK)
	k.rod(Vector3(-0.8, 3.33, -0.76), Vector3(-0.39, 3.8, -0.374), 0.047, BISCUIT)
	k.can(0.108, 0.103, 0.125, CLAY, Vector3(-0.814, 3.748, -0.78), Vector3.ZERO, 8)
	k.ball(Vector3(0.18, 0.145, 0.18), PAPER, Vector3(0, 3.794, 0), Vector3.ZERO, 8)


static func _baths(k: RoundKit, root: Node3D) -> void:
	for hot: bool in [false, true]:
		var tub := root.get_node("HotTub" if hot else "WarmTub") as Node3D
		k.frame = tub.transform
		_tub(k, hot)
	k.frame = (root.get_node("Rack") as Node3D).transform
	_samples(k)


## One tub has a sleepy smile. Its overheated neighbor has a round gasp
## and bubbles round the edge, leaving the center free for the dip test.
static func _tub(k: RoundKit, hot: bool) -> void:
	var enamel: Color = CLAY if hot else SAGE
	var base: Color = RUSSET if hot else MOSS
	k.lathe([Vector2(0, -0.036), Vector2(0.54, -0.036), Vector2(0.65, 0.09), Vector2(0.63, 0.151),
		Vector2(0.787, 0.25), Vector2(0.866, 0.46), Vector2(0.904, 0.715), Vector2(0.976, 0.763),
		Vector2(0.97, 0.867), Vector2(0.91, 0.915), Vector2(0.828, 0.896), Vector2(0.805, 0.811), Vector2(0, 0.8)],
		[WALNUT, WALNUT, BISCUIT, base, enamel, enamel, base, PAPER, CREAM, CREAM, BISCUIT, SKY],
		Vector3.ZERO, Vector3.ZERO, 18)
	k.ring(0.688, 0.022, CREAM, Vector3(0, 0.815, 0), Vector3.ZERO, 16, RoundKit.MATTE, 0.58)
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(0.225 * side, 0.543, 0.833)
		k.ball(Vector3(0.133, 0.167, 0.099), INK, eye, Vector3.ZERO, 8)
		k.ball(Vector3.ONE * 0.05, CREAM, eye + Vector3(0.015, 0.039, 0.035), Vector3.ZERO, 6)
		k.ball(Vector3(0.144, 0.079, 0.085), ROSE, Vector3(0.359 * side, 0.426, 0.751), Vector3(0, side * 25, 0), 7)
	if hot:
		k.ball(Vector3(0.14, 0.159, 0.092), INK, Vector3(0, 0.379, 0.837), Vector3.ZERO, 8)
		for i: int in 5:
			var angle: float = 0.42 + i * 1.29
			k.ball(Vector3.ONE * (0.084 + 0.042 * (i % 3)), CREAM, Vector3(0.57 * cos(angle), 0.813, 0.57 * sin(angle)), Vector3.ZERO, 7)
	else:
		k.tube([Vector3(-0.136, 0.426, 0.839), Vector3(0, 0.371, 0.829), Vector3(0.136, 0.426, 0.839)], 0.029, INK)
	k.rod(Vector3(0, 0.78, -0.849), Vector3(0, 1.78, -0.849), 0.066, WALNUT)
	# Both word plates lean with their original labels. Faces stop 9 mm behind the type.
	k.frame *= RoundKit.pose(Vector3(0, 1.62, -0.8), Vector3(0, 0, -4 if hot else 5))
	k.box(Vector3(1.115, 0.028, 0.515), base, Vector3(0, 0, 0.018), FRONT, 0.17, 0.009)
	k.box(Vector3(1.1, 0.018, 0.46), CREAM, Vector3(0, 0, 0.032), FRONT, 0.15, 0.007)


## Two shelves of dip samples in corked bottles with different fill levels.
static func _samples(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.109, 1.308, 0.432), OAK, Vector3(side * 0.42, 0.618, 0), Vector3.ZERO, 0.05, 0.028)
	for shelf: int in 2:
		var y: float = 0.45 + 0.5 * shelf
		k.box(Vector3(0.84, 0.077, 0.448), WALNUT, Vector3(0, y, 0))
		k.rod(Vector3(-0.414, y + 0.111, 0.183), Vector3(0.414, y + 0.111, 0.183), 0.025, BISCUIT)
		for i: int in 3:
			var sample: Color = [SLATE, PLUM, MOSS, CLAY, SKY, SAGE][shelf * 3 + i]
			var fill: float = 0.084 + 0.036 * ((i + shelf) % 3)
			k.lathe([Vector2(0, 0), Vector2(0.092, 0), Vector2(0.097, fill), Vector2(0.096, 0.184),
				Vector2(0.056, 0.225), Vector2(0.061, 0.265), Vector2(0.047, 0.265),
				Vector2(0.053, 0.31), Vector2(0, 0.31)], [INK, sample, PAPER, CREAM, SKY, PAPER, OAK, BISCUIT],
				Vector3((i - 1) * 0.247, y + 0.036, 0.041), Vector3.ZERO, 8)


## A row of working sketches in relief. The three existing captions are 30 mm
## out from the paper's center plane. The stamps sit 90 mm out.
static func _plan(k: RoundKit, root: Node3D) -> void:
	var id: String = String(root.name)
	var cell: Vector2i = MaybeYard.CELLS[id]
	var beam: Vector3 = MaybeYardRoom._roof_at(WalkArea.get_area(MaybeYard.ID), cell) + Vector3.DOWN * 0.14
	var hook: Vector3 = root.transform.affine_inverse() * beam
	k.box(Vector3(1.61, 0.071, 1.31), WALNUT, Vector3(0, 1.45, -0.035), FRONT, 0.16, 0.022)
	k.box(Vector3(1.47, 0.032, 1.17), SLATE, Vector3(0, 1.45, 0.003), FRONT, 0.107, 0.012)
	for side: float in [-1.0, 1.0]:
		var peg := Vector3(side * 0.515, 2.048, 0)
		k.rod(peg, hook, 0.018, BISCUIT, 5)
		k.ball(Vector3(0.094, 0.087, 0.063), OAK, peg, Vector3.ZERO, 6)
		k.rod(Vector3(side * 0.668, 0.933, 0.024), Vector3(side * 0.668, 1.165, 0.024), 0.012, SKY, 5)
	match id:
		"plan_umbrella":
			_boot(k)
		"plan_ladder":
			k.rod(Vector3(-0.211, 1.24, 0.036), Vector3(-0.116, 1.934, 0.036), 0.037, CREAM)
			for i: int in 4:
				var rung := Vector3(-0.194 + 0.02 * i, 1.337 + 0.151 * i, 0.043)
				k.rod(rung, rung + Vector3.RIGHT * 0.262, 0.026, PAPER)
			# The two left prints that rejected it.
			for i: int in 2:
				var sole := Vector3(-0.51 + 0.124 * i, 1.416 + 0.255 * i, 0.036)
				k.ball(Vector3(0.127, 0.178, 0.054), ROSE, sole, Vector3(0, 0, 14), 7)
				k.ball(Vector3(0.092, 0.078, 0.049), ROSE, sole + Vector3(0.04, -0.141, 0), Vector3.ZERO, 6)
		"plan_silence":
			k.tube([Vector3(0.204, 1.475, 0.047), Vector3(0.196, 1.344, 0.046), Vector3(0.096, 1.285, 0.044)], 0.031, BISCUIT)
			k.box(Vector3(0.45, 0.051, 0.132), PAPER, Vector3(0.049, 1.488, 0.038), FRONT, 0.065, 0.012)
			k.ball(Vector3(0.182, 0.411, 0.082), CREAM, Vector3(-0.21, 1.503, 0.05), Vector3.ZERO, 9)
			for wave: int in 3:
				var x: float = -0.356 - wave * 0.103
				var high: float = 0.115 + wave * 0.078
				k.tube([Vector3(x, 1.5 - high, 0.032), Vector3(x - 0.054, 1.5, 0.032), Vector3(x, 1.5 + high, 0.032)], 0.019, SKY, 5)
	k.frame = RoundKit.pose(Vector3(0.4, 1.76, 0.05), Vector3(0, 0, 14))
	k.box(Vector3(0.52, 0.062, 0.286), CREAM, Vector3.ZERO, FRONT, 0.062, 0.014)


static func _boot(k: RoundKit) -> void:
	k.box(Vector3(0.48, 0.046, 0.103), BISCUIT, Vector3(-0.101, 1.286, 0.038), FRONT, 0.05, 0.013)
	k.ball(Vector3(0.328, 0.174, 0.084), CREAM, Vector3(-0.034, 1.38, 0.05), Vector3.ZERO, 8)
	k.box(Vector3(0.193, 0.067, 0.248), PAPER, Vector3(-0.235, 1.41, 0.049), FRONT, 0.06, 0.014)
	k.tube([Vector3(-0.184, 1.436, 0.069), Vector3(-0.251, 1.495, 0.071), Vector3(-0.251, 1.852, 0.053)], 0.022, OAK)
	for i: int in 3:
		k.ball(Vector3(0.28, 0.21 if i == 1 else 0.161, 0.088), ROSE if i == 1 else PAPER,
			Vector3(-0.245 + (i - 1) * 0.182, 1.811 if i == 1 else 1.784, 0.049), Vector3.ZERO, 8)
	k.ball(Vector3.ONE * 0.066, BISCUIT, Vector3(-0.245, 1.91, 0.049), Vector3.ZERO, 6)


## Little inverted thimbles hold up the kitchen bulbs. At x = 5.2 and 10.8
## the end ties run back to the long roof beam at z = -10.
static func lamp_holders(line: Node3D, area: WalkArea) -> void:
	RoundKit.node(line, "Thimbles", "maybe_thimble_sockets", func(k: RoundKit) -> void:
		for i: int in 9:
			var t: float = i / 8.0
			var at := Vector3(t * 5.6 - 2.8, 3.1 - 1.8 * t * (1.0 - t), 0)
			if i == 0 or i == 8:
				var cell := Vector2i(11 if i == 0 else 14, 1)
				var a: Vector3 = MaybeYardRoom._roof_at(area, cell)
				var b: Vector3 = MaybeYardRoom._roof_at(area, cell + Vector2i.RIGHT)
				var tie: Vector3 = a.lerp(b, (at.x + line.position.x - a.x) / WalkArea.CELL_M)
				k.rod(at, tie + Vector3.DOWN * 0.14 - line.position, 0.028, WALNUT)
				k.ball(Vector3.ONE * 0.119, CLAY, at, Vector3.ZERO, 7)
			else:
				k.lathe([Vector2(0, -0.052), Vector2(0.069, -0.052), Vector2(0.071, -0.031),
					Vector2(0.061, -0.027), Vector2(0.047, 0.024), Vector2(0, 0.032)],
					[WALNUT, PAPER, OAK, CLAY if i % 2 == 1 else MOSS, BISCUIT], at, Vector3.ZERO, 8))
