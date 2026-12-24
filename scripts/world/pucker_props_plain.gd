class_name PuckerPropsPlain
extends RefCounted
## The plain look of PuckerProps: the same things in a few simple rounded pieces. Sizes are in 0.1 m and
## measured from the prop's own origin; `piece` moves them onto the part's joint.

const WHITE := Color("#f6eedf")
const CREAM := Color("#efddbb")
const CORAL := Color("#cf5f50")
const TEAL := Color("#3f9290")
const SUN := Color("#e9b24a")
const WOOD := Color("#a9744a")
const DARK_WOOD := Color("#7a5136")
const ROPE := Color("#d9bb88")
const STEEL := Color("#8a9296")
const IRON := Color("#59636a")
const RUST := Color("#c0673a")
const STONE := Color("#bfa98f")
const SETS: Array[Color] = [TEAL, CORAL, SUN]


static func piece(id: String, part: String, at: Vector3) -> ArrayMesh:
	var clay := StoryClay.new()
	clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
	match id:
		"chair": _chair(clay)
		"hut": _hut(clay, part)
		"towel_rack": _towel_rack(clay)
		"sign": _sign(clay)
		"float_line": _float_line(clay)
		"buoy": _buoy(clay)
		"settling_pan": _settling_pan(clay)
		"drum": _drum(clay, part)
		"raft": _raft(clay, part)
		"headwall": _headwall(clay, part)
		"fan": _fan(clay, part)
		"dock": _dock(clay)
		"umbrella": _umbrella(clay, part)
		"float_ring": _ring(clay, Vector3(0, 1.8, 0), 4.25, 1.8, [SUN, WHITE])
		"bathing_cap": _bathing_cap(clay)
		_: _box(clay, Vector3(0, 2.5, 0), Vector3(5, 5, 5), WOOD)
	return clay.mesh()


## A soft box in 80 triangles.
static func _box(clay: StoryClay, at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO) -> void:
	clay.ball(at, size, tint, turn, 8, 0.06)


## A straight round bar, `r` thick, square ended.
static func _bar(clay: StoryClay, from: Vector3, to: Vector3, r: float, tint: Color, sides: int = 8) -> void:
	clay.tube([from, to], [r, r], tint, sides)


## Something round lying along `axis` (0 is x, 2 is z), or standing.
static func _roll(clay: StoryClay, at: Vector3, r: float, long: float, tint: Color, axis: int, sides: int = 14) -> void:
	var was: Transform3D = clay.place
	var lie := Basis.IDENTITY
	if axis == 0:
		lie = Basis(Vector3.BACK, -PI / 2)
	elif axis == 2:
		lie = Basis(Vector3.RIGHT, PI / 2)
	clay.place = was * Transform3D(lie, at)
	clay.disc(Vector3.ZERO, Vector2(r, r), long, tint, sides)
	clay.place = was


## A ring lying flat, painted in eight bands.
static func _ring(clay: StoryClay, at: Vector3, big: float, fat: float, tints: Array[Color], turn := Basis.IDENTITY) -> void:
	for band: int in 8:
		var path: Array = []
		var radii: Array = []
		for i: int in 4:
			var a: float = TAU * (band + i / 3.0) / 8
			path.append(at + turn * Vector3(cos(a) * big, 0, sin(a) * big))
			radii.append(fat)
		clay.tube(path, radii, tints[band % 2], 8)


## An open umbrella: ten flat gores in turn, and a hem.
static func _canopy(clay: StoryClay, top: Vector3, r: float, high: float, tint: Color, turn := Vector3.ZERO) -> void:
	var was: Transform3D = clay.place
	clay.place = was * Transform3D(Basis.from_euler(turn), top)
	for i: int in 10:
		var loops: Array[PackedVector3Array] = []
		for t: Array in [[0.02, 0.0], [0.35, 0.12], [0.7, 0.48], [1.0, 1.0], [1.0, 1.32]]:
			var loop := PackedVector3Array()
			for corner: Array in [[0, 0.0], [1, 0.0], [1, -0.18], [0, -0.18]]:
				var a: float = TAU * (i + corner[0]) / 10
				loop.append(Vector3(cos(a) * r * t[0], corner[1] - high * t[1], sin(a) * r * t[0]) * Vector3(1.0 + corner[1] * 0.08, 1, 1.0 + corner[1] * 0.08))
			loops.append(loop)
		clay.skin(loops, tint if i % 2 == 0 else WHITE)
	clay.place = was


static func _chair(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_bar(clay, Vector3(side * 7.2, 0.4, -6.0), Vector3(side * 4.1, 17.0, -1.4), 0.55, WHITE)
		_bar(clay, Vector3(side * 7.2, 0.4, 7.8), Vector3(side * 4.1, 17.0, 3.8), 0.55, WHITE)
		_bar(clay, Vector3(side * 6.6, 3.4, -5.1), Vector3(side * 5.1, 11.6, 5.1), 0.3, WHITE)
		_box(clay, Vector3(side * 3.55, 17.25, 0.2), Vector3(1.35, 0.5, 6.6), WHITE)
		_bar(clay, Vector3(side * 2.5, 0.3, -9.3), Vector3(side * 2.5, 12.5, -4.7), 0.3, WHITE)
		_bar(clay, Vector3(side * 4.7, 13.9, -2.2), Vector3(side * 4.7, 13.9, 4.5), 0.3, WHITE)
	_bar(clay, Vector3(-5.1, 11.6, 5.1), Vector3(5.1, 11.6, 5.1), 0.3, WHITE)
	_box(clay, Vector3(0, 14.25, 1.1), Vector3(9.6, 0.5, 5.0), WHITE)
	_box(clay, Vector3(0, 12.25, -2.8), Vector3(9.8, 0.5, 3.4), WOOD)
	for i: int in 3:
		_box(clay, Vector3((i - 1) * 2.4, 18.1, 4.0), Vector3(2.1, 8.6, 0.35), WHITE, Vector3(0.15, 0, 0))
	for i: int in 5:
		var up: float = (i + 0.75) / 5.4
		_box(clay, Vector3(0, 12.7 * up, -9.3 + 4.6 * up), Vector3(5.0, 0.4, 0.8), WOOD)
	_bar(clay, Vector3(0, 11.0, 5.5), Vector3(0, 35.0, 6.0), 0.3, DARK_WOOD)
	_canopy(clay, Vector3(0, 34.8, 7.0), 10.0, 4.0, CORAL, Vector3(0.24, 0, 0))
	_ring(clay, Vector3(6.6, 7.4, 1.0), 2.5, 0.65, [CORAL, WHITE], Basis(Vector3.BACK, PI / 2 + 0.18))
	_box(clay, Vector3(-4.3, 15.4, 1.9), Vector3(0.3, 4.8, 2.3), TEAL)


static func _hut(clay: StoryClay, part: String) -> void:
	if part == "flame":
		clay.ball(Vector3(7.0, 15.9, -6.4), Vector3(0.7, 1.2, 0.7), SUN, Vector3.ZERO, 8)
		return
	_box(clay, Vector3(0, 0.5, 0), Vector3(13.4, 1.0, 12.4), DARK_WOOD)
	_box(clay, Vector3(0, 10.4, 0.2), Vector3(11.6, 19.4, 10.2), Color("#4b3a38"))
	for i: int in 5:
		var x: float = (i - 2) * 2.4
		var tint: Color = TEAL.lightened(0.15) if i % 2 == 1 else WHITE
		_box(clay, Vector3(x, 10.6, 5.2), Vector3(2.35, 19.6, 0.8), tint)
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 5.9, 10.6, (i - 2) * 2.12), Vector3(0.8, 19.6, 2.1), tint)
		if absi(i - 2) == 2:
			_box(clay, Vector3(x, 10.6, -5.2), Vector3(2.35, 19.6, 0.8), tint)
		else:
			_box(clay, Vector3(x, 5.4, -5.2), Vector3(2.35, 8.8, 0.8), tint)
			_box(clay, Vector3(x, 19.6, -5.2), Vector3(2.35, 5.4, 0.8), tint)
	_box(clay, Vector3(0, 9.85, -6.1), Vector3(8.0, 0.5, 2.0), WOOD)
	_box(clay, Vector3(-1.3, 10.95, -6.2), Vector3(2.7, 1.8, 1.1), CORAL)
	_box(clay, Vector3(-1.7, 11.05, -6.75), Vector3(1.3, 1.1, 0.2), CREAM)
	_box(clay, Vector3(0, 19.85, -5.75), Vector3(6.8, 3.1, 0.5), CREAM)
	for side: float in NpcFigure.SIDES:
		for face: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 3.2, 21.7, face * 5.25), Vector3(7.6, 2.4, 0.7), WHITE, Vector3(0, 0, -side * 0.60))
		_box(clay, Vector3(side * 3.7, 23.1, 0), Vector3(9.5, 0.7, 14.6), CORAL, Vector3(0, 0, -side * 0.60))
	_box(clay, Vector3(0, 25.6, 0), Vector3(1.3, 0.7, 15.0), WHITE)
	_bar(clay, Vector3(6.0, 18.2, -5.5), Vector3(7.0, 18.2, -6.4), 0.12, IRON, 6)
	_bar(clay, Vector3(7.0, 18.2, -6.4), Vector3(7.0, 17.3, -6.4), 0.12, IRON, 6)
	_bar(clay, Vector3(7.0, 15.0, -6.4), Vector3(7.0, 15.7, -6.4), 0.08, IRON, 6)
	_roll(clay, Vector3(7.0, 14.9, -6.4), 0.78, 0.4, IRON, 1, 10)
	_roll(clay, Vector3(7.0, 17.2, -6.4), 0.8, 0.6, IRON, 1, 10)
	for i: int in 4:
		var way := Vector3(cos(i * PI / 2 + 0.4), 0, sin(i * PI / 2 + 0.4)) * 0.66
		_bar(clay, Vector3(7.0, 15.0, -6.4) + way, Vector3(7.0, 17.0, -6.4) + way, 0.07, IRON, 4)


static func _towel_rack(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		for back: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 7.4, 7.85, back * 2.5), Vector3(0.65, 16.3, 0.65), WHITE)
		_box(clay, Vector3(0, 15.4, side * 2.5), Vector3(15.2, 0.65, 0.45), WHITE)
		_box(clay, Vector3(side * 7.4, 15.75, 0), Vector3(0.4, 0.65, 5.0), WHITE)
	_box(clay, Vector3(0, 16.2, 0), Vector3(15.4, 0.4, 1.6), CORAL)
	var kinds: Array[Color] = [Color("#4fa3a0"), WHITE, SUN, WHITE, CORAL]
	for row: int in 4:
		var y: float = 2.35 + row * 3.35
		_box(clay, Vector3(0, y, 0), Vector3(14.6, 0.3, 4.8), WOOD)
		for pile: int in 5:
			for one: int in 2:
				_box(clay, Vector3((pile - 2) * 2.83, y + 0.66 + one * 1.02, -0.05), Vector3(2.65, 1.03, 4.3), kinds[(pile + row * 2) % 5])


static func _sign(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 5.2, 8.35, 0.3), Vector3(1.0, 17.3, 0.9), WHITE)
		clay.ball(Vector3(side * 5.2, 0.5, 0.3), Vector3(1.8, 1.2, 2.8), CREAM, Vector3.ZERO, 10)
		clay.ball(Vector3(side * 5.2, 17.2, 0.3), Vector3.ONE * 1.2, CORAL, Vector3.ZERO, 10)
		_box(clay, Vector3(side * 6.35, 11.56, -0.45), Vector3(0.62, 8.6, 0.65), TEAL)
	_box(clay, Vector3(0, 11.56, -0.45), Vector3(13.2, 9.0, 0.42), CREAM)
	for y: float in [7.35, 15.78]:
		_box(clay, Vector3(0, y, -0.45), Vector3(13.2, 0.62, 0.7), TEAL)
	for i: int in 5:
		clay.ball(Vector3((i - 2) * 2.0, 16.2, -0.45), Vector3(1.9, 1.9, 0.35), TEAL.lightened(0.15), Vector3.ZERO, 10)


static func _float_line(clay: StoryClay) -> void:
	_bar(clay, Vector3(-29.0, 1.0, 0), Vector3(29.0, 1.0, 0), 0.13, ROPE, 5)
	var dyes: Array[Color] = [CORAL, WHITE, TEAL.lightened(0.15), SUN, WHITE]
	for i: int in 13:
		var big: float = 1.0 if i % 2 == 0 else 0.82
		clay.ball(Vector3((i - 6) * 4.5, 1.05, 0.5 * sin((i - 6) * 0.495)), Vector3(3.0, 2.1, 2.1) * big, dyes[i % 5], Vector3.ZERO, 12, 0.7)


static func _buoy(clay: StoryClay) -> void:
	clay.disc(Vector3(0, 1.1, 0), Vector2(2.45, 2.45), 2.2, TEAL)
	clay.disc(Vector3(0, 2.5, 0), Vector2(2.6, 2.6), 0.7, WHITE)
	clay.tube([Vector3(0, 2.9, 0), Vector3(0, 6.3, 0)], [2.35, 1.2], CORAL, 16)
	for back: float in NpcFigure.SIDES:
		clay.ball(Vector3(0, 3.95, back * 2.15), Vector3(1.9, 1.9, 0.5), WHITE, Vector3(-back * 0.327, 0, 0), 14)
	clay.hoop(Vector3(0, 7.5, 0), Vector2(1.2, 1.2), 0.14, STEEL)


static func _settling_pan(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0.4, 0), Vector3(23.2, 0.8, 13.8), IRON)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(0, 2.1, side * 6.9), Vector3(24.0, 3.4, 0.5), STEEL)
		_box(clay, Vector3(side * 11.7, 2.1, 0), Vector3(0.5, 3.4, 14.0), STEEL)
	for band: int in 5:  # The mud's lines, one inside the other.
		var tint: Color = Color("#ebb274") if band % 2 == 1 else RUST.darkened(0.08 * band)
		clay.disc(Vector3(0.28 * band, 1.25 + 0.06 * band, 0), Vector2(11.6 - band * 1.8, 6.8 - band * 1.05), 0.8, tint, 20)
	clay.disc(Vector3(2.0, 1.65, 0), Vector2(3.0, 1.6), 0.7, Color("#c2483f"), 18)
	_bar(clay, Vector3(-12.3, 3.05, 3.0), Vector3(-10.6, 3.05, 3.0), 0.6, IRON)


static func _drum(clay: StoryClay, part: String) -> void:
	var axle := Vector3(-1.2, 8.6, 0)
	match part:
		"body":
			for x: float in [-9.2, 6.0, 10.6]:
				for side: float in NpcFigure.SIDES:
					_bar(clay, Vector3(x, 0.45, side * 6.2), Vector3(x, 9.0, side * 0.7), 0.45, WOOD)
				_box(clay, Vector3(x, 2.7, 0), Vector3(0.6, 0.8, 9.8), WOOD)
				_box(clay, Vector3(x, 8.7, 0), Vector3(0.8, 1.3, 2.0), WOOD)
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(0.7, 1.25, side * 5.65), Vector3(21.2, 0.8, 0.7), DARK_WOOD)
				_box(clay, Vector3(8.28 + side * 1.05, 15.1, 4.2), Vector3(0.3, 1.1, 9.5), WOOD)
				_bar(clay, Vector3(8.28 + side * 1.2, 0.4, 8.2), Vector3(8.28 + side * 0.9, 14.8, 7.4), 0.27, DARK_WOOD, 6)
			_box(clay, Vector3(8.28, 14.7, 4.2), Vector3(2.1, 0.3, 9.5), WOOD)
		"wheel":
			_bar(clay, Vector3(-10.0, 8.6, 0), Vector3(11.4, 8.6, 0), 0.36, IRON)
			for i: int in 9:
				var a: float = TAU * i / 9
				_box(clay, axle + Vector3(0, cos(a), sin(a)) * 4.75, Vector3(13.0, 0.4, 1.4), WOOD, Vector3(a, 0, 0))
			for x: float in [-7.3, 5.0]:
				clay.hoop(Vector3(x, 8.6, 0), Vector2(9.9, 9.9), 0.3, STEEL, Vector3(0, PI / 2, 0))
				for i: int in 2:
					_box(clay, Vector3(x, 8.6, 0), Vector3(0.4, 9.6, 0.5), DARK_WOOD, Vector3(i * PI / 2, 0, 0))
			for x: float in [7.0, 9.55]:
				clay.hoop(Vector3(x, 8.6, 0), Vector2(10.4, 10.4), 0.35, TEAL, Vector3(0, PI / 2, 0))
			for i: int in 8:
				var a: float = TAU * i / 8
				_box(clay, Vector3(8.28, 8.6, 0) + Vector3(0, cos(a), sin(a)) * 5.5, Vector3(2.35, 1.7, 0.3), CORAL if i == 0 else WHITE, Vector3(a, 0, 0))
		"stones":
			for i: int in 9:
				clay.ball(axle + Vector3(-5.2 + i * 1.3, -3.75, 1.6 * sin(i * 2.4)), Vector3(2.1, 1.8, 2.0), Color("#ede3ce"), Vector3(0, i, 0), 9, 0.8)
		"trickle":
			_box(clay, Vector3(8.28, 15.0, 4.2), Vector3(1.8, 0.2, 9.4), Color("#d98a72"))
			_box(clay, Vector3(8.28, 13.2, -1.5), Vector3(1.6, 3.2, 0.3), Color("#e2a088"))


static func _raft(clay: StoryClay, part: String) -> void:
	if part == "reel":
		_roll(clay, Vector3(4.5, 9.0, 6.0), 1.25, 2.8, ROPE, 0)
		for side: float in NpcFigure.SIDES:
			_roll(clay, Vector3(4.5 + side * 1.45, 9.0, 6.0), 1.7, 0.25, CORAL, 0)
		_bar(clay, Vector3(1.9, 9.0, 6.0), Vector3(7.4, 9.0, 6.0), 0.18, IRON, 6)
		_box(clay, Vector3(7.4, 9.6, 6.0), Vector3(0.3, 1.5, 0.4), WOOD)
		return
	for x: float in NpcFigure.SIDES:
		for z: float in NpcFigure.SIDES:
			_roll(clay, Vector3(x * 6.6, 2.1, z * 4.8), 2.1, 8.6, CORAL if x * z > 0 else TEAL, 2)
	for x: int in 3:
		_box(clay, Vector3((x - 1) * 6.0, 3.95, 0), Vector3(1.0, 1.0, 19.2), DARK_WOOD)
	for i: int in 8:
		_box(clay, Vector3(0, 4.65, (i - 3.5) * 2.48), Vector3(19.6, 0.62, 2.4), WOOD.lightened(0.08 * (i % 2)))
	for side: float in NpcFigure.SIDES:
		_bar(clay, Vector3(4.5 + side * 2.1, 4.9, 6.0), Vector3(4.5 + side * 2.1, 9.3, 6.0), 0.3, WOOD, 6)
	clay.tube([Vector3(4.5, 4.9, 1.6), Vector3(4.5, 11.0, 0.4), Vector3(4.5, 12.1, -4.5), Vector3(4.5, 12.1, -9.2)], [0.35, 0.35, 0.32, 0.3], DARK_WOOD, 7)
	_bar(clay, Vector3(4.5, 11.8, -9.3), Vector3(4.5, 8.5, -9.3), 0.09, ROPE, 5)
	clay.ball(Vector3(4.5, 8.1, -9.3), Vector3(0.8, 1.5, 0.8), IRON, Vector3.ZERO, 8)
	_box(clay, Vector3(-4.8, 6.4, 4.2), Vector3(4.8, 3.3, 4.0), WHITE)


static func _headwall(clay: StoryClay, part: String) -> void:
	match part:
		"body":
			for row: int in 5:
				var y: float = 1.85 + row * 3.7
				var from: float = -20.2
				var wides: Array = [6.0, 4.4, 5.2, 4.4, 6.0, 5.6, 4.6, 4.2] if row == 4 else [4.2, 5.6, 4.6, 5.4, 3.6, 4.4] if row % 2 == 0 else [5.8, 4.4, 5.4, 4.6, 4.8, 2.8]
				if row < 4:
					clay.ball(Vector3(18.2, y, 1.2), Vector3(4.2, 3.95, 7.0), STONE.darkened(0.05 * row), Vector3.ZERO, 10, 0.3)
				for i: int in wides.size():
					clay.ball(Vector3(from + wides[i] / 2, y, 1.2), Vector3(wides[i] + 0.2, 3.95, 7.0), STONE.darkened(0.06 * ((i * 3 + row) % 4)), Vector3.ZERO, 10, 0.3)
					from += wides[i]
			_box(clay, Vector3(0, 19.0, 1.2), Vector3(40.6, 1.9, 8.2), Color("#d3c0a6"))
			_box(clay, Vector3(11.8, 7.5, 3.4), Vector3(9.6, 15.0, 0.6), Color("#2a2428"))
			for y: float in [3.0, 11.6]:
				_box(clay, Vector3(16.3, y, -2.3), Vector3(1.6, 0.9, 1.2), IRON)
			for i: int in 3:
				var at := Vector3([-14.2, -6.0, 2.2][i], 8.0, 0)
				var mouth: float = [-6.8, -7.6, -7.0][i]
				_roll(clay, at + Vector3(0, 0, mouth / 2 - 0.45), 2.35, -mouth - 2.3, STEEL, 2)
				_roll(clay, at + Vector3(0, 0, mouth + 0.5), 2.95, 0.6, STEEL, 2)
				_roll(clay, at + Vector3(0, 0, mouth + 0.25), 2.15, 0.3, Color("#2b2326"), 2)
				_box(clay, at + Vector3(0, -4.6, -2.45), Vector3(2.2, 4.8, 0.5), RUST)
		"door":
			_box(clay, Vector3(11.85, 7.4, -2.85), Vector3(7.8, 14.0, 0.5), Color("#7d8a8c"))
			for y: float in [3.0, 11.6]:
				_box(clay, Vector3(12.0, y, -3.2), Vector3(7.2, 0.9, 0.3), IRON)
			clay.hoop(Vector3(10.2, 7.4, -3.6), Vector2(2.3, 2.3), 0.18, RUST)
			_box(clay, Vector3(10.2, 7.4, -3.6), Vector3(2.3, 0.3, 0.2), RUST)
			_bar(clay, Vector3(10.2, 7.4, -3.0), Vector3(10.2, 7.4, -3.7), 0.22, IRON, 6)
		"moss":
			for i: int in 12:
				clay.ball(Vector3(-18.2 + i * 3.3, 19.8, 1.0 + 1.6 * sin(i * 2.1)), Vector3(3.2, 1.0, 3.0), Color("#6f9a4e").lightened(0.1 * (i % 3)), Vector3.ZERO, 8)
				if i < 7 or i == 11:
					clay.ball(Vector3(-18.2 + i * 3.3, 18.0 - 1.3 * (i % 3), -2.7), Vector3(1.9, 2.6, 1.6), Color("#86ae58"), Vector3.ZERO, 8)


static func _fan(clay: StoryClay, part: String) -> void:
	var mid := Vector3(0, 10, 0)
	if part == "blades":
		_bar(clay, mid, mid + Vector3(0, 0, 2.2), 0.35, IRON)
		_roll(clay, mid, 2.0, 2.4, CORAL, 2)
		for i: int in 6:
			var a: float = TAU * i / 6
			var was: Transform3D = clay.place
			clay.place = was * Transform3D(Basis(Vector3.BACK, a), mid)
			clay.ball(Vector3(0, 4.5, 0), Vector3(4.9, 6.7, 0.35), Color("#a6d2ff") if i % 2 else Color("#2f88ff"), Vector3(0, 0.5, 0), 12)
			clay.place = was
		return
	for z: float in [-1.3, 0.0, 1.3]:
		clay.hoop(mid + Vector3(0, 0, z), Vector2(16.9, 16.9), 0.3, WHITE if z != 0.0 else Color("#24505e"), Vector3.ZERO, 32)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 6.9, 2.4, 0), Vector3(1.4, 4.6, 2.8), Color("#3e6f6b"))
		_box(clay, Vector3(side * 7.2, 0.35, 0), Vector3(2.4, 0.7, 5.6), Color("#3e6f6b"))
		for r: float in [4.4, 10.4]:
			clay.hoop(mid + Vector3(0, 0, side * 2.0), Vector2(r, r), 0.09, STEEL, Vector3.ZERO, 20)
		for i: int in 3:
			var way := Vector3(cos(i * PI / 3 + 0.13), sin(i * PI / 3 + 0.13), 0) * 8.3
			_bar(clay, mid - way + Vector3(0, 0, side * 2.0), mid + way + Vector3(0, 0, side * 2.0), 0.085, STEEL, 5)
			for end: float in NpcFigure.SIDES:
				_bar(clay, mid + way * end + Vector3(0, 0, side * 1.2), mid + way * end + Vector3(0, 0, side * 2.1), 0.1, STEEL, 5)
	_bar(clay, Vector3(4.4, 7.4, -2.05), Vector3(4.4, 6.2, -2.6), 0.06, ROPE, 4)
	_box(clay, Vector3(4.4, 5.45, -2.65), Vector3(2.7, 1.7, 0.14), Color("#f3e4c0"), Vector3(0, 0, 0.06))


static func _dock(clay: StoryClay) -> void:
	for i: int in 15:
		_box(clay, Vector3(0, 6.9, (i - 7) * 3.9 + 0.6), Vector3(15.2, 0.6, 3.75), WOOD.lightened(0.09 * (i % 2)))
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 5.0, 6.1, 0.6), Vector3(1.0, 1.1, 57.0), DARK_WOOD)
		for j: int in 4:
			var tall: float = 11.0 if j in [0, 3] else 9.0
			_roll(clay, Vector3(side * 7.1, tall / 2, -27.2 + j * 18.13), 0.8, tall, WOOD.darkened(0.12), 1, 10)
		_bar(clay, Vector3(side * 7.1, 8.0, -27.0), Vector3(side * 7.1, 8.0, 27.0), 0.14, ROPE, 5)
		clay.tube([Vector3(side * 2.2, 0.2, -29.5), Vector3(side * 2.2, 10.0, -29.5), Vector3(side * 2.2, 10.6, -28.0), Vector3(side * 2.2, 7.2, -27.0)], [0.24, 0.24, 0.24, 0.24], WHITE, 7)
	for i: int in 3:
		_box(clay, Vector3(0, 1.2 + i * 2.0, -29.4), Vector3(4.4, 0.4, 0.75), WHITE)


static func _umbrella(clay: StoryClay, part: String) -> void:
	if part == "body":
		clay.disc(Vector3(0, 0.12, 0), Vector2(10.6, 10.6), 0.24, Color("#cba36c"), 28)
		clay.ball(Vector3(0, 0.6, 0), Vector3(3.4, 1.2, 3.4), STONE, Vector3.ZERO, 10)
		_bar(clay, Vector3(0, 0.3, 0), Vector3(0, 23.8, 0), 0.28, DARK_WOOD)
		return
	var tint: Color = SETS[int(part.get_slice("_", 1))]
	match part.get_slice("_", 0):
		"open":
			_canopy(clay, Vector3(0, 23.4, 0), 11.2, 3.8, tint)
		"furled":
			clay.tube([Vector3(0, 11.0, 0), Vector3(0, 12.5, 0), Vector3(0, 16.5, 0), Vector3(0, 23.4, 0)], [1.0, 1.25, 0.8, 0.3], tint, 10)
			clay.disc(Vector3(0, 16.4, 0), Vector2(0.95, 0.95), 0.5, WHITE, 10)
		"towel":
			_box(clay, Vector3(4.3, 0.32, -1.4), Vector3(5.8, 0.2, 13.0), WHITE, Vector3(0, 0.12, 0))
			for side: float in NpcFigure.SIDES:
				_box(clay, Vector3(4.3, 0.38, -1.4) + Vector3(side * 1.7, 0, side * -0.2), Vector3(1.1, 0.2, 12.8), tint, Vector3(0, 0.12, 0))
			_bar(clay, Vector3(1.4, 1.1, 5.2), Vector3(5.8, 1.1, 5.2), 0.75, tint)


static func _bathing_cap(clay: StoryClay) -> void:
	var loops: Array[PackedVector3Array] = []
	for row: Array in [[-0.10, 0.93], [-0.12, 1.0], [0.25, 0.97], [0.55, 0.835], [0.8, 0.60], [0.96, 0.28]]:
		var loop := PackedVector3Array()
		for i: int in 22:
			var a: float = TAU * i / 22
			var low: float = maxf(0.0, 0.35 * sin(a)) * (1.0 - clampf(row[0], 0.0, 1.0))
			loop.append(Vector3(cos(a) * row[1] * 4.2, -3.5 + (row[0] - low + 0.1) * 4.15, 0.15 + sin(a) * row[1] * 4.3))
		loops.append(loop)
	clay.skin(loops, WHITE)
	for row: int in 3:
		var many: int = 13 - row * 3
		for i: int in many:
			var a: float = TAU * (i + 0.5 * (row % 2)) / many
			var up: float = 0.30 + row * 0.42
			clay.ball(Vector3(cos(a) * cos(up) * 4.2, -3.5 + sin(up) * 4.15, 0.15 + sin(a) * cos(up) * 4.3), Vector3(1.7, 1.2, 1.7), WHITE.darkened(0.03 * (i % 2)), Vector3.ZERO, 8)
	clay.ball(Vector3(3.9, -2.2, -1.7), Vector3(1.0, 1.4, 1.4), CORAL, Vector3(0, 0.4, 0), 10)
