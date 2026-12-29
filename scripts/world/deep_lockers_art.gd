extends RefCounted
## The things B Shift saved for Juniper. All fixed work goes into Store's matte surface.
## Distances in meters. A front faces +Z, with the camera on its right.

const P := preload("res://scripts/world/b_shift_props.gd")
const FRONT := Vector3(90, 0, 0)
const DIAGONAL := Vector3(0, 45, 0)
const PLUM := Color("#79455e")
const BERRY := Color("#ae6585")
const ROSE := Color("#efa58b")
const LEATHER := Color("#985638")
const WELT := Color("#593637")
const SAGE := Color("#a2bb77")
const OAT := Color("#ffe3af")
const COPPER := Color("#d88758")
const BRONZE := Color("#97573e")


## A punched timecard still in each little enamel pocket. Keep the hook's sight line
## above the pocket clear, especially past the right edge of an open door.
static func locker_front(k: RoundKit, index: int, tint: Color) -> void:
	# Return both hinge pins to the cabinet, including on the swung doors.
	for y: float in [-0.535, 0.655]:
		k.rod(Vector3(-0.013, y, -0.072), Vector3(-0.013, y, 0.006), 0.036, P.STEEL_DARK, 6)
	for y: float in [0.49, 0.59, 0.69]:
		k.rod(Vector3(0.108, y, 0.024), Vector3(0.372, y, 0.024), 0.027, P.DARK, 6)
		k.tube([Vector3(0.095, y + 0.013, 0.018), Vector3(0.136, y + 0.032, 0.047),
				Vector3(0.34, y + 0.032, 0.047), Vector3(0.38, y + 0.014, 0.018)],
				0.022, tint.lightened(0.26), 6)
	var lean: float = (index - 1) * 6.0
	var door: Transform3D = k.frame
	k.frame *= RoundKit.pose(Vector3(0.24, 0.3, 0.035), Vector3(0, 0, lean))
	k.box(Vector3(0.21, 0.022, 0.163), P.CREAM, Vector3.ZERO, FRONT, 0.032, 0.007)
	var punch := Vector3((index - 1) * 0.063, 0.045, 0.006)
	k.rod(punch, punch + Vector3.BACK * 0.011, 0.017, WELT, 7)
	k.frame = door
	k.tube([Vector3(0.107, 0.267, 0.014), Vector3(0.14, 0.253, 0.055),
			Vector3(0.34, 0.253, 0.055), Vector3(0.372, 0.267, 0.014)], 0.037, tint.darkened(0.34), 7)
	k.rod(Vector3(0.134, 0.282, 0.069), Vector3(0.346, 0.282, 0.069), 0.012, OAT, 5)


## A growth chart with a sprig climbing the stile and the cut end of an old branch.
static func chart_frame(k: RoundKit) -> void:
	# A second board backs the slots so each cut has wood behind it.
	_board(k, Vector3(0.235, 1.04, 0.065), Vector3(0.482, 1.79, 0.039), P.WOOD_DARK)
	for side: int in [-1, 1]:
		var x: float = side * 0.535
		k.tube([Vector3(x, -0.04, 0), Vector3(x, 0.19, 0.01), Vector3(x - 0.016, 0.73, 0.012),
				Vector3(x + 0.018, 1.55, 0), Vector3(x, 2.11, -0.01)], 0.084, P.WOOD, 9)
		for y: float in [0.105, 1.975]:
			k.can(0.098, 0.096, 0.107, P.GREEN_DARK, Vector3(x, y - 0.056, 0), Vector3.ZERO, 8, 0.015)
			k.ball(Vector3.ONE * 0.068, OAT, Vector3(x, y, 0.091), Vector3.ZERO, 6)
		for i: int in 3:
			var y: float = 0.32 + 0.54 * i + 0.1 * side
			k.ball(Vector3(0.035, 0.19 - i * 0.038, 0.026), LEATHER, Vector3(x, y, 0.089),
					Vector3(0, 0, 6 * side), 6)
	k.can(0.098, 0.068, 0.119, P.WOOD_DARK, Vector3(-0.435, 0.98, 0.062), FRONT, 9)
	k.can(0.059, 0.054, 0.022, OAT, Vector3(-0.435, 0.98, 0.174), FRONT, 9)
	k.tube([Vector3(-0.45, 0.98, 0.145), Vector3(-0.571, 1.11, 0.125),
			Vector3(-0.613, 1.34, 0.103), Vector3(-0.568, 1.49, 0.06)], 0.023, P.GREEN_DARK, 6, 0.55)
	for i: int in 4:
		k.ball(Vector3(0.121, 0.22, 0.075), SAGE if i % 2 else P.GREEN, Vector3(-0.605, 1.17 + i * 0.1, 0.111),
				Vector3(0, 0, -37 if i % 2 else 42), 7)
	for i: int in 3:
		k.ball(Vector3.ONE * 0.104, PLUM if i == 0 else BERRY,
				Vector3(-0.61 + 0.042 * i, 1.112 + 0.078 * (i % 2), 0.16), Vector3.ZERO, 7)


## Closed eyelids follow the boiler shell. The blanket has two sagging, darned ends.
static func sleepy_face(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var lid: Array[Vector3] = []
		for j: int in range(-2, 3):
			var x: float = side * 0.32 + j * 0.07
			lid.append(Vector3(x, 1.2 + j * j * 0.018, sqrt(0.79 - x * x)))
		k.tube(lid, 0.039, P.DARK, 8)
		k.ball(Vector3(0.24, 0.096, 0.058), ROSE, Vector3(side * 0.425, 1.091, 0.785),
				Vector3(0, 29 * side, 0), 8)
	k.tube([Vector3(-0.072, 1.128, 0.882), Vector3(0, 1.101, 0.901), Vector3(0.074, 1.128, 0.882)],
			0.022, P.DARK, 6)


static func blanket(k: RoundKit) -> void:
	var saved: Transform3D = k.frame
	for i: int in 14:
		var a: float = i * TAU / 14.0
		var b: float = a + 0.102
		k.rod(Vector3(sin(a) * 0.968, 0.876, cos(a) * 0.968),
				Vector3(sin(b) * 0.968, 0.881, cos(b) * 0.968), 0.019, OAT, 5)
	k.frame *= RoundKit.pose(Vector3(0.6, 0.72, 0.68), Vector3(0, 41, 0))
	for side: int in [-1, 1]:
		var tint: Color = PLUM if side < 0 else P.TERRACOTTA
		var rows: Array[PackedVector3Array] = []
		# Width, fall and distance out from the knot.
		for step: Vector3 in [Vector3(0, 0.504, 0.008), Vector3(0.113, 0.49, 0.016),
				Vector3(0.13, 0.444, 0.031), Vector3(0.122, 0.385, 0.043),
				Vector3(0.099, 0.26, 0.077), Vector3(0.089, 0.13, 0.114), Vector3(0, 0, 0.059)]:
			var row := PackedVector3Array()
			for j: int in 8:
				var a: float = j * TAU / 8
				row.append(Vector3(side * 0.36 * step.y + step.x * cos(a), -step.y,
						step.z + step.x * 0.44 * sin(a)))
			rows.append(row)
		k.skin(rows, [WELT, tint, OAT, tint, tint.lightened(0.1), tint])
		for j: int in range(-2, 3):
			var tip := Vector3(side * 0.169 + j * 0.044, -0.473, 0.021)
			k.rod(tip, tip + Vector3(side * 0.027, -0.102 + 0.017 * (j % 2), -0.007), 0.02, tint, 5)
	k.ball(Vector3(0.33, 0.27, 0.29), P.TERRACOTTA, Vector3(0, -0.016, 0.094), Vector3.ZERO, 10)
	k.ball(Vector3(0.16, 0.24, 0.106), OAT, Vector3(0.008, -0.019, 0.201), Vector3(0, 0, 18), 8)
	k.frame = saved


## Lights-up bell. A rising sun cast into the front and a thumb-worn ridge at the lip.
static func bell(k: RoundKit) -> void:
	k.ring(0.692, 0.031, BRONZE, Vector3.UP * 0.207, Vector3.ZERO, 16)
	k.ball(Vector3(0.34, 0.265, 0.143), COPPER, Vector3(0, 0.653, 0.506), Vector3.ZERO, 10)
	k.tube([Vector3(-0.29, 0.59, 0.443), Vector3(-0.15, 0.59, 0.531),
			Vector3(0, 0.59, 0.565), Vector3(0.15, 0.59, 0.531), Vector3(0.29, 0.59, 0.443)], 0.025, OAT, 6)
	for j: int in range(-2, 3):
		var ray := Vector3(sin(j * 0.59), cos(j * 0.59), 0)
		var at := Vector3(0, 0.655, 0.502 - 0.014 * j * j)
		k.rod(at + ray * 0.197, at + ray * 0.301, 0.024, OAT, 6)


## Wendell's key fits the lock under the little hoist bell.
static func hoist(k: RoundKit) -> void:
	k.can(0.18, 0.17, 0.14, BRONZE, Vector3(0.06, 3, 0.092), FRONT, 10)
	k.can(0.113, 0.101, 0.061, COPPER, Vector3(0.71, 1.365, 0.143), FRONT, 10)
	k.ball(Vector3(0.092, 0.09, 0.03), WELT, Vector3(0.71, 1.387, 0.202), Vector3.ZERO, 7)
	k.rod(Vector3(0.71, 1.316, 0.205), Vector3(0.71, 1.385, 0.205), 0.023, WELT, 6)
	for side: int in [-1, 1]:
		var hitch := Vector3(0.49 * side, 0.424, 0.459)
		k.ball(Vector3(0.17, 0.149, 0.16), LEATHER, hitch, Vector3.ZERO, 8)
		k.rod(hitch, hitch + Vector3(0, -0.398, 0), 0.044, P.WOOD_DARK, 7)


## The old guard is rolled away on both sides of the parcel. Three hammer dimples,
## one for each tap, on each wing. The low sill joins them behind the pipes.
static func guard(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var x: float = side * 0.452
		k.box(Vector3(0.226, 0.127, 0.811), P.STEEL_DARK, Vector3(x, 0.369, 0.288), FRONT, 0.106)
		k.tube([Vector3(x, 0.218, 0.338), Vector3(x + side * 0.108, 0.225, 0.388),
				Vector3(x + side * 0.127, 0.632, 0.367), Vector3(x, 0.714, 0.321)], 0.047, P.STEEL, 7)
		for j: int in 3:
			k.ball(Vector3(0.085, 0.087, 0.067), COPPER, Vector3(x + side * 0.134, 0.312 + j * 0.114, 0.399),
					Vector3.ZERO, 6)
	k.rod(Vector3(-0.43, 0.146, 0.516), Vector3(0.43, 0.146, 0.516), 0.066, P.STEEL_DARK, 8)


## Loops bow out in opposite directions. A little pressed blossom holds the ends together.
static func ribbon(k: RoundKit) -> void:
	k.box(Vector3(0.081, 0.453, 0.537), PLUM, Vector3.UP * 0.2, Vector3.ZERO, 0.036)
	k.box(Vector3(0.638, 0.464, 0.075), OAT, Vector3.UP * 0.2, Vector3.ZERO, 0.032)
	for side: int in [-1, 1]:
		var x: float = 0.19 * side
		k.tube([Vector3(0, 0.46, 0), Vector3(x * 0.52, 0.511, -0.02), Vector3(x, 0.507, -0.048),
				Vector3(x * 1.11, 0.469, -0.052), Vector3(x * 0.87, 0.445, -0.04), Vector3(0, 0.449, 0)],
				0.024, OAT, 6)
		k.tube([Vector3(0, 0.463, 0.015), Vector3(x * 0.42, 0.454, 0.094),
				Vector3(x * 0.67, 0.423, 0.194)], 0.022, OAT, 5, 1.36)
	for i: int in 5:
		var a: float = TAU * i / 5
		k.ball(Vector3(0.066, 0.045, 0.102), BERRY, Vector3(sin(a) * 0.049, 0.482, cos(a) * 0.049),
				Vector3(0, rad_to_deg(a), 0), 5)
	k.ball(Vector3.ONE * 0.08, OAT, Vector3.UP * 0.497, Vector3.ZERO, 7)


## The rock is shared and has relief even at the tops. Seat the little trestles on
## the actual triangles. These casts happen once, while RoundKit makes deep_store.
static func _height(rock: TriangleMesh, at: Vector3) -> float:
	var hit: Dictionary = rock.intersect_ray(Vector3(at.x, 4, at.z), Vector3.DOWN)
	if hit.is_empty():
		return 0.0
	var point: Vector3 = hit.position
	return point.y


## A scribed foot. Each corner of the lower rim meets the rock under that corner.
static func _foot(k: RoundKit, rock: TriangleMesh, top: Vector3, radius: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var center_y: float = _height(rock, k.frame * top) - k.frame.origin.y
	for step: int in 5:
		var row := PackedVector3Array()
		for i: int in 8:
			var a: float = TAU * i / 8
			var p: Vector3 = top
			if step in [1, 2, 3]:
				p += Vector3(cos(a), 0, sin(a)) * radius * (0.84 if step == 3 else 1.0)
			if step == 0:
				p.y = center_y
			elif step == 1:
				p.y = _height(rock, k.frame * p) - k.frame.origin.y
			elif step == 2:
				p.y -= 0.055
			row.append(p)
		rows.append(row)
	k.skin(rows, [WELT, P.WOOD_DARK, LEATHER, P.WOOD])


## Worn boards with a pale rolled edge and a darker underside. The short bevels
## keep the end grain visible at either end of a shelf.
static func _board(k: RoundKit, at: Vector3, size: Vector3, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var edge: float = minf(0.07, minf(size.y, size.z) * 0.36)
	for i: int in 6:
		var row := PackedVector3Array()
		var inset: float = edge if i == 1 or i == 4 else 0.0
		var half: float = size.x * 0.5 - (edge if i in [2, 3] else 0.0)
		var y: float = size.y * 0.5 - inset * 0.54
		var z: float = size.z * 0.5 - inset * 0.64
		for corner: Vector2 in [Vector2(-0.76, -1), Vector2(0.76, -1), Vector2(1, -0.52), Vector2(1, 0.58),
				Vector2(0.84, 1), Vector2(-0.84, 1), Vector2(-1, 0.58), Vector2(-1, -0.52)]:
			var p := Vector3(-half if i < 3 else half, 0, 0)
			if i > 0 and i < 5:
				p += Vector3(0, corner.y * y, corner.x * z)
			row.append(at + p)
		rows.append(row)
	k.skin(rows, [tint.darkened(0.31), tint.darkened(0.18), tint, tint.lightened(0.18),
			tint.lightened(0.24), tint.lightened(0.1), tint, tint.darkened(0.18)], true, RoundKit.MATTE, false, false, true)


## A thick fold around the string, narrowing to a crooked tip.
static func _flag(k: RoundKit, at: Vector3, tint: Color, lean: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3(0, -0.485, 0), Vector3(0.061, -0.439, 0.02), Vector3(0.22, -0.115, 0.054),
			Vector3(0.225, -0.046, 0.042), Vector3(0.203, 0.025, 0.03), Vector3(0, 0.033, 0)]:
		var row := PackedVector3Array()
		for j: int in 6:
			var a: float = TAU * j / 6
			var x: float = step.x * cos(a)
			row.append(at + Vector3(x + lean * step.y, step.y - x * lean, step.z * sin(a) - step.y * 0.15))
		rows.append(row)
	k.skin(rows, [tint, tint, tint.lightened(0.1), OAT, P.CREAM_SHADE])


## A slice through the ceiling like the ribs upstairs. Stop at the edge of the
## rock to keep the open view down to the lockers and the hoist.
static func _bay(k: RoundKit, rock: TriangleMesh, at: Vector3, yaw: float, width: float, flags: bool) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, yaw, 0))
	var high: float = 1.93
	for i: int in 17:
		for z: float in [-0.36, 0, 0.36]:
			var sample := Vector3(width * (i / 16.0 - 0.5), 0, z)
			high = maxf(high, _height(rock, k.frame * sample) + 0.25)
	k.frame.origin.y = high
	var reach: float = width * 0.5 - 0.29
	for side: int in [-1, 1]:
		var x: float = reach * side
		_foot(k, rock, Vector3(x, -0.084, -0.19), 0.185)
		k.tube([Vector3(x, -0.11, -0.19), Vector3(x, 0.96, -0.19), Vector3(x, 1.27, -0.129),
				Vector3(x, 1.47, 0.072), Vector3(x, 1.56, 0.325), Vector3(x, 1.56, 0.635)], 0.164, P.CREAM, 9)
		k.can(0.217, 0.189, 0.28, P.GREEN_DARK, Vector3(x, -0.088, -0.19), Vector3.ZERO, 9, 0)
		k.rod(Vector3(x, 1.56, 0.469), Vector3(x, 1.56, 0.678), 0.193, COPPER, 9)
		k.ball(Vector3(0.22, 0.22, 0.097), OAT, Vector3(x, 1.56, 0.669), Vector3.ZERO, 7)
		k.rod(Vector3(x, 0.977, -0.146), Vector3(x, 0.977, 0.172), 0.067, LEATHER, 7)
	_board(k, Vector3(0, -0.083, 0.021), Vector3(width, 0.19, 0.88), P.WOOD)
	_board(k, Vector3(0, 1.54, 0.064), Vector3(width - 0.19, 0.248, 0.532), LEATHER)
	k.rod(Vector3(-reach, 1.347, 0.165), Vector3(reach, 1.347, 0.165), 0.114, P.GREEN, 10)
	for i: int in 4:
		var x: float = (i - 1.5) * reach * 0.56
		k.rod(Vector3(x - 0.066, 1.347, 0.165), Vector3(x + 0.066, 1.347, 0.165), 0.146, P.CREAM_SHADE, 8)
	if flags:
		var tones: Array[Color] = [P.TERRACOTTA, SAGE, BERRY, P.CREAM, P.GREEN, COPPER, PLUM]
		var line: Array[Vector3] = []
		for i: int in 15:
			var u: float = i / 14.0
			var point := Vector3(lerpf(-reach, reach, u), 0.977 - 0.276 * sin(PI * u), 0.115)
			line.append(point)
			if i % 2 == 1:
				_flag(k, point, tones[i >> 1], 0.18 * cos(PI * u))
		k.tube(line, 0.028, P.CREAM_SHADE, 6)


## Set the narrow shelves diagonally along the camera. At the two adjacent
## targets the near edge of the click box ends at x - z = 3.6 and -4.4.
static func shelf(k: RoundKit, rock: TriangleMesh, at: Vector3) -> Vector3:
	k.frame = RoundKit.pose(at + Vector3(0.22, 0, -0.22), DIAGONAL)
	var high: float = 0.0
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			high = maxf(high, _height(rock, k.frame * Vector3(0.245 * x, 0, 0.206 * z)) + 0.247)
	k.frame.origin.y = high
	for x: float in [-0.358, 0.062]:
		for z: float in [-0.162, 0.162]:
			_foot(k, rock, Vector3(x, -0.066, z), 0.077)
	_board(k, Vector3(0, -0.075, 0), Vector3(0.998, 0.15, 0.836), P.WOOD)
	return k.frame.origin


## A slatted chest of spare blankets. The top one has the cold boiler's darn.
static func linen(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at, DIAGONAL)
	_board(k, Vector3(0, 0.17, 0), Vector3(0.818, 0.36, 0.669), WELT)
	for y: float in [0.087, 0.264]:
		_board(k, Vector3(0, y, 0), Vector3(0.884, 0.168, 0.721), P.WOOD)
	for x: float in [-0.338, 0.338]:
		k.rod(Vector3(x, 0.023, 0.351), Vector3(x, 0.352, 0.351), 0.047, LEATHER, 6)
	k.tube([Vector3(-0.163, 0.254, 0.334), Vector3(-0.106, 0.183, 0.423),
			Vector3(0.09, 0.164, 0.43), Vector3(0.167, 0.257, 0.334)], 0.029, P.CREAM_SHADE, 6)
	var chest: Transform3D = k.frame
	var colors: Array[Color] = [PLUM, OAT, P.TERRACOTTA]
	for i: int in 3:
		k.frame = chest * RoundKit.pose(Vector3(0, 0.42 + i * 0.17, 0), Vector3(0, 6 * i - 6, 0))
		_board(k, Vector3.ZERO, Vector3(0.846 - i * 0.023, 0.19, 0.68), colors[i])
		k.rod(Vector3(-0.318, 0, 0.334), Vector3(0.332, 0, 0.334), 0.019, colors[i].darkened(0.38), 6)
	for j: int in 5:
		var start := Vector3(-0.305 + j * 0.137, 0.094, 0.19)
		k.rod(start, start + Vector3(0.074, 0, 0.007), 0.012, P.CREAM, 5)
	k.frame = chest


## A little stool and a bound straw broom for the tracks left by the parcel run.
static func sweep(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at, DIAGONAL)
	var seat := Vector3(0.213, 0.483, -0.052)
	for i: int in 3:
		var out := Vector3(0, 0, 0.219).rotated(Vector3.UP, i * TAU / 3)
		k.rod(seat + out - Vector3.UP * 0.491, seat + out * 0.67, 0.049, P.WOOD_DARK, 7)
	k.lathe([Vector2(0, -0.053), Vector2(0.207, -0.053), Vector2(0.245, -0.018),
			Vector2(0.242, 0.049), Vector2(0.21, 0.086), Vector2(0, 0.074)],
			[LEATHER, P.WOOD, P.GREEN_DARK, P.GREEN, SAGE], seat, Vector3.ZERO, 11)
	for i: int in range(-2, 3):
		var tuft := Vector3(-0.244 + i * 0.082, 0.006, 0.171 - i * i * 0.012)
		k.tube([tuft, Vector3(-0.215 + i * 0.042, 0.273, 0.127), Vector3(-0.19, 0.423, 0.098)],
				0.078, OAT if i % 2 else P.CREAM_SHADE, 7, 0.55)
	var grip := Vector3(0.148, 1.77, -0.124)
	k.rod(Vector3(-0.2, 0.332, 0.115), grip, 0.047, P.WOOD, 8)
	k.rod(Vector3(-0.217, 0.254, 0.128), Vector3(-0.201, 0.339, 0.111), 0.159, P.TERRACOTTA, 9)
	k.rod(grip - Vector3(0.069, 0.276, -0.046), grip + Vector3.UP * 0.034, 0.068, PLUM, 7)
	k.ball(Vector3.ONE * 0.139, BERRY, grip + Vector3.UP * 0.032, Vector3.ZERO, 7)


## The boiler feed is coiled up for the party. Its loose end slots into the reel.
static func hose(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at, DIAGONAL)
	var hub := Vector3(0, 0.643, -0.304)
	k.rod(Vector3(0, -0.022, -0.304), hub, 0.114, LEATHER, 8)
	k.rod(hub, hub + Vector3.BACK * 0.611, 0.155, WELT, 9)
	for j: int in 3:
		k.ring(0.311, 0.081, P.GREEN if j != 1 else P.GREEN_DARK, Vector3(0, 0.527, -0.119 + j * 0.154), FRONT, 12)
	for z: float in [-0.254, 0.278]:
		k.rod(Vector3(0, 0.643, z - 0.034), Vector3(0, 0.643, z + 0.035), 0.227, COPPER, 10)
	k.tube([Vector3(-0.29, 0.587, 0.163), Vector3(-0.235, 0.333, 0.232),
			Vector3(-0.09, 0.247, 0.334), Vector3(0.112, 0.292, 0.344), Vector3(0.187, 0.459, 0.31)],
			0.063, SAGE, 7)
	k.rod(Vector3(0.15, 0.37, 0.33), Vector3(0.208, 0.522, 0.303), 0.088, P.CREAM_SHADE, 7)
	k.rod(Vector3(0, 0.643, 0.29), Vector3(0, 0.643, 0.376), 0.096, WELT, 8)


## One pair left here since the last height mark. Scuffed toes, thick soles and
## open cuffs, one pointing a little further out than the other.
static func _boots(k: RoundKit) -> void:
	var saved: Transform3D = k.frame
	for side: int in [-1, 1]:
		k.frame = saved * RoundKit.pose(Vector3(0.268 * side, 0, 0), Vector3(0, side * 13 + 5, 0))
		_board(k, Vector3(0, 0.052, 0.025), Vector3(0.391, 0.103, 0.609), WELT)
		k.ball(Vector3(0.413, 0.314, 0.58), LEATHER, Vector3(0, 0.202, 0.046), Vector3(-8, 0, 0), 9)
		k.lathe([Vector2(0, 0.091), Vector2(0.172, 0.107), Vector2(0.19, 0.252),
				Vector2(0.154, 0.411), Vector2(0.208, 0.456), Vector2(0.218, 0.568),
				Vector2(0.153, 0.599), Vector2(0.14, 0.492), Vector2(0, 0.414)],
				[WELT, LEATHER, P.TERRACOTTA, PLUM, OAT, P.CREAM, LEATHER, WELT],
				Vector3(0, 0, -0.096), Vector3.ZERO, 9)
		for j: int in 2:
			k.rod(Vector3(-0.091, 0.32 + j * 0.07, 0.116 - j * 0.065),
					Vector3(0.085, 0.342 + j * 0.068, 0.108 - j * 0.065), 0.019, OAT, 5)
		k.ball(Vector3(0.155, 0.053, 0.059), COPPER, Vector3(0.036, 0.183, 0.283), Vector3(0, 0, 9), 6)
	k.frame = saved


## Wendell brought more paper. Three books share one pencil.
static func _books(k: RoundKit) -> void:
	var saved: Transform3D = k.frame
	var colors: Array[Color] = [P.GREEN_DARK, LEATHER, PLUM]
	for i: int in 3:
		k.frame = saved * RoundKit.pose(Vector3(0, 0.083 + i * 0.153, 0), Vector3(0, 5 - 6 * i, 0))
		_board(k, Vector3.ZERO, Vector3(0.86, 0.157, 0.538), colors[i])
		_board(k, Vector3(0.01, 0, 0.024), Vector3(0.805, 0.09, 0.545), P.CREAM_SHADE)
		k.rod(Vector3(-0.4, 0, 0.243), Vector3(-0.4, 0, -0.217), 0.086, colors[i], 7)
	k.rod(Vector3(-0.32, 0.104, 0.139), Vector3(0.254, 0.104, -0.107), 0.037, COPPER, 6)
	k.tube([Vector3(0.243, 0.104, -0.102), Vector3(0.322, 0.104, -0.136)], 0.036, WELT, 6, 0.13)
	k.frame = saved


## A little pot with a bell-shaped flower.
static func _bloom(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.193, 0), Vector2(0.231, 0.042), Vector2(0.281, 0.358),
			Vector2(0.314, 0.374), Vector2(0.313, 0.448), Vector2(0.254, 0.463), Vector2(0.248, 0.409), Vector2(0, 0.405)],
			[WELT, LEATHER, P.TERRACOTTA, OAT, COPPER, OAT, LEATHER, WELT], Vector3.ZERO, Vector3.ZERO, 10)
	for i: int in 5:
		var a: float = TAU * i / 5
		k.ball(Vector3(0.232, 0.165, 0.455), P.GREEN if i % 2 else SAGE,
				Vector3(0.139 * sin(a), 0.522, 0.139 * cos(a)), Vector3(-31, 72 * i, 0), 6)
	k.tube([Vector3(0, 0.365, 0), Vector3(-0.12, 0.871, 0), Vector3(-0.06, 1.066, 0.043),
			Vector3(0.078, 1.11, 0.101), Vector3(0.179, 1.014, 0.121)], 0.029, P.GREEN_DARK, 6)
	k.lathe([Vector2(0, 0.067), Vector2(0.157, 0.048), Vector2(0.189, 0.008),
			Vector2(0.194, 0.053), Vector2(0.118, 0.161), Vector2(0.096, 0.235), Vector2(0, 0.266)],
			[PLUM, BERRY, ROSE, BERRY, ROSE, SAGE], Vector3(0.213, 0.793, 0.138), Vector3(-7, 0, 13), 9)


## A pair of small mittens still joined by their cord, looped over the return.
static func _mittens(k: RoundKit) -> void:
	k.tube([Vector3(-0.257, 0.852, 0.227), Vector3(-0.116, 1.371, 0.038),
			Vector3(-0.063, 1.463, 0.094), Vector3(0, 1.481, 0.192), Vector3(0.073, 1.395, 0.296),
			Vector3(0.245, 0.739, 0.285)], 0.027, OAT, 6)
	var saved: Transform3D = k.frame
	for side: int in [-1, 1]:
		var cuff := Vector3(-0.257, 0.852, 0.227) if side < 0 else Vector3(0.245, 0.739, 0.285)
		k.frame = saved * RoundKit.pose(cuff, Vector3(7, side * 11, side * 12))
		k.ball(Vector3(0.409, 0.592, 0.286), PLUM, Vector3(0, -0.276, 0), Vector3.ZERO, 10)
		k.ball(Vector3(0.19, 0.32, 0.207), BERRY, Vector3(-0.175 * side, -0.226, 0.024),
				Vector3(0, 0, -28 * side), 7)
		k.lathe([Vector2(0, -0.103), Vector2(0.188, -0.103), Vector2(0.218, -0.075),
				Vector2(0.209, 0.022), Vector2(0.177, 0.059), Vector2(0, 0.052)],
				[BERRY, ROSE, P.CREAM_SHADE, OAT, P.CREAM], Vector3.ZERO, Vector3.ZERO, 9)
		for i: int in range(-1, 2):
			k.rod(Vector3(i * 0.079 - 0.014, -0.267, 0.132), Vector3(i * 0.079 + 0.018, -0.217, 0.127), 0.015, OAT, 5)
	k.frame = saved


## A low return with rounded elbows, following the rock on either side of the room.
static func _return_pipe(k: RoundKit, rock: TriangleMesh, at: Vector3, yaw: float, reach: float) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, yaw, 0))
	var high: float = 0.0
	for i: int in 25:
		var x: float = reach * (i / 12.0 - 1.0)
		high = maxf(high, _height(rock, k.frame * Vector3(x, 0, 0)) + 0.49)
	k.frame.origin.y = high
	for side: int in [-1, 1]:
		_foot(k, rock, Vector3(side * reach, -0.314, 0), 0.181)
		var x: float = side * (reach - 0.62)
		k.rod(Vector3(x - 0.11, 0, 0), Vector3(x + 0.11, 0, 0), 0.193, COPPER, 9)
		for edge: int in [-1, 1]:
			var join_at := Vector3(x + 0.124 * edge, 0, 0)
			k.rod(join_at - Vector3.RIGHT * 0.029, join_at + Vector3.RIGHT * 0.029, 0.165, OAT, 8)
	k.tube([Vector3(-reach, -0.374, 0), Vector3(-reach, -0.192, 0), Vector3(-reach + 0.062, -0.064, 0),
			Vector3(-reach + 0.193, 0, 0), Vector3(reach - 0.193, 0, 0), Vector3(reach - 0.062, -0.064, 0),
			Vector3(reach, -0.192, 0), Vector3(reach, -0.374, 0)], 0.133, P.GREEN, 9)


static func bays(k: RoundKit, area: WalkArea, rock: TriangleMesh) -> void:
	_bay(k, rock, area.cell_to_world(Vector2i(3, 0)) + Vector3.RIGHT, 0, 5.42, true)
	_bay(k, rock, area.cell_to_world(Vector2i(9, 0)), 0, 5.55, false)
	var rail: Transform3D = k.frame
	k.frame = rail * RoundKit.pose(Vector3(-1.662, 0, 0))
	_books(k)
	k.frame = rail * RoundKit.pose(Vector3(1.797, 0, 0))
	_bloom(k)
	_bay(k, rock, area.cell_to_world(Vector2i(0, 4)) + Vector3.BACK * 1.15, 90, 5.28, false)
	rail = k.frame
	k.frame = rail * RoundKit.pose(Vector3(0.958, 0, 0))
	_boots(k)
	k.frame = rail * RoundKit.pose(Vector3(-0.913, 0, 0))
	_mittens(k)
	_return_pipe(k, rock, area.cell_to_world(Vector2i(14, 5)) + Vector3.BACK * 0.8, 90, 3.25)
	_return_pipe(k, rock, area.cell_to_world(Vector2i(0, 7)) + Vector3.RIGHT * 0.14, 90, 1.97)
	k.frame = Transform3D.IDENTITY
