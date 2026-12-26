class_name SurveyNailsArt
extends RefCounted

const WOOD := Color("#964934")
const BRASS := Color("#ffc03c")
const INK := Color("#38304f")
const TEAL := Color("#28aaa6")
const RED := Color("#dc2241")
const CREAM := Color("#fff4b3")
const TILT := Vector3(-22, 15, 0)


static func post(kit: RoundKit) -> void:
	kit.lathe([Vector2.ZERO, Vector2(0.34, 0), Vector2(0.33, 0.26), Vector2(0.21, 0.4), Vector2(0.17, 1.69),
		Vector2(0.29, 1.8), Vector2(0.21, 2.2), Vector2(0.25, 2.5), Vector2(0, 2.72)],
		[INK, TEAL, BRASS, WOOD, BRASS, WOOD, TEAL, BRASS], Vector3.ZERO, Vector3.ZERO, 10)
	kit.tube([Vector3(0, 1.6, 0), Vector3(0, 1.43, 0.34), Vector3(0, 1.46, 0.54), Vector3(0, 1.65, 0.59)], 0.08, INK)
	kit.ball(Vector3(2.25, 0.84, 0.33), TEAL, Vector3(0, 2.26, 0.18), Vector3(-32, 45, 0), 10)


static func finder(kit: RoundKit) -> void:
	kit.tube([Vector3(0, 0, 0.16), Vector3(0, 0, -0.24), Vector3(0, -0.63, -0.76)], 0.057, INK)
	kit.ring(0.3, 0.05, TEAL, Vector3(0, -0.64, -0.76), Vector3.ZERO, 10)
	kit.rod(Vector3(-0.29, -0.64, -0.76), Vector3(0.29, -0.64, -0.76), 0.04, BRASS, 4)
	kit.ball(Vector3(0.24, 0.21, 0.24), BRASS, Vector3(0, 0, -0.25), Vector3.ZERO, 6)
	kit.ball(Vector3.ONE * 0.15, CREAM, Vector3(0, 0.1, -0.25), Vector3.ZERO, 5, RoundKit.GLOW)


static func lamps(kit: RoundKit, level: int) -> void:
	for i: int in 5:
		var at := Vector3((i - 2) * 0.3, 0, 0)
		kit.ball(Vector3.ONE * (0.27 if i < level else 0.16), CREAM if i < level else INK, at, Vector3.ZERO, 5, RoundKit.GLOW)


static func dust(kit: RoundKit) -> void:
	for i: int in 5:
		var at := Vector3(0.32, 0.16, 0).rotated(Vector3.UP, TAU * i / 5)
		kit.ball(Vector3(0.49, 0.37, 0.46), Color("#e5a271"), at, Vector3.ZERO, 5)


static func nail(kit: RoundKit) -> void:
	kit.lathe([Vector2.ZERO, Vector2(0.1, 0.57), Vector2(0.32, 0.6), Vector2(0.3, 0.72),
		Vector2(0.21, 0.84), Vector2(0, 0.87)], [WOOD, INK, BRASS, BRASS, CREAM], Vector3.ZERO, Vector3.ZERO, 9, RoundKit.GLOW)
	for side: int in [-1, 1]:
		kit.tube([Vector3(0, 0.5, 0), Vector3(side * 0.28, 0.47, 0.1), Vector3(side * 0.47, 0.28, -0.02)], 0.09, RED, 4)


static func board(kit: RoundKit) -> void:
	for x: int in [-1, 1]:
		kit.can(0.19, 0.14, 1.7, WOOD, Vector3(x, 0, 0), Vector3.ZERO, 7, 0)
	kit.frame = RoundKit.pose(Vector3(0, 1.98, 0), TILT).scaled_local(Vector3(1.32, 1, 1))
	kit.lathe([Vector2(0, -0.17), Vector2(1.39, -0.17), Vector2(1.48, 0), Vector2(1.41, 0.23),
		Vector2(1.32, 0.24), Vector2(1.27, 0.14), Vector2(0, 0.14)], [WOOD, INK, WOOD, BRASS, WOOD, CREAM],
		Vector3.ZERO, Vector3(90, 0, 0), 24)
	# A blue river and the rows of the farm, painted under the thread.
	kit.tube([Vector3(-1, 0.71, 0.146), Vector3(-0.6, 0.26, 0.146), Vector3(-0.56, -0.35, 0.146),
		Vector3(-0.16, -1.2, 0.146)], 0.065, Color("#80d4dd"), 5)
	for x: float in [0.0, 0.17, 0.34]:
		kit.rod(Vector3(x, 0.48, 0.15), Vector3(x + 0.23, 0.77, 0.15), 0.055, Color("#badc80"), 4)


static func thread(kit: RoundKit, step: int) -> void:
	var spiral: Array[Vector3] = []
	for i: int in 25:
		var a: float = i * 0.48
		var r: float = 0.09 + 0.028 * i
		spiral.append(Vector3(-0.38 + r * cos(a), 0.16 + r * sin(a), 0.26))
	kit.tube(spiral.slice(0, [0, 8, 16, 25, 25, 25][step]), 0.069, RED, 6, 1, RoundKit.GLOW)
	if step >= 4:
		kit.tube([Vector3(-1.28, -0.45, 0.26), Vector3(-0.89, -0.74, 0.26), Vector3(0.52, -0.77, 0.26),
			Vector3(0.98, -0.55, 0.26), Vector3(1.11, 0, 0.26), Vector3(0.95, 0.36, 0.26),
			Vector3(0.53, 0.36, 0.26), Vector3(0.31, 0.08, 0.26), spiral[-1]], 0.07, RED, 6, 1, RoundKit.GLOW)
	if step == 5:
		for side: int in [-1, 1]:
			var eye := Vector3(0.73 + side * 0.26, 0.79, 0.26)
			kit.rod(Vector3(0.73 + side * 0.12, 0.33, 0.26), eye, 0.06, RED, 5, RoundKit.GLOW)
			kit.ball(Vector3.ONE * 0.24, INK, eye, Vector3.ZERO, 7)
		kit.tube([Vector3(0.53, -0.09, 0.28), Vector3(0.64, -0.22, 0.28), Vector3(0.82, -0.22, 0.28),
			Vector3(0.94, -0.09, 0.28)], 0.06, RED, 5, 1, RoundKit.GLOW)
	for i: int in range(0, mini(step * 8, 25), 4):
		kit.ball(Vector3.ONE * 0.19, BRASS, spiral[i] + Vector3.BACK * 0.06, Vector3.ZERO, 5)
