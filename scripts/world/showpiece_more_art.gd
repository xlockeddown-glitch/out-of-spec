class_name ShowpieceMoreArt
extends RefCounted
## Kestrel's sign, gauge blocks and torque wrench. Front is +Z.

const CREAM := Color("#f7e6c4")
const BISCUIT := Color("#d9ae80")
const CLAY := Color("#c4704e")
const CHESTNUT := Color("#894633")
const PLUM := Color("#663e50")
const DARK := Color("#392838")
const SAGE := Color("#92ab71")
const MOSS := Color("#51653f")
const BRASS := Color("#ca9256")
const HONEY := Color("#efbf77")
const FACE := Vector3(90, 0, 0)
const AXLE := Vector3(0, 0, -90)


## Cut stone shoes. Only the buried course stretches with the slope.
static func _foot(root: Node3D, shoe: String, at: Vector3, size: Vector3, sink: float) -> void:
	var base := RoundKit.node(root, shoe, "long_list_stone", _stone, at)
	base.scale = size
	if sink > 0.01:
		var down := RoundKit.node(root, shoe + "Root", "long_list_root", _root, at + Vector3.DOWN * sink)
		down.scale = Vector3(size.x, sink + 0.012, size.z)


static func _stone(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.46, 0), Vector2(0.51, 0.19), Vector2(0.497, 0.43),
		Vector2(0.45, 0.55), Vector2(0.47, 0.63), Vector2(0.42, 0.92), Vector2(0.345, 1), Vector2(0, 1)],
		[ShowpieceArt.STONE_DEEP, ShowpieceArt.STONE_LOW, ShowpieceArt.STONE_MID,
		ShowpieceArt.STONE_TOP, CHESTNUT, ShowpieceArt.STONE_MID, ShowpieceArt.STONE_TOP, BISCUIT])


static func _root(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.49, 0), Vector2(0.48, 0.84), Vector2(0.47, 1), Vector2(0, 1)],
		[ShowpieceArt.STONE_DEEP, ShowpieceArt.STONE_LOW, ShowpieceArt.STONE_MID, ShowpieceArt.STONE_TOP])


# --- Farm sign ----------------------------------------------------------------

static func build_sign(root: Node3D, lamp: OmniLight3D, sink: float) -> void:
	_foot(root, "WestShoe", Vector3(-2.35, 0, 0), Vector3(0.6, 0.28, 0.6), sink)
	_foot(root, "EastShoe", Vector3(2.35, 0, 0), Vector3(0.6, 0.28, 0.6), sink)
	_foot(root, "LampShoe", Vector3(0, 0, 0.8), Vector3(0.8, 0.14, 0.24), sink)
	RoundKit.node(root, "PaintedBoard", "long_list_sign", _sign)
	var hub := Vector3(0, 0.23, 0.8)
	RoundKit.node(root, "Footlight", "long_list_footlight", _footlight, hub)
	RoundKit.node(lamp, "Rays", "long_list_rays", _rays, hub - lamp.position)


static func _sign(k: RoundKit) -> void:
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * 2.35, 0, -0.045)
		k.lathe([Vector2(0, 0.19), Vector2(0.18, 0.21), Vector2(0.209, 0.32),
			Vector2(0.17, 0.4), Vector2(0.172, 0.46), Vector2(0.122, 0.55),
			Vector2(0.143, 1.03), Vector2(0.142, 2.03), Vector2(0.204, 2.08),
			Vector2(0.196, 2.16), Vector2(0.139, 2.19), Vector2(0.155, 2.27),
			Vector2(0.11, 2.37), Vector2(0, 2.41)],
			[DARK, PLUM, BRASS, HONEY, CHESTNUT, CLAY, CHESTNUT, PLUM, BRASS,
			HONEY, CHESTNUT, CLAY, BISCUIT], post, Vector3.ZERO, 12)
		k.tube(RoundKit.curve([post + Vector3.UP * 0.49, post + Vector3(-side * 0.15, 0.77, 0),
			post + Vector3(-side * 0.49, 0.94, 0), post + Vector3(-side * 0.7, 1.04, 0)], 3),
			0.082, CHESTNUT, 8, 0.8)
		for y: float in [1.23, 1.88]:
			k.ball(Vector3(0.118, 0.118, 0.066), HONEY, Vector3(side * 2.415, y, 0.134), Vector3.ZERO, 8)
	_board(k)
	# Sunrise between two sprays of leaves.
	k.lathe([Vector2(0, -0.097), Vector2(0.244, -0.085), Vector2(0.282, 0),
		Vector2(0.273, 0.091), Vector2(0.23, 0.125), Vector2(0.208, 0.116),
		Vector2(0.18, 0.143), Vector2(0, 0.159)], [CHESTNUT, CLAY, CLAY, HONEY, BRASS, BISCUIT, CREAM],
		Vector3(0, 2.28, 0), FACE, 24)
	for side: float in [-1.0, 1.0]:
		var bud := Vector3(side * 0.17, 2.16, 0.087)
		var yaw := 180.0 if side < 0 else 0.0
		k.leaf(0.82, 0.316, MOSS, bud, Vector3(-side * 54, yaw, 6))
		k.leaf(0.57 + side * 0.06, 0.277, SAGE, bud, Vector3(-side * 39, yaw, 24))
	_brush(k)


## The bead and the paint follow the same scalloped edge. Leave the whole middle for the name.
static func _board(k: RoundKit) -> void:
	var edge: Array[Vector2] = [Vector2(0, 0.715), Vector2(0.48, 0.675), Vector2(1.1, 0.585),
		Vector2(1.89, 0.56), Vector2(2.24, 0.612), Vector2(2.43, 0.59), Vector2(2.56, 0.475),
		Vector2(2.58, 0.285), Vector2(2.53, 0), Vector2(2.59, -0.31), Vector2(2.54, -0.466),
		Vector2(2.42, -0.56), Vector2(2.26, -0.575), Vector2(1.65, -0.555),
		Vector2(0.72, -0.62), Vector2(0, -0.72)]
	for i: int in range(edge.size() - 2, 0, -1):
		edge.append(Vector2(-edge[i].x, edge[i].y))
	var rows: Array[PackedVector3Array] = []
	for cut: Vector3 in [Vector3(0, 0, -0.12), Vector3(0.98, 0.93, -0.12), Vector3(1, 1, -0.06),
			Vector3(1, 1, 0.081), Vector3(0.985, 0.937, 0.135), Vector3(0.964, 0.86, 0.16),
			Vector3(0.951, 0.803, 0.157), Vector3(0.943, 0.771, 0.14), Vector3(0, 0, 0.14)]:
		var row := PackedVector3Array()
		for p: Vector2 in edge:
			row.append(Vector3(p.x * cut.x, 1.55 + p.y * cut.y, cut.z))
		rows.append(row)
	k.skin(rows, [CHESTNUT, PLUM, CHESTNUT, CLAY, CLAY, BISCUIT, CHESTNUT, CREAM])


## Someone left the wet brush in the clips on the back.
static func _brush(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0.91, 1.51, -0.178), Vector3(0, 0, 16))
	k.lathe([Vector2(0, -0.65), Vector2(0.049, -0.618), Vector2(0.056, -0.5),
		Vector2(0.037, -0.04), Vector2(0.067, 0.08), Vector2(0.073, 0.213), Vector2(0, 0.218)],
		[PLUM, CLAY, CLAY, CHESTNUT, BRASS, HONEY], Vector3.ZERO, AXLE, 10)
	for x: float in [-0.43, -0.12]:
		k.tube([Vector3(x, 0.085, 0.077), Vector3(x, 0.064, -0.03), Vector3(x, 0, -0.065),
			Vector3(x, -0.064, -0.03), Vector3(x, -0.085, 0.077)], 0.021, HONEY)
	for i: int in range(-2, 3):
		var tip := Vector3(0.44 - 0.014 * i * i, i * 0.046, -0.017)
		k.tube([Vector3(0.19, 0.023 * i, 0), tip], 0.031, BISCUIT, 6, 1.22)
		k.ball(Vector3(0.123, 0.081, 0.086), SAGE, tip, Vector3.ZERO, 7)
	k.frame = Transform3D.IDENTITY


static func _footlight(k: RoundKit) -> void:
	k.lathe([Vector2(0, -0.104), Vector2(0.153, -0.09), Vector2(0.206, -0.039),
		Vector2(0.218, 0.032), Vector2(0.204, 0.077), Vector2(0.165, 0.079),
		Vector2(0.149, 0.063), Vector2(0, 0.105)], [DARK, PLUM, DARK, BRASS, HONEY, DARK, BISCUIT],
		Vector3.ZERO, FACE, 20)
	for side: float in [-1.0, 1.0]:
		k.rod(Vector3(side * 0.26, -0.112, 0), Vector3(side * 0.168, 0.039, 0), 0.05, PLUM)
		k.ball(Vector3.ONE * 0.093, BRASS, Vector3(side * 0.19, 0, 0.049), Vector3.ZERO, 8)


static func _rays(k: RoundKit) -> void:
	k.ball(Vector3(0.302, 0.302, 0.083), CREAM, Vector3(0, 0, 0.076), Vector3.ZERO, 12, RoundKit.GLOW)
	for i: int in range(-3, 4):
		var ray := Vector3.UP.rotated(Vector3.BACK, i * 0.39)
		k.tube([ray * 0.185, ray * 0.254, ray * (0.45 if i % 2 == 0 else 0.346)],
			0.043, HONEY, 7, 0.24, RoundKit.GLOW)
