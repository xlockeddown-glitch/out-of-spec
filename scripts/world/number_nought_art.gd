extends RoundKit
## Number Nought's fixed fittings share the one matte surface in Scenery/Solid.

const OAK := Color("#995637")
const BARK := Color("#603740")
const GRAIN := Color("#c77b50")
const WORN := Color("#e4ac76")
const CLAY := Color("#b96950")
const PLUM := Color("#704466")
const SAGE := Color("#84965e")
const MOSS := Color("#526045")
const BUTTER := Color("#f4d795")
const MILK := Color("#ffefd0")
const BRONZE := Color("#966144")
const BRASS := Color("#d8a365")
const IRON := Color("#554352")
const CHINA := Color("#b7beb0")
const INK := MaybeYardProps.INK
const SIDE := Vector3(0, 0, 90)
const FACE := Vector3(90, 0, 0)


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
		Vector2(0.46, 0.024), Vector2(0.375, 0.024), Vector2(0.36, 0.014), Vector2(0, 0.014)],
		[BRONZE, BRONZE, BUTTER, BRASS, BARK, WORN], Vector3.ZERO, Vector3.ZERO, 24)
	for i: int in 4:
		var a: float = i * PI / 2
		var arm := Vector3(cos(a), 0, sin(a))
		rod(arm * 0.06 + Vector3.UP * 0.014, arm * 0.33 + Vector3.UP * 0.014, 0.012, INK, 6)
		var peg := Vector3(cos(a + PI / 4) * 0.411, 0.024, sin(a + PI / 4) * 0.411)
		ball(Vector3(0.068, 0.011, 0.068), IRON, peg, Vector3.ZERO, 6)
	can(0.084, 0.048, 0.052, BRONZE, Vector3.UP * 0.008, Vector3.ZERO, 10)
	# A bent stay beside the line steadies the old air pipe. The bob clears the clip.
	tube([Vector3(-0.283, 0.008, 0.076), Vector3(-0.283, 2.86, 0.076),
		Vector3(-0.26, 3.02, 0.069), Vector3(-0.18, 3.18, 0.044)], 0.052, BRONZE, 8)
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
		# A little piece of cheese over the old cellar label.
		_board(Vector3(0.44, 0.11, 0.24), Vector3(0, 1.213, 0), BUTTER, 0.097, FACE)
		for pit: Vector3 in [Vector3(-0.1, 1.21, 0.07), Vector3(0.044, 1.267, 0.053), Vector3(0.1, 1.17, 0.085)]:
			ball(Vector3(pit.z, pit.z, 0.022), BRONZE, Vector3(pit.x, pit.y, 0.054), Vector3.ZERO, 6)
	else:
		_board(Vector3(1.04, 0.08, 0.105), Vector3(0, 0.22, 0.044), GRAIN, 0.04)
		rod(Vector3(0.073, 0.286, 0.07), Vector3(0.38, 0.286, 0.07), 0.029, MILK)


# Each bay has its own vault. The stone between the two rises right up to the ceiling.
func dress_walls(shelf: Vector3) -> void:
	frame = Transform3D.IDENTITY
	for x: float in [-7.88, -6.06]:
		_board(Vector3(0.18, 2.69, 0.138), Vector3(x, 1.31, -8.41), OAK, 0.058)
		_board(Vector3(0.22, 0.2, 0.41), Vector3(x, 2.58, -8.57), BRASS, 0.074)
	for i: int in 4:
		var center := Vector3(-7.668 + 0.465 * i, 1.625, -8.416)
		_board(Vector3(0.46, 1.818, 0.11), center, GRAIN if i & 1 else CLAY, 0.046)
	_board(Vector3(1.962, 0.17, 0.153), Vector3(-6.97, 2.481, -8.387), BARK, 0.058)
	_arch(-6.97, 0.91, 0.96)
	_arch(7, 2.91, 1.61)
	for x: float in [-7.5, -6.45]:
		_crate(Vector3(x, 0, -8))
	frame = pose(shelf)
	for i: int in 8:
		var back := Vector3(-3.66 + 0.76 * i, 1.514, -0.429)
		_board(Vector3(0.751, 2.552, 0.055), back, OAK if i & 1 else OAK.darkened(0.1), 0.023)
	# The view over the shelf click rises from y = 2 at z = -8.8. At the front
	# edge of the beam it reaches 2.666 m. Hang both bundles left of that view.
	_board(Vector3(6.21, 0.219, 0.818), Vector3(-1, 2.82, -0.013), SAGE, 0.109)
	_straining_bag(Vector3(-3.47, 2.81, 0.404))
	_herbs(Vector3(-1.9, 2.81, 0.404))


func _arch(center: float, span: float, rise: float) -> void:
	var rib: Array[Vector3] = []
	var trim: Array[Vector3] = []
	for i: int in 17:
		var a: float = PI * i / 16
		var p := Vector3(center + span * cos(a), 2.62 + rise * sin(a), -8.694)
		rib.append(p)
		trim.append(p + Vector3(0, -0.048, 0.154))
	tube(rib, 0.191, OAK, 10)
	tube(trim, 0.062, WORN, 8)
	# Saddles clamp the split timbers, with a domed peg on the front of each one.
	for i: int in range(2, 16, 3):
		var along: Vector3 = rib[i + 1] - rib[i - 1]
		var tilt := Vector3(0, 0, rad_to_deg(atan2(along.y, along.x)))
		_board(Vector3(0.185, 0.445, 0.498), rib[i], MOSS if i != 8 else PLUM, 0.072, tilt)
		ball(Vector3(0.119, 0.119, 0.076), BRASS, rib[i] + Vector3.BACK * 0.241, Vector3.ZERO, 8)


func _crate(at: Vector3) -> void:
	frame = pose(at)
	# Slatted cheese hampers with two broad hoops and a lifting loop.
	_board(Vector3(0.831, 0.73, 0.742), Vector3(0, 0.33, 0.055), OAK, 0.148)
	for i: int in 4:
		var x: float = 0.206 * (i - 1.5)
		_board(Vector3(0.195, 0.687, 0.094), Vector3(x, 0.34, 0.414), CLAY if i & 1 else GRAIN, 0.039)
	for h: float in [0.123, 0.586]:
		_board(Vector3(0.896, 0.092, 0.832), Vector3(0, h, 0.069), BARK, 0.109)
		for s: int in [-1, 1]:
			ball(Vector3(0.06, 0.06, 0.038), BRASS, Vector3(0.31 * s, h, 0.483), Vector3.ZERO, 6)
	_board(Vector3(0.954, 0.115, 0.846), Vector3(0, 0.719, 0.066), WORN, 0.114)
	tube([Vector3(-0.128, 0.4, 0.437), Vector3(-0.097, 0.304, 0.486),
		Vector3(0, 0.274, 0.498), Vector3(0.097, 0.304, 0.486), Vector3(0.128, 0.4, 0.437)], 0.027, BUTTER)
	if at.x < -7:
		for s: int in [-1, 1]:
			_boot(Vector3(s * 0.199, 0.771, -0.061 + s * 0.048))
	else:
		_wax_crock()


# Chet has left a pair to polish. Turn the cuffs over and leave the tops open.
func _boot(at: Vector3) -> void:
	_board(Vector3(0.324, 0.09, 0.556), at + Vector3(0, 0.035, 0.125), INK, 0.145)
	ball(Vector3(0.339, 0.252, 0.417), GRAIN, at + Vector3(0, 0.146, 0.204), Vector3.ZERO, 10)
	lathe([Vector2.ZERO, Vector2(0.141, 0), Vector2(0.162, 0.13), Vector2(0.123, 0.245),
		Vector2(0.154, 0.415), Vector2(0.18, 0.431), Vector2(0.177, 0.52),
		Vector2(0.138, 0.544), Vector2(0.117, 0.512), Vector2(0, 0.481)],
		[BARK, OAK, GRAIN, OAK, BARK, PLUM, WORN, BARK, INK], at + Vector3.UP * 0.035, Vector3.ZERO, 10)
	for h: float in [0.297, 0.36]:
		rod(at + Vector3(-0.093, h, 0.104), at + Vector3(0.092, h + 0.027, 0.104), 0.017, BUTTER, 6)


func _wax_crock() -> void:
	var at := Vector3(0, 0.768, 0.072)
	lathe([Vector2.ZERO, Vector2(0.174, 0), Vector2(0.251, 0.039), Vector2(0.306, 0.231),
		Vector2(0.292, 0.39), Vector2(0.201, 0.476), Vector2(0.189, 0.531),
		Vector2(0.244, 0.549), Vector2(0.235, 0.605), Vector2(0, 0.605)],
		[MOSS, MOSS, SAGE, MILK, SAGE, MOSS, WORN, GRAIN, BUTTER], at, Vector3.ZERO, 14)
	tube([at + Vector3(0.18, 0.531, 0), at + Vector3(0.31, 0.501, 0),
		at + Vector3(0.377, 0.416, 0), at + Vector3(0.363, 0.337, 0), at + Vector3(0.266, 0.286, 0)], 0.044, MOSS)
	# Wax has run down the outside of the lip.
	tube([at + Vector3(0, 0.581, 0.17), at + Vector3(0, 0.568, 0.24),
		at + Vector3(0, 0.491, 0.251), at + Vector3(0.023, 0.419, 0.269)], 0.042, BUTTER, 7, 0.73)
	ball(Vector3(0.092, 0.138, 0.08), BUTTER, at + Vector3(0.023, 0.407, 0.271), Vector3.ZERO, 8)


func rack(at: Vector3) -> void:
	frame = pose(at)
	var posts: Array[float] = [-3.91, 0.0, 1.91]
	for x: float in posts:
		# The middle support stops under the upper shelf, clear of the opening.
		var top: float = 1.32 if x == 0.0 else 2.65
		_board(Vector3(0.196, top + 0.04, 0.701), Vector3(x, (top - 0.04) * 0.5, -0.037), SAGE, 0.084)
		if x != 0.0:
			_board(Vector3(0.31, 0.168, 0.789), Vector3(x, 2.66, -0.054), WORN, 0.091)
	for row: int in 2:
		var level: float = row + 0.268
		_board(Vector3(6.188, 0.16, 0.83), Vector3(-1, level, 0), BUTTER, 0.092)
		_board(Vector3(6.112, 0.081, 0.073), Vector3(-1, level - 0.014, 0.414), MOSS, 0.03)
		for x: float in posts:
			ball(Vector3(0.107, 0.107, 0.041), BRASS, Vector3(x, level, 0.437), Vector3.ZERO, 8)
	# One heavy wheel left intact. Leave the other cubbies visibly empty.
	_wheel(Vector3(-3.5, 0.69, 0), 2)
	_wheel(Vector3(-1.9, 0.69, 0), 0)
	_wheel(Vector3(1.3, 0.69, 0), 3)
	_wheel(Vector3(-2.7, 1.69, 0), 1)
	_wheel(Vector3(-1.1, 1.69, 0), 3)
	_wheel(Vector3(0.5, 1.69, 0), 2)


func _wheel(at: Vector3, kind: int) -> void:
	var rind: Color = [WORN, PLUM, SAGE, CLAY][kind]
	if kind == 0:
		lathe([Vector2.ZERO, Vector2(0.305, 0), Vector2(0.36, 0.067), Vector2(0.373, 0.28),
			Vector2(0.36, 0.493), Vector2(0.305, 0.56), Vector2(0, 0.56)],
			[BUTTER, BRASS, rind, rind, BRASS, BUTTER], at + Vector3.RIGHT * 0.28, SIDE)
		for s: int in [-1, 1]:
			ring(0.359, 0.019, MILK, at + Vector3.RIGHT * (s * 0.162), SIDE, 14)
		return
	# Rounded rind with a wedge missing. Use the same corners for the two cut faces.
	var gap: float = [0.0, 1.52, 1.23, 1.89][kind]
	var start: float = 0.78 + gap * 0.5
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(-0.247, 0), Vector2(-0.247, 0.287), Vector2(-0.213, 0.354),
			Vector2(0.213, 0.354), Vector2(0.247, 0.287), Vector2(0.247, 0)]:
		var arc := PackedVector3Array()
		for j: int in 15:
			var angle: float = start + (TAU - gap) * j / 14
			arc.append(at + Vector3(step.x, step.y * cos(angle), step.y * sin(angle)))
		rows.append(arc)
	skin(rows, [rind, rind.lightened(0.18), rind, rind.lightened(0.18), rind], false)
	for j: int in [0, 14]:
		var cut: Array[PackedVector3Array] = []
		for i: int in 3:
			cut.append(PackedVector3Array([rows[i][j], rows[5 - i][j]]))
		skin_from(cut, [BUTTER, WORN], at + Vector3(0, -0.2, -0.2))
	var radial := Vector3(0, cos(start), sin(start))
	for pit: Vector3 in [Vector3(-0.12, 0.21, 0.113), Vector3(0.055, 0.109, 0.082), Vector3(0.119, 0.265, 0.061)]:
		ball(Vector3(pit.z, 0.022, pit.z), BRONZE, at + Vector3.RIGHT * pit.x + radial * pit.y,
			Vector3(rad_to_deg(start) - 90, 0, 0), 6)


func _hook(at: Vector3) -> void:
	rod(at + Vector3.UP * 0.03, at + Vector3(0, -0.159, -0.091), 0.028, BRONZE)
	ball(Vector3(0.116, 0.116, 0.075), BRASS, at + Vector3.DOWN * 0.012, Vector3.ZERO, 8)


func _straining_bag(at: Vector3) -> void:
	_hook(at)
	var knot := at + Vector3(0, -0.299, -0.14)
	tube([at, at + Vector3(0.05, -0.13, -0.01), knot], 0.02, BUTTER)
	# Gathered cheesecloth, a soft belly and a tied-off neck.
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, -0.55), Vector2(0.166, -0.517), Vector2(0.226, -0.4),
			Vector2(0.219, -0.343), Vector2(0.208, -0.315), Vector2(0.18, -0.24),
			Vector2(0.068, -0.03), Vector2(0.083, 0.037), Vector2(0.147, 0.104), Vector2(0, 0.083)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a: float = TAU * i / 16
			var r: float = step.x * (1 + 0.109 * sin(a * 5))
			row.append(knot + Vector3(cos(a) * r, step.y, sin(a) * r * 0.75))
		rows.append(row)
	skin(rows, [WORN, BUTTER, PLUM, MILK, PLUM, MILK, WORN, MILK, BUTTER])
	ring(0.085, 0.031, PLUM, knot, Vector3.ZERO, 10)


func _herbs(at: Vector3) -> void:
	_hook(at)
	var knot := at + Vector3(0, -0.216, -0.14)
	rod(knot, at, 0.025, WORN)
	for i: int in 3:
		var offset: float = (i - 1) * 0.18
		var end := knot + Vector3(offset, -0.613 + absf(offset), -offset * 0.18)
		rod(knot, end, 0.021, MOSS, 6)
		for j: int in 4:
			var side: int = -1 if j & 1 else 1
			var p := knot.lerp(end, j * 0.189 + 0.32) + Vector3(side * 0.043, -0.046, 0.016)
			ball(Vector3(0.127, 0.266, 0.092), SAGE if j % 3 else MOSS,
				p, Vector3(-18, 0, side * 37), 8)
		ball(Vector3(0.128, 0.181, 0.109), PLUM, end, Vector3.ZERO, 8)
	ring(0.05, 0.03, BUTTER, knot + Vector3.DOWN * 0.07, Vector3.ZERO, 8)


func hoist(at: Vector3) -> void:
	drum(at)
	winch(at)
	hoist_trim(at)


func drum(at: Vector3) -> void:
	frame = pose(at)
	for i: int in 8:
		var top: float = 0.132 + 0.012 * sin(i)
		_board(Vector3(3.986, top + 0.166, 0.489), Vector3(0, (top - 0.166) * 0.5, i * 0.5 - 1.75),
			GRAIN if i & 1 else OAK, 0.094)
	# Set the rails and studs back from the lower corner of the hoist exit's view.
	for s: int in [-1, 1]:
		_board(Vector3(3.72, 0.226, 0.219), Vector3(0, 0.21, s * 1.851), BARK, 0.089)
		for x: int in [-1, 1]:
			ball(Vector3(0.188, 0.09, 0.188), BRASS, Vector3(x * 1.63, 0.318, s * 1.851), Vector3.ZERO, 8)
	_barrel()


func hoist_trim(at: Vector3) -> void:
	frame = pose(at)
	# Two chocks keep the sloshing barrel from rolling into the hoist.
	for s: int in [-1, 1]:
		_board(Vector3(2.672, 0.354, 0.413), Vector3(0, 0.264, s * 0.653), SAGE, 0.106)
	# Brace the beam from above to leave the hoist exit in view.
	rod(Vector3(-1.753, 3.103, 0.945), Vector3(-2.7, 2.918, 0.945), 0.075, OAK)


func _barrel() -> void:
	# Four corners per stave. The narrow dark groove continues over the bulge.
	var rows: Array[PackedVector3Array] = []
	var wood: Array[Color] = []
	for step: Vector2 in [Vector2(-1.465, 0), Vector2(-1.465, 0.731), Vector2(-1.399, 0.784),
			Vector2(-0.68, 0.859), Vector2(0, 0.886), Vector2(0.68, 0.859),
			Vector2(1.399, 0.784), Vector2(1.465, 0.731), Vector2(1.465, 0)]:
		var row := PackedVector3Array()
		for i: int in 14:
			for f: float in [0.045, 0.12, 0.88, 0.955]:
				var a: float = TAU * (i + f) / 14
				var r: float = step.y * (0.97 if f < 0.1 or f > 0.9 else 1.0)
				row.append(Vector3(step.x, 1 + r * cos(a), r * sin(a)))
		rows.append(row)
	for i: int in 14:
		wood.append_array([MILK, BUTTER if i & 1 else WORN, GRAIN, BARK] as Array[Color])
	skin(rows, wood, true, MATTE, false, false, true)
	for s: int in [-1, 1]:
		ring(0.785, 0.054, IRON, Vector3(s * 1.333, 1, 0), SIDE, 20, MATTE, 1.94)
		ring(0.863, 0.043, MOSS, Vector3(s * 0.596, 1, 0), SIDE, 20, MATTE, 2.1)
	# A recessed lid and a hand crank on the end facing the player.
	lathe([Vector2.ZERO, Vector2(0.674, 0), Vector2(0.718, 0.041), Vector2(0.693, 0.108),
		Vector2(0.593, 0.128), Vector2(0.544, 0.084), Vector2(0.263, 0.084),
		Vector2(0.23, 0.169), Vector2(0.134, 0.202), Vector2(0, 0.202)],
		[BARK, IRON, MOSS, SAGE, BRASS, OAK, BRONZE, BRASS, BUTTER], Vector3(1.428, 1, 0), -SIDE, 18)
	for i: int in 6:
		var a: float = i * TAU / 6
		ball(Vector3(0.07, 0.11, 0.11), MILK, Vector3(1.54, 1 + 0.635 * cos(a), 0.635 * sin(a)), Vector3.ZERO, 6)
	rod(Vector3(1.606, 0.962, 0.019), Vector3(1.606, 1.532, -0.25), 0.093, IRON)
	lathe([Vector2.ZERO, Vector2(0.109, 0), Vector2(0.119, 0.081), Vector2(0.085, 0.205),
		Vector2(0.11, 0.349), Vector2(0.094, 0.403), Vector2(0, 0.424)],
		[IRON, BRASS, PLUM, PLUM, WORN, BRASS], Vector3(1.534, 1.53, -0.25), -SIDE, 10)


func winch(at: Vector3) -> void:
	frame = pose(at)
	lathe([Vector2.ZERO, Vector2(0.202, 0), Vector2(0.186, 0.29), Vector2(0.132, 0.34),
		Vector2(0.129, 2.687), Vector2(0.173, 2.954), Vector2(0.142, 3.047), Vector2(0, 3.059)],
		[BARK, IRON, BRASS, SAGE, MOSS, BRASS, BUTTER], Vector3(-1.78, 0.096, 1), Vector3.ZERO, 10)
	rod(Vector3(-3.447, 2.8, 1), Vector3(-1.45, 2.8, 1), 0.143, BUTTER, 10)
	lathe([Vector2.ZERO, Vector2(0.285, 0), Vector2(0.323, 0.047), Vector2(0.26, 0.14),
		Vector2(0.323, 0.23), Vector2(0.301, 0.28), Vector2(0.165, 0.28),
		Vector2(0.118, 0.343), Vector2(0, 0.343)], [BARK, BRASS, IRON, IRON, BRASS, WORN, BRONZE, MILK],
		Vector3(-3, 2.61, 0.86), FACE, 14)
	# The fourteen pairs of stripe ends are the measuring rod's original stations.
	for i: int in 14:
		var foot := Vector3(-3, 0.305 + i * 0.16, 1)
		var stripe: Color = MaybeYardProps.STEEL if i & 1 else INK
		lathe([Vector2.ZERO, Vector2(0.039, 0), Vector2(0.07, 0.018),
			Vector2(0.07, 0.168), Vector2(0.039, 0.19), Vector2(0, 0.19)],
			[stripe], foot, Vector3.ZERO, 8)
	# The rope now seats in the boss of the lift, closing the old gap beneath it.
	lathe([Vector2(0, -0.04), Vector2(0.61, -0.04), Vector2(0.679, 0.055),
		Vector2(0.679, 0.154), Vector2(0.625, 0.206), Vector2(0.554, 0.206),
		Vector2(0.515, 0.173), Vector2(0.222, 0.173), Vector2(0.151, 0.294),
		Vector2(0.094, 0.333), Vector2(0, 0.333)],
		[BARK, MOSS, SAGE, BRASS, MILK, BARK, BUTTER, SAGE, BRASS, BRONZE], Vector3(-3, 0, 1), Vector3.ZERO, 18)


func tank(at: Vector3) -> void:
	frame = pose(at)
	var radius: float = DipstickQuest.TANK_CM / 200.0 + 0.02
	# A rolled seam at each end and a pair of straps, formed in the shell.
	lathe([Vector2.ZERO, Vector2(0.463, 0), Vector2(0.501, 0.029), Vector2(0.55, 0.014),
		Vector2(radius, 0.106), Vector2(radius, 0.235), Vector2(0.64, 0.251),
		Vector2(0.64, 0.369), Vector2(radius, 0.385), Vector2(radius, 1.415),
		Vector2(0.64, 1.431), Vector2(0.64, 1.549), Vector2(radius, 1.565),
		Vector2(radius, 1.694), Vector2(0.55, 1.786), Vector2(0.501, 1.771),
		Vector2(0.463, 1.8), Vector2(0, 1.8)],
		[MOSS, BRONZE, BRASS, SAGE, SAGE, IRON, BRASS, IRON, CHINA, IRON, BRASS, IRON, SAGE, SAGE, BRASS, BRONZE, MOSS],
		Vector3(-0.9, 0.76, 0), -SIDE, 24)
	for s: int in [-1, 1]:
		var x: float = s * 0.59
		_board(Vector3(0.274, 0.238, 1.26), Vector3(x, 0.083, 0), OAK, 0.101)
		for end: int in [-1, 1]:
			_board(Vector3(0.216, 0.476, 0.205), Vector3(x, 0.265, end * 0.444),
				GRAIN, 0.083, Vector3(24 * end, 0, 0))
		for angle: float in [0.4, 1.56, 2.49]:
			var pin := Vector3(x, 0.76 + 0.633 * cos(angle), 0.633 * sin(angle))
			ball(Vector3.ONE * 0.074, BRONZE, pin, Vector3.ZERO, 6)
	# Leave Edda's pouring point at the center of the dark throat.
	var hole: Vector3 = DipstickProps.HOLE
	lathe([Vector2(0, -0.19), Vector2(0.118, -0.19), Vector2(0.112, -0.059),
		Vector2(0.14, -0.042), Vector2(0.134, 0.025), Vector2(0.089, 0.027),
		Vector2(0.08, 0.004), Vector2(0, 0.004)], [IRON, BRONZE, BRONZE, BRASS, BUTTER, BARK, INK],
		hole, Vector3.ZERO, 12)
	tube([hole + Vector3(0, 0.019, 0.11), hole + Vector3(0, -0.038, 0.146),
		hole + Vector3(0.044, -0.069, 0.21), hole + Vector3(0.069, -0.102, 0.28)], 0.038, WORN, 7, 0.73)
	ball(Vector3(0.086, 0.08, 0.129), BUTTER, hole + Vector3(0.066, -0.109, 0.303), Vector3(30, 0, 0), 8)
	# Both stand low and to the sides, so the tank's round end stays in view.
	_ledger(Vector3(1.485, 0, -0.31))
	for s: int in [-1, 1]:
		_measure(Vector3(1.42 + s * 0.24, 0, 0.385))


func _ledger(at: Vector3) -> void:
	lathe([Vector2(0, -0.039), Vector2(0.276, -0.039), Vector2(0.306, 0.056),
		Vector2(0.218, 0.122), Vector2(0.111, 0.139), Vector2(0.082, 0.308),
		Vector2(0.073, 0.379), Vector2(0.111, 0.428), Vector2(0.19, 0.568), Vector2(0, 0.6)],
		[BARK, MOSS, SAGE, BRASS, OAK, GRAIN, BRASS, OAK, BARK], at, Vector3.ZERO, 12)
	at.y -= 0.3
	_board(Vector3(0.842, 0.103, 0.612), at + Vector3.UP * 0.891, PLUM, 0.097)
	rod(at + Vector3(0, 0.95, -0.279), at + Vector3(0, 0.95, 0.279), 0.043, BARK)
	for s: int in [-1, 1]:
		# A pair of curved page blocks. Each leaf rises from the gutter, then curls down.
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(0.009, 0.962), Vector2(0.016, 0.984), Vector2(0.106, 1.029),
				Vector2(0.238, 1.04), Vector2(0.35, 1.018), Vector2(0.361, 0.991)]:
			var p := at + Vector3(step.x * s, step.y, 0)
			var row := PackedVector3Array()
			for corner: Vector2 in [Vector2(0, -0.24), Vector2(0, 0.24), Vector2(-0.026, 0.247),
					Vector2(-0.038, 0.246), Vector2(-0.105, 0.229), Vector2(-0.105, -0.229),
					Vector2(-0.038, -0.246), Vector2(-0.026, -0.247)]:
				row.append(p + Vector3(0, corner.x, corner.y))
			rows.append(row)
		for i: int in [0, -1]:
			var cap := PackedVector3Array()
			for j: int in 8:
				cap.append(rows[i][0] + Vector3(0, -0.051, 0.24))
			if i == 0: rows.push_front(cap)
			else: rows.append(cap)
		skin(rows, [MILK, BUTTER, WORN, BUTTER, BRONZE, BUTTER, WORN, BUTTER], true, MATTE, false, false, true, true)
		# The two loads and Edda's double underline, without letters or numbers.
		for z: float in [-0.118, -0.018, 0.093, 0.138]:
			tube([at + Vector3(s * 0.096, 1.025, z), at + Vector3(s * 0.226, 1.041, z),
				at + Vector3(s * 0.304, 1.027, z)], 0.011, INK if z < 0 else PLUM, 5)
	tube([at + Vector3(0, 0.982, 0.088), at + Vector3(0, 0.975, 0.248),
		at + Vector3(0.028, 0.942, 0.313), at + Vector3(0.046, 0.831, 0.329)], 0.023, SAGE)


func _measure(at: Vector3) -> void:
	# Two matching measuring cans. Thick rims and hinged bails with wooden grips.
	lathe([Vector2(0, -0.04), Vector2(0.174, -0.04), Vector2(0.227, 0.031),
		Vector2(0.212, 0.082), Vector2(0.218, 0.303), Vector2(0.227, 0.317),
		Vector2(0.227, 0.404), Vector2(0.217, 0.421), Vector2(0.217, 0.492),
		Vector2(0.132, 0.561), Vector2(0.149, 0.603), Vector2(0.126, 0.627), Vector2(0, 0.627)],
		[BARK, BRONZE, BRASS, CLAY, OAK, MILK, WORN, CLAY, GRAIN, BARK, BRASS, BUTTER],
		at, Vector3.ZERO, 12)
	tube([at + Vector3(-0.2, 0.449, 0), at + Vector3(-0.197, 0.642, 0),
		at + Vector3(-0.124, 0.744, 0), at + Vector3(0.124, 0.744, 0),
		at + Vector3(0.197, 0.642, 0), at + Vector3(0.2, 0.449, 0)], 0.022, IRON)
	rod(at + Vector3(-0.109, 0.744, 0), at + Vector3(0.109, 0.744, 0), 0.046, WORN)
	for s: int in [-1, 1]:
		ball(Vector3(0.049, 0.092, 0.092), BRASS, at + Vector3(s * 0.211, 0.452, 0), Vector3.ZERO, 6)
