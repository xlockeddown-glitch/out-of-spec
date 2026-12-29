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
		k.tube(cord, 0.031, MILK, 6)
	_vault(k, top)
	_limestone(k, area.cell_to_world(AiringCupboard.CELLS.breathing_gap))
	_sewing_shelf(k, area.cell_to_world(AiringCupboard.CELLS.pea_wall))


## Turned ends for the knots in CupboardTrim. Both sets of posts are in rock cells.
static func _post(k: RoundKit, at: Vector3) -> void:
	k.lathe([Vector2(0, -1.48), Vector2(0.11, -1.48), Vector2(0.09, -0.39),
			Vector2(0.15, -0.27), Vector2(0.15, -0.21), Vector2(0.083, -0.14),
			Vector2(0.082, 0.06), Vector2(0.17, 0.095), Vector2(0.175, 0.17),
			Vector2(0.12, 0.24), Vector2(0, 0.26)],
			[BARK, CHESTNUT, CLAY, FLAX, BARK, CHESTNUT, BARK, CLAY, FLAX, MILK], at, Vector3.ZERO, 8)


## The jaws straddle the cord. Even at the deepest sag they finish above two meters.
static func _peg(k: RoundKit, at: Vector3, line: int, index: int) -> void:
	k.frame = RoundKit.pose(at, Vector3(0, 14 + line * 5, 9 * (index % 3 - 1)))
	for side: int in [-1, 1]:
		k.rod(Vector3(0, -0.105, 0.041 * side), Vector3(0, 0.155, 0.077 * side),
				0.045, CLOTH[(line + index / 4) % 3], 7)
	k.rod(Vector3(-0.058, 0.055, 0), Vector3(0.058, 0.055, 0), 0.049, FLAX, 7)
	k.frame = Transform3D.IDENTITY


## A broken stone arch running from the west wall to the rope's anchor. Each cross section
## is in the YZ plane. Two worn bands follow the bend all the way to the skylight.
static func _vault(k: RoundKit, top: Vector3) -> void:
	var foot := Vector3(-15.4, 2.72, -3.25)
	var end: Vector3 = top + Vector3(-1.15, 0.02, -0.45)
	var stone: Array[PackedVector3Array] = []
	for i: int in 15:
		var t: float = clampf((i - 1) / 12.0, 0, 1)
		var at: Vector3 = foot.lerp(end, t)
		at.y += 1.42 * sin(PI * t) + 0.07 * sin(4 * PI * t)
		var reach: float = (0.36 + 0.55 * pow(1.0 - t, 3) + 0.07 * sin(15 * t)) if i > 0 and i < 14 else 0.0
		var row := PackedVector3Array()
		for j: int in 12:
			var a: float = TAU * j / 12
			row.append(at + Vector3(0, cos(a) * 1.13, sin(a)) * reach)
		stone.append(row)
	k.skin(stone, [SHALE, SHALE, FLAX, SLATE, SLATE, INK, SLATE, SLATE, SLATE, SHALE, SHALE, SHALE],
			true, RoundKit.MATTE, false, false, true)
	# Fine roots trail from the broken edge as far as the first rope knot.
	for i: int in 3:
		var start: Vector3 = end + Vector3(-0.84 + i * 0.24, -0.09, 0.06)
		k.tube([start, start + Vector3(0.05, -0.29, 0.13), start + Vector3(0.18, -0.6, 0.16),
				start + Vector3(0.13, -0.82 + 0.18 * i, 0.18)], 0.057, FLAX, 6, 0.24)


## Five fluted surrounds, all alike so the loose thread still gives away the breathing gap.
## The front of the stone stops in the wall cell. The two cleats above it reach the plate.
static func _limestone(k: RoundKit, at: Vector3) -> void:
	for i: int in 5:
		var x: float = at.x + (i - 2) * 0.92
		var tall: float = 2.03 + 0.16 * sin(i * 2.1)
		for side: int in [-1, 1]:
			var foot := Vector3(x + side * 0.3, 0.19, at.z - 1.29)
			k.lathe([Vector2.ZERO, Vector2(0.25, 0.08), Vector2(0.225, tall * 0.61),
					Vector2(0.28, tall * 0.7), Vector2(0.26, tall * 0.78), Vector2(0.21, tall * 0.91),
					Vector2(0, tall)], [INK, SLATE, SHALE, FLAX, SHALE, MILK], foot, Vector3.ZERO, 8)
		k.ball(Vector3(0.96, 0.42, 0.52), SHALE, Vector3(x, tall, at.z - 1.27), Vector3.ZERO, 8)
	for side: int in [-1, 1]:
		var pin: Vector3 = at + Vector3((HillQuests.LUNG - 2) * 0.92 + side * 0.3, 1.93, -1.29)
		k.tube([pin, pin + Vector3(side * 0.14, 0.22, 0.26),
				pin + Vector3(side * 0.22, 0.22, 0.755)], 0.068, CHESTNUT, 8)


## Spare twine above Posy's five hooks. A folded striped cloth and two wound bobbins.
static func _sewing_shelf(k: RoundKit, wall: Vector3) -> void:
	k.frame = RoundKit.pose(wall + Vector3(0, 2.45, -0.87))
	k.box(Vector3(4.12, 0.19, 0.73), CHESTNUT, Vector3.ZERO, Vector3.ZERO, 0.16, 0.065)
	k.rod(Vector3(-1.87, 0.024, 0.353), Vector3(1.87, 0.024, 0.353), 0.045, FLAX)
	for side: int in [-1, 1]:
		k.tube([Vector3(side * 1.63, -0.36, -0.29), Vector3(side * 1.63, -0.24, -0.06),
				Vector3(side * 1.63, -0.065, 0.24)], 0.092, BARK, 7)
	for i: int in 2:
		var at := Vector3(-1.57 + i * 0.51, 0.089, 0.088)
		var yarn: Color = PLUM if i == 0 else SAGE
		k.lathe([Vector2.ZERO, Vector2(0.206, 0), Vector2(0.23, 0.042), Vector2(0.215, 0.084),
				Vector2(0.167, 0.09), Vector2(0.19, 0.22), Vector2(0.167, 0.37),
				Vector2(0.224, 0.38), Vector2(0.22, 0.445), Vector2(0.075, 0.46), Vector2(0, 0.45)],
				[BARK, CHESTNUT, FLAX, CHESTNUT, yarn, yarn.lightened(0.15), CHESTNUT, FLAX, MILK, BARK],
				at, Vector3.ZERO, 10)
		for j: int in 3:
			k.rod(at + Vector3(-0.11, 0.134 + j * 0.077, 0.132),
					at + Vector3(0.116, 0.184 + j * 0.077, 0.134), 0.028, yarn.lightened(0.24), 5)
	for fold: int in 3:
		k.box(Vector3(1.1 - fold * 0.068, 0.162, 0.54), MILK if fold == 1 else CLAY,
				Vector3(1.16 + 0.036 * fold, 0.17 + fold * 0.15, 0.076), Vector3(0, 3 - fold * 4, 0), 0.1, 0.076)
	k.frame = Transform3D.IDENTITY


## Wendell's rack keeps a 4.6 by 2.3 meter field inside a 12 cm frame. The click
## starts 10 cm in front of the origin. Even the rolled lips stop short of it.
static func cards(parent: Node3D, years: int, crew: int, at: Vector3) -> void:
	RoundKit.node(parent, "Cards", "shift_cards_%d_%d" % [years, crew], _rack.bind(years, crew), at)


static func _rack(k: RoundKit, years: int, crew: int) -> void:
	k.box(Vector3(4.84, 0.088, 2.54), PINE, Vector3(0, 0, -0.048), FRONT, 0.116, 0.032)
	k.box(Vector3(4.64, 0.038, 2.34), INK, Vector3(0, 0, -0.006), FRONT, 0.06, 0.015)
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
			row.append(at + Vector3(p.x, p.y, 0.031 + p.y * 0.27 + (0.019 if level >= 2 else 0.0)))
		rows.append(row)
	k.skin(rows, [CHESTNUT, paper.darkened(0.22), paper], true, RoundKit.MATTE, false, false, false, true)
	k.can(0.016, 0.013, 0.015, BARK, at + Vector3(-0.17 * step.x, 0.19 * step.y, 0.051), FRONT, 4, 0.0)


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
		var depth: float = 0.163 - layer * 0.019
		var rail: Array[Vector3] = BShiftProps._arch(wide, up, depth)
		rail[0].y = 0.08
		rail[-1].y = 0.08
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
	k.rod(left + Vector3(0, 0.068, 0.059), right + Vector3(0, 0.068, 0.059), 0.056, FLAX, 8)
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
