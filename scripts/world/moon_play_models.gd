extends RefCounted
## The pieces of the long jump on Deimos (DeimosJump) and of the seesaw on the farm's own moon (MoonSeesaw). All in
## meters, standing on y 0. Along the lane, and along the plank, is +X.

const Models: GDScript = preload("res://scripts/world/meeting_models.gd")
const INK := Models.INK
const PINK := Models.PINK
const GOLD := Models.GOLD
const RED := Models.RED
const WHITE := Color("#fffaf2")
const CREAM := Color("#fff0d2")
const TEAL := Color("#2fb9ae")
const TEAL_DARK := Color("#1f857f")
const MINT := Color("#a5e3cf")
const MINT_DARK := Color("#74c3ac")
const ORANGE := Color("#f5924a")
const ORANGE_DARK := Color("#d06f31")
const MUSTARD := Color("#f6bd45")
const SAND := Color("#f2d9a6")
const SAND_DARK := Color("#dfbe84")
const STEEL := Color("#c8d3df")
const LILAC := Color("#b9a4e6")
const CANVAS := Color("#e9c79a")
const CANVAS_DARK := Color("#c79d6b")


static func piece(parent: Node3D, node_name: String, draw: Callable, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return RoundKit.node(parent, node_name, "moon_play_" + draw.get_method(), draw, at, turn)


# --- The long jump ----------------------------------------------------------------

## The springboard. Its white end is at x 0, which is where a jump is measured from.
static func board(kit: RoundKit) -> void:
	kit.box(Vector3(2.35, 0.05, 2.9), TEAL_DARK, Vector3(-0.92, 0.03, 0), Vector3.ZERO, 0.42, 0.02)
	kit.box(Vector3(2.15, 0.06, 2.7), TEAL, Vector3(-0.92, 0.06, 0), Vector3.ZERO, 0.38, 0.025)


## The part that gives when one steps on it.
static func cushion(kit: RoundKit) -> void:
	kit.box(Vector3(1.78, 0.09, 2.2), ORANGE, Vector3(-0.91, 0.1, 0), Vector3.ZERO, 0.24, 0.04)
	for i: int in 3:
		for s: int in [-1, 1]:
			kit.rod(Vector3(-1.42 + i * 0.4, 0.14, s * 0.46), Vector3(-1.14 + i * 0.4, 0.14, 0), 0.045, CREAM, 7)
		kit.ball(Vector3(0.09, 0.09, 0.09), CREAM, Vector3(-1.14 + i * 0.4, 0.14, 0), Vector3.ZERO, 8)
	kit.box(Vector3(0.17, 0.1, 2.22), WHITE, Vector3(-0.085, 0.105, 0), Vector3.ZERO, 0.08, 0.04)


## One of the four coils it stands on, with a knob on top.
static func coil(kit: RoundKit) -> void:
	kit.can(0.17, 0.15, 0.1, TEAL_DARK, Vector3.ZERO, Vector3.ZERO, 14)
	var path: Array[Vector3] = []
	for i: int in 41:
		var way := TAU * i / 10.0
		path.append(Vector3(cos(way) * 0.11, 0.1 + i * 0.0085, sin(way) * 0.11))
	kit.tube(path, 0.028, STEEL, 7)
	kit.ball(Vector3(0.27, 0.24, 0.27), MUSTARD, Vector3(0, 0.5, 0), Vector3.ZERO, 14)


## Soft sand to come down in, freshly raked, with a padded edge.
static func pit(kit: RoundKit) -> void:
	var from := MoonPlay.number("jump", "pit_from_m")
	var to := MoonPlay.number("jump", "pit_to_m")
	var half := MoonPlay.number("jump", "half_width_m") + 0.12
	var middle := (from + to) * 0.5
	kit.box(Vector3(to - from, 0.1, half * 2.0), SAND, Vector3(middle, 0.05, 0), Vector3.ZERO, 0.95, 0.03)
	for i: int in 8:
		var path: Array[Vector3] = []
		var z := lerpf(-half + 0.3, half - 0.3, i / 7.0)
		var short := 0.55 if i in [0, 7] else 0.3
		for k: int in 25:
			path.append(Vector3(lerpf(from + short, to - short, k / 24.0), 0.096, z + sin(k * 1.3 + i * 0.4) * 0.05))
		kit.tube(path, 0.035, SAND_DARK, 5, 0.9)
	# The padding, in short rounded sausages of two colors.
	var rim := _round_rim(Vector2(middle, 0), Vector2((to - from) * 0.5 + 0.08, half + 0.08), 1.0, 44)
	for i: int in 22:
		var a := rim[i * 2]
		var b := rim[(i * 2 + 2) % rim.size()]
		var bend := rim[i * 2 + 1]
		var tint: Color = WHITE if i % 2 == 0 else TEAL
		kit.tube(RoundKit.curve([a, bend, b] as Array[Vector3], 4), 0.145, tint, 10)
		kit.ball(Vector3.ONE * 0.3, tint, a.lerp(bend, 0.12), Vector3.ZERO, 10)
		kit.ball(Vector3.ONE * 0.3, tint, b.lerp(bend, 0.12), Vector3.ZERO, 10)


## `count` points at even steps round an oblong with round corners.
static func _round_rim(middle: Vector2, half: Vector2, corner: float, count: int) -> Array[Vector3]:
	var fine: Array[Vector2] = []
	for q: int in 4:
		var hub := Vector2((half.x - corner) * (1 if q in [0, 3] else -1), (half.y - corner) * (1 if q < 2 else -1))
		for i: int in 9:
			var way := PI * 0.5 * (q + i / 8.0)
			fine.append(hub + Vector2(cos(way), sin(way)) * corner)
	fine.append(fine[0])
	var whole := 0.0
	for i: int in fine.size() - 1:
		whole += fine[i].distance_to(fine[i + 1])
	var out: Array[Vector3] = []
	var at := 0
	var gone := 0.0
	for n: int in count:
		var want := whole * n / count
		while gone + fine[at].distance_to(fine[at + 1]) < want:
			gone += fine[at].distance_to(fine[at + 1])
			at += 1
		var here := fine[at].move_toward(fine[at + 1], want - gone) + middle
		out.append(Vector3(here.x, 0.12, here.y))
	return out


## Where to aim. One meter in radius, so that it can be made as wide as the setting says.
static func ring(kit: RoundKit) -> void:
	kit.ring(0.94, 0.06, MUSTARD, Vector3.ZERO, Vector3.ZERO, 36, RoundKit.GLOW, 0.7)
	for i: int in 8:
		var way := TAU * (i + 0.5) / 8.0
		kit.ball(Vector3(0.17, 0.12, 0.17), WHITE, Vector3(cos(way) * 0.94, 0.02, sin(way) * 0.94), Vector3.ZERO, 9, RoundKit.GLOW)


## A short post with a round head, for the distances.
static func peg(kit: RoundKit) -> void:
	kit.can(0.11, 0.085, 0.42, WHITE, Vector3.ZERO, Vector3.ZERO, 12, 0.03)
	kit.can(0.1, 0.095, 0.12, RED, Vector3(0, 0.18, 0), Vector3.ZERO, 12, 0.02)
	kit.ball(Vector3(0.24, 0.22, 0.24), RED, Vector3(0, 0.47, 0), Vector3.ZERO, 12)


static func flag(kit: RoundKit) -> void:
	_flag(kit, LILAC, 1.15)


static func flag_best(kit: RoundKit) -> void:
	_flag(kit, GOLD, 1.75)
	kit.ring(0.16, 0.035, WHITE, Vector3(0, 0.1, 0), Vector3.ZERO, 16)


static func _flag(kit: RoundKit, tint: Color, tall: float) -> void:
	kit.ball(Vector3(0.34, 0.16, 0.34), SAND_DARK, Vector3(0, 0.04, 0), Vector3.ZERO, 12)
	kit.rod(Vector3.ZERO, Vector3(0, tall, 0), 0.03, WHITE, 8)
	kit.ball(Vector3.ONE * 0.11, tint, Vector3(0, tall + 0.02, 0), Vector3.ZERO, 10)
	# A soft pennant, flat as cloth, with a wave in it.
	kit.frame = Transform3D(Basis.from_scale(Vector3(1, 1, 0.2)), Vector3.ZERO)
	kit.lathe([Vector2(0, 0), Vector2(0.15, 0.01), Vector2(0.17, 0.05), Vector2(0.1, 0.32), Vector2(0.035, 0.5), Vector2(0, 0.52)] as Array[Vector2], [tint] as Array[Color],
			Vector3(0.01, tall - 0.2, 0), Vector3(0, 0, -94), 14)
	kit.ball(Vector3(0.12, 0.12, 0.45), WHITE, Vector3(0.14, tall - 0.2, 0), Vector3.ZERO, 10)
	kit.frame = Transform3D.IDENTITY


## The board with the how-to: somebody jumping, drawn with dots, and a little flag.
static func post(kit: RoundKit) -> void:
	kit.can(0.34, 0.28, 0.1, TEAL_DARK, Vector3.ZERO, Vector3.ZERO, 18)
	for s: int in [-1, 1]:
		kit.rod(Vector3(s * 0.42, 0.04, 0), Vector3(s * 0.42, 1.0, 0), 0.05, STEEL, 9)
		kit.can(0.1, 0.09, 0.07, TEAL_DARK, Vector3(s * 0.42, 0, 0), Vector3.ZERO, 12)
	kit.box(Vector3(1.3, 0.16, 0.95), TEAL, Vector3(0, 1.25, 0), Vector3(72, 0, 0), 0.24, 0.06)
	kit.box(Vector3(1.14, 0.05, 0.79), CREAM, Vector3(0, 1.275, 0.08), Vector3(72, 0, 0), 0.18, 0.02)
	kit.frame = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-18), 0, 0)), Vector3(0, 1.275, 0.115))
	kit.ball(Vector3(0.3, 0.07, 0.04), ORANGE, Vector3(-0.37, -0.22, 0), Vector3.ZERO, 9)
	for i: int in 7:
		var share := i / 6.0
		kit.ball(Vector3(0.055, 0.055, 0.035), INK, Vector3(lerpf(-0.36, 0.3, share), -0.13 + 0.34 * 4.0 * share * (1.0 - share), 0), Vector3.ZERO, 8)
	kit.ball(Vector3(0.36, 0.07, 0.04), SAND_DARK, Vector3(0.28, -0.22, 0), Vector3.ZERO, 9)
	kit.rod(Vector3(0.43, -0.2, 0), Vector3(0.43, 0.1, 0), 0.014, INK, 6)
	kit.ball(Vector3(0.14, 0.1, 0.03), RED, Vector3(0.36, 0.07, 0), Vector3.ZERO, 8)
	kit.frame = Transform3D.IDENTITY


## A robot snail whose shell is a tape measure. It looks along +X.
static func snail(kit: RoundKit) -> void:
	var foot: Array[Vector3] = RoundKit.curve([Vector3(-0.56, 0.1, 0), Vector3(-0.2, 0.13, 0), Vector3(0.2, 0.14, 0), Vector3(0.4, 0.28, 0), Vector3(0.44, 0.5, 0)] as Array[Vector3], 5)
	foot.reverse()
	kit.tube(foot, 0.15, MINT, 12, 0.42)
	for i: int in [7, 10, 13, 16]:
		kit.ring(lerpf(0.15, 0.09, (i - 4) / 16.0), 0.02, MINT_DARK, foot[i], Vector3(0, 0, 90 if i > 6 else 60), 14)
	for x: float in [-0.3, 0.0, 0.26]:
		for s: int in [-1, 1]:
			kit.can(0.085, 0.085, 0.07, INK, Vector3(x, 0.09, s * 0.14), Vector3(s * 90, 0, 0), 14)
			kit.ball(Vector3(0.08, 0.08, 0.05), STEEL, Vector3(x, 0.09, s * 0.21), Vector3.ZERO, 9)
	# The head.
	kit.ball(Vector3(0.4, 0.36, 0.42), MINT, Vector3(0.47, 0.58, 0), Vector3.ZERO, 16)
	kit.ball(Vector3(0.14, 0.17, 0.28), WHITE, Vector3(0.61, 0.54, 0), Vector3.ZERO, 12)
	for s: int in [-1, 1]:
		kit.tube([Vector3(0.46, 0.7, s * 0.1), Vector3(0.5, 0.84, s * 0.14), Vector3(0.53, 0.93, s * 0.15)] as Array[Vector3], 0.035, MINT_DARK, 8)
		kit.ball(Vector3(0.18, 0.2, 0.18), WHITE, Vector3(0.54, 0.98, s * 0.15), Vector3.ZERO, 14)
		kit.ball(Vector3(0.1, 0.13, 0.12), INK, Vector3(0.595, 0.98, s * 0.165), Vector3.ZERO, 11)
		kit.ball(Vector3(0.035, 0.045, 0.04), WHITE, Vector3(0.645, 1.01, s * 0.18), Vector3.ZERO, 7)
		kit.ball(Vector3(0.05, 0.07, 0.1), PINK, Vector3(0.61, 0.56, s * 0.15), Vector3(0, s * -30, 0), 8)
	kit.tube([Vector3(0.665, 0.53, -0.05), Vector3(0.685, 0.505, 0), Vector3(0.665, 0.53, 0.05)] as Array[Vector3], 0.012, INK, 6)
	# The shell.
	kit.lathe([Vector2(0, -0.2), Vector2(0.27, -0.2), Vector2(0.37, -0.15), Vector2(0.4, -0.05), Vector2(0.4, 0.05), Vector2(0.37, 0.15), Vector2(0.27, 0.2), Vector2(0, 0.2)] as Array[Vector2],
			[MUSTARD] as Array[Color], Vector3(-0.1, 0.58, 0), Vector3(90, 0, 0), 24)
	kit.ring(0.385, 0.05, ORANGE_DARK, Vector3(-0.1, 0.58, 0), Vector3(90, 0, 0), 24)
	for s: int in [-1, 1]:
		kit.ring(0.26, 0.03, ORANGE, Vector3(-0.1, 0.58, s * 0.195), Vector3(90, 0, 0), 20)
		kit.can(0.23, 0.22, 0.04, CREAM, Vector3(-0.1, 0.58, s * 0.18), Vector3(s * 90, 0, 0), 20, 0.01)
		for i: int in 8:
			var way := TAU * i / 8.0
			kit.ball(Vector3(0.035, 0.035, 0.02), INK, Vector3(-0.1 + cos(way) * 0.165, 0.58 + sin(way) * 0.165, s * 0.222), Vector3.ZERO, 6)
		kit.ball(Vector3(0.09, 0.09, 0.07), RED, Vector3(-0.1, 0.58, s * 0.225), Vector3.ZERO, 10)
	kit.box(Vector3(0.12, 0.06, 0.16), ORANGE_DARK, Vector3(-0.42, 0.3, 0), Vector3(0, 0, 28), 0.03, 0.02)


## One meter of its tape, and the hook at the end of it.
static func tape(kit: RoundKit) -> void:
	kit.box(Vector3(1.0, 0.014, 0.11), MUSTARD, Vector3(0.5, 0.0, 0), Vector3.ZERO, 0.01, 0.005)


static func hook(kit: RoundKit) -> void:
	kit.box(Vector3(0.07, 0.16, 0.2), RED, Vector3(0, 0.05, 0), Vector3.ZERO, 0.03, 0.03)


# --- The seesaw -------------------------------------------------------------------

## What the plank rocks on.
static func stand(kit: RoundKit) -> void:
	kit.can(0.78, 0.7, 0.1, TEAL_DARK, Vector3.ZERO, Vector3.ZERO, 24)
	kit.lathe([Vector2(0, 0.08), Vector2(0.6, 0.08), Vector2(0.56, 0.2), Vector2(0.36, 0.36), Vector2(0.24, 0.42), Vector2(0, 0.44)] as Array[Vector2], [TEAL] as Array[Color], Vector3.ZERO, Vector3.ZERO, 22)
	kit.ring(0.5, 0.045, WHITE, Vector3(0, 0.24, 0), Vector3.ZERO, 22)
	kit.can(0.13, 0.13, 0.86, STEEL, Vector3(0, 0.44, -0.43), Vector3(90, 0, 0), 14)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.34, 0.34, 0.16), MUSTARD, Vector3(0, 0.44, s * 0.44), Vector3.ZERO, 14)


## The plank turns about y 0, its middle.
static func plank(kit: RoundKit) -> void:
	kit.box(Vector3(4.15, 0.12, 0.62), ORANGE, Vector3(0, 0.1, 0), Vector3.ZERO, 0.3, 0.05)
	kit.box(Vector3(2.1, 0.03, 0.2), CREAM, Vector3(0, 0.165, 0), Vector3.ZERO, 0.095, 0.01)
	kit.can(0.2, 0.18, 0.12, ORANGE_DARK, Vector3(0, -0.04, 0), Vector3.ZERO, 14)
	for s: int in [-1, 1]:
		kit.can(0.34, 0.31, 0.08, TEAL, Vector3(s * 1.75, 0.15, 0), Vector3.ZERO, 22)
		kit.ring(0.24, 0.022, WHITE, Vector3(s * 1.75, 0.232, 0), Vector3.ZERO, 20)
		kit.ball(Vector3(0.22, 0.13, 0.3), RED, Vector3(s * 1.2, 0.17, 0), Vector3.ZERO, 11)


## A canvas sack of moon stones, for when there is nobody on the other end.
static func sack(kit: RoundKit) -> void:
	kit.lathe([Vector2(0, 0), Vector2(0.24, 0.01), Vector2(0.34, 0.12), Vector2(0.36, 0.3), Vector2(0.3, 0.5), Vector2(0.17, 0.64), Vector2(0.13, 0.69), Vector2(0.2, 0.8), Vector2(0.23, 0.84), Vector2(0.15, 0.83), Vector2(0, 0.76)] as Array[Vector2],
			[CANVAS] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.ring(0.145, 0.035, RED, Vector3(0, 0.68, 0), Vector3.ZERO, 16)
	for s: int in [-1, 1]:
		kit.ball(Vector3(0.17, 0.11, 0.07), RED, Vector3(s * 0.1, 0.67, 0.16), Vector3(0, 0, s * 20), 9)
	kit.box(Vector3(0.24, 0.03, 0.22), CANVAS_DARK, Vector3(0.0, 0.3, 0.35), Vector3(86, 0, 8), 0.05, 0.01)
	kit.ball(Vector3(0.13, 0.13, 0.04), CREAM, Vector3(0.0, 0.3, 0.375), Vector3.ZERO, 12)
	for at: Vector3 in [Vector3(0.05, 0.84, 0.04), Vector3(-0.07, 0.83, 0.02), Vector3(0.0, 0.85, -0.07)]:
		kit.ball(Vector3(0.14, 0.12, 0.13), STEEL, at, Vector3(20, 30, 0), 8)


## The arch over it, in stripes, as high as the highest hop.
static func arch(kit: RoundKit) -> void:
	var high := arch_m()
	var path: Array[Vector3] = RoundKit.curve([Vector3(-2.75, 0.1, 0), Vector3(-2.72, high * 0.5, 0), Vector3(-2.5, high * 0.88, 0), Vector3(-1.5, high, 0), Vector3(0, high + 0.06, 0),
			Vector3(1.5, high, 0), Vector3(2.5, high * 0.88, 0), Vector3(2.72, high * 0.5, 0), Vector3(2.75, 0.1, 0)] as Array[Vector3], 6)
	for i: int in range(0, path.size() - 1, 2):
		kit.tube([path[i], path[i + 1], path[mini(i + 2, path.size() - 1)]] as Array[Vector3], 0.085, WHITE if (i / 2) % 2 == 0 else RED, 10)
	for s: int in [-1, 1]:
		kit.can(0.34, 0.26, 0.2, TEAL, Vector3(s * 2.75, 0, 0), Vector3.ZERO, 18)
		kit.rod(Vector3(s * 1.75, high - 0.03, 0), Vector3(s * 1.75, high - 0.2, 0), 0.022, INK, 7)
	kit.ball(Vector3(0.34, 0.34, 0.3), MUSTARD, Vector3(0, high + 0.1, 0), Vector3.ZERO, 14)


static func bell(kit: RoundKit) -> void:
	kit.lathe([Vector2(0.27, -0.42), Vector2(0.3, -0.4), Vector2(0.27, -0.35), Vector2(0.21, -0.22), Vector2(0.18, -0.1), Vector2(0.1, -0.02), Vector2(0, 0)] as Array[Vector2], [GOLD] as Array[Color], Vector3.ZERO, Vector3.ZERO, 18)
	kit.can(0.27, 0.27, 0.02, ORANGE_DARK, Vector3(0, -0.41, 0), Vector3.ZERO, 18, 0.0)
	kit.ball(Vector3.ONE * 0.14, ORANGE_DARK, Vector3(0, -0.44, 0), Vector3.ZERO, 10)
	kit.ring(0.25, 0.02, WHITE, Vector3(0, -0.32, 0), Vector3.ZERO, 18)


static func lamp(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE * 0.27, CREAM.darkened(0.25), Vector3.ZERO, Vector3.ZERO, 12)


static func lamp_lit(kit: RoundKit) -> void:
	kit.ball(Vector3.ONE * 0.31, MUSTARD, Vector3.ZERO, Vector3.ZERO, 12, RoundKit.GLOW)


## The helmet of one who hops highest just meets the bells.
static func arch_m() -> float:
	return MoonSeesaw.HIGH_END_M + MoonMouse.HELMET_M + MoonPlay.hop_m(int(MoonPlay.number("seesaw", "top"))) + 0.58
