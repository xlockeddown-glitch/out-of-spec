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
