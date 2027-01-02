class_name NearlyArt
extends HairbreadthArt
## Round plaster houses with shingle roofs for the village of Nearly, and the home-made machines its people build.

const PLASTER := Color("#f7e4c6")
const BLUSH := Color("#efb59a")
const MINT := Color("#a9cfb6")
const SKY := Color("#a9c4de")
const TEAL := Color("#3f8f86")
const BERRY := Color("#a8475f")
const WOOD := Color("#a9693f")
const WOOD_DARK := Color("#74452f")
const COPPER := Color("#d98a52")
const BRASS := Color("#eebd57")
const STEEL := Color("#b8bcc6")
const ROCK := Color("#b56a50")
const MOSS := Color("#7ea35f")
const FLOUR := Color("#fff8ea")
## Wheel widths in the village, cm. The quest measures them (data/side_quests.json has the same numbers).
const TROLLEY_WHEEL: float = 0.2
const BARROW_WHEEL: float = 0.4
const TUPPENCE_WHEEL: float = 0.3


static func _bits(n: int) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)


# --- Shapes -------------------------------------------------------------------------

## A thick plate with a soft front edge that looks along +Z. `outline` goes round it once.
func plate(outline: PackedVector2Array, deep: float, tint: Color, at: Vector3, turn: Vector3 = Vector3.ZERO, soft: float = 0.03, kind: int = MATTE) -> void:
	if still:  # Doors, windows and flags come many times over, so each shape is worked out once.
		_stamp(_mold("nearly_plate_%d" % hash([outline, deep, soft]), func(kit: RoundKit) -> void:
			var one := NearlyArt.new()
			one.plate(outline, deep, Color.WHITE, Vector3.ZERO, Vector3.ZERO, soft)
			one.give_to(kit)), pose(at, turn), tint, kind)
		return
	var mid := Vector2.ZERO
	for point: Vector2 in outline:
		mid += point / outline.size()
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0), Vector2(0, deep - soft), Vector2(soft * 0.3, deep - soft * 0.3), Vector2(soft, deep), Vector2(99, deep)] as Array[Vector2]:
		var row := PackedVector3Array()
		for point: Vector2 in outline:
			var to: Vector2 = mid if step.x > 90 else point + (mid - point).limit_length(step.x)
			row.append(Vector3(to.x, to.y, step.y))
		rows.append(row)
	_put(rows, pose(at, turn))
	skin(rows, [tint], true, kind)


## A doorway's outline: straight sides and a round top.
static func round_top(wide: float, high: float, steps: int = 9) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-wide * 0.5, 0), Vector2(wide * 0.5, 0)])
	for i: int in steps:
		out.append(Vector2(0, high - wide * 0.5) + Vector2(wide * 0.5, 0).rotated(PI * i / (steps - 1)))
	return out


static func disk(wide: float, steps: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in steps:
		out.append(Vector2(wide * 0.5, 0).rotated(TAU * i / steps))
	return out


## A round body whose side swells and leans a little, as if it was built by hand.
func _pot(line: Array[Vector2], tints: Array[Color], at: Vector3, seed_of: int, rough: float = 0.03, sides: int = 26) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in line.size():
		var row := PackedVector3Array()
		for j: int in sides:
			var way: float = TAU * (j + 0.5) / sides
			var wide: float = line[i].x * (1.0 + rough * (sin(way * 3.0 + seed_of + i * 0.6) + 0.6 * sin(way * 5.0 - i * 1.1 + seed_of * 2.0)))
			row.append(at + Vector3(cos(way) * wide, line[i].y, sin(way) * wide))
		rows.append(row)
	skin(rows, tints)


## One round-ended shingle. It hangs down from the middle of its top edge and bulges along +Z.
func _shingle(at: Transform3D, tint: Color) -> void:
	_stamp(_mold("nearly_shingle", func(kit: RoundKit) -> void:
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(1.0, 0.0), Vector2(0.86, 0.13)] as Array[Vector2]:
			var row := PackedVector3Array()
			for point: Vector2 in [Vector2(-0.5, 0.1), Vector2(-0.52, -0.5), Vector2(-0.38, -0.82), Vector2(0, -1.0), Vector2(0.38, -0.82), Vector2(0.52, -0.5), Vector2(0.5, 0.1)] as Array[Vector2]:
				row.append(Vector3(point.x * step.x, (point.y + 0.4) * step.x - 0.4, step.y))
			rows.append(row)
		var middle := PackedVector3Array()
		for i: int in 7:
			middle.append(Vector3(0, -0.4, 0.17))
		rows.append(middle)
		for row: PackedVector3Array in rows:
			row.reverse()
		kit.skin(rows, [Color.WHITE])), at, tint)


## Shingles in rings over a roof. `line` is (radius, height) from its edge up to its top.
func roof(at: Vector3, line: Array[Vector2], tint: Color, other: Color, lean: Vector2 = Vector2.ZERO) -> void:
	var under: Array[Vector2] = []
	for step: Vector2 in line:
		under.append(step * Vector2(0.97, 1.0))
	var rows: Array[PackedVector3Array] = []
	for i: int in under.size():
		var row := PackedVector3Array()
		for j: int in 20:
			var way: float = TAU * j / 20.0
			row.append(at + Vector3(cos(way) * under[i].x, under[i].y, sin(way) * under[i].x) + Vector3(lean.x, 0, lean.y) * pow(float(i) / (line.size() - 1), 2))
		rows.append(row)
	skin(rows, [tint.darkened(0.35)])
	var piece: int = 0
	for i: int in range(line.size() - 1):
		var low: Vector2 = line[i]
		var top: Vector2 = line[i + 1]
		var mid: Vector2 = low.lerp(top, 0.75)
		var count: int = maxi(6, roundi(TAU * low.x / 0.5))
		var size: float = TAU * lerpf(low.x, top.x, 0.3) / count * 1.06
		for j: int in count:
			piece += 1
			var way: float = TAU * (j + (0.5 if i % 2 else 0.0)) / count
			var out := Vector3(cos(way), 0, sin(way))
			var up: Vector3 = (out * (top.x - low.x) + Vector3.UP * (top.y - low.y)).normalized()
			var side: Vector3 = up.cross(out).normalized()
			var face: Vector3 = side.cross(up).normalized()
			if face.dot(out + Vector3.UP * 0.6) < 0.0:
				face = -face
				side = -side
			if still and face.dot(_back) < -0.2:
				continue  # The camera never sees the far side, and the roof underneath casts the same shadow.
			var tilt := Basis(side, up, face).orthonormalized() * Basis.from_euler(Vector3(-0.1, 0, (_bits(piece) - 0.5) * 0.12))
			var spot: Vector3 = at + out * mid.x + Vector3.UP * mid.y + Vector3(lean.x, 0, lean.y) * pow((i + 0.75) / (line.size() - 1), 2)
			var ink: Color = shade(tint.lerp(other, _bits(piece * 7) * 0.55), j, i, 0.12)
			_shingle(Transform3D(tilt.scaled(Vector3.ONE * size), spot + face * 0.02), ink)


func chimney(at: Vector3, tint: Color, high: float = 1.0) -> void:
	for i: int in 4:
		var bit: float = i / 4.0
		can(0.24 - bit * 0.03, 0.23 - bit * 0.03, high * 0.27, shade(tint, i, 3, 0.16), at + Vector3(sin(i * 1.3) * 0.035 + bit * 0.1, bit * high, 0), Vector3(0, i * 20, i * -2.5), 10, 0.04)
	can(0.29, 0.26, 0.12, CREAM, at + Vector3(0.1, high, 0), Vector3(0, 0, -6), 12, 0.04)
	can(0.1, 0.16, 0.2, COPPER, at + Vector3(0.11, high + 0.1, 0), Vector3(0, 0, -6), 10, 0.03)


## A round window with its frame, a cross and a flower box under it. It looks along +Z before `turn`.
func porthole(at: Vector3, turn: float, wide: float, frame_tint: Color, flowers: bool = true) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, turn, 0))
	plate(disk(wide * 1.34, 20), 0.1, frame_tint, Vector3(0, 0, -0.05), Vector3.ZERO, 0.04)
	plate(disk(wide, 18), 0.03, LIT, Vector3(0, 0, 0.045), Vector3.ZERO, 0.012, GLOW)
	for turned: float in [0.0, 90.0]:
		rod(Vector3(0, -wide * 0.5, 0.09).rotated(Vector3.BACK, deg_to_rad(turned)), Vector3(0, wide * 0.5, 0.09).rotated(Vector3.BACK, deg_to_rad(turned)), 0.026, frame_tint, 6)
	if flowers:
		var low: float = -wide * 0.67 - 0.1
		box(Vector3(wide * 1.3, 0.2, 0.26), WOOD, Vector3(0, low - 0.08, 0.14), Vector3.ZERO, 0.05, 0.04)
		for i: int in 6:
			var x: float = (i - 2.5) * wide * 0.21
			lump(Vector3(x, low + 0.13, 0.15 + _bits(i) * 0.06), Vector3(0.22, 0.2, 0.22), shade(MOSS, i, 1, 0.2))
			ball(Vector3(0.11, 0.09, 0.11), [CORAL, MUSTARD, FLOUR, BERRY][i % 4], Vector3(x + 0.03, low + 0.24 + _bits(i + 4) * 0.05, 0.2), Vector3.ZERO, 7)
	frame = was


## A round-topped plank door with a frame and a step.
func round_door(at: Vector3, turn: float, wide: float, high: float, tint: Color, frame_tint: Color) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, turn, 0))
	plate(round_top(wide * 1.3, high * 1.0 + wide * 0.16, 11), 0.12, frame_tint, Vector3(0, 0, -0.06), Vector3.ZERO, 0.045)
	door_leaf(wide, high, tint, Vector3(0, 0, 0.03))
	can(wide * 0.72, wide * 0.66, 0.1, Color("#c9a183"), Vector3(0, 0, 0.16), Vector3.ZERO, 12, 0.04)
	frame = was


func door_leaf(wide: float, high: float, tint: Color, at: Vector3) -> void:
	plate(round_top(wide, high, 11), 0.07, tint, at, Vector3.ZERO, 0.025)
	for i: int in 3:
		var x: float = (i - 1) * wide * 0.26
		var top: float = high - wide * 0.5 + sqrt(maxf(0.0, wide * wide * 0.25 - x * x))
		rod(at + Vector3(x, 0.05, 0.068), at + Vector3(x, top - 0.06, 0.068), 0.011, tint.darkened(0.3), 4)
	for y: float in [0.24, 0.66]:
		box(Vector3(wide * 0.72, high * 0.07, 0.03), tint.darkened(0.18), at + Vector3(-wide * 0.1, high * y, 0.065), Vector3.ZERO, 0.02, 0.012)
	ball(Vector3.ONE * maxf(0.06, wide * 0.1), BRASS, at + Vector3(wide * 0.33, high * 0.45, 0.1), Vector3.ZERO, 8)


## A whole cottage on `at`. `turn` is where its door looks, in degrees from +Z.
func cottage(at: Vector3, wide: float, high: float, plaster: Color, trim: Color, tiles: Color, other: Color, turn: float, seed_of: int, door: bool = true) -> void:
	_pot([Vector2(wide * 1.07, -0.1), Vector2(wide * 1.07, 0.18), Vector2(wide * 1.02, 0.32)], [Color("#9a6b5e")], at, seed_of, 0.01)
	for i: int in 18:
		var way: float = TAU * i / 18.0
		if door and Vector2(cos(way), sin(way)).dot(Vector2(sin(deg_to_rad(turn)), cos(deg_to_rad(turn)))) > 0.94:
			continue  # None in the doorway.
		if still and Vector3(cos(way), 0, sin(way)).dot(_back) < -0.4:
			continue  # The house hides these.
		lump(at + Vector3(cos(way) * wide * 1.05, 0.14, sin(way) * wide * 1.05), Vector3(0.62, 0.42, 0.5), shade(Color("#b98a78"), i, seed_of, 0.25))
	var line: Array[Vector2] = []
	var tints: Array[Color] = []
	for i: int in 8:
		var bit: float = i / 7.0
		line.append(Vector2(wide * (1.0 + 0.05 * sin(bit * PI) - 0.07 * bit), 0.25 + bit * high))
		tints.append(plaster.darkened(0.13 * (1.0 - bit) * (1.0 - bit)).lerp(trim, 0.04 * (i % 2)))
	_pot(line, tints, at, seed_of, 0.012)
	for i: int in 6:  # Bare bricks where the plaster came off.
		var way: float = deg_to_rad(45 - 38 * (1 if seed_of % 2 else -1) + (i % 3) * 8.0 + (i / 3 % 2) * 4.0)
		box(Vector3(0.27, 0.12, 0.08), shade(CLAY, i, seed_of, 0.22), at + Vector3(cos(way) * wide * 1.035, 0.62 + i / 3 * 0.145, sin(way) * wide * 1.035), Vector3(0, 90 - rad_to_deg(way), 0), 0.03, 0.02)
	var base: float = 0.2 + high
	var dome: Array[Vector2] = []
	for i: int in 7:
		var bit: float = i / 6.0
		dome.append(Vector2(wide * 1.24 * pow(cos(bit * PI * 0.5), 0.8) + 0.03, base - 0.22 + sin(bit * PI * 0.5) * wide * 1.02))
	roof(at, dome, tiles, other, Vector2(0.1 * (1 if seed_of % 2 else -1), 0.06))
	ball(Vector3(0.24, 0.34, 0.24), BRASS, at + Vector3(0.1 * (1 if seed_of % 2 else -1), base - 0.1 + wide * 1.02, 0.06), Vector3.ZERO, 8)
	hoop(wide * 2.1, 0.11, trim, at + Vector3(0, high + 0.1, 0), Vector3.ZERO, 26)
	var out := Vector3(sin(deg_to_rad(turn)), 0, cos(deg_to_rad(turn)))
	if door:
		round_door(at + out * wide * 1.02, turn, 0.95, 1.75, trim, WOOD_DARK)


## A ring, `wide` m across and made of `thick` m.
func hoop(wide: float, thick: float, tint: Color, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, sides: int = 20) -> void:
	ring(wide * 0.5, thick * 0.5, tint, at, turn, sides)


# --- What stands still ----------------------------------------------------------------

## A rough cliff from `from` to `to`, leaning back a little, in warm bands.
func cliff(from: Vector3, to: Vector3, high: float, seed_of: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: Array[Color] = []
	var side: Vector3 = (to - from).normalized()
	var out: Vector3 = side.cross(Vector3.DOWN)
	for i: int in 13:
		var bit: float = i / 12.0
		var row := PackedVector3Array()
		for j: int in 41:
			var x: float = j / 40.0
			var push: float = 0.45 * sin(j * 0.9 + seed_of + i * 0.25) + 0.3 * sin(j * 2.1 - i * 0.7) + 0.24 * sin(i * 2.2 + j * 0.2) + 0.2 * (_bits(i * 57 + j + seed_of) - 0.5)
			row.append(from.lerp(to, x) + Vector3.UP * (bit * high + 0.4 * sin(j * 0.7 + seed_of) * bit) + out * (push * (0.35 + bit * 0.65) - bit * bit * 1.6))
		rows.append(row)
		tints.append([ROCK, Color("#c67d5b"), Color("#a65c4b"), Color("#d2906a"), Color("#b96e57")][i % 5].darkened(0.14 * (1.0 - bit)))
	tints.pop_back()
	skin_from(rows, tints, from.lerp(to, 0.5) - out * 30.0)
	for j: int in range(1, 40, 2):
		var spot: Vector3 = rows[0][j] + out * 0.1
		lump(spot + Vector3.UP * 0.2, Vector3(1.1 + _bits(j) * 0.8, 0.7 + _bits(j + 3) * 0.9, 1.0), shade(ROCK, j, seed_of, 0.3))
		if j % 4 == 1:
			lump(spot + Vector3.UP * 0.12 + out * 0.45, Vector3(0.8, 0.36, 0.6), shade(MOSS, j, seed_of, 0.25))
		var ledge: Vector3 = rows[4 + j % 7][j]
		if j % 3 == 0:
			for n: int in 4:
				lump(ledge + side * (n * 0.34 - 0.5) + Vector3.DOWN * (n % 2) * 0.16 + out * 0.08, Vector3(0.5, 0.3, 0.44), shade(MOSS, n, j, 0.3))


## Round cobbles over a dark bed. Every stone is a little different.
func cobbles(area: WalkArea, covered: Callable) -> void:
	for y: int in area.rows.size():
		for x: int in area.rows[y].length():
			var cell := Vector2i(x, y)
			if area.is_solid(cell) and not covered.call(cell):
				continue
			var at: Vector3 = area.cell_to_world(cell)
			square_box(Vector3(2.04, 0.3, 2.04), Color("#8f6250"), at + Vector3.DOWN * 0.36)
			for i: int in 9:
				var n: int = i + x * 9 + y * 211
				var off := Vector3((i % 3 - 1) * 0.667 + (0.14 if i / 3 % 2 else -0.1) + (_bits(n) - 0.5) * 0.14, -0.06, (i / 3 - 1) * 0.667 + (_bits(n + 5) - 0.5) * 0.12)
				# A few sizes and turns, because stones that lie the same way share the work.
				var size: float = 0.61 + floorf(_bits(n + 2) * 4.0) * 0.037
				var near: float = Vector2(at.x + off.x + 2.0, at.z + off.z - 3.0).length()
				var tint: Color = Color("#d8ab86").lerp(Color("#c58c77"), _bits(n + 8))
				if near < 3.9 and near > 3.1:
					tint = Color("#f0d39b").lerp(MUSTARD, _bits(n + 8) * 0.35)
				elif _bits(n + 11) > 0.9:
					tint = SKY.lerp(Color("#c58c77"), 0.45)
				_stamp(_mold("nearly_cobble", func(kit: RoundKit) -> void:
					kit.lathe([Vector2(0.5, -0.06), Vector2(0.41, 0.065), Vector2(0.0, 0.09)] as Array[Vector2], [Color.WHITE], Vector3.ZERO, Vector3.ZERO, 7)), pose(at + off, Vector3(0, floorf(_bits(n + 3) * 12.0) * 30.0, 0)) * Transform3D(Basis.from_scale(Vector3(size * 1.07, 1, size)), Vector3.ZERO), tint)


func grass(at: Vector3, size: Vector2, seed_of: int, full: float = 1.6) -> void:
	square_box(Vector3(size.x, 0.34, size.y), Color("#8a5d48"), at + Vector3.DOWN * 0.2)
	var count: int = roundi(size.x * size.y * full)
	for i: int in count:
		var spot := Vector3((_bits(i + seed_of) - 0.5) * (size.x - 0.5), 0.12, (_bits(i * 3 + seed_of + 9) - 0.5) * (size.y - 0.4))
		lump(at + spot, Vector3(0.75, 0.24, 0.66), shade(MOSS, i, seed_of, 0.25))


func cabbage(at: Vector3, size: float, tint: Color) -> void:
	for i: int in 7:
		var way: float = TAU * i / 7.0
		leaf(0.42 * size, 0.36 * size, shade(tint, i, 2, 0.25), at + Vector3(cos(way), 0.1, sin(way)) * 0.08 * size, Vector3(28, 90 - rad_to_deg(way), 0))
	ball(Vector3(0.36, 0.34, 0.36) * size, tint.lightened(0.18), at + Vector3.UP * 0.17 * size, Vector3.ZERO, 8)


## A jam jar with a light in it, on a bent post.
func jar_lamp(at: Vector3, turn: float, high: float = 1.9) -> void:
	var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(turn))
	tube(curve([at, at + Vector3.UP * high * 0.6 - out * 0.05, at + Vector3.UP * high + out * 0.1, at + Vector3.UP * (high + 0.05) + out * 0.42] as Array[Vector3]), 0.045, WOOD_DARK, 6)
	can(0.15, 0.12, 0.2, Color("#b98a78"), at, Vector3.ZERO, 9, 0.05)
	jar(at + Vector3.UP * (high - 0.38) + out * 0.42)


func jar(at: Vector3) -> void:
	rod(at + Vector3.UP * 0.28, at + Vector3.UP * 0.43, 0.014, INK, 4)
	can(0.1, 0.1, 0.07, BRASS, at + Vector3.UP * 0.23, Vector3.ZERO, 10, 0.02)
	lathe([Vector2(0, 0), Vector2(0.11, 0.01), Vector2(0.135, 0.06), Vector2(0.13, 0.18), Vector2(0.09, 0.24)], [LIT], at, Vector3.ZERO, 10, GLOW)


func bunting(from: Vector3, to: Vector3, dip: float = 0.6) -> void:
	var path: Array[Vector3] = []
	for i: int in 13:
		path.append(from.lerp(to, i / 12.0) + Vector3.DOWN * sin(i / 12.0 * PI) * dip)
	tube(path, 0.016, CREAM, 4)
	var turn: float = rad_to_deg(atan2(-(to - from).z, (to - from).x))
	for i: int in 12:
		var tint: Color = [CORAL, FLOUR, TEAL, MUSTARD, BERRY, SKY][i % 6]
		plate(PackedVector2Array([Vector2(-0.14, 0), Vector2(0, -0.34), Vector2(0.14, 0)]), 0.03, tint, (path[i] + path[i + 1]) * 0.5, Vector3(0, turn, sin(i * 1.7) * 6), 0.008)


## The long lunch table: a round one with a checked cloth, four stools and everybody's plate.
func table(at: Vector3) -> void:
	can(0.5, 0.2, 0.7, WOOD_DARK, at, Vector3.ZERO, 12, 0.08)
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0.8), Vector2(0.5, 0.8), Vector2(1.0, 0.8), Vector2(1.42, 0.8), Vector2(1.5, 0.74), Vector2(1.55, 0.5), Vector2(1.6, 0.3)] as Array[Vector2]:
		var row := PackedVector3Array()
		for j: int in 40:
			var way: float = TAU * j / 40.0
			var fold: float = 0.07 * sin(way * 10.0) * clampf((0.78 - step.y) * 3.0, 0.0, 1.0)
			row.append(at + Vector3(cos(way) * (step.x + fold), step.y, sin(way) * (step.x + fold)))
		rows.append(row)
	for i: int in range(rows.size() - 1):
		var tints: Array[Color] = []
		for j: int in 40:
			tints.append(FLOUR if (i + j / 2) % 2 else CORAL)
		_ring_of(rows[i], rows[i + 1], tints)
	for i: int in 4:
		var way: float = TAU * (i + 0.5) / 4.0
		var out := Vector3(cos(way), 0, sin(way))
		can(0.15, 0.17, 0.05, [SKY, MINT, MUSTARD, BLUSH][i], at + out * 1.05 + Vector3.UP * 0.8, Vector3.ZERO, 14, 0.02)
		ball(Vector3(0.15, 0.1, 0.15), [CORAL, MUSTARD, LEAF, BERRY][i], at + out * 1.05 + Vector3.UP * 0.87, Vector3.ZERO, 8)
		stool(at + out * 2.0 * Vector3(0.94, 0, 0.94), [TEAL, BERRY, MUSTARD, SKY][i])
	can(0.16, 0.2, 0.26, TEAL, at + Vector3(0.1, 0.8, 0), Vector3.ZERO, 12, 0.05)
	for i: int in 7:
		var way: float = TAU * i / 7.0
		ball(Vector3(0.15, 0.13, 0.15), [CORAL, MUSTARD, FLOUR][i % 3], at + Vector3(0.1 + cos(way) * 0.15, 1.16 + 0.07 * (i % 2), sin(way) * 0.15), Vector3.ZERO, 8)
		lump(at + Vector3(0.1 + cos(way + 0.4) * 0.14, 1.07, sin(way + 0.4) * 0.14), Vector3(0.16, 0.13, 0.16), MOSS)


func _ring_of(inner: PackedVector3Array, outer: PackedVector3Array, tints: Array[Color]) -> void:
	skin([outer, inner], tints, true, MATTE, false, false, true)


func stool(at: Vector3, tint: Color) -> void:
	for i: int in 3:
		var way: float = TAU * i / 3.0 + 0.5
		rod(at + Vector3(cos(way) * 0.23, 0, sin(way) * 0.23), at + Vector3(cos(way) * 0.13, 0.42, sin(way) * 0.13), 0.035, WOOD, 6)
	can(0.25, 0.27, 0.12, tint, at + Vector3.UP * 0.4, Vector3.ZERO, 14, 0.05)


## The wonky pudding that Mabs keeps cool on a stool by her door.
func pudding(at: Vector3) -> void:
	stool(at - Vector3.UP * 0.9 + Vector3.UP * 0.35, BERRY)
	can(0.1, 0.12, 0.06, FLOUR, at, Vector3.ZERO, 12, 0.02)
	can(0.34, 0.36, 0.05, SKY, at + Vector3.UP * 0.05, Vector3.ZERO, 18, 0.02)
	lathe([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.28, 0.08), Vector2(0.21, 0.27), Vector2(0.15, 0.33), Vector2(0, 0.34)], [Color("#f2c879")], at + Vector3.UP * 0.1, Vector3(0, 0, 5), 16)
	lathe([Vector2(0.235, 0.2), Vector2(0.2, 0.3), Vector2(0.14, 0.36), Vector2(0, 0.37)], [Color("#9a5430")], at + Vector3.UP * 0.1, Vector3(0, 0, 5), 16)
	ball(Vector3.ONE * 0.11, Color("#d93b46"), at + Vector3(-0.03, 0.51, 0), Vector3.ZERO, 8)


## The cup shelf on the workshop's wall. The cups are drawn apart because they shake.
func shelf(at: Vector3) -> void:
	box(Vector3(1.4, 0.08, 0.34), WOOD, at, Vector3.ZERO, 0.05, 0.03)
	for x: float in [-0.56, 0.56]:
		rod(at + Vector3(x, 0, 0.1), at + Vector3(x, -1.02, 0.1), 0.04, WOOD_DARK, 6)
		rod(at + Vector3(x, -0.03, -0.14), at + Vector3(x, -1.02, -0.14), 0.04, WOOD_DARK, 6)
	box(Vector3(1.24, 0.06, 0.3), WOOD.darkened(0.1), at + Vector3.DOWN * 0.62, Vector3.ZERO, 0.04, 0.02)
	for i: int in 3:
		can(0.12, 0.14, 0.2, [MINT, BLUSH, SKY][i], at + Vector3(-0.4 + i * 0.4, -0.58, 0), Vector3.ZERO, 10, 0.04)


func washing(from: Vector3, to: Vector3) -> void:
	for at: Vector3 in [from, to]:
		rod(at, Vector3(at.x, 0, at.z), 0.05, WOOD_DARK, 6)
	var path: Array[Vector3] = []
	for i: int in 9:
		path.append(from.lerp(to, i / 8.0) + Vector3.DOWN * sin(i / 8.0 * PI) * 0.18)
	tube(path, 0.014, CREAM, 4)
	var turn: float = rad_to_deg(atan2(-(to - from).z, (to - from).x))
	for i: int in 4:
		var wide: float = [0.44, 0.34, 0.5, 0.3][i]
		var high: float = [0.6, 0.42, 0.5, 0.36][i]
		plate(PackedVector2Array([Vector2(-wide * 0.5, 0), Vector2(-wide * 0.55, -high * 0.9), Vector2(-wide * 0.2, -high), Vector2(wide * 0.15, -high * 0.93), Vector2(wide * 0.52, -high), Vector2(wide * 0.5, 0)]), 0.04, [SKY, CORAL, FLOUR, MUSTARD][i], path[1 + i * 2] + Vector3.DOWN * 0.01, Vector3(0, turn, 0), 0.015)


# --- What moves or changes ------------------------------------------------------------

## A wheel that stands on y = 0 and rolls along X. Its turning point is its middle.
func wheel(wide: float, tint: Color, rim: Color, at: Vector3 = Vector3.ZERO) -> void:
	hoop(wide * 0.84, wide * 0.16, rim, at, Vector3(90, 0, 0), 18)
	can(wide * 0.38, wide * 0.38, wide * 0.1, tint, at + Vector3(0, 0, -wide * 0.05), Vector3(90, 0, 0), 14, wide * 0.02)
	for i: int in 5:
		rod(at + Vector3(0, 0, 0), at + Vector3(wide * 0.38, 0, 0).rotated(Vector3.BACK, TAU * i / 5.0), wide * 0.05, rim.lightened(0.12), 5)
	ball(Vector3.ONE * wide * 0.24, BRASS, at, Vector3.ZERO, 8)


## The stand of the sun mirror, with an old pram wheel to turn it by.
func mirror_stand() -> void:
	can(0.42, 0.36, 0.1, Color("#b98a78"), Vector3.ZERO, Vector3.ZERO, 16, 0.04)
	for i: int in 3:
		var way: float = TAU * i / 3.0
		rod(Vector3(cos(way) * 0.36, 0.05, sin(way) * 0.36), Vector3(0, 0.75, 0), 0.04, WOOD, 6)
	can(0.09, 0.07, 0.5, COPPER, Vector3(0, 0.62, 0), Vector3.ZERO, 10, 0.03)
	hoop(0.44, 0.05, BRASS, Vector3(0, 0.98, 0), Vector3.ZERO, 18)


## The mirror itself. Its glass looks along +Z.
func mirror_head(wide: float = 0.9) -> void:
	plate(disk(wide * 1.16, 24), 0.1, BRASS, Vector3(0, 0, -0.06), Vector3.ZERO, 0.04)
	ball(Vector3(wide * 1.12, wide * 1.12, 0.24), COPPER, Vector3(0, 0, -0.05), Vector3.ZERO, 14)
	ball(Vector3.ONE * 0.14, BRASS, Vector3(0, 0, -0.17), Vector3.ZERO, 8)
	plate(disk(wide, 22), 0.03, Color("#e9f6fa"), Vector3(0, 0, 0.04), Vector3.ZERO, 0.012, GLASS)
	plate(disk(wide * 0.94, 22), 0.02, Color("#dff1f5"), Vector3(0, 0, 0.032), Vector3.ZERO, 0.008)
	for i: int in 8:
		ball(Vector3.ONE * 0.07, COPPER, Vector3(wide * 0.54, 0, 0.04).rotated(Vector3.BACK, TAU * i / 8.0), Vector3.ZERO, 6)
	can(0.16, 0.02, 0.14, TEAL, Vector3(0, wide * 0.55, 0), Vector3.ZERO, 8, 0.02)


func trolley() -> void:
	for y: float in [0.34, 0.8]:
		box(Vector3(1.1, 0.07, 0.6), [WOOD, TEAL][int(y > 0.5)], Vector3(0, y, 0), Vector3.ZERO, 0.12, 0.03)
		for z: float in [-0.28, 0.28]:
			rod(Vector3(-0.5, y + 0.12, z), Vector3(0.5, y + 0.12, z), 0.018, BRASS, 6)
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.25, 0.25]:
			rod(Vector3(x, 0.14, z), Vector3(x, 0.94, z), 0.028, BRASS, 6)
	tube(curve([Vector3(-0.5, 0.86, -0.24), Vector3(-0.78, 1.04, -0.2), Vector3(-0.78, 1.04, 0.2), Vector3(-0.5, 0.86, 0.24)] as Array[Vector3]), 0.026, BRASS, 6)
	for i: int in 3:
		can(0.07, 0.1, 0.13, [BLUSH, MINT, SKY][i], Vector3(-0.3 + i * 0.28, 0.38, 0.05), Vector3.ZERO, 10, 0.03)


## One side of the trolley: the plate that the player hangs from its two holes. `wide` m from back to front.
func side_plate(corners: PackedVector2Array, wide: float, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	var outline := PackedVector2Array()
	for corner: Vector2 in corners:
		outline.append((corner - Vector2(50, 0)) * wide / 100.0)
	plate(outline, 0.04, TEAL, at, turn, 0.012)


func kettles(x: float) -> void:
	for z: float in [-0.15, 0.15]:
		var at := Vector3(x, 0.83, z)
		ball(Vector3(0.3, 0.27, 0.28), COPPER if z < 0 else Color("#e5786a"), at + Vector3.UP * 0.13, Vector3.ZERO, 12)
		can(0.07, 0.05, 0.05, BRASS, at + Vector3.UP * 0.25, Vector3.ZERO, 8, 0.02)
		ball(Vector3.ONE * 0.06, INK, at + Vector3.UP * 0.32, Vector3.ZERO, 6)
		tube(curve([at + Vector3(0.12, 0.1, 0), at + Vector3(0.22, 0.14, 0), at + Vector3(0.25, 0.25, 0)] as Array[Vector3], 3), 0.03, BRASS, 6, 0.6)


## The sign that a player picks for the trolley.
func trolley_sign(pick: int) -> void:
	rod(Vector3(0.44, 0.86, -0.22), Vector3(0.44, 1.52, -0.22), 0.022, WOOD_DARK, 6)
	match pick:
		0:
			lathe([Vector2(0.15, 0), Vector2(0.13, 0.05), Vector2(0.09, 0.15), Vector2(0.05, 0.2), Vector2(0, 0.21)], [BRASS], Vector3(0.44, 1.34, -0.06), Vector3.ZERO, 12)
			rod(Vector3(0.44, 1.52, -0.22), Vector3(0.44, 1.56, -0.04), 0.02, WOOD_DARK, 5)
			ball(Vector3.ONE * 0.07, INK, Vector3(0.44, 1.33, -0.06), Vector3.ZERO, 6)
		1:
			plate(PackedVector2Array([Vector2(0, 0), Vector2(0.42, 0.06), Vector2(0.3, 0.17), Vector2(0.44, 0.3), Vector2(0, 0.32)]), 0.04, CORAL, Vector3(0.45, 1.2, -0.24), Vector3.ZERO, 0.015)
			ball(Vector3(0.11, 0.11, 0.04), FLOUR, Vector3(0.58, 1.36, -0.2), Vector3.ZERO, 8)
		_:
			can(0.15, 0.15, 0.2, BERRY, Vector3(0.38, 0.83, 0.0), Vector3.ZERO, 14, 0.03)
			can(0.16, 0.14, 0.06, BRASS, Vector3(0.38, 1.03, 0.0), Vector3.ZERO, 14, 0.02)
			ball(Vector3(0.13, 0.13, 0.03), FLOUR, Vector3(0.38, 0.94, 0.15), Vector3.ZERO, 8)


## Blades made from four big soup spoons. They turn about Z.
func fan_blades() -> void:
	for i: int in 4:
		var was: Transform3D = frame
		frame = was * pose(Vector3.ZERO, Vector3(0, 0, i * 90.0))
		rod(Vector3(0, 0.05, 0), Vector3(0, 0.36, 0), 0.035, STEEL, 6)
		ball(Vector3(0.34, 0.5, 0.1), [CORAL, MUSTARD, TEAL, FLOUR][i], Vector3(0, 0.55, 0), Vector3(0, 24, 0), 12)
		frame = was
	ball(Vector3(0.22, 0.22, 0.2), BRASS, Vector3(0, 0, 0.04), Vector3.ZERO, 10)


func fan_mount() -> void:
	hoop(1.78, 0.08, COPPER, Vector3.ZERO, Vector3(90, 0, 0), 26)
	hoop(1.78, 0.05, BRASS, Vector3(0, 0, 0.12), Vector3(90, 0, 0), 26)
	for i: int in 6:
		rod(Vector3(0, 0, -0.1), Vector3(0.89, 0, 0).rotated(Vector3.BACK, TAU * i / 6.0), 0.02, COPPER, 5)
	can(0.16, 0.14, 0.3, WOOD_DARK, Vector3(0, 0, -0.34), Vector3(90, 0, 0), 10, 0.03)
	can(0.1, 0.07, 1.65, COPPER, Vector3(0, -2.5, -0.06), Vector3.ZERO, 10, 0.03)
	can(0.3, 0.22, 0.12, Color("#b98a78"), Vector3(0, -2.5, -0.06), Vector3.ZERO, 14, 0.04)


## The lever that sets the speed of the fan.
func lever(at: Vector3) -> void:
	can(0.2, 0.15, 0.1, Color("#b98a78"), at, Vector3.ZERO, 12, 0.03)
	can(0.09, 0.08, 0.78, TEAL, at, Vector3.ZERO, 10, 0.03)
	ball(Vector3(0.34, 0.3, 0.24), TEAL, at + Vector3.UP * 0.86, Vector3.ZERO, 12)
	rod(at + Vector3(0, 0.9, 0.1), at + Vector3(0.18, 1.24, 0.16), 0.03, STEEL, 6)
	ball(Vector3.ONE * 0.14, CORAL, at + Vector3(0.19, 1.26, 0.16), Vector3.ZERO, 8)


## What blows in the wind of the fan.
func in_the_wind(pick: int) -> void:
	rod(Vector3(-0.7, 0, 0), Vector3(0.7, 0, 0), 0.02, BRASS, 6)
	for i: int in 6:
		var x: float = (i - 2.5) * 0.23
		match pick:
			0:
				rod(Vector3(x, -0.02, 0), Vector3(x, -0.12, 0), 0.006, INK, 3)
				rod(Vector3(x, -0.12, 0), Vector3(x, -0.34 - 0.05 * i, 0), 0.03, [BRASS, COPPER][i % 2], 7)
			1:
				var tint: Color = [CORAL, MUSTARD, TEAL, BERRY, SKY, FLOUR][i]
				tube(curve([Vector3(x, 0, 0), Vector3(x + 0.05, -0.18, 0.12), Vector3(x - 0.04, -0.36, 0.2), Vector3(x + 0.05, -0.56, 0.34)] as Array[Vector3], 3), 0.026, tint, 5, 0.5)
			_:
				var tint: Color = [CORAL, SKY, MUSTARD, MINT, BERRY, FLOUR][i]
				rod(Vector3(x, 0, 0), Vector3(x, -0.15 - 0.07 * (i % 2), 0.05), 0.006, INK, 3)
				var at := Vector3(x, -0.26 - 0.07 * (i % 2), 0.07)
				ball(Vector3(0.1, 0.17, 0.24), tint, at, Vector3.ZERO, 8)
				plate(PackedVector2Array([Vector2(0, 0), Vector2(0.14, 0.09), Vector2(0.1, 0), Vector2(0.14, -0.09)]), 0.02, tint.darkened(0.12), at + Vector3(0.01, 0, 0.09), Vector3(0, -90, 0), 0.005)


func cup(tint: Color) -> void:
	can(0.13, 0.15, 0.025, FLOUR, Vector3.ZERO, Vector3.ZERO, 12, 0.01)
	lathe([Vector2(0.05, 0.025), Vector2(0.09, 0.06), Vector2(0.11, 0.16), Vector2(0.1, 0.165), Vector2(0.07, 0.1), Vector2(0, 0.09)], [tint], Vector3.ZERO, Vector3.ZERO, 12)
	hoop(0.09, 0.022, tint, Vector3(0.12, 0.1, 0), Vector3(90, 0, 0), 10)


func barrow() -> void:
	var tub: Array[Vector2] = [Vector2(0.28, 0.34), Vector2(0.42, 0.44), Vector2(0.5, 0.68), Vector2(0.53, 0.7), Vector2(0.44, 0.66), Vector2(0.3, 0.42), Vector2(0, 0.4)]
	lathe(tub, [TEAL], Vector3(-0.1, 0, 0), Vector3.ZERO, 20)
	for z: float in [-0.3, 0.3]:
		rod(Vector3(0.66, 0.2, z * 0.3), Vector3(-0.95, 0.56, z), 0.035, WOOD, 6)
		rod(Vector3(-0.4, 0.42, z), Vector3(-0.46, 0.0, z), 0.032, WOOD, 6)
		rod(Vector3(-0.95, 0.56, z), Vector3(-1.1, 0.58, z), 0.045, CORAL, 7)
	wheel(BARROW_WHEEL, CORAL, INK, Vector3(0.64, BARROW_WHEEL * 0.5, 0))
	for i: int in 9:
		var way: float = i * 2.4
		ball(Vector3(0.24, 0.2, 0.22), shade(Color("#c98b5a"), i, 0, 0.3), Vector3(-0.1 + cos(way) * 0.08 * sqrt(i), 0.64 + 0.1 * float(i < 3), sin(way) * 0.09 * sqrt(i)), Vector3(0, i * 40, 0), 8)


## Wheel tracks in flour: two thin lines, with the same small dent after every turn of the wheel.
func flour_track(path: Array[Vector3], turn_m: float) -> void:
	for side: float in [-0.13, 0.13]:
		var line: Array[Vector3] = []
		for i: int in path.size():
			var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			line.append(path[i] + way.cross(Vector3.UP) * side)
		tube(line, 0.035, FLOUR, 4)
	var run: float = 0.0
	var next: float = 0.0
	for i: int in range(path.size() - 1):
		var long: float = path[i].distance_to(path[i + 1])
		while next <= run + long:
			ball(Vector3(0.2, 0.06, 0.2), FLOUR, path[i].lerp(path[i + 1], (next - run) / long) + Vector3.UP * 0.02, Vector3.ZERO, 8)
			next += turn_m
		run += long


## Tuppence: a copper pot on two wheels, with a broom for one arm and a feather duster for the other. It looks along +Z.
func tuppence(job: int) -> void:
	lathe([Vector2(0, 0.14), Vector2(0.15, 0.15), Vector2(0.24, 0.24), Vector2(0.27, 0.38), Vector2(0.24, 0.52), Vector2(0.19, 0.57)], [COPPER], Vector3.ZERO, Vector3.ZERO, 20)
	hoop(0.46, 0.035, BRASS, Vector3(0, 0.28, 0), Vector3.ZERO, 22)
	lathe([Vector2(0.21, 0.57), Vector2(0.205, 0.61), Vector2(0.15, 0.68), Vector2(0.06, 0.72), Vector2(0, 0.725)], [Color("#e9a06a")], Vector3.ZERO, Vector3.ZERO, 18)
	ball(Vector3.ONE * 0.08, BERRY, Vector3(0, 0.76, 0), Vector3.ZERO, 8)
	for x: float in [-0.085, 0.085]:
		ball(Vector3(0.14, 0.16, 0.07), FLOUR, Vector3(x, 0.47, 0.225), Vector3(-8, x * 120, 0), 12)
		ball(Vector3(0.085, 0.1, 0.04), INK, Vector3(x * 0.95, 0.465, 0.257), Vector3(-8, x * 120, 0), 10)
		ball(Vector3.ONE * 0.028, FLOUR, Vector3(x * 0.95 + 0.018, 0.495, 0.277), Vector3.ZERO, 6)
		ball(Vector3(0.07, 0.04, 0.03), Color("#f08a78"), Vector3(x * 1.75, 0.375, 0.226), Vector3(0, x * 260, 0), 8)
	tube(curve([Vector3(-0.05, 0.37, 0.263), Vector3(0, 0.348, 0.27), Vector3(0.05, 0.37, 0.263)] as Array[Vector3], 3), 0.011, INK, 5)
	for x: float in [-1.0, 1.0]:
		hoop(TUPPENCE_WHEEL * 0.84, 0.05, INK, Vector3(x * 0.27, TUPPENCE_WHEEL * 0.5, 0), Vector3(0, 0, 90), 18)
		can(0.1, 0.1, 0.04, MUSTARD, Vector3(x * 0.25, TUPPENCE_WHEEL * 0.5, 0), Vector3(0, 0, -x * 90), 12, 0.01)
	# Its arms.
	tube(curve([Vector3(0.24, 0.42, 0.02), Vector3(0.38, 0.44, 0.08), Vector3(0.4, 0.36, 0.2)] as Array[Vector3], 4), 0.026, STEEL, 6)
	tube(curve([Vector3(-0.24, 0.42, 0.02), Vector3(-0.38, 0.46, 0.06), Vector3(-0.42, 0.56, 0.16)] as Array[Vector3], 4), 0.026, STEEL, 6)
	rod(Vector3(0.4, 0.66, 0.12), Vector3(0.4, 0.12, 0.3), 0.018, WOOD, 6)
	lathe([Vector2(0.035, 0.14), Vector2(0.07, 0.1), Vector2(0.11, 0.0), Vector2(0, 0.0)], [MUSTARD], Vector3(0.4, 0.01, 0.335), Vector3(-16, 0, 0), 10)
	match job:
		0:
			jar(Vector3(-0.42, 0.34, 0.2))
		1:
			rod(Vector3(-0.42, 0.5, 0.15), Vector3(-0.42, 0.78, 0.2), 0.016, WOOD, 5)
			for i: int in 5:
				ball(Vector3(0.1, 0.14, 0.1), [BLUSH, FLOUR][i % 2], Vector3(-0.42 + 0.05 * cos(i * 1.26), 0.83, 0.21 + 0.05 * sin(i * 1.26)), Vector3.ZERO, 7)
		2:
			box(Vector3(0.24, 0.07, 0.18), SKY, Vector3(-0.42, 0.6, 0.17), Vector3(0, 0, 4), 0.05, 0.03)
			box(Vector3(0.22, 0.06, 0.17), FLOUR, Vector3(-0.42, 0.67, 0.17), Vector3(0, 10, 3), 0.05, 0.025)


## The old drawing on the tea house wall, in chalk: a pot on two wheels with a broom.
func old_drawing() -> void:
	plate(PackedVector2Array([Vector2(-0.55, -0.42), Vector2(0.53, -0.45), Vector2(0.56, 0.4), Vector2(-0.5, 0.45)]), 0.05, Color("#4b5a63"), Vector3.ZERO, Vector3.ZERO, 0.02)
	var chalk := Color("#fdf3da")
	hoop(0.34, 0.025, chalk, Vector3(-0.12, 0.02, 0.055), Vector3(90, 0, 0), 18)
	for x: float in [-0.23, -0.01]:
		hoop(0.13, 0.022, chalk, Vector3(x, -0.2, 0.055), Vector3(90, 0, 0), 12)
		ball(Vector3(0.045, 0.05, 0.02), chalk, Vector3(x + 0.05 * (1 if x < -0.1 else -1), 0.06, 0.06), Vector3.ZERO, 7)
	rod(Vector3(0.05, 0.06, 0.055), Vector3(0.3, -0.2, 0.055), 0.013, chalk, 5)
	for i: int in 4:
		rod(Vector3(0.3, -0.2, 0.055), Vector3(0.28 + i * 0.045, -0.3 + i * 0.022, 0.055), 0.01, chalk, 4)
