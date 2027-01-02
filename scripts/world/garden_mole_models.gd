extends RefCounted
## The mole of the winter garden, its hills and its things (GardenMole), in meters. It looks along -Z, like the other
## animals one meets, and it is drawn from the floor up: what is under the rim of its hill is never seen.

const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const FUR := Color("#665a86")
const FUR_LIGHT := Color("#8f82b3")
const PINK := Color("#ffb0a8")
const PINK_DARK := Color("#f58d8b")
const EARTH := Color("#87583f")
const WHITE := Color("#fff9ee")


static func piece(parent: Node3D, node_name: String, draw: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return RoundKit.node(parent, node_name, "garden_mole_%s" % draw.get_method(), draw, at)


static func hill(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.74, 0), Vector2(0.68, 0.1), Vector2(0.55, 0.23), Vector2(0.44, 0.3), Vector2(0.36, 0.28), Vector2(0.31, 0.17), Vector2(0, 0.15)] as Array[Vector2],
			[EARTH.darkened(0.1), EARTH, EARTH.lightened(0.07), EARTH.lightened(0.14), EARTH.darkened(0.3), EARTH.darkened(0.55)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	for i: int in 11:
		var turn := i * 2.4
		var out := 0.5 + 0.1 * (i % 4)
		kit.ball(Vector3(0.2, 0.15, 0.18) * (0.75 + 0.15 * (i % 3)), EARTH.lightened(0.05 * (i % 4)), Vector3(sin(turn) * out, 0.27 - (out - 0.5) * 0.75, cos(turn) * out), Vector3(0, i * 40, 0), 10)


## Where it digs along, the earth goes up over its back.
static func bump(kit: RoundKit) -> void:
	kit.ball(Vector3(0.95, 0.56, 0.95), EARTH, Vector3.ZERO, Vector3.ZERO, 18)
	for i: int in 8:
		var turn := i * 2.4
		kit.ball(Vector3(0.24, 0.18, 0.22) * (0.8 + 0.15 * (i % 3)), EARTH.lightened(0.06 * (i % 3)), Vector3(sin(turn) * 0.32, 0.2 - 0.04 * (i % 3), cos(turn) * 0.32), Vector3(0, i * 40, 0), 10)


static func clod(kit: RoundKit) -> void:
	kit.ball(Vector3(0.2, 0.17, 0.19), EARTH.lightened(0.14), Vector3.ZERO, Vector3.ZERO, 11)


static func body(kit: RoundKit) -> void:
	kit.ball(Vector3(0.66, 1.16, 0.6), FUR, Vector3(0, 0.46, 0.02), Vector3.ZERO, 22)
	kit.ball(Vector3(0.44, 0.6, 0.24), FUR_LIGHT, Vector3(0, 0.34, -0.2), Vector3.ZERO, 16)
	# A long soft snout with a round pink nose.
	kit.ball(Vector3(0.36, 0.28, 0.42), FUR_LIGHT, Vector3(0, 0.72, -0.28), Vector3(8, 0, 0), 16)
	kit.ball(Vector3(0.17, 0.15, 0.14), PINK_DARK, Vector3(0, 0.755, -0.49), Vector3.ZERO, 14)
	kit.ball(Vector3(0.05, 0.035, 0.03), WHITE, Vector3(-0.03, 0.8, -0.545), Vector3.ZERO, 8)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.12, 0.08, 0.05), PINK, Vector3(s * 0.19, 0.7, -0.285), Vector3(0, s * -32, 0), 10)
		# Whiskers.
		for i: int in 2:
			kit.rod(Vector3(s * 0.13, 0.7 + i * 0.04, -0.4), Vector3(s * 0.3, 0.68 + i * 0.1, -0.46), 0.008, WHITE)
	# A tuft on top.
	for i: int in 3:
		kit.ball(Vector3(0.07, 0.17, 0.07), FUR, Vector3((i - 1) * 0.055, 1.06, -0.02), Vector3(0, 0, (1 - i) * 24), 9)


static func eyes(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.085, 0.1, 0.05), INK, Vector3(s * 0.15, 0.845, -0.24), Vector3(-18, s * -26, 0), 12)
		kit.ball(Vector3(0.03, 0.03, 0.02), WHITE, Vector3(s * 0.15 - 0.015, 0.87, -0.268), Vector3.ZERO, 8)


static func eyes_shut(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.tube([Vector3(s * 0.105, 0.84, -0.262), Vector3(s * 0.15, 0.865, -0.262), Vector3(s * 0.195, 0.84, -0.235)] as Array[Vector3], 0.014, INK, 8, 0.6)


## A big pink digging paw, from the wrist.
static func paw(kit: RoundKit) -> void:
	kit.ball(Vector3(0.18, 0.26, 0.16), FUR, Vector3(0, -0.06, 0), Vector3.ZERO, 12)
	kit.ball(Vector3(0.26, 0.24, 0.12), PINK, Vector3(0, 0.1, -0.03), Vector3.ZERO, 14)
	for i: int in 4:
		kit.ball(Vector3(0.065, 0.14, 0.065), WHITE, Vector3((i - 1.5) * 0.066, 0.22 - absf(i - 1.5) * 0.02, -0.03), Vector3(0, 0, (1.5 - i) * 11), 9)


# --- Its things, on its head or in its paw ---------------------------------------------

static func thimble(kit: RoundKit) -> void:
	var tin := Color("#dfe5f0")
	kit.lathe([Vector2(0.27, 0), Vector2(0.28, 0.03), Vector2(0.25, 0.06), Vector2(0.22, 0.24), Vector2(0.13, 0.31), Vector2(0, 0.32)] as Array[Vector2],
			[Color("#ffc94f"), Color("#ffc94f"), tin, tin, tin.lightened(0.3)] as Array[Color], Vector3(0, 0.9, 0), Vector3(-6, 0, 0), 22)
	for i: int in 14:
		var turn := i * TAU / 14.0
		kit.ball(Vector3.ONE * 0.035, tin.darkened(0.28), Vector3(sin(turn) * 0.236, 1.03 + 0.06 * (i % 2), cos(turn) * 0.236), Vector3.ZERO, 7)


static func glasses(kit: RoundKit) -> void:
	for s: int in [-1, 1]:
		kit.ring(0.085, 0.018, Color("#e8475c"), Vector3(s * 0.13, 0.855, -0.3), Vector3(84, s * -14, 0), 18)
		kit.ball(Vector3(0.05, 0.02, 0.01), WHITE, Vector3(s * 0.13 - 0.03, 0.9, -0.31), Vector3(0, 0, 30), 7)
	kit.rod(Vector3(-0.045, 0.86, -0.315), Vector3(0.045, 0.86, -0.315), 0.016, Color("#e8475c"))


static func worm(kit: RoundKit) -> void:
	var skin := Color("#ff8fa3")
	kit.tube(RoundKit.curve([Vector3(0, 0, 0), Vector3(0.05, 0.12, 0), Vector3(-0.04, 0.24, 0), Vector3(0.02, 0.36, -0.02)] as Array[Vector3]), 0.055, skin, 10, 0.85)
	kit.ball(Vector3.ONE * 0.14, skin.lightened(0.12), Vector3(0.02, 0.38, -0.03), Vector3.ZERO, 12)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.03, 0.04, 0.02), INK, Vector3(0.02 + s * 0.035, 0.4, -0.095), Vector3.ZERO, 8)


static func daisy(kit: RoundKit) -> void:
	for i: int in 9:
		var turn := i * TAU / 9.0
		kit.ball(Vector3(0.09, 0.035, 0.17), WHITE, Vector3(sin(turn) * 0.13, 1.09, cos(turn) * 0.13 - 0.03), Vector3(8, rad_to_deg(turn), 0), 10)
	kit.ball(Vector3(0.13, 0.09, 0.13), Color("#ffc53e"), Vector3(0, 1.11, -0.03), Vector3.ZERO, 12)
