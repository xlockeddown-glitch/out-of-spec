extends RefCounted
## Fixed fittings in the Airing Cupboard and B Shift. Keep moving parts on their own pivots.

const FRONT := Vector3(90, 0, 0)
const MILK := Color("#fff1d3")
const FLAX := Color("#e6bc88")
const CLAY := Color("#ce7954")
const CHESTNUT := Color("#955337")
const BARK := Color("#623b35")
const PLUM := Color("#875977")
const INK := Color("#453044")
const SAGE := Color("#8faf75")
const PINE := Color("#4e7054")
const SLATE := Color("#61708a")
const SHALE := Color("#9fa6b3")
## Deeper than the cloth: the lamps hang close and wash the flags out.
const FLAGS: Array[Color] = [Color("#c4502a"), Color("#4c8a3f"), Color("#74408c"), MILK, Color("#3565a6")]
const CLOTH: Array[Color] = [CLAY, SAGE, PLUM, MILK, FLAX]


## The cords, their wall fittings and the broken lip of the roof share the old lines' one draw.
static func washing_lines(k: RoundKit, area: WalkArea, top: Vector3) -> void:
	for line: int in 3:
		var cord: Array[Vector3] = []
		for i: int in 13:
			var p: Vector3 = AiringCupboardProps._cord(line, i / 12.0)
			cord.append(p)
			if i == 0 or i == 12:
				_post(k, p)
			elif (i + line) % 4 == 0:
				_peg(k, p, line, i)
		k.tube(cord, 0.031, MILK, 4)
	_washing(k)
	_basket(k, Vector3(5.95, 0.34, 8.7))
	_vault(k, top)
	_limestone(k, area.cell_to_world(AiringCupboard.CELLS.breathing_gap))
	_sewing_shelf(k, area.cell_to_world(AiringCupboard.CELLS.pea_wall))


## Turned ends for the knots in CupboardTrim. Both sets of posts are in rock cells.
static func _post(k: RoundKit, at: Vector3) -> void:
	k.lathe([Vector2(0, -at.y), Vector2(0.11, -at.y), Vector2(0.15, -0.25),
			Vector2(0.083, -0.14), Vector2(0.082, 0.06), Vector2(0.175, 0.12),
			Vector2(0.15, 0.216), Vector2(0, 0.26)],
			[BARK, CHESTNUT, FLAX, CHESTNUT, BARK, CLAY, FLAX], at, Vector3.ZERO, 6)


## The jaws straddle the cord. Even at the deepest sag they finish above two meters.
static func _peg(k: RoundKit, at: Vector3, line: int, index: int) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, 14 + line * 5, 9 * (index % 3 - 1)))
	for side: int in [-1, 1]:
		k.rod(Vector3(0, -0.105, 0.041 * side), Vector3(0, 0.155, 0.077 * side),
				0.049, CLOTH[(line + index / 4) % 3], 4)
	k.rod(Vector3(-0.058, 0.055, 0), Vector3(0.058, 0.055, 0), 0.049, FLAX, 5)
	k.frame = Transform3D.IDENTITY


## A stone arch, from deep in the west wall over the rope's knot and down into the
## tall boulder. Two worn bands follow the bend.
static func _vault(k: RoundKit, top: Vector3) -> void:
	var crown: Vector3 = top + Vector3(-1.18, 0.35, -0.66)
	var path: Array[Vector3] = RoundKit.curve([
		Vector3(-15.9, 2.1, -3.2), Vector3(-14.5, 4.7, -3.0), Vector3(-11.2, 6.7, -2.4), crown,
		Vector3(-4.1, 5.5, -1.75), Vector3(-2.6, 3.6, -1.35), Vector3(-2.05, 1.3, -0.95),
	], 4)
	var stone: Array[PackedVector3Array] = []
	for i: int in path.size():
		var t: float = float(i) / (path.size() - 1)
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across: Vector3 = way.cross(Vector3.UP).normalized()
		var over: Vector3 = across.cross(way)
		var reach: float = 0.42 + 0.5 * pow(1.0 - t, 3) + 0.18 * pow(t, 4) + 0.05 * sin(15 * t)
		if i == 0 or i == path.size() - 1:
			reach = 0.0
		var row := PackedVector3Array()
		for j: int in 10:
			var a: float = TAU * j / 10
			row.append(path[i] + (over * cos(a) * 1.13 + across * sin(a)) * reach)
		stone.append(row)
	k.skin(stone, [SHALE, SHALE, FLAX, SLATE, INK, SLATE, SLATE, SLATE, SHALE, SHALE],
			true, RoundKit.MATTE, false, false, true)
	# The rope goes round the stone twice. A few fine roots trail beside it.
	for i: int in 2:
		var turn: Array[Vector3] = []
		for j: int in 13:
			var a: float = TAU * j / 12
			turn.append(crown + Vector3(0.09 * sin(a) + i * 0.15, 0.6 * cos(a), 0.55 * sin(a)))
		k.tube(turn, 0.085, FLAX, 6)
		var start: Vector3 = crown + Vector3(-1.0 + i * 1.9, -0.3, 0.3)
		k.tube([start, start + Vector3(0.05, -0.39, 0.13), start + Vector3(0.18, -0.7, 0.16),
				start + Vector3(0.13, -0.95 + 0.18 * i, 0.18)], 0.057, FLAX, 5, 0.24)


## Towels, a sheet and a blanket, pegged where the pairs of socks never hang.
static func _washing(k: RoundKit) -> void:
	for one: Array in [
		[1, 0.18, 0.052, 0.86, CLAY, MILK], [1, 0.31, 0.042, 0.7, SAGE, MILK],
		[1, 0.44, 0.058, 0.8, MILK, PLUM], [0, 0.35, 0.055, 0.76, PLUM, FLAX],
		[1, 0.575, 0.045, 0.74, FLAX, CLAY], [0, 0.49, 0.043, 0.68, CLAY, MILK],
	]:
		_towel(k, one[0], one[1], one[2], one[3], one[4], one[5])


## One cloth folded over its cord. The front falls further than the back, with a
## band above the hem, and the wind has got into the bottom edge.
static func _towel(k: RoundKit, line: int, middle: float, half: float, drop: float, tint: Color, band: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 11:
		var side: float = clampf((i - 5) / 4.0, -1, 1)
		var at: Vector3 = AiringCupboardProps._cord(line, middle + side * half)
		var blow: float = 0.07 * sin(side * 5.0 + middle * 40)
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(0.1, -1), Vector2(0.105, -0.86), Vector2(0.1, -0.7), Vector2(0.085, -0.35),
				Vector2(0.06, 0), Vector2(0, 0.075), Vector2(-0.06, 0), Vector2(-0.085, -0.35),
				Vector2(-0.1, -0.6), Vector2(-0.05, -0.6), Vector2(0, -0.12), Vector2(0.045, -1)]:
			var fall: float = p.y * drop if p.y < 0 else p.y
			var corner: float = 0.0 if absf(side) < 0.9 else 0.03 * p.y
			row.append(at + Vector3(0.3, 0, 0.95) * (p.x + blow * p.y * p.y * signf(p.x + 0.001))
					+ Vector3(0, fall - corner, 0))
		if i in [0, 10]:
			var heart := at + Vector3(0, -0.35 * drop, 0)
			row.fill(heart)
		rows.append(row)
	k.skin(rows, [tint, band, tint, tint, tint.lightened(0.08), tint.lightened(0.08), tint, tint, tint.darkened(0.12),
			tint.darkened(0.2), tint.darkened(0.2), tint], true, RoundKit.MATTE, false, false, true)
	for side: float in [-0.7, 0.7]:
		var at: Vector3 = AiringCupboardProps._cord(line, middle + side * half)
		k.box(Vector3(0.075, 0.24, 0.17), CHESTNUT if tint != CLAY else FLAX, at + Vector3(0, 0.02, 0), Vector3(0, 14, 0), 0.03)


## The rest of the load, on the low rocks right of the way in: a wicker basket with
## towels folded into it and one slipping over the side.
static func _basket(k: RoundKit, at: Vector3) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, 32, 0))
	k.lathe([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.56, 0.1), Vector2(0.6, 0.3), Vector2(0.65, 0.5),
			Vector2(0.7, 0.55), Vector2(0.66, 0.62), Vector2(0.58, 0.55), Vector2(0.52, 0.36), Vector2(0, 0.34)],
			[BARK, CHESTNUT, FLAX, CHESTNUT.lightened(0.12), FLAX, FLAX, MILK, CHESTNUT, BARK], Vector3.ZERO, Vector3.ZERO, 16)
	for i: int in 16:
		var a: float = TAU * i / 16
		k.rod(Vector3(cos(a) * 0.57, 0.05, sin(a) * 0.57), Vector3(cos(a) * 0.655, 0.52, sin(a) * 0.655), 0.034, BARK if i % 2 else CHESTNUT, 5)
	for side: int in [-1, 1]:
		k.tube(RoundKit.curve([Vector3(side * 0.63, 0.5, -0.2), Vector3(side * 0.83, 0.66, -0.13),
				Vector3(side * 0.83, 0.66, 0.13), Vector3(side * 0.63, 0.5, 0.2)], 3), 0.045, CHESTNUT, 6)
	var heap: Array[Array] = [[Vector3(-0.17, 0.52, -0.13), 12, CLAY], [Vector3(0.2, 0.52, 0.12), -20, SAGE],
			[Vector3(-0.08, 0.66, 0.1), 38, MILK], [Vector3(0.1, 0.78, -0.03), -8, PLUM]]
	for one: Array in heap:
		k.box(Vector3(0.62, 0.17, 0.44), one[2], one[0], Vector3(0, one[1], 0), 0.12, 0.07)
		k.box(Vector3(0.64, 0.035, 0.45), (one[2] as Color).lightened(0.3), one[0], Vector3(0, one[1], 0), 0.12, 0.012)
	k.tube(RoundKit.curve([Vector3(0.1, 0.6, 0.42), Vector3(0.12, 0.71, 0.62), Vector3(0.14, 0.6, 0.77),
			Vector3(0.15, 0.32, 0.75)], 3), 0.1, FLAX, 8)
	k.frame = Transform3D.IDENTITY


## Five fluted surrounds, all alike so the loose thread still gives away the breathing gap.
## One rail carries the plate without singling out any gap before the reading.
static func _limestone(k: RoundKit, at: Vector3) -> void:
	for i: int in 5:
		var x: float = at.x + (i - 2) * 0.92
		var tall: float = 2.03 + 0.16 * sin(i * 2.1)
		for side: int in [-1, 1]:
			var foot := Vector3(x + side * 0.3, 0, at.z - 1.29)
			k.lathe([Vector2.ZERO, Vector2(0.22, 0), Vector2(0.28, tall * 0.7),
					Vector2(0.26, tall * 0.78), Vector2(0.21, tall * 0.91), Vector2(0, tall)],
					[INK, SLATE, FLAX, SHALE, MILK], foot, Vector3.ZERO, 6)
		k.ball(Vector3(0.96, 0.42, 0.52), SHALE, Vector3(x, tall, at.z - 1.27), Vector3.ZERO, 6)
	for side: int in [-1, 1]:
		var pin: Vector3 = at + Vector3(side * 2.14, 1.93, -1.29)
		k.tube([pin, pin + Vector3(0, 0.22, 0.26), pin + Vector3(0, 0.22, 0.7)], 0.068, CHESTNUT, 5)
	k.rod(at + Vector3(-2.19, 2.15, -0.59), at + Vector3(2.19, 2.15, -0.59), 0.067, CHESTNUT, 5)


## Spare twine above Posy's five hooks. A folded striped cloth and two wound bobbins.
static func _sewing_shelf(k: RoundKit, wall: Vector3) -> void:
	k.frame = RoundKit.pose(wall + Vector3(0, 2.45, -0.87))
	k.box(Vector3(4.12, 0.19, 0.73), CHESTNUT, Vector3.ZERO, Vector3.ZERO, 0.11, 0.065)
	k.rod(Vector3(-1.87, 0.024, 0.353), Vector3(1.87, 0.024, 0.353), 0.045, FLAX, 5)
	for side: int in [-1, 1]:
		k.tube([Vector3(side * 1.63, -0.36, -0.29), Vector3(side * 1.63, -0.24, -0.06),
				Vector3(side * 1.63, -0.065, 0.24)], 0.092, BARK, 5)
	for i: int in 2:
		var at := Vector3(-1.57 + i * 0.51, 0.089, 0.088)
		var yarn: Color = PLUM if i == 0 else SAGE
		k.lathe([Vector2.ZERO, Vector2(0.206, 0), Vector2(0.23, 0.074),
				Vector2(0.167, 0.09), Vector2(0.19, 0.22), Vector2(0.167, 0.37),
				Vector2(0.224, 0.38), Vector2(0.22, 0.445), Vector2(0.075, 0.46), Vector2(0, 0.45)],
				[BARK, FLAX, CHESTNUT, yarn, yarn.lightened(0.15), CHESTNUT, FLAX, MILK, BARK],
				at, Vector3.ZERO, 8)
		# Keep each wrap partly embedded across the flat front of the octagon.
		for j: int in 3:
			k.rod(at + Vector3(-0.065, 0.134 + j * 0.077, 0.172),
					at + Vector3(0.065, 0.184 + j * 0.077, 0.172), 0.028, yarn.lightened(0.24), 4)
	for fold: int in 3:
		_fold(k, fold)
	k.frame = Transform3D.IDENTITY


## Compress each fold at the ends. A rounded return at the front catches the light.
static func _fold(k: RoundKit, fold: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var mid := Vector3(1.16 + 0.036 * fold, 0.17 + fold * 0.15, 0.076)
	for step: Vector2 in [Vector2(-1, 0), Vector2(-0.98, 0.8), Vector2(-0.79, 1),
			Vector2(0.82, 1), Vector2(0.98, 0.81), Vector2(1, 0)]:
		var row := PackedVector3Array()
		for j: int in 8:
			var a: float = TAU * j / 8
			var end: float = step.x * (0.55 - 0.034 * fold)
			row.append(mid + Vector3(end, 0.086 * cos(a) * step.y, 0.281 * sin(a) * step.y + end * (fold - 1) * 0.08))
		rows.append(row)
	var tint: Color = MILK if fold == 1 else CLAY
	k.skin(rows, [tint.lightened(0.13), tint, tint, tint.darkened(0.21), tint.darkened(0.21), tint, tint, tint],
			true, RoundKit.MATTE, false, false, true)


## Wendell's rack keeps a 4.6 by 2.3 meter field inside a 12 cm frame. The click
## starts 10 cm in front of the origin. Even the rolled lips stop short of it.
static func cards(parent: Node3D, years: int, crew: int, at: Vector3) -> void:
	RoundKit.node(parent, "Cards", "shift_cards_%d_%d" % [years, crew], _rack.bind(years, crew), at)


static func _rack(k: RoundKit, years: int, crew: int) -> void:
	k.box(Vector3(4.84, 0.088, 2.54), PINE, Vector3(0, 0, -0.048), FRONT, 0.116, 0.032)
	k.box(Vector3(4.64, 0.038, 2.34), INK, Vector3(0, 0, -0.006), FRONT, 0.06, 0.015)
	# One big card to every nine, so each still reads as a card from across the room.
	years = ceili(years / 3.0)
	crew = ceili(crew / 3.0)
	var step := Vector2(4.6 / years, 2.3 / crew)
	for row: int in crew:
		var y: float = 1.15 - step.y * (row + 0.5)
		for i: int in years:
			var old: float = float(i) / maxi(years - 1, 1)
			var lift: float = 0.006 * ((i * 7 + row * 5) % 3 - 1)
			var at := Vector3(step.x * (i + 0.5) - 2.3, y + lift, 0)
			_ticket(k, at, step, FLAX.lerp(MILK, old))
		var rail := Vector3(2.33, y - step.y * 0.39, 0.054)
		k.rod(Vector3(-rail.x, rail.y, rail.z), rail, 0.036, SAGE if row % 2 else PINE, 8)
	for side: int in [-1, 1]:
		var x: float = 2.352 * side
		k.rod(Vector3(x, -1.14, -0.007), Vector3(x, 1.14, -0.007), 0.061, CHESTNUT)
		for end: int in [-1, 1]:
			k.lathe([Vector2(0, -0.1), Vector2(0.054, -0.095), Vector2(0.054, -0.043), Vector2(0, -0.043)],
					[BARK], Vector3(x, end * 1.18, 0), FRONT, 8)
			k.ball(Vector3(0.11, 0.11, 0.15), FLAX, Vector3(x, end * 1.18, -0.012), Vector3.ZERO, 7)


## A clipped corner and one punch up top. No one has clocked off yet.
static func _ticket(k: RoundKit, at: Vector3, step: Vector2, paper: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for level: int in 4:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(-0.39, -0.43), Vector2(0.39, -0.43), Vector2(0.39, 0.19),
				Vector2(0.18, 0.41), Vector2(-0.39, 0.41)]:
			var p: Vector2 = corner * step if level in [1, 2] else Vector2.ZERO
			row.append(at + Vector3(p.x, p.y, 0.031 + p.y * 0.16 + (0.019 if level >= 2 else 0.0)))
		rows.append(row)
	k.skin(rows, [CHESTNUT, paper.darkened(0.22), paper], true, RoundKit.MATTE, false, false, false, true)
	k.can(0.028, 0.024, 0.016, BARK, at + Vector3(-0.2 * step.x, 0.24 * step.y, 0.05 + 0.038 * step.y), FRONT, 7, 0.0)
	for line: int in 2:
		var y: float = (0.02 - line * 0.18) * step.y
		k.square_box(Vector3(step.x * (0.5 - line * 0.14), 0.022, 0.012), CLAY if line == 0 else SHALE,
				at + Vector3(-0.06 * step.x * line, y, 0.053 + y * 0.16))


## The maintenance tunnel narrows in three steps. Each inner arch sits farther back.
static func tunnel(k: RoundKit) -> void:
	var shadows: Array[Color] = [BARK, INK, BShiftProps.DARK]
	for layer: int in 3:
		var wide: float = 1.04 - layer * 0.25
		var up: float = 0.96 - layer * 0.12
		var z: float = 0.081 + layer * 0.016
		var outline: Array[Vector3] = BShiftProps._arch(wide, up, z)
		var rows: Array[PackedVector3Array] = []
		for level: int in 4:
			var row := PackedVector3Array()
			for p: Vector3 in outline:
				var point: Vector3 = p if level in [1, 2] else Vector3(0, up, z)
				point.y = maxf(point.y, 0.023 + layer * 0.01)
				point.z += -0.024 if level < 2 else 0.0
				row.append(point)
			rows.append(row)
		k.skin(rows, [shadows[layer]], true, RoundKit.MATTE, false, false, false, true)
		var depth: float = 0.163 - layer * 0.037
		var rail: Array[Vector3] = BShiftProps._arch(wide, up, depth)
		if layer == 0:
			rail[0].y = 0.08
			rail[-1].y = 0.08
			rail[0].z = 0.115
			rail[-1].z = 0.115
		k.tube(rail, 0.103 if layer == 0 else 0.041, MILK if layer == 0 else FLAX.darkened(layer * 0.23), 9)
	# The sleepers shrink with the rails.
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.42, 0.05, 0.145), Vector3(side * 0.12, 0.5, 0.128), 0.019, SHALE, 6)
		k.box(Vector3(0.32, 0.26, 0.217), PINE, Vector3(side * 1.04, 0.14, 0.119), Vector3.ZERO, 0.076)
	for i: int in 5:
		var span: float = 0.136 + 0.071 * i
		var y: float = 0.475 - 0.1 * i
		k.rod(Vector3(-span, y, 0.119), Vector3(span, y, 0.119), 0.015, CHESTNUT, 5)
	for i: int in 7:
		var way: float = PI * i / 6
		var p := Vector3(1.04 * cos(way), 0.96 + 1.04 * sin(way), 0.239)
		k.can(0.078, 0.064, 0.063, CLAY, p, FRONT, 8)
		k.ball(Vector3(0.062, 0.062, 0.04), FLAX, p + Vector3.BACK * 0.062, Vector3.ZERO, 7)
	k.rod(Vector3(0, 1.1, 0.128), Vector3(0, 1.27, 0.128), 0.025, CHESTNUT)
	k.ball(Vector3(0.16, 0.16, 0.063), BShiftProps.WARM, Vector3(0, 1.1, 0.132), Vector3.ZERO, 10, RoundKit.GLOW)


## A deep enamel sign hung from the lintel. Leave both lines of type at z + 0.07 clear.
static func duty_board(k: RoundKit) -> void:
	k.box(Vector3(2.5, 0.14, 0.66), FLAX, Vector3(0, 0, -0.05), FRONT, 0.21, 0.05)
	k.box(Vector3(2.39, 0.088, 0.573), PINE, Vector3(0, 0, 0.007), FRONT, 0.18, 0.036)
	for side: int in [-1, 1]:
		var x: float = side * 0.98
		k.tube([Vector3(x, 0.22, -0.072), Vector3(x, 0.43, -0.065),
				Vector3(x, 0.61, 0.145)], 0.053, CHESTNUT, 7)
		k.ball(Vector3(0.074, 0.074, 0.047), MILK, Vector3(x, 0, 0.042), Vector3.ZERO, 8)


## A second coat of enamel on the little card above the urn.
static func tea_board(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, 90, 0))
	k.box(Vector3(1.2, 0.056, 0.34), CLAY, Vector3(0, 0, -0.017), FRONT, 0.11, 0.02)
	k.box(Vector3(1.127, 0.036, 0.27), MILK, Vector3(0, 0, 0.01), FRONT, 0.091, 0.016)
	for side: int in [-1, 1]:
		var x: float = side * 0.48
		k.ball(Vector3(0.049, 0.049, 0.027), CHESTNUT, Vector3(x, 0, 0.02), Vector3.ZERO, 6)
		k.tube([Vector3(x, 0.1, -0.015), Vector3(x, 0.42, 0.017),
				Vector3(x, 1.07, 0.15)], 0.024, BARK)
	k.frame = Transform3D.IDENTITY


## A lintel tied into the bent ends of the cream ribs. The shelf hangs from it, clear
## of all sixteen name plates, even before Wendell hangs the two clocks.
static func shelf(k: RoundKit, ribs: Array[float]) -> void:
	var left := Vector3(-8.8, 3.39, 0.51)
	var right := Vector3(ribs[-1], 3.39, 0.51)
	k.rod(left, right, 0.112, CHESTNUT, 10)
	k.rod(left + Vector3(0.016, 0.068, 0.059), right + Vector3(-0.016, 0.068, 0.059), 0.056, FLAX, 8)
	for x: float in ribs:
		k.rod(Vector3(x, 3.39, 0.38), Vector3(x, 3.39, 0.65), 0.158, PINE, 10)
		k.ball(Vector3(0.13, 0.13, 0.07), MILK, Vector3(x, 3.39, 0.649), Vector3.ZERO, 8)
	k.rod(left, Vector3(-8.8, 3.12, 0.51), 0.085, PINE)
	for x: float in [5.41, 8.39]:
		k.rod(Vector3(x, 2.132, 0.5), Vector3(x, 3.39, 0.5), 0.048, BARK, 7)
	k.box(Vector3(3.32, 0.139, 0.554), CHESTNUT, Vector3(6.9, 2.136, 0.298), Vector3.ZERO, 0.09)
	k.rod(Vector3(5.32, 2.158, 0.569), Vector3(8.48, 2.158, 0.569), 0.032, FLAX)
	for i: int in 2:
		_peaches(k, Vector3(5.8 + i * 0.43, 2.2, 0.32), i)
	# Saved for the relief since the first year. The towel is folded over the front edge.
	for i: int in 3:
		k.box(Vector3(0.8 - 0.055 * i, 0.128, 0.465), MILK if i != 1 else SAGE,
				Vector3(7.81 - i * 0.017, 2.265 + 0.115 * i, 0.333), Vector3(0, -3 + i, 0), 0.093, 0.056)
	for i: int in 5:
		k.rod(Vector3(7.49 + i * 0.113, 2.49, 0.565), Vector3(7.55 + i * 0.113, 2.49, 0.566), 0.012, PINE, 5)
	# The spare mug, its hanging loop and the hook Wendell has been thinking about.
	k.frame = RoundKit.pose(Vector3(6.93, 2.26, 0.324))
	k.lathe([Vector2.ZERO, Vector2(0.142, 0), Vector2(0.183, 0.046), Vector2(0.203, 0.28),
			Vector2(0.212, 0.339), Vector2(0.19, 0.37), Vector2(0.166, 0.349), Vector2(0.14, 0.084),
			Vector2(0, 0.075)], [PINE, SAGE, SAGE, FLAX, MILK, MILK, PINE, PINE])
	k.ring(0.11, 0.031, SAGE, Vector3(0.225, 0.2, 0), FRONT, 12)
	k.tube([Vector3(0.26, 1.13, 0.185), Vector3(0.26, 0.67, 0.181), Vector3(0.26, 0.39, -0.073),
			Vector3(0.26, 0.282, -0.051), Vector3(0.26, 0.268, 0.022), Vector3(0.26, 0.36, 0.081)],
			0.02, FLAX, 7)
	k.frame = Transform3D.IDENTITY


## Two tins from the year nine shipment, with a raised peach and leaf.
static func _peaches(k: RoundKit, at: Vector3, i: int) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, 24 - 17 * i, 0))
	k.lathe([Vector2.ZERO, Vector2(0.18, 0), Vector2(0.2, 0.022), Vector2(0.185, 0.064),
			Vector2(0.185, 0.396), Vector2(0.204, 0.43), Vector2(0.189, 0.46), Vector2(0.164, 0.442),
			Vector2(0, 0.442)], [INK, SLATE, SHALE, MILK, SLATE, SHALE, MILK, SHALE], Vector3.ZERO, Vector3.ZERO, 12)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.142, 0.172, 0.066), CLAY.lightened(0.07 * side), Vector3(side * 0.039, 0.2, 0.18),
				Vector3(0, 0, -side * 23), 8)
	k.ball(Vector3(0.114, 0.062, 0.055), PINE, Vector3(0.034, 0.311, 0.18), Vector3(0, 0, 29), 8)
	k.frame = Transform3D.IDENTITY


## Wendell strung up one flag for each birthday. Sleeves follow the cord, with a
## folded hem above each tip. The two ends and the high point tie to the lintel.
static func bunting(k: RoundKit) -> void:
	var cord: Array[Vector3] = []
	for i: int in 25:
		var tip := Vector3(-8.4 + 0.7 * i, 4.08 - 0.2 * absf(sin(i * PI / 12)), -3.35)
		cord.append(tip)
		if i % 12 == 0:
			k.frame = Transform3D.IDENTITY
			k.tube([tip + Vector3(0, -0.63, -0.19), tip + Vector3(0, -0.14, -0.1), tip], 0.048, BARK)
			k.ball(Vector3(0.18, 0.2, 0.16), FLAX, tip + Vector3.UP * 0.06, Vector3.ZERO, 8)
		k.frame = RoundKit.pose(tip, Vector3(0, cos(i) * 4, -8 * cos(i * PI / 12) * signf(sin((i + 0.1) * PI / 12)))).scaled_local(Vector3.ONE * 1.18)
		_flag(k, FLAGS[i % FLAGS.size()], i)
	k.frame = Transform3D.IDENTITY
	k.tube(cord, 0.018, MILK)


static func _flag(k: RoundKit, tint: Color, i: int) -> void:
	var fabric: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0), Vector2(0.23, 0), Vector2(0.212, 0.074), Vector2(0.121, 0.235),
			Vector2(0.09, 0.28), Vector2(0.055, 0.34), Vector2(0, 0.384)]:
		var ring := PackedVector3Array()
		for j: int in 8:
			var a: float = TAU * j / 8
			var z: float = sin(a) * 0.115 * step.x + 0.04 * cos(a * 2) * step.x
			ring.append(Vector3(step.x * cos(a) + step.y * 0.077 * sin(i), -step.y, z + step.y * step.y * 0.41))
		fabric.append(ring)
	k.skin(fabric, [BARK, tint.darkened(0.14), tint, MILK if tint != MILK else CLAY, tint, tint])
	k.rod(Vector3(-0.23, 0, 0), Vector3(0.23, 0, 0), 0.034, tint.lightened(0.14), 7)
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.151, -0.03, 0.024), Vector3(side * 0.151, 0.03, 0.024), 0.011, MILK, 5)


## The two time bases share a case. The clock face, raised markers, hands and
## central rivet occupy successive planes along +Z.
static func clock(k: RoundKit) -> void:
	k.rod(Vector3(0, 0.24, -0.047), Vector3(0, 0.57, -0.04), 0.069, CHESTNUT)
	k.lathe([Vector2(0, -0.115), Vector2(0.34, -0.115), Vector2(0.406, -0.064),
			Vector2(0.423, 0.021), Vector2(0.418, 0.078), Vector2(0.387, 0.113),
			Vector2(0.355, 0.113), Vector2(0.341, 0.078), Vector2(0, 0.078)],
			[BARK, CHESTNUT, CLAY, CHESTNUT, FLAX, MILK, CHESTNUT, MILK], Vector3.ZERO, FRONT, 28)
	for i: int in 12:
		var a: float = TAU * i / 12
		var along := Vector3(sin(a), cos(a), 0)
		var major: bool = i % 3 == 0
		var tick: Vector3 = along * 0.317 + Vector3.BACK * 0.081
		k.rod(tick, tick - along * (0.055 if major else 0.024), 0.019 if major else 0.013, BARK, 7)
	k.can(0.039, 0.035, 0.15, CHESTNUT, Vector3.BACK * 0.069, FRONT, 10)
	k.ball(Vector3(0.101, 0.101, 0.065), FLAX, Vector3.BACK * 0.217, Vector3.ZERO, 10)
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.19, -0.3, 0.052), Vector3(side * 0.19, -0.46, 0.056), 0.027, FLAX)
	k.box(Vector3(1.08, 0.092, 0.23), PINE, Vector3(0, -0.52, 0.07), FRONT, 0.094, 0.031)


static func hand(k: RoundKit, index: int) -> void:
	var z: float = -0.016 if index == 0 else 0.041
	var end := Vector3(0, 0.19 + index * 0.11, z)
	var tint: Color = INK if index == 0 else CHESTNUT
	k.tube([Vector3(0, -0.059, z), Vector3(0, 0.047, z), end], 0.025 - index * 0.006, tint, 8, 0.51)
	k.ball(Vector3(0.051 - index * 0.013, 0.068, 0.03), tint, end, Vector3.ZERO, 8)


## The lunch tin is tucked in behind the stair click. A turnip on the lid and
## sixteen little dents around the rim, one for each share of the sandwich.
static func lunch(k: RoundKit) -> void:
	k.box(Vector3(0.409, 0.175, 0.257), PINE, Vector3(0, -0.018, -0.048), Vector3.ZERO, 0.076, 0.039)
	k.box(Vector3(0.426, 0.043, 0.271), MILK, Vector3(0, 0.047, -0.048), Vector3.ZERO, 0.079, 0.017)
	k.box(Vector3(0.423, 0.057, 0.27), SAGE, Vector3(0, 0.079, -0.048), Vector3.ZERO, 0.078, 0.024)
	for side: int in [-1, 1]:
		for i: int in 8:
			k.ball(Vector3(0.019, 0.018, 0.012), CLAY, Vector3(-0.137 + i * 0.039, 0.047, -0.048 + side * 0.135), Vector3.ZERO, 6)
	k.box(Vector3(0.082, 0.027, 0.114), CHESTNUT, Vector3(0, 0.032, 0.086), FRONT, 0.026, 0.009)
	k.ball(Vector3(0.044, 0.037, 0.022), FLAX, Vector3(0, 0.014, 0.1), Vector3.ZERO, 7)
	k.ball(Vector3(0.081, 0.028, 0.077), MILK, Vector3(0.143, 0.108, -0.035), Vector3.ZERO, 8)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.032, 0.021, 0.049), PINE, Vector3(0.143 + side * 0.016, 0.111, -0.083), Vector3(0, -side * 28, 0), 7)


static func handle(k: RoundKit) -> void:
	k.tube([Vector3(-0.085, -0.041, 0), Vector3(-0.08, 0.016, 0), Vector3(-0.05, 0.043, 0),
			Vector3(0.05, 0.043, 0), Vector3(0.08, 0.016, 0), Vector3(0.085, -0.041, 0)], 0.016, BARK, 8)
	k.rod(Vector3(-0.047, 0.043, 0), Vector3(0.047, 0.043, 0), 0.022, CLAY)


## All six gifts fit between the two cups. Keep the front row behind z + 0.2
## where the click for the Deep Lockers begins.
static func gifts(k: RoundKit) -> void:
	k.box(Vector3(0.18, 0.166, 0.16), SLATE, Vector3(-0.31, 0.081, 0.07), Vector3.ZERO, 0.037)
	k.box(Vector3(0.187, 0.042, 0.166), SHALE, Vector3(-0.31, 0.15, 0.07), Vector3.ZERO, 0.036)
	k.box(Vector3(0.028, 0.177, 0.175), MILK, Vector3(-0.31, 0.087, 0.07))
	for side: int in [-1, 1]:
		k.ring(0.029, 0.01, MILK, Vector3(-0.31 + side * 0.028, 0.198, 0.07), FRONT, 9)
	k.lathe([Vector2.ZERO, Vector2(0.066, 0), Vector2(0.07, 0.028), Vector2(0.048, 0.04),
			Vector2(0.056, 0.137), Vector2(0.072, 0.153), Vector2(0.063, 0.173), Vector2(0, 0.173)],
			[PINE, SAGE, PINE, SAGE, MILK, PINE, SAGE], Vector3(-0.145, -0.002, 0.122), Vector3.ZERO, 10)
	k.ball(Vector3.ONE * 0.151, FLAX, Vector3(0.157, 0.075, 0.104), Vector3.ZERO, 10)
	k.ring(0.071, 0.01, MILK, Vector3(0.157, 0.075, 0.104), Vector3(32, 0, -15), 10)
	k.lathe([Vector2.ZERO, Vector2(0.079, 0), Vector2(0.086, 0.031), Vector2(0.067, 0.046),
			Vector2(0.037, 0.143), Vector2(0.026, 0.177), Vector2(0, 0.237)],
			[CHESTNUT, MILK, MILK, CLAY, MILK, CLAY], Vector3(0.323, -0.002, 0.099), Vector3.ZERO, 12)
	k.ball(Vector3.ONE * 0.068, MILK, Vector3(0.323, 0.233, 0.099), Vector3.ZERO, 8)
	k.box(Vector3(0.18, 0.043, 0.25), PLUM, Vector3(0, 0.02, -0.22))
	k.box(Vector3(0.166, 0.024, 0.233), MILK, Vector3(0.011, 0.019, -0.22))
	k.rod(Vector3(-0.04, 0.045, -0.22), Vector3(0.041, 0.045, -0.22), 0.01, FLAX)
	_bird(k)


## Eight of Juniper's nine questions are about birds. Her little carved one
## stands on two splayed feet and has a tuft, scalloped wings and inlaid eyes.
static func _bird(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3(0, 0, -0.008), Vector3(0, 19, 0))
	for side: int in [-1, 1]:
		k.ball(Vector3(0.074, 0.056, 0.116), CHESTNUT, Vector3(side * 0.044, 0.027, 0.025), Vector3(0, side * 14, 0), 8)
	k.lathe([Vector2(0, 0.027), Vector2(0.087, 0.044), Vector2(0.119, 0.095),
			Vector2(0.117, 0.146), Vector2(0.079, 0.213), Vector2(0, 0.23)],
			[CHESTNUT, CLAY, FLAX, FLAX, CHESTNUT], Vector3.ZERO, Vector3.ZERO, 14)
	k.ball(Vector3(0.139, 0.154, 0.066), MILK, Vector3(0, 0.128, 0.091))
	k.ball(Vector3(0.286, 0.255, 0.256), FLAX, Vector3(0, 0.269, 0.024), Vector3.ZERO, 16)
	for side: int in [-1, 1]:
		for j: int in 3:
			k.ball(Vector3(0.065, 0.102 - j * 0.011, 0.072), CLAY.lightened(0.063 * j),
					Vector3(side * 0.107, 0.146 - 0.019 * j, 0.015 - j * 0.042), Vector3(38, 0, 0), 8)
		var eye := Vector3(side * 0.065, 0.283, 0.133)
		k.ball(Vector3(0.119, 0.123, 0.068), MILK, eye + Vector3.FORWARD * 0.016, Vector3.ZERO, 10)
		k.ball(Vector3(0.064, 0.077, 0.043), INK, eye + Vector3.BACK * 0.014, Vector3.ZERO, 10)
		k.ball(Vector3.ONE * 0.021, Color.WHITE, eye + Vector3(-0.007, 0.016, 0.031), Vector3.ZERO, 7)
		k.ball(Vector3(0.042, 0.088, 0.046), CLAY, Vector3(side * 0.016, 0.406, 0.022), Vector3(-33, 0, -side * 22), 8)
	k.lathe([Vector2.ZERO, Vector2(0.038, 0.006), Vector2(0.041, 0.018), Vector2(0.028, 0.045), Vector2(0, 0.061)],
			[BARK, CHESTNUT, CLAY, CLAY], Vector3(0, 0.248, 0.135), FRONT, 10)
	k.frame = Transform3D.IDENTITY
