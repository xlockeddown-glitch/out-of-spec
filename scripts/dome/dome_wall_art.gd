class_name DomeWallArt
extends RefCounted
## Wall pieces face +Z. All the moving parts have their own cached mesh.

const FACE := Vector3(90, 0, 0)
const CREAM := Color("#ffe5b7")
const PAPER := Color("#fff2d9")
const HONEY := Color("#dfa572")
const CEDAR := Color("#ad6043")
const BARK := Color("#643946")
const PLUM := Color("#804962")
const SAGE := Color("#8eaa7c")
const INK := Color("#414055")
const BRASS := Color("#db9951")


## A continuous rolled lip around a recessed field. Depths are back, crest and field.
static func _frame(k: RoundKit, size: Vector2, lip: float, depths: Vector3, rim: Color, field: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, depths.x), Vector2(0, depths.z), Vector2(0.24, depths.y),
			Vector2(0.76, depths.y), Vector2(1, depths.z)]:
		var row := PackedVector3Array()
		var radius := lip * (1.2 - step.x)
		for j: int in 12:
			var a := (j / 3 + (j % 3) * 0.5) * PI / 2.0
			var corner := Vector2(1 if j < 3 or j >= 9 else -1, 1 if j < 6 else -1)
			var p := corner * (size * 0.5 - Vector2.ONE * lip * 1.2) + Vector2.from_angle(a) * radius
			row.append(Vector3(p.x, p.y, step.y))
		rows.append(row)
	for back: bool in [true, false]:
		var hub := PackedVector3Array()
		hub.resize(12)
		hub.fill(Vector3.BACK * (depths.x if back else depths.z))
		rows.insert(0 if back else rows.size(), hub)
	k.skin(rows, [BARK, rim.darkened(0.32), rim, rim.lightened(0.19), rim.darkened(0.23), field])


## Pull the bottom corner up and in, leaving a gentle wave under the writing.
static func _sheet(k: RoundKit, size: Vector2, tint: Color, lift: float, at: Vector3 = Vector3.ZERO) -> void:
	var rows: Array[PackedVector3Array] = []
	for v: float in [0.0, 0.12, 0.32, 0.62, 1.0]:
		var row := PackedVector3Array()
		for u: float in [0.0, 0.4, 0.78, 0.92, 1.0]:
			var curl := lift * pow(maxf(1.0 - (1.0 - u) * 8.0 - v * 5.0, 0.0), 2)
			row.append(at + Vector3((u - 0.5) * size.x - curl * 0.35, (v - 0.5) * size.y + curl * 0.65,
				curl + 0.0015 * sin(u * TAU + v)))
		rows.append(row)
	k.skin_from(rows, [tint.darkened(0.06), tint, tint, tint.lightened(0.04)], Vector3.FORWARD)


static func _pin(k: RoundKit, y: float, tint: Color) -> void:
	k.rod(Vector3(0, y, -0.024), Vector3(0, y, 0.014), 0.007, BARK)
	k.ball(Vector3(0.044, 0.044, 0.032), tint, Vector3(0, y, 0.015), FACE, 10, RoundKit.GLASS)


static func cork(k: RoundKit) -> void:
	_frame(k, Vector2(0.82, 0.92), 0.055, Vector3(-0.015, 0.048, 0.01), CEDAR, BARK)
	var rows: Array[PackedVector3Array] = []
	for i: int in 9:
		var row := PackedVector3Array()
		for j: int in 9:
			var p := Vector2(j - 4, i - 4) / 4.0
			row.append(Vector3(p.x * 0.365, p.y * 0.415, 0.016 + 0.006 * p.length_squared()))
		rows.append(row)
	k.skin_from(rows, [HONEY.darkened(0.12), HONEY, HONEY, HONEY, HONEY, HONEY, HONEY, HONEY.lightened(0.09)], Vector3.FORWARD)
	for i: int in 90:
		var x := (i % 9 - 4) * 0.077 + 0.026 * sin(i * 2.43)
		var y := (i / 9 - 4.5) * 0.08 + 0.026 * sin(i * 5.97 + 1.4)
		var z := 0.016 + 0.006 * Vector2(x / 0.365, y / 0.415).length_squared()
		k.can(0.004 + 0.001 * (i % 6), 0.005, 0.009, CEDAR if i % 3 else CREAM, Vector3(x, y, z - 0.004), FACE, 5, 0)
	for x: float in [-0.376, 0.376]:
		for y: float in [-0.426, 0.426]:
			k.can(0.019, 0.016, 0.016, BARK, Vector3(x, y, 0.039), FACE, 9)
	for i: int in 3:
		var size: Vector2 = [Vector2(0.16, 0.2), Vector2(0.22, 0.15), Vector2(0.15, 0.15)][i]
		var at: Vector3 = [Vector3(-0.25, 0.27, 0.035), Vector3(-0.2, -0.31, 0.035), Vector3(0.24, -0.31, 0.035)][i]
		k.frame = RoundKit.pose(at, Vector3(0, 0, [5, -4, 7][i]))
		_sheet(k, size, [CREAM, SAGE.lightened(0.42), Color("#f3ac94")][i], 0.026)
		_pin(k, size.y * 0.5 - 0.025, PLUM if i != 1 else CEDAR)
		if i == 0:
			k.tube([Vector3(-0.054, -0.046, 0.007), Vector3(-0.009, 0.018, 0.007),
				Vector3(0.012, -0.019, 0.007), Vector3(0.032, 0.006, 0.007), Vector3(0.057, -0.046, 0.007)], 0.006, CEDAR)
			k.can(0.017, 0.017, 0.006, BRASS, Vector3(-0.042, 0.033, 0.002), FACE, 10, 0)
		else:
			for j: int in 2:
				k.square_box(Vector3(size.x * (0.7 - 0.22 * j), 0.012, 0.005), INK, Vector3(-0.009, 0.004 - j * 0.036, 0.007))


static func form(k: RoundKit) -> void:
	_sheet(k, Vector2(0.42, 0.56), PAPER, 0.029)
	_pin(k, 0.255, CEDAR)
	for i: int in 7:
		k.square_box(Vector3(0.3 if i % 2 == 0 else 0.23, 0.018 if i == 0 else 0.012, 0.006),
			PLUM if i == 0 else INK, Vector3(-0.018, 0.205 - 0.052 * i, 0.007))
	for side: int in [-1, 1]:
		k.square_box(Vector3(0.124, 0.006, 0.005), CEDAR, Vector3(0.11, -0.19 + side * 0.059, 0.007))
		k.square_box(Vector3(0.006, 0.112, 0.005), CEDAR, Vector3(0.11 + side * 0.059, -0.19, 0.007))


static func stamp(k: RoundKit) -> void:
	const DYE := Color("#3b695c")
	k.ring(0.045, 0.006, DYE, Vector3.ZERO, FACE, 22)
	k.ring(0.035, 0.003, DYE, Vector3.ZERO, FACE, 20)
	k.tube([Vector3(-0.02, 0, 0), Vector3(-0.006, -0.014, 0), Vector3(0.02, 0.015, 0)], 0.006, DYE)
