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
