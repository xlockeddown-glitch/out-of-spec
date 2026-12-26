extends RefCounted
## Old enamel and timber in the Deep Lockers. Sizes in meters [PLACEHOLDER].

const P := preload("res://scripts/world/b_shift_props.gd")
const FRONT := Vector3(90, 0, 0)


static func locker(k: RoundKit, at: Vector3, index: int, ajar: bool) -> void:
	var tint: Color = P.LOCKER_TINTS[index]
	var front: float = 0.105 if ajar else 0.22
	k.frame = RoundKit.pose(at)
	for x: float in [-0.21, 0.21]:
		for z: float in [-0.24, 0.12]:
			k.can(0.067, 0.081, 0.23, P.STEEL_DARK, Vector3(x, -0.035, z), Vector3.ZERO, 7, 0)
	k.box(Vector3(0.6, 1.97, front + 0.36), tint, Vector3(0, 1.135, (front - 0.36) * 0.5), Vector3.ZERO, 0.09, 0.07)
	# A shallow dip in the rolled top, just off center.
	var lid: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 2.04), Vector2(0.92, 2.04), Vector2(1, 2.09), Vector2(0.93, 2.16), Vector2(0, 2.125)]:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-0.29, -0.27), Vector2(-0.24, -0.33), Vector2(0.24, -0.33), Vector2(0.29, -0.27),
				Vector2(0.29, 0.23), Vector2(0.23, 0.29), Vector2(0.08, 0.29), Vector2(-0.23, 0.29), Vector2(-0.29, 0.23)]:
			var dent: float = 0.035 if corner.x == 0.08 and step.y > 2.15 else 0.0
			row.append(Vector3(corner.x * step.x, step.y - dent, corner.y * step.x - dent))
		lid.append(row)
	k.skin(lid, [tint])
	k.box(Vector3(0.55, 0.03, 1.86), P.DARK, Vector3(0, 1.14, front), FRONT, 0.07)
	if ajar:
		k.box(Vector3(0.56, 0.075, 0.24), tint, Vector3(0, 0.2, 0.18))
	# The hook tucks behind the door when shut.
	k.tube([Vector3(0.109, 1.68, 0.11), Vector3(0.11, 1.5, 0.14), Vector3(0.17, 1.455, 0.155),
			Vector3(0.236, 1.5, 0.16), Vector3(0.236, 1.56, 0.16)], 0.025, P.MUSTARD)
	k.ball(Vector3.ONE * 0.068, P.CREAM, Vector3(0.236, 1.56, 0.16), Vector3.ZERO, 6)
	k.frame *= RoundKit.pose(Vector3(-0.24, 1.14, front + 0.056), Vector3(0, -19 if ajar else 0, 0))
	k.box(Vector3(0.49, 0.054, 1.77), tint, Vector3(0.24, 0, 0), FRONT, 0.074, 0.02)
	for y: float in [-0.61, 0.58]:
		k.rod(Vector3(-0.013, y, 0), Vector3(-0.013, y + 0.15, 0), 0.031, P.STEEL, 6)
	for y: float in [0.49, 0.59, 0.69]:
		k.rod(Vector3(0.104, y, 0.024), Vector3(0.376, y, 0.024), 0.026, P.DARK, 6)
	k.box(Vector3(0.24, 0.018, 0.13), P.CREAM, Vector3(0.24, 0.28, 0.03), FRONT, 0.03)
	k.rod(Vector3(0.17, 0.28, 0.04), Vector3(0.31, 0.28, 0.04), 0.012, P.WOOD, 5)
	k.tube([Vector3(0.388, -0.21, 0.02), Vector3(0.388, -0.18, 0.083),
			Vector3(0.388, 0.01, 0.083), Vector3(0.388, 0.04, 0.02)], 0.03, P.STEEL, 7)
	k.frame = Transform3D.IDENTITY


static func chart(k: RoundKit, at: Vector3, marks: Array[Vector2]) -> void:
	k.frame = RoundKit.pose(at + Vector3.LEFT * 0.75, Vector3(0, 90, 0))
	k.box(Vector3(1.13, 2.13, 0.18), P.WOOD_DARK, Vector3(0, 1.025, -0.03))
	for side: float in [-1, 1]:
		k.box(Vector3(0.1, 2.16, 0.18), P.WOOD, Vector3(side * 0.535, 1.04, 0))
		k.box(Vector3(0.96, 0.106, 0.14), P.GREEN_DARK, Vector3(0, 1.04 + side * 0.93, 0.05))
		for i: int in 3:
			var y: float = 0.26 + i * 0.56 + 0.12 * side
			k.ball(Vector3(0.065, 0.22 - i * 0.045, 0.018), P.WOOD, Vector3(side * 0.46, y, 0.106), Vector3.ZERO, 7)
	k.ball(Vector3(0.14, 0.14, 0.12), P.MUSTARD, Vector3(-0.39, 0.98, 0.13), Vector3.ZERO, 8)
	# Split the painted board at each cut. The last two readings share a height.
	k.box(Vector3(0.48, 1.85, 0.07), P.GREEN, Vector3(-0.241, 1.04, 0.072))
	var bottom: float = 0.115
	for y: float in [marks[0].y, marks[1].y, marks[2].y, 1.965]:
		k.box(Vector3(0.48, y - bottom - 0.02, 0.07), P.GREEN, Vector3(0.241, (y + bottom - 0.02) * 0.5, 0.072))
		bottom = y + 0.02
	for i: int in marks.size():
		var y: float = marks[i].y
		k.rod(Vector3(0.265 if i == 3 else 0.04, y, 0.089), Vector3(0.213 if i == 2 else 0.443, y, 0.089), 0.015, P.CREAM, 6)
	k.frame = Transform3D.IDENTITY


static func boiler(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.34, 0.34]:
			k.can(0.13, 0.1, 0.42, P.STEEL_DARK, Vector3(x, -0.04, z), Vector3.ZERO, 8)
	k.ball(Vector3(1.8, 1.92, 1.8), P.BLUE, Vector3.UP * 1.1, Vector3.ZERO, 20)
	for side: float in [-1, 1]:
		for j: int in range(-2, 3):
			var x: float = side * 0.32 + j * 0.07
			k.ball(Vector3.ONE * 0.083, P.DARK, Vector3(x, 1.2 + j * j * 0.018, sqrt(0.79 - x * x)), Vector3.ZERO, 8)
	for band: Vector2 in [Vector2(0.543, 0.34), Vector2(0.765, 1.61)]:
		k.ring(band.x, 0.061, P.STEEL_DARK, Vector3.UP * band.y, Vector3.ZERO, 20)
		for j: int in 10:
			var angle: float = j * TAU / 10
			k.ball(Vector3.ONE * 0.082, P.STEEL, Vector3(cos(angle), 0, sin(angle)) * (band.x + 0.049) + Vector3.UP * band.y, Vector3.ZERO, 6)
	k.lathe([Vector2(0, 1.9), Vector2(0.36, 1.9), Vector2(0.33, 2.04), Vector2(0.23, 2.07),
			Vector2(0.22, 2.31), Vector2(0.29, 2.33), Vector2(0.29, 2.4), Vector2(0.17, 2.4),
			Vector2(0.17, 2.2), Vector2(0, 2.2)], [P.STEEL_DARK, P.STEEL_DARK, P.STEEL, P.STEEL_DARK,
			P.STEEL_DARK, P.STEEL, P.STEEL, P.DARK, P.DARK])
	_blanket(k)
	# The fire door sits beside the face, just above the blanket.
	k.frame = RoundKit.pose(at + Vector3(0.747, 1.28, 0.1), Vector3(-12, 83, 0))
	k.can(0.31, 0.29, 0.115, P.STEEL_DARK, Vector3.ZERO, FRONT)
	k.ring(0.25, 0.034, P.STEEL, Vector3.BACK * 0.12, FRONT, 14)
	k.can(0.21, 0.2, 0.04, P.DARK, Vector3.BACK * 0.11, FRONT, 12)
	for x: float in [-0.09, 0, 0.09]:
		k.rod(Vector3(x, -0.14, 0.15), Vector3(x, 0.14, 0.15), 0.023, P.STEEL_DARK, 5)
	k.ball(Vector3(0.16, 0.08, 0.08), P.MUSTARD, Vector3(0.25, 0, 0.16), Vector3.ZERO, 6)
	k.frame = RoundKit.pose(at + Vector3(0.31, 1.84, 0.42), Vector3(-32, 32, 0))
	k.can(0.19, 0.18, 0.13, P.MUSTARD, Vector3.ZERO, FRONT, 12)
	k.can(0.146, 0.14, 0.025, P.CREAM, Vector3.BACK * 0.125, FRONT, 12, 0)
	k.rod(Vector3(0, -0.04, 0.155), Vector3(-0.094, 0.05, 0.155), 0.018, P.TERRACOTTA, 6)
	k.frame = Transform3D.IDENTITY


static func _blanket(k: RoundKit) -> void:
	var shawl: Array[Vector2] = [Vector2(0, 0.39), Vector2(0.58, 0.39)]
	var stripes: Array[Color] = [P.TERRACOTTA, P.TERRACOTTA]
	for j: int in 13:
		var y: float = 0.38 + j * 0.05
		var swell: float = 0.073 - 0.026 * cos(j * PI * 0.5)
		shawl.append(Vector2(0.9 * sqrt(1 - pow((y - 1.1) / 0.96, 2)) + swell, y))
		stripes.append(P.CREAM if j in [2, 3, 4] else P.MUSTARD if j in [6, 7, 8] else P.TERRACOTTA)
	shawl.append(Vector2(0, 0.98))
	k.lathe(shawl, stripes, Vector3.ZERO, Vector3.ZERO, 22)
	var knot := Vector3(0.6, 0.72, 0.68)
	k.ball(Vector3.ONE * 0.26, P.TERRACOTTA, knot, Vector3.ZERO, 10)
	for side: int in [-1, 1]:
		var color: Color = P.CREAM if side > 0 else P.TERRACOTTA
		var end: Transform3D = RoundKit.pose(knot, Vector3(0, 41, side * 20))
		k.box(Vector3(0.18, 0.08, 0.38), color, end * Vector3(0.045 * side, -0.2, 0.02), Vector3(90, 41, 0), 0.046)
		for j: int in 4:
			var tip: Vector3 = end * Vector3(0.045 * side, -0.2, 0.02) + Vector3(0.031 * (j - 1.5), -0.17, -0.027 * (j - 1.5))
			k.rod(tip, tip + Vector3(side * 0.018, -0.1 + j % 2 * 0.025, 0.01), 0.016, color, 5)


static func bell(k: RoundKit, at: Vector3, lift: bool) -> void:
	k.frame = RoundKit.pose(at)
	var high: float = 3 if lift else 2.16
	for side: float in [-0.71, 0.71]:
		var post := Vector3(side, -0.04, 0)
		k.can(0.15, 0.116, high + 0.16, P.STEEL if lift else P.WOOD, post, Vector3.ZERO, 9)
		k.can(0.18, 0.17, 0.25, P.STEEL_DARK, post, Vector3.ZERO, 8)
		k.rod(Vector3(side, high - 0.54, 0), Vector3(side * 0.42, high, 0), 0.079, P.WOOD_DARK)
		k.ball(Vector3.ONE * 0.128, P.MUSTARD, Vector3(side, high, 0.136), Vector3.ZERO, 7)
	k.box(Vector3(1.83, 0.25, 0.29), P.WOOD, Vector3.UP * high, Vector3.ZERO, 0.11, 0.09)
	if lift:
		_hoist(k)
	else:
		k.ring(0.125, 0.051, P.STEEL_DARK, Vector3.UP * 1.97, FRONT, 10)
	# The profile runs down the inside of the skirt and back over its rolled lip.
	var base: float = 2.32 if lift else 0.52
	var scale_m: float = 0.34 if lift else 1.0
	k.frame = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale_m), at + Vector3.UP * base)
	k.lathe([Vector2(0, 0.94), Vector2(0.36, 0.88), Vector2(0.46, 0.34), Vector2(0.69, 0.015),
			Vector2(0.77, 0), Vector2(0.83, 0.041), Vector2(0.82, 0.117), Vector2(0.67, 0.218),
			Vector2(0.58, 0.36), Vector2(0.52, 0.65), Vector2(0.49, 1.03), Vector2(0.44, 1.17),
			Vector2(0.345, 1.277), Vector2(0.19, 1.34), Vector2(0, 1.35)],
			[P.WOOD_DARK, P.WOOD_DARK, P.WOOD, P.WOOD, P.MUSTARD, P.CREAM_SHADE, P.MUSTARD,
			P.MUSTARD, P.MUSTARD, P.MUSTARD, P.CREAM_SHADE, P.MUSTARD, P.MUSTARD, P.MUSTARD], Vector3.ZERO, Vector3.ZERO, 12 if lift else 20)
	k.rod(Vector3.UP, Vector3(0.35, -0.22, 0.55), 0.052, P.WOOD_DARK)
	k.ball(Vector3.ONE * 0.31, P.MUSTARD, Vector3(0.35, -0.22, 0.55), Vector3.ZERO, 9)
	k.frame = Transform3D.IDENTITY


static func _hoist(k: RoundKit) -> void:
	k.rod(Vector3.UP * 2.76, Vector3.UP * 3, 0.044, P.STEEL_DARK)
	for j: int in 3:
		k.ring(0.68, 0.05, P.MUSTARD, Vector3.UP * (0.01 + j * 0.21), Vector3.ZERO, 16)
	k.can(0.64, 0.64, 0.07, P.WOOD, Vector3.DOWN * 0.02, Vector3.ZERO, 16)
	var hub := Vector3(0.06, 3, 0.19)
	k.can(0.31, 0.31, 0.13, P.STEEL_DARK, hub, FRONT)
	k.ring(0.266, 0.049, P.STEEL, hub + Vector3.BACK * 0.139, FRONT, 14)
	for i: int in 3:
		var spoke := Vector3(0.25, 0, 0).rotated(Vector3.BACK, i * PI / 3)
		k.rod(hub - spoke + Vector3.BACK * 0.14, hub + spoke + Vector3.BACK * 0.14, 0.031, P.WOOD)
	k.can(0.087, 0.077, 0.12, P.MUSTARD, hub + Vector3.BACK * 0.088, FRONT, 8)
	k.tube([Vector3(-0.46, 0.4, 0.48), Vector3(-0.29, 3, 0.27), Vector3(-0.2, 3.26, 0.27),
			Vector3(0.06, 3.36, 0.27), Vector3(0.32, 3.26, 0.27), Vector3(0.41, 3, 0.27),
			Vector3(0.52, 0.42, 0.43)], 0.044, P.CREAM_SHADE, 7)
	k.box(Vector3(0.46, 0.065, 0.32), P.STEEL_DARK, Vector3(0.71, 1.37, 0.126), FRONT, 0.064)
	for x: float in [0.55, 0.87]:
		k.ball(Vector3.ONE * 0.051, P.MUSTARD, Vector3(x, 1.37, 0.16), Vector3.ZERO, 6)
	k.rod(Vector3(0.59, 1.49, 0.16), Vector3(0.74, 1.46, 0.16), 0.015, P.STEEL, 5)


static func pipe(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at)
	# Sweep the return back above the sheet so the parcel number shows between the pipes.
	k.tube([Vector3(-0.42, -0.04, 0.51), Vector3(-0.42, 1.45, 0.51), Vector3(-0.36, 1.68, 0.51),
			Vector3(-0.22, 1.85, 0.45), Vector3(0, 1.92, 0.31), Vector3(0.22, 1.85, 0.17),
			Vector3(0.36, 1.68, 0.11), Vector3(0.42, 1.45, 0.11), Vector3(0.42, 0.98, 0.11),
			Vector3(0.42, 0.38, 0.51), Vector3(0.42, -0.04, 0.51)], 0.13, P.GREEN, 12)
	k.box(Vector3(1.1, 0.12, 0.82), P.STEEL, Vector3(0, 0.38, 0.28), FRONT, 0.11)
	for side: float in [-0.42, 0.42]:
		for y: float in [0.19, 0.68]:
			var bend: bool = side > 0 and y > 0.5
			k.ring(0.139, 0.027, P.GREEN_DARK, Vector3(side, y, 0.31 if bend else 0.51),
					Vector3(-35 if bend else 0, 0, 0), 10, RoundKit.MATTE, 1.8)
			k.box(Vector3(0.18, 0.084, 0.21), P.STEEL_DARK, Vector3(side * 0.67, y, 0.412))
		for y: float in [-0.035, 1.46]:
			var flange := Vector3(side, y, 0.11 if side > 0 and y > 1 else 0.51)
			k.can(0.207, 0.207, 0.105, P.GREEN_DARK, flange, Vector3.ZERO, 10)
			for j: int in 6:
				var offset := Vector3(0.166, 0.078, 0).rotated(Vector3.UP, j * TAU / 6)
				k.can(0.031, 0.031, 0.071, P.STEEL, flange + offset, Vector3.ZERO, 6, 0)
	var wheel := Vector3(-0.42, 1.14, 0.729)
	k.rod(wheel - Vector3.BACK * 0.22, wheel, 0.078, P.STEEL_DARK)
	k.ring(0.244, 0.047, P.TERRACOTTA, wheel, FRONT, 16)
	for j: int in 3:
		var spoke := Vector3(0.235, 0, 0).rotated(Vector3.BACK, j * PI / 3)
		k.rod(wheel - spoke, wheel + spoke, 0.022, P.TERRACOTTA, 6)
	k.can(0.073, 0.068, 0.073, P.MUSTARD, wheel - Vector3.BACK * 0.024, FRONT, 6, 0)
	k.frame = Transform3D.IDENTITY


static func parcel(k: RoundKit) -> void:
	k.box(Vector3(0.58, 0.44, 0.52), P.TERRACOTTA, Vector3.UP * 0.2, Vector3.ZERO, 0.1, 0.07)
	for side: int in [-1, 1]:
		k.frame = RoundKit.pose(Vector3(0.287 * side, 0.2, 0), Vector3(0, 90 * side, 0))
		# Two folded paper flaps meeting under the string.
		for edge: int in [-1, 1]:
			var corner := Vector3(0, 0.155 * edge, 0)
			var tip := Vector3(0, -0.027 * edge, 0.029)
			var left := corner + Vector3.LEFT * 0.186
			var right := corner + Vector3.RIGHT * 0.186
			var inner := Vector3(0, 0.09 * edge, -0.02)
			var fold := Vector3(0, 0.09 * edge, 0.021)
			k.skin([PackedVector3Array([inner, inner, inner]), PackedVector3Array([right, tip, left]),
					PackedVector3Array([fold, fold, fold])], [P.WOOD if edge > 0 else P.ROCK_LIGHT], true, RoundKit.MATTE, false, false, false, true)
		k.frame = Transform3D.IDENTITY
		k.tube([Vector3(0, 0.437, 0), Vector3(0.118 * side, 0.525, 0), Vector3(0.186 * side, 0.499, -0.016),
				Vector3(0.153 * side, 0.45, -0.032), Vector3(0, 0.449, -0.028)], 0.021, P.CREAM, 6)
	k.box(Vector3(0.085, 0.457, 0.54), P.MUSTARD, Vector3.UP * 0.2, Vector3.ZERO, 0.036)
	k.box(Vector3(0.64, 0.468, 0.075), P.CREAM, Vector3.UP * 0.2, Vector3.ZERO, 0.032)
	k.ball(Vector3.ONE * 0.087, P.MUSTARD, Vector3.UP * 0.468, Vector3.ZERO, 7)


## The low wall tops hold whatever had to stay off the floor.
static func odds(k: RoundKit, crate: Vector3, tools: Vector3, hose: Vector3) -> void:
	k.frame = RoundKit.pose(crate, Vector3(0, -9, 0))
	k.box(Vector3(0.91, 0.61, 0.78), P.WOOD_DARK, Vector3.UP * 0.46)
	for y: float in [0.43, 0.66]:
		k.box(Vector3(0.96, 0.18, 0.83), P.WOOD, Vector3.UP * y)
	for i: int in 3:
		var y: float = 0.82 + i * 0.165
		k.box(Vector3(0.84 - i * 0.037, 0.19, 0.71), [P.BLUE, P.CREAM_SHADE, P.TERRACOTTA][i],
				Vector3(0, y, 0), Vector3(0, i * 6 - 6, 0), 0.109, 0.088)
		k.rod(Vector3(-0.32, y, 0.32), Vector3(0.21, y, 0.35), 0.019, P.WOOD_DARK, 5)
	k.frame = RoundKit.pose(tools)
	k.rod(Vector3(-0.26, 0.55, 0), Vector3(0.17, 2.12, -0.21), 0.048, P.WOOD)
	k.can(0.26, 0.11, 0.48, P.MUSTARD, Vector3(-0.34, 0.15, 0), Vector3(0, 0, -12), 10)
	k.ring(0.138, 0.037, P.TERRACOTTA, Vector3(-0.263, 0.532, 0), Vector3(0, 0, -12), 10)
	for i: int in 3:
		var spoke := Vector3(0.25, 0, 0).rotated(Vector3.UP, i * TAU / 3)
		k.rod(Vector3(0.43, 0.13, -0.13) + spoke, Vector3(0.43, 0.7, -0.13) + spoke * 0.7, 0.058, P.WOOD_DARK)
	k.can(0.38, 0.37, 0.15, P.WOOD, Vector3(0.43, 0.65, -0.13), Vector3.ZERO, 12)
	k.frame = RoundKit.pose(hose, Vector3(0, 50, 0))
	k.rod(Vector3.UP * 0.14, Vector3.UP * 1.24, 0.08, P.WOOD)
	k.rod(Vector3.UP * 1.16, Vector3(0, 1.17, 0.43), 0.07, P.WOOD)
	for j: int in 3:
		k.ring(0.37, 0.057, P.GREEN, Vector3(0, 0.91, 0.14 + j * 0.112), FRONT, 13)
	k.tube([Vector3(0.27, 1.16, 0.36), Vector3(0.4, 0.94, 0.36), Vector3(0.46, 0.52, 0.36)], 0.058, P.GREEN)
	k.can(0.079, 0.074, 0.14, P.MUSTARD, Vector3(0.46, 0.49, 0.36), Vector3.ZERO, 7)
	k.frame = Transform3D.IDENTITY
