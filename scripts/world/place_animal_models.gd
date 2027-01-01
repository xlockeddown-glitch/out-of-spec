extends RefCounted
## The station cat and the slipper hedgehog, and what belongs to them. Drawn like the moon animals: -Z is where they
## look, and one unit is about four hundredths of a meter. The brick tortoise is in brick_tortoise_models.gd.

const Moon: GDScript = preload("res://scripts/world/moon_animal_models.gd")
const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const PINK := Models.PINK
const GOLD := Models.GOLD
const RED := Models.RED
const FUR := Color("#efdcc4")
const FUR_DARK := Color("#77708f")
const WHITE := Color("#fffaf2")
const TEAL := Color("#2fb9ae")
const MUSTARD := Color("#f0b23e")
const COPPER := Color("#e08a5c")
const COPPER_DARK := Color("#b5603f")
const CREAM := Color("#fff0d2")
const QUILL := Color("#8a5f4a")
const QUILL_DARK := Color("#6a4639")
const QUILL_TIP := Color("#f4dfb8")
const FACE := Color("#f8e2c2")
const FELT := Color("#e46f6a")
const FELT_DARK := Color("#b94c55")


# --- The cat ----------------------------------------------------------------------

static func cat_body(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0.3), Vector2(3.4, 0.6), Vector2(5.0, 2.2), Vector2(5.2, 4.6), Vector2(4.5, 7.6), Vector2(3.7, 10.4),
			Vector2(3.2, 12.6), Vector2(2.0, 14.0), Vector2(0, 14.4)] as Array[Vector2], [FUR] as Array[Color], Vector3.ZERO, Vector3.ZERO, 20)
	kit.ball(Vector3(6.4, 11.8, 4.6), WHITE, Vector3(0, 6.8, -2.6), Vector3.ZERO, 16)
	for s: int in [-1, 1]:
		kit.ball(Vector3(4.6, 6.6, 7.4), FUR, Vector3(s * 3.9, 3.2, 0.2), Vector3(-8, s * 10, 0), 14)
		kit.ball(Vector3(3.4, 2.4, 5.2), TEAL, Vector3(s * 4.1, 1.1, -3.4), Vector3(0, s * -10, 0), 11)
		kit.ball(Vector3(3.5, 0.9, 5.3), WHITE, Vector3(s * 4.1, 0.45, -3.4), Vector3(0, s * -10, 0), 11)
	# Three dark stripes across its back.
	for i: int in 3:
		kit.ball(Vector3(6.2 - i * 0.9, 1.5, 2.2), FUR_DARK, Vector3(0, 5.2 + i * 2.7, 4.0 - i * 0.55), Vector3(14, 0, 0), 10)
	# A knitted collar with a round tag.
	kit.ring(3.25, 1.3, MUSTARD, Vector3(0, 12.6, -0.1), Vector3(5, 0, 0), 20)
	kit.ball(Vector3(2.3, 2.3, 0.8), WHITE, Vector3(0, 10.7, -4.5), Vector3(-12, 0, 0), 12)
	kit.ball(Vector3(1.2, 1.2, 0.5), RED, Vector3(0, 10.65, -4.9), Vector3(-12, 0, 0), 8)


## A front leg with its magnet boot. It turns at the shoulder.
static func cat_leg(kit: RoundKit) -> void:
	kit.tube([Vector3(0, 1.0, 0.6), Vector3(0, -2.4, 0), Vector3(0, -5.6, -0.3)] as Array[Vector3], 1.45, FUR, 11, 1.0)
	kit.ball(Vector3(3.1, 3.6, 3.1), WHITE, Vector3(0, -5.6, -0.3), Vector3.ZERO, 11)
	kit.ball(Vector3(3.5, 2.8, 4.8), TEAL, Vector3(0, -7.1, -0.9), Vector3.ZERO, 12)
	kit.ball(Vector3(3.6, 0.9, 4.9), WHITE, Vector3(0, -8.0, -0.9), Vector3.ZERO, 12)


static func cat_tail(kit: RoundKit) -> void:
	var path: Array[Vector3] = [Vector3.ZERO, Vector3(1.2, -0.4, 3.0), Vector3(3.6, 0.2, 5.0), Vector3(5.6, 2.6, 5.4), Vector3(5.9, 5.8, 5.0), Vector3(4.8, 8.0, 4.8)]
	var line: Array[Vector3] = RoundKit.curve(path, 4)
	kit.tube(line, 1.35, FUR, 10, 0.95)
	kit.ball(Vector3(2.9, 3.4, 2.9), FUR_DARK, line[-1], Vector3(0, 0, 24), 10)
	for i: int in [7, 11, 15]:
		kit.ball(Vector3(2.95, 1.3, 2.95), FUR_DARK, line[i], Vector3(40 - i * 2, 20, i * -3), 10)


static func cat_head(kit: RoundKit) -> void:
	kit.ball(Vector3(11.2, 9.0, 9.4), FUR, Vector3(0, 3.9, 0), Vector3.ZERO, 20)
	for s: int in [-1, 1]:
		kit.ball(Vector3(4.6, 4.2, 4.4), FUR, Vector3(s * 3.9, 2.6, -1.0), Vector3(0, 0, s * 12), 12)
		kit.ball(Vector3(3.3, 2.7, 2.6), WHITE, Vector3(s * 1.25, 2.1, -4.3), Vector3.ZERO, 12)
		kit.ball(Vector3(1.9, 1.1, 0.9), PINK, Vector3(s * 4.3, 2.4, -3.5), Vector3(0, s * -40, 0), 8)
		kit.lathe([Vector2(2.5, -0.8), Vector2(2.1, 1.0), Vector2(1.3, 2.9), Vector2(0.55, 4.0), Vector2(0, 4.2)] as Array[Vector2], [FUR_DARK] as Array[Color],
				Vector3(s * 3.5, 6.6, 0.2), Vector3(-6, 0, s * -20), 12)
		kit.ball(Vector3(2.3, 3.8, 1.2), PINK, Vector3(s * 3.75, 7.9, -1.1), Vector3(-12, 0, s * -20), 9)
		kit.ball(Vector3(1.5, 0.75, 0.8), WHITE, Vector3(s * 2.3, 6.8, -3.9), Vector3(24, 0, s * -12), 7)
	kit.ball(Vector3(2.2, 1.6, 1.6), WHITE, Vector3(0, 1.0, -4.0), Vector3.ZERO, 9)
	kit.ball(Vector3(1.5, 1.0, 0.9), PINK.darkened(0.12), Vector3(0, 3.0, -5.5), Vector3.ZERO, 8)
	for s: int in [-1, 1]:
		kit.tube([Vector3(0, 2.3, -5.7), Vector3(s * 0.7, 1.75, -5.65), Vector3(s * 1.5, 2.05, -5.35)] as Array[Vector3], 0.16, INK, 5)
	for i: int in [-1, 0, 1]:
		kit.ball(Vector3(1.0, 3.0 - absf(i) * 0.7, 1.1), FUR_DARK, Vector3(i * 1.55, 7.6 - absf(i) * 0.15, -2.2), Vector3(-42, 0, i * -12), 8)


static func cat_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.65, 4.5, -4.2), 2.15, true)


static func cat_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Moon._shut(kit, Vector3(s * 2.65, 4.2, -4.75), 2.3, s)


## Curled up on its side like a bun, without its head.
static func cat_curled(kit: RoundKit) -> void:
	var round_it: Array[Vector3] = []
	for i: int in 17:
		round_it.append(Vector3(sin(i * 0.33 + 0.35) * 4.7, 3.5, -cos(i * 0.33 + 0.35) * 4.7))
	kit.tube(round_it, 3.7, FUR, 14, 0.8)
	kit.ball(Vector3(7.0, 5.4, 7.0), FUR, Vector3(0, 3.0, 0.4), Vector3.ZERO, 14)
	for i: int in 3:
		var way := 1.5 + i * 0.62
		kit.ball(Vector3(1.7, 2.0, 5.4), FUR_DARK, Vector3(sin(way) * 4.9, 6.35, -cos(way) * 4.9), Vector3(0, 90.0 - rad_to_deg(way) + 90.0, 0), 10)
	var tail: Array[Vector3] = []
	for i: int in 9:
		var way := 4.3 + i * 0.28
		tail.append(Vector3(sin(way) * 7.6, 1.7, -cos(way) * 7.6))
	kit.tube(tail, 1.5, FUR, 10, 0.95)
	kit.ball(Vector3(3.3, 3.0, 3.8), FUR_DARK, tail[-1], Vector3(0, -70, 0), 10)
	for s: int in [0, 1]:
		kit.ball(Vector3(3.2, 2.6, 4.6), TEAL, Vector3(4.0 + s * 1.2, 1.4, -5.6 + s * 2.6), Vector3(0, -50 - s * 20, 0), 10)


# --- What the cat sleeps on, and its toy --------------------------------------------

## Three warm pipes, one lower than the other, out of a wall on the left. In meters.
static func pipes(kit: RoundKit) -> void:
	kit.box(Vector3(0.14, 2.3, 1.0), CREAM.darkened(0.1), Vector3(-1.46, 1.17, -1.15), Vector3.ZERO, 0.06, 0.05)
	for i: int in 3:
		var at: Vector3 = PIPES[i]
		var low: float = at.y - PIPE_M
		var line: Array[Vector3] = [Vector3(-1.5, low, -1.15 - i * 0.02), Vector3(at.x - 0.42, low, -1.15), Vector3(at.x - 0.13, low, -1.07), Vector3(at.x, low, -0.8)]
		line.append_array([Vector3(at.x, low, 1.0), Vector3(at.x, low - 0.06, 1.22), Vector3(at.x, low - 0.24, 1.32), Vector3(at.x, -0.05, 1.32)] as Array[Vector3])
		if low < 0.4:
			line[-2].y = low - 0.2
		kit.tube(RoundKit.curve(line, 5), PIPE_M, [COPPER, Color("#eaa05f"), Color("#d97b62")][i], 16)
		for z: float in [-0.72, 0.92]:
			kit.can(PIPE_M + 0.045, PIPE_M + 0.045, 0.13, CREAM, Vector3(at.x, low, z - 0.06), Vector3(90, 0, 0), 18, 0.03)
		kit.can(PIPE_M + 0.05, PIPE_M + 0.05, 0.1, CREAM, Vector3(-1.4, low, -1.15), Vector3(0, 0, -90), 18, 0.03)
		kit.can(0.27, 0.25, 0.09, COPPER_DARK, Vector3(at.x, 0, 1.32), Vector3.ZERO, 18, 0.03)
	# A round dial with its hand in the warm part, and a small red wheel.
	kit.can(0.2, 0.2, 0.1, WHITE, Vector3(-0.35, 1.02, 1.5), Vector3(72, 0, 0), 20, 0.03)
	kit.ring(0.19, 0.035, MUSTARD, Vector3(-0.35, 1.05, 1.59), Vector3(72, 0, 0), 20)
	kit.rod(Vector3(-0.35, 1.05, 1.61), Vector3(-0.25, 1.13, 1.59), 0.018, RED)
	kit.rod(Vector3(-0.35, 0.86, 1.34), Vector3(-0.35, 1.03, 1.52), 0.05, COPPER_DARK)
	kit.ring(0.15, 0.04, RED, Vector3(0.35, 0.28, 1.62), Vector3(90, 0, 0), 18)
	kit.rod(Vector3(0.35, 0.28, 1.3), Vector3(0.35, 0.28, 1.64), 0.045, RED)


const PIPE_M: float = 0.19
## The top of each pipe, from the lowest up, from the middle of the cat's spot.
const PIPES: Array[Vector3] = [Vector3(0.38, 0.6, 0.1), Vector3(-0.3, 1.16, 0.1), Vector3(-0.98, 1.74, 0.1)]


## A quilted blanket over the top pipe, at its middle.
static func blanket(kit: RoundKit) -> void:
	const ACROSS: int = 20
	const ALONG: int = 15
	for layer: int in 2:
		var rows: Array[PackedVector3Array] = []
		for i: int in ALONG + 1:
			var row := PackedVector3Array()
			var z := (float(i) / ALONG - 0.5) * 1.12
			for j: int in ACROSS + 1:
				var bit := (float(j) / ACROSS - 0.5) * 2.0
				var at: Vector2
				var wide := PIPE_M + 0.05 - layer * 0.025
				if absf(bit) < 0.6:
					at = Vector2(sin(bit / 0.6 * PI * 0.5), cos(bit / 0.6 * PI * 0.5)) * wide
				else:
					at = Vector2(signf(bit) * (wide + 0.02 * sin(i * 1.3) * (absf(bit) - 0.6)), -(absf(bit) - 0.6) * (0.72 + 0.06 * sin(i * 0.9)))
				row.append(Vector3(at.x, at.y - PIPE_M + 0.012 * absf(sin(i * PI / 3.0)), z))
			rows.append(row)
		kit.skin(rows, [TEAL if layer == 0 else TEAL.darkened(0.25)] as Array[Color], false, RoundKit.MATTE, layer == 1, true)
	for i: int in 5:
		var z := (i - 2) * 0.224
		kit.tube(_over(z, PIPE_M + 0.056), 0.014, CREAM if i % 2 else MUSTARD, 5)


static func _over(z: float, wide: float) -> Array[Vector3]:
	var out: Array[Vector3] = [Vector3(-wide, -PIPE_M - 0.2, z)]
	for i: int in 9:
		var way := (i / 8.0 - 0.5) * PI
		out.append(Vector3(sin(way) * wide, cos(way) * wide - PIPE_M, z))
	out.append(Vector3(wide, -PIPE_M - 0.2, z))
	return out


## A felt fish, in meters.
static func toy(kit: RoundKit) -> void:
	kit.ball(Vector3(0.15, 0.19, 0.32), FELT, Vector3.ZERO, Vector3.ZERO, 14)
	kit.ball(Vector3(0.155, 0.12, 0.2), CREAM, Vector3(0, -0.035, -0.03), Vector3.ZERO, 12)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.045, 0.15, 0.1), MUSTARD, Vector3(0, s * 0.05, 0.19), Vector3(s * -38, 0, 0), 9)
		kit.ball(Vector3(0.02, 0.045, 0.045), INK, Vector3(s * 0.07, 0.03, -0.09), Vector3.ZERO, 7)
	kit.ball(Vector3(0.04, 0.1, 0.13), MUSTARD, Vector3(0, 0.1, 0.02), Vector3(-20, 0, 0), 9)


## One meter of stick and one of string, along -Z.
static func stick(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.FORWARD, 0.024, Color("#d8a368"))


static func string(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.FORWARD, 0.011, WHITE, 5)


# --- The hedgehog -------------------------------------------------------------------

## Quills over a ball of `size` around `at`. `bare` says how far round to the front (-Z) there are none.
static func _quills(kit: RoundKit, size: Vector3, at: Vector3, count: int, bare: float, long: float) -> void:
	for i: int in count:
		var up := 1.0 - 2.0 * (i + 0.5) / count
		var about := i * 2.399963
		var way := Vector3(cos(about) * sqrt(1.0 - up * up), up, sin(about) * sqrt(1.0 - up * up))
		if way.z < -bare or way.y < (-0.45 if bare < 1.0 else -0.9):
			continue
		var lean := (way + Vector3(0, 0.1, 0.5 if bare < 1.0 else 0.0)).normalized()
		var side := lean.cross(Vector3.UP if absf(lean.y) < 0.9 else Vector3.BACK).normalized()
		var was := kit.frame
		kit.frame = was * Transform3D(Basis(side, lean, side.cross(lean)), at + way * size * 0.47)
		var dark := QUILL_DARK if i % 3 == 0 else QUILL
		kit.lathe([Vector2(1.15, -0.6), Vector2(1.0, long * 0.35), Vector2(0.62, long * 0.72), Vector2(0.26, long * 0.96), Vector2(0, long)] as Array[Vector2],
				[dark, dark, QUILL_TIP, QUILL_TIP] as Array[Color], Vector3.ZERO, Vector3.ZERO, 6)
		kit.frame = was


static func hedgehog_body(kit: RoundKit) -> void:
	kit.ball(Vector3(12.4, 10.6, 15.0), QUILL_DARK, Vector3(0, 7.6, 1.0), Vector3.ZERO, 18)
	kit.ball(Vector3(10.0, 7.2, 13.0), FACE, Vector3(0, 5.6, -0.6), Vector3.ZERO, 16)
	_quills(kit, Vector3(12.6, 10.8, 15.2), Vector3(0, 7.8, 1.0), 150, 0.62, 3.0)
	kit.ball(Vector3(1.9, 1.9, 2.6), FACE, Vector3(0, 5.4, 8.8), Vector3(-20, 0, 0), 9)


## Its head, with a fringe of quills on the forehead. It turns where the neck is.
static func hedgehog_head(kit: RoundKit) -> void:
	kit.ball(Vector3(9.0, 8.0, 7.6), FACE, Vector3(0, 0, -1.6), Vector3.ZERO, 18)
	kit.lathe([Vector2(2.9, 0), Vector2(2.2, 1.7), Vector2(1.35, 3.2), Vector2(0.9, 3.9), Vector2(0, 4.2)] as Array[Vector2], [FACE] as Array[Color],
			Vector3(0, -0.9, -3.6), Vector3(-80, 0, 0), 14)
	kit.ball(Vector3(1.9, 1.7, 1.6), INK, Vector3(0, -0.2, -7.9), Vector3.ZERO, 12)
	kit.ball(Vector3(0.55, 0.4, 0.3), Color.WHITE, Vector3(0.3, 0.3, -8.5), Vector3.ZERO, 6)
	for s: int in [-1, 1]:
		kit.ball(Vector3(1.9, 1.2, 0.9), PINK, Vector3(s * 3.2, -1.5, -3.9), Vector3(0, s * -38, 0), 8)
		kit.tube([Vector3(0, -2.0, -6.5), Vector3(s * 0.8, -2.5, -6.1), Vector3(s * 1.5, -2.1, -5.5)] as Array[Vector3], 0.15, INK, 5)
	for i: int in 7:
		var way := (i - 3) * 0.36
		kit.lathe([Vector2(1.1, -0.6), Vector2(0.95, 1.0), Vector2(0.55, 2.1), Vector2(0, 2.9)] as Array[Vector2], [QUILL, QUILL, QUILL_TIP] as Array[Color],
				Vector3(sin(way) * 3.9, 2.0 + cos(way) * 1.7, -1.7), Vector3(-26, 0, rad_to_deg(-way) * 0.9), 7)


static func hedgehog_eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Models._eye(kit, Vector3(s * 2.15, 0.9, -5.0), 1.75, true)


static func hedgehog_eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		Moon._shut(kit, Vector3(s * 2.15, 0.6, -5.5), 1.9, s)


## It stands up when the hedgehog listens.
static func hedgehog_ear(kit: RoundKit) -> void:
	kit.ball(Vector3(3.3, 3.7, 1.5), QUILL, Vector3(0, 1.5, 0), Vector3.ZERO, 12)
	kit.ball(Vector3(2.1, 2.5, 1.0), PINK, Vector3(0, 1.5, -0.6), Vector3.ZERO, 9)


## A foot in a felt slipper with a pompom.
static func slipper(kit: RoundKit) -> void:
	kit.ball(Vector3(2.0, 3.0, 2.0), FACE, Vector3(0, 2.6, 0.3), Vector3.ZERO, 9)
	kit.ball(Vector3(3.9, 2.7, 5.6), FELT, Vector3(0, 1.3, -0.9), Vector3.ZERO, 13)
	kit.ball(Vector3(4.1, 0.9, 5.8), FELT_DARK, Vector3(0, 0.45, -0.9), Vector3.ZERO, 13)
	kit.ring(1.35, 0.6, WHITE, Vector3(0, 2.35, 0.35), Vector3.ZERO, 12)
	kit.ball(Vector3.ONE * 1.5, WHITE, Vector3(0, 2.5, -2.3), Vector3.ZERO, 8)


## Rolled up: quills all round, and the toes of two slippers.
static func hedgehog_ball(kit: RoundKit) -> void:
	kit.ball(Vector3(13.0, 12.0, 13.4), QUILL_DARK, Vector3(0, 7.0, 0), Vector3.ZERO, 16)
	_quills(kit, Vector3(13.2, 12.2, 13.6), Vector3(0, 7.0, 0), 150, 2.0, 3.0)
	for s: int in [-1, 1]:
		kit.ball(Vector3(3.6, 4.4, 2.8), FELT, Vector3(s * 2.3, 4.2, -7.6), Vector3(-20, s * -10, 0), 11)
		kit.ball(Vector3.ONE * 1.5, WHITE, Vector3(s * 2.4, 5.5, -8.9), Vector3.ZERO, 8)
	kit.ball(Vector3(1.9, 1.7, 1.6), INK, Vector3(0, 7.2, -8.6), Vector3.ZERO, 10)
	kit.ball(Vector3(4.2, 3.6, 3.0), FACE, Vector3(0, 7.0, -7.0), Vector3.ZERO, 11)


## One of the three bows over its head that say how much it hears: number `i` from the inside.
static func bow_0(kit: RoundKit) -> void:
	_bow(kit, 3.0)


static func bow_1(kit: RoundKit) -> void:
	_bow(kit, 5.6)


static func bow_2(kit: RoundKit) -> void:
	_bow(kit, 8.2)


static func _bow(kit: RoundKit, wide: float) -> void:
	var line: Array[Vector3] = []
	for i: int in 9:
		var way := (i / 8.0 - 0.5) * 1.9
		line.append(Vector3(sin(way) * wide, cos(way) * wide, 0))
	kit.tube(line, 0.72, MUSTARD, 8)
	for end: Vector3 in [line[0], line[-1]]:
		kit.ball(Vector3.ONE * 1.44, MUSTARD, end, Vector3.ZERO, 8)


static func button(kit: RoundKit) -> void:
	kit.can(3.0, 3.0, 0.9, RED, Vector3.ZERO, Vector3.ZERO, 20, 0.3)
	kit.ring(2.5, 0.45, RED.lightened(0.18), Vector3(0, 0.9, 0), Vector3.ZERO, 20)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			kit.ball(Vector3(0.8, 0.3, 0.8), INK, Vector3(x * 0.8, 0.95, z * 0.8), Vector3.ZERO, 8)
