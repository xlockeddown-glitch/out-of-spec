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
const PINE := Color("#4d674d")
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
	for i: int in 4:
		var angle: float = i * PI * 0.5
		var tip := Vector3(cos(angle), 0, sin(angle)) * radius
		k.tube([at, at + tip], radius * 0.32, tint, 6, 0.08)


static func _entrance(k: RoundKit) -> void:
	# A dark recess under the roll, with a corded lip and two leather keepers.
	k.box(Vector3(0.89, 0.06, 0.94), INK, Vector3(0, 0.51, 0.894), Vector3(90, 0, 0), 0.41)
	k.tube(RoundKit.curve([Vector3(-0.44, 0.08, 0.926), Vector3(-0.44, 0.53, 0.926),
			Vector3(-0.32, 0.84, 0.926), Vector3(0, 0.968, 0.926), Vector3(0.32, 0.84, 0.926),
			Vector3(0.44, 0.53, 0.926), Vector3(0.44, 0.08, 0.926)], 4), 0.038, TWINE, 8)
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
	k.can(0.088, 0.093, 0.47, CLAY, Vector3(-0.235, 0.105, 0.702), Vector3(0, 0, -90))
	for x: float in [-0.13, 0.13]:
		k.can(0.098, 0.098, 0.047, HIDE, Vector3(x, 0.105, 0.702), Vector3(0, 0, -90), 10)
	for x: float in [-0.225, 0.225]:
		k.rod(Vector3(x, 0.071, -0.37), Vector3(x, 0.071, 0.68), 0.014, OAT)


static func stove(parent: Node3D, heat: Material) -> void:
	RoundKit.node(parent, "Stove", "far_stove", _stove, Vector3(-1.25, 0.25, 0.9))
	var plate := RoundKit.node(parent, "Hotplate", "far_heat", _hotplate, Vector3(-1.25, 0.52, 0.9))
	plate.material_override = heat


static func _hotplate(k: RoundKit) -> void:
	k.can(0.14, 0.14, 0.05, OAT, Vector3.DOWN * 0.025)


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
	k.can(0.068, 0.052, 0.04, PLUM, Vector3(0, 0.24, 0.187), Vector3(90, 0, 0), 10)
	k.rod(Vector3(-0.023, 0.217, 0.23), Vector3(0.02, 0.26, 0.23), 0.01, OAT)
	# No firewood on Mars. The kettle sits directly on the glowing plate.
	k.lathe([Vector2(0, 0.54), Vector2(0.094, 0.54), Vector2(0.138, 0.57),
			Vector2(0.145, 0.63), Vector2(0.118, 0.686), Vector2(0.085, 0.708), Vector2(0, 0.708)],
			[PLUM, PINE, SAGE, SAGE, OAT, HIDE])
	k.can(0.095, 0.065, 0.026, PLUM, Vector3.UP * 0.704, Vector3.ZERO, 12)
	k.ball(Vector3(0.053, 0.042, 0.053), BRASS, Vector3.UP * 0.74, Vector3.ZERO, 8)
	k.tube(RoundKit.curve([Vector3(-0.126, 0.644, 0), Vector3(-0.145, 0.787, 0),
			Vector3(0, 0.844, 0), Vector3(0.145, 0.787, 0), Vector3(0.126, 0.644, 0)], 4), 0.018, PLUM)
	k.tube([Vector3(0, 0.602, 0.102), Vector3(0, 0.637, 0.171), Vector3(0, 0.714, 0.189)],
			0.052, SAGE, 10, 0.53)
	k.ring(0.026, 0.008, OAT, Vector3(0, 0.71, 0.188), Vector3(13, 0, 0), 10)
