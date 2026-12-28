extends RefCounted
## The things B Shift saved for Juniper. All fixed work goes into Store's matte surface.
## Distances in meters. A front faces +Z, with the camera on its right.

const P := preload("res://scripts/world/b_shift_props.gd")
const FRONT := Vector3(90, 0, 0)
const PLUM := Color("#79455e")
const BERRY := Color("#ae6585")
const ROSE := Color("#efa58b")
const LEATHER := Color("#985638")
const WELT := Color("#593637")
const SAGE := Color("#a2bb77")
const OAT := Color("#ffe3af")
const COPPER := Color("#d88758")
const BRONZE := Color("#97573d")


## A punched timecard still in each little enamel pocket. Keep the hook's sight line
## above the pocket clear, especially past the right edge of an open door.
static func locker_front(k: RoundKit, index: int, tint: Color) -> void:
	for y: float in [0.49, 0.59, 0.69]:
		k.rod(Vector3(0.108, y, 0.024), Vector3(0.372, y, 0.024), 0.027, P.DARK, 6)
		k.tube([Vector3(0.095, y + 0.013, 0.018), Vector3(0.136, y + 0.032, 0.047),
				Vector3(0.34, y + 0.032, 0.047), Vector3(0.38, y + 0.014, 0.018)],
				0.022, tint.lightened(0.26), 6)
	var lean: float = (index - 1) * 6.0
	k.box(Vector3(0.21, 0.022, 0.163), P.CREAM, Vector3(0.24, 0.3, 0.035),
			Vector3(90, 0, lean), 0.032, 0.007)
	k.rod(Vector3(0.174 + index * 0.063, 0.345, 0.04), Vector3(0.174 + index * 0.063, 0.345, 0.051),
			0.017, WELT, 7)
	k.tube([Vector3(0.107, 0.267, 0.014), Vector3(0.14, 0.253, 0.055),
			Vector3(0.34, 0.253, 0.055), Vector3(0.372, 0.267, 0.014)], 0.037, tint.darkened(0.34), 7)
	k.rod(Vector3(0.134, 0.282, 0.069), Vector3(0.346, 0.282, 0.069), 0.012, OAT, 5)


## A growth chart with a sprig climbing the stile and the cut end of an old branch.
static func chart_frame(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var x: float = side * 0.535
		k.tube([Vector3(x, -0.04, 0), Vector3(x, 0.19, 0.01), Vector3(x - 0.016, 0.73, 0.012),
				Vector3(x + 0.018, 1.55, 0), Vector3(x, 2.11, -0.01)], 0.084, P.WOOD, 9)
		for y: float in [0.105, 1.975]:
			k.can(0.098, 0.096, 0.107, P.GREEN_DARK, Vector3(x, y - 0.056, 0), Vector3.ZERO, 8, 0.015)
			k.ball(Vector3.ONE * 0.068, OAT, Vector3(x, y, 0.091), Vector3.ZERO, 6)
		for i: int in 3:
			var y: float = 0.32 + 0.54 * i + 0.1 * side
			k.ball(Vector3(0.035, 0.19 - i * 0.038, 0.026), LEATHER, Vector3(x, y, 0.081),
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
