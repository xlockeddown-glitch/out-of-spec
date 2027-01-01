class_name LampLineLook
extends RefCounted
## Draws the lamp line of the ice caves (LampLine) at each of its stages. Look only.

const POST := Color("b9694a")
const POST_DARK := Color("8d4a36")
const CAP := Color("ffd98a")
const CABLE := Color("f08a72")
const PAD := Color("a9e6c4")
const FOOT: Array[Color] = [Color("c3cbd6"), Color("aeb8c8"), Color("d6dce4"), Color("9fabbd")]
const HOLE := Color("3c5570")
const SHADE := Color("ffb347")
const LEAF := Color("7fb95a")
const WINDOW := Color("d8f2fb")
const WARM := Color("ffe2a0")
## Where each post stands along the wall, from the middle one, and how high its hook is.
const POSTS: Array[float] = [-12.0, -6.0, 0.0, 6.0, 12.0]
const HOOK := Vector3(0.0, 2.5, 0.62)
const TOP_Y: float = 2.82


static func build(stage: int) -> Node3D:
	var out := Node3D.new()
	out.name = "Stage%d" % stage
	if stage == 0:
		RoundKit.node(out, "Holes", "lamp_line_holes", _holes)
		return out
	for i: int in POSTS.size():
		RoundKit.node(out, "Post%d" % i, "lamp_line_post_%d" % (i % 2), _post.bind(i % 2), Vector3(POSTS[i], 0, 0))
	if stage >= 2:
		RoundKit.node(out, "Cable", "lamp_line_cable", _cable)
	return out


## A lamp to hang on post `i`.
static func hung(parent: Node3D, i: int, lit: bool) -> Node3D:
	return RoundKit.node(parent, "Lamp%d" % i, "lamp_line_lamp_%s" % lit, func(k: RoundKit) -> void: lamp(k, Vector3.ZERO, 1.0, lit),
		Vector3(POSTS[i], 0, 0) + HOOK, Vector3(0, i * 37.0, 0))


## Five holes with a ring of old stones each, a broken stump and a bent hook.
static func _holes(k: RoundKit) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lamp holes")
	for i: int in POSTS.size():
		var x: float = POSTS[i]
		k.can(0.24, 0.24, 0.03, HOLE, Vector3(x, 0.02, 0), Vector3.ZERO, 16, 0.0)
		for s: int in 8:
			if s == (i * 3) % 8:
				continue
			var way: float = TAU * s / 8.0
			k.ball(Vector3(rng.randf_range(0.24, 0.32), rng.randf_range(0.18, 0.26), 0.24), FOOT[(s + i) % FOOT.size()],
				Vector3(x + cos(way) * 0.37, 0.08, sin(way) * 0.37), Vector3(0, -rad_to_deg(way), 0), 10)
		if i == 1 or i == 4:
			k.can(0.13, 0.12, 0.5, POST_DARK, Vector3(x, 0.0, 0), Vector3(9, 0, -7), 12, 0.04)
			k.ball(Vector3(0.28, 0.12, 0.28), IceLook.FROST_WHITE, Vector3(x + 0.06, 0.5, 0.07))
	k.tube(RoundKit.curve([Vector3(-8.9, 0.07, 0.5), Vector3(-8.0, 0.07, 0.35), Vector3(-7.5, 0.1, 0.6), Vector3(-7.75, 0.09, 0.85)]), 0.06, POST_DARK, 10)


## A rounded post with a heavy stone foot on soft pads, and a hook like a shepherd's.
static func _post(k: RoundKit, kind: int) -> void:
	k.can(0.47, 0.45, 0.1, PAD, Vector3.ZERO, Vector3.ZERO, 20, 0.05)
	for s: int in 9:
		var way: float = TAU * (s + 0.5 * kind) / 9.0
		k.ball(Vector3(0.28, 0.26, 0.24), FOOT[(s + kind) % FOOT.size()], Vector3(cos(way) * 0.3, 0.2, sin(way) * 0.3), Vector3(0, 90.0 - rad_to_deg(way), 0), 10)
	k.can(0.34, 0.2, 0.28, FOOT[2], Vector3(0, 0.2, 0), Vector3.ZERO, 18, 0.1)
	k.can(0.115, 0.095, 1.95, POST, Vector3(0, 0.4, 0), Vector3.ZERO, 14, 0.02)
	for y: float in [0.56, 1.72]:
		for i: int in 3:
			k.ring(0.115, 0.028, FootbridgeLook.ROPE, Vector3(0, y + i * 0.05, 0), Vector3.ZERO, 14)
	k.tube(RoundKit.curve([Vector3(0, 2.3, 0), Vector3(0, 2.62, 0.02), Vector3(0, TOP_Y, 0.2), Vector3(0, TOP_Y - 0.03, 0.46),
		Vector3(0, 2.6, 0.62), Vector3(0, HOOK.y + 0.02, 0.6)]), 0.075, POST, 12, 0.5)
	k.ball(Vector3(0.2, 0.2, 0.2), CAP, Vector3(0, TOP_Y + 0.05, 0.12))
	k.ball(Vector3(0.34, 0.1, 0.26), IceLook.FROST_WHITE, Vector3(0, TOP_Y + 0.06, 0.3), Vector3(6, 0, 0))


## Hangs in soft curves from post to post, with a small hook at each and a coil at the near end.
static func _cable(k: RoundKit) -> void:
	for i: int in POSTS.size() - 1:
		var line: Array[Vector3] = []
		for s: int in 15:
			var t: float = s / 14.0
			line.append(Vector3(lerpf(POSTS[i], POSTS[i + 1], t), 2.2 - sin(PI * t) * 0.5, 0.14))
		k.tube(line, 0.045, CABLE, 8)
		for s: int in [3, 7, 11]:
			k.ring(0.045, 0.022, CAP, line[s], Vector3(0, 0, 90), 10)
	for x: float in POSTS:
		k.ring(0.1, 0.03, CAP, Vector3(x, 2.2, 0.0), Vector3.ZERO, 12)
		k.ball(Vector3(0.13, 0.13, 0.13), CAP, Vector3(x, 2.2, 0.14))
	k.tube(RoundKit.curve([Vector3(12, 2.2, 0.14), Vector3(12.3, 1.5, 0.16), Vector3(12.2, 0.5, 0.3), Vector3(12.55, 0.07, 0.45)]), 0.045, CABLE, 8)
	for i: int in 3:
		k.ring(0.24 - i * 0.03, 0.045, CABLE, Vector3(12.75, 0.05 + i * 0.07, 0.45), Vector3.ZERO, 16)


## A squash shade with its leaves still on, a round window of clear ice, and a flame seed in it.
static func lamp(k: RoundKit, at: Vector3, big: float, lit: bool) -> void:
	k.ring(0.05 * big, 0.014 * big, CAP, at - Vector3(0, 0.03, 0) * big, Vector3(90, 0, 0), 10)
	var shade: Vector3 = at - Vector3(0, 0.25, 0) * big
	k.can(0.06 * big, 0.035 * big, 0.13 * big, LEAF.darkened(0.15), shade + Vector3(0, 0.08, 0) * big, Vector3.ZERO, 8, 0.01)
	for i: int in 4:
		k.leaf(0.24 * big, 0.12 * big, LEAF, shade + Vector3(0, 0.12, 0) * big, Vector3(0, i * 90.0 + 20.0, -22))
	for i: int in 10:
		var way: float = TAU * i / 10.0
		k.ball(Vector3(0.24, 0.27, 0.24) * big, SHADE if i % 2 == 0 else SHADE.lightened(0.22),
			shade + Vector3(cos(way) * 0.17, 0, sin(way) * 0.17) * big, Vector3.ZERO, 10, RoundKit.GLOW if lit else RoundKit.MATTE)
	k.ball(Vector3(0.36, 0.34, 0.36) * big, WARM if lit else WINDOW, shade - Vector3(0, 0.2, 0) * big, Vector3.ZERO, 16, RoundKit.GLOW if lit else RoundKit.GLASS)
	k.ring(0.2 * big, 0.03 * big, CAP, shade - Vector3(0, 0.11, 0) * big, Vector3.ZERO, 18)
	k.can(0.05 * big, 0.11 * big, 0.06 * big, CAP, shade - Vector3(0, 0.4, 0) * big, Vector3.ZERO, 12, 0.015)
