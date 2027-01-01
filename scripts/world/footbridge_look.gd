class_name FootbridgeLook
extends RefCounted
## Draws the footbridge (Footbridge) at each of its stages, about the middle of its deck at height 0. Look only.

const STONE: Array[Color] = [Color("b9a58e"), Color("a3927f"), Color("cbb89c"), Color("94897c"), Color("b2947a")]
const LOG := Color("a9683f")
const LOG_DARK := Color("7c4a30")
const BOARD: Array[Color] = [Color("e2b777"), Color("d5a565"), Color("ecc68a"), Color("cf9a5c")]
const ROPE := Color("f3e6c4")
const SQUASH := Color("ffb347")
const LEAF := Color("7fb95a")
const IRON := Color("5f6f78")
const PIER_X: float = 2.15
const POSTS: Array[float] = [-5.5, -2.75, 0.0, 2.75, 5.5]


static func build(stage: int) -> Node3D:
	var out := Node3D.new()
	out.name = "Stage%d" % stage
	RoundKit.node(out, "Landings", "footbridge_landings_%s" % (stage >= 3), _landings.bind(stage >= 3))
	if stage == 0:
		RoundKit.node(out, "Ruin", "footbridge_ruin", _ruin)
	if stage >= 1:
		RoundKit.node(out, "Piers", "footbridge_piers", _piers)
	if stage >= 2:
		RoundKit.node(out, "Frame", "footbridge_frame", _frame)
	if stage >= 3:
		RoundKit.node(out, "Boards", "footbridge_boards", _boards)
		RoundKit.node(out, "Rails", "footbridge_rails", _rails)
		RoundKit.node(out, "Lanterns", "footbridge_lanterns", _lanterns)
	return out


static func _rng(name: String) -> RandomNumberGenerator:
	var out := RandomNumberGenerator.new()
	out.seed = hash(name)
	return out


## Flat stepping stones on each bank, set round so the walk up is soft.
static func _landings(k: RoundKit, done: bool) -> void:
	var rng := _rng("landings")
	for side: float in [-1.0, 1.0]:
		for i: int in 9:
			var at := Vector3(side * (5.45 + (i % 3) * 0.48), 0.0, (i / 3 - 1) * 0.66 + rng.randf_range(-0.08, 0.08))
			var wide: float = rng.randf_range(0.5, 0.66)
			at.y = minf(_bank(at), Footbridge.END_Y) - 0.16
			k.can(wide * 0.56, wide * 0.5, 0.2, STONE[(i * 2 + int(side > 0)) % STONE.size()], at, Vector3(0, rng.randf_range(0, 90), 0), 9, 0.06)
		if done:
			for z: float in [-1.35, 1.35]:
				_tuft(k, Vector3(side * 5.9, _bank(Vector3(side * 5.9, 0, z)) - 0.02, z), rng)


static func _bank(at: Vector3) -> float:
	var none: Dictionary[Vector2i, int] = {}
	return Terrain.height(Footbridge.world_of(at.x, at.z), none)


static func _tuft(k: RoundKit, at: Vector3, rng: RandomNumberGenerator) -> void:
	for i: int in 6:
		k.leaf(rng.randf_range(0.28, 0.42), 0.11, LEAF.lightened(rng.randf_range(0.0, 0.25)), at, Vector3(0, i * 60.0 + rng.randf_range(-15, 15), rng.randf_range(45, 75)))
	k.ball(Vector3(0.13, 0.11, 0.13), SQUASH.lightened(0.25), at + Vector3(0.05, 0.3, 0.03))
	k.ball(Vector3(0.1, 0.09, 0.1), ROPE, at + Vector3(-0.09, 0.24, -0.06))


## What the flood left: stumps with moss on them, a plank hanging over the edge and one post still up.
static func _ruin(k: RoundKit) -> void:
	for spot: Array in [[-5.4, -0.8, 0.55, 6.0], [-5.4, 0.8, 0.95, -9.0], [5.3, -0.8, 0.9, 10.0], [5.3, 0.8, 0.4, -5.0]]:
		var at := Vector3(spot[0], 0.0, spot[1])
		at.y = _bank(at) - 0.15
		k.can(0.15, 0.13, float(spot[2]) + 0.15, LOG_DARK, at, Vector3(spot[3], 0, spot[3] * 0.6), 10, 0.03)
		k.ball(Vector3(0.32, 0.14, 0.3), LEAF.darkened(0.12), at + Vector3(0.03, 0.14, 0.02))
	k.box(Vector3(2.0, 0.08, 0.28), BOARD[3].darkened(0.25), Vector3(4.5, 0.86, 0.15), Vector3(0, 8, 20), 0.05)
	k.box(Vector3(1.5, 0.08, 0.28), BOARD[1].darkened(0.3), Vector3(-4.7, 0.78, -0.2), Vector3(0, -12, -22), 0.05)
	k.tube(RoundKit.curve([Vector3(-5.35, 1.65, 0.75), Vector3(-5.0, 1.0, 0.95), Vector3(-4.5, 0.7, 1.1)]), 0.035, ROPE.darkened(0.25))


## Round stones in rings, narrower toward the top, with a flat cap.
static func _piers(k: RoundKit) -> void:
	var rng := _rng("piers")
	for side: float in [-1.0, 1.0]:
		var x: float = side * PIER_X
		var foot: float = _bank(Vector3(x, 0, 0)) - 0.1
		var top: float = _under(x)
		var rows: int = ceili((top - foot) / 0.33)
		k.can(0.78, 0.62, top - foot - 0.05, STONE[3].darkened(0.2), Vector3(x, foot, 0.0), Vector3.ZERO, 16)
		for row: int in rows:
			var part: float = (row + 0.5) / rows
			var wide: float = lerpf(0.84, 0.66, part)
			var count: int = 11
			for i: int in count:
				var way: float = TAU * (i + 0.5 * (row % 2)) / count + rng.randf_range(-0.06, 0.06)
				var size := Vector3(rng.randf_range(0.4, 0.52), rng.randf_range(0.34, 0.42), 0.34)
				k.ball(size, STONE[rng.randi() % STONE.size()], Vector3(x + cos(way) * wide, lerpf(foot, top, part), sin(way) * wide),
					Vector3(0, 90.0 - rad_to_deg(way), rng.randf_range(-8, 8)), 10)
		k.can(0.92, 0.86, 0.16, STONE[2], Vector3(x, top - 0.08, 0.0), Vector3.ZERO, 18, 0.06)
		for i: int in 7:  # flat slabs on top, one in the middle
			var out: Vector2 = Vector2.ZERO if i == 6 else Vector2.from_angle(TAU * i / 6.0 + side * 0.3) * 0.56
			k.ball(Vector3(rng.randf_range(0.5, 0.58), 0.15, rng.randf_range(0.46, 0.56)), STONE[(i * 2 + 1) % 5].lightened(0.08), Vector3(x + out.x, top + 0.07, out.y), Vector3(0, i * 47.0, 0), 12)


## The underside of the frame at `x`.
static func _under(x: float) -> float:
	return Footbridge.surface_y(x) - 0.42


static func _arch(z: float, up: float, from: float = -5.6, to: float = 5.6) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in 23:
		var x: float = lerpf(from, to, i / 22.0)
		out.append(Vector3(x, Footbridge.surface_y(x) + up, z))
	return out


static func _frame(k: RoundKit) -> void:
	for z: float in [-0.68, 0.68]:
		k.tube(_arch(z, -0.22), 0.13, LOG, 10)
		for end: float in [-5.62, 5.62]:
			k.can(0.1, 0.1, 0.05, BOARD[2], Vector3(end - 0.025, Footbridge.surface_y(end) - 0.22, z), Vector3(0, 0, -90), 10, 0.01)
		for x: float in [-PIER_X, PIER_X]:
			for i: int in 4:
				k.ring(0.145, 0.032, ROPE, Vector3(x - 0.12 + i * 0.08, Footbridge.surface_y(x) - 0.22, z), Vector3(0, 0, 90), 12)
			for way: float in [-1.0, 1.0]:
				k.rod(Vector3(x + way * 0.15, _under(x) - 0.5, z * 0.9), Vector3(x + way * 1.05, Footbridge.surface_y(x + way * 1.05) - 0.3, z), 0.07, LOG_DARK)
	for i: int in 9:
		var x: float = -5.0 + i * 1.25
		k.rod(Vector3(x, Footbridge.surface_y(x) - 0.2, -0.86), Vector3(x, Footbridge.surface_y(x) - 0.2, 0.86), 0.075, LOG_DARK)
		for z: float in [-0.87, 0.87]:
			k.ball(Vector3(0.11, 0.11, 0.07), IRON, Vector3(x, Footbridge.surface_y(x) - 0.2, z), Vector3.ZERO, 8)


static func _boards(k: RoundKit) -> void:
	var rng := _rng("boards")
	var count: int = 31
	for i: int in count:
		var x: float = lerpf(-5.48, 5.48, float(i) / (count - 1))
		var slope: float = rad_to_deg(atan(-2.0 * Footbridge.RISE_M * x / (Footbridge.HALF_M * Footbridge.HALF_M)))
		var wide: float = 1.9 + rng.randf_range(-0.07, 0.05)
		k.box(Vector3(0.325, 0.09, wide), BOARD[(i * 3 + rng.randi() % 2) % BOARD.size()].darkened(rng.randf_range(0.0, 0.05)),
			Vector3(x, Footbridge.surface_y(x) - 0.045, rng.randf_range(-0.02, 0.02)), Vector3(0, rng.randf_range(-1.2, 1.2), slope), 0.05, 0.03)
		for z: float in [-0.68, 0.68]:
			k.ball(Vector3(0.055, 0.03, 0.055), IRON, Vector3(x, Footbridge.surface_y(x) + 0.002, z), Vector3.ZERO, 6)


static func _rails(k: RoundKit) -> void:
	for z: float in [-0.97, 0.97]:
		for x: float in POSTS:
			var tall: float = 1.28 if absf(x) > 5.0 or x == 0.0 else 1.05
			var y: float = Footbridge.surface_y(x)
			k.can(0.105, 0.085, tall + 0.35, LOG, Vector3(x, y - 0.35, z), Vector3.ZERO, 12, 0.03)
			k.ball(Vector3(0.24, 0.16, 0.24), BOARD[2], Vector3(x, y + tall + 0.02, z))
			for i: int in 3:
				k.ring(0.1, 0.024, ROPE, Vector3(x, y + 0.84 + i * 0.05, z), Vector3.ZERO, 12)
		k.tube(_arch(z, 0.93, -5.5, 5.5), 0.062, BOARD[1], 10)
		for i: int in POSTS.size() - 1:
			var a: float = POSTS[i]
			var b: float = POSTS[i + 1]
			var sag: Array[Vector3] = []
			for s: int in 11:
				var t: float = s / 10.0
				var x: float = lerpf(a, b, t)
				sag.append(Vector3(x, lerpf(Footbridge.surface_y(a), Footbridge.surface_y(b), t) + 0.56 - sin(PI * t) * 0.16, z))
			k.tube(sag, 0.034, ROPE)


## Hollowed squash hung from the tall posts, round and ribbed, with a light in each.
static func _lanterns(k: RoundKit) -> void:
	for z: float in [-0.97, 0.97]:
		for x: float in [-5.5, 0.0, 5.5]:
			var inward: float = -signf(x) if x != 0.0 else (1.0 if z > 0.0 else -1.0)
			var y: float = Footbridge.surface_y(x) + 1.2
			var hang := Vector3(x + (inward * 0.34 if x != 0.0 else 0.0), y + 0.04, z + (0.0 if x != 0.0 else inward * 0.34))
			k.tube(RoundKit.curve([Vector3(x, y, z), (Vector3(x, y, z) + hang) * 0.5 + Vector3(0, 0.12, 0), hang]), 0.03, IRON)
			k.rod(hang, hang - Vector3(0, 0.1, 0), 0.012, ROPE)
			lantern(k, hang - Vector3(0, 0.24, 0), 0.15)


static func lantern(k: RoundKit, at: Vector3, r: float, lit: bool = true) -> void:
	for i: int in 8:
		var way: float = TAU * i / 8.0
		k.ball(Vector3(r * 1.15, r * 1.7, r * 1.15), SQUASH if i % 2 == 0 else SQUASH.lightened(0.18),
			at + Vector3(cos(way), 0, sin(way)) * r * 0.52, Vector3.ZERO, 10, RoundKit.GLOW if lit else RoundKit.MATTE)
	k.can(r * 0.42, r * 0.22, r * 0.34, LEAF.darkened(0.1), at + Vector3(0, r * 0.74, 0), Vector3.ZERO, 8)
	for i: int in 4:
		k.leaf(r * 0.85, r * 0.42, LEAF, at + Vector3(0, r * 0.84, 0), Vector3(0, i * 90.0 + 20.0, -12))


static func twig(parent: Node3D, other: bool) -> Node3D:
	var out: Node3D = RoundKit.node(parent, "Twig", "footbridge_twig_%s" % other, func(k: RoundKit) -> void:
		k.tube(RoundKit.curve([Vector3(-0.24, 0, 0), Vector3(-0.05, 0.03, 0.03), Vector3(0.24, 0.0, -0.01)]), 0.035, LOG_DARK, 7, 0.6)
		k.leaf(0.24, 0.13, LEAF if not other else SQUASH, Vector3(0.05, 0.03, 0.0), Vector3(0, 40, 30))
		k.leaf(0.18, 0.1, LEAF.lightened(0.15) if not other else SQUASH.lightened(0.2), Vector3(-0.08, 0.03, 0.0), Vector3(0, 150, 35)))
	out.set_meta("other", other)
	return out
