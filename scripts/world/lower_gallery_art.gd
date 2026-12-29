extends "res://scripts/world/gallery_form.gd"
## The gallery shares its crystal cuts with the pool and its pipe lengths with Nana's live rig.
## Everything here stays still. Scenery keeps the single indexed mesh between visits.

const BARK := Color("#563643")
const WALNUT := Color("#814839")
const CLAY := Color("#bc6846")
const PEACH := Color("#e89760")
const BREAD := Color("#f4c18b")
const LINEN := Color("#f6e6c9")
const SAGE := Color("#89a474")
const PINE := Color("#526754")
const PLUM := Color("#885575")
const LILAC := Color("#c08ba3")
const FACE := Vector3(90, 0, 0)

var _rock: TriangleMesh


func join(root: Node3D) -> void:
	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = mesh()
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(solid)


# Heavy cloth curtain on a gently sagging wooden rod with fat wooden rings, deep round folds,
# a soft uneven hem, a braided side tie-back tassel, and a stitched round felt patch for the dots.
func curtain(n: int, tint: Color) -> void:
	# Gently sagging wooden curtain rod (y = 1.84 at ends, dipping to 1.79 in the middle).
	tube([
		Vector3(-0.89, 1.84, -0.82),
		Vector3(-0.45, 1.805, -0.82),
		Vector3(0.0, 1.79, -0.82),
		Vector3(0.45, 1.805, -0.82),
		Vector3(0.89, 1.84, -0.82),
	], 0.058, WALNUT, 5)
	for side: int in [-1, 1]:
		lathe([Vector2(0, -0.055), Vector2(0.094, -0.055), Vector2(0.098, 0.14),
				Vector2(0.064, 0.22), Vector2(0.056, 1.74), Vector2(0.095, 1.81),
				Vector2(0.098, 1.91), Vector2(0.068, 1.98), Vector2(0, 2.01)],
				[BARK, WALNUT, BREAD, CLAY, WALNUT, PEACH, BREAD, LINEN],
				Vector3(side * 0.875, 0, -0.82), Vector3.ZERO, 5)
	# Five chunky wooden curtain loops hugging the sagging rod.
	for i: int in 5:
		var rx: float = (i - 2) * 0.365
		var sag: float = 0.05 * (1.0 - pow(rx / 0.89, 2.0))
		var at := Vector3(rx, -sag, -0.815)
		tube([at + Vector3(0, 1.67, -0.082), at + Vector3(0, 1.84, -0.082),
				at + Vector3(0, 1.905, 0), at + Vector3(0, 1.84, 0.082),
				at + Vector3(0, 1.67, 0.082)], 0.034, BREAD, 4)
	_pleats(n, tint)
	_badge(n)
	# Braided tie-back cord & chunky tassel on the right post inviting a peek behind.
	tube([Vector3(0.86, 0.74, -0.82), Vector3(0.84, 0.66, -0.70), Vector3(0.74, 0.64, -0.68)], 0.025, PEACH, 4)
	ball(Vector3(0.092, 0.135, 0.092), CLAY, Vector3(0.74, 0.56, -0.68), Vector3.ZERO, 4)


# Heavy draped cloth with deep round folds and a soft undulating hem.
# Each pair of columns is one stripe; Pim has swapped the stripe at his own number on each curtain.
func _pleats(n: int, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var colors: Array[Color] = []
	var hem: Array[Vector3] = []
	for t: float in [0.0, 0.04, 0.96, 1.0]:
		var row := PackedVector3Array()
		var thick: float = 0.0 if t == 0.0 or t == 1.0 else 0.026
		var sag_top: float = 0.045 * t
		for j: int in 38:
			var i: int = j if j < 19 else 37 - j
			var x_norm: float = (i - 9) / 9.0
			var ci: int = clampi(i, 1, 17)
			var low: float = 0.115 + 0.026 * sin(ci * 0.95 + n * 1.1) + 0.042 * smoothstep(13.0, 17.0, float(ci))
			var top_y: float = 1.74 - sag_top * (1.0 - x_norm * x_norm)
			var fold_amp: float = 0.086 - 0.034 * t
			var wave: float = sin(i * PI / 2.0) * fold_amp
			var point := Vector3((i - 9) * (0.093 - 0.008 * t), lerpf(low, top_y, t),
					-0.805 + wave + 0.008 * sin(i + n))
			if i in [0, 18] and thick == 0.0:
				point.x *= 0.968
			row.append(point + Vector3.BACK * (thick if j < 19 else -thick))
			if t == 0.0:
				if j < 19:
					hem.append(point)
				var stripe := floori((i if j < 19 else i - 1) / 2.0)
				var pale: bool = (stripe % 2 == 0) != (stripe == n - 1)
				colors.append(WALNUT if j in [18, 37] else P.CREAM if pale else tint)
		rows.append(row)
	skin(rows, colors, true, MATTE, false, false, true)
	tube(hem, 0.022, WALNUT, 4)


# A plump stitched round cloth patch with a rolled piped edge.
# The flat faces of the n covered buttons stay strictly at z = -0.56.
func _badge(n: int) -> void:
	var at := Vector3(0, 1, -0.65)
	lathe([Vector2(0, -0.095), Vector2(0.45, -0.082), Vector2(0.525, -0.036),
			Vector2(0.535, 0.022), Vector2(0.50, 0.068), Vector2(0.455, 0.068),
			Vector2(0.435, 0.044), Vector2(0, 0.046)],
			[BARK, WALNUT, CLAY, BREAD, LINEN, PLUM, P.INK], at, FACE, 12)
	for i: int in 6:
		var a: float = (i + n * 0.13) * TAU / 6.0
		rod(at + Vector3(0.482 * cos(a), 0.482 * sin(a), 0.069),
				at + Vector3(0.482 * cos(a + 0.16), 0.482 * sin(a + 0.16), 0.069), 0.015, BARK, 4)
	for i: int in n:
		var mark := Vector3((i % 3 - 1) * 0.25, 1.25 - floori(i / 3.0) * 0.25, -0.59)
		lathe([Vector2(0, -0.03), Vector2(0.089, -0.026), Vector2(0.089, 0.012),
				Vector2(0.074, 0.03), Vector2(0, 0.03)], [BARK, BREAD, LINEN, P.CREAM], mark, FACE, 6)


# Ballast's listening posts. A pair of half-length ticks on the stem and a padded
# pivot under the bell. The throat sits behind the existing letter in its own plane.
func horn(tint: Color) -> void:
	lathe([Vector2(0, -0.06), Vector2(0.365, -0.06), Vector2(0.43, 0.056),
			Vector2(0.414, 0.13), Vector2(0.36, 0.17), Vector2(0.295, 0.26),
			Vector2(0.19, 0.29), Vector2(0.152, 0.35), Vector2(0.12, 0.42),
			Vector2(0.092, 1.01), Vector2(0.146, 1.09), Vector2(0.115, 1.2), Vector2(0, 1.2)],
			[BARK, P.INK, PLUM, LINEN, tint, BREAD, WALNUT, CLAY, PEACH, BREAD, tint, BARK],
			Vector3.ZERO, Vector3.ZERO, 12)
	for i: int in 2:
		var y: float = 0.57 + 0.135 * i
		rod(Vector3(-0.087, y, 0.072), Vector3(0.087, y, 0.072), 0.029, WALNUT, 6)
	tube([Vector3(0, 1.11, 0), Vector3(0, 1.21, -0.076),
			Vector3(0, 1.366, -0.145)], 0.138, CLAY, 9)
	for side: int in [-1, 1]:
		var pivot := Vector3(side * 0.15, 1.305, -0.13)
		ball(Vector3(0.14, 0.34, 0.34), PLUM, pivot, Vector3.ZERO, 8)
		ball(Vector3(0.075, 0.16, 0.16), BREAD, pivot + Vector3.RIGHT * side * 0.062, Vector3.ZERO, 7)
	var mouth := Vector3(0, 1.66, 0.56)
	var tilt := Vector3(65, 0, 0)
	lathe([Vector2(0, -0.865), Vector2(0.148, -0.79), Vector2(0.164, -0.61),
			Vector2(0.224, -0.395), Vector2(0.325, -0.22), Vector2(0.456, -0.13),
			Vector2(0.488, -0.084), Vector2(0.471, -0.032), Vector2(0.427, -0.012),
			Vector2(0.387, -0.036), Vector2(0.338, -0.088), Vector2(0.235, -0.15),
			Vector2(0, -0.18)], [WALNUT, CLAY, PEACH, BREAD, CLAY, tint, BREAD, LINEN,
			PEACH, PLUM, BARK, P.INK], mouth, tilt, 18)
	frame *= pose(mouth, tilt)
	for i: int in 6:
		var ray := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6))
		tube([ray * 0.15 - Vector3.UP * 0.67, ray * 0.233 - Vector3.UP * 0.4,
				ray * 0.335 - Vector3.UP * 0.226, ray * 0.45 - Vector3.UP * 0.116],
				0.02, LINEN, 5)


# A tea kettle lamp, with a measuring tape paid out over the front of its foot.
func lantern() -> void:
	frame = frame.rotated_local(Vector3.UP, PI / 4)
	lathe([Vector2(0, -0.06), Vector2(0.395, -0.06), Vector2(0.467, 0.04),
			Vector2(0.49, 0.108), Vector2(0.448, 0.162), Vector2(0.454, 0.25),
			Vector2(0.391, 0.305), Vector2(0, 0.31)],
			[BARK, WALNUT, CLAY, PEACH, PINE, SAGE, WALNUT], Vector3.ZERO, Vector3.ZERO, 16)
	lathe([Vector2(0, 0.23), Vector2(0.32, 0.256), Vector2(0.422, 0.36),
			Vector2(0.464, 0.55), Vector2(0.43, 0.752), Vector2(0.32, 0.935), Vector2(0, 0.96)],
			[CLAY, PEACH, P.LAMP, BREAD, P.CREAM, BREAD], Vector3.ZERO, Vector3.ZERO, 16)
	for i: int in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6)
		tube([way * 0.376 + Vector3.UP * 0.27, way * 0.458 + Vector3.UP * 0.417,
				way * 0.482 + Vector3.UP * 0.56, way * 0.45 + Vector3.UP * 0.753,
				way * 0.33 + Vector3.UP * 0.94], 0.035, CLAY, 6)
	lathe([Vector2(0, 0.89), Vector2(0.39, 0.89), Vector2(0.446, 0.935),
			Vector2(0.413, 0.99), Vector2(0.338, 1.012), Vector2(0.258, 1.105),
			Vector2(0.09, 1.137), Vector2(0, 1.136)],
			[BARK, WALNUT, BREAD, PINE, SAGE, SAGE.lightened(0.2), PINE], Vector3.ZERO, Vector3.ZERO, 16)
	ball(Vector3(0.223, 0.168, 0.223), CLAY, Vector3.UP * 1.174, Vector3.ZERO, 10)
	tube(curve([Vector3(-0.38, 0.5, 0), Vector3(-0.586, 0.62, 0),
			Vector3(-0.683, 0.839, 0), Vector3(-0.766, 0.906, 0)], 3), 0.147, SAGE, 9, 0.59)
	tube(curve([Vector3(0.386, 0.74, 0), Vector3(0.67, 0.83, 0),
			Vector3(0.7, 0.564, 0), Vector3(0.386, 0.405, 0)], 3), 0.063, WALNUT, 7)
	tube(curve([Vector3(-0.39, 0.93, 0), Vector3(-0.357, 1.354, 0),
			Vector3(0, 1.5, 0), Vector3(0.363, 1.354, 0), Vector3(0.39, 0.93, 0)], 3), 0.042, BARK, 7)
	tube([Vector3(-0.196, 1.46, 0), Vector3(0, 1.505, 0), Vector3(0.196, 1.46, 0)], 0.071, CLAY, 9)
	var reel := Vector3(-0.214, 0.211, 0.39)
	lathe([Vector2(0, -0.09), Vector2(0.148, -0.07), Vector2(0.175, 0),
			Vector2(0.155, 0.12), Vector2(0.112, 0.14), Vector2(0, 0.14)],
			[BARK, PLUM, LILAC, LINEN, WALNUT], reel, FACE, 12)
	box(Vector3(0.55, 0.108, 0.06), LINEN, Vector3(0.082, 0.181, 0.423), Vector3(0, 15, 0), 0.022)
	for i: int in 6:
		var at := Vector3(0.082, 0.181, 0.423) + Vector3(i * 0.061 - 0.087, 0, 0.032).rotated(Vector3.UP, PI / 12)
		rod(at + Vector3.UP * 0.049, at - Vector3.UP * (0.028 if i % 2 else 0.003), 0.011, BARK, 5)


# A folding easel. Local y = 0 on the tilted frame is the live 1.824 by 1.248 m slate.
func stand() -> void:
	for side: int in [-1, 1]:
		var x: float = side * 0.55
		for z: float in [-0.32, 0.26]:
			lathe([Vector2(0, -0.052), Vector2(0.109, -0.052), Vector2(0.128, 0.075),
					Vector2(0.113, 0.121), Vector2(0.073, 0.17), Vector2(0, 0.17)],
					[BARK, WALNUT, CLAY, BREAD, WALNUT], Vector3(x, 0, z), Vector3.ZERO, 7)
		rod(Vector3(x, 0.124, -0.32), Vector3(x, 0.824, -0.284), 0.086, CLAY)
		rod(Vector3(x, 0.127, 0.26), Vector3(x, 0.547, 0.058), 0.078, WALNUT)
		rod(Vector3(x, 0.22, 0.2), Vector3(x, 0.471, -0.306), 0.045, SAGE, 6)
	rod(Vector3(-0.55, 0.32, -0.31), Vector3(0.55, 0.32, -0.31), 0.053, WALNUT)
	frame *= pose(Vector3.UP * 0.72, Vector3(36, 0, 0))
	box(Vector3(1.966, 0.17, 1.392), WALNUT, Vector3.DOWN * 0.094, Vector3.ZERO, 0.129)
	for side: int in [-1, 1]:
		var x: float = side * 0.954
		tube([Vector3(x, -0.055, -0.583), Vector3(x, -0.012, -0.468),
				Vector3(x, -0.012, 0.484), Vector3(x, -0.057, 0.58)], 0.025, PEACH)
		# A pair of little compass rings clasp the top edge.
		ring(0.063, 0.016, BREAD, Vector3(side * 0.57, -0.03, -0.708), Vector3(0, 0, 90), 8)
	box(Vector3(1.74, 0.083, 0.109), CLAY, Vector3(0, 0.012, 0.7), Vector3.ZERO, 0.05)
	rod(Vector3(-0.56, 0.066, 0.677), Vector3(-0.235, 0.066, 0.693), 0.027, LINEN)
	rod(Vector3(0.154, 0.061, 0.694), Vector3(0.35, 0.061, 0.67), 0.024, LILAC)


# Pim has even sampled the ones underneath. Two trays of sixteen and eight on top.
func bowl() -> void:
	lathe([Vector2(0, -0.053), Vector2(0.298, -0.053), Vector2(0.347, 0.063),
			Vector2(0.324, 0.123), Vector2(0.452, 0.184), Vector2(0.526, 0.301),
			Vector2(0.532, 0.4), Vector2(0.551, 0.46), Vector2(0.54, 0.514),
			Vector2(0.49, 0.532), Vector2(0.461, 0.48), Vector2(0.431, 0.298),
			Vector2(0, 0.298)], [BARK, PINE, SAGE, WALNUT, CLAY, PEACH, PINE, SAGE,
			LINEN, BREAD, WALNUT, CLAY], Vector3.ZERO, Vector3.ZERO, 18)
	for side: int in [-1, 1]:
		tube(curve([Vector3(side * 0.46, 0.37, -0.16), Vector3(side * 0.65, 0.476, -0.11),
				Vector3(side * 0.66, 0.48, 0.12), Vector3(side * 0.46, 0.37, 0.16)], 2),
				0.045, PINE, 7)
	for i: int in 14:
		var a: float = i * TAU / 14
		rod(Vector3(sin(a) * 0.517, 0.293, cos(a) * 0.517),
				Vector3(sin(a + 0.16) * 0.524, 0.401, cos(a + 0.16) * 0.524), 0.023, BREAD, 5)
	for level: int in 3:
		var count: int = 8 if level == 2 else 16
		for i: int in count:
			var angle: float = level * 0.33 + i * TAU / (7 if level == 2 else 5 if i <= 5 else 10)
			var reach: float = 0.0 if i == 0 else 0.217 if level == 2 else 0.174 if i <= 5 else 0.348
			var at := Vector3(cos(angle) * reach, 0.352 + level * 0.105, sin(angle) * reach)
			_apricot(at, angle + 0.76 * sin(i + level))


func _apricot(at: Vector3, bite: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, -0.074), Vector2(1, -0.012), Vector2(0.88, 0.052), Vector2(0, 0.067)]:
		var row := PackedVector3Array()
		for j: int in 9:
			var a: float = j * TAU / 9 + bite
			var r: float = (0.046 if j == 0 else 0.111 + 0.007 * sin(j * 3 + bite)) * cut.x
			row.append(at + Vector3(cos(a) * r, cut.y, sin(a) * r))
		rows.append(row)
	skin(rows, [WALNUT, CLAY, PEACH, PEACH, CLAY, PEACH, PEACH, CLAY, BREAD], true, MATTE, false, false, true)


# Nana's spoon hangs from the right-hand peg. Keep the three water sleeves and
# the threads of light clear, including the shortest pipe at the far end.
func chimes() -> void:
	frame = frame.rotated_local(Vector3.UP, PI / 4)
	for side: int in [-1, 1]:
		var foot := Vector3(side * 0.87, 0, 0)
		lathe([Vector2(0, -0.06), Vector2(0.112, -0.06), Vector2(0.127, 0.122),
				Vector2(0.102, 0.211), Vector2(0.072, 0.257), Vector2(0.066, 1.663),
				Vector2(0.11, 1.76), Vector2(0.108, 1.893), Vector2(0, 1.932)],
				[BARK, PINE, SAGE, BREAD, WALNUT, CLAY, PEACH, BARK], foot, Vector3.ZERO, 8)
		rod(foot + Vector3(0, 1.86, 0), foot + Vector3(0, 1.86, 0.175), 0.05, BREAD, 7)
	box(Vector3(1.975, 0.212, 0.251), CLAY, Vector3.UP * 1.89, Vector3.ZERO, 0.092)
	tube([Vector3(-0.94, 1.917, 0), Vector3(-0.668, 1.978, 0), Vector3(-0.28, 2.021, 0),
			Vector3(0.25, 2.03, 0), Vector3(0.729, 1.978, 0), Vector3(0.94, 1.913, 0)], 0.078, SAGE, 8)
	for i: int in 8:
		var foot: Vector3 = tube_base(i)
		var h: float = 1.8 - foot.y
		lathe([Vector2.ZERO, Vector2(0.054, 0.009), Vector2(0.077, 0.05),
				Vector2(0.077, h * 0.37), Vector2(0.071, h - 0.17), Vector2(0.087, h - 0.124),
				Vector2(0.084, h - 0.077), Vector2(0.054, h - 0.053), Vector2(0.049, h), Vector2(0, h)],
				[DEEP, ICE, ICE, PALE, ICE, LINEN, BREAD, WALNUT, BARK], foot, Vector3.ZERO, 8)
		if i in [1, 3, 5]:
			ring(0.075, 0.016, CLAY, foot + Vector3.UP * 0.2, Vector3.ZERO, 8)
	ring(0.065, 0.016, LINEN, Vector3(0.87, 1.839, 0.146), FACE, 9)
	tube([Vector3(0.87, 1.78, 0.15), Vector3(0.849, 1.53, 0.154),
			Vector3(0.859, 1.397, 0.163)], 0.023, BREAD, 6)
	ball(Vector3(0.165, 0.251, 0.074), BREAD, Vector3(0.859, 1.324, 0.163), Vector3.ZERO, 8)
	ball(Vector3(0.123, 0.188, 0.045), WALNUT, Vector3(0.859, 1.319, 0.19), Vector3.ZERO, 8)


# The two ways out have the same footprint and fall. The slope gets hand grips
# and worn steps for Nana. Pim gets one smooth scooped run all the way down.
func ramp() -> void:
	_bed(false)
	for i: int in 6:
		var x: float = (i - 2.5) * 0.28
		var y: float = 0.476 - x * 0.38
		box(Vector3(0.284, 0.115, 1.28), CLAY if i % 2 else WALNUT,
				Vector3(x, y, 0), Vector3(0, 0, -20.8), 0.055)
		rod(Vector3(x + 0.088, y + 0.025, -0.362), Vector3(x + 0.088, y + 0.025, 0.39),
				0.018, PEACH, 5)
	for z: float in [-0.664, 0.664]:
		tube([Vector3(-0.73, 0.66, z), Vector3(-0.73, 0.94, z), Vector3(-0.672, 1.006, z),
				Vector3(-0.556, 0.996, z), Vector3(0.641, 0.543, z),
				Vector3(0.736, 0.445, z), Vector3(0.736, 0.14, z)], 0.073, BREAD, 7)
		rod(Vector3(-0.55, 0.993, z), Vector3(-0.126, 0.833, z), 0.089, SAGE, 8)


func slide() -> void:
	_bed(true)
	for z: float in [-0.637, 0.637]:
		tube([Vector3(-0.84, 0.806, z), Vector3(-0.78, 0.918, z), Vector3(-0.64, 0.917, z),
				Vector3(0.57, 0.336, z), Vector3(0.793, 0.252, z), Vector3(0.882, 0.145, z)],
				0.102, CLAY, 8)
		for i: int in 3:
			ball(Vector3(0.123, 0.123, 0.082), LINEN, Vector3(-0.65 + i * 0.147,
					0.693 - i * 0.064, z * 1.098), Vector3.ZERO, 6)


func _bed(scooped: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	for x: float in [-0.91, -0.869, -0.755, -0.52, 0.0, 0.58, 0.775, 0.868, 0.91]:
		var edge: float = smoothstep(0.775, 0.91, absf(x))
		var width: float = 0.704 - edge * 0.087
		var seat: float = 0.455 - 0.38 * x - 0.045 * edge
		var lip: float = seat + (lerpf(0.158 - 0.075 * x, 0.024, edge) if scooped else 0.024)
		var row := PackedVector3Array()
		for side: int in [-1, 1]:
			var z: float = width * side
			var half := PackedVector3Array([Vector3(x, -0.062, z * 0.83), Vector3(x, 0.009, z),
					Vector3(x, lip - 0.039, z), Vector3(x, lip, z * 0.923),
					Vector3(x, lip - 0.004, z * 0.826), Vector3(x, seat + 0.01, z * 0.657),
					Vector3(x, seat, z * 0.438)])
			if side == 1:
				half.reverse()
			row.append_array(half)
		rows.append(row)
	for side: int in [-1, 1]:
		var cap := PackedVector3Array()
		for i: int in 14:
			cap.append(Vector3(side * 0.932, 0.183 - side * 0.163, 0))
		if side < 0:
			rows.push_front(cap)
		else:
			rows.append(cap)
	var seat_tint: Color = BREAD if scooped else WALNUT
	skin(rows, [BARK, PLUM, CLAY, PEACH, WALNUT, seat_tint, seat_tint, seat_tint,
			WALNUT, PEACH, CLAY, PLUM, BARK, BARK], true, MATTE, false, false, true)


# The shared ground rolls down behind the crest and into the pit. Sample its cached
# mesh once when packing Scenery. Extend only the roots, leaving the tips in place.
func _seat(at: Vector3) -> float:
	var hit: Dictionary = _rock.intersect_ray(Vector3(at.x, 8, at.z), Vector3.DOWN)
	return hit.position.y - 0.045 if not hit.is_empty() else at.y


func crystal(base: Vector3, axis: Vector3, width: float) -> void:
	var foot := base
	foot.y = minf(base.y, _seat(base))
	super.crystal(foot, base + axis - foot, width)


# A cutaway roof over the back wall between hiding places, with a little return
# above the steps. The camera looks along both axes, so leave the corners open.
func vaults(area: WalkArea) -> void:
	var sample := Node3D.new()
	CrawlGround.lay(sample, area, null)
	_rock = (sample.get_node("CrawlGround") as MeshInstance3D).mesh.generate_triangle_mesh()
	sample.free()
	frame = pose(Vector3(-13, 0, -9.213))
	_arch(1.6, 2.28, PLUM)
	_fish(0.0, 2.28, SAGE, 0)
	frame = pose(Vector3(-4, 0, -9.213))
	_arch(2.55, 2.62, PINE)
	_fish(1.74, 2.62, PEACH, 1)
	frame = pose(Vector3(5.12, 0, -9.213))
	_arch(1.86, 2.39, PLUM)
	_fish(0.31, 2.39, LILAC, 2)
	frame = pose(Vector3(-15.213, 0, -8), Vector3(0, 90, 0))
	_arch(0.724, 2.18, PINE)
	frame *= pose(Vector3(0, 0, -0.148))
	_bell()


# Bowed boards, light on their worn upper lips and dark on the undersides.
func _arch(reach: float, high: float, lining: Color) -> void:
	for side: int in [-1, 1]:
		var at := Vector3(side * (reach - 0.094), 0, 0)
		var bottom: float = minf(_seat(frame * at), high - 0.46)
		lathe([Vector2(0, bottom), Vector2(0.145, bottom), Vector2(0.162, bottom + 0.14),
				Vector2(0.114, bottom + 0.225), Vector2(0.103, high - 0.224),
				Vector2(0.142, high - 0.162), Vector2(0.161, high), Vector2(0, high + 0.036)],
				[BARK, WALNUT, CLAY, WALNUT, BREAD, CLAY, BARK], at, Vector3.ZERO, 7)
		# The wall leans out under the foot. A corbel carries the post back into it.
		var foot: Vector3 = at + Vector3.UP * bottom
		ball(Vector3(0.4, 0.2, 0.36), CLAY, foot + Vector3(0, -0.02, 0), Vector3.ZERO, 9)
		tube(RoundKit.curve([foot + Vector3(0, -0.02, 0.01), foot + Vector3(0, -0.26, 0), foot + Vector3(0, -0.5, -0.13),
				foot + Vector3(0, -0.66, -0.36)], 3), 0.14, WALNUT, 8, 0.6)
	var rows: Array[PackedVector3Array] = []
	var piping: Array[Vector3] = []
	for i: int in 9:
		var t: float = (i - 4) / 4.0
		var y: float = high + minf(0.675, reach * 0.54) * (1.0 - t * t)
		var x: float = reach * t
		var at := Vector3(x, y, 0)
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.838, 0), Vector2(-0.71, 0.214), Vector2(-0.096, 0.172),
				Vector2(0.102, 0.093), Vector2(0.137, -0.014), Vector2(0.077, -0.112),
				Vector2(-0.087, -0.135), Vector2(-0.771, -0.111)]:
			row.append(at + Vector3(0, p.y, p.x))
		rows.append(row)
		piping.append(at + Vector3(0, -0.065, 0.104))
		if i in [1, 4, 7]:
			tube([at + Vector3(0, 0.175, -0.737), at + Vector3(0, 0.197, -0.141),
					at + Vector3(0, 0.089, 0.095), at + Vector3(0, -0.056, 0.1)], 0.059, CLAY, 6)
	for side: int in [-1, 1]:
		var cap := PackedVector3Array()
		for i: int in 8:
			cap.append(Vector3(side * (reach + 0.04), high, -0.334))
		if side < 0:
			rows.push_front(cap)
		else:
			rows.append(cap)
	skin(rows, [BARK, lining, CLAY, PEACH, WALNUT, BARK, lining, BARK], true, MATTE, false, false, true)
	tube(piping, 0.045, BREAD, 6)


# Three soft keepsakes for the three secrets of the Listening pool. A quiet
# minnow, a darter looking up at the light and a loach humming into the cave.
func _fish(x: float, high: float, fabric: Color, kind: int) -> void:
	var at := Vector3(x, high - 0.43, 0.01)
	rod(at + Vector3.UP * 0.154, Vector3(x, high + (0.35 if kind == 1 else 0.654), 0.01),
			0.026, BREAD, 5)
	frame *= pose(at, Vector3(0, 0, 13 if kind == 1 else -6))
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(-0.406, 0), Vector2(-0.343, 0.086), Vector2(-0.145, 0.2),
			Vector2(0.058, 0.264), Vector2(0.242, 0.232), Vector2(0.348, 0.141), Vector2(0.377, 0)]:
		var row := PackedVector3Array()
		for i: int in 10:
			var a: float = i * TAU / 10
			row.append(Vector3(cut.x, cos(a) * cut.y, 0.553 * sin(a) * cut.y))
		rows.append(row)
	skin(rows, [fabric, fabric, fabric, BREAD, LINEN, LINEN, BREAD, fabric, fabric, fabric],
			true, MATTE, false, false, true)
	for side: int in [-1, 1]:
		ball(Vector3(0.293, 0.151, 0.136), fabric, Vector3(-0.433, side * 0.077, 0),
				Vector3(0, 0, -side * 32), 6)
	ball(Vector3(0.245, 0.114, 0.112), LINEN, Vector3(-0.081, -0.036, 0.115), Vector3(0, 0, 29), 7)
	var eye := Vector3(0.204, 0.05, 0.123)
	ball(Vector3(0.126, 0.157, 0.068), P.INK, eye, Vector3.ZERO, 7)
	ball(Vector3.ONE * 0.048, LINEN, eye + Vector3(0.018, 0.036, 0.028), Vector3.ZERO, 5)
	ball(Vector3(0.099, 0.048, 0.04), CLAY, Vector3(0.155, -0.06, 0.125), Vector3.ZERO, 6)
	if kind == 2:
		ball(Vector3(0.069, 0.087, 0.053), BARK, Vector3(0.347, -0.014, 0.057), Vector3.ZERO, 6)


func _bell() -> void:
	rod(Vector3.UP * 2.075, Vector3.UP * 2.56, 0.029, BREAD, 6)
	ball(Vector3(0.18, 0.2, 0.18), CLAY, Vector3.UP * 2.365, Vector3.ZERO, 7)
	lathe([Vector2(0, 1.752), Vector2(0.284, 1.741), Vector2(0.315, 1.794),
			Vector2(0.302, 1.86), Vector2(0.245, 1.932), Vector2(0.214, 2.144),
			Vector2(0.133, 2.236), Vector2(0, 2.256)], [BARK, WALNUT, BREAD, CLAY, PEACH, BREAD, LINEN],
			Vector3.ZERO, Vector3.ZERO, 12)
	ball(Vector3.ONE * 0.24, PLUM, Vector3.UP * 1.72, Vector3.ZERO, 7)
