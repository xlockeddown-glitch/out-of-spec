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
