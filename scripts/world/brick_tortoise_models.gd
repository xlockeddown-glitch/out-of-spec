extends RefCounted
## The tortoise of Hairbreadth, laid from the same bricks as the town. In meters, and it looks along +Z like the
## people there.

const Art: GDScript = preload("res://scripts/world/hairbreadth_art.gd")
const SKIN := Color("#f0c987")
const SHELL := Art.SAGE
const SHELL_LOW := Art.LEAF
const PINK := Color("#f0a3ad")


static func piece(parent: Node3D, called: String, draw: Callable, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = called
	out.mesh = Art.kept("tortoise_%s" % draw.get_method(), draw, false)
	out.position = at
	parent.add_child(out)
	return out


## One row of the shell: bricks on both sides and at both ends, round at the corners.
static func _course(art: HairbreadthArt, up: float, wide: float, long: float, high: float, count: int, tint: Color, row: int) -> void:
	const THICK: float = 0.24
	art.box(Vector3(wide - 0.1, high, long - 0.1), Art.MORTAR, Vector3(0, up + high * 0.5 - 0.015, 0), Vector3.ZERO, 0.16, 0.03)
	var each := (long - 0.16) / count
	for s: int in [-1, 1]:
		for i: int in count:
			var z := (i - (count - 1) * 0.5) * each
			# The end ones turn in a little, so the shell is round from above.
			var end := 1.0 if i == count - 1 else (-1.0 if i == 0 else 0.0)
			art.box(Vector3(THICK, high - 0.022, each - 0.02), Art.shade(tint, i + row * 5, s + row), Vector3(s * (wide * 0.5 - THICK * 0.5 - absf(end) * 0.045), up + high * 0.5, z),
					Vector3(0, -s * end * 14.0, 0), 0.075, 0.05)
		var across := 2 if row % 2 == 0 else 1
		for i: int in across:
			var part := (wide - 0.3) / across
			art.box(Vector3(part - 0.02, high - 0.022, THICK), Art.shade(tint, i + 11 + row, s * 3), Vector3((i - (across - 1) * 0.5) * part, up + high * 0.5, s * (long * 0.5 - THICK * 0.5)),
					Vector3.ZERO, 0.075, 0.05)


static func shell(art: HairbreadthArt) -> void:
	art.box(Vector3(0.74, 0.14, 0.96), SKIN.darkened(0.12), Vector3(0, 0.21, 0), Vector3.ZERO, 0.22, 0.06)
	_course(art, 0.22, 1.0, 1.24, 0.2, 4, SHELL_LOW, 0)
	_course(art, 0.42, 0.86, 1.1, 0.19, 3, SHELL, 1)
	_course(art, 0.61, 0.64, 1.0, 0.15, 4, SHELL.lightened(0.16), 2)
	# A cream edge with the town's wave on it.
	for s: int in [-1, 1]:
		art.wave(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(s * 0.5, 0.235, 0)), 1.06, Art.CREAM, 0.05)


static func leg(art: HairbreadthArt) -> void:
	art.box(Vector3(0.25, 0.26, 0.27), SKIN, Vector3(0, 0.14, 0), Vector3.ZERO, 0.1, 0.07)
	art.box(Vector3(0.28, 0.1, 0.31), SKIN.darkened(0.08), Vector3(0, 0.05, 0.02), Vector3.ZERO, 0.12, 0.045)
	for i: int in [-1, 0, 1]:
		art.ball(Vector3(0.065, 0.06, 0.05), Art.CREAM, Vector3(i * 0.08, 0.045, 0.17), Vector3.ZERO, 7)


static func tail(art: HairbreadthArt) -> void:
	art.box(Vector3(0.16, 0.14, 0.2), SKIN, Vector3(0, 0, -0.06), Vector3(12, 0, 0), 0.07, 0.06)
	art.box(Vector3(0.1, 0.09, 0.14), SKIN.darkened(0.06), Vector3(0, 0.03, -0.18), Vector3(24, 0, 0), 0.045, 0.04)


## Its head on two neck bricks. It turns at the neck.
static func head(art: HairbreadthArt) -> void:
	art.box(Vector3(0.25, 0.22, 0.24), SKIN.darkened(0.08), Vector3(0, -0.03, -0.08), Vector3(-14, 0, 0), 0.1, 0.07)
	art.box(Vector3(0.28, 0.1, 0.2), Art.CREAM, Vector3(0, 0.02, 0.06), Vector3(-24, 0, 0), 0.09, 0.045)
	art.box(Vector3(0.5, 0.42, 0.42), SKIN, Vector3(0, 0.24, 0.24), Vector3.ZERO, 0.17, 0.14)
	# A small flat brick for a cap, as it likes things on its head too.
	art.box(Vector3(0.3, 0.1, 0.22), SHELL, Vector3(0.02, 0.475, 0.2), Vector3(0, 8, -3), 0.06, 0.04)
	art.wave(Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(8), deg_to_rad(-3))), Vector3(0.02, 0.522, 0.2)), 0.28, SHELL.lightened(0.2), 0.035, 0.04)
	art.ball(Vector3(0.07, 0.05, 0.04), Art.CLAY, Vector3(0, 0.235, 0.455), Vector3.ZERO, 8)


static func face(art: HairbreadthArt) -> void:
	art._looks(Vector3(0, 0.27, 0.452), 0.125, Art.CLAY.darkened(0.25), 0.0, 0.86)


static func face_shut(art: HairbreadthArt) -> void:
	for s: int in [-1, 1]:
		var at := Vector3(s * 0.125, 0.26, 0.46)
		art.tube(Art.curve([at + Vector3(-0.055, 0.015, 0), at + Vector3(0, -0.025, 0.006), at + Vector3(0.055, 0.015, 0)] as Array[Vector3], 4), 0.014, Art.INK, 5)
		art.ball(Vector3(0.13, 0.075, 0.026), Art.CORAL.lerp(Color("#ff6f6f"), 0.4), Vector3(s * 0.2, 0.17, 0.448), Vector3.ZERO, 8)
	art.tube(Art.curve([Vector3(-0.05, 0.175, 0.457), Vector3(0, 0.15, 0.465), Vector3(0.05, 0.175, 0.457)] as Array[Vector3], 4), 0.013, Art.INK, 5)


# --- The four bricks of its back. Every one has its own color and its own shape. ---------

static func brick_0(art: HairbreadthArt) -> void:
	art.box(Vector3(0.44, 0.2, 0.2), PINK, Vector3(0, 0.1, 0), Vector3.ZERO, 0.06, 0.045)
	for s: int in [-1, 1]:
		art.ball(Vector3(0.2, 0.16, 0.19), PINK.lightened(0.14), Vector3(s * 0.11, 0.2, 0), Vector3.ZERO, 12)


static func brick_1(art: HairbreadthArt) -> void:
	art.box(Vector3(0.42, 0.12, 0.2), Art.MUSTARD, Vector3(0, 0.06, 0), Vector3.ZERO, 0.06, 0.045)
	art.ball(Vector3(0.38, 0.46, 0.19), Art.MUSTARD.lightened(0.08), Vector3(0, 0.11, 0), Vector3.ZERO, 18)


static func brick_2(art: HairbreadthArt) -> void:
	art.box(Vector3(0.4, 0.14, 0.2), Art.CREAM, Vector3(0, 0.07, 0), Vector3.ZERO, 0.06, 0.045)
	art.box(Vector3(0.24, 0.24, 0.19), Art.CREAM.lightened(0.1), Vector3(0, 0.15, 0), Vector3(0, 0, 45), 0.05, 0.045)


static func brick_3(art: HairbreadthArt) -> void:
	art.box(Vector3(0.28, 0.4, 0.2), Art.BLUE, Vector3(0, 0.2, 0), Vector3.ZERO, 0.06, 0.05)
	art.box(Vector3(0.34, 0.08, 0.21), Art.BLUE.lightened(0.24), Vector3(0, 0.39, 0), Vector3.ZERO, 0.06, 0.035)
