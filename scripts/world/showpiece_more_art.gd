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


# --- The Tall Stack -----------------------------------------------------------

const STEEL := Color("#b7b5bf")
const EDGE := Color("#ebe0ce")
const IRON := Color("#737085")
const SHADOW := Color("#42384d")


static func build_stack(root: Node3D, lengths: Array[int], sink: float) -> void:
	RoundKit.node(root, "Gauges", "long_list_gauges", _gauges.bind(lengths))
	if sink > 0.01:
		var base := RoundKit.node(root, "StackRoot", "long_list_stack_root", _stack_root)
		base.scale.y = sink + 0.012
		base.position.y = -sink


## Cross section through the milled corners, with a broad flat for the stamp.
static func _section(x: float, y: float, width: float, depth: float, z: float = 0.0) -> PackedVector3Array:
	var row := PackedVector3Array()
	var r := minf(width * 0.23, depth * 0.54)
	for corner: int in 4:
		var cx := width - r if corner in [0, 3] else r - width
		var cz := depth - r if corner < 2 else r - depth
		for j: int in 4:
			var angle := (corner + j / 3.0) * PI * 0.5
			row.append(Vector3(x + cx + r * cos(angle), y, z + cz + r * sin(angle)))
	return row


static func _stack_root(k: RoundKit) -> void:
	k.skin([_section(0, 0, 0, 0), _section(0, 0, 0.6, 0.3), _section(0, 0.84, 0.59, 0.29),
		_section(0, 1, 0.55, 0.244), _section(0, 1, 0, 0)],
		[ShowpieceArt.STONE_DEEP, ShowpieceArt.STONE_LOW, ShowpieceArt.STONE_MID, BISCUIT])


static func _gauges(k: RoundKit, lengths: Array[int]) -> void:
	# A stone socket with a turned-up lip on each end.
	k.skin([_section(0, 0, 0, 0), _section(0, 0, 0.513, 0.19), _section(0, 0.038, 0.545, 0.21),
		_section(0, 0.087, 0.539, 0.209), _section(0, 0.103, 0.502, 0.198),
		_section(0, 0.135, 0.495, 0.21), _section(0, 0.17, 0.462, 0.204), _section(0, 0.17, 0, 0)],
		[ShowpieceArt.STONE_DEEP, ShowpieceArt.STONE_LOW, CLAY, CHESTNUT, BRASS, HONEY, PLUM])
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.454, 0.089, -0.124)
		k.tube([foot, foot + Vector3(0.025 * side, 0.066, 0),
			foot + Vector3(0.012 * side, 0.152, 0), foot + Vector3(-0.076 * side, 0.223, 0)],
			0.061, BRASS, 9, 0.68)
	# Adjacent blocks share a contact edge. Only the very top needs a cap.
	var widths: Array[float] = [0.459, 0.436, 0.454, 0.397, 0.363, 0.32, 0.308]
	var y := 0.0
	var joint := _section(0, y, 0.39, 0.118, 0.04)
	for i: int in lengths.size():
		var h := lengths[i] / 1000.0
		var x := 0.02 if i % 2 == 0 else -0.02
		var w := widths[i]
		var neck := w - minf(h * 0.08, 0.053)
		var edge := minf(h * 0.16, 0.039)
		var rows: Array[PackedVector3Array] = [joint,
			_section(x, y + edge * 0.44, w - 0.021, 0.148, 0.04),
			_section(x, y + edge, w, 0.157, 0.04),
			_section(x, y + edge * 1.63, w - 0.005, 0.16, 0.04),
			_section(x, y + h * 0.42, neck, 0.16, 0.04),
			_section(x, y + h - edge * 1.64, w - 0.009, 0.16, 0.04),
			_section(x, y + h - edge, w, 0.157, 0.04),
			_section(x, y + h - edge * 0.44, w - 0.018, 0.148, 0.04)]
		var face := STEEL if i % 2 == 0 else STEEL.lerp(IRON, 0.24)
		if i == lengths.size() - 1:
			rows.append(_section(x, y + h, w - 0.037, 0.131, 0.04))
			rows.append(_section(x, y + h, 0, 0, 0.04))
		else:
			joint = _section(0, y + h, minf(w, widths[i + 1]) - 0.049, 0.126, 0.04)
			rows.append(joint)
		k.skin(rows, [SHADOW, IRON, face.lerp(IRON, 0.42), face, face, face.lightened(0.09),
			EDGE, IRON, EDGE], true, RoundKit.GLASS)
		_marks(k, x, y, h, neck)
		y += h
	_plumb_line(k)


## Decimeter graduations down the left and a recessed handling hole on the right.
static func _marks(k: RoundKit, x: float, y: float, h: float, width: float) -> void:
	if h < 0.3:
		return
	var count := roundi(h * 10.0)
	for i: int in range(2 if y == 0.0 else 0, count):
		var start := Vector3(x - width + 0.072, y + 0.05 + i * 0.1, 0.199)
		k.rod(start, start + Vector3.RIGHT * (0.06 if i % 5 == 0 else 0.039), 0.009, SHADOW, 6)
	k.lathe([Vector2(0, -0.012), Vector2(0.069, -0.01), Vector2(0.071, 0.004),
		Vector2(0.057, 0.011), Vector2(0.041, 0.007), Vector2(0, 0.006)],
		[IRON, IRON, EDGE, IRON, SHADOW], Vector3(x + width - 0.109, y + h * 0.5, 0.199), FACE, 12)


## A brass plumb bob on the back, just shy of its mark.
static func _plumb_line(k: RoundKit) -> void:
	var pin := Vector3(0.02, 0.778, -0.165)
	k.can(0.048, 0.038, 0.087, BRASS, pin + Vector3.BACK * 0.065, -FACE, 10)
	k.rod(pin, pin - Vector3.UP * 0.39, 0.008, DARK, 6)
	k.lathe([Vector2(0, 0.207), Vector2(0.042, 0.305), Vector2(0.044, 0.344),
		Vector2(0.023, 0.368), Vector2(0.026, 0.403), Vector2(0, 0.414)],
		[BRASS, HONEY, BRASS, PLUM, HONEY], Vector3(pin.x, 0, pin.z), Vector3.ZERO, 10)
	k.can(0.042, 0.026, 0.034, PLUM, Vector3(pin.x, 0.157, pin.z), Vector3.ZERO, 10)
