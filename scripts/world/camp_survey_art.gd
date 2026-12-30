class_name CampSurveyArt
extends RefCounted
## Soft goods and fittings for the field.

const PLUM := Color("#54374a")
const INK := Color("#382937")
const CLAY := Color("#c56848")
const PEACH := Color("#e79769")
const HIDE := Color("#864633")
const OAT := Color("#ffe5b8")
const TWINE := Color("#d9aa7c")
const SAGE := Color("#90a675")
const PINE := Color("#536c54")
const BRASS := Color("#d19a59")


## The binding pulls the quilt in at the foot. The top seam runs diagonally under the fold.
static func bedroll(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3.DOWN * 0.07)
	var rows: Array[PackedVector3Array] = []
	# Distance along the bag, half width, crown.
	for cut: Vector3 in [Vector3(-0.79, 0, 0.06), Vector3(-0.78, 0.19, 0.08), Vector3(-0.71, 0.24, 0.11),
			Vector3(-0.49, 0.24, 0.11), Vector3(-0.425, 0.24, 0.19), Vector3(-0.35, 0.24, 0.214),
			Vector3(-0.27, 0.23, 0.18), Vector3(-0.14, 0.24, 0.22), Vector3(-0.025, 0.23, 0.182),
			Vector3(0.1, 0.24, 0.22), Vector3(0.22, 0.23, 0.182), Vector3(0.35, 0.24, 0.22),
			Vector3(0.46, 0.218, 0.178), Vector3(0.55, 0.218, 0.178), Vector3(0.65, 0.237, 0.22),
			Vector3(0.75, 0.214, 0.188), Vector3(0.79, 0, 0.1)] as Array[Vector3]:
		var row := PackedVector3Array()
		for i: int in 12:
			var a := TAU * i / 12.0
			var x := cos(a) * cut.y
			var y := maxf(0.0, 0.44 + sin(a) * 0.56) * cut.z if cut.y > 0 else cut.z
			var tuck := maxf(0.0, x) * clampf(-cut.x * 2.0, 0, 0.68) if rows.size() >= 4 else 0.0
			row.append(Vector3(x, y, cut.x + tuck))
		rows.append(row)
	k.skin(rows, [PINE, PINE, PINE, PINE, TWINE, OAT, SAGE, SAGE, SAGE, SAGE, SAGE, SAGE, HIDE, SAGE, SAGE, PINE])
	k.ball(Vector3(0.445, 0.171, 0.342), OAT, Vector3(-0.009, 0.147, -0.598), Vector3(0, 5, -5), 12)
	k.box(Vector3(0.105, 0.027, 0.067), BRASS, Vector3(0, 0.18, 0.505), Vector3.ZERO, 0.016)
	k.rod(Vector3(-0.026, 0.193, 0.505), Vector3(0.026, 0.193, 0.505), 0.009, HIDE, 5)


## A curved grate between two lips, a short flue behind the kettle.
static func heater(k: RoundKit) -> void:
	for i: int in 3:
		var a := TAU * i / 3.0
		k.lathe([Vector2.ZERO, Vector2(0.049, 0), Vector2(0.052, 0.03), Vector2(0.034, 0.114),
				Vector2(0, 0.114)], [INK, PLUM, HIDE, INK], Vector3(cos(a), 0, sin(a)) * 0.143, Vector3.ZERO, 8)
	k.lathe([Vector2(0, 0.075), Vector2(0.137, 0.075), Vector2(0.2, 0.115), Vector2(0.214, 0.167),
			Vector2(0.184, 0.187), Vector2(0.184, 0.325), Vector2(0.21, 0.346), Vector2(0.206, 0.39),
			Vector2(0.166, 0.449), Vector2(0.217, 0.47), Vector2(0.212, 0.503), Vector2(0, 0.503)],
			[INK, PLUM, CLAY, HIDE, INK, BRASS, CLAY, PEACH, PLUM, PLUM, INK], Vector3.ZERO, Vector3.ZERO, 18)
	for i: int in 12:
		var a := TAU * i / 12.0
		var at := Vector3(cos(a), 0, sin(a)) * 0.196
		k.rod(at + Vector3.UP * 0.161, at + Vector3.UP * 0.349, 0.016, CLAY, 5)
	k.lathe([Vector2(0.04, 0.465), Vector2(0.03, 0.58), Vector2(0.031, 0.768),
			Vector2(0.046, 0.776), Vector2(0.046, 0.804), Vector2(0.025, 0.804), Vector2(0, 0.78)],
			[HIDE, PLUM, HIDE, BRASS, TWINE, INK], Vector3(0, 0, -0.17), Vector3.ZERO, 10)


## A worn enamel shield on a turned stake. The lip stays behind the number.
static func post(k: RoundKit) -> void:
	k.lathe([Vector2.ZERO, Vector2(0.085, 0), Vector2(0.088, 0.11), Vector2(0.073, 0.17),
			Vector2(0.062, 1.48), Vector2(0.083, 1.52), Vector2(0.082, 1.59), Vector2(0.056, 1.63),
			Vector2(0.049, 1.79), Vector2(0, 1.79)],
			[INK, PLUM, BRASS, HIDE, PLUM, CLAY, BRASS, HIDE, HIDE], Vector3.ZERO, Vector3.ZERO, 10)
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, 0.039), Vector2(0.92, 0.039), Vector2(1, 0.02),
			Vector2(1, -0.017), Vector2(0.94, -0.046), Vector2(0.83, -0.046),
			Vector2(0.78, -0.034), Vector2(0, -0.034)] as Array[Vector2]:
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.39, 0.21), Vector2(-0.31, 0.304), Vector2(-0.11, 0.35),
				Vector2(0.15, 0.33), Vector2(0.21, 0.302), Vector2(0.237, 0.319), Vector2(0.33, 0.291),
				Vector2(0.4, 0.18), Vector2(0.372, -0.17), Vector2(0.25, -0.298), Vector2(0, -0.35),
				Vector2(-0.25, -0.29), Vector2(-0.38, -0.16)] as Array[Vector2]:
			row.append(Vector3(p.x * cut.x, 2.0 + p.y * cut.x, cut.y))
		rows.append(row)
	k.skin(rows, [HIDE, CLAY, CLAY, PEACH, OAT, BRASS, PLUM])
	k.tube([Vector3(-0.38, 2.21, 0), Vector3(-0.30, 2.3, 0), Vector3(-0.11, 2.34, 0),
				Vector3(0.14, 2.321, 0), Vector3(0.205, 2.296, 0), Vector3(0.26, 2.306, 0),
				Vector3(0.33, 2.28, 0), Vector3(0.397, 2.18, 0)], 0.036, HIDE, 5, 0.75)
	for x: float in [-0.346, 0.346]:
		k.ball(Vector3(0.06, 0.06, 0.026), BRASS, Vector3(x, 2.03, -0.042), Vector3.ZERO, 6)


## Paint follows dug ground. Each crossing stroke clears the one under it.
static func paint(strokes: Array[PackedVector2Array], wide: float, broken: bool) -> ArrayMesh:
	var k := RoundKit.new()
	for j: int in strokes.size():
		var path := strokes[j]
		var loop := path[0].is_equal_approx(path[-1])
		var rows: Array[PackedVector3Array] = []
		for i: int in path.size():
			var prev := path[-2] if loop and i == 0 else path[maxi(0, i - 1)]
			var next := path[1] if loop and i == path.size() - 1 else path[mini(path.size() - 1, i + 1)]
			var side := (next - prev).normalized().orthogonal()
			var end := i == 0 or i == path.size() - 1
			var taper := (0.52 if i == 0 else 0.72) if end and not loop else 1.0
			var row := PackedVector3Array()
			for edge: float in [-1.0, 1.0]:
				var wobble := sin((0 if loop and end else i) * 2.43 + edge + j)
				var p := path[i] + side * (edge * wide * 0.45 * taper + 0.026 * wobble)
				row.append(SurveyPins._ground(p) + Vector3.UP * (SurveyLine.LIFT_M + j * 0.007))
			rows.append(row)
			if (broken and j == 0 and i % 6 == 3 and i < path.size() - 2) or i == path.size() - 1:
				if rows.size() > 1:
					k.skin_from(rows, [Color.WHITE, Color.WHITE.darkened(0.07), Color.WHITE], rows[rows.size() / 2][1] + Vector3.DOWN)
				rows.clear()
	return k.mesh()


## A dark scoop or fresh spoil. Break the crest into uneven clumps.
## An empty hole's lip stays under the painted cross that runs over it.
static func soil(k: RoundKit, fresh: bool) -> void:
	var radius := 0.9 if fresh else 1.2
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0.98, -0.016), Vector2(0.86, 0.182 if fresh else 0.112),
			Vector2(0.72, 0.154 if fresh else 0.09), Vector2(0.58, 0.127 if fresh else 0.056),
			Vector2(0, 0.21 if fresh else 0.045)] as Array[Vector2]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a := TAU * i / 16.0
			var r := radius * cut.x * (1.0 + 0.044 * sin(3 * a + 0.4))
			var y := cut.y + ((0.041 if fresh else 0.024) * sin(5 * a + 0.7) if cut.x > 0.6 and cut.y > 0.0 else 0.0)
			row.append(Vector3(r * cos(a), y, r * sin(a)))
		rows.append(row)
	k.skin(rows, [HIDE, CLAY, HIDE if fresh else PLUM, HIDE if fresh else INK])
	var count := 7
	for i: int in count:
		# Turned so the clods thrown farthest stay inside the old outline.
		var a := TAU * i / count + (0.4 if fresh else -0.646)
		var at := Vector3(cos(a), 0, sin(a)) * radius * (0.95 + 0.14 * (i % 3))
		var r := 0.08 + 0.025 * (i % 3)
		k.lathe([Vector2.ZERO, Vector2(r, r * 0.44), Vector2(r * 0.79, r * 1.35), Vector2(0, r * 1.7)],
				[HIDE, HIDE, CLAY], at, Vector3(0, 31 * i, 0), 5)


## Press each course of the rim around the same four curved corners.
static func _press(k: RoundKit, half: Vector2, cuts: Array[Vector2], colors: Array[Color]) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in cuts:
		var row := PackedVector3Array()
		for i: int in 16:
			var a := TAU * (i + 0.5) / 16.0
			var p := Vector2(cos(a), sin(a))
			p = p.sign() * Vector2(sqrt(absf(p.x)), sqrt(absf(p.y))) * half * cut.x
			row.append(Vector3(p.x, cut.y, p.y))
		rows.append(row)
	k.skin(rows, colors)


static func survey_tin(k: RoundKit) -> void:
	_press(k, Vector2(0.35, 0.25), [Vector2(0, 0.07), Vector2(0.84, 0.07), Vector2(0.96, 0.12),
			Vector2(0.97, 0.38), Vector2(1, 0.41), Vector2(1, 0.464), Vector2(0.95, 0.48),
			Vector2(0.9, 0.474), Vector2(0.87, 0.467), Vector2(0, 0.467)],
			[INK, PLUM, PINE, SAGE, SAGE, OAT, TWINE, PLUM, INK])
	k.box(Vector3(0.4, 0.026, 0.3), OAT, Vector3(0, 0.476, 0), Vector3(0, -12, 0), 0.031)
	k.frame = RoundKit.pose(Vector3(0.704, 0.117, 0.209), Vector3(0, 24, 6))
	lid(k)


static func lid(k: RoundKit) -> void:
	_press(k, Vector2(0.30, 0.21), [Vector2.ZERO, Vector2(0.96, 0), Vector2(1, 0.016),
			Vector2(1, 0.082), Vector2(0.95, 0.1), Vector2(0.84, 0.1), Vector2(0.8, 0.088), Vector2(0, 0.088)],
			[PLUM, PINE, SAGE, OAT, TWINE, PINE, SAGE])
	k.lathe([Vector2(0.108, 0.084), Vector2(0.11, 0.107), Vector2(0.093, 0.117), Vector2(0, 0.117)],
			[HIDE, PEACH, CLAY], Vector3.ZERO, Vector3.ZERO, 12)
	k.leaf(0.13, 0.076, OAT, Vector3(-0.065, 0.114, 0.012), Vector3(0, 18, 0))


## Cut the paper right through. The same rays meet the eyelet, the edge and the back.
static func tag(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3.BACK * 0.015)  # The words stand just off the paper.
	var eye := Vector2(-0.437, 0.196)
	var edge: Array[Vector2] = [Vector2(-0.525, 0.191), Vector2(-0.504, 0.231), Vector2(-0.46, 0.27),
			Vector2(-0.421, 0.28), Vector2(-0.366, 0.278), Vector2(-0.31, 0.276), Vector2(0.438, 0.274),
			Vector2(0.498, 0.258), Vector2(0.525, 0.214), Vector2(0.525, -0.145), Vector2(0.39, -0.28),
			Vector2(-0.19, -0.28), Vector2(-0.426, -0.276), Vector2(-0.495, -0.244),
			Vector2(-0.525, -0.193), Vector2(-0.525, 0.086), Vector2(-0.525, 0.15)]
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0.035, -0.024), Vector2(0, -0.024), Vector2(0, -0.003),
			Vector2(0.056, -0.003), Vector2(0.05, 0.001), Vector2(0.035, 0.001), Vector2(0.035, -0.024)] as Array[Vector2]:
		var row := PackedVector3Array()
		for p: Vector2 in edge:
			var at := p if cut.x == 0 else eye + eye.direction_to(p) * cut.x
			row.append(Vector3(at.x, at.y, cut.y))
		rows.append(row)
	k.skin(rows, [TWINE, TWINE, Color("#fff1d3"), CLAY, BRASS, HIDE], true, RoundKit.MATTE, false, false, false, true)
	# A dog-ear curling away from the letters.
	var fold: Array[PackedVector3Array] = []
	for p: Vector3 in [Vector3(0.39, -0.145, 0.135), Vector3(0.438, -0.181, 0.085),
			Vector3(0.498, -0.237, 0.012), Vector3(0.505, -0.246, 0)] as Array[Vector3]:
		var z := (0.135 - p.z) * -0.2
		fold.append(PackedVector3Array([Vector3(p.x, p.y - p.z, z - 0.003), Vector3(p.x + p.z, p.y, z - 0.003),
				Vector3(p.x + p.z, p.y, z - 0.024), Vector3(p.x, p.y - p.z, z - 0.024)]))
	k.skin(fold, [TWINE, OAT, TWINE, TWINE], true, RoundKit.MATTE, false, false, true, true)
	# Loop the cord through the eye and over a brass tack.
	k.tube([Vector3(-0.417, 0.205, -0.034), Vector3(-0.417, 0.205, -0.008),
			Vector3(-0.403, 0.213, -0.001), Vector3(-0.369, 0.221, -0.001), Vector3(-0.304, 0.262, -0.001),
			Vector3(-0.3, 0.29, -0.004), Vector3(-0.324, 0.297, -0.01), Vector3(-0.37, 0.26, -0.034),
			Vector3(-0.417, 0.205, -0.034)], 0.007, HIDE, 7)
	k.can(0.016, 0.018, 0.036, PLUM, Vector3(-0.319, 0.258, -0.038), Vector3(90, 0, 0), 8, 0.0)
	k.ball(Vector3(0.062, 0.056, 0.023), BRASS, Vector3(-0.319, 0.258, -0.005), Vector3.ZERO, 8)


## The stake behind a tag whose middle hangs `up` metres over the ground, its foot sunk in.
static func card_post(k: RoundKit, up: float) -> void:
	k.tube([Vector3(0.02, -up - 0.15, -0.075), Vector3(-0.015, -up * 0.5, -0.07), Vector3(0.0, 0.34, -0.07)], 0.035, HIDE, 8)
	k.ball(Vector3(0.1, 0.07, 0.1), CLAY, Vector3(0, 0.35, -0.07), Vector3.ZERO, 8)
	k.ball(Vector3(0.26, 0.12, 0.22), TWINE, Vector3(0.02, -up, -0.075), Vector3.ZERO, 8)


static func pocket_tin(k: RoundKit) -> void:
	_press(k, Vector2(0.17, 0.12), [Vector2(0, -0.08), Vector2(0.87, -0.08), Vector2(1, -0.053),
			Vector2(0.98, 0.043), Vector2(1, 0.076), Vector2(0, 0.076)], [PLUM, HIDE, CLAY, PEACH, HIDE])
	k.frame = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.58), Vector3.UP * 0.056)
	lid(k)


static func pennant(k: RoundKit) -> void:
	k.lathe([Vector2(0, -0.028), Vector2(0.044, -0.028), Vector2(0.042, 0.058), Vector2(0.019, 0.087),
			Vector2(0.016, 1.058), Vector2(0.035, 1.079), Vector2(0.031, 1.106), Vector2(0, 1.126)],
			[INK, PLUM, BRASS, HIDE, CLAY, PEACH, OAT], Vector3.ZERO, Vector3.ZERO, 9)
	var rows: Array[PackedVector3Array] = []
	# A broad pleat just past the hoist and a nick out of the trailing edge.
	for i: int in 9:
		var row := PackedVector3Array()
		var t := i / 8.0
		for j: int in 5:
			var v := j / 4.0
			var x := 0.036 * sin(8.0 * t + 0.9 * v) * minf(1.0, 4.0 * t)
			var y := 0.822 + 0.237 * v + 0.027 * sin(6.0 * t) - 0.019 * t
			var z := 0.01 + 0.45 * t - (0.044 if i == 8 and j == 2 else 0.0)
			row.append(Vector3(x, y, z))
		rows.append(row)
	k.cloth(rows, func(i: int, j: int) -> Color:
		return OAT if i == 1 else (HIDE if i == 0 else (PEACH if j == 3 else CLAY)))
	for y: float in [0.842, 1.039]:
		k.ring(0.019, 0.008, TWINE, Vector3.UP * y, Vector3.ZERO, 7)
