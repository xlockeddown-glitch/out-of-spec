extends RefCounted
## The top hats of Hullabaloo (TopHatField): the painted tub, the hat on it, what is under it, the confetti, and the
## shelf. Each find is about one metre across here, like those of DriftFindModels.

const Art: GDScript = preload("res://scripts/world/drift_find_models.gd")
const TEAL := HullabalooTown.TEAL
const MAGENTA := HullabalooTown.MAGENTA
const MUSTARD := HullabalooTown.MUSTARD
const CREAM := HullabalooTown.CREAM
const PLUM := HullabalooTown.PLUM
const LEAF := Color("#4fae5b")
## Where the hat's brim lies, above the ground.
const TUB_HIGH: float = 0.5


## What is under a hat with `kind`.
static func find(parent: Node3D, kind: String) -> Node3D:
	var draws: Dictionary[String, Callable] = {"juggling_ball": juggling_ball, "popcorn_box": popcorn_box, "ticket_roll": ticket_roll,
		"clown_nose": clown_nose, "snow_cone": snow_cone, "magic_flowers": magic_flowers, "berry_stick": berry_stick, "pretzel": pretzel,
		"costume_star": costume_star, "merry_go_round": merry_go_round}
	return Art.piece(parent, "Find", draws[kind])


## The hat, standing on its brim around its own middle.
static func hat(parent: Node3D, index: int) -> Node3D:
	return Art.piece(parent, "Hat", [hat_plum, hat_teal, hat_magenta, hat_mustard][index % 4])


## Confetti flies up and flutters down.
static func burst(parent: Node3D, at: Vector3) -> void:
	var calm := GameSettings.reduced_effects()
	for i: int in 18:
		var turn := i * TAU / 9.0 + (0.35 if i > 8 else 0.0)
		var way := Vector3(cos(turn), 0, sin(turn)) * (0.9 + 0.35 * (i % 3))
		var bit: MeshInstance3D = Art.piece(parent, "Confetti", [confetti_star, confetti_teal, confetti_pink][i % 3])
		# Painted after the ink, which would leave only a black line of a scrap this small.
		bit.material_override = HullabalooTown.lamp_paint()
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bit.global_position = at + way * 0.35
		bit.rotation = Vector3(i * 0.9, i * 1.7, i * 0.6)
		var tween := bit.create_tween()
		if calm:
			tween.tween_interval(0.3)
		else:
			var from := bit.global_position
			var spun := bit.rotation
			var high := 2.5 + 0.4 * (i % 4)
			var fly := func(t: float) -> void:
				bit.global_position = (from + way * t + Vector3.UP * (high * t - high * 1.15 * t * t)).max(Vector3(-INF, 0.05, -INF))
				bit.rotation = spun + Vector3(7.0, 4.0, 5.0) * t
				bit.scale = Vector3.ONE * (1.0 - 0.95 * smoothstep(0.75, 1.0, t))
			tween.tween_method(fly, 0.0, 1.0, 1.15)
		tween.tween_callback(bit.queue_free)


static func confetti_star(kit: RoundKit) -> void:
	_star(kit, 0.17, 0.05, MUSTARD, MUSTARD.lightened(0.35))


static func confetti_teal(kit: RoundKit) -> void:
	kit.box(Vector3(0.2, 0.03, 0.14), TEAL.lightened(0.15), Vector3.ZERO, Vector3.ZERO, 0.03, 0.012)


static func confetti_pink(kit: RoundKit) -> void:
	kit.ball(Vector3(0.17, 0.035, 0.17), MAGENTA.lightened(0.15), Vector3.ZERO, Vector3.ZERO, 9)


## A puffed star with its front along +Z.
static func _star(kit: RoundKit, out_m: float, thick: float, tint: Color, light: Color, at: Vector3 = Vector3.ZERO, points: int = 5) -> void:
	for i: int in points:
		var turn := i * TAU / points
		var way := Vector3(sin(turn), cos(turn), 0)
		kit.lathe([Vector2(0, -out_m * 0.2), Vector2(out_m * 0.36, out_m * 0.26), Vector2(0, out_m)] as Array[Vector2],
				[light, tint] as Array[Color], at, Vector3(0, 0, -rad_to_deg(turn)), 4)
		kit.ball(Vector3.ONE * out_m * 0.16, tint, at + way * out_m * 0.93, Vector3.ZERO, 7)
	kit.ball(Vector3(out_m * 0.72, out_m * 0.72, thick * 2.6), light, at, Vector3.ZERO, 12)


# --- The hat and its tub -----------------------------------------------------------

static func hat_plum(kit: RoundKit) -> void:
	_hat(kit, PLUM.darkened(0.12), MUSTARD)


static func hat_teal(kit: RoundKit) -> void:
	_hat(kit, TEAL.darkened(0.12), MAGENTA)


static func hat_magenta(kit: RoundKit) -> void:
	_hat(kit, MAGENTA.darkened(0.06), TEAL.lightened(0.25))


static func hat_mustard(kit: RoundKit) -> void:
	_hat(kit, MUSTARD, PLUM)


static func _hat(kit: RoundKit, cloth: Color, band: Color) -> void:
	var light := cloth.lightened(0.16)
	# From under the brim, round its edge and up the crown, which is a little wider at the top.
	kit.lathe([Vector2(0, 0.02), Vector2(0.38, 0.0), Vector2(0.6, 0.07), Vector2(0.67, 0.13), Vector2(0.65, 0.17), Vector2(0.56, 0.12), Vector2(0.43, 0.08),
			Vector2(0.395, 0.13), Vector2(0.385, 0.34), Vector2(0.4, 0.56), Vector2(0.44, 0.76), Vector2(0.43, 0.81), Vector2(0.37, 0.83), Vector2(0.2, 0.815), Vector2(0, 0.81)] as Array[Vector2],
			[cloth.darkened(0.3), cloth.darkened(0.3), cloth.darkened(0.15), light, light, cloth, cloth, cloth, cloth, cloth, light, light, light, cloth.lightened(0.08)] as Array[Color],
			Vector3.ZERO, Vector3.ZERO, 28)
	kit.lathe([Vector2(0.39, 0.13), Vector2(0.415, 0.14), Vector2(0.41, 0.24), Vector2(0.413, 0.31), Vector2(0.385, 0.32)] as Array[Vector2],
			[band.lightened(0.15), band, band, band.lightened(0.15)] as Array[Color], Vector3.ZERO, Vector3.ZERO, 28)
	# A star on the band, toward the camera.
	var front := Vector3(0, 0.23, 0.43)
	_star(kit, 0.17, 0.05, CREAM, Color("#fffaf0"), front)


## A circus tub: wider at the foot, with two gold rims and a zigzag painted round it.
static func hat_tub(kit: RoundKit) -> void:
	var high := TUB_HIGH
	kit.lathe([Vector2(0, 0), Vector2(0.58, 0), Vector2(0.6, 0.05), Vector2(0.57, 0.1), Vector2(0.49, high - 0.1), Vector2(0.52, high - 0.06), Vector2(0.5, high), Vector2(0.44, high + 0.01), Vector2(0, high + 0.01)] as Array[Vector2],
			[MUSTARD.darkened(0.2), MUSTARD.darkened(0.06), MUSTARD, CREAM, MUSTARD.darkened(0.06), MUSTARD, MUSTARD.lightened(0.25), TEAL.lightened(0.1)] as Array[Color],
			Vector3.ZERO, Vector3.ZERO, 28)
	const TEETH: int = 9
	for i: int in TEETH * 2:
		var low := i % 2 == 0
		var from := _tub_at(i * TAU / (TEETH * 2), 0.12 if low else high - 0.12)
		var to := _tub_at((i + 1) * TAU / (TEETH * 2), high - 0.12 if low else 0.12)
		kit.rod(from, to, 0.028, MAGENTA, 6)
		kit.ball(Vector3.ONE * 0.075, MAGENTA, from, Vector3.ZERO, 8)


static func _tub_at(turn: float, up: float) -> Vector3:
	return Vector3(sin(turn), 0, cos(turn)) * lerpf(0.575, 0.485, (up - 0.1) / (TUB_HIGH - 0.2)) + Vector3.UP * up


# --- What is under it --------------------------------------------------------------

static func juggling_ball(kit: RoundKit) -> void:
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	for i: int in 19:
		var turn := i * PI / 18.0
		line.append(Vector2(sin(turn), -cos(turn)) * 0.45)
		if i > 0:
			tints.append([MAGENTA, CREAM, TEAL, CREAM, MUSTARD, CREAM][(i - 1) / 3])
	kit.lathe(line, tints, Vector3.ZERO, Vector3(22, 0, -32), 26)
	# The seam between the colours, and a star at each end.
	for i: int in 5:
		var turn := (i + 1) * PI / 6.0
		var across := Basis.from_euler(Vector3(deg_to_rad(22), 0, deg_to_rad(-32)))
		kit.ring(sin(turn) * 0.45, 0.012, CREAM.darkened(0.25), across * Vector3(0, -cos(turn) * 0.45, 0), Vector3(22, 0, -32), 26)
	kit.ball(Vector3(0.13, 0.08, 0.05), Color("#fffaf0"), Vector3(-0.19, 0.3, 0.27), Vector3(-35, -30, 20), 9)


static func popcorn_box(kit: RoundKit) -> void:
	var red := Color("#e5433c")
	kit.lathe([Vector2(0, -0.46), Vector2(0.24, -0.46), Vector2(0.27, -0.43), Vector2(0.37, 0.1), Vector2(0.35, 0.12), Vector2(0, 0.1)] as Array[Vector2],
			[CREAM.darkened(0.2), CREAM.darkened(0.1), CREAM, CREAM, MUSTARD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 24)
	for i: int in 9:
		var way := Vector3(sin(i * TAU / 9.0), 0, cos(i * TAU / 9.0))
		kit.tube([way * 0.25 + Vector3.DOWN * 0.43, way * 0.35 + Vector3.UP * 0.1] as Array[Vector3], 0.052, red, 8, 1.35)
	var n: int = 0
	for ring: Vector3 in [Vector3(0.28, 0.14, 9), Vector3(0.18, 0.25, 7), Vector3(0.07, 0.34, 4)]:
		for i: int in int(ring.z):
			var turn := i * TAU / ring.z + ring.y * 9.0
			_popcorn(kit, Vector3(sin(turn) * ring.x, ring.y + 0.03 * (i % 2), cos(turn) * ring.x), n)
			n += 1
	_popcorn(kit, Vector3(0.43, -0.38, 0.14), 2)


static func _popcorn(kit: RoundKit, at: Vector3, n: int) -> void:
	var white := Color("#fff6dc")
	var turn := n * 1.9
	for i: int in 3:
		var way := Vector3(sin(turn + i * 2.1), 0.5 * cos(i * 2.5), cos(turn + i * 2.1)) * 0.05
		kit.ball(Vector3.ONE * (0.13 + 0.02 * ((n + i) % 2)), white if i else Color("#ffe08a"), at + way, Vector3.ZERO, 8)


static func ticket_roll(kit: RoundKit) -> void:
	var paper := Color("#ff8fb0")
	# The roll lies on its edge, with its flat side to the camera.
	kit.lathe([Vector2(0.11, -0.15), Vector2(0.38, -0.15), Vector2(0.4, -0.13), Vector2(0.4, 0.13), Vector2(0.38, 0.15), Vector2(0.11, 0.15), Vector2(0.11, -0.15)] as Array[Vector2],
			[paper.darkened(0.1), paper, paper.lightened(0.1), paper, paper.lightened(0.25), Color("#7b3b57")] as Array[Color], Vector3(-0.06, 0.06, 0), Vector3(90, 0, 0), 28)
	for i: int in 3:
		kit.ring(0.17 + i * 0.075, 0.008, paper.darkened(0.18), Vector3(-0.06, 0.06, 0.152), Vector3(90, 0, 0), 26)
	# The loose end runs out along the ground, a ticket at a time.
	for i: int in 3:
		var at := Vector3(0.1 + i * 0.235, -0.345 + [0.0, 0.01, 0.06][i], 0.0)
		kit.box(Vector3(0.222, 0.035, 0.29), paper.lightened(0.15), at, Vector3(0, 0, [0, 6, 20][i]), 0.03, 0.014)
		kit.box(Vector3(0.14, 0.04, 0.19), CREAM, at + Vector3.UP * 0.003, Vector3(0, 0, [0, 6, 20][i]), 0.02, 0.014)
	_star(kit, 0.1, 0.02, MUSTARD, MUSTARD.lightened(0.3), Vector3(-0.06, 0.31, 0.155))


static func clown_nose(kit: RoundKit) -> void:
	var red := Color("#f0372f")
	kit.ball(Vector3(0.84, 0.78, 0.82), red, Vector3(0, -0.03, 0), Vector3.ZERO, 24)
	kit.ball(Vector3(0.2, 0.13, 0.06), red.lightened(0.55), Vector3(-0.18, 0.2, 0.32), Vector3(-32, -28, 18), 10)
	kit.ball(Vector3(0.07, 0.06, 0.04), red.lightened(0.55), Vector3(-0.3, 0.06, 0.28), Vector3(-5, -45, 0), 8)
	# It is a tomato after all.
	for i: int in 6:
		var turn := i * TAU / 6.0 + 0.3
		var way := Vector3(sin(turn), 0, cos(turn))
		kit.tube([Vector3(0, 0.35, 0), way * 0.13 + Vector3.UP * 0.385, way * 0.27 + Vector3.UP * 0.3] as Array[Vector3], 0.05, LEAF, 7, 0.2)
	kit.tube([Vector3(0, 0.34, 0), Vector3(0.01, 0.44, 0), Vector3(0.06, 0.5, 0)] as Array[Vector3], 0.035, LEAF.darkened(0.2), 7)


static func snow_cone(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, -0.5), Vector2(0.03, -0.49), Vector2(0.115, -0.3), Vector2(0.2, -0.11), Vector2(0.285, 0.08), Vector2(0.27, 0.1), Vector2(0, 0.08)] as Array[Vector2],
			[TEAL, TEAL, CREAM, TEAL, CREAM, CREAM] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	kit.ring(0.28, 0.022, CREAM.lightened(0.3), Vector3(0, 0.085, 0), Vector3.ZERO, 22)
	# Three flavours side by side, with crushed ice all over.
	var flavors: Array[Color] = [Color("#f4506a"), Color("#ffd84f"), Color("#4f9df2")]
	for i: int in 3:
		kit.ball(Vector3(0.34, 0.5, 0.52), flavors[i], Vector3((i - 1) * 0.155, 0.2 + (0.05 if i == 1 else 0.0), 0), Vector3(0, 0, (1 - i) * 14), 14)
	for i: int in 26:
		var up := 0.12 + 0.8 * fmod(i * 0.618, 1.0)
		var turn := i * 2.4
		var wide := sqrt(maxf(1.0 - up * up, 0.0))
		var at := Vector3(sin(turn) * wide * 0.32, 0.16 + up * 0.32, cos(turn) * wide * 0.27)
		kit.ball(Vector3.ONE * (0.085 + 0.02 * (i % 3)), flavors[clampi(int((at.x + 0.235) / 0.157), 0, 2)].lightened(0.2 + 0.2 * (i % 2)), at, Vector3.ZERO, 6)


static func magic_flowers(kit: RoundKit) -> void:
	# They all come out of one short black wand with white ends.
	var hand := Vector3(0, -0.24, 0)
	kit.rod(Vector3(0, -0.48, 0), Vector3(0, -0.12, 0), 0.05, Color("#3a2c4e"), 10)
	kit.rod(Vector3(0, -0.5, 0), Vector3(0, -0.42, 0), 0.056, Color("#fffaf0"), 10)
	var blooms: Array[Array] = [[Vector3(0, 0.3, 0.08), MAGENTA.lightened(0.15)], [Vector3(-0.29, 0.14, 0.1), MUSTARD], [Vector3(0.29, 0.15, 0.1), Color("#5aa9f2")],
		[Vector3(-0.15, 0.02, 0.24), Color("#ffffff")], [Vector3(0.14, 0.0, 0.25), Color("#ff8a5c")]]
	for bloom: Array in blooms:
		var at: Vector3 = bloom[0]
		kit.tube([hand, hand.lerp(at, 0.5) + Vector3.DOWN * 0.03, at] as Array[Vector3], 0.022, LEAF, 6)
		for i: int in 6:
			var turn := i * TAU / 6.0
			kit.ball(Vector3(0.15, 0.13, 0.08), bloom[1], at + Vector3(cos(turn), sin(turn), 0) * 0.09 + Vector3.BACK * 0.03, Vector3(0, 0, rad_to_deg(turn)), 9)
		kit.ball(Vector3(0.11, 0.11, 0.1), MUSTARD.darkened(0.15) if bloom[1] != MUSTARD else PLUM, at + Vector3.BACK * 0.06, Vector3.ZERO, 9)
	# The mint leaves, and a bow to hold it all.
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.28, 0.13, 0.05), LEAF, Vector3(s * 0.22, -0.13, 0.08), Vector3(0, 0, s * 28), 10)
		kit.ball(Vector3(0.24, 0.12, 0.05), LEAF.lightened(0.18), Vector3(s * 0.15, 0.28, -0.03), Vector3(0, 0, s * 50), 10)
		kit.ball(Vector3(0.17, 0.12, 0.08), TEAL.lightened(0.12), Vector3(s * 0.1, -0.24, 0.08), Vector3(0, 0, s * 18), 10)
	kit.ball(Vector3.ONE * 0.09, TEAL, Vector3(0, -0.24, 0.1), Vector3.ZERO, 9)


static func berry_stick(kit: RoundKit) -> void:
	kit.rod(Vector3(-0.3, -0.42, 0), Vector3(0.28, 0.4, 0), 0.026, Color("#d9ab72"), 8)
	var line := Vector3(0.58, 0.82, 0).normalized()
	var tints: Array[Color] = [Color("#c93a78"), Color("#6a4fc4"), Color("#e8405a")]
	for i: int in 3:
		var at := line * (-0.13 + i * 0.245)
		kit.ball(Vector3.ONE * 0.24, tints[i].darkened(0.1), at, Vector3.ZERO, 12)
		for j: int in 20:
			var up := 1.0 - 2.0 * (j + 0.5) / 20.0
			var turn := j * 2.4 + i
			var way := Vector3(sin(turn) * sqrt(1.0 - up * up), up, cos(turn) * sqrt(1.0 - up * up))
			kit.ball(Vector3.ONE * 0.105, tints[i].lightened(0.06 + 0.1 * (j % 2)), at + way * 0.11, Vector3.ZERO, 8)
		# Hard sugar shines.
		kit.ball(Vector3(0.07, 0.05, 0.03), Color("#fff2f6"), at + Vector3(-0.07, 0.08, 0.145), Vector3(-25, -25, 30), 7)
	kit.ball(Vector3(0.12, 0.08, 0.12), Color("#ff9db6"), line * -0.26, Vector3(0, 0, -35), 10)


static func pretzel(kit: RoundKit) -> void:
	var bread := Color("#b9682f")
	var knots: Array[Vector3] = [Vector3(-0.23, -0.31, 0.1), Vector3(-0.13, -0.13, 0.09), Vector3(0.03, 0.03, 0.07), Vector3(0.15, 0.2, 0.0), Vector3(0.27, 0.34, 0), Vector3(0.41, 0.3, 0),
		Vector3(0.46, 0.1, 0), Vector3(0.38, -0.15, 0), Vector3(0.2, -0.31, 0), Vector3(0, -0.36, 0), Vector3(-0.2, -0.31, 0), Vector3(-0.38, -0.15, 0), Vector3(-0.46, 0.1, 0),
		Vector3(-0.41, 0.3, 0), Vector3(-0.27, 0.34, 0), Vector3(-0.15, 0.2, 0), Vector3(-0.03, 0.03, 0.0), Vector3(0.13, -0.13, 0.05), Vector3(0.23, -0.31, 0.1)]
	var path: Array[Vector3] = []
	for i: int in knots.size() - 1:
		for step: int in 3:
			path.append(knots[i].cubic_interpolate(knots[i + 1], knots[maxi(i - 1, 0)], knots[mini(i + 2, knots.size() - 1)], step / 3.0))
	path.append(knots[-1])
	kit.tube(path, 0.085, bread, 10)
	for end: Vector3 in [knots[0], knots[-1]]:
		kit.ball(Vector3.ONE * 0.19, bread.lightened(0.1), end, Vector3.ZERO, 10)
	# A shine along the top of the loops, and the salt.
	for i: int in path.size():
		if i % 3 == 1:
			var off := Vector3(0.03 * sin(i * 2.0), 0.03 * cos(i * 3.0), 0.078)
			kit.box(Vector3.ONE * 0.05, Color("#fffaf2"), path[i] + off, Vector3(i * 30, i * 50, i * 20), 0.012, 0.01)
		elif i % 3 == 2:
			kit.ball(Vector3(0.1, 0.07, 0.03), bread.lightened(0.28), path[i] + Vector3(-0.015, 0.03, 0.072), Vector3(-15, 0, i * 20), 7)


static func costume_star(kit: RoundKit) -> void:
	_star(kit, 0.48, 0.1, MUSTARD, MUSTARD.lightened(0.3))
	# The crystal in the middle, and a small one on every point.
	kit.lathe([Vector2(0, -0.02), Vector2(0.17, 0), Vector2(0.18, 0.05), Vector2(0.11, 0.12), Vector2(0, 0.125)] as Array[Vector2],
			[MUSTARD.darkened(0.2), Color("#3fb9e6"), Color("#7fd8f6"), Color("#d3f5ff")] as Array[Color], Vector3(0, 0, 0.09), Vector3(90, 22, 0), 8)
	for i: int in 5:
		var turn := i * TAU / 5.0
		var way := Vector3(sin(turn), cos(turn), 0)
		kit.ball(Vector3(0.085, 0.085, 0.06), [MAGENTA.lightened(0.15), TEAL.lightened(0.2)][i % 2], way * 0.29 + Vector3.BACK * 0.08, Vector3.ZERO, 8)
	# The thread it hung by.
	kit.tube([Vector3(0.02, 0.44, 0), Vector3(0.1, 0.52, 0.03), Vector3(0.2, 0.47, 0.05), Vector3(0.24, 0.53, 0.03)] as Array[Vector3], 0.012, MAGENTA, 5)


static func merry_go_round(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, -0.48), Vector2(0.42, -0.48), Vector2(0.45, -0.44), Vector2(0.43, -0.37), Vector2(0.4, -0.35), Vector2(0, -0.35)] as Array[Vector2],
			[PLUM, MUSTARD, TEAL, MUSTARD, CREAM] as Array[Color], Vector3.ZERO, Vector3.ZERO, 26)
	kit.rod(Vector3(0, -0.36, 0), Vector3(0, 0.2, 0), 0.07, MAGENTA.lightened(0.1), 12)
	kit.lathe([Vector2(0.4, 0.14), Vector2(0.46, 0.13), Vector2(0.46, 0.19), Vector2(0.24, 0.31), Vector2(0.06, 0.42), Vector2(0, 0.43)] as Array[Vector2],
			[CREAM.darkened(0.2), MUSTARD, CREAM, CREAM, MUSTARD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 26)
	for i: int in 10:
		var way := Vector3(sin(i * TAU / 10.0), 0, cos(i * TAU / 10.0))
		kit.tube([way * 0.05 + Vector3.UP * 0.41, way * 0.24 + Vector3.UP * 0.305, way * 0.45 + Vector3.UP * 0.19] as Array[Vector3], 0.03, MAGENTA, 7, 1.8)
		kit.ball(Vector3(0.11, 0.1, 0.05), TEAL if i % 2 else MUSTARD, way.rotated(Vector3.UP, PI / 10.0) * 0.455 + Vector3.UP * 0.13, Vector3(0, i * 36.0 + 18.0, 0), 8)
	kit.ball(Vector3.ONE * 0.1, MUSTARD, Vector3(0, 0.46, 0), Vector3.ZERO, 10)
	# Three little goats go round on their poles.
	for i: int in 3:
		var turn := i * TAU / 3.0 + 0.35
		var at := Vector3(sin(turn), 0, cos(turn)) * 0.29 + Vector3.UP * (-0.14 + 0.05 * (i % 2))
		_little_goat(kit, at, turn + PI * 0.5)


static func _little_goat(kit: RoundKit, at: Vector3, turn: float) -> void:
	var coat := Color("#fff8ea")
	var ahead := Vector3(sin(turn), 0, cos(turn))
	var side := Vector3(ahead.z, 0, -ahead.x)
	kit.rod(Vector3(at.x, -0.35, at.z), Vector3(at.x, 0.16, at.z), 0.014, MUSTARD, 7)
	kit.ball(Vector3(0.13, 0.13, 0.21), coat, at, Vector3(0, rad_to_deg(turn), 0), 12)
	kit.ball(Vector3(0.11, 0.06, 0.1), TEAL, at + Vector3.UP * 0.05, Vector3(0, rad_to_deg(turn), 0), 9)
	var head := at + ahead * 0.12 + Vector3.UP * 0.09
	kit.ball(Vector3(0.1, 0.1, 0.13), coat, head, Vector3(15, rad_to_deg(turn), 0), 10)
	for s: int in [-1, 1]:
		kit.tube([head + side * s * 0.02 + Vector3.UP * 0.04, head + side * s * 0.035 + Vector3.UP * 0.085 - ahead * 0.02] as Array[Vector3], 0.012, MUSTARD.darkened(0.25), 5, 0.4)
		kit.ball(Vector3.ONE * 0.022, Art.INK, head + side * s * 0.042 + ahead * 0.03 + Vector3.UP * 0.015, Vector3.ZERO, 6)
		for end: int in [-1, 1]:
			var hip := at + side * s * 0.035 + ahead * end * 0.065 + Vector3.DOWN * 0.04
			kit.rod(hip, hip + Vector3.DOWN * 0.085 + ahead * end * 0.02, 0.016, coat.darkened(0.08), 6)


## The belt's rack in the town's colours, with a striped awning and a hat on its roof.
static func hat_shelf(kit: RoundKit) -> void:
	Art.stand(kit, MAGENTA.darkened(0.06), TEAL)
	for i: int in 11:
		var x := (i - 5) * 0.3
		kit.ball(Vector3(0.3, 0.34, 0.1), MAGENTA if i % 2 else CREAM.lightened(0.3), Vector3(x, 1.94, 0.4), Vector3.ZERO, 14)
		kit.box(Vector3(0.3, 0.07, 0.8), MAGENTA if i % 2 else CREAM.lightened(0.3), Vector3(x, 2.02, 0.04), Vector3.ZERO, 0.03, 0.03)
	# A hat like the ones around town, lying on its side so that one looks into it.
	kit.lathe([Vector2(0, 0.12), Vector2(0.2, 0.12), Vector2(0.21, 0.02), Vector2(0.36, 0.0), Vector2(0.38, 0.04), Vector2(0.25, 0.06), Vector2(0.24, 0.16), Vector2(0.25, 0.42), Vector2(0.23, 0.46), Vector2(0, 0.46)] as Array[Vector2],
			[Color("#3b2244"), Color("#3b2244"), PLUM.darkened(0.25), PLUM.lightened(0.2), PLUM, MUSTARD, PLUM, PLUM.lightened(0.15), PLUM.lightened(0.1)] as Array[Color],
			Vector3(0.05, 2.3, 0.16), Vector3(-62, 0, 14), 24)
	_star(kit, 0.16, 0.05, MUSTARD, MUSTARD.lightened(0.35), Vector3(-0.62, 2.16, 0.24))
	kit.ball(Vector3.ONE * 0.24, TEAL.lightened(0.15), Vector3(0.66, 2.17, 0.2), Vector3.ZERO, 14)
