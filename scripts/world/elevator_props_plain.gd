class_name ElevatorPropsPlain
extends PuckerPropsPlain
## The plain look of ElevatorProps: the same things in a few simple rounded pieces. Sizes are in 0.1 m and
## measured from the piece's own origin; `piece` moves them onto the part's joint. The front is +Z.

const PLUM := Color("#7b3152")
const PLUM_LIT := Color("#96466a")
const BRASS := Color("#d9a043")
const BRASS_DARK := Color("#a06e30")
const DULL := Color("#7f6238")
const BRIGHT := Color("#ffe79a")
const PAPER := Color("#fff6df")
const INK := Color("#3a2a33")
const SEA_GLASS := Color("#7fd6c6")
const LIT := Color("#ffdc94")
const RED := Color("#a33a2e")
const FLOORS: Array[Color] = [Color("#6e9a55"), Color("#d6a23c"), Color("#b4533a"), Color("#4f7da6"), Color("#8563a6")]
const ROCK_TONES: Dictionary[String, float] = {"rock_a": 0.84, "rock_b": 0.93, "rock_c": 0.73}


static func piece(id: String, part: String, at: Vector3) -> ArrayMesh:
	var clay := StoryClay.new()
	clay.place = Transform3D(Basis.IDENTITY, -at / StoryClay.UNIT_M)
	match id:
		"door": _door(clay, part)
		"car": _car(clay, part)
		"shaft": _shaft(clay, part)
		"lever": _lever(clay, part)
		"bell": _bell(clay, part)
		"key_board": _key_board(clay)
		"drum_house": _drum_house(clay, part)
		"tag_board": _tag_board(clay)
		"weight_rack": _weight_rack(clay, part)
		"recorder": _recorder(clay, part)
		"barometer": _barometer(clay, part)
		"tubes": _tubes(clay)
		"port": _port(clay)
		"gauge": _gauge(clay, part)
		"plate": _plate(clay)
		"call_button": _call_button(clay, part)
		"landing": _landing(clay, part)
		"stairs_door": _stairs_door(clay)
		_: _box(clay, Vector3(0, 2.5, 0), Vector3(5, 5, 5), WOOD)
	return clay.mesh()


static func _door(clay: StoryClay, part: String) -> void:
	if part != "body":
		var side: float = -1.0 if part == "leaf_l" else 1.0
		_box(clay, Vector3(side * 3.75, 10.4, -0.6), Vector3(7.4, 20.6, 0.7), BRASS)
		_box(clay, Vector3(side * 3.75, 4.2, -0.2), Vector3(5.6, 5.4, 0.3), PLUM)
		_bar(clay, Vector3(side * 0.62, 7.4, 0.3), Vector3(side * 0.62, 13.0, 0.3), 0.18, BRIGHT)
		_box(clay, Vector3(side * 0.62, 10.2, 0.0), Vector3(0.3, 1.0, 0.8), BRIGHT)
		if part == "leaf_r":
			_box(clay, Vector3(3.75, 13.6, 0.4), Vector3(6.2, 3.8, 0.8), PAPER, Vector3(0, 0, -0.05))
		return
	for i: int in 4:
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 12.0, i * 5.6 + 2.9, 0), Vector3(6.0, 5.8, 5.6), VallesLook.BANDS[i % 2])
	for i: int in 7:
		var a: float = PI * i / 6
		_box(clay, Vector3(cos(a) * 11.0, 21.6 + sin(a) * 10.3, 0), Vector3(4.0, 6.2, 5.4), VallesLook.BANDS[0 if i % 2 else 2], Vector3(0, 0, a))
	_box(clay, Vector3(0, 11.0, -2.5), Vector3(18.6, 22.0, 0.8), INK)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 8.7, 10.8, 1.4), Vector3(2.6, 21.6, 2.6), PLUM)
		_box(clay, Vector3(side * 8.7, 1.0, 1.4), Vector3(3.2, 2.0, 3.0), BRASS)
	var hood: Array = []
	for i: int in 9:
		hood.append(Vector3(cos(PI * i / 8) * 8.7, 21.4 + sin(PI * i / 8) * 8.7, 1.2))
	clay.tube(hood, [1.3, 1.3, 1.3, 1.3, 1.3, 1.3, 1.3, 1.3, 1.3], PLUM, 8)
	_half_sun(clay, Vector3(0, 21.6, 0.9), 7.4)
	_box(clay, Vector3(0, 21.3, 0.6), Vector3(15.4, 1.0, 2.0), BRASS)
	_box(clay, Vector3(0, 0.15, 1.0), Vector3(16.2, 0.3, 3.8), BRASS)


## Sea-green glass over a door, with brass rays.
static func _half_sun(clay: StoryClay, at: Vector3, r: float) -> void:
	for i: int in 5:
		var a: float = PI * (i + 0.5) / 5
		_box(clay, at + Vector3(cos(a), sin(a), 0) * r * 0.55, Vector3(r * 0.78, r * 0.36, 0.4), SEA_GLASS, Vector3(0, 0, a))
	for i: int in 6:
		var a: float = PI * i / 5
		_bar(clay, at, at + Vector3(cos(a), sin(a), 0) * r, 0.24, BRASS, 6)


static func _car(clay: StoryClay, part: String) -> void:
	if part == "lattice":
		for i: int in 12:
			for face: float in NpcFigure.SIDES:
				var from := Vector3((i % 4) * 3.75, 4.9 + 7.3 * floori(i / 4.0) - face * 3.6, face * 0.1)
				_bar(clay, from, from + Vector3(3.75, face * 7.2, 0), 0.14, BRASS, 6)
		return
	if part == "post":
		_box(clay, Vector3(0, 12.1, 0), Vector3(0.42, 24.2, 0.5), BRASS)
		return
	_box(clay, Vector3(0, 0.0, 0), Vector3(64, 0.2, 64), PLUM)
	for i: int in 6:
		for j: int in 6:
			var tile: Color = Color("#e2cba0") if (i + j) % 2 == 0 else Color("#a9656a")
			_box(clay, Vector3((i - 2.5) * 9.2, 0.12, (j - 2.5) * 9.2), Vector3(9.0, 0.2, 9.0), tile)
	for k: int in 4:
		_bay(clay, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-30, 0, 22.5 - 15.0 * k)))
	for side: float in NpcFigure.SIDES:
		_bay(clay, Transform3D(Basis.IDENTITY, Vector3(side * 22.5, 0, -30)))
		_box(clay, Vector3(side * 16.2, 15.6, -29.9), Vector3(2.0, 31.0, 1.4), PLUM)
		_bar(clay, Vector3(30.9, 0, side * 30.8), Vector3(30.9, 8.6 if side > 0 else 31.4, side * 30.8), 0.45, BRASS)
		clay.ball(Vector3(side * 16.2, 19.2, -28.4), Vector3(2.0, 2.2, 2.0), LIT, Vector3.ZERO, 10)
	for z: float in [15.0, 0.0, -15.0]:
		_box(clay, Vector3(-29.9, 15.6, z), Vector3(1.4, 31.0, 2.0), PLUM)
	clay.ball(Vector3(-28.4, 19.2, 15.0), Vector3(2.0, 2.2, 2.0), LIT, Vector3.ZERO, 10)
	clay.ball(Vector3(-28.4, 19.2, -15.0), Vector3(2.0, 2.2, 2.0), LIT, Vector3.ZERO, 10)
	_box(clay, Vector3(0, 27.8, -31.0), Vector3(30.6, 6.6, 2.0), PLUM)
	_box(clay, Vector3(0, 27.8, -30.0), Vector3(23.0, 3.8, 0.4), CREAM)
	_box(clay, Vector3(0, 31.3, -30.7), Vector3(64, 1.4, 2.6), BRASS)
	_box(clay, Vector3(-30.7, 31.3, 0), Vector3(2.6, 1.4, 64), BRASS)
	_box(clay, Vector3(30.9, 2.0, 0), Vector3(1.6, 4.0, 63.4), PLUM)
	_box(clay, Vector3(0, 0.2, 31.2), Vector3(63.6, 0.4, 1.4), BRASS)
	_box(clay, Vector3(0, 0.12, -31.0), Vector3(30.4, 0.24, 2.2), BRASS)
	_bar(clay, Vector3(-29.9, 18.35, 7.5), Vector3(-28.9, 18.35, 7.5), 0.12, BRASS)
	for i: int in 4:
		var a: float = PI / 4 + i * PI / 2
		_bar(clay, Vector3(-24.5 + 2.1 * cos(a), 0, 21.5 + 2.1 * sin(a)), Vector3(-24.5 + 1.3 * cos(a), 3.6, 21.5 + 1.3 * sin(a)), 0.24, WOOD, 6)
	clay.disc(Vector3(-24.5, 3.85, 21.5), Vector2(2.1, 2.1), 0.7, PLUM_LIT, 14)


static func _bay(clay: StoryClay, at: Transform3D) -> void:
	var was: Transform3D = clay.place
	clay.place = was * at
	_box(clay, Vector3(0, 15.6, -1.0), Vector3(15.0, 31.2, 2.0), PLUM)
	_box(clay, Vector3(0, 19.2, 0.0), Vector3(12.4, 14.4, 0.4), CREAM)
	_box(clay, Vector3(0, 5.4, 0.0), Vector3(12.4, 6.6, 0.4), PLUM_LIT)
	_box(clay, Vector3(0, 10.0, 0.0), Vector3(15.0, 0.6, 0.6), BRASS)
	_box(clay, Vector3(0, 11.0, 0.7), Vector3(13.0, 0.6, 0.6), BRASS)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 5.4, 10.8, 0.4), Vector3(0.4, 0.5, 1.0), BRASS)
	clay.place = was


static func _shaft(clay: StoryClay, part: String) -> void:
	if part.begins_with("rock"):
		var tone: float = ROCK_TONES[part]
		var step: float = 0.6 if part == "rock_b" else 0.0
		for i: int in 5:
			var shade: float = tone * (1.0 - 0.09 * ((i + int(step * 5)) % 3))
			_box(clay, Vector3((i - 2) * 7.4 + step, 2.5, -3.9), Vector3(7.5, 5.0, 1.8), Color(shade, shade, shade))
		for side: float in NpcFigure.SIDES:
			_box(clay, Vector3(side * 18.4, 2.5, -0.2), Vector3(1.4, 5.0, 9.0), Color(tone, tone, tone))
		return
	if part.begins_with("stop"):
		_stop_slice(clay, int(part.right(1)))
		return
	_box(clay, Vector3(0, 31.0, 0), Vector3(40, 2.0, 10), PLUM)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 19.5, 10.4, 0), Vector3(1.0, 41.0, 10), PLUM)
		_bar(clay, Vector3(side * 14.2, -14.8, 3.0), Vector3(side * 14.2, 30.4, 3.0), 0.35, BRASS)


## One of five courses of a landing seen from the shaft.
static func _stop_slice(clay: StoryClay, slice: int) -> void:
	if slice == 4:
		_box(clay, Vector3(0, 2.0, -1.0), Vector3(23.0, 4.0, 6.4), PLUM)
		_box(clay, Vector3(0, 0.5, 0.2), Vector3(23.4, 0.7, 5.0), BRASS)
		_box(clay, Vector3(0, 2.2, 2.2), Vector3(4.4, 1.6, 0.4), SEA_GLASS)
		return
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 9.7, 2.5, -1.0), Vector3(3.6, 5.0, 6.4), PLUM)
		_box(clay, Vector3(side * 3.95, 2.5, -0.4), Vector3(8.1, 5.0, 1.2), PLUM_LIT)
		_box(clay, Vector3(side * 8.0, 2.5, 1.7), Vector3(0.5, 5.0, 1.2), BRASS)
		if slice in [1, 2]:
			_box(clay, Vector3(side * 3.9, 2.5, 0.15), Vector3(4.2, 5.0, 0.3), LIT)
	if slice == 0:
		_box(clay, Vector3(0, 0.5, -0.8), Vector3(24.0, 1.0, 7.4), STONE)


static func _lever(clay: StoryClay, part: String) -> void:
	if part == "arm":
		_bar(clay, Vector3(0, 6.0, 1.2), Vector3(0, 11.0, 1.2), 0.28, BRASS)
		clay.ball(Vector3(0, 11.3, 1.2), Vector3(1.6, 1.6, 1.6), BRASS, Vector3.ZERO, 12)
		return
	_box(clay, Vector3(0, 0.35, 0), Vector3(8.6, 0.7, 4.6), BRASS_DARK)
	_box(clay, Vector3(0, 3.2, 0), Vector3(7.8, 5.6, 3.8), PLUM)
	_box(clay, Vector3(0, 6.0, -0.2), Vector3(8.2, 0.5, 4.0), BRASS)
	for i: int in 13:
		var a: float = -1.2 + 0.2 * i
		_box(clay, Vector3(sin(a) * 2.6, 6.0 + cos(a) * 2.6, -0.8), Vector3(1.15, 5.2, 0.8), PLUM, Vector3(0, 0, -a))
		_box(clay, Vector3(sin(a) * 4.25, 6.0 + cos(a) * 4.25, -0.4), Vector3(0.95, 1.5, 0.5), CREAM, Vector3(0, 0, -a))
	for i: int in range(1, 7):
		var a: float = ElevatorProps.NOTCH_STEP * i - ElevatorProps.NOTCH_FIRST
		_box(clay, Vector3(sin(a) * 4.25, 6.0 + cos(a) * 4.25, -0.12), Vector3(0.5, 1.15, 0.12), BRIGHT if i == 6 else DULL, Vector3(0, 0, -a))
		_box(clay, Vector3(sin(a) * 4.25, 6.0 + cos(a) * 4.25, -0.06), Vector3(0.26, 0.85, 0.12), INK, Vector3(0, 0, -a))
	clay.ball(Vector3(0, 6.2, 0.2), Vector3(2.6, 2.0, 1.4), BRASS, Vector3.ZERO, 12)


static func _bell(clay: StoryClay, part: String) -> void:
	if part == "hammer":
		_bar(clay, Vector3(2.7, -1.0, 0.85), Vector3(2.25, 1.1, 0.85), 0.13, BRASS, 6)
		_bar(clay, Vector3(1.75, 1.12, 0.85), Vector3(2.5, 1.29, 0.85), 0.32, DARK_WOOD, 8)
		_roll(clay, Vector3(2.7, -1.0, 0.85), 0.3, 0.3, BRASS, 2, 8)
		return
	_box(clay, Vector3(0, 0, 0.15), Vector3(6.8, 5.2, 0.3), PLUM)
	_roll(clay, Vector3(-0.7, 0.1, 0.6), 0.5, 1.0, BRASS_DARK, 2, 8)
	_roll(clay, Vector3(-0.7, 0.1, 0.95), 2.04, 0.5, BRASS, 2, 18)
	clay.ball(Vector3(-0.7, 0.1, 1.1), Vector3(3.3, 3.3, 1.8), BRASS, Vector3.ZERO, 14)
	_roll(clay, Vector3(2.7, -1.0, 0.4), 0.4, 0.8, BRASS, 2, 8)


static func _key_board(clay: StoryClay) -> void:
	_box(clay, Vector3(0, -0.1, 0.17), Vector3(10.0, 4.6, 0.34), DARK_WOOD)
	_box(clay, Vector3(0, -0.1, 0.33), Vector3(9.0, 3.9, 0.12), PLUM)
	for i: int in 6:
		var x: float = -4.0 + 1.6 * i
		_bar(clay, Vector3(x, 0.95, 0.3), Vector3(x, 0.85, 0.95), 0.1, BRASS, 6)
		if i == 5:
			_box(clay, Vector3(x, -0.35, 0.85), Vector3(1.28, 2.6, 0.3), PAPER)
			_box(clay, Vector3(x, 0.55, 1.0), Vector3(1.32, 0.9, 0.2), Color.WHITE)
			_box(clay, Vector3(x, 0.2, 1.08), Vector3(1.33, 0.1, 0.1), PLUM_LIT)
		else:
			clay.hoop(Vector3(x, 0.45, 0.8), Vector2(0.72, 0.90), 0.1, BRASS, Vector3.ZERO, 8)
			_bar(clay, Vector3(x, 0.15, 0.8), Vector3(x, -1.5, 0.8), 0.1, BRASS, 6)
			_box(clay, Vector3(x + 0.16, -1.3, 0.8), Vector3(0.4, 0.3, 0.12), BRASS)
			_box(clay, Vector3(x - 0.1, -0.35, 0.92), Vector3(0.48, 0.9, 0.16), FLOORS[i])


static func _drum_house(clay: StoryClay, part: String) -> void:
	if part == "drum":
		_roll(clay, Vector3(6.2, 10.5, 0.2), 5.9, 14.2, STEEL, 0, 18)
		for side: float in NpcFigure.SIDES:
			_roll(clay, Vector3(6.2 + side * 7.4, 10.5, 0.2), 7.6, 0.8, BRASS, 0, 18)
			for i: int in 4:
				var a: float = i * PI / 4
				_box(clay, Vector3(6.2 + side * 7.9, 10.5, 0.2), Vector3(0.3, 13.6, 0.8), BRASS_DARK, Vector3(a, 0, 0))
		_bar(clay, Vector3(-5.4, 10.5, 0.2), Vector3(17.2, 10.5, 0.2), 0.7, BRASS)
		return
	if part == "sheave":
		_roll(clay, Vector3(6.2, 23.2, 0.2), 2.5, 1.4, BRASS, 0, 14)
		_box(clay, Vector3(6.2, 23.2, 0.2), Vector3(1.6, 4.4, 0.6), BRASS_DARK)
		_bar(clay, Vector3(3.6, 23.2, 0.2), Vector3(8.8, 23.2, 0.2), 0.32, BRASS, 8)
		return
	_box(clay, Vector3(0, 0.6, 0), Vector3(40, 1.2, 24), STONE)
	_box(clay, Vector3(0, 1.2, 0), Vector3(37, 0.3, 21), WOOD)
	for x: float in [-4.2, 16.6]:
		for side: float in NpcFigure.SIDES:
			_bar(clay, Vector3(x, 1.2, side * 9.2), Vector3(x, 10.5, side * 1.6), 1.0, PLUM)
			_bar(clay, Vector3(x, 10.5, side), Vector3(x, 26.0, side), 0.55, PLUM)
		_roll(clay, Vector3(x, 10.5, 0.2), 1.9, 2.0, BRASS, 0, 14)
	_box(clay, Vector3(6.2, 26.2, 0), Vector3(21.0, 1.3, 2.4), PLUM)
	for x: float in [3.6, 8.8]:
		_box(clay, Vector3(x, 24.2, 0.2), Vector3(0.6, 4.2, 1.4), BRASS)
	_bar(clay, Vector3(6.2, 12.5, 6.0), Vector3(6.2, 23.2, 2.4), 0.2, STEEL, 6)
	_box(clay, Vector3(-12.8, 4.2, -5.0), Vector3(8.6, 6.0, 8.0), PLUM_LIT)
	clay.disc(Vector3(-12.8, 8.0, -5.0), Vector2(2.8, 2.8), 2.0, BRASS, 14)
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(-12.8 + side * 5.2, 10.6, 8.4), Vector3(0.9, 19.0, 1.0), DARK_WOOD)
	_box(clay, Vector3(-12.8, 11.5, 8.6), Vector3(10.0, 16.0, 0.5), WOOD)
	_box(clay, Vector3(-15.2, 14.2, 8.9), Vector3(4.2, 5.6, 0.3), PAPER)
	_bar(clay, Vector3(18.0, 1.2, 8.5), Vector3(18.8, 11.0, 7.2), 0.3, BRASS)
	clay.ball(Vector3(18.8, 11.0, 7.2), Vector3(0.9, 1.6, 0.9), RUST, Vector3.ZERO, 8)


static func _tag_board(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.15), Vector3(4.6, 13.0, 0.3), DARK_WOOD)
	_box(clay, Vector3(0, 0, 0.3), Vector3(3.8, 12.0, 0.12), CREAM)
	for i: int in 6:
		_box(clay, Vector3(-1.45, -5.0 + 2.0 * i, 0.38), Vector3(0.55, 1.95, 0.1), VallesLook.BANDS[i])
	_box(clay, Vector3(-0.85, 0, 0.4), Vector3(0.12, 11.6, 0.1), BRASS_DARK)
	_box(clay, Vector3(-0.85, -5.9, 0.46), Vector3(0.55, 0.62, 0.24), PLUM)
	for i: int in 5:
		var y: float = -4.7 + 2.25 * i
		clay.ball(Vector3(0.45, y + 0.35, 0.38), Vector3(0.6, 0.8, 0.2), BRASS, Vector3.ZERO, 8)
		_bar(clay, Vector3(0.45, y + 0.3, 0.36), Vector3(0.45, y + 0.04, 0.78), 0.07, BRASS, 6)
		_bar(clay, Vector3(0.45, y + 0.04, 0.78), Vector3(0.45, y + 0.28, 0.96), 0.07, BRASS, 6)


static func _weight_rack(clay: StoryClay, part: String) -> void:
	if part == "plate":
		_box(clay, Vector3(0, 0.26, 0), Vector3(5.8, 0.5, 4.6), IRON)
		return
	_box(clay, Vector3(0, 0.68, 0), Vector3(15.0, 1.36, 7.0), PLUM)
	for z: float in [-2.9, 2.9]:
		for x: float in [-7.2, 0.0, 7.2]:
			_box(clay, Vector3(x, 7.4, z), Vector3(0.55, 12.8, 0.5), PLUM)
		_box(clay, Vector3(0, 13.6, z), Vector3(14.8, 0.7, 0.6), BRASS)
	for x: float in [-3.6, 3.6]:
		_bar(clay, Vector3(x, 1.2, 0), Vector3(x, 14.6, 0), 0.28, BRASS)
		_box(clay, Vector3(x, 13.6, 0), Vector3(1.0, 0.5, 6.0), BRASS)


static func _recorder(clay: StoryClay, part: String) -> void:
	if part == "drum":
		clay.disc(Vector3(-1.7, 10.85, 0), Vector2(1.05, 1.05), 3.1, PAPER, 16)
		clay.disc(Vector3(-1.7, 12.45, 0), Vector2(1.12, 1.12), 0.2, BRASS, 16)
		_box(clay, Vector3(-1.7, 10.9, 1.04), Vector3(0.1, 3.0, 0.1), BRASS_DARK)
		return
	if part == "works":
		_roll(clay, Vector3(1.0, 10.0, -1.05), 0.66, 0.12, BRASS, 2, 10)
		_box(clay, Vector3(1.0, 10.0, -0.97), Vector3(0.2, 1.2, 0.1), BRASS_DARK)
		return
	for x: float in [-3.1, 3.1]:
		for z: float in [-1.5, 1.5]:
			_bar(clay, Vector3(x, 0, z), Vector3(x, 7.6, z), 0.28, DARK_WOOD)
	_box(clay, Vector3(0, 7.8, 0), Vector3(7.6, 0.9, 4.4), WOOD)
	_box(clay, Vector3(0, 8.65, 0), Vector3(7.2, 1.0, 4.0), PLUM)
	for x: float in [-3.45, 3.45]:
		for z: float in [-1.85, 1.85]:
			_bar(clay, Vector3(x, 8.6, z), Vector3(x, 13.3, z), 0.12, BRASS, 6)
	for z: float in [-1.85, 1.85]:
		_bar(clay, Vector3(-3.5, 13.3, z), Vector3(3.5, 13.3, z), 0.12, BRASS, 6)
	for x: float in [-3.45, 3.45]:
		_bar(clay, Vector3(x, 13.3, -1.85), Vector3(x, 13.3, 1.85), 0.12, BRASS, 6)
	clay.disc(Vector3(2.2, 10.0, 0.2), Vector2(0.72, 0.72), 1.9, BRASS, 12)
	_bar(clay, Vector3(2.2, 10.8, 1.3), Vector3(-0.9, 11.1, 1.25), 0.06, INK, 6)
	_bar(clay, Vector3(2.2, 10.7, 0.3), Vector3(2.2, 10.8, 1.35), 0.08, BRASS, 6)
	_box(clay, Vector3(1.0, 9.6, -1.35), Vector3(0.5, 1.3, 0.6), BRASS_DARK)
	_box(clay, Vector3(-1.7, 9.2, 0), Vector3(2.4, 0.34, 2.4), BRASS_DARK)


static func _barometer(clay: StoryClay, part: String) -> void:
	if part == "needle":
		_box(clay, Vector3(0, -1.4, 0.49), Vector3(0.1, 0.9, 0.08), RED)
		_roll(clay, Vector3(0, -1.65, 0.49), 0.1, 0.12, BRASS, 2, 8)
		return
	if part == "scuffs":
		_box(clay, Vector3(0.74, -2.43, 0.5), Vector3(0.62, 0.26, 0.12), CORAL, Vector3(0, 0, 0.85))
		_box(clay, Vector3(-0.85, -2.1, 0.46), Vector3(0.4, 0.05, 0.08), INK, Vector3(0, 0, -0.8))
		_box(clay, Vector3(-0.3, -1.45, 0.465), Vector3(0.05, 0.6, 0.04), STEEL, Vector3(0, 0, 0.7))
		return
	clay.hoop(Vector3(0, -0.22, 0.14), Vector2(0.44, 0.44), 0.055, BRASS, Vector3.ZERO, 12)
	_box(clay, Vector3(0, -0.50, 0.14), Vector3(0.3, 0.34, 0.24), BRASS)
	_roll(clay, Vector3(0, -1.65, 0.22), 1.1, 0.44, BRASS, 2, 20)
	_bar(clay, Vector3(0.8, -1.1, 0.22), Vector3(1.2, -0.86, 0.22), 0.08, BRASS, 6)
	_roll(clay, Vector3(0, -1.65, 0.30), 0.93, 0.32, PAPER, 2, 20)


static func _tubes(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.17), Vector3(15.0, 4.4, 0.34), DARK_WOOD)
	for i: int in 5:
		var x: float = -5.6 + 2.8 * i
		_bar(clay, Vector3(x, 7.0, 0.5), Vector3(x, 0.0, 0.5), 0.26, BRASS, 8)
		_bar(clay, Vector3(x, 7.0, 0.0), Vector3(x, 7.0, 0.7), 0.4, BRASS, 8)
		_bar(clay, Vector3(x, -0.05, 0.4), Vector3(x, -0.3, 1.6), 0.26, BRASS, 8)
		clay.tube([Vector3(x, -0.3, 1.4), Vector3(x, -0.3, 1.72)], [0.35, 0.76], BRASS, 12)
		_roll(clay, Vector3(x, -0.3, 2.19), 0.55, 0.06, INK, 2, 12)
		clay.ball(Vector3(x + 0.85, -1.35, 0.5), Vector3(0.66, 0.66, 0.6), FLOORS[i], Vector3.ZERO, 8)


static func _port(clay: StoryClay) -> void:
	_roll(clay, Vector3(0, 0, 0.15), 1.7, 0.3, BRASS_DARK, 2, 16)
	_roll(clay, Vector3(0, 0, 1.2), 0.42, 2.2, BRASS, 2, 10)
	clay.ball(Vector3(0, 0, 2.0), Vector3(1.3, 1.3, 1.3), BRASS, Vector3.ZERO, 10)
	_bar(clay, Vector3(0, 0, 2.0), Vector3(0, -0.3, 2.9), 0.3, BRASS)
	_bar(clay, Vector3(0, -0.1, 2.85), Vector3(0, -1.4, 2.85), 0.36, BRASS)
	_bar(clay, Vector3(0, 0, 2.0), Vector3(0, 1.5, 2.0), 0.17, BRASS)
	clay.hoop(Vector3(0, 1.4, 2.0), Vector2(1.76, 1.76), 0.17, RUST, Vector3(PI / 2, 0, 0), 14)
	_box(clay, Vector3(0, 1.4, 2.0), Vector3(1.7, 0.2, 0.24), RUST)
	_box(clay, Vector3(0, 1.4, 2.0), Vector3(0.24, 0.2, 1.7), RUST)


static func _gauge(clay: StoryClay, part: String) -> void:
	if part == "needle":
		_box(clay, Vector3(0, 0.5, 0.64), Vector3(0.14, 1.7, 0.08), RED)
		_roll(clay, Vector3(0, 0, 0.62), 0.18, 0.24, BRASS, 2, 8)
		return
	_roll(clay, Vector3(0, 0, 0.25), 2.35, 0.5, BRASS, 2, 22)
	_roll(clay, Vector3(0, 0, 0.35), 1.85, 0.42, PAPER, 2, 22)
	for i: int in 9:
		var a: float = -2.35 + 4.7 * i / 8
		_box(clay, Vector3(sin(a) * 1.55, cos(a) * 1.55, 0.565), Vector3(0.1, 0.4, 0.06), INK, Vector3(0, 0, -a))
	_box(clay, Vector3(0, -2.8, 0.35), Vector3(0.7, 1.0, 0.7), BRASS)


static func _plate(clay: StoryClay) -> void:
	_box(clay, Vector3(0, 0, 0.12), Vector3(10.2, 4.2, 0.24), BRASS)
	_box(clay, Vector3(0, 0, 0.2), Vector3(9.6, 3.6, 0.16), PLUM)
	_box(clay, Vector3(0, 0, 0.27), Vector3(8.6, 2.7, 0.16), CREAM)


static func _call_button(clay: StoryClay, part: String) -> void:
	if part == "lamp":
		clay.ball(Vector3(0, 1.05, 0.4), Vector3(0.8, 0.8, 0.7), Color.WHITE, Vector3.ZERO, 12)
		return
	_box(clay, Vector3(0, 0, 0.13), Vector3(2.0, 4.2, 0.26), BRASS)
	_roll(clay, Vector3(0, 1.05, 0.3), 0.52, 0.2, BRASS_DARK, 2, 14)
	_roll(clay, Vector3(0, -0.55, 0.3), 0.56, 0.22, BRASS_DARK, 2, 14)
	_roll(clay, Vector3(0, -0.55, 0.42), 0.38, 0.4, CREAM, 2, 14)


static func _landing(clay: StoryClay, part: String) -> void:
	if part != "body":
		var side: float = -1.0 if part == "leaf_l" else 1.0
		_box(clay, Vector3(side * 3.0, 10.3, -0.45), Vector3(5.9, 20.4, 0.6), PLUM_LIT)
		_box(clay, Vector3(side * 3.0, 13.0, -0.1), Vector3(4.4, 12.4, 0.2), INK)
		for i: int in 4:
			for face: float in NpcFigure.SIDES:
				_bar(clay, Vector3(side * 3.0 - 2.1, 8.4 + 3.0 * i - face * 1.4, 0.05), Vector3(side * 3.0 + 2.1, 8.4 + 3.0 * i + face * 1.4, 0.05), 0.1, BRASS, 6)
		return
	_box(clay, Vector3(0, 11.0, -1.7), Vector3(22.8, 22.0, 1.4), PLUM)
	_box(clay, Vector3(0, 10.3, -0.95), Vector3(12.2, 20.6, 0.2), Color("#c98b63"))
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 8.7, 10.5, 0.6), Vector3(5.2, 21.0, 2.6), PLUM)
		_bar(clay, Vector3(side * 11.15, 0.42, 1.6), Vector3(side * 11.15, 20.6, 1.6), 0.6, BRASS)
	var hood: Array = []
	for i: int in 9:
		hood.append(Vector3(cos(PI * i / 8) * 9.6, 21.0 + sin(PI * i / 8) * 7.0, 0.6))
	clay.tube(hood, [1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2, 1.2], PLUM, 8)
	_box(clay, Vector3(0, 24.0, -1.0), Vector3(15.0, 6.6, 1.4), PLUM)
	_half_sun(clay, Vector3(0, 21.6, 0.4), 6.0)
	_box(clay, Vector3(0, 21.0, 0.9), Vector3(23.6, 1.0, 2.4), BRASS)
	_box(clay, Vector3(0, 0.12, 0.6), Vector3(12.6, 0.24, 2.8), BRASS)


static func _stairs_door(clay: StoryClay) -> void:
	for side: float in NpcFigure.SIDES:
		_box(clay, Vector3(side * 5.9, 11.0, 0.6), Vector3(1.3, 22.0, 1.6), DARK_WOOD)
	_box(clay, Vector3(0, 22.3, 0.6), Vector3(13.6, 1.5, 1.8), DARK_WOOD)
	for i: int in 5:
		_box(clay, Vector3(-4.2 + 2.1 * i, 11.0, 0.3), Vector3(2.06, 21.6, 0.6), WOOD)
	_roll(clay, Vector3(0, 17.0, 0.6), 1.85, 0.4, BRASS, 2, 18)
	_roll(clay, Vector3(0, 17.0, 0.7), 1.5, 0.3, LIT, 2, 18)
	_box(clay, Vector3(0, 13.7, 0.65), Vector3(7.4, 2.1, 0.22), CREAM)
	_box(clay, Vector3(0, 1.15, 0.65), Vector3(9.8, 1.7, 0.2), BRASS)
	_bar(clay, Vector3(4.0, 9.0, 0.5), Vector3(4.0, 9.0, 1.35), 0.16, BRASS, 6)
	_bar(clay, Vector3(4.05, 9.0, 1.3), Vector3(2.7, 9.0, 1.3), 0.16, BRASS, 6)
