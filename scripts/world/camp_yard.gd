class_name CampYard
extends RefCounted
## Slice 557: what stands in the yard of the Groundfall camp, drawn soft: the huts, the clothes line, the
## flags, Quade's beans and the radio set. Looks only: GroundfallCamp keeps the places and the solids.
## Every piece has its front at -Z.

const EAVE_X: float = 1.36
const EAVE_Y: float = 2.03
const RIDGE_Y: float = 2.88
const ROOF_Z: float = 1.36
const PLANKS_WIDE: int = 8
const DOOR_AT := Vector3(-0.4, 0.75, -1.17)
const WINDOW_AT := Vector3(0.55, 1.2, -1.17)
const LINE_HALF_M: float = 1.5

const CREAM := GroundfallProps.CREAM
const CREAM_SHADE := GroundfallProps.CREAM_SHADE
const WOOD := GroundfallProps.WOOD
const MUSTARD := GroundfallProps.MUSTARD
## The fronts look away from the sun, so what hangs or stands there is painted paler than it should look.
const PAINT := Color("#ffecc0")
const PAINT_WORN := Color("#ffd394")
const SHADE_LIFT: float = 0.18


# ------------------------------------------------------------------ shapes

## A flat piece with a soft front edge, cut to `outline` (seen from the front) and `deep` thick about z 0.
## It has no back: it is for what stands against something.
static func _slab(kit: RoundKit, outline: PackedVector2Array, deep: float, tint: Color, at: Vector3 = Vector3.ZERO, kind: int = RoundKit.MATTE) -> void:
	var middle := Vector2.ZERO
	for p: Vector2 in outline:
		middle += p / outline.size()
	var rows: Array[PackedVector3Array] = []
	const IN: Array[float] = [0.0, 0.0, 0.012, 0.03, 1.0]
	const Z: Array[float] = [0.5, -0.2, -0.42, -0.5, -0.5]
	for i: int in IN.size():
		var row := PackedVector3Array()
		for p: Vector2 in outline:
			var to: Vector2 = middle if IN[i] == 1.0 else p.move_toward(middle, IN[i])
			row.append(at + Vector3(to.x, to.y, Z[i] * deep))
		rows.append(row)
	kit.skin(rows, [tint], true, kind)


## A doorway's shape about its middle: upright sides and a round top.
static func _arched(size: Vector2) -> PackedVector2Array:
	var half: Vector2 = size * 0.5
	var out := PackedVector2Array([Vector2(-half.x, 0), Vector2(-half.x, -half.y), Vector2(0, -half.y), Vector2(half.x, -half.y), Vector2(half.x, 0)])
	var rise: float = minf(half.x, half.y * 0.8)
	for i: int in 7:
		var turn: float = PI * i / 6.0
		out.append(Vector2(cos(turn) * half.x, half.y - rise + sin(turn) * rise))
	return out


static func _frame(kit: RoundKit, size: Vector2, thick: float, tint: Color, at: Vector3, shut: bool) -> void:
	var outline: PackedVector2Array = _arched(size)
	var path: Array[Vector3] = []
	for i: int in outline.size():
		path.append(at + Vector3(outline[(i + 3) % outline.size()].x, outline[(i + 3) % outline.size()].y, 0))
	if not shut:
		path.pop_back()  # No bar across the foot of a door.
	else:
		path.append(path[0])
		path.append(path[1])
	kit.tube(path, thick, tint, 5)


## How high the roof's canvas lies `x` from the middle: straight at the ridge, hanging a little in between.
static func roof_y(x: float) -> float:
	var out: float = absf(x) / EAVE_X
	return lerpf(RIDGE_Y, EAVE_Y, out) - 0.075 * sin(PI * minf(out, 1.0))


# ------------------------------------------------------------------ the hut

static func hut(parent: Node3D, stripe: Color, size: Vector3) -> void:
	var mark: String = stripe.to_html(false)
	RoundKit.node(parent, "Walls", "camp_hut_walls_" + str(size), _walls.bind(size))
	RoundKit.node(parent, "Roof", "camp_hut_roof_" + mark, _roof.bind(stripe))
	RoundKit.node(parent, "Door", "camp_hut_door_" + mark, _door.bind(stripe.lightened(SHADE_LIFT)), DOOR_AT)
	RoundKit.node(parent, "Step", "camp_hut_step", func(kit: RoundKit) -> void:
		kit.box(Vector3(1.0, 0.1, 0.44), WOOD, Vector3(0, 0.05, 0), Vector3.ZERO, 0.14, 0.03)
		kit.lathe([Vector2(0.17, 0.09), Vector2(0.17, 0.112), Vector2(0.11, 0.118), Vector2(0, 0.118)] as Array[Vector2], [CREAM, GroundfallProps.TERRACOTTA, CREAM], Vector3.ZERO, Vector3.ZERO, 10),
		Vector3(-0.4, 0, -1.38))
	RoundKit.node(parent, "Window", "camp_hut_window", func(kit: RoundKit) -> void:
		_slab(kit, _arched(Vector2(0.52, 0.56)), 0.05, GroundfallCamp.LAMP_GLOW, Vector3.ZERO, RoundKit.GLOW),
		WINDOW_AT)
	RoundKit.node(parent, "Trim", "camp_hut_trim", _trim)


## Upright boards, each a little proud of the seams beside it, on a foot of round stones, with a round
## post on every corner. The gables are boarded the same way, up to the canvas.
static func _walls(kit: RoundKit, size: Vector3) -> void:
	var half := Vector2(size.x, size.z) * 0.5
	var ring := PackedVector3Array()
	var tints: Array[Color] = []
	for side: int in 4:
		var turn := Basis(Vector3.UP, -PI * 0.5 * side)
		var reach: Vector2 = half if side % 2 == 0 else Vector2(half.y, half.x)
		for i: int in PLANKS_WIDE:
			var tint: Color = _board(i + side * 5)
			for part: float in [0.0, 0.12, 0.88] as Array[float]:
				var x: float = lerpf(-reach.x, reach.x, (i + part) / PLANKS_WIDE)
				ring.append(turn * Vector3(x, 0, -reach.y + (0.05 if part == 0.0 else 0.012 * (i % 2))))
				tints.append(tint if part == 0.12 else tint.darkened(0.07))
	var rows: Array[PackedVector3Array] = []
	for y: float in [0.05, size.y + 0.05] as Array[float]:
		var row := PackedVector3Array()
		for p: Vector3 in ring:
			row.append(p + Vector3.UP * y)
		rows.append(row)
	kit.skin(rows, tints, true, RoundKit.MATTE, false, false, true)
	for face: float in [-1.0, 1.0]:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for i: int in PLANKS_WIDE + 1:
			for part: float in [0.0, 0.12, 0.88] as Array[float]:
				if i == PLANKS_WIDE and part > 0.0:
					break
				var x: float = lerpf(-half.x, half.x, (i + part) / PLANKS_WIDE)
				var z: float = face * (half.y - (0.05 if part == 0.0 else 0.012 * (i % 2)))
				low.append(Vector3(x, size.y, z))
				high.append(Vector3(x, roof_y(x) + 0.01, z))
		kit.skin_from([low, high] as Array[PackedVector3Array], [PAINT.lerp(PAINT_WORN, 0.4)] as Array[Color], Vector3(0, size.y, 0))
		for side: float in [-1.0, 1.0]:
			kit.lathe([Vector2(0.09, 0.0), Vector2(0.08, 1.0), Vector2(0.088, size.y + 0.08)] as Array[Vector2],
				[WOOD], Vector3(side * half.x, 0, face * half.y), Vector3.ZERO, 7)
		# The beam the gable stands on.
		kit.rod(Vector3(-half.x - 0.06, size.y + 0.02, face * (half.y + 0.01)), Vector3(half.x + 0.06, size.y + 0.02, face * (half.y + 0.01)), 0.055, WOOD, 6)
	_footing(kit, half)


static func _board(i: int) -> Color:
	return PAINT.lerp(PAINT_WORN, float(MineLook.hash_int(i, 7, 557) % 100) / 100.0)


## Stones all round but at the doorstep. Those of the side walls stay behind the corner posts.
static func _footing(kit: RoundKit, half: Vector2) -> void:
	const STONE: Array[Color] = [Color("#a89a8c"), Color("#958576"), Color("#b8a998")]
	for side: int in 4:
		var turn := Basis(Vector3.UP, -PI * 0.5 * side)
		var reach: Vector2 = half if side % 2 == 0 else Vector2(half.y, half.x)
		for i: int in 4:
			if side == 0 and (i == 1 or i == 2):
				continue
			var pick: int = MineLook.hash_int(i, side, 5570)
			var wide: float = 0.46 + 0.08 * (pick % 3)
			kit.ball(Vector3(wide, 0.24 + 0.05 * (pick % 4), 0.2 if side % 2 == 0 else 0.15), STONE[pick % 3],
				turn * Vector3((i - 1.5) * reach.x * 0.54, 0.07, -reach.y), Vector3(0, -90.0 * side + pick % 9 - 4, pick % 11 - 5), 6)


## Canvas over a ridge pole, stuffed between its seams, with a scalloped hem along the eaves.
static func _roof(kit: RoundKit, stripe: Color) -> void:
	const STRIPES: int = 9
	const DOWN: int = 3
	var paint := func(_i: int, j: int) -> Color: return stripe if (j / 2) % 2 == 0 else CREAM
	var rows: Array[PackedVector3Array] = []
	for i: int in DOWN * 2 + 1:
		var x: float = EAVE_X * (float(i) / DOWN - 1.0)
		var row := PackedVector3Array()
		for j: int in STRIPES * 2 + 1:
			row.append(Vector3(x, roof_y(x) + 0.02 + (0.045 if j % 2 == 1 else 0.0), ROOF_Z * (float(j) / STRIPES - 1.0)))
		rows.append(row)
	kit.cloth(rows, paint)
	for side: float in [-1.0, 1.0]:
		var hem: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
		for j: int in STRIPES * 3 + 1:
			var z: float = ROOF_Z * (j / (STRIPES * 1.5) - 1.0)
			var puff: float = sin(PI * (j % 3) / 3.0)
			hem[0].append(Vector3(side * EAVE_X, roof_y(EAVE_X) + 0.02 + 0.04 * puff, z))
			hem[1].append(Vector3(side * (EAVE_X + 0.03), roof_y(EAVE_X) - 0.07 - 0.11 * sqrt(puff), z))
		kit.cloth(hem, func(_i: int, j: int) -> Color: return stripe if (j / 3) % 2 == 0 else CREAM)
		# Piping sewn along the gable's edge gives the canvas its thickness.
		var edge: Array[Vector3] = []
		for i: int in DOWN * 2 + 1:
			var x: float = EAVE_X * (float(i) / DOWN - 1.0)
			edge.append(Vector3(x, roof_y(x) + 0.01, side * ROOF_Z))
		kit.tube(edge, 0.04, stripe.darkened(0.15), 4)
		kit.rod(Vector3(0, RIDGE_Y - 0.03, side * (ROOF_Z - 0.1)), Vector3(0, RIDGE_Y - 0.03, side * (ROOF_Z + 0.07)), 0.085, WOOD, 8)
		kit.ball(Vector3(0.12, 0.12, 0.05), MineProps.SAWN, Vector3(0, RIDGE_Y - 0.03, side * (ROOF_Z + 0.07)), Vector3.ZERO, 8)


static func _door(kit: RoundKit, stripe: Color) -> void:
	_slab(kit, _arched(Vector2(0.75, 1.45)), 0.08, stripe)
	for x: float in [-0.13, 0.13] as Array[float]:
		kit.rod(Vector3(x, -0.68, -0.037), Vector3(x, 0.56, -0.037), 0.009, stripe.darkened(0.25), 4)
	kit.lathe([Vector2(0.155, 0.0), Vector2(0.15, 0.035), Vector2(0.115, 0.035), Vector2(0.105, 0.01), Vector2(0, 0.02)] as Array[Vector2], [MUSTARD, MUSTARD, MUSTARD, GroundfallProps.BLUE.lightened(0.45)],
		Vector3(0, 0.36, -0.035), Vector3(-90, 0, 0), 12)
	kit.ball(Vector3.ONE * 0.085, MUSTARD, Vector3(-0.27, -0.06, -0.075), Vector3.ZERO, 8)


## The frames, the flower box, a vent under the ridge and the stove's pipe.
static func _trim(kit: RoundKit) -> void:
	_frame(kit, Vector2(0.82, 1.5), 0.05, WOOD, DOOR_AT + Vector3(0, 0.02, 0), false)
	_frame(kit, Vector2(0.54, 0.58), 0.042, WOOD, WINDOW_AT, true)
	var front: float = WINDOW_AT.z - 0.03
	kit.rod(Vector3(WINDOW_AT.x, WINDOW_AT.y - 0.27, front), Vector3(WINDOW_AT.x, WINDOW_AT.y + 0.27, front), 0.017, WOOD, 4)
	kit.rod(Vector3(WINDOW_AT.x - 0.25, WINDOW_AT.y, front), Vector3(WINDOW_AT.x + 0.25, WINDOW_AT.y, front), 0.017, WOOD, 4)
	kit.rod(Vector3(WINDOW_AT.x - 0.34, 0.8, WINDOW_AT.z - 0.09), Vector3(WINDOW_AT.x + 0.34, 0.8, WINDOW_AT.z - 0.09), 0.1, GroundfallProps.TERRACOTTA, 8)
	kit.ball(Vector3(0.62, 0.15, 0.2), GroundfallProps.LEAF, Vector3(WINDOW_AT.x, 0.89, WINDOW_AT.z - 0.09), Vector3.ZERO, 8)
	const PETALS: Array[Color] = [GroundfallProps.PINK, GroundfallProps.CREAM, GroundfallProps.MUSTARD, GroundfallProps.PINK]
	for i: int in 4:
		kit.ball(Vector3(0.12, 0.1, 0.12), PETALS[i], Vector3(WINDOW_AT.x + (i - 1.5) * 0.16, 0.95 + 0.03 * (i % 2), WINDOW_AT.z - 0.13), Vector3.ZERO, 6)
	kit.lathe([Vector2(0.16, 0.0), Vector2(0.15, 0.05), Vector2(0.11, 0.05), Vector2(0.1, 0.02), Vector2(0, 0.02)] as Array[Vector2], [WOOD, WOOD, WOOD, GroundfallProps.DARK],
		Vector3(0, 2.36, -1.14), Vector3(-90, 0, 0), 12)
	const PIPE_X: float = 0.62
	kit.lathe([Vector2(0.15, -0.09), Vector2(0.14, 0.08), Vector2(0.08, 0.11)] as Array[Vector2], [GroundfallProps.STEEL_DARK], Vector3(PIPE_X, roof_y(PIPE_X), 0.45), Vector3.ZERO, 8)
	kit.rod(Vector3(PIPE_X, roof_y(PIPE_X), 0.45), Vector3(PIPE_X, roof_y(PIPE_X) + 0.5, 0.45), 0.085, GroundfallProps.STEEL, 8)
	kit.lathe([Vector2(0.15, 0.0), Vector2(0.155, 0.03), Vector2(0.06, 0.11), Vector2(0, 0.12)] as Array[Vector2], [GroundfallProps.STEEL_DARK],
		Vector3(PIPE_X, roof_y(PIPE_X) + 0.5, 0.45), Vector3.ZERO, 8)


# ------------------------------------------------------------------ lines and flags

static func _line_y(x: float, high: float, sag: float) -> float:
	return high - sag * (1.0 - pow(x / LINE_HALF_M, 2.0))


## Two turned poles and the rope between them.
static func _poles(kit: RoundKit, high: float, rope_y: float, sag: float) -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * LINE_HALF_M, 0, 0)
		kit.can(0.17, 0.12, 0.1, GroundfallProps.STEEL, at, Vector3.ZERO, 8, 0.03)
		kit.lathe([Vector2(0.075, 0.05), Vector2(0.068, 0.6), Vector2(0.068, 0.72), Vector2(0.06, high)] as Array[Vector2], [WOOD, CREAM, WOOD], at, Vector3.ZERO, 10)
		kit.ball(Vector3.ONE * 0.18, MUSTARD, at + Vector3.UP * (high + 0.05), Vector3.ZERO, 8)
		kit.ring(0.066, 0.022, GroundfallProps.ROPE, at + Vector3.UP * rope_y, Vector3.ZERO, 8)
	var rope: Array[Vector3] = []
	for i: int in 11:
		var x: float = LINE_HALF_M * (i / 5.0 - 1.0)
		rope.append(Vector3(x, _line_y(x, rope_y, sag), 0))
	kit.tube(rope, 0.018, GroundfallProps.ROPE, 4)


static func clothes_line(line: Node3D, tints: Array[Color]) -> void:
	RoundKit.node(line, "Line", "camp_line", _poles.bind(1.9, 1.8, 0.07))
	for i: int in 4:  # Shirts, at last. Nobody sleeps in these.
		var x: float = i * 0.68 - 1.02
		RoundKit.node(line, "Shirt%d" % (i + 1), "camp_shirt_%d_%s" % [i % 3, tints[i % 3].to_html(false)], _shirt.bind(tints[i % 3].lightened(SHADE_LIFT), i % 3),
			Vector3(x, _line_y(x, 1.8, 0.07), 0), Vector3(0, 0, [2.0, -1.5, 1.2, -0.6][i]))


## A shirt pegged by its shoulders: a loose body that fills with air, and sleeves that hang.
static func _shirt(kit: RoundKit, tint: Color, style: int) -> void:
	var long: float = [0.6, 0.66, 0.54][style]
	const AROUND: int = 14
	# Down (0 to 1), half as wide, half as deep.
	const SHAPE: Array[Vector3] = [Vector3(0.0, 0.1, 0.03), Vector3(0.05, 0.19, 0.045), Vector3(0.2, 0.215, 0.062), Vector3(0.36, 0.205, 0.066),
		Vector3(0.52, 0.205, 0.07), Vector3(0.8, 0.22, 0.075), Vector3(1.0, 0.235, 0.08), Vector3(0.97, 0.21, 0.06), Vector3(0.8, 0.0, 0.0)]
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in SHAPE:
		var row := PackedVector3Array()
		for j: int in AROUND:
			var turn: float = TAU * j / AROUND
			var x: float = cos(turn) * step.y
			var fold: float = step.x * (0.028 * sin(x * 24.0 + style * 2.0) + 0.05)  # A little wind.
			row.append(Vector3(x, -0.03 - step.x * long - 0.02 * step.x * cos(x * 13.0), sin(turn) * step.z + fold))
		rows.append(row)
	var band: Color = CREAM if style != 0 else MUSTARD
	kit.skin(rows, [tint, tint, tint, band, tint, tint, tint.darkened(0.35), tint.darkened(0.45)])
	for side: float in [-1.0, 1.0]:
		var sleeve: Array[PackedVector3Array] = []
		const ARM: Array[Vector4] = [Vector4(0.12, -0.08, 0.02, 0.0), Vector4(0.17, -0.09, 0.055, 0.0), Vector4(0.235, -0.15, 0.06, 0.01), Vector4(0.262, -0.28, 0.06, 0.02),
			Vector4(0.265, -0.31, 0.064, 0.022), Vector4(0.268, -0.35, 0.06, 0.025), Vector4(0.268, -0.33, 0.0, 0.025)]  # Out, up, how thick, how far blown.
		for i: int in ARM.size():
			var way: Vector4 = ARM[mini(i + 1, 5)] - ARM[maxi(mini(i, 5) - 1, 0)]
			var across: Vector2 = Vector2(-way.y, way.x).normalized()
			var row := PackedVector3Array()
			for j: int in 6:
				var turn: float = TAU * j / 6.0
				row.append(Vector3(side * (ARM[i].x + across.x * cos(turn) * ARM[i].z), ARM[i].y + across.y * cos(turn) * ARM[i].z, sin(turn) * ARM[i].z * 0.7 + ARM[i].w))
			sleeve.append(row)
		kit.skin(sleeve, [tint, tint, tint, band, band, tint.darkened(0.45)])
		kit.ball(Vector3(0.05, 0.16, 0.1), WOOD, Vector3(side * 0.13, -0.015, 0), Vector3.ZERO, 6)
	kit.ring(0.085, 0.022, band, Vector3(0, -0.035, 0), Vector3.ZERO, 10, RoundKit.MATTE, 0.8)
	if style == 1:
		for i: int in 3:
			kit.ball(Vector3(0.04, 0.04, 0.02), MUSTARD, Vector3(0, -0.13 - i * 0.15, -0.06 + 0.02 * i), Vector3.ZERO, 6)
	else:
		_slab(kit, PackedVector2Array([Vector2(-0.055, 0.05), Vector2(-0.055, -0.03), Vector2(0, -0.06), Vector2(0.055, -0.03), Vector2(0.055, 0.05)]), 0.03, band.lerp(tint, 0.25), Vector3(0.09, -0.15, -0.05))


## Seven pennants on a rope.
static func flags(piece: Node3D, tints: Array[Color]) -> void:
	RoundKit.node(piece, "Flags", "camp_flags_" + str(tints), func(kit: RoundKit) -> void:
		_poles(kit, 2.2, 2.1, 0.1)
		for n: int in 7:
			var at_x: float = n * 0.4 - 1.2
			var top: float = _line_y(at_x, 2.1, 0.1)
			var rows: Array[PackedVector3Array] = []
			for i: int in 5:
				var down: float = i / 4.0
				var row := PackedVector3Array()
				for j: int in 5:
					var x: float = (j / 2.0 - 1.0) * 0.155 * sqrt(1.0 - down * 0.93)
					row.append(Vector3(at_x + x, top + 0.01 - down * 0.33, 0.045 * down * sin(n * 1.7 + x * 16.0 + down * 2.0)))
				rows.append(row)
			var tint: Color = tints[n % 3].lightened(SHADE_LIFT)
			kit.cloth(rows, func(i: int, _j: int) -> Color: return CREAM if i == 0 else tint))


# ------------------------------------------------------------------ small things

## Four beans planted with care, roots up. `top` is the planter's rim.
static func beans(piece: Node3D, top: float) -> void:
	RoundKit.node(piece, "Beans", "camp_beans_%.3f" % top, func(kit: RoundKit) -> void:
		const ROOT := Color("#f2dcc0")
		for i: int in 4:
			var foot := Vector3(i * 0.4 - 0.6, top - 0.08, 0.0)
			var lean: float = [-0.07, 0.05, -0.03, 0.08][i]
			var high: float = [0.36, 0.44, 0.38, 0.46][i]
			var head: Vector3 = foot + Vector3(lean, high, 0)
			kit.tube(RoundKit.curve([foot, foot + Vector3(-lean * 0.6, high * 0.5, 0), head] as Array[Vector3], 3), 0.034, GroundfallCamp.PEA, 6)
			kit.ball(Vector3(0.13, 0.15, 0.13), ROOT, head + Vector3.UP * 0.02, Vector3.ZERO, 6)
			for r: int in 4:
				var turn: float = TAU * r / 4.0 + i
				var out := Vector3(cos(turn), 0, sin(turn))
				kit.tube([head + out * 0.03 + Vector3.UP * 0.05, head + out * 0.12 + Vector3.UP * 0.13, head + out * 0.17 + Vector3.UP * 0.23] as Array[Vector3], 0.02, ROOT, 5, 0.4)
			for side: float in [-1.0, 1.0]:  # The leaves went in first.
				kit.leaf(0.17, 0.11, GroundfallCamp.PEA, foot + Vector3(side * 0.02, 0.07, -0.05), Vector3(0, side * 60, 0)))


## The set the ring calls on, hung on the mast by two arms. Its middle is the node's own place.
static func radio_set(parent: Node3D, at: Vector3, tint: Color) -> void:
	var body: MeshInstance3D = RoundKit.node(parent, "RadioSet", "camp_radio_" + tint.to_html(false), func(kit: RoundKit) -> void:
		kit.box(Vector3(0.6, 0.4, 0.3), tint, Vector3.ZERO, Vector3.ZERO, 0.07, 0.06)
		kit.box(Vector3(0.52, 0.32, 0.03), CREAM, Vector3(0, 0, -0.147), Vector3.ZERO, 0.014, 0.012)
		kit.box(Vector3(0.19, 0.075, 0.02), GroundfallProps.WARM, Vector3(0.13, 0.075, -0.162), Vector3.ZERO, 0.008, 0.006)
		kit.rod(Vector3(0.16, 0.045, -0.171), Vector3(0.16, 0.105, -0.171), 0.007, GroundfallProps.TERRACOTTA, 4)
		for x: float in [0.07, 0.19] as Array[float]:
			kit.can(0.045, 0.036, 0.05, MUSTARD, Vector3(x, -0.07, -0.155), Vector3(-90, 0, 0), 8, 0.012)
		kit.tube(RoundKit.curve([Vector3(-0.2, 0.18, 0), Vector3(-0.17, 0.28, 0), Vector3(0.17, 0.28, 0), Vector3(0.2, 0.18, 0)] as Array[Vector3], 3), 0.022, WOOD, 6)
		kit.rod(Vector3(0.24, 0.18, 0.08), Vector3(0.36, 0.56, 0.08), 0.012, GroundfallProps.STEEL, 6)
		kit.ball(Vector3.ONE * 0.06, GroundfallProps.TERRACOTTA, Vector3(0.36, 0.57, 0.08), Vector3.ZERO, 8)
		for x: float in [-0.12, 0.12] as Array[float]:
			kit.rod(Vector3(x, -0.05, 0.13), Vector3(x * 0.6, -0.05, 0.3), 0.022, GroundfallProps.STEEL_DARK, 6), at)
	RoundKit.node(body, "Speaker", "camp_speaker", func(kit: RoundKit) -> void:
		kit.ball(Vector3(0.22, 0.22, 0.03), GroundfallCamp.HATCH_DARK, Vector3(0, 0, 0.02), Vector3.ZERO, 8)
		kit.ring(0.11, 0.017, MUSTARD, Vector3(0, 0, 0.015), Vector3(90, 0, 0), 16)
		for i: int in 3:
			var y: float = (i - 1) * 0.055
			var half: float = sqrt(0.011 - y * y)
			kit.rod(Vector3(-half, y, 0.008), Vector3(half, y, 0.008), 0.01, GroundfallProps.STEEL, 5), Vector3(-0.14, 0, -0.19))
