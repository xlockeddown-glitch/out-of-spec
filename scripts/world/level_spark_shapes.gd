class_name LevelSparkShapes
extends RefCounted
## The little things in the level-up fireworks (LevelSpark): for each skill a big one, for some
## a part of it that moves by itself, and the small ones that fly round it. All are drawn with
## RoundKit, facing +Z and standing along +Y about their own middle. A big one is about a metre
## across and a small one about 0.4 m. `c` is the skill's colors from data/level_sparks.json.

const INK := Color("#3d3550")
const WHITE := Color("#fff8ec")
const GOLD := Color("#ffc94e")
const STEEL := Color("#b9c6d6")
const WOOD := Color("#b9773f")
const PALE_WOOD := Color("#dba565")
const ROSE := Color("#ff8fa3")

static var _looks: ShaderMaterial


## The one material they all use.
static func material() -> ShaderMaterial:
	if _looks == null:
		_looks = ShaderMaterial.new()
		_looks.shader = preload("res://assets/shaders/level_spark.gdshader")
	return _looks


## The mesh of `shape` (the name of a function below) in `colors`, made once.
static func mesh(shape: String, colors: Array[Color]) -> ArrayMesh:
	var key: String = "level_" + shape
	for color: Color in colors:
		key += color.to_html(false)
	return RoundKit.made(key, func(k: RoundKit) -> void:
		LevelSparkShapes.new().call(shape, k, colors))


static func has(shape: String) -> bool:
	return shape != "" and LevelSparkShapes.new().has_method(shape)


# What the shapes are made of.

## A round plate facing +Z, its back at `at`.
func _disc(k: RoundKit, radius: float, thick: float, tint: Color, at: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
	k.can(radius, radius, thick, tint, at, Vector3(90, 0, 0), sides)


func _hoop(k: RoundKit, radius: float, thick: float, tint: Color, at: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
	k.ring(radius, thick, tint, at, Vector3(90, 0, 0), sides)


## A plump cushion cut to `outline` (x right, y up), facing +Z, `deep` thick.
func _slab(k: RoundKit, outline: PackedVector2Array, deep: float, tint: Color, at: Vector3 = Vector3.ZERO, angle: float = 0.0, rounds: int = 2, edge: float = 0.86) -> void:
	var line: PackedVector2Array = outline
	for _round: int in rounds:
		var cut := PackedVector2Array()
		for i: int in line.size():
			var next: Vector2 = line[(i + 1) % line.size()]
			cut.append(line[i].lerp(next, 0.25))
			cut.append(line[i].lerp(next, 0.75))
		line = cut
	var mid := Vector2.ZERO
	for p: Vector2 in line:
		mid += p / line.size()
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0.5), Vector2(edge * 0.55, 0.49), Vector2(edge, 0.4), Vector2(1, 0.12), Vector2(1, -0.12), Vector2(edge, -0.4), Vector2(0, -0.5)] as Array[Vector2]:
		var row := PackedVector3Array()
		for p: Vector2 in line:
			var flat: Vector2 = mid + (p - mid) * step.x
			row.append(Vector3(flat.x, flat.y, step.y * deep))
		rows.append(row)
	var turn := Transform3D(Basis(Vector3.BACK, deg_to_rad(angle)), at)
	for i: int in rows.size():
		rows[i] = turn * rows[i]
	k.skin(rows, [tint])


func _star(k: RoundKit, points: int, wide: float, waist: float, deep: float, tint: Color, at: Vector3 = Vector3.ZERO, angle: float = 0.0) -> void:
	var line := PackedVector2Array()
	for i: int in points * 2:
		line.append(Vector2.UP.rotated(-PI * i / points) * -(wide if i % 2 == 0 else waist))
	_slab(k, line, deep, tint, at, angle)


func _heart(k: RoundKit, size: float, tint: Color, at: Vector3 = Vector3.ZERO, angle: float = 0.0) -> void:
	var line := PackedVector2Array()
	for i: int in 26:
		var t: float = TAU * i / 26.0
		line.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t) + 2.0) * size / 32.0)
	_slab(k, line, size * 0.42, tint, at, angle, 0, 0.8)


func _blade(k: RoundKit, length: float, width: float, tint: Color, at: Vector3, angle: float, deep: float = 0.09) -> void:
	_slab(k, PackedVector2Array([Vector2(0, 0.03), Vector2(length * 0.35, width * 0.5), Vector2(length * 0.75, width * 0.38), Vector2(length, 0), Vector2(length * 0.75, -width * 0.38), Vector2(length * 0.35, -width * 0.5), Vector2(0, -0.03)]), deep, tint, at, angle)


func _eyes(k: RoundKit, gap: float, size: float, at: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(size, size * 1.15, size * 0.6), INK, at + Vector3(side * gap, 0, 0))
		k.ball(Vector3.ONE * size * 0.36, WHITE, at + Vector3(side * gap - size * 0.16, size * 0.24, size * 0.26), Vector3.ZERO, 8)


func _cog(k: RoundKit, radius: float, teeth: int, deep: float, tint: Color, middle: Color, at: Vector3 = Vector3.ZERO) -> void:
	for i: int in teeth:
		var way: float = TAU * i / teeth
		k.box(Vector3(radius * 0.42, radius * 0.5, deep), tint, at + Vector3(sin(way), cos(way), 0) * radius * 0.92, Vector3(0, 0, -rad_to_deg(way)), 0.03)
	_disc(k, radius * 0.88, deep, tint, at - Vector3(0, 0, deep * 0.5), 18)
	_disc(k, radius * 0.42, deep * 1.3, middle, at - Vector3(0, 0, deep * 0.65), 14)


func _paw(k: RoundKit, size: float, tint: Color, toes: Color) -> void:
	k.ball(Vector3(0.62, 0.5, 0.24) * size, tint, Vector3(0, -0.2, 0) * size)
	k.ball(Vector3(0.34, 0.3, 0.24) * size, tint, Vector3(-0.17, -0.3, 0) * size)
	k.ball(Vector3(0.34, 0.3, 0.24) * size, tint, Vector3(0.17, -0.3, 0) * size)
	for toe: Vector3 in [Vector3(-0.38, 0.08, 24), Vector3(-0.15, 0.3, 8), Vector3(0.15, 0.3, -8), Vector3(0.38, 0.08, -24)] as Array[Vector3]:
		k.ball(Vector3(0.22, 0.32, 0.22) * size, toes, Vector3(toe.x, toe.y, 0) * size, Vector3(0, 0, toe.z))


func _wheel(k: RoundKit, radius: float, tyre: Color, rim: Color, hub: Color) -> void:
	for i: int in 10:
		var way: float = TAU * i / 10.0
		k.box(Vector3(radius * 0.3, radius * 0.2, radius * 0.6), tyre, Vector3(sin(way), cos(way), 0) * radius * 0.97, Vector3(0, 0, -rad_to_deg(way)), 0.03)
	_disc(k, radius * 0.98, radius * 0.52, tyre, Vector3(0, 0, -radius * 0.26), 24)
	_disc(k, radius * 0.6, radius * 0.62, rim, Vector3(0, 0, -radius * 0.31), 20)
	for i: int in 5:
		var way: float = TAU * i / 5.0
		k.ball(Vector3.ONE * radius * 0.17, hub, Vector3(sin(way) * 0.4, cos(way) * 0.4, 0.3) * radius, Vector3.ZERO, 8)
	k.ball(Vector3(0.34, 0.34, 0.3) * radius, hub, Vector3(0, 0, radius * 0.3))


func _fish(k: RoundKit, size: float, body: Color, fins: Color, belly: Color) -> void:
	k.ball(Vector3(0.95, 0.56, 0.36) * size, body, Vector3(0.08, 0, 0) * size, Vector3.ZERO, 16)
	k.ball(Vector3(0.7, 0.3, 0.37) * size, belly, Vector3(0.1, -0.12, 0.01) * size)
	_slab(k, Transform2D.IDENTITY.scaled(Vector2.ONE * size) * PackedVector2Array([Vector2(-0.3, 0.05), Vector2(-0.66, 0.36), Vector2(-0.72, 0.26), Vector2(-0.56, 0), Vector2(-0.72, -0.26), Vector2(-0.66, -0.36), Vector2(-0.3, -0.05)]), 0.14 * size, fins)
	_blade(k, 0.4 * size, 0.3 * size, fins, Vector3(0.16, 0.2, 0) * size, 140.0, 0.1 * size)
	_blade(k, 0.3 * size, 0.2 * size, fins, Vector3(0.1, -0.02, 0.18) * size, 205.0, 0.08 * size)
	k.ball(Vector3(0.17, 0.19, 0.1) * size, WHITE, Vector3(0.34, 0.08, 0.14) * size)
	k.ball(Vector3(0.1, 0.12, 0.08) * size, INK, Vector3(0.36, 0.08, 0.19) * size, Vector3.ZERO, 8)


func _gem(k: RoundKit, size: float, tint: Color, light: Color) -> void:
	var line: Array[Vector2] = [Vector2(0, -0.5), Vector2(0.46, 0.1), Vector2(0.3, 0.36), Vector2(0, 0.36)]
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in line:
		var row := PackedVector3Array()
		for j: int in 8:
			var way: float = TAU * (j + 0.5) / 8.0
			row.append(Vector3(cos(way) * step.x, step.y, sin(way) * step.x * 0.7) * size)
		rows.append(row)
	k.skin(rows, [tint, light, WHITE] as Array[Color], true, RoundKit.MATTE, false, false, false, true)


func _bolt(k: RoundKit, size: float, tint: Color, deep: float) -> void:
	# Two halves: one cushion over the whole zigzag would fold over itself.
	_slab(k, Transform2D.IDENTITY.scaled(Vector2.ONE * size) * PackedVector2Array([Vector2(0.06, 0.6), Vector2(0.34, 0.6), Vector2(0.1, 0.02), Vector2(-0.3, -0.06)]), deep, tint, Vector3.ZERO, 0.0, 1)
	_slab(k, Transform2D.IDENTITY.scaled(Vector2.ONE * size) * PackedVector2Array([Vector2(0.3, 0.12), Vector2(-0.18, -0.62), Vector2(-0.3, -0.58), Vector2(-0.1, 0.0)]), deep, tint, Vector3.ZERO, 0.0, 1)


func _nut(k: RoundKit, radius: float, deep: float, tint: Color, hole: Color) -> void:
	k.can(radius, radius, deep, tint, Vector3(0, 0, -deep * 0.5), Vector3(90, 0, 0), 6, deep * 0.18)
	_disc(k, radius * 0.5, deep * 1.12, hole, Vector3(0, 0, -deep * 0.56), 14)


# The firework itself.

func rocket(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.24, 0.44, 0.24), c[0])
	k.ball(Vector3(0.17, 0.2, 0.17), WHITE, Vector3(0, 0.16, 0))
	for side: float in [-1.0, 1.0]:
		_blade(k, 0.24, 0.16, c[1], Vector3(side * 0.05, -0.1, 0), -90.0 + side * 38.0)


func streak(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.1, 0.42, 0.1), c[0], Vector3.ZERO, Vector3.ZERO, 8)


func little_star(k: RoundKit, c: Array[Color]) -> void:
	_star(k, 5, 0.24, 0.125, 0.12, c[0])


func crown(k: RoundKit, c: Array[Color]) -> void:
	_slab(k, PackedVector2Array([Vector2(-0.5, -0.3), Vector2(-0.62, 0.34), Vector2(-0.27, 0.02), Vector2(0, 0.5), Vector2(0.27, 0.02), Vector2(0.62, 0.34), Vector2(0.5, -0.3)]), 0.24, c[0], Vector3.ZERO, 0.0, 1)
	k.box(Vector3(1.0, 0.18, 0.3), c[0].darkened(0.12), Vector3(0, -0.28, 0), Vector3.ZERO, 0.08)
	for tip: Vector3 in [Vector3(-0.6, 0.34, 0), Vector3(0, 0.5, 0), Vector3(0.6, 0.34, 0)] as Array[Vector3]:
		k.ball(Vector3.ONE * 0.17, ROSE, tip)
	for x: float in [-0.28, 0.0, 0.28]:
		k.ball(Vector3(0.12, 0.12, 0.1), c[1], Vector3(x, -0.28, 0.15))


# Lab

func dial(k: RoundKit, c: Array[Color]) -> void:
	_disc(k, 0.56, 0.2, c[0], Vector3(0, 0.05, -0.12), 28)
	_disc(k, 0.45, 0.06, WHITE, Vector3(0, 0.05, 0.06), 28)
	for i: int in 7:
		var way: float = deg_to_rad(-120.0 + 40.0 * i)
		k.box(Vector3(0.06, 0.13, 0.05), c[2] if i == 3 else INK, Vector3(sin(way) * 0.35, 0.05 + cos(way) * 0.35, 0.13), Vector3(0, 0, -rad_to_deg(way)), 0.02)
	k.box(Vector3(0.62, 0.14, 0.34), c[1], Vector3(0, -0.56, 0), Vector3.ZERO, 0.1)


func dial_needle(k: RoundKit, c: Array[Color]) -> void:
	_slab(k, PackedVector2Array([Vector2(-0.07, -0.1), Vector2(-0.02, 0.38), Vector2(0.02, 0.38), Vector2(0.07, -0.1)]), 0.06, c[2], Vector3(0, 0, 0.03), 0.0, 1)
	k.ball(Vector3(0.17, 0.17, 0.1), c[0], Vector3(0, 0, 0.05))


func brass_weight(k: RoundKit, c: Array[Color]) -> void:
	k.can(0.17, 0.15, 0.24, GOLD, Vector3(0, -0.2, 0))
	k.can(0.05, 0.05, 0.1, GOLD.darkened(0.2), Vector3(0, 0.02, 0))
	k.ball(Vector3(0.17, 0.13, 0.17), c[0], Vector3(0, 0.13, 0))


func die(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.78, 0.78, 0.78), c[0], Vector3.ZERO, Vector3.ZERO, 0.16, 0.14)
	for pip: Vector2 in [Vector2(-0.2, 0.2), Vector2(0.2, -0.2), Vector2.ZERO, Vector2(0.2, 0.2), Vector2(-0.2, -0.2)] as Array[Vector2]:
		k.ball(Vector3(0.15, 0.15, 0.06), WHITE, Vector3(pip.x, pip.y, 0.385))
	for pip: Vector2 in [Vector2(-0.2, 0.2), Vector2(0.2, -0.2), Vector2.ZERO] as Array[Vector2]:
		k.ball(Vector3(0.06, 0.15, 0.15), WHITE, Vector3(0.385, pip.y, pip.x))
		k.ball(Vector3(0.06, 0.15, 0.15), WHITE, Vector3(-0.385, pip.y, pip.x))
	for x: float in [-0.19, 0.19]:
		k.ball(Vector3(0.17, 0.06, 0.17), WHITE, Vector3(x, 0.385, x))
		k.ball(Vector3(0.17, 0.06, 0.17), WHITE, Vector3(x, -0.385, x))


func plus_minus(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.32, 0.1, 0.12), c[1], Vector3(0, 0.07, 0), Vector3.ZERO, 0.045)
	k.box(Vector3(0.1, 0.32, 0.12), c[1], Vector3(0, 0.07, 0), Vector3.ZERO, 0.045)
	k.box(Vector3(0.32, 0.1, 0.12), c[2], Vector3(0, -0.2, 0), Vector3.ZERO, 0.045)


func robot_head(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(1.0, 0.74, 0.6), c[0], Vector3(0, -0.06, 0), Vector3.ZERO, 0.2, 0.18)
	k.box(Vector3(0.76, 0.42, 0.1), INK, Vector3(0, -0.02, 0.28), Vector3.ZERO, 0.04, 0.04)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.19, 0.24, 0.08), c[1], Vector3(side * 0.19, 0.01, 0.34))
		k.can(0.13, 0.13, 0.14, c[2], Vector3(side * 0.47, -0.05, 0), Vector3(0, 0, -side * 90.0))
	k.box(Vector3(0.3, 0.05, 0.05), c[1], Vector3(0, -0.15, 0.335), Vector3.ZERO, 0.02)
	k.rod(Vector3(0, 0.28, 0), Vector3(0, 0.5, 0), 0.035, STEEL)
	k.ball(Vector3.ONE * 0.18, c[2], Vector3(0, 0.55, 0))


func little_robot(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.34, 0.26, 0.26), c[0], Vector3(0, 0.07, 0), Vector3.ZERO, 0.08, 0.07)
	_eyes(k, 0.075, 0.085, Vector3(0, 0.09, 0.13))
	k.ball(Vector3.ONE * 0.09, c[2], Vector3(0, 0.25, 0), Vector3.ZERO, 8)
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.15, 0.12, 0.2), c[1], Vector3(side * 0.1, -0.13, 0.03))


func open_book(k: RoundKit, c: Array[Color]) -> void:
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.64, 0.84, 0.08), c[0], Vector3(side * 0.31, 0, -0.06), Vector3(0, -side * 16.0, 0), 0.03)
		k.box(Vector3(0.56, 0.74, 0.12), WHITE, Vector3(side * 0.29, 0.01, 0.02), Vector3(0, -side * 16.0, 0), 0.03)
		for i: int in 3:
			if side < 0.0:
				k.box(Vector3(0.36 - 0.08 * (i % 2), 0.06, 0.04), INK, Vector3(-0.3, 0.2 - 0.18 * i, 0.09), Vector3(0, 16.0, 0), 0.015)
	# A balance on the other page.
	k.rod(Vector3(0.3, -0.18, 0.11), Vector3(0.3, 0.2, 0.11), 0.03, c[1])
	k.rod(Vector3(0.12, 0.17, 0.15), Vector3(0.48, 0.17, 0.06), 0.03, c[1])
	for x: float in [0.13, 0.47]:
		k.ball(Vector3(0.15, 0.1, 0.06), c[2], Vector3(x, 0.06, 0.21 - x * 0.3))
	k.box(Vector3(0.1, 0.24, 0.05), c[2], Vector3(0, -0.42, 0.05), Vector3.ZERO, 0.02)


func paper_page(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.32, 0.4, 0.05), WHITE, Vector3.ZERO, Vector3.ZERO, 0.02)
	k.box(Vector3(0.2, 0.05, 0.07), c[0], Vector3(0, 0.1, 0), Vector3.ZERO, 0.02)
	k.box(Vector3(0.2, 0.05, 0.07), c[1], Vector3(0, -0.02, 0), Vector3.ZERO, 0.02)


# Farm

func tarantula(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.66, 0.6, 0.5), c[0], Vector3(0, 0.14, -0.14), Vector3.ZERO, 16)
	k.ball(Vector3(0.52, 0.42, 0.42), c[1], Vector3(0, -0.14, 0.14), Vector3.ZERO, 14)
	_eyes(k, 0.11, 0.13, Vector3(0, -0.08, 0.33))
	for side: float in [-1.0, 1.0]:
		k.ball(Vector3(0.09, 0.06, 0.05), ROSE, Vector3(side * 0.2, -0.19, 0.3), Vector3.ZERO, 8)
		for i: int in 4:
			var out: float = [0.62, 0.72, 0.7, 0.56][i]
			var knee: float = [0.34, 0.2, 0.04, -0.12][i]
			var foot: float = [0.06, -0.2, -0.38, -0.5][i]
			k.tube(RoundKit.curve([Vector3(side * 0.18, -0.08, 0.08), Vector3(side * out * 0.68, knee, 0.1), Vector3(side * out, foot, 0.12)] as Array[Vector3], 4), 0.062, c[0], 7)
			k.ball(Vector3.ONE * 0.15, c[2], Vector3(side * out, foot, 0.12), Vector3.ZERO, 8)


func egg(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.19), Vector2(0.1, -0.165), Vector2(0.155, -0.07), Vector2(0.15, 0.03), Vector2(0.11, 0.13), Vector2(0.05, 0.19), Vector2(0, 0.205)] as Array[Vector2], [WHITE])
	for spot: Vector3 in [Vector3(-0.06, 0.05, 0.125), Vector3(0.07, -0.05, 0.13), Vector3(0.02, 0.12, 0.1)] as Array[Vector3]:
		k.ball(Vector3(0.055, 0.055, 0.04), c[2], spot, Vector3.ZERO, 8)


func sprout(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.84, 0.36, 0.5), c[1], Vector3(0, -0.46, 0), Vector3.ZERO, 14)
	k.ball(Vector3(0.3, 0.2, 0.3), c[1].lightened(0.12), Vector3(-0.24, -0.38, 0.14))
	k.tube(RoundKit.curve([Vector3(0, -0.4, 0), Vector3(0.05, -0.1, 0), Vector3(0, 0.16, 0)] as Array[Vector3], 5), 0.065, c[0].darkened(0.12), 8)
	_blade(k, 0.66, 0.46, c[0], Vector3(0, 0.12, 0), 34.0, 0.14)
	_blade(k, 0.62, 0.42, c[0].lightened(0.16), Vector3(0, 0.1, 0.02), 150.0, 0.14)
	_blade(k, 0.3, 0.2, c[2], Vector3(0, 0.14, 0.03), 88.0, 0.12)


func carrot(k: RoundKit, _c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.24), Vector2(0.03, -0.22), Vector2(0.1, 0.0), Vector2(0.125, 0.09), Vector2(0.08, 0.13), Vector2(0, 0.14)] as Array[Vector2], [Color("#ff8b3e")], Vector3.ZERO, Vector3.ZERO, 12)
	for angle: float in [60.0, 90.0, 120.0]:
		_blade(k, 0.2, 0.1, Color("#6cc24a"), Vector3(0, 0.11, 0), angle, 0.06)


func lettuce_pot(k: RoundKit, c: Array[Color]) -> void:
	k.can(0.32, 0.42, 0.4, c[1], Vector3(0, -0.58, 0), Vector3.ZERO, 18)
	k.ring(0.41, 0.055, WHITE, Vector3(0, -0.2, 0))
	_slab(k, PackedVector2Array([Vector2(-0.3, -0.03), Vector2(-0.1, 0.06), Vector2(0.1, -0.03), Vector2(0.3, 0.06), Vector2(0.27, -0.16), Vector2(-0.27, -0.16)]), 0.12, c[2], Vector3(0, -0.32, 0.34), 0.0, 1)
	for leaf: Vector3 in [Vector3(-0.28, 0.06, 0), Vector3(0.28, 0.06, 0), Vector3(-0.15, 0.2, -0.1), Vector3(0.16, 0.22, -0.1), Vector3(0, 0.3, -0.06)] as Array[Vector3]:
		k.ball(Vector3(0.4, 0.5, 0.26), c[0].darkened(0.1), leaf, Vector3(0, 0, -leaf.x * 70.0))
	k.ball(Vector3(0.46, 0.44, 0.36), c[0].lightened(0.22), Vector3(0, 0.02, 0.14))


func drop(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.18), Vector2(0.09, -0.16), Vector2(0.14, -0.07), Vector2(0.12, 0.02), Vector2(0.05, 0.14), Vector2(0, 0.22)] as Array[Vector2], [c[2]], Vector3.ZERO, Vector3.ZERO, 12)
	k.ball(Vector3(0.06, 0.08, 0.04), WHITE, Vector3(-0.05, -0.02, 0.11), Vector3.ZERO, 8)


func big_paw(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(1.1, 1.02, 0.3), c[1], Vector3(0, 0, -0.14), Vector3.ZERO, 22)
	_paw(k, 0.98, c[0], c[0])
	k.ball(Vector3(0.3, 0.22, 0.12), c[2], Vector3(0, -0.2, 0.1))


func small_paw(k: RoundKit, c: Array[Color]) -> void:
	_paw(k, 0.42, c[0], c[2])


func frying_pan(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.06), Vector2(0.44, -0.06), Vector2(0.54, 0.1), Vector2(0.5, 0.12), Vector2(0.42, 0.0), Vector2(0, 0.0)] as Array[Vector2], [c[1]], Vector3(-0.12, 0, 0), Vector3(62, 0, 0), 24)
	_disc(k, 0.42, 0.05, c[1].lightened(0.18), Vector3(-0.12, 0, -0.02), 22)
	k.frame = RoundKit.pose(Vector3(0.38, 0.1, 0.03), Vector3(0, 0, 20))
	k.box(Vector3(0.58, 0.15, 0.13), c[2], Vector3(0.26, 0, 0), Vector3.ZERO, 0.05)
	k.frame = Transform3D.IDENTITY


func fried_egg(k: RoundKit, c: Array[Color]) -> void:
	_slab(k, PackedVector2Array([Vector2(-0.3, 0.05), Vector2(-0.14, 0.25), Vector2(0.12, 0.2), Vector2(0.31, 0.06), Vector2(0.2, -0.2), Vector2(-0.05, -0.19), Vector2(-0.24, -0.22)]), 0.12, WHITE)
	k.ball(Vector3(0.24, 0.24, 0.2), c[0], Vector3(0, 0, 0.06))


func steam(k: RoundKit, _c: Array[Color]) -> void:
	k.tube(RoundKit.curve([Vector3(0, -0.24, 0), Vector3(0.1, -0.12, 0), Vector3(-0.08, 0.04, 0), Vector3(0.06, 0.18, 0), Vector3(0.0, 0.27, 0)] as Array[Vector3], 4), 0.07, WHITE, 8, 0.5)


func big_fish(k: RoundKit, c: Array[Color]) -> void:
	_fish(k, 1.0, c[0], c[1], c[2])


func small_fish(k: RoundKit, c: Array[Color]) -> void:
	_fish(k, 0.48, c[1], c[0], c[2])


# Field

func field_flag(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.8, 0.26, 0.5), c[2], Vector3(-0.06, -0.56, 0), Vector3.ZERO, 14)
	k.rod(Vector3(-0.3, -0.52, 0), Vector3(-0.3, 0.56, 0), 0.05, WHITE)
	k.ball(Vector3.ONE * 0.16, GOLD, Vector3(-0.3, 0.6, 0))
	_slab(k, PackedVector2Array([Vector2(-0.28, 0.5), Vector2(0.05, 0.56), Vector2(0.3, 0.46), Vector2(0.58, 0.52), Vector2(0.42, 0.24), Vector2(0.58, -0.04), Vector2(0.28, -0.08), Vector2(0.02, 0.0), Vector2(-0.28, -0.06)]), 0.12, c[0], Vector3.ZERO, 0.0, 1)
	_star(k, 5, 0.17, 0.09, 0.1, WHITE, Vector3(0.06, 0.24, 0.05))


func survey_peg(k: RoundKit, c: Array[Color]) -> void:
	k.rod(Vector3(0, -0.24, 0), Vector3(0, 0.22, 0), 0.035, PALE_WOOD)
	_slab(k, PackedVector2Array([Vector2(0, 0.24), Vector2(0.28, 0.12), Vector2(0, 0.0)]), 0.08, c[1], Vector3.ZERO, 0.0, 1)


func spade(k: RoundKit, c: Array[Color]) -> void:
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, -28))
	k.rod(Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), 0.055, PALE_WOOD)
	k.tube(RoundKit.curve([Vector3(0, 0.46, 0), Vector3(-0.15, 0.56, 0), Vector3(-0.12, 0.68, 0), Vector3(0.12, 0.68, 0), Vector3(0.15, 0.56, 0), Vector3(0, 0.46, 0)] as Array[Vector3], 4), 0.045, c[0], 7)
	_slab(k, PackedVector2Array([Vector2(-0.25, -0.06), Vector2(0.25, -0.06), Vector2(0.27, -0.36), Vector2(0, -0.7), Vector2(-0.27, -0.36)]), 0.13, STEEL, Vector3.ZERO, 0.0, 1)
	k.ball(Vector3(0.34, 0.2, 0.24), c[1], Vector3(0, -0.34, 0.09))
	k.ball(Vector3(0.2, 0.16, 0.2), c[1].lightened(0.14), Vector3(-0.1, -0.26, 0.12))
	k.frame = Transform3D.IDENTITY


func clod(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.32, 0.27, 0.27), c[1], Vector3.ZERO, Vector3.ZERO, 9)
	k.ball(Vector3(0.2, 0.18, 0.2), c[1].lightened(0.16), Vector3(0.1, 0.09, 0.07), Vector3.ZERO, 8)
	k.ball(Vector3(0.15, 0.13, 0.14), c[1].darkened(0.14), Vector3(-0.12, -0.08, 0.07), Vector3.ZERO, 8)


func big_wheel(k: RoundKit, c: Array[Color]) -> void:
	_wheel(k, 0.56, INK, c[0], c[1])


func dust_puff(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.26, 0.24, 0.22), c[2], Vector3(0, 0.02, 0), Vector3.ZERO, 10)
	k.ball(Vector3(0.2, 0.18, 0.18), c[2].lightened(0.2), Vector3(-0.14, -0.04, 0.03), Vector3.ZERO, 9)
	k.ball(Vector3(0.18, 0.16, 0.16), c[2].darkened(0.06), Vector3(0.14, -0.05, 0.02), Vector3.ZERO, 9)


func shuttle(k: RoundKit, c: Array[Color]) -> void:
	# It flies along +X.
	k.lathe([Vector2(0, -0.5), Vector2(0.17, -0.48), Vector2(0.26, -0.2), Vector2(0.26, 0.12), Vector2(0.15, 0.42), Vector2(0.06, 0.56), Vector2(0, 0.58)] as Array[Vector2], [WHITE, WHITE, WHITE, c[0], c[0], c[0]] as Array[Color], Vector3.ZERO, Vector3(0, 0, -90), 18)
	k.ball(Vector3(0.24, 0.22, 0.12), c[2], Vector3(0.06, 0.04, 0.22))
	_hoop(k, 0.12, 0.03, c[0], Vector3(0.06, 0.04, 0.25), 14)
	_slab(k, PackedVector2Array([Vector2(-0.46, 0.16), Vector2(-0.64, 0.5), Vector2(-0.4, 0.48), Vector2(-0.1, 0.2)]), 0.12, c[0], Vector3.ZERO, 0.0, 1)
	_slab(k, PackedVector2Array([Vector2(-0.46, -0.16), Vector2(-0.64, -0.5), Vector2(-0.4, -0.48), Vector2(-0.1, -0.2)]), 0.12, c[0], Vector3.ZERO, 0.0, 1)
	k.ball(Vector3(0.34, 0.24, 0.22), GOLD, Vector3(-0.6, 0, 0))


func cloud(k: RoundKit, _c: Array[Color]) -> void:
	k.ball(Vector3(0.28, 0.26, 0.2), WHITE, Vector3(0, 0.04, 0), Vector3.ZERO, 10)
	k.ball(Vector3(0.22, 0.18, 0.18), WHITE, Vector3(-0.16, -0.03, 0), Vector3.ZERO, 9)
	k.ball(Vector3(0.22, 0.18, 0.18), WHITE, Vector3(0.16, -0.03, 0), Vector3.ZERO, 9)


func magnifier(k: RoundKit, c: Array[Color]) -> void:
	_hoop(k, 0.38, 0.075, c[0], Vector3(-0.1, 0.14, 0), 26)
	_disc(k, 0.35, 0.03, Color("#cdeffc"), Vector3(-0.1, 0.14, -0.1), 22)
	k.frame = Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.13, 0.02))
	_gem(k, 0.5, c[1], c[1].lightened(0.35))
	k.frame = Transform3D.IDENTITY
	k.rod(Vector3(0.2, -0.16, 0), Vector3(0.5, -0.5, 0), 0.085, WOOD)
	k.ball(Vector3.ONE * 0.19, c[0], Vector3(0.51, -0.51, 0))


func small_gem(k: RoundKit, c: Array[Color]) -> void:
	_gem(k, 0.44, c[2], c[2].lightened(0.4))


func pickaxe(k: RoundKit, c: Array[Color]) -> void:
	k.rod(Vector3(0, -0.62, 0), Vector3(0, 0.38, 0), 0.06, WOOD)
	_slab(k, PackedVector2Array([Vector2(-0.64, 0.06), Vector2(-0.34, 0.36), Vector2(0, 0.46), Vector2(0.34, 0.36), Vector2(0.64, 0.06), Vector2(0.3, 0.2), Vector2(0, 0.25), Vector2(-0.3, 0.2)]), 0.17, STEEL, Vector3.ZERO, 0.0, 1)
	k.box(Vector3(0.2, 0.26, 0.24), c[0], Vector3(0, 0.34, 0), Vector3.ZERO, 0.06)
	k.can(0.075, 0.08, 0.2, c[0], Vector3(0, -0.64, 0))


func rock_chunk(k: RoundKit, c: Array[Color]) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, -0.14), Vector2(0.16, -0.1), Vector2(0.19, 0.04), Vector2(0.1, 0.16), Vector2(0, 0.17)] as Array[Vector2]:
		var row := PackedVector3Array()
		for j: int in 6:
			var way: float = TAU * j / 6.0
			row.append(Vector3(cos(way) * step.x * (1.0 + 0.22 * (j % 2)), step.y, sin(way) * step.x))
		rows.append(row)
	k.skin(rows, [c[1].darkened(0.1), c[1], c[1].lightened(0.15), c[1].lightened(0.3)] as Array[Color], true, RoundKit.MATTE, false, false, false, true)


func little_house(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.8, 0.6, 0.6), WHITE, Vector3(0, -0.24, 0), Vector3.ZERO, 0.08, 0.06)
	_slab(k, PackedVector2Array([Vector2(-0.6, 0.0), Vector2(0, 0.56), Vector2(0.6, 0.0), Vector2(0.5, -0.06), Vector2(-0.5, -0.06)]), 0.76, c[0], Vector3.ZERO, 0.0, 1, 0.95)
	k.box(Vector3(0.24, 0.38, 0.1), c[1], Vector3(-0.14, -0.35, 0.3), Vector3.ZERO, 0.04, 0.05)
	k.ball(Vector3.ONE * 0.06, GOLD, Vector3(-0.06, -0.35, 0.37), Vector3.ZERO, 8)
	k.box(Vector3(0.2, 0.2, 0.08), c[2], Vector3(0.22, -0.2, 0.3), Vector3.ZERO, 0.03, 0.03)
	k.box(Vector3(0.15, 0.3, 0.15), c[1], Vector3(0.32, 0.4, -0.05), Vector3.ZERO, 0.04)


func brick(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.4, 0.2, 0.24), c[1], Vector3.ZERO, Vector3.ZERO, 0.05, 0.045)
	k.box(Vector3(0.24, 0.07, 0.27), c[1].darkened(0.14), Vector3.ZERO, Vector3.ZERO, 0.03, 0.02)


# On foot

func cave_helmet(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.1), Vector2(0.52, -0.1), Vector2(0.53, 0.04), Vector2(0.44, 0.32), Vector2(0.24, 0.48), Vector2(0, 0.53)] as Array[Vector2], [c[0]], Vector3(0, -0.12, 0), Vector3.ZERO, 22)
	k.can(0.64, 0.62, 0.1, c[1], Vector3(0, -0.28, 0.06), Vector3(8, 0, 0), 24)
	k.box(Vector3(0.14, 0.5, 0.9), c[1], Vector3(0, 0.14, 0), Vector3.ZERO, 0.06, 0.06)
	_disc(k, 0.2, 0.2, INK, Vector3(0, 0.06, 0.42), 16)
	_disc(k, 0.155, 0.06, c[2], Vector3(0, 0.06, 0.6), 16)


func bat(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(0.2, 0.24, 0.2), c[3])
	for side: float in [-1.0, 1.0]:
		k.can(0.045, 0.01, 0.12, c[3], Vector3(side * 0.06, 0.08, 0), Vector3(0, 0, -side * 14.0), 8)
		_slab(k, PackedVector2Array([Vector2(side * 0.06, 0.05), Vector2(side * 0.24, 0.17), Vector2(side * 0.4, 0.04), Vector2(side * 0.3, -0.03), Vector2(side * 0.22, -0.11), Vector2(side * 0.15, -0.04), Vector2(side * 0.06, -0.06)]), 0.07, c[3].lightened(0.14), Vector3.ZERO, 0.0, 1)
	_eyes(k, 0.045, 0.06, Vector3(0, 0.03, 0.09))


func rope_coil(k: RoundKit, c: Array[Color]) -> void:
	for i: int in 3:
		_hoop(k, 0.36 + 0.03 * (i % 2), 0.075, c[0] if i != 1 else c[0].lightened(0.18), Vector3(0, 0.04, -0.12 + 0.12 * i), 26)
	for i: int in 3:
		k.box(Vector3(0.3, 0.09, 0.44), c[1], Vector3(0, -0.24 - 0.09 * i, 0), Vector3.ZERO, 0.04)
	k.tube(RoundKit.curve([Vector3(0.1, -0.44, 0.05), Vector3(0.3, -0.5, 0.08), Vector3(0.44, -0.66, 0.05)] as Array[Vector3], 4), 0.07, c[0], 8)
	_hoop(k, 0.13, 0.045, STEEL, Vector3(0, 0.56, 0), 16)


func carabiner(k: RoundKit, c: Array[Color]) -> void:
	k.tube(RoundKit.curve([Vector3(0.1, 0.1, 0), Vector3(0.06, 0.2, 0), Vector3(-0.08, 0.2, 0), Vector3(-0.13, 0.08, 0), Vector3(-0.1, -0.16, 0), Vector3(0, -0.22, 0), Vector3(0.1, -0.16, 0)] as Array[Vector3], 4), 0.045, c[2], 8)
	k.rod(Vector3(0.1, 0.12, 0), Vector3(0.1, -0.16, 0), 0.036, WHITE)


func compass(k: RoundKit, c: Array[Color]) -> void:
	_disc(k, 0.54, 0.22, c[0], Vector3(0, -0.05, -0.14), 28)
	_disc(k, 0.43, 0.06, WHITE, Vector3(0, -0.05, 0.06), 28)
	for i: int in 4:
		var way: float = TAU * i / 4.0
		k.ball(Vector3(0.09, 0.09, 0.05), c[2] if i == 0 else INK, Vector3(sin(way) * 0.35, cos(way) * 0.35 - 0.05, 0.13), Vector3.ZERO, 8)
	_hoop(k, 0.11, 0.045, c[0], Vector3(0, 0.58, -0.03), 16)


func compass_needle(k: RoundKit, c: Array[Color]) -> void:
	_slab(k, PackedVector2Array([Vector2(-0.1, 0), Vector2(0, 0.34), Vector2(0.1, 0)]), 0.08, c[2], Vector3(0, 0, 0.04), 0.0, 1)
	_slab(k, PackedVector2Array([Vector2(-0.1, 0), Vector2(0, -0.34), Vector2(0.1, 0)]), 0.08, c[1], Vector3(0, 0, 0.04), 0.0, 1)
	k.ball(Vector3(0.11, 0.11, 0.09), GOLD, Vector3(0, 0, 0.07), Vector3.ZERO, 10)


func arrow(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.11, 0.24, 0.11), c[1], Vector3(0, -0.11, 0), Vector3.ZERO, 0.04)
	_slab(k, PackedVector2Array([Vector2(-0.21, 0.0), Vector2(0, 0.27), Vector2(0.21, 0.0)]), 0.12, c[1], Vector3.ZERO, 0.0, 1)


func space_helmet(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3(1.04, 0.98, 0.9), WHITE, Vector3(0, 0.08, -0.04), Vector3.ZERO, 22)
	k.ball(Vector3(0.78, 0.6, 0.4), INK, Vector3(0, 0.08, 0.27), Vector3.ZERO, 18)
	k.ball(Vector3(0.7, 0.52, 0.38), c[0], Vector3(0, 0.08, 0.3), Vector3.ZERO, 18)
	k.ball(Vector3(0.22, 0.12, 0.08), WHITE, Vector3(-0.16, 0.2, 0.46), Vector3(0, 0, 25))
	k.can(0.44, 0.46, 0.16, c[1], Vector3(0, -0.56, -0.02), Vector3.ZERO, 20)
	for side: float in [-1.0, 1.0]:
		k.can(0.16, 0.13, 0.12, c[1], Vector3(side * 0.48, 0.06, -0.04), Vector3(0, 0, -side * 90.0))


func bubble(k: RoundKit, c: Array[Color]) -> void:
	k.ball(Vector3.ONE * 0.34, c[2], Vector3.ZERO, Vector3.ZERO, 14)
	k.ball(Vector3(0.1, 0.13, 0.05), WHITE, Vector3(-0.07, 0.06, 0.145), Vector3(0, 0, -30), 8)


func padlock(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.86, 0.66, 0.34), c[0], Vector3(0, -0.24, 0), Vector3.ZERO, 0.16, 0.1)
	_disc(k, 0.12, 0.06, INK, Vector3(0, -0.17, 0.15), 14)
	k.box(Vector3(0.1, 0.24, 0.06), INK, Vector3(0, -0.3, 0.18), Vector3.ZERO, 0.02)


func shackle(k: RoundKit, _c: Array[Color]) -> void:
	# It turns about its right leg.
	k.tube(RoundKit.curve([Vector3(0, -0.12, 0), Vector3(0, 0.22, 0), Vector3(-0.12, 0.44, 0), Vector3(-0.26, 0.5, 0), Vector3(-0.4, 0.44, 0), Vector3(-0.52, 0.22, 0), Vector3(-0.52, 0.02, 0)] as Array[Vector3], 5), 0.085, STEEL, 9)


func small_key(k: RoundKit, c: Array[Color]) -> void:
	_hoop(k, 0.1, 0.042, c[1], Vector3(0, -0.16, 0), 14)
	k.rod(Vector3(0, -0.07, 0), Vector3(0, 0.26, 0), 0.036, c[1])
	for y: float in [0.13, 0.23]:
		k.box(Vector3(0.13, 0.055, 0.07), c[1], Vector3(0.07, y, 0), Vector3.ZERO, 0.02)


func light_bulb(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.24), Vector2(0.17, -0.22), Vector2(0.22, -0.08), Vector2(0.4, 0.14), Vector2(0.42, 0.32), Vector2(0.28, 0.53), Vector2(0, 0.61)] as Array[Vector2], [c[0]], Vector3.ZERO, Vector3.ZERO, 20)
	k.ball(Vector3(0.14, 0.22, 0.06), WHITE, Vector3(-0.18, 0.34, 0.31), Vector3(0, 0, -24))
	for i: int in 3:
		k.ring(0.17, 0.06, STEEL if i % 2 == 0 else STEEL.darkened(0.2), Vector3(0, -0.28 - 0.1 * i, 0), Vector3.ZERO, 16)
	k.ball(Vector3(0.22, 0.14, 0.22), INK, Vector3(0, -0.56, 0))
	k.tube([Vector3(-0.15, 0.0, 0.32), Vector3(-0.07, 0.2, 0.4), Vector3(0, 0.04, 0.38), Vector3(0.07, 0.2, 0.4), Vector3(0.15, 0.0, 0.32)] as Array[Vector3], 0.032, c[1], 6)


func small_bolt(k: RoundKit, c: Array[Color]) -> void:
	_bolt(k, 0.4, c[2], 0.11)


func find_box(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.96, 0.54, 0.6), c[0], Vector3(0, -0.28, 0), Vector3.ZERO, 0.06, 0.05)
	k.box(Vector3(0.78, 0.1, 0.44), INK, Vector3(0, -0.02, 0.0), Vector3.ZERO, 0.04, 0.03)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.38, 0.06, 0.6), c[0].lightened(0.18), Vector3(side * 0.6, 0.08, 0), Vector3(0, 0, side * 32.0), 0.03)
	k.box(Vector3(0.18, 0.56, 0.62), c[1], Vector3(0, -0.28, 0), Vector3.ZERO, 0.03, 0.03)
	# What someone left behind: an old teapot.
	k.ball(Vector3(0.44, 0.38, 0.34), c[2], Vector3(0, 0.2, 0))
	k.ball(Vector3.ONE * 0.1, GOLD, Vector3(0, 0.42, 0), Vector3.ZERO, 8)
	k.tube([Vector3(0.18, 0.16, 0), Vector3(0.3, 0.24, 0), Vector3(0.34, 0.36, 0)] as Array[Vector3], 0.05, c[2], 7)
	k.tube(RoundKit.curve([Vector3(-0.18, 0.3, 0), Vector3(-0.34, 0.3, 0), Vector3(-0.32, 0.12, 0), Vector3(-0.18, 0.12, 0)] as Array[Vector3], 4), 0.035, c[2], 7)


func hex_nut(k: RoundKit, c: Array[Color]) -> void:
	_nut(k, 0.19, 0.15, c[1], INK)


func old_urn(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.58), Vector2(0.22, -0.58), Vector2(0.2, -0.5), Vector2(0.4, -0.18), Vector2(0.42, 0.04), Vector2(0.3, 0.24), Vector2(0.16, 0.34), Vector2(0.16, 0.46), Vector2(0.26, 0.54), Vector2(0.24, 0.58), Vector2(0, 0.56)] as Array[Vector2],
		[c[0], c[0], c[0], c[1], c[0], c[2], c[0], c[0], c[0], INK] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	for side: float in [-1.0, 1.0]:
		k.tube(RoundKit.curve([Vector3(side * 0.17, 0.42, 0), Vector3(side * 0.44, 0.4, 0), Vector3(side * 0.44, 0.18, 0), Vector3(side * 0.34, 0.14, 0)] as Array[Vector3], 4), 0.05, c[0].darkened(0.1), 7)
	for i: int in 5:
		var way: float = -0.9 + 0.45 * i
		k.ball(Vector3(0.09, 0.09, 0.06), WHITE, Vector3(sin(way) * 0.43, -0.07, cos(way) * 0.43), Vector3(0, rad_to_deg(way), 0), 8)


func shard(k: RoundKit, c: Array[Color]) -> void:
	_slab(k, PackedVector2Array([Vector2(-0.18, -0.1), Vector2(-0.06, 0.2), Vector2(0.16, 0.12), Vector2(0.2, -0.12)]), 0.09, c[0], Vector3.ZERO, 0.0, 1)
	k.box(Vector3(0.22, 0.05, 0.11), c[1], Vector3(0.02, 0.0, 0), Vector3(0, 0, -10), 0.02)


func sneaker(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(1.06, 0.16, 0.4), WHITE, Vector3(0, -0.38, 0), Vector3.ZERO, 0.19, 0.07)
	_slab(k, PackedVector2Array([Vector2(-0.5, -0.3), Vector2(-0.52, 0.2), Vector2(-0.4, 0.34), Vector2(-0.06, 0.3), Vector2(0.06, 0.06), Vector2(0.4, -0.06), Vector2(0.56, -0.2), Vector2(0.52, -0.34)]), 0.4, c[0], Vector3.ZERO, 0.0, 1)
	k.ball(Vector3(0.36, 0.16, 0.28), INK, Vector3(-0.27, 0.26, 0))
	for i: int in 3:
		k.box(Vector3(0.18, 0.05, 0.44), WHITE, Vector3(0.0 + 0.11 * i, 0.12 - 0.07 * i, 0), Vector3(0, 0, -52), 0.02)
	# A small wing at the heel.
	for i: int in 3:
		_blade(k, 0.5 - 0.1 * i, 0.19, c[2], Vector3(-0.26, -0.12 - 0.06 * i, 0.22), 128.0 + 20.0 * i, 0.1)


func wind_line(k: RoundKit, c: Array[Color]) -> void:
	k.tube(RoundKit.curve([Vector3(0.32, 0, 0), Vector3(-0.08, 0, 0), Vector3(-0.22, 0.05, 0), Vector3(-0.2, 0.17, 0), Vector3(-0.1, 0.16, 0)] as Array[Vector3], 4), 0.045, c[1], 7)


# Craft

func wrench(k: RoundKit, c: Array[Color]) -> void:
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, 35))
	k.box(Vector3(0.19, 0.86, 0.16), c[0], Vector3(0, -0.16, 0), Vector3.ZERO, 0.07)
	_slab(k, PackedVector2Array([Vector2(-0.12, 0.16), Vector2(-0.32, 0.36), Vector2(-0.3, 0.66), Vector2(-0.15, 0.74), Vector2(-0.12, 0.44), Vector2(0.0, 0.38)]), 0.2, STEEL, Vector3.ZERO, 0.0, 1)
	_slab(k, PackedVector2Array([Vector2(0.12, 0.16), Vector2(0.32, 0.36), Vector2(0.3, 0.66), Vector2(0.15, 0.74), Vector2(0.12, 0.44), Vector2(0.0, 0.38)]), 0.2, STEEL, Vector3.ZERO, 0.0, 1)
	k.ball(Vector3(0.38, 0.32, 0.2), STEEL, Vector3(0, 0.27, 0))
	_hoop(k, 0.13, 0.07, STEEL, Vector3(0, -0.62, 0), 16)
	k.frame = Transform3D.IDENTITY


func small_cog(k: RoundKit, c: Array[Color]) -> void:
	_cog(k, 0.2, 8, 0.12, c[1], INK)


func printer(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(1.06, 0.2, 0.56), c[0], Vector3(0, -0.5, 0), Vector3.ZERO, 0.1, 0.07)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.13, 0.92, 0.18), c[0], Vector3(side * 0.44, 0.0, -0.06), Vector3.ZERO, 0.05)
	k.box(Vector3(1.02, 0.17, 0.24), c[0], Vector3(0, 0.5, -0.06), Vector3.ZERO, 0.07)
	k.box(Vector3(0.28, 0.26, 0.28), INK, Vector3(0, 0.34, 0.02), Vector3.ZERO, 0.07)
	k.can(0.02, 0.09, 0.14, GOLD, Vector3(0, 0.1, 0.02), Vector3.ZERO, 12)
	# The cup it is printing, layer by layer.
	for i: int in 4:
		k.ring(0.17 + 0.015 * i, 0.055, c[2] if i % 2 == 0 else c[2].lightened(0.22), Vector3(0, -0.35 + 0.095 * i, 0.03), Vector3.ZERO, 18)
	_disc(k, 0.06, 0.05, c[1], Vector3(0.34, -0.5, 0.27), 12)


func small_cube(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3.ONE * 0.25, c[1], Vector3.ZERO, Vector3(18, 32, 0), 0.05, 0.05)


func anvil(k: RoundKit, c: Array[Color]) -> void:
	k.box(Vector3(0.62, 0.18, 0.44), c[1], Vector3(0, -0.56, 0), Vector3.ZERO, 0.08)
	k.can(0.24, 0.2, 0.24, c[1], Vector3(0, -0.5, 0), Vector3.ZERO, 14)
	k.box(Vector3(0.78, 0.24, 0.42), c[1].lightened(0.1), Vector3(0.06, -0.18, 0), Vector3.ZERO, 0.07)
	k.can(0.14, 0.02, 0.36, c[1].lightened(0.1), Vector3(-0.3, -0.15, 0), Vector3(0, 0, 90), 12)
	k.box(Vector3(0.46, 0.09, 0.13), c[2], Vector3(0.06, -0.03, 0.04), Vector3.ZERO, 0.03)


func hammer(k: RoundKit, c: Array[Color]) -> void:
	# It turns about the end of its handle and points left.
	k.rod(Vector3.ZERO, Vector3(-0.66, 0, 0), 0.055, WOOD)
	k.box(Vector3(0.26, 0.46, 0.28), c[0], Vector3(-0.62, 0, 0), Vector3.ZERO, 0.08, 0.06)
	k.box(Vector3(0.28, 0.1, 0.3), STEEL, Vector3(-0.62, -0.21, 0), Vector3.ZERO, 0.08, 0.03)


func hot_spark(k: RoundKit, c: Array[Color]) -> void:
	k.lathe([Vector2(0, -0.24), Vector2(0.03, -0.14), Vector2(0.08, 0.04), Vector2(0.07, 0.12), Vector2(0, 0.17)] as Array[Vector2], [c[2], c[2], GOLD, WHITE] as Array[Color], Vector3.ZERO, Vector3.ZERO, 8)


# Social

func big_coin(k: RoundKit, c: Array[Color]) -> void:
	_disc(k, 0.56, 0.16, c[0], Vector3(0, 0, -0.08), 30)
	_disc(k, 0.45, 0.2, c[0].lightened(0.25), Vector3(0, 0, -0.1), 28)
	for side: float in [-1.0, 1.0]:
		_star(k, 5, 0.3, 0.155, 0.1, c[1], Vector3(0, 0, side * 0.1))


func coin_stack(k: RoundKit, c: Array[Color]) -> void:
	for i: int in 3:
		k.can(0.19, 0.19, 0.1, c[0] if i % 2 == 0 else c[0].lightened(0.3), Vector3(0.02 * (i % 2), -0.15 + 0.1 * i, 0), Vector3.ZERO, 16)


func speech_heart(k: RoundKit, c: Array[Color]) -> void:
	_heart(k, 1.12, c[0], Vector3.ZERO)
	k.ball(Vector3(0.24, 0.16, 0.1), c[0].lightened(0.55), Vector3(-0.25, 0.25, 0.17), Vector3(0, 0, 35))
	_eyes(k, 0.15, 0.13, Vector3(0, 0.03, 0.21))
	k.tube(RoundKit.curve([Vector3(-0.1, -0.12, 0.22), Vector3(0, -0.18, 0.23), Vector3(0.1, -0.12, 0.22)] as Array[Vector3], 4), 0.03, INK, 6)


func small_heart(k: RoundKit, c: Array[Color]) -> void:
	_heart(k, 0.36, c[1])


func paint_brush(k: RoundKit, c: Array[Color]) -> void:
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 0, 38))
	k.lathe([Vector2(0, 0.0), Vector2(0.09, 0.0), Vector2(0.06, 0.3), Vector2(0.1, 0.56), Vector2(0.05, 0.7), Vector2(0, 0.71)] as Array[Vector2], [c[0]], Vector3.ZERO, Vector3.ZERO, 12)
	k.can(0.15, 0.13, 0.24, STEEL, Vector3(0, -0.2, 0))
	k.lathe([Vector2(0, -0.66), Vector2(0.07, -0.54), Vector2(0.19, -0.36), Vector2(0.15, -0.18), Vector2(0, -0.18)] as Array[Vector2], [c[1], c[1], PALE_WOOD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 14)
	k.frame = Transform3D.IDENTITY


func paint_dab(k: RoundKit, _c: Array[Color]) -> void:
	# White: each one is tinted.
	k.ball(Vector3(0.36, 0.3, 0.14), WHITE)
	for bit: Vector3 in [Vector3(-0.2, 0.08, 0.13), Vector3(0.18, 0.13, 0.12), Vector3(0.14, -0.14, 0.15), Vector3(-0.1, -0.16, 0.11)] as Array[Vector3]:
		k.ball(Vector3(bit.z, bit.z, 0.1), WHITE, Vector3(bit.x, bit.y, 0), Vector3.ZERO, 8)
