class_name FarCampArt
extends RefCounted
## Equipment packed for a night away. Each piece keeps its own mounting point.

const PLUM := Color("#503752")
const INK := Color("#342838")
const CLAY := Color("#c56945")
const SUN := Color("#e59864")
const HIDE := Color("#804331")
const OAT := Color("#ffe4b4")
const TWINE := Color("#dcb180")
const SAGE := Color("#90a466")
const PINE := Color("#4d674e")
const TIN := Color("#b1b7b6")
const BRASS := Color("#d6a359")

# The two long-haul decks have a click area but no solid. Pitch the same fly low
# there, with the hem still seated on the mat and even the ridge below a metre.
const LOW_PITCH := 0.7
const BOW: Array[Vector2] = [
	Vector2(-0.81, 0.036), Vector2(-0.84, 0.15), Vector2(-0.78, 0.55),
	Vector2(-0.69, 0.85), Vector2(-0.31, 1.23), Vector2(-0.16, 1.32),
	Vector2(0, 1.35), Vector2(0.16, 1.32), Vector2(0.31, 1.23),
	Vector2(0.69, 0.85), Vector2(0.78, 0.55), Vector2(0.84, 0.15), Vector2(0.81, 0.036),
]


static func pitch(parent: Node3D, low: bool) -> void:
	var fly := RoundKit.node(parent, "Canvas", "far_low" if low else "far_fly", _tent.bind(low), Vector3.UP * 0.7)
	if low:
		fly.scale.y = LOW_PITCH
	RoundKit.node(parent, "Groundsheet", "far_mat", _mat, Vector3.UP * 0.02)
	RoundKit.node(parent, "Bedroll", "far_roll", _roll, Vector3(1.25, 0.07, 0))


## A closed run of bows, gathered just inside the two ends. Colour follows
## the cut of the panels all the way round, with a dark waterproof skirt.
static func _tent(k: RoundKit, low: bool) -> void:
	var drop: float = 0.036 + (0.7 - 0.036) / LOW_PITCH if low else 0.7
	k.frame = RoundKit.pose(Vector3.DOWN * drop)
	var rows: Array[PackedVector3Array] = []
	for z: float in [-0.90, -0.90, -0.88, -0.81, -0.48, 0.48, 0.81, 0.88, 0.90, 0.90]:
		var row := PackedVector3Array()
		var gather: float = 0.0 if rows.size() in [0, 9] else (0.94 if absf(z) > 0.89 else 1.0)
		for p: Vector2 in BOW:
			var y: float = p.y
			if absf(z) < 0.5 and y > 1.23:
				y -= 0.035
			row.append(Vector3(p.x * gather, lerpf(0.62, y, gather), z))
		rows.append(row)
	k.skin(rows, [HIDE, CLAY, SUN, SUN, OAT, OAT, OAT, OAT, SUN, SUN, CLAY, HIDE, HIDE],
			true, RoundKit.MATTE, false, false, true)
	for end: float in [-1.0, 1.0]:
		var tape: Array[Vector3] = []
		for p: Vector2 in BOW:
			tape.append(Vector3(p.x, p.y, end * 0.81))
		k.tube(tape, 0.032, OAT, 8)
		for side: float in [-1.0, 1.0]:
			var peg := Vector3(side * 0.935, 0.035, end * 1.005)
			var tie := Vector3(side * 0.69, 0.85, end * 0.81)
			k.can(0.03, 0.025, 0.15, PLUM, peg, Vector3.ZERO, 8)
			k.ball(Vector3(0.09, 0.046, 0.09), BRASS, peg + Vector3.UP * 0.14, Vector3.ZERO, 8)
			k.ball(Vector3(0.095, 0.10, 0.09), HIDE, tie, Vector3.ZERO, 8)
			k.rod(tie, peg + Vector3.UP * 0.11, 0.016, TWINE, 6)
	_entrance(k)
	var base := k.frame
	# Both slopes are cut at 45 degrees. Bram's skylight faces the repair.
	k.frame = base * RoundKit.pose(Vector3(0.50, 1.04, -0.15), Vector3(0, 0, -45))
	k.box(Vector3(0.36, 0.028, 0.40), SAGE, Vector3.UP * 0.007, Vector3.ZERO, 0.052)
	for side: float in [-1.0, 1.0]:
		for i: int in 4:
			var a: float = -0.13 + i * 0.073
			k.rod(Vector3(a, 0.026, side * 0.169), Vector3(a + 0.045, 0.026, side * 0.169), 0.009, OAT, 5)
			k.rod(Vector3(side * 0.15, 0.026, a), Vector3(side * 0.15, 0.026, a + 0.045), 0.009, OAT, 5)
	_star(k, Vector3.UP * 0.025, 0.094, OAT)
	k.frame = base * RoundKit.pose(Vector3(-0.50, 1.04, 0.12), Vector3(0, 0, 45))
	k.can(0.21, 0.19, 0.047, HIDE, Vector3.DOWN * 0.012)
	k.can(0.17, 0.17, 0.023, PLUM, Vector3.UP * 0.021)
	k.ring(0.177, 0.022, TWINE, Vector3.UP * 0.038)
	_star(k, Vector3(0.03, 0.048, -0.02), 0.08, OAT)
	_star(k, Vector3(-0.079, 0.048, 0.055), 0.035, SUN)


static func _star(k: RoundKit, at: Vector3, radius: float, tint: Color) -> void:
	var rim := PackedVector3Array()
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	for i: int in 8:
		var angle: float = i * PI * 0.25
		var length: float = radius if i % 2 == 0 else radius * 0.38
		rim.append(at + Vector3(cos(angle), 0, sin(angle)) * length)
		back.append(at + Vector3.DOWN * 0.01)
		front.append(at + Vector3.UP * 0.014)
	k.skin([back, rim, front], [tint], true, RoundKit.MATTE, false, false, false, true)


static func _entrance(k: RoundKit) -> void:
	# A dark recess under the roll, with a corded lip and two leather keepers.
	var arch: Array[Vector3] = [Vector3(-0.44, 0.054, 0.924), Vector3(-0.44, 0.53, 0.924),
			Vector3(-0.41, 0.70, 0.924), Vector3(-0.32, 0.84, 0.924), Vector3(-0.17, 0.936, 0.924),
			Vector3(0, 0.968, 0.924), Vector3(0.17, 0.936, 0.924), Vector3(0.32, 0.84, 0.924),
			Vector3(0.41, 0.70, 0.924), Vector3(0.44, 0.53, 0.924), Vector3(0.44, 0.054, 0.924)]
	var front := PackedVector3Array(arch)
	var back: PackedVector3Array = RoundKit.pose(Vector3.FORWARD * 0.05) * front
	k.skin([_cap(back), back, front, _cap(front)], [HIDE, HIDE, INK])
	k.tube(arch, 0.038, TWINE, 8)
	k.can(0.088, 0.096, 0.89, CLAY, Vector3(-0.445, 0.97, 0.949), Vector3(0, 0, -90))
	for x: float in [-0.295, 0.295]:
		k.can(0.104, 0.104, 0.084, HIDE, Vector3(x - 0.042, 0.97, 0.949), Vector3(0, 0, -90))
		k.ball(Vector3(0.047, 0.047, 0.029), BRASS, Vector3(x, 0.97, 1.048), Vector3.ZERO, 8)
	# A knitted draught stopper, ribbed like the cuffs of a suit.
	var ribs: Array[Vector2] = [Vector2(0, -0.47), Vector2(0.056, -0.45)]
	for i: int in 19:
		ribs.append(Vector2(0.077 if i % 2 == 0 else 0.07, -0.414 + 0.046 * i))
	ribs.append(Vector2(0.056, 0.45))
	ribs.append(Vector2(0, 0.47))
	k.lathe(ribs, [PINE, SAGE, SAGE, OAT, OAT, SAGE], Vector3(0, 0.11, 0.997), Vector3(0, 0, -90), 12)
	_mug(k, Vector3(-0.66, 0.036, 0.991))


static func _mug(k: RoundKit, at: Vector3) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.065, 0), Vector2(0.08, 0.024), Vector2(0.085, 0.157),
			Vector2(0.074, 0.165), Vector2(0.07, 0.118), Vector2(0, 0.118)],
			[PLUM, TIN, TIN, OAT, PLUM, HIDE], at, Vector3.ZERO, 12)
	k.tube(RoundKit.curve([at + Vector3(-0.073, 0.125, 0), at + Vector3(-0.135, 0.119, 0),
			at + Vector3(-0.137, 0.06, 0), at + Vector3(-0.074, 0.04, 0)], 3), 0.014, PLUM)


static func _mat(k: RoundKit) -> void:
	k.box(Vector3(1.99, 0.04, 2.2), PLUM, Vector3.ZERO, Vector3.ZERO, 0.085)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(-0.91, 0.02, side * 1.075), Vector3(0.91, 0.02, side * 1.075), 0.012, SUN)
		for i: int in 16:
			var x: float = -0.83 + i * 0.11
			k.rod(Vector3(x, 0.025, side * 1.041), Vector3(x + 0.05, 0.025, side * 1.041), 0.008, OAT, 5)


static func _roll(k: RoundKit) -> void:
	k.box(Vector3(0.48, 0.118, 1.58), PINE, Vector3.DOWN * 0.011, Vector3.ZERO, 0.115)
	k.box(Vector3(0.44, 0.14, 0.34), OAT, Vector3(0, 0.096, -0.59), Vector3.ZERO, 0.115, 0.063)
	# Quilted baffles and the turned-down end, with the last tuck left loose.
	for i: int in 6:
		var z: float = -0.385 + i * 0.206
		k.box(Vector3(0.46, 0.135, 0.228), SAGE if i != 0 else TWINE, Vector3(0, 0.086, z),
				Vector3.ZERO, 0.088, 0.062)
	k.can(0.088, 0.093, 0.47, CLAY, Vector3(-0.235, 0.105, 0.695), Vector3(0, 0, -90))
	for x: float in [-0.13, 0.13]:
		k.can(0.098, 0.098, 0.047, HIDE, Vector3(x, 0.105, 0.695), Vector3(0, 0, -90), 10)
	for x: float in [-0.225, 0.225]:
		k.rod(Vector3(x, 0.071, -0.37), Vector3(x, 0.071, 0.68), 0.014, OAT)


static func stove(parent: Node3D, heat: Material) -> void:
	RoundKit.node(parent, "Stove", "far_stove", _stove, Vector3(-1.25, 0.25, 0.9))
	var plate := RoundKit.node(parent, "Hotplate", "far_heat", _hotplate, Vector3(-1.25, 0.52, 0.9))
	plate.material_override = heat


static func _hotplate(k: RoundKit) -> void:
	k.can(0.19, 0.19, 0.05, OAT, Vector3.DOWN * 0.025)


static func _stove(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3.DOWN * 0.25)
	for i: int in 3:
		var angle: float = TAU * i / 3.0
		k.can(0.046, 0.032, 0.102, INK, Vector3(cos(angle), 0, sin(angle)) * 0.15, Vector3.ZERO, 8)
	k.lathe([Vector2(0, 0.074), Vector2(0.15, 0.074), Vector2(0.195, 0.106),
			Vector2(0.211, 0.16), Vector2(0.20, 0.39), Vector2(0.164, 0.45),
			Vector2(0.217, 0.47), Vector2(0.212, 0.503), Vector2(0, 0.503)],
			[INK, PLUM, HIDE, CLAY, SUN, INK, PLUM, INK])
	k.ring(0.20, 0.013, TWINE, Vector3.UP * 0.372)
	k.can(0.068, 0.052, 0.04, PLUM, Vector3(0, 0.24, 0.168), Vector3(90, 0, 0), 10)
	k.rod(Vector3(-0.023, 0.217, 0.207), Vector3(0.02, 0.26, 0.207), 0.01, OAT)
	# No firewood on Mars. The kettle sits directly on the glowing plate.
	k.lathe([Vector2(0, 0.54), Vector2(0.094, 0.54), Vector2(0.138, 0.57),
			Vector2(0.145, 0.63), Vector2(0.118, 0.686), Vector2(0.085, 0.708), Vector2(0, 0.708)],
			[PLUM, PINE, SAGE, SAGE, OAT, HIDE])
	k.can(0.095, 0.065, 0.026, PLUM, Vector3.UP * 0.704, Vector3.ZERO, 12)
	k.ball(Vector3(0.053, 0.042, 0.053), BRASS, Vector3.UP * 0.74, Vector3.ZERO, 8)
	k.tube(RoundKit.curve([Vector3(-0.126, 0.644, 0), Vector3(-0.145, 0.787, 0),
			Vector3(0, 0.844, 0), Vector3(0.145, 0.787, 0), Vector3(0.126, 0.644, 0)], 4), 0.018, PLUM)
	k.tube([Vector3(0, 0.602, 0.102), Vector3(0, 0.637, 0.164), Vector3(0, 0.714, 0.181)],
			0.052, SAGE, 10, 0.53)
	k.ring(0.026, 0.008, OAT, Vector3(0, 0.71, 0.18), Vector3(13, 0, 0), 10)


## Keep the local material and mount on each cap and footplate.
static func trim(size: Vector3) -> ArrayMesh:
	return RoundKit.made("far_trim" + str(size), _trim.bind(size))


static func _trim(k: RoundKit, size: Vector3) -> void:
	k.box(size, Color.WHITE, Vector3.ZERO, Vector3.ZERO, 0.076, size.y * 0.39)


## The farm keeps four fittings per post and two separately pinned sheets.
## The cave signs use the same joinery, with a level seat for their local caps.
static func board(parent: Node3D, farm: bool) -> void:
	for side: int in [-1, 1]:
		var post := RoundKit.node(parent, "WestPost" if side < 0 else "EastPost", "far_post", _post,
				Vector3(0.82 * side, 0.8, 0))
		RoundKit.node(post, "Boot", "far_boot", _boot, Vector3.DOWN * 0.8)
		for y: float in [-0.56, -0.24, 0.74]:
			var pencil: bool = side > 0 and y == -0.24
			RoundKit.node(post, "Ferrule" + str(post.get_child_count()), "far_pencil" if pencil else "far_band",
					_band.bind(pencil), Vector3.UP * y)
	RoundKit.node(parent, "Pinboard", "far_board", _backing, Vector3.UP * 1.12)
	RoundKit.node(parent, "RainHood", "far_hood" if farm else "far_eaves", _roof.bind(farm), Vector3.UP * 1.66)
	for side: int in [-1, 1]:
		var stars: bool = side < 0
		var at := Vector3(-0.4, 1.25, 0.075) if stars else Vector3(0.35, 0.95, 0.075)
		if farm:
			at = Vector3(side * 0.37, 1.12 - side * 0.075, 0.115)
		var sheet := RoundKit.node(parent, "StarMap" if stars else "WindLog", "far_note_%s_%s" % [stars, farm],
				_paper.bind(stars, farm), at)
		sheet.rotation.z = side * 0.11


static func _post(k: RoundKit) -> void:
	k.box(Vector3(0.1558, 1.6, 0.1558), TWINE, Vector3.UP * 0.016, Vector3.ZERO, 0.064, 0.02)


static func _boot(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0.012), Vector2(0.115, 0), Vector2(0.139, 0.022), Vector2(0.139, 0.086),
			Vector2(0.117, 0.103), Vector2(0.11, 0.19), Vector2(0.092, 0.224), Vector2(0, 0.224)],
			[INK, PLUM, PLUM, HIDE, CLAY, SUN, HIDE], Vector3.ZERO, Vector3.ZERO, 12)


static func _band(k: RoundKit, pencil: bool) -> void:
	k.can(0.102, 0.098, 0.073, HIDE, Vector3.DOWN * 0.036, Vector3.ZERO, 12)
	k.ring(0.097, 0.014, BRASS, Vector3.ZERO, Vector3.ZERO, 12)
	k.ball(Vector3(0.043, 0.043, 0.026), OAT, Vector3.BACK * 0.109, Vector3.ZERO, 8)
	if pencil:
		# A brass arm holds the wind log pencil clear of the boot.
		var hook := Vector3(-0.21, 0, 0.085)
		var eraser := hook + Vector3.DOWN * 0.10
		k.rod(Vector3(-0.065, 0, 0.064), hook, 0.017, BRASS)
		k.ball(Vector3.ONE * 0.052, BRASS, hook, Vector3.ZERO, 8)
		k.rod(hook, eraser + Vector3.DOWN * 0.002, 0.012, TWINE, 6)
		k.lathe([Vector2.ZERO, Vector2(0.029, 0.072), Vector2(0.03, 0.33),
				Vector2(0.035, 0.345), Vector2(0.033, 0.39), Vector2(0, 0.394)],
				[OAT, SAGE, BRASS, CLAY, HIDE], eraser + Vector3.DOWN * 0.394, Vector3.ZERO, 8)


static func _backing(k: RoundKit) -> void:
	k.box(Vector3(1.94, 0.15, 1.04), HIDE, Vector3.FORWARD * 0.015, Vector3(90, 0, 0), 0.135, 0.032)
	# Recessed plum felt between the two rolled edges. Four worn brass studs.
	k.box(Vector3(1.58, 0.033, 0.90), PLUM, Vector3.BACK * 0.0735, Vector3(90, 0, 0), 0.074)
	for y: float in [-0.46, 0.46]:
		k.rod(Vector3(-0.83, y, 0.058), Vector3(0.83, y, 0.058), 0.032, SUN, 10)
		for x: float in [-0.839, 0.839]:
			k.ball(Vector3(0.083, 0.083, 0.044), BRASS, Vector3(x, y, 0.066), Vector3.ZERO, 8)


## The crown follows a bow on the farm. In the caves a flat ridge takes
## the snow, salt, timber or pipe, just above the rounded tile noses.
static func _roof(k: RoundKit, farm: bool) -> void:
	var half: float = 1.06 if farm else 0.97
	var rows: Array[PackedVector3Array] = []
	var colors: Array[Color] = []
	for i: int in range(-16, 17):
		var t: float = i / 16.0
		var x: float = t * half
		var y: float = 0.21 * (1.0 - t * t) if farm else 0.0
		var top: float = 0.105 if farm else 0.068
		var edge: float = 0.014 if i % 4 == 0 and absi(i) != 16 else 0.0
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.084, -0.09), Vector2(-0.105, -0.034), Vector2(-0.07, top - 0.014),
				Vector2(0, top), Vector2(0.075, top - 0.025), Vector2(0.105, -0.042),
				Vector2(0.09, -0.087), Vector2(0.035, -0.105)] as Array[Vector2]:
			row.append(Vector3(x, y + p.y + (edge if p.y < 0 else 0.0), p.x))
		if i == -16:
			rows.append(_cap(row))
			colors.append(HIDE)
		rows.append(row)
		colors.append(CLAY if posmod(i, 8) < 4 else SUN)
		if i == 16:
			rows.append(_cap(row))
	k.skin(rows, colors)
	# The apron fills the space between the bowed hood and the flat panel.
	if farm:
		k.box(Vector3(1.77, 0.227, 0.149), HIDE, Vector3.UP * 0.013, Vector3.ZERO, 0.064)
		k.rod(Vector3(-0.67, 0.01, 0.072), Vector3(0.67, 0.01, 0.072), 0.018, TWINE)


static func _cap(row: PackedVector3Array) -> PackedVector3Array:
	var centre := Vector3.ZERO
	for p: Vector3 in row:
		centre += p
	var cap := PackedVector3Array()
	cap.resize(row.size())
	cap.fill(centre / row.size())
	return cap


## Two little field drawings instead of writing. The edges curl away from
## the board at the bottom, but the back of each sheet bites into the felt.
static func _paper(k: RoundKit, stars: bool, farm: bool) -> void:
	k.frame = RoundKit.pose(Vector3.BACK * (-0.03 if farm else 0.01))
	k.box(Vector3(0.55, 0.027, 0.587), OAT, Vector3.ZERO, Vector3(90, 0, 0), 0.045)
	k.can(0.031, 0.031, 0.481, TWINE, Vector3(-0.24, -0.276, 0.018), Vector3(0, 0, -90), 10)
	k.ball(Vector3(0.098, 0.098, 0.054), CLAY if stars else PINE, Vector3(0, 0.228, 0.023), Vector3.ZERO, 10)
	k.ball(Vector3(0.03, 0.03, 0.016), OAT, Vector3(-0.014, 0.246, 0.044), Vector3.ZERO, 8)
	if stars:
		k.frame = k.frame * RoundKit.pose(Vector3.BACK * 0.017, Vector3(90, 0, 0))
		_star(k, Vector3(-0.088, 0, -0.049), 0.103, CLAY)
		_star(k, Vector3(0.105, 0, 0.012), 0.068, PLUM)
		_star(k, Vector3(0.016, 0, 0.129), 0.052, PLUM)
	else:
		# Vance's gusts trail off towards dawn.
		for i: int in 3:
			var y: float = 0.076 - 0.107 * i
			var x: float = 0.131 - 0.066 * i
			k.tube(RoundKit.curve([Vector3(-0.19, y, 0.018), Vector3(-0.082, y + 0.019, 0.018),
					Vector3(x, y, 0.018), Vector3(x + 0.04, y + 0.036, 0.018),
					Vector3(x + 0.01, y + 0.061, 0.018)], 3), 0.014, PINE, 6, 0.72)


## The way down on foot: a round lid of bowed slats in a soft rim, propped a hand's
## width open on its hinge, with a rope pull.
static func hatch(parent: Node3D, at: Vector3) -> void:
	RoundKit.node(parent, "CrawlCover", "far_hatch", _hatch, at)


static func _hatch(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.93, 0), Vector2(0.97, 0.05), Vector2(0.93, 0.12), Vector2(0.84, 0.15),
			Vector2(0.76, 0.12), Vector2(0.73, 0.05), Vector2(0, 0.05)], [PLUM, HIDE, CLAY, SUN, OAT, HIDE, INK],
			Vector3.ZERO, Vector3.ZERO, 28)
	for i: int in 8:
		var a: float = TAU * (i + 0.5) / 8
		k.ball(Vector3(0.09, 0.05, 0.09), BRASS, Vector3(cos(a) * 0.87, 0.148, sin(a) * 0.87), Vector3.ZERO, 8)
	k.frame = RoundKit.pose(Vector3(0, 0.11, -0.7), Vector3(-9, 0, 0))
	for i: int in 5:
		var x: float = (i - 2) * 0.27
		var half: float = sqrt(0.72 * 0.72 - x * x)
		k.box(Vector3(0.25, 0.08, half * 2), [CLAY, SUN, OAT, SUN, CLAY][i], Vector3(x, 0.04, 0.7), Vector3.ZERO, 0.07)
	for z: float in [0.36, 1.04]:
		k.box(Vector3(1.12, 0.06, 0.14), PLUM, Vector3(0, 0.095, z), Vector3.ZERO, 0.05)
	k.tube(RoundKit.curve([Vector3(-0.17, 0.12, 1.04), Vector3(-0.12, 0.25, 1.16), Vector3(0.12, 0.25, 1.16),
			Vector3(0.17, 0.12, 1.04)], 4), 0.033, TWINE, 7)
	k.frame = Transform3D.IDENTITY


## Three lugs for Orin's three lights. The empty socket is a hollow in
## one casting. Its lip and catches stay below the old pad's highest stud.
static func pad(parent: Node3D) -> void:
	RoundKit.node(parent, "BeaconSocket", "far_socket", _socket)


static func _socket(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2.ZERO, Vector2(0.68, 0), Vector2(0.74, 0.036),
			Vector2(0.75, 0.085), Vector2(0.72, 0.132), Vector2(0.65, 0.158),
			Vector2(0.52, 0.158), Vector2(0.461, 0.18), Vector2(0.42, 0.166),
			Vector2(0.388, 0.083), Vector2(0.35, 0.065), Vector2(0, 0.065)] as Array[Vector2]:
		var row := PackedVector3Array()
		for i: int in 36:
			var angle: float = TAU * i / 36
			var lobe: float = cos(3.0 * angle) * 0.063 if step.x >= 0.65 else 0.0
			row.append(Vector3((step.x + lobe) * cos(angle), step.y, (step.x + lobe) * sin(angle)))
		rows.append(row)
	k.skin(rows, [INK, PLUM, PLUM, HIDE, CLAY, SUN, OAT, TWINE, PLUM, INK, INK])
	k.ring(0.23, 0.02, SAGE, Vector3.UP * 0.074)
	for i: int in 3:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 120 * i, 0))
		k.box(Vector3(0.198, 0.068, 0.24), PLUM, Vector3(0.608, 0.155, 0), Vector3.ZERO, 0.073)
		k.can(0.051, 0.044, 0.035, BRASS, Vector3(0.62, 0.179, 0), Vector3.ZERO, 8)
		k.rod(Vector3(0.60, 0.212, 0), Vector3(0.64, 0.212, 0), 0.007, HIDE, 6)
		k.tube([Vector3(-0.565, 0.163, -0.082), Vector3(-0.508, 0.169, 0),
				Vector3(-0.565, 0.163, 0.082)], 0.021, OAT, 6)
		k.ball(Vector3(0.078, 0.027, 0.078), TWINE, Vector3(0.106, 0.069, 0), Vector3.ZERO, 8)
