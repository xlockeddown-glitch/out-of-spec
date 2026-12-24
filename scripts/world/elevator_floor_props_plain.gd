class_name ElevatorFloorPropsPlain
extends PuckerPropsPlain
## The plain look of ElevatorFloorProps: the same things in the same places, in a few simple rounded
## pieces. Sizes are in 0.1 m and measured from the piece's own origin; `piece` moves them onto the part's joint.

const LEAF := Color("#6fae45")
const LEAF_DARK := Color("#4f9240")
const SOIL := Color("#5a3b2c")
const CLAY := Color("#c4643c")
const BRASS := Color("#d8a540")
const PLUM := Color("#7b3152")
const MUSTARD := Color("#d29a3c")
const BRICK := Color("#a8432f")
const BLUE := Color("#3f6fa8")
const VIOLET := Color("#7d5ba6")
const GLOW := Color("#ffe3a6")
const NIGHT := Color("#2c3560")
const HONEY := Color("#c98a55")
const TRUNKS: Array[Color] = [BRICK, PLUM, CLAY, Color("#5f7f5a"), MUSTARD, Color("#4f6e86")]
const QUILT: Array[Color] = [LEAF, MUSTARD, BRICK, BLUE, VIOLET]


static func piece(id: String, part: String, at: Vector3) -> ArrayMesh:
	var clay := StoryClay.new()
	clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
	match id:
		"wall_lamp":
			_ring_plate(clay, Vector3(0, 0, 0.3), 1.35)
			_bar(clay, Vector3(0, -0.4, 0.6), Vector3(0, -0.6, 1.4), 0.2, BRASS)
			clay.ball(Vector3(0, 0.6, 1.5), Vector3(1.9, 2.4, 1.9), GLOW)
		"seed_trays": _seed_trays(clay, part)
		"watering_can": _watering_can(clay)
		"bean_wall": _bean_wall(clay)
		"planter": _planter(clay)
		"front_desk": _front_desk(clay)
		"hotel_window": _hotel_window(clay, part)
		"armchair": _seat(clay, 9.4, Color("#7f9a62"), 1)
		"love_seat": _seat(clay, 16.0, Color("#5b8dbe"), 2)
		"towel_shelf": _towel_shelf(clay)
		"key_cabinet": _key_cabinet(clay)
		"hotel_sign":
			_box(clay, Vector3(0, 0, 0.35), Vector3(22.4, 5.4, 0.7), BRASS)
			_box(clay, Vector3(0, 0, 0.40), Vector3(21.0, 4.2, 0.64), CREAM)
		"trunk_wall": _trunk_wall(clay)
		"luggage_desk":
			_box(clay, Vector3(0, 4.2, 0), Vector3(25.4, 8.4, 7.2), BRICK)
			_box(clay, Vector3(0, 8.65, 0), Vector3(27.4, 0.6, 8.6), HONEY)
			_box(clay, Vector3(0, 4.4, 3.6), Vector3(20.0, 5.0, 0.4), TRUNKS[2])
		"tips_jar":
			if part == "glass":
				clay.tube([Vector3(0, 0.75, 0), Vector3(0, 2.0, 0)], [1.05, 1.05], CREAM, 12)
			else:
				clay.disc(Vector3(0, 0.1, 0), Vector2(1.0, 1.0), 0.2, BRASS)
				_box(clay, Vector3(0, 1.13, 1.07), Vector3(1.3, 0.8, 0.14), WHITE)
		"bell_case": _bell_case(clay, part)
		"padded_door": _padded_door(clay, part)
		"music_stands":
			for one: Vector3 in [Vector3(-9.8, 0, -2.7), Vector3(0, 0, -4.3), Vector3(9.8, 0, -2.7)]:
				clay.disc(one + Vector3(0, 0.4, 0), Vector2(2.6, 2.6), 0.8, NIGHT)
				_bar(clay, one + Vector3(0, 0.4, 0), one + Vector3(0, 9.0, 0), 0.25, BRASS)
				_box(clay, one + Vector3(0, 9.6, 0), Vector3(5.0, 3.4, 0.4), NIGHT, Vector3(-0.4, 0, 0))
				_box(clay, one + Vector3(0, 9.75, 0.28), Vector3(4.0, 2.6, 0.2), WHITE, Vector3(-0.4, 0, 0))
			# A stool before each, where the other look has them: one set of solid boxes serves both.
			for row: Array in [[-9.3, 4.2, PLUM], [0.0, 2.7, MUSTARD], [9.3, 4.2, PLUM]]:
				var foot := Vector3(row[0], 0, row[1])
				clay.disc(foot + Vector3(0, 0.2, 0), Vector2(1.8, 1.8), 0.4, DARK_WOOD)
				clay.tube([foot + Vector3(0, 0.4, 0), foot + Vector3(0, 4.2, 0)], [0.5, 0.5], DARK_WOOD, 10)
				clay.disc(foot + Vector3(0, 4.5, 0), Vector2(2.4, 2.4), 0.8, row[2])
		"instrument_cases":
			for row: Array in [[-8.0, 5.4, 12.0, PLUM], [-2.0, 6.6, 17.6, BLUE], [4.0, 4.6, 11.0, BRICK], [8.6, 4.2, 14.0, NIGHT]]:
				clay.ball(Vector3(row[0], row[2] * 0.3, 0), Vector3(row[1], row[2] * 0.6, 4.4), row[3], Vector3.ZERO, 12, 0.6)
				clay.ball(Vector3(row[0], row[2] * 0.65, 0), Vector3(row[1] * 0.55, row[2] * 0.7, 3.4), row[3], Vector3.ZERO, 12, 0.6)
		"seed_trunk":
			_box(clay, Vector3(0, 2.1, 0), Vector3(9.6, 4.0, 5.4), LEAF_DARK)
			_box(clay, Vector3(0, 5.2, 0), Vector3(9.8, 2.4, 5.6), HONEY)
		"horn_case": _open_case(clay, 7.6, PLUM, LEAF)
		"slide_case": _open_case(clay, 11.6, BLUE, BRICK)
		"fiddle_case": _open_case(clay, 5.6, DARK_WOOD, MUSTARD)
		"music_stand":
			clay.disc(Vector3(0, 0.3, 0), Vector2(1.8, 1.8), 0.6, NIGHT)
			_bar(clay, Vector3(0, 0.4, 0), Vector3(0, 10.2, 0), 0.2, BRASS)
			_box(clay, Vector3(0, 11.0, 0), Vector3(3.9, 3.0, 0.4), NIGHT, Vector3(-0.4, 0, 0))
			_box(clay, Vector3(0, 11.1, 0.28), Vector3(3.2, 2.4, 0.2), WHITE, Vector3(-0.4, 0, 0))
		"aerial": _aerial(clay)
		"radio_bench": _radio_bench(clay)
		"headphones":
			clay.hoop(Vector3(0, -1.2, 0.3), Vector2(2.6, 2.6), 0.22, NIGHT)
			for side: float in NpcFigure.SIDES:
				clay.ball(Vector3(side * 1.3, -2.4, 0.3), Vector3(1.0, 1.9, 1.3), VIOLET, Vector3.ZERO, 10)
		"sunrise_window": _sunrise_window(clay, part)
		"kettle": _kettle(clay, part)
		"cups":
			clay.disc(Vector3(0, 4.7, 0), Vector2(3.0, 3.0), 0.5, HONEY)
			clay.tube([Vector3(0, 0.4, 0), Vector3(0, 4.6, 0)], [0.6, 0.45], HONEY)
			clay.disc(Vector3(0, 0.2, 0), Vector2(1.9, 1.9), 0.4, HONEY)
			for side: float in NpcFigure.SIDES:
				clay.tube([Vector3(side * 1.2, 4.9, 0.2), Vector3(side * 1.2, 5.8, 0.2)], [0.5, 0.65], MUSTARD if side < 0.0 else BLUE, 10)
		"bed": _bed(clay)
		"lamp": _lamp(clay, part)
		"f1": _f1(clay)
		"f2": _f2(clay)
		"f3": _f3(clay)
		"f4": _f4(clay)
		"f5": _f5(clay)
		"top": _top(clay)
		_: _box(clay, Vector3(0, 2.5, 0), Vector3(5, 5, 5), WOOD)
	return clay.mesh()


static func _ring_plate(clay: StoryClay, at: Vector3, r: float) -> void:
	_roll(clay, at, r, 0.5, BRASS, 2)


static func _legs(clay: StoryClay, x: float, z: float, high: float, thick: float, tint: Color) -> void:
	for side: float in NpcFigure.SIDES:
		for back: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * x, high / 2, back * z), Vector3(thick, high, thick), tint)


static func _pot(clay: StoryClay, at: Vector3, r: float, tint: Color, green: Color = LEAF) -> void:
	clay.tube([at + Vector3(0, r * 0.4, 0), at + Vector3(0, r * 1.5, 0)], [r * 0.75, r], tint, 10)
	clay.ball(at + Vector3(0, r * 2.3, 0), Vector3(r * 2.6, r * 2.4, r * 2.6), green, Vector3.ZERO, 9)


static func _oval(clay: StoryClay, x: float, z: float, half: Vector2, outer: Color, inner: Color) -> void:
	clay.disc(Vector3(x, 0.1, z), half, 0.2, outer, 30)
	clay.disc(Vector3(x, 0.22, z), half * 0.72, 0.2, inner, 30)


static func _seed_trays(clay: StoryClay, part: String) -> void:
	if part == "lamps":
		for i: int in 5:
			clay.ball(Vector3(6.2 * (i - 2), 17.9, -1.3), Vector3.ONE * 1.5, GLOW, Vector3.ZERO, 10)
		return
	for side: float in NpcFigure.SIDES:
		for row: Array in [[6.2, 4.6], [-0.2, 7.2], [-6.2, 7.2]]:
			_box(clay, Vector3(side * 16.2, row[1] / 2, row[0]), Vector3(0.9, row[1], 0.9), WOOD)
		_bar(clay, Vector3(side * 17.0, 0.4, -6.2), Vector3(side * 17.0, 21.2, -1.3), 0.32, BRASS)
	_bar(clay, Vector3(-17.0, 21.2, -1.3), Vector3(17.0, 21.2, -1.3), 0.3, BRASS)
	for step: Array in [[5.2, 3.5], [7.8, -3.4]]:
		_box(clay, Vector3(0, step[0], step[1]), Vector3(35.0, 1.6, 6.4), WOOD)
		_box(clay, Vector3(0, step[0] + 0.7, step[1]), Vector3(34.0, 0.5, 5.4), SOIL)
		for i: int in 12:
			for row: float in NpcFigure.SIDES:
				clay.ball(Vector3(-15.4 + 2.8 * i, step[0] + 1.5, step[1] + row * 1.4), Vector3(2.2, 1.8, 2.0), LEAF if i % 2 else LEAF_DARK, Vector3.ZERO, 8)
	for i: int in 5:
		clay.tube([Vector3(6.2 * (i - 2), 18.0, -1.3), Vector3(6.2 * (i - 2), 21.0, -1.3)], [2.1, 0.5], LEAF_DARK, 12)


static func _watering_can(clay: StoryClay) -> void:
	clay.tube([Vector3(-0.6, 1.2, 0), Vector3(-0.6, 3.0, 0)], [1.7, 1.45], LEAF_DARK, 14)
	_bar(clay, Vector3(0.8, 1.0, 0), Vector3(3.5, 3.6, 0), 0.3, BRASS)
	clay.ball(Vector3(3.7, 3.8, 0), Vector3(1.0, 1.0, 1.3), BRASS, Vector3.ZERO, 10)
	clay.hoop(Vector3(-1.2, 3.4, 0), Vector2(3.0, 3.0), 0.22, BRASS)


static func _bean_wall(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 1.8, 0), Vector3(25.4, 3.6, 4.4), WOOD)
	_box(clay, Vector3(0, 3.5, 0), Vector3(24.0, 0.6, 3.4), SOIL)
	for i: int in 5:
		_bar(clay, Vector3(-11 + 5.5 * i, 3.2, -1.0), Vector3(-11 + 5.5 * i, 23.4, -1.6), 0.25, ROPE)
	_bar(clay, Vector3(-12, 22.4, -1.5), Vector3(12, 22.4, -1.5), 0.25, ROPE)
	for i: int in 22:
		clay.ball(Vector3(-10.6 + 5.3 * (i % 5), 5.6 + 3.5 * (i / 5) + (i % 2), -0.6), Vector3(4.8, 4.0, 2.4), [LEAF, LEAF_DARK][i % 2], Vector3.ZERO, 9)
	for i: int in 6:
		clay.ball(Vector3(-10.6 + 5.3 * (4 * i % 5), 5.6 + 3.5 * (4 * i / 5), 0.6), Vector3(1.1, 1.1, 1.0), CORAL, Vector3.ZERO, 8)


static func _planter(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 1.9, 0), Vector3(29.6, 3.8, 10.8), WOOD)
	_box(clay, Vector3(0, 3.7, 0), Vector3(28.0, 0.5, 9.2), SOIL)
	for i: int in 10:
		clay.ball(Vector3(-11.6 + 5.8 * (i % 5), 5.2, -2.5 + 5.0 * (i / 5)), Vector3(5.2, 4.2, 4.6), LEAF if i % 2 else LEAF_DARK, Vector3.ZERO, 10)


static func _front_desk(clay: StoryClay) -> void:
	for i: int in 7:
		var a: float = (i - 3) * 0.245
		var turn := Vector3(0, a, 0)
		var out := Vector3(sin(a), 0, cos(a))
		var mid := Vector3(0, 0, -17.2)
		_box(clay, mid + out * 20.8 + Vector3(0, 4.9, 0), Vector3(6.0, 9.8, 4.2), DARK_WOOD, turn)
		_box(clay, mid + out * 23.0 + Vector3(0, 5.0, 0), Vector3(4.3, 5.6, 0.5), PLUM, turn)
		_box(clay, mid + out * 21.2 + Vector3(0, 10.05, 0), Vector3(6.6, 0.75, 6.2), WOOD, turn)
	clay.ball(Vector3(2.1, 10.9, 3.8), Vector3(1.8, 1.7, 1.8), BRASS, Vector3.ZERO, 12)
	_bar(clay, Vector3(-12.2, 10.1, -0.2), Vector3(-12.2, 12.2, -0.2), 0.3, BRASS)
	clay.ball(Vector3(-12.2, 13.0, -0.2), Vector3(3.0, 2.4, 3.0), GLOW)
	_pot(clay, Vector3(13.8, 10.4, -1.4), 1.2, MUSTARD)


static func _arch(clay: StoryClay, half: float, spring: float, rise: float, sill: float, z: float, tint: Color) -> void:
	var path: Array = [Vector3(-half, sill, z)]
	var radii: Array = [0.7]
	for i: int in 9:
		var a: float = PI - PI * i / 8
		path.append(Vector3(cos(a) * half, spring + sin(a) * rise, z))
		radii.append(0.7)
	path.append(Vector3(half, sill, z))
	radii.append(0.7)
	clay.tube(path, radii, tint, 8)
	_box(clay, Vector3(0, sill, z + 0.6), Vector3(half * 2 + 1.8, 1.1, 2.8), tint)


static func _pane(half: float, spring: float, rise: float, low: float) -> PackedVector3Array:
	var edge := PackedVector3Array()
	for i: int in 17:
		var a: float = PI - PI * i / 16
		edge.append(Vector3(cos(a) * half, spring + sin(a) * rise, 0))
	edge.append(Vector3(half, low, 0))
	edge.append(Vector3(-half, low, 0))
	return edge


## A thin plate the shape of a window, its front at `z`.
static func _panel(clay: StoryClay, edge: PackedVector3Array, z: float, tint: Color) -> void:
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	for point: Vector3 in edge:
		back.append(point + Vector3(0, 0, z - 0.2))
		front.append(point + Vector3(0, 0, z))
	clay.skin([back, front] as Array[PackedVector3Array], tint)


static func _hotel_window(clay: StoryClay, part: String) -> void:
	if part == "view":
		_box(clay, Vector3(0, 13.2, -4.0), Vector3(39.0, 12.6, 0.4), Color("#e0a070"))
		for row: Array in [[-13.0, 11.0, 9.0], [0.0, 14.0, 6.0], [12.5, 12.0, 10.0]]:
			_box(clay, Vector3(row[0], 7.6 + row[2] / 2, -3.6), Vector3(row[1], row[2], 0.6), BRICK)
			_box(clay, Vector3(row[0], 7.9 + row[2], -3.6), Vector3(row[1] * 0.96, 1.0, 0.8), MUSTARD)
		return
	_box(clay, Vector3(0, 3.4, -3.2), Vector3(41.0, 6.8, 2.2), PLUM)
	_box(clay, Vector3(0, 7.0, -2.2), Vector3(42.4, 0.9, 4.2), DARK_WOOD)
	for i: int in 4:
		_box(clay, Vector3(-20.2 + 13.5 * i, 16.2, -2.8), Vector3(0.9, 18.4, 1.0), DARK_WOOD)
	_box(clay, Vector3(0, 25.6, -2.8), Vector3(42.0, 1.4, 1.6), DARK_WOOD)
	for i: int in 10:
		var tint: Color = CREAM if i % 2 else MUSTARD
		_box(clay, Vector3(-18.9 + 4.2 * i, 23.1, -0.9), Vector3(4.2, 0.6, 5.2), tint, Vector3(0.95, 0, 0))
		clay.ball(Vector3(-18.9 + 4.2 * i, 20.5, 0.9), Vector3(4.2, 2.4, 0.5), tint, Vector3.ZERO, 10)


## A soft chair `wide` across, with as many cushions as people.
static func _seat(clay: StoryClay, wide: float, tint: Color, many: int) -> void:
	_legs(clay, wide / 2 - 1.2, 3.0, 1.4, 0.8, DARK_WOOD)
	_box(clay, Vector3(0, 2.6, 0), Vector3(wide - 1.2, 2.8, 8.0), tint)
	clay.ball(Vector3(0, 6.0, -3.2), Vector3(wide - 0.8, 6.4, 2.2), tint, Vector3(-0.12, 0, 0), 14, 0.4)
	for side: float in NpcFigure.SIDES:
		clay.ball(Vector3(side * (wide / 2 - 1.0), 4.0, 0), Vector3(1.9, 4.2, 8.2), tint, Vector3.ZERO, 12, 0.5)
	var each: float = (wide - 3.4) / many
	for i: int in many:
		clay.ball(Vector3((i - (many - 1) * 0.5) * each, 4.3, 0.8), Vector3(each * 0.98, 1.5, 6.2), tint.lightened(0.15) if i == 0 else MUSTARD, Vector3.ZERO, 12, 0.5)


static func _towel_shelf(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 9.4, 10.8, 0), Vector3(0.8, 21.6, 4.4), DARK_WOOD)
	for y: float in [1.4, 8.0, 14.4, 21.2]:
		_box(clay, Vector3(0, y, 0), Vector3(19.4, 0.7, 4.6), WOOD)
	for shelf: int in 3:
		for pile: int in 3:
			for one: int in 3:
				clay.ball(Vector3(-5.9 + 5.9 * pile, [2.3, 8.9, 15.3][shelf] + 1.15 * one, 0.1), Vector3(5.2, 1.3, 3.8), [WHITE, MUSTARD, Color("#7f9a62"), PLUM][(shelf + pile * 2 + one) % 4], Vector3.ZERO, 10, 0.4)


static func _key_cabinet(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 4.0, 0), Vector3(21.6, 8.0, 4.2), DARK_WOOD)
	_box(clay, Vector3(0, 8.2, 0), Vector3(22.0, 0.7, 4.6), WOOD)
	_box(clay, Vector3(0, 13.6, -1.2), Vector3(20.6, 10.8, 1.8), DARK_WOOD)
	for i: int in 15:
		var at := Vector3(-7.8 + 3.9 * (i % 5), 10.6 + 3.1 * (i / 5), -0.3)
		_box(clay, at, Vector3(3.3, 2.5, 0.4), CREAM)
		clay.ball(at + Vector3(0, -0.1, 0.35), Vector3(0.7, 1.5, 0.5), BRASS, Vector3.ZERO, 8)


static func _open_case(clay: StoryClay, long: float, shell: Color, lining: Color) -> void:
	_box(clay, Vector3(0, 0.7, 0.4), Vector3(long, 1.4, 3.2), shell)
	_box(clay, Vector3(0, 1.4, 0.4), Vector3(long - 0.6, 0.2, 2.6), lining)
	_box(clay, Vector3(0, 2.7, -1.4), Vector3(long, 3.4, 0.8), shell)
	_box(clay, Vector3(0, 2.9, -1.0), Vector3(long - 0.6, 2.4, 0.2), lining)


static func _trunk_wall(clay: StoryClay) -> void:
	for i: int in 5:
		_box(clay, Vector3(-20.6 + 10.3 * i, 12.0, 0), Vector3(0.7, 24.0, 4.2), DARK_WOOD)
	for y: float in [0.8, 6.8, 12.8, 18.6]:
		_box(clay, Vector3(0, y, 0), Vector3(41.8, 0.7, 4.3), WOOD)
	for i: int in 40:
		var y: float = [1.1, 7.1, 13.1, 18.9][i / 10]
		var high: float = 3.6 + 0.35 * ((i * 7) % 4)
		_box(clay, Vector3(-18.5 + 4.11 * (i % 10), y + high / 2, 0.1), Vector3(3.7, high, 3.7), TRUNKS[(i * 5 + i / 10) % 6])


static func _bell_case(clay: StoryClay, part: String) -> void:
	match part:
		"glass":
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(side * 5.8, 4.0, 0), Vector3(0.1, 5.1, 5.4), CREAM)
			_box(clay, Vector3(0, 4.0, 2.8), Vector3(11.4, 5.1, 0.1), CREAM)
		"bulb": clay.ball(Vector3(3.4, 6.62, 0), Vector3(1.2, 0.5, 1.2), GLOW, Vector3.ZERO, 10)
		"lid":
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(0, 6.7, side * 2.75), Vector3(12.0, 0.4, 0.5), BRASS)
				_box(clay, Vector3(side * 5.75, 6.7, 0), Vector3(0.5, 0.4, 5.6), BRASS)
			_box(clay, Vector3(3.4, 6.65, 0), Vector3(1.9, 0.45, 5.4), BRASS)
			clay.ball(Vector3(3.4, 7.2, 0), Vector3(0.9, 0.9, 0.9), MUSTARD, Vector3.ZERO, 10)
		_:
			_box(clay, Vector3(0, 0.75, 0), Vector3(12.0, 1.5, 6.0), DARK_WOOD)
			_box(clay, Vector3(0, 1.6, 0), Vector3(11.4, 0.3, 5.4), SOIL)
			clay.disc(Vector3(-4.0, 1.75, 1.3), Vector2(0.8, 0.8), 0.14, BLUE)
			for side: float in NpcFigure.SIDES:
				for back: float in NpcFigure.SIDES:
					_box(clay, Vector3(side * 5.85, 4.0, back * 2.85), Vector3(0.24, 5.2, 0.24), BRASS)


static func _padded_door(clay: StoryClay, part: String) -> void:
	if part == "light":
		_box(clay, Vector3(0, 0.4, 0.5), Vector3(16.8, 0.5, 0.5), GLOW)
		return
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 10.6, 11.0, 0), Vector3(2.6, 22.0, 2.6), DARK_WOOD)
		_box(clay, Vector3(side * 4.75, 10.9, 0.2), Vector3(9.3, 19.8, 1.4), BLUE)
		for i: int in 8:
			clay.ball(Vector3(side * (2.4 + 3.9 * (i % 2)), 3.8 + 4.7 * (i / 2), 1.0), Vector3(3.9, 4.6, 1.2), BLUE.lightened(0.12), Vector3.ZERO, 10, 0.6)
		clay.ball(Vector3(side * 0.9, 10.4, 1.15), Vector3(0.7, 0.7, 0.7), BRASS, Vector3.ZERO, 8)
	_box(clay, Vector3(0, 22.2, 0), Vector3(24.6, 2.0, 2.9), DARK_WOOD)


static func _aerial(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0.6, 0), Vector3(11.0, 1.2, 9.0), DARK_WOOD)
	_box(clay, Vector3(0, 3.4, 0), Vector3(7.0, 4.8, 5.0), VIOLET)
	clay.ball(Vector3(-1.4, 3.8, 2.4), Vector3(2.4, 2.4, 0.8), GLOW, Vector3.ZERO, 12)
	_bar(clay, Vector3(0, 5.6, 0), Vector3(0, 31.0, 0), 0.42, BRASS)
	for i: int in 4:
		var y: float = 14.0 + 5.2 * i
		_bar(clay, Vector3(-6.8 + 1.3 * i, y, 0), Vector3(6.8 - 1.3 * i, y, 0), 0.26, BRASS)
		for side: float in NpcFigure.SIDES:
			clay.ball(Vector3(side * (6.8 - 1.3 * i), y, 0), Vector3.ONE * 1.1, CORAL, Vector3.ZERO, 8)
	clay.ball(Vector3(0, 31.8, 0), Vector3.ONE * 2.0, CORAL, Vector3.ZERO, 12)
	# The listening dish, where the drawn look has its wheel.
	_bar(clay, Vector3(0, 20.0, 0), Vector3(1.2, 20.0, 7.0), 0.4, BRASS)
	clay.ball(Vector3(1.2, 20.0, 6.6), Vector3(11.0, 11.0, 1.8), CREAM, Vector3.ZERO, 16)
	clay.hoop(Vector3(1.2, 20.0, 7.0), Vector2(10.8, 10.8), 0.5, BRASS)
	clay.ball(Vector3(1.2, 20.0, 7.6), Vector3.ONE * 1.4, CORAL, Vector3.ZERO, 10)


static func _radio_bench(clay: StoryClay) -> void:
	_legs(clay, 12.6, 3.2, 7.6, 0.9, DARK_WOOD)
	_box(clay, Vector3(0, 7.8, 0), Vector3(27.4, 0.8, 8.0), WOOD)
	for row: Array in [[-9.4, 6.0, 5.0, VIOLET], [-2.6, 6.2, 4.0, MUSTARD], [3.4, 4.4, 5.4, PLUM], [10.0, 5.4, 4.2, BLUE]]:
		_box(clay, Vector3(row[0], 8.1 + row[2] / 2, -0.8), Vector3(row[1], row[2], 3.8), row[3])
		_box(clay, Vector3(row[0], 8.3 + row[2] * 0.66, 1.1), Vector3(row[1] * 0.7, row[2] * 0.3, 0.3), GLOW)
		clay.ball(Vector3(row[0], 8.3 + row[2] * 0.25, 1.1), Vector3(1.0, 1.0, 0.6), CREAM, Vector3.ZERO, 8)
	_box(clay, Vector3(7.0, 9.9, 1.6), Vector3(0.4, 4.0, 0.4), BRASS)
	_bar(clay, Vector3(-11.4, 13.0, -1.6), Vector3(-12.6, 16.2, -1.6), 0.14, BRASS)
	_box(clay, Vector3(7.0, 11.8, 2.0), Vector3(0.4, 0.3, 1.2), BRASS)


static func _sunrise_window(clay: StoryClay, part: String) -> void:
	match part:
		"sky": _panel(clay, _pane(19.6, 16.0, 10.6, 8.6), 0.3, Color.WHITE)
		"land":
			for row: Array in [[-9.8, 19.0, 1.9], [9.6, 19.4, 2.6]]:
				_box(clay, Vector3(row[0], 8.7 + row[2] / 2, 0.55), Vector3(row[1], row[2], 0.3), Color("#a5684f"))
			clay.ball(Vector3(8.0, 11.3, 0.55), Vector3(14.0, 4.4, 0.3), Color("#8c5a55"), Vector3.ZERO, 14)
		"homes":
			for i: int in 6:
				clay.ball(Vector3(-15.0 + 5.6 * i, 9.7 + 0.5 * (i % 2), 0.8), Vector3(0.4, 0.4, 0.2), GLOW, Vector3.ZERO, 6)
		_:
			_arch(clay, 20.2, 16.0, 11.2, 8.4, 0.9, HONEY)
			_box(clay, Vector3(0, 4.2, 0.7), Vector3(40.4, 8.4, 1.2), WHITE)
			for x: float in [-6.8, 6.8]:
				_box(clay, Vector3(x, 17.2, 1.1), Vector3(0.6, 17.4, 0.6), HONEY)


static func _kettle(clay: StoryClay, part: String) -> void:
	if part == "steam":
		for i: int in 3:
			clay.ball(Vector3(2.2 + 0.5 * (i % 2), 11.7 + 0.9 * i, 0.2), Vector3(0.7 + 0.2 * i, 1.0, 0.5), WHITE, Vector3.ZERO, 8)
		return
	_box(clay, Vector3(0, 4.2, 0), Vector3(9.0, 8.4, 6.2), WHITE)
	_box(clay, Vector3(0, 8.5, 0), Vector3(9.4, 0.5, 6.6), HONEY)
	clay.disc(Vector3(-0.2, 8.9, 0), Vector2(2.0, 2.0), 0.4, IRON)
	clay.ball(Vector3(-0.2, 10.2, 0), Vector3(3.6, 2.8, 3.6), BLUE)
	_bar(clay, Vector3(1.0, 10.0, 0.1), Vector3(1.95, 11.2, 0.2), 0.25, BLUE)
	clay.hoop(Vector3(-0.2, 11.2, 0), Vector2(2.6, 2.4), 0.16, BRASS)


static func _bed(clay: StoryClay) -> void:
	_legs(clay, 7.6, 9.6, 2.4, 1.0, HONEY)
	_box(clay, Vector3(0, 2.6, 0), Vector3(16.6, 1.6, 20.4), HONEY)
	_box(clay, Vector3(0, 5.6, -10.1), Vector3(17.0, 9.0, 0.9), HONEY)
	_box(clay, Vector3(0, 3.3, 10.1), Vector3(17.0, 4.4, 0.9), HONEY)
	clay.ball(Vector3(0, 4.2, 0), Vector3(15.8, 2.6, 19.4), WHITE, Vector3.ZERO, 14, 0.3)
	for i: int in 5:
		_box(clay, Vector3(0, 4.55, -2.0 + 2.5 * i), Vector3(16.2, 2.3, 2.5), QUILT[i])
	for side: float in NpcFigure.SIDES:
		clay.ball(Vector3(side * 3.8, 5.8, -7.2), Vector3(6.6, 1.8, 4.0), WHITE, Vector3(0.25, 0, 0), 12, 0.6)


static func _lamp(clay: StoryClay, part: String) -> void:
	match part:
		"shade": clay.tube([Vector3(0, 12.6, 0), Vector3(0, 15.4, 0)], [2.2, 1.3], WHITE, 14)
		"bulb": clay.ball(Vector3(0, 12.0, 0), Vector3(1.2, 1.4, 1.2), GLOW, Vector3.ZERO, 10)
		_:
			clay.disc(Vector3(0, 0.25, 0), Vector2(1.7, 1.7), 0.5, HONEY)
			_bar(clay, Vector3(0, 0.4, 0), Vector3(0, 12.4, 0), 0.3, BRASS)


static func _stack(clay: StoryClay, x: float, z: float, rows: Array) -> void:
	var y: float = 0.0
	for row: Array in rows:
		_box(clay, Vector3(x, y + row[1] / 2, z), Vector3(row[0], row[1], row[2]), row[3])
		y += row[1] - 0.05


static func _f1(clay: StoryClay) -> void:
	_oval(clay, 2, 30, Vector2(19, 8.5), LEAF_DARK, CREAM)
	_box(clay, Vector3(-68.6, 11.2, -13.5), Vector3(2.8, 0.6, 13.0), WOOD)
	for i: int in 4:
		_pot(clay, Vector3(-68.6, 11.4, -18.0 + 3.1 * i), 1.0, [CLAY, TEAL, SUN][i % 3])
	clay.hoop(Vector3(-69.0, 10.0, 30.5), Vector2(5.0, 5.0), 0.7, LEAF_DARK, Vector3(0, PI / 2, 0))
	_bar(clay, Vector3(-69.6, 12.0, 30.5), Vector3(-68.2, 12.0, 30.5), 0.3, BRASS)
	_stack(clay, 63.5, -12, [[7.0, 2.4, 9.0, ROPE], [6.0, 2.2, 7.6, CREAM]])
	for at: Vector3 in [Vector3(63, 0, 33), Vector3(66, 0, 36)]:
		clay.tube([at + Vector3(0, 0.6, 0), at + Vector3(0, 2.6, 0)], [1.2, 1.5], CLAY, 12)


static func _f2(clay: StoryClay) -> void:
	_oval(clay, 8, 27.5, Vector2(30, 15.5), PLUM, CREAM)
	_box(clay, Vector3(-80.5, 0.1, 0), Vector3(10.4, 0.2, 13), MUSTARD)
	clay.disc(Vector3(-62, 5.1, -23.5), Vector2(3.6, 3.6), 0.5, WOOD)
	clay.tube([Vector3(-62, 1.0, -23.5), Vector3(-62, 5.0, -23.5)], [1.4, 0.5], DARK_WOOD)
	clay.ball(Vector3(-62, 6.0, -23.5), Vector3(1.8, 1.6, 1.8), WHITE, Vector3.ZERO, 10)
	_stack(clay, 79, 34, [[10.4, 4.2, 5.5, PLUM], [8.2, 3.2, 4.6, Color("#7f9a62")], [5.0, 2.0, 3.4, CREAM]])


static func _f3(clay: StoryClay) -> void:
	_box(clay, Vector3(2, 0.1, 25.5), Vector3(36, 0.2, 15), BRICK)
	_box(clay, Vector3(2, 0.2, 25.5), Vector3(30, 0.2, 10), MUSTARD)
	_stack(clay, -43.7, -36.4, [[11.8, 5.6, 5.4, BRICK], [9.2, 4.6, 4.8, MUSTARD], [7.4, 3.6, 4.2, PLUM]])
	_stack(clay, -32.4, -36.4, [[8.2, 7.0, 5.2, TRUNKS[3]], [7.0, 4.0, 4.4, BRICK], [5.2, 2.8, 3.6, TRUNKS[5]]])
	_stack(clay, 59, 29, [[7.8, 4.6, 5.0, CLAY], [6.0, 2.8, 4.0, PLUM]])
	_box(clay, Vector3(63.5, 0.8, -13), Vector3(6.6, 1.6, 7.0), IRON)
	_bar(clay, Vector3(63.5, 1.4, -15.6), Vector3(63.5, 11.0, -15.6), 0.4, BRASS)
	_roll(clay, Vector3(63.5, 12.4, -15.6), 1.9, 0.9, CREAM, 2)
	_box(clay, Vector3(-69.7, 13.0, 30.5), Vector3(0.6, 6.0, 9.0), WOOD)
	for i: int in 6:
		_box(clay, Vector3(-69.3, 14.2 - 2.6 * (i / 3), 27.9 + 2.6 * (i % 3)), Vector3(0.3, 1.7, 1.1), CREAM)


static func _f4(clay: StoryClay) -> void:
	_oval(clay, 10, -7.5, Vector2(19.5, 11.5), NIGHT, BLUE.lightened(0.25))
	for i: int in 8:
		clay.ball(Vector3(-69.4, 10.8 + 7.4 * (i / 4), -26.2 + 7.1 * (i % 4)), Vector3(1.0, 7.2, 7.0), BLUE if (i + i / 4) % 2 else BLUE.lightened(0.2), Vector3.ZERO, 12, 0.4)
	_box(clay, Vector3(45, 3.6, 29), Vector3(20, 1.0, 5.4), WOOD)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(45 + side * 8.4, 1.6, 29), Vector3(1.0, 3.2, 4.8), DARK_WOOD)
		clay.ball(Vector3(45 + side * 5.0, 4.5, 29), Vector3(9.0, 1.6, 5.0), BLUE if side < 0 else MUSTARD, Vector3.ZERO, 12, 0.5)
	clay.tube([Vector3(-59, 2.4, 30), Vector3(-59, 6.4, 30)], [3.4, 3.4], BRICK, 18)
	clay.disc(Vector3(-59, 7.4, 30), Vector2(3.3, 3.3), 0.4, CREAM)


static func _f5(clay: StoryClay) -> void:
	_oval(clay, 2, 27, Vector2(21, 10.5), VIOLET, SUN)
	_box(clay, Vector3(-69.6, 13.8, -17.5), Vector3(0.8, 11.0, 17.0), NIGHT)
	for i: int in 7:
		clay.ball(Vector3(-69.1, 10.4 + 2.9 * (i % 3), -23.5 + 2.0 * i), Vector3(0.3, 0.8, 0.8), GLOW, Vector3.ZERO, 8)
	_roll(clay, Vector3(61, 2.7, 29.5), 2.7, 4.6, WOOD, 0)
	_stack(clay, 63.5, -12, [[7.0, 4.0, 6.0, WOOD], [5.0, 2.0, 4.0, CREAM]])
	clay.disc(Vector3(47.5, 5.0, -6), Vector2(2.0, 2.0), 0.7, VIOLET)
	_bar(clay, Vector3(47.5, 0.4, -6), Vector3(47.5, 4.8, -6), 0.5, BRASS)
	clay.disc(Vector3(47.5, 0.2, -6), Vector2(1.7, 1.7), 0.4, IRON)


static func _top(clay: StoryClay) -> void:
	_oval(clay, -44.5, -15.5, Vector2(16.2, 12.2), CORAL, SUN)
	_box(clay, Vector3(40, 0.1, 9.5), Vector3(26, 0.2, 11.5), BLUE.lightened(0.3))
	_box(clay, Vector3(55.5, 2.7, -17.2), Vector3(6.6, 5.4, 5.0), HONEY)
	for i: int in 3:
		_box(clay, Vector3(54.5, 5.6 + 0.42 * i, -17.2), Vector3(2.7, 0.44, 2.0), QUILT[2 - i])
	_box(clay, Vector3(-68.2, 4.2, 29.5), Vector3(3.0, 8.4, 17.0), HONEY)
	for i: int in 14:
		_box(clay, Vector3(-67.0, 2.0 + 3.8 * (i / 7), 22.8 + 2.2 * (i % 7)), Vector3(1.4, 2.7, 1.7), QUILT[(i * 2) % 5])
	clay.ball(Vector3(-68.2, 9.5, 34.0), Vector3.ONE * 2.7, CLAY)
	_pot(clay, Vector3(-68.2, 8.4, 25.5), 1.0, BLUE)
	_box(clay, Vector3(-47.5, 15.5, -39.7), Vector3(9.6, 1.6, 0.6), HONEY)
	clay.tube([Vector3(-50.3, 14.6, -38.8), Vector3(-50.3, 9.0, -38.4)], [1.0, 1.7], SUN, 10)
	for i: int in 2:
		for side: float in NpcFigure.SIDES:
			clay.ball(Vector3(26.6, 0.4, 4.2 + 4.2 * i + side * 0.75), Vector3(2.5, 0.8, 1.1), [BRICK, BLUE][i], Vector3.ZERO, 10)
