extends RoundKit
## Timber and turned parts in Number Nought. Sizes and wear are [PLACEHOLDER].

const Art := preload("res://scripts/world/maybe_yard_props.gd")
const GOLD := Color("#ffbd36")
const SIDE := Vector3(0, 0, 90)
const FACE := Vector3(90, 0, 0)


func plumb(at: Vector3) -> void:
	frame = pose(at)
	lathe([Vector2.ZERO, Vector2(0.49, 0), Vector2(0.47, 0.023), Vector2(0.4, 0.027),
		Vector2(0.37, 0.018), Vector2(0, 0.018)], [Art.BRASS, Art.BRASS, GOLD, Art.WOOD, Art.BRASS])
	for turn: int in [0, 90]:
		box(Vector3(0.68, 0.009, 0.05), Art.INK, Vector3.UP * (0.023 if turn == 0 else 0.024), Vector3(0, turn, 0))
	for i: int in 4:
		var a: float = PI * (i + 0.5) / 2
		ball(Vector3(0.07, 0.018, 0.07), Art.STEEL, Vector3(cos(a) * 0.42, 0.02, sin(a) * 0.42), Vector3.ZERO, 8)
	can(0.25, 0.25, 1.1, Art.RUST, Vector3.UP * 3.15)
	can(0.34, 0.34, 0.13, Art.STEEL, Vector3.UP * 3.135)
	rod(Vector3.UP * 0.49, Vector3.UP * 3.2, 0.018, Art.INK)
	lathe([Vector2(0, 0.115), Vector2(0.143, 0.35), Vector2(0.146, 0.398),
		Vector2(0.12, 0.44), Vector2(0.061, 0.47), Vector2(0.056, 0.54), Vector2(0, 0.54)],
		[GOLD, Art.BRASS, GOLD, GOLD, Art.STEEL, Art.STEEL])


func vault() -> void:
	frame = Transform3D.IDENTITY
	for x: int in [-6, 6]:
		for i: int in range(-4, 5):
			var a: float = i * 0.24
			var at := Vector3(x + 6 * sin(a), 1.3 + 3.3 * cos(a), -9.2)
			var tilt := Vector3(0, 0, -rad_to_deg(a) * 0.6)
			box(Vector3(1.54, 0.29 + 0.02 * cos(i), 1.45), Art.WOOD.lightened(0.04 * (i & 1)), at, tilt, 0.1, 0.07)
			if i % 2 == 0:
				box(Vector3(0.18, 0.33, 1.49), Art.STEEL, at, tilt)
				ball(Vector3.ONE * 0.112, Art.INK, at + Vector3.BACK * 0.75, Vector3.ZERO, 8)


func rack(at: Vector3) -> void:
	frame = pose(at)
	for x: int in [-4, 0, 2]:
		box(Vector3(0.16, 2.06, 0.64), Art.WOOD, Vector3(x, 1, 0), Vector3(0, 0, 0.32 * x))
	for row: int in 2:
		var level: float = row + 0.26
		box(Vector3(6.2, 0.15, 0.86), Art.RUST, Vector3(-1, level, 0), Vector3(0, 0, 0.16 - row * 0.32), 0.08)
		for x: int in [-4, 0, 2]:
			can(0.052, 0.05, 0.06, Art.BRASS, Vector3(x, level, 0.397), FACE, 8)
	# One heavy whole wheel. Only portions on either side of it.
	_wheel(Vector3(-3.5, 0.69, 0), 2)
	_wheel(Vector3(-1.9, 0.69, 0), 0)
	_wheel(Vector3(1.3, 0.69, 0), 3)
	_wheel(Vector3(-2.7, 1.69, 0), 1)
	_wheel(Vector3(-1.1, 1.69, 0), 3)
	_wheel(Vector3(0.5, 1.69, 0), 2)


func _wheel(at: Vector3, kind: int) -> void:
	var rind: Color = [GOLD, Art.BRASS, Art.RED, Art.CREAM][kind]
	if kind == 0:
		can(0.36, 0.36, 0.56, rind, at + Vector3.RIGHT * 0.28, SIDE, 16, 0.067)
		can(0.255, 0.255, 0.025, Art.BRASS, at + Vector3.RIGHT * 0.272, -SIDE)
		return
	# Leave an open wedge facing up and towards the aisle. Close the two cut faces.
	var rows: Array[PackedVector3Array] = []
	var gap: float = [0.0, 1.46, 1.23, 2.1][kind]
	var start: float = 0.82 + gap * 0.5
	for step: Vector2 in [Vector2(-0.25, 0), Vector2(-0.25, 0.29), Vector2(-0.21, 0.35),
			Vector2(0.21, 0.35), Vector2(0.25, 0.29), Vector2(0.25, 0)]:
		var arc := PackedVector3Array()
		for j: int in 15:
			var a: float = start + (TAU - gap) * j / 14
			arc.append(at + Vector3(step.x, step.y * cos(a), step.y * sin(a)))
		rows.append(arc)
	skin(rows, [rind], false)
	for j: int in [0, 14]:
		var cut: Array[PackedVector3Array] = []
		for i: int in 3:
			cut.append(PackedVector3Array([rows[i][j], rows[5 - i][j]]))
		skin_from(cut, [GOLD], at + Vector3(0, -0.2, -0.2))
	if kind == 1:
		# Small eyes in the cut face.
		for eye: Vector3 in [Vector3(-0.11, 0.21, 0.048), Vector3(0.117, 0.108, 0.035), Vector3(0.079, 0.266, 0.024)]:
			ball(Vector3(eye.z * 2, 0.017, eye.z * 2), Art.BRASS, at + Vector3(eye.x, eye.y * cos(start), eye.y * sin(start)), Vector3.ZERO, 8)
	if kind == 3:
		for x: float in [-0.14, 0.14]:
			var tie: Array[Vector3] = []
			for j: int in 15:
				tie.append(rows[2][j] + Vector3.RIGHT * (x + 0.21))
			tube(tie, 0.032, Art.BRASS)
		ball(Vector3(0.165, 0.126, 0.136), Art.CREAM, at + Vector3(0.14, 0.35, -0.068), Vector3.ZERO, 8)


func crate(at: Vector3) -> void:
	frame = pose(at)
	for i: int in 4:
		var x: float = (i - 1.5) * 0.23
		box(Vector3(0.22, 0.087, 0.87), Art.WOOD if i & 1 else Art.RUST, Vector3(x, 0.77, 0))
	for side: int in [-1, 1]:
		for i: int in 3:
			var y: float = 0.126 + 0.25 * i
			box(Vector3(0.94, 0.24, 0.093), Art.RUST, Vector3(0, y, side * 0.407))
			box(Vector3(0.098, 0.24, 0.87), Art.WOOD, Vector3(side * 0.42, y, 0))
		for end: int in [-1, 1]:
			box(Vector3(0.122, 0.84, 0.14), Art.WOOD, Vector3(side * 0.405, 0.4, end * 0.399))
	box(Vector3(0.99, 0.115, 0.078), Art.BRASS, Vector3(0, 0.41, 0.48), Vector3(0, 0, 36))


func board(at: Vector3, left: bool) -> void:
	frame = pose(at, Vector3(0, 90 if left else 0, 0))
	for i: int in 3:
		box(Vector3(1.44 - 0.02 * i, 0.39, 0.14), Art.WOOD if i != 1 else Art.RUST,
			Vector3(0, 0.17 + i * 0.4, 0), Vector3(0, 0, sin(i) * 0.6), 0.056)
	for side: int in [-1, 1]:
		for y: float in [0.17, 0.97]:
			can(0.049, 0.044, 0.035, Art.BRASS, Vector3(side * 0.59, y, 0.055), FACE, 8)


func hoist(at: Vector3) -> void:
	frame = pose(at)
	for i: int in 8:
		box(Vector3(3.99, 0.25 + 0.012 * sin(i), 0.49), Art.WOOD if i & 1 else Art.RUST, Vector3(0, 0, i * 0.5 - 1.75), Vector3.ZERO, 0.085, 0.055)
	for side: int in [-1, 1]:
		box(Vector3(4, 0.29, 0.22), Art.BRASS, Vector3(0, 0.23, side * 1.87))
		for x: int in [-1, 1]:
			can(0.08, 0.07, 0.06, Art.STEEL, Vector3(x * 1.72, 0.35, side * 1.87), Vector3.ZERO, 8)
	can(0.79, 0.79, 2.92, Art.WOOD, Vector3(1.46, 1, 0), SIDE, 16)
	for i: int in 14:
		var a: float = TAU * i / 14
		box(Vector3(2.89, 0.141, 0.37), Art.RUST if i & 1 else Art.WOOD,
			Vector3(0, 1 + 0.79 * cos(a), 0.79 * sin(a)), Vector3(rad_to_deg(a), 0, 0))
	for x: float in [-1.4, -0.6, 0.6, 1.4]:
		can(0.89, 0.89, 0.13, Art.STEEL, Vector3(x + 0.065, 1, 0), SIDE, 18)
	can(0.74, 0.74, 0.06, Art.RUST, Vector3(1.49, 1, 0), SIDE, 18)
	can(0.23, 0.21, 0.19, Art.BRASS, Vector3(1.62, 1, 0), SIDE)
	rod(Vector3(1.63, 1, 0), Vector3(1.63, 1.53, -0.25), 0.089, Art.INK)
	can(0.109, 0.105, 0.36, GOLD, Vector3(1.95, 1.53, -0.25), SIDE)
