extends "res://scripts/world/cellar_fittings.gd"
## Number Nought's fixed fittings share the one matte surface in Scenery/Solid.

const OAK := Color("#995637")
const BARK := Color("#603740")
const GRAIN := Color("#c77b50")
const WORN := Color("#e4ac76")
const CLAY := Color("#b96950")
const PLUM := Color("#704466")
const SAGE := Color("#84965d")
const MOSS := Color("#526045")
const BUTTER := Color("#f4d795")
const MILK := Color("#ffefd0")
const BRONZE := Color("#966144")
const BRASS := Color("#d8a365")
const IRON := Color("#554352")
const CHINA := Color("#b7beb0")
const INK := MaybeYardProps.INK


# A thick board with a dark underside and a worn edge. Rotate the broad face toward the aisle.
func _board(size: Vector3, at: Vector3, tint: Color, corner: float, turn: Vector3 = Vector3.ZERO) -> void:
	var edge: float = minf(corner * 0.65, size.y * 0.28)
	var h: float = size.y * 0.5
	var rows: Array[PackedVector3Array] = [
		_outline(size, corner, edge, -h, true), _outline(size, corner, edge, -h),
		_outline(size, corner, 0, edge - h), _outline(size, corner, 0, h - edge),
		_outline(size, corner, edge, h), _outline(size, corner, edge, h, true)]
	_put(rows, pose(at, turn))
	skin(rows, [tint.darkened(0.22), tint.darkened(0.12), tint, tint.lightened(0.18), tint])


func plumb(at: Vector3) -> void:
	frame = pose(at)
	# The flush brass target has a recessed center. Split the cross at the tape clip.
	lathe([Vector2(0, -0.04), Vector2(0.45, -0.04), Vector2(0.49, 0.006),
		Vector2(0.46, 0.027), Vector2(0.375, 0.027), Vector2(0.36, 0.014), Vector2(0, 0.014)],
		[BRONZE, BRONZE, BUTTER, BRASS, BARK, WORN], Vector3.ZERO, Vector3.ZERO, 24)
	for i: int in 4:
		var a: float = i * PI / 2
		var arm := Vector3(cos(a), 0, sin(a))
		rod(arm * 0.06 + Vector3.UP * 0.014, arm * 0.33 + Vector3.UP * 0.014, 0.012, INK, 6)
		var peg := Vector3(cos(a + PI / 4) * 0.411, 0.024, sin(a + PI / 4) * 0.411)
		ball(Vector3(0.068, 0.011, 0.068), IRON, peg, Vector3.ZERO, 6)
	can(0.084, 0.048, 0.052, BRONZE, Vector3.UP * 0.008, Vector3.ZERO, 10)
	# A bent stay behind the line steadies the old air pipe. The bob clears the clip.
	tube([Vector3(-0.208, 0.008, -0.208), Vector3(-0.208, 2.86, -0.208),
		Vector3(-0.19, 3.02, -0.19), Vector3(-0.12, 3.18, -0.12)], 0.052, BRONZE, 8)
	lathe([Vector2(0, 3.14), Vector2(0.21, 3.14), Vector2(0.3, 3.11), Vector2(0.34, 3.16),
		Vector2(0.34, 3.25), Vector2(0.24, 3.32), Vector2(0.21, 3.39), Vector2(0.21, 4.06),
		Vector2(0.31, 4.09), Vector2(0.34, 4.2), Vector2(0.28, 4.25), Vector2(0, 4.25)],
		[INK, BRONZE, BRASS, BUTTER, BRASS, MOSS, SAGE, MOSS, BRONZE, BRASS, IRON])
	ring(0.213, 0.022, MILK, Vector3.UP * 3.53, Vector3.ZERO, 14)
	rod(Vector3.UP * 0.5, Vector3.UP * 3.18, 0.018, INK, 6)
	lathe([Vector2(0, 0.115), Vector2(0.139, 0.32), Vector2(0.155, 0.39),
		Vector2(0.14, 0.41), Vector2(0.145, 0.438), Vector2(0.066, 0.483),
		Vector2(0.048, 0.57), Vector2(0, 0.57)], [BRASS, BUTTER, BRONZE, MILK, BRASS, IRON, INK])


func drill(at: Vector3) -> void:
	frame = pose(at)
	# The last turn of Roz's auger breaks through the back of its collar.
	_board(Vector3(0.77, 1.6, 0.18), Vector3(0, 0.76, -0.887), OAK, 0.075)
	lathe([Vector2.ZERO, Vector2(0.369, 0), Vector2(0.404, 0.046), Vector2(0.404, 0.13),
		Vector2(0.358, 0.18), Vector2(0.265, 0.2), Vector2(0.165, 0.61),
		Vector2(0.105, 0.77), Vector2(0, 0.93)], [IRON, BRONZE, BRASS, BUTTER, INK, IRON, CHINA, BRONZE],
		Vector3(0, 1, -0.93), FACE)
	var flute: Array[Vector3] = []
	for i: int in 37:
		var t: float = i / 36.0
		var a: float = 2.4 * TAU * t
		var r: float = 0.266 - 0.168 * t
		flute.append(Vector3(r * cos(a), 1 + r * sin(a), -0.74 + 0.61 * t))
	tube(flute, 0.082, BUTTER, 7, 0.45)
	# Thick wax trails from the point to the spot where the tape ends.
	lathe([Vector2(0, -0.04), Vector2(0.18, -0.04), Vector2(0.214, 0.039), Vector2(0.17, 0.082),
		Vector2(0.079, 0.119), Vector2(0.041, 0.21), Vector2(0.029, 0.78),
		Vector2(0.075, 0.94), Vector2(0.06, 1.035), Vector2(0, 1.045)],
		[CLAY, CLAY, GRAIN, WORN, GRAIN, WORN, GRAIN, WORN, BUTTER], Vector3(0, 0, -0.054), Vector3.ZERO, 10)
	ball(Vector3(0.28, 0.092, 0.22), GRAIN, Vector3(0.183, 0.021, 0.034), Vector3.ZERO, 8)


func ladder(at: Vector3) -> void:
	frame = pose(at)
	for side: int in [-1, 1]:
		lathe([Vector2(0, -0.04), Vector2(0.101, -0.04), Vector2(0.108, 0.11),
			Vector2(0.082, 0.17), Vector2(0.074, 3.24), Vector2(0.095, 3.32),
			Vector2(0.09, 3.48), Vector2(0.107, 3.53), Vector2(0.085, 3.6), Vector2(0, 3.625)],
			[IRON, IRON, BRASS, OAK, BRONZE, PLUM, BRASS, WORN, GRAIN],
			Vector3(-0.002, 0, side * 0.478), Vector3.ZERO, 10)
	for i: int in 9:
		# Boots have polished the middle of the tread down to pale wood.
		lathe([Vector2.ZERO, Vector2(0.049, 0), Vector2(0.064, 0.046), Vector2(0.066, 0.205),
			Vector2(0.051, 0.36), Vector2(0.051, 0.8), Vector2(0.066, 0.96),
			Vector2(0.061, 1.13), Vector2(0.046, 1.16), Vector2(0, 1.16)],
			[IRON, BRASS, BRONZE, GRAIN, WORN, GRAIN, BRONZE, BRASS, IRON],
			Vector3(0, 0.24 + i * 0.39, -0.58), FACE, 8)


func board(at: Vector3, left: bool) -> void:
	frame = pose(at, Vector3(0, 90 if left else 0, 0))
	# Both original labels are 10 cm out. Leave their lettering proud of the enamel.
	_board(Vector3(1.44, 0.113, 1.26), Vector3(0, 0.59, -0.031), OAK, 0.17, FACE)
	_board(Vector3(1.34, 0.05, 0.94), Vector3(0, 0.676, 0.033), BRASS if left else GRAIN, 0.155, FACE)
	_board(Vector3(1.253, 0.037, 0.851), Vector3(0, 0.676, 0.051), PLUM if left else MOSS, 0.138, FACE)
	for s: int in [-1, 1]:
		for y: float in [0.34, 1.01]:
			ball(Vector3(0.076, 0.076, 0.042), BUTTER, Vector3(s * 0.56, y, 0.071), Vector3.ZERO, 6)
	if left:
		# A little triangle of cheese over the old cellar label.
		_board(Vector3(0.44, 0.11, 0.24), Vector3(0, 1.213, 0), BUTTER, 0.097, FACE)
		for pit: Vector3 in [Vector3(-0.1, 1.21, 0.07), Vector3(0.044, 1.267, 0.053), Vector3(0.1, 1.17, 0.085)]:
			ball(Vector3(pit.z, pit.z, 0.022), BRONZE, Vector3(pit.x, pit.y, 0.054), Vector3.ZERO, 6)
	else:
		_board(Vector3(1.04, 0.08, 0.105), Vector3(0, 0.22, 0.044), GRAIN, 0.04)
		rod(Vector3(0.073, 0.286, 0.07), Vector3(0.38, 0.286, 0.07), 0.029, MILK)
