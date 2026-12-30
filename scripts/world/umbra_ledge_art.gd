class_name UmbraLedgeArt
extends RefCounted
## The Society takes the same quilted canvas, bent wood and moon clasps up to Phobos.
## Camp feet sample the fixed, undug ground. Each stone supplies its own slope.

const CREAM := Color("#f5dfb7")
const PAPER := Color("#fff1d6")
const BISCUIT := Color("#d9ac7b")
const CLAY := Color("#c47150")
const CHESTNUT := Color("#934e39")
const BARK := Color("#593849")
const PLUM := Color("#724960")
const IRON := Color("#414155")
const NIGHT := Color("#302638")
const SAGE := Color("#8da477")
const MOSS := Color("#536849")
const ROSE := Color("#d38b85")
const BRASS := Color("#cd995f")
const FACE := Vector3(90, 0, 0)
const AXLE := Vector3(0, 0, -90)


# --- Canvas and clothes -------------------------------------------------------

static func line_posts(k: RoundKit, tops: Array[Vector3]) -> void:
	for tip: Vector3 in tops:
		var foot := tip - Vector3.UP * (UmbraCamp.POST_TALL_M - 0.08)
		k.rod(foot - Vector3.UP * 0.075, tip, 0.068, CHESTNUT)
		k.lathe([Vector2(0, -0.05), Vector2(0.09, -0.045), Vector2(0.094, 0.09),
			Vector2(0.078, 0.15), Vector2(0, 0.16)], [IRON, PLUM, BRASS, IRON], foot, Vector3.ZERO, 8)
		k.lathe([Vector2(0, -0.1), Vector2(0.085, -0.09), Vector2(0.077, 0.02),
			Vector2(0.094, 0.05), Vector2(0.064, 0.105), Vector2(0, 0.125)],
			[BARK, BISCUIT, CREAM, CLAY, BISCUIT], tip, Vector3.ZERO, 8)
		for y: float in [-0.054, -0.013]:
			k.ring(0.076, 0.018, CREAM, tip + Vector3.UP * y, Vector3.ZERO, 7)
	k.rod(tops[0], tops[1], 0.018, BARK, 6)


## A pleated bell, gathered over the cord. The stripe follows the uneven hem all the way round.
static func poncho(k: RoundKit, index: int) -> void:
	var dye: Color = UmbraCamp.PONCHOS[index]
	var braid := CREAM if index % 3 else BARK
	var rows: Array[PackedVector3Array] = []
	# Half width, half depth, height, fall of the corners.
	var cut: Array[Vector4] = [
		Vector4(0, 0, -0.718, 0), Vector4(0.246, 0.113, -0.72, 0.04),
		Vector4(0.268, 0.122, -0.69, 0.04), Vector4(0.26, 0.114, -0.644, 0.04),
		Vector4(0.24, 0.1, -0.48, 0.027), Vector4(0.211, 0.074, -0.14, 0.019),
		Vector4(0.193, 0.047, 0.018, 0.016), Vector4(0.164, 0.025, 0.045, 0.008),
		Vector4(0, 0, 0.052, 0)]
	for cut_at: Vector4 in cut:
		var row := PackedVector3Array()
		for j: int in 16:
			var a := TAU * j / 16.0
			var u := cos(a)
			var pleat := 1.0 + 0.15 * cos(6 * a + 0.57 * index)
			var fall := cut_at.w * (u * u + 0.44 * sin(index * 2.0) * u)
			row.append(Vector3(u * cut_at.x, cut_at.z - fall, sin(a) * pleat * cut_at.y))
		rows.append(row)
	k.skin(rows, [dye.darkened(0.4), dye.darkened(0.18), braid, dye, dye, dye.lightened(0.09), dye, dye])
	# Folded hood, throat and wooden toggle. The two pegs straddle the line.
	k.ball(Vector3(0.283, 0.213, 0.155), dye.lightened(0.12), Vector3(0, -0.046, 0.016), Vector3.ZERO, 8)
	k.ball(Vector3(0.164, 0.111, 0.067), dye.darkened(0.52), Vector3(0, -0.05, 0.074), Vector3.ZERO, 7)
	k.tube([Vector3(-0.087, -0.05, 0.069), Vector3(-0.06, -0.108, 0.081),
		Vector3(0, -0.139, 0.083), Vector3(0.06, -0.108, 0.081), Vector3(0.087, -0.05, 0.069)], 0.016, braid, 5)
	k.rod(Vector3(-0.033, -0.165, 0.074), Vector3(0.034, -0.156, 0.074), 0.021, BISCUIT, 5)
	for side: int in [-1, 1]:
		k.rod(Vector3(0.134 * side, -0.045, 0.042), Vector3(0.154 * side, 0.094, -0.016), 0.021, BISCUIT, 5)


static func tent(part: Node3D, index: int, front: Vector3, top: float, thick: float) -> void:
	var key := "umbra_" + str(part.name)
	RoundKit.node(part, "Shape", key, _canvas.bind(part, index, front, top))
	RoundKit.node(part, "Floor", key + "_floor", func(k: RoundKit) -> void:
		k.frame = Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), Vector3.ZERO)
		k.box(Vector3(UmbraCamp.TENT_WIDE_M - 0.3, thick, UmbraCamp.TENT_LONG_M - 0.3), MOSS, Vector3.UP * (top - thick * 0.5), Vector3.ZERO, 0.11, 0.023))


## Sew two nested shells to the same front hoop. The ridge swells between the bent ribs.
static func _canvas(k: RoundKit, part: Node3D, index: int, front: Vector3, top: float) -> void:
	k.frame = Transform3D(Basis(Vector3.UP.cross(front), Vector3.UP, front), Vector3.ZERO)
	var border: Color = [CLAY, SAGE, PLUM][index]
	var cloth: Color = [BISCUIT, CREAM, ROSE][index]
	var sections: Array[Vector2] = [Vector2(-1.075, 0.77), Vector2(-0.94, 0.93), Vector2(-0.72, 0.956),
		Vector2(-0.38, 1), Vector2(0, 0.968), Vector2(0.43, 1), Vector2(0.84, 0.954), Vector2(1.018, 0.934)]
	for lining: bool in [false, true]:
		var rows: Array[PackedVector3Array] = []
		var back := PackedVector3Array()
		back.resize(13)
		back.fill(Vector3(0, 0.48, -1.094 if not lining else -1.032))
		rows.append(back)
		for i: int in sections.size():
			var size := sections[i].y - (0.034 if lining else 0.0)
			var z := sections[i].x + (0.054 if lining and i == 0 else 0.0)
			var row := PackedVector3Array()
			var rib: Array[Vector3] = []
			for j: int in 13:
				var a := PI * j / 12.0
				var x := 0.958 * size * cos(a)
				var sample: Vector3 = k.frame * Vector3(x, 0, z)
				var hem := UmbraCamp._drop(part, sample.x, sample.z) - 0.052
				if lining:
					hem += 0.032
				var y := lerpf(hem, 1.291 * size, sin(a))
				var p := Vector3(x, y, z)
				row.append(p)
				rib.append(p)
			rows.append(row)
			if not lining and i in [1, 4, 7]:
				k.tube(rib, 0.059 if i == 7 else 0.043, border, 6)
		if lining:
			k.skin(rows, [cloth.darkened(0.37)], true, RoundKit.MATTE, true)
		else:
			k.skin(rows, [border, border, cloth, cloth.lightened(0.11), cloth, cloth, cloth.lightened(0.11), border])
	for side: int in [-1, 1]:
		var tie := Vector3(0.742 * side, 0.5, 0.978)
		k.tube([Vector3(0.28 * side, 1.108, 0.97), Vector3(0.45 * side, 0.953, 1),
			Vector3(0.639 * side, 0.756, 1), tie, Vector3(0.722 * side, top + 0.04, 0.91)],
			0.098, cloth.lightened(0.17), 7, 0.84)
		k.ball(Vector3(0.187, 0.116, 0.198), border.darkened(0.24), tie, Vector3.ZERO, 7)
		k.ball(Vector3(0.077, 0.078, 0.045), BISCUIT, tie + Vector3(0, 0, 0.092), Vector3.ZERO, 5)
	# A rolled fly and two keeper straps.
	k.rod(Vector3(-0.36, 1.103, 0.983), Vector3(0.36, 1.103, 0.983), 0.102, CREAM)
	for x: float in [-0.242, 0.242]:
		k.ring(0.099, 0.022, BARK, Vector3(x, 1.103, 0.983), AXLE, 8)
	_bedroll(k, top, border, index)
	if index == 1:
		_lantern(k, top)


## A rolled quilt wedged against the inside wall, with a bound spiral end.
static func _bedroll(k: RoundKit, top: float, border: Color, index: int) -> void:
	var p := Vector3(0.56 if index != 2 else -0.56, top + 0.142, 0.24)
	k.can(0.157, 0.152, 0.97, border, p - Vector3.BACK * 0.485, FACE, 9)
	for z: float in [-0.29, 0.29]:
		k.ring(0.149, 0.022, BARK, p + Vector3.BACK * z, FACE, 8)
	var curl: Array[Vector3] = []
	for i: int in 12:
		var a := i * 0.73
		curl.append(p + Vector3(cos(a), sin(a), 0) * (0.021 + i * 0.009) + Vector3.BACK * 0.491)
	k.tube(curl, 0.013, CREAM, 4)


## Desmond's existing glowing capsule stands between the two guards.
static func _lantern(k: RoundKit, top: float) -> void:
	var p := Vector3(0, top, -0.6)
	k.can(0.122, 0.102, 0.055, IRON, p - Vector3.UP * 0.007, Vector3.ZERO, 8)
	k.can(0.117, 0.062, 0.069, PLUM, p + Vector3.UP * 0.198, Vector3.ZERO, 8)
	k.tube([p + Vector3(-0.084, 0.025, 0), p + Vector3(-0.096, 0.24, 0),
		p + Vector3(-0.054, 0.34, 0), p + Vector3(0.054, 0.34, 0),
		p + Vector3(0.096, 0.24, 0), p + Vector3(0.084, 0.025, 0)], 0.015, BRASS, 5)


# --- Hester's desk and the guesses board -------------------------------------

static func desk(k: RoundKit, part: Node3D) -> void:
	for x: float in [-0.65, 0.65]:
		for z: float in [-0.25, 0.25]:
			var low := UmbraCamp._drop(part, x, z)
			k.lathe([Vector2(0, low - 0.048), Vector2(0.086, low - 0.043), Vector2(0.083, low + 0.069),
				Vector2(0.057, low + 0.106), Vector2(0.071, 0.684), Vector2(0.086, 0.776), Vector2(0, 0.781)],
				[IRON, BARK, BRASS, CHESTNUT, BARK, BARK], Vector3(x, 0, z), Vector3.ZERO, 7)
	k.box(Vector3(1.35, 0.218, 0.542), CLAY, Vector3(0, 0.644, 0), Vector3.ZERO, 0.08)
	k.tube([Vector3(-0.123, 0.646, 0.25), Vector3(-0.104, 0.64, 0.322),
		Vector3(0.104, 0.64, 0.322), Vector3(0.123, 0.646, 0.25)], 0.018, BRASS)
	k.box(Vector3(1.58, 0.12, 0.707), BISCUIT, Vector3(0, 0.773, 0), Vector3.ZERO, 0.113)
	# Hester's old viewer, nestled in its little case.
	k.box(Vector3(0.555, 0.118, 0.333), PLUM, Vector3(-0.393, 0.887, 0.05), Vector3(0, -9, 0), 0.108)
	k.rod(Vector3(-0.472, 0.953, 0.036), Vector3(-0.314, 0.953, 0.064), 0.019, BARK, 5)
	for side: int in [-1, 1]:
		var at := Vector3(-0.393 + 0.113 * side, 0.931, 0.05 + 0.018 * side)
		k.lathe([Vector2(0, 0), Vector2(0.104, 0), Vector2(0.103, 0.042),
			Vector2(0.081, 0.058), Vector2(0.069, 0.046), Vector2(0, 0.05)],
			[BARK, CHESTNUT, BRASS, BISCUIT, NIGHT], at, Vector3.ZERO, 10)
		k.ball(Vector3(0.044, 0.013, 0.022), PAPER, at + Vector3(-0.025, 0.05, -0.026), Vector3.ZERO, 5)
	# Folded brochure and pencil.
	k.box(Vector3(0.312, 0.033, 0.417), PAPER, Vector3(0.187, 0.846, -0.053), Vector3(0, 13, 0), 0.022)
	k.rod(Vector3(0.019, 0.863, -0.194), Vector3(0.104, 0.863, 0.133), 0.014, SAGE, 5)
	k.rod(Vector3(0.102, 0.876, 0.077), Vector3(0.302, 0.876, -0.087), 0.016, CHESTNUT, 6)
	_cup(k, Vector3(0.556, 0.827, 0.08), MOSS)


static func _cup(k: RoundKit, at: Vector3, glaze: Color) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.064, 0), Vector2(0.092, 0.032), Vector2(0.092, 0.154),
		Vector2(0.085, 0.166), Vector2(0.073, 0.157), Vector2(0.07, 0.131), Vector2(0, 0.132)],
		[BARK, glaze.darkened(0.23), glaze, CREAM, PAPER, CREAM, BARK], at, Vector3.ZERO, 10)
	k.tube([at + Vector3(0.078, 0.124, 0), at + Vector3(0.14, 0.129, 0),
		at + Vector3(0.159, 0.089, 0), at + Vector3(0.14, 0.049, 0), at + Vector3(0.076, 0.043, 0)], 0.017, glaze)


static func board(k: RoundKit, part: Node3D) -> void:
	for x: float in [-0.62, 0.62]:
		var foot := Vector3(x, UmbraCamp._drop(part, x, 0), 0)
		k.rod(foot - Vector3.UP * 0.055, Vector3(x, 1.71, 0), 0.057, BARK)
		k.ball(Vector3(0.137, 0.17, 0.137), BRASS, Vector3(x, 1.716, 0), Vector3.ZERO, 8)
	k.box(Vector3(1.431, 0.112, 0.812), CHESTNUT, Vector3(0, 1.35, 0), FACE, 0.116)
	k.box(Vector3(1.294, 0.048, 0.668), PLUM, Vector3(0, 1.35, 0.069), FACE, 0.089)
	# Three cut paper moons take successively bigger bites out of the Sun.
	for i: int in 3:
		var x := (i - 1) * 0.397
		var p := Vector3(x, 1.404 + 0.025 * cos(3 * i), 0.102)
		k.box(Vector3(0.33, 0.028, 0.381), PAPER, p, Vector3(90, 0, (i - 1) * 6), 0.034)
		k.rod(p + Vector3(0, -0.023, 0.008), p + Vector3(0, -0.023, 0.026), 0.117, BISCUIT, 12)
		var moon := p + Vector3(-0.073 + i * 0.036, -0.028, 0.021)
		k.rod(moon, moon + Vector3.BACK * 0.018, 0.066, IRON, 10)
		k.ball(Vector3.ONE * 0.059, ROSE, p + Vector3(0, 0.134, 0.02), Vector3.ZERO, 6)
	# Eleven counters sit on a wire under the pictures.
	k.rod(Vector3(-0.61, 1.069, 0.086), Vector3(0.61, 1.069, 0.086), 0.018, BRASS, 5)
	for i: int in UmbraCamp.PONCHOS.size():
		k.ball(Vector3(0.086, 0.097, 0.084), UmbraCamp.PONCHOS[i], Vector3((i - 5) * 0.103, 1.069, 0.1), Vector3.ZERO, 6)


# --- Light meters and the white projection card -------------------------------

static func rack(k: RoundKit, part: Node3D) -> void:
	for x: float in [-0.435, 0.435]:
		var base := Vector3(x, UmbraCamp._drop(part, x, 0), 0)
		k.rod(base - Vector3.UP * 0.055, Vector3(x, 1.286, 0), 0.051, IRON)
		k.can(0.064, 0.056, 0.153, CHESTNUT, base - Vector3.UP * 0.049, Vector3.ZERO, 7)
		k.ball(Vector3.ONE * 0.121, BRASS, Vector3(x, 1.29, 0), Vector3.ZERO, 6)
	for y: float in [0.55, 1.15]:
		k.box(Vector3(0.99, 0.085, 0.373), BISCUIT, Vector3.UP * y, Vector3.ZERO, 0.078)
		k.rod(Vector3(-0.43, y - 0.054, 0.11), Vector3(0.43, y - 0.054, 0.11), 0.033, CHESTNUT, 6)
	for i: int in 3:
		_meter(k, Vector3((i - 1) * 0.283, 1.29, 0), i)
	# Desmond brought spare batteries. Each lies across the lower shelf in its own slot.
	for x: float in [-0.231, 0, 0.231]:
		k.lathe([Vector2(0, -0.14), Vector2(0.104, -0.132), Vector2(0.104, 0.067),
			Vector2(0.106, 0.113), Vector2(0.088, 0.139), Vector2(0.041, 0.139),
			Vector2(0.04, 0.17), Vector2(0, 0.174)], [IRON, MOSS, CREAM, SAGE, IRON, BRASS, BISCUIT],
			Vector3(x, 0.684, 0), FACE, 9)


static func _meter(k: RoundKit, p: Vector3, i: int) -> void:
	k.lathe([Vector2(0, -0.107), Vector2(0.094, -0.105), Vector2(0.128, -0.074),
		Vector2(0.131, 0.073), Vector2(0.113, 0.101), Vector2(0.093, 0.103),
		Vector2(0.088, 0.09), Vector2(0, 0.09)], [BARK, IRON, PLUM, BRASS, BISCUIT, IRON, PAPER], p, FACE, 12)
	for j: int in 5:
		var d := Vector3(cos(j * PI / 4), sin(j * PI / 4), 0)
		var tick := p + Vector3.BACK * 0.094
		k.rod(tick + d * 0.059, tick + d * 0.08, 0.006, BARK, 4)
	var pin := p + Vector3.BACK * 0.107
	k.rod(pin, pin + Vector3(0.035 * (i - 1), 0.051, 0), 0.008, PLUM, 5)
	k.ball(Vector3(0.039, 0.039, 0.043), BRASS, pin, Vector3.ZERO, 6)


## At the stones a turned trestle carries one loose meter.
static func shelf(k: RoundKit, drop: Callable) -> void:
	for x: float in [-0.206, 0.206]:
		var low: float = float(drop.call(x, 0.0))
		k.lathe([Vector2(0, low - 0.016), Vector2(0.063, low - 0.012),
			Vector2(0.071, low + 0.031), Vector2(0.062, low + 0.093),
			Vector2(0.044, low + 0.119), Vector2(0.035, 0.47), Vector2(0.052, 0.79),
			Vector2(0.069, 0.844), Vector2(0.058, 0.883), Vector2(0.068, 0.958), Vector2(0, 0.966)],
			[IRON, BARK, PLUM, BRASS, CHESTNUT, CLAY, CHESTNUT, BISCUIT, BARK, BARK],
			Vector3(x, 0, 0), Vector3.ZERO, 8)
	k.tube([Vector3(-0.206, 0.72, 0), Vector3(-0.137, 0.817, 0),
		Vector3(0, 0.858, 0), Vector3(0.137, 0.817, 0), Vector3(0.206, 0.72, 0)], 0.028, CHESTNUT)
	# The lip swells out over the darker underside of the board.
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, 0.937), Vector2(0.86, 0.937), Vector2(0.97, 0.953),
			Vector2(1, 0.987), Vector2(0.96, 1.016), Vector2(0.85, 1.029), Vector2(0, 1.029)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a: float = TAU * i / 16.0
			var x: float = signf(cos(a)) * sqrt(absf(cos(a)))
			var z: float = signf(sin(a)) * sqrt(absf(sin(a)))
			row.append(Vector3(0.289 * x * cut.x, cut.y, 0.159 * z * cut.x * (1.0 + 0.06 * x)))
		rows.append(row)
	k.skin(rows, [BARK, CHESTNUT, CLAY, BISCUIT, CREAM, BISCUIT])


## The dark case sits in a brass shoe. The pin and the reading stay in the same place.
static func post_meter(k: RoundKit) -> void:
	k.lathe([Vector2(0, 1.023), Vector2(0.097, 1.024), Vector2(0.092, 1.043),
		Vector2(0.067, 1.061), Vector2(0.046, 1.091), Vector2(0, 1.095)],
		[BARK, PLUM, BRASS, IRON, IRON], Vector3.ZERO, Vector3.ZERO, 10)
	var center := Vector3(0, 1.15, 0)
	k.lathe([Vector2(0, -0.098), Vector2(0.072, -0.084), Vector2(0.097, -0.048),
		Vector2(0.101, 0.043), Vector2(0.096, 0.072), Vector2(0.086, 0.074),
		Vector2(0.084, 0.06), Vector2(0, 0.06)],
		[BARK, PLUM, IRON, BRASS, BISCUIT, IRON, UmbraCamp.WHITE], center, FACE, 12)
	for j: int in 5:
		var d := Vector3(cos(j * PI / 4), sin(j * PI / 4), 0)
		var tick: Vector3 = center + Vector3.BACK * 0.063
		k.rod(tick + d * 0.062, tick + d * 0.077, 0.005, BARK, 4)
	var pin: Vector3 = center + Vector3.BACK * 0.075
	k.rod(pin, pin + Vector3(0.05, 0.06, 0), 0.006, UmbraCamp.TAPE_DARK, 6)
	k.ball(Vector3(0.032, 0.032, 0.043), BRASS, pin, Vector3.ZERO, 6)


static func card(k: RoundKit, part: Node3D, drop: Callable = Callable()) -> void:
	var ground: Callable = drop if drop.is_valid() else UmbraCamp._drop_of(part)
	var sink: float = 0.012 if drop.is_valid() else 0.049
	for foot: Vector2 in [Vector2(-0.33, 0.03), Vector2(0.33, 0.03), Vector2(0, -0.45)]:
		var p := Vector3(foot.x, float(ground.call(foot.x, foot.y)), foot.y)
		var hinge := Vector3(foot.x * 0.8, 1.2, 0.03)
		k.rod(p - Vector3.UP * (sink - 0.005), hinge, 0.022, CHESTNUT, 7)
		k.rod(p - Vector3.UP * sink, p.lerp(hinge, 0.11), 0.024, BARK, 7)
	k.box(Vector3(0.73, 0.083, 0.6), CLAY, Vector3(0, 0.95, 0.042), FACE, 0.087)
	k.box(Vector3(0.633, 0.036, 0.501), PAPER, Vector3(0, 0.95, 0.094), FACE, 0.052)
	# The center stays clear for the Sun. Two thumb screws and the little pinhole clip.
	for x: float in [-0.334, 0.334]:
		k.can(0.039, 0.034, 0.067, BRASS, Vector3(x, 0.96, 0.069), FACE, 7)
	k.box(Vector3(0.18, 0.063, 0.082), IRON, Vector3(0, 1.233, 0.083), FACE, 0.028)
	k.ring(0.038, 0.013, BRASS, Vector3(0, 1.29, 0.086), FACE, 10)


# --- Northbound rover ---------------------------------------------------------

static func rover(k: RoundKit, part: Node3D, drop: Callable = Callable()) -> void:
	var ground: Callable = drop if drop.is_valid() else UmbraCamp._drop_of(part)
	# Rest the tread on the bare trail and retract the dish for the drive.
	var axle_y: float = 0.296 if drop.is_valid() else 0.271
	var dish_y: float = 1.31 if drop.is_valid() else 1.396
	k.box(Vector3(1.144, 0.24, 2.27), IRON, Vector3(0, 0.439, 0), Vector3.ZERO, 0.21, 0.09)
	k.box(Vector3(1.26, 0.396, 2.234), CLAY, Vector3(0, 0.65, 0), Vector3.ZERO, 0.247, 0.131)
	k.box(Vector3(1.222, 0.102, 2.193), CREAM, Vector3(0, 0.802, 0), Vector3.ZERO, 0.242)
	_cab(k)
	for side: int in [-1, 1]:
		for z: float in [-0.8, 0.8]:
			var x := 0.709 * side
			var hub := Vector3(x, float(ground.call(x, z)) + axle_y, z)
			_wheel(k, hub, side)
			_arch(k, hub, side)
		k.tube([Vector3(0.568 * side, 0.632, -0.235), Vector3(0.7 * side, 0.612, -0.17),
			Vector3(0.7 * side, 0.612, 0.161), Vector3(0.568 * side, 0.632, 0.205)], 0.032, BRASS)
		k.ball(Vector3(0.193, 0.179, 0.119), IRON, Vector3(side * 0.39, 0.645, -1.084), Vector3.ZERO, 8)
		k.ball(Vector3(0.133, 0.127, 0.075), PAPER, Vector3(side * 0.39, 0.652, -1.132), Vector3.ZERO, 8)
	# A rolled poncho for timing four posts together. Keep the antenna behind it.
	k.can(0.154, 0.161, 0.87, SAGE, Vector3(-0.435, 0.992, 0.402), AXLE, 10)
	for x: float in [-0.268, 0.268]:
		k.ring(0.154, 0.026, BARK, Vector3(x, 0.992, 0.402), AXLE, 9)
	k.tube([Vector3(-0.472, 0.804, 0.861), Vector3(-0.469, 0.958, 0.93),
		Vector3(0.469, 0.958, 0.93), Vector3(0.472, 0.804, 0.861)], 0.037, IRON)
	k.can(0.112, 0.071, 0.136, PLUM, Vector3(0.3, 0.841, 0.75), Vector3.ZERO, 8)
	k.rod(Vector3(0.3, 0.94, 0.75), Vector3(0.3, dish_y + 0.01, 0.75), 0.037, BRASS)
	k.lathe([Vector2(0, -0.088), Vector2(0.085, -0.078), Vector2(0.163, 0.01),
		Vector2(0.172, 0.043), Vector2(0.151, 0.05), Vector2(0.083, -0.019), Vector2(0, -0.04)],
		[IRON, CLAY, BRASS, CREAM, PAPER, BISCUIT], Vector3(0.3, dish_y, 0.75), Vector3(63, 14, 0), 12)
	k.ball(Vector3.ONE * 0.073, PLUM, Vector3(0.289, dish_y - 0.01, 0.716), Vector3.ZERO, 7)


## A continuous wraparound windshield under a cream visor. Rounded rectangular sections narrow at the crown.
static func _cab(k: RoundKit) -> void:
	var rings: Array[Vector3] = [Vector3(0, 0.774, 0), Vector3(0.527, 0.799, 0.561),
		Vector3(0.595, 0.892, 0.619), Vector3(0.593, 0.946, 0.614), Vector3(0.58, 0.982, 0.599),
		Vector3(0.536, 1.204, 0.548), Vector3(0.491, 1.261, 0.511), Vector3(0.526, 1.28, 0.545),
		Vector3(0.49, 1.352, 0.51), Vector3(0.378, 1.402, 0.401), Vector3(0, 1.431, 0)]
	var rows: Array[PackedVector3Array] = []
	for r: Vector3 in rings:
		var row := PackedVector3Array()
		for i: int in 16:
			var a := TAU * (i + 0.5) / 16
			var x := signf(cos(a)) * sqrt(absf(cos(a)))
			var z := signf(sin(a)) * sqrt(absf(sin(a)))
			row.append(Vector3(x * r.x, r.y, -0.45 + z * r.z))
		rows.append(row)
	k.skin(rows, [BARK, BISCUIT, CREAM, IRON, Color("#49516a"), IRON, CHESTNUT, BISCUIT, CREAM, PAPER])
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.566, 0.937, -0.356), Vector3(side * 0.508, 1.316, -0.356), 0.042, CREAM)
		k.rod(Vector3(side * 0.545, 1.189, -0.68), Vector3(side * 0.554, 1.142, -0.797), 0.018, PAPER)


static func _arch(k: RoundKit, hub: Vector3, side: int) -> void:
	var arch: Array[Vector3] = []
	for i: int in 9:
		var a := (i - 4) * 0.363
		arch.append(hub + Vector3(-0.075 * side, 0.356 * cos(a), 0.356 * sin(a)))
	k.tube(arch, 0.038, BISCUIT if hub.z < 0 else CHESTNUT, 7)


static func _wheel(k: RoundKit, p: Vector3, side: int) -> void:
	k.lathe([Vector2(0, -0.147), Vector2(0.233, -0.143), Vector2(0.291, -0.091),
		Vector2(0.295, 0.073), Vector2(0.267, 0.121), Vector2(0.204, 0.135),
		Vector2(0.181, 0.108), Vector2(0.154, 0.123), Vector2(0.127, 0.137),
		Vector2(0.071, 0.132), Vector2(0.057, 0.157), Vector2(0, 0.161)],
		[NIGHT, IRON, IRON, IRON, NIGHT, NIGHT, BRASS, CREAM, CLAY, BRASS, BISCUIT], p, AXLE * side, 12)
	for j: int in 10:
		var a := TAU * j / 10
		var tread := p + Vector3(0, cos(a), sin(a)) * 0.284
		k.rod(tread + Vector3(-0.079, 0, 0), tread + Vector3(0.079, 0, 0), 0.025, NIGHT, 5)


# --- Before the Society arrives -----------------------------------------------

static func pegs(k: RoundKit, part: Node3D, sign_y: float, sign_z: float) -> void:
	var d := UmbraCamp.PEG_M
	var corners: Array[Vector2] = [Vector2(-d, -d), Vector2(d, -d), Vector2(d, d), Vector2(-d, d)]
	for i: int in corners.size():
		var start := corners[i]
		var finish := corners[(i + 1) % corners.size()]
		var foot := Vector3(start.x, UmbraCamp._drop(part, start.x, start.y), start.y)
		k.lathe([Vector2(0, -0.062), Vector2(0.056, -0.06), Vector2(0.054, 0.383),
			Vector2(0.071, 0.408), Vector2(0.065, 0.504), Vector2(0.084, 0.531),
			Vector2(0.069, 0.569), Vector2(0, 0.584)],
			[BARK, CHESTNUT, BRASS, PLUM, BRASS, CLAY, BISCUIT], foot, Vector3.ZERO, 8)
		var rows: Array[PackedVector3Array] = []
		var edge := Vector3(start.y - finish.y, 0, finish.x - start.x).normalized() * 0.009
		for j: int in 17:
			var t := j / 16.0
			var at := start.lerp(finish, t)
			var p := Vector3(at.x, UmbraCamp._drop(part, at.x, at.y) + 0.42 - 0.059 * sin(PI * t), at.y)
			var high := p + Vector3.UP * 0.07
			rows.append(PackedVector3Array([p - edge, p + edge, high + edge, high - edge]))
		k.skin(rows, [CREAM, CREAM, CLAY, CLAY], true, RoundKit.MATTE, false, false, false, true)
	var base := Vector3(0, sign_y, sign_z)
	k.rod(base - Vector3.UP * 0.063, base + Vector3.UP * 0.84, 0.048, CHESTNUT)
	# The two original labels sit 0.035 m either side of the middle.
	k.box(Vector3(1, 0.05, 0.32), BARK, base + Vector3.UP * 0.9, FACE, 0.087, 0.013)
	k.ring(0.072, 0.022, BRASS, base + Vector3.UP * 1.102, FACE, 10)


# --- Loveday's Ledge ----------------------------------------------------------

## Bands pinch in below a wind-worn cap. At the corners the shelf curls back underneath
## itself, so the roots of the two outside stones meet over the inside corner block.
## The two just south of the rope slope away under the camera's sight line to the click boxes.
static func rim(k: RoundKit, stones: Array[Vector4]) -> void:
	var cuts: Array[Vector2] = [Vector2(0, 0), Vector2(0.81, 0.09), Vector2(0.997, 0.44),
		Vector2(0.945, 0.57), Vector2(0.833, 0.623), Vector2(0.966, 0.661),
		Vector2(0.99, 0.78), Vector2(0.932, 0.886), Vector2(0.713, 0.968), Vector2(0, 1)]
	var centers: Array[Vector2] = []
	for stone: Vector4 in stones:
		centers.append(Vector2(stone.x, stone.z))
	for stone: Vector4 in stones:
		var p := Vector3(stone.x, stone.y, stone.z)
		var center := Vector2(p.x, p.z)
		var notch := p.z == 8 and p.x in [0.0, 2.0]
		var low := minf(-0.52, p.y - 1.54) if absf(p.x) + absf(p.z) > 12 else p.y - 0.96
		var high := 0.488 if notch else p.y + stone.w
		var root := Vector3.ZERO
		if absf(p.x) + absf(p.z) == 16:
			root = Vector3(-signf(p.x), 0, 0) if absf(p.x) == 10 else Vector3(0, 0, -signf(p.z))
		var phase := p.x * 0.81 + p.z * 1.32
		var rock := Color("#705b71").lerp(Color("#957476"), 0.5 + 0.45 * cos(phase))
		var rows: Array[PackedVector3Array] = []
		for cut: Vector2 in cuts:
			var row := PackedVector3Array()
			var inset := root * (1.0 - smoothstep(0.07, 0.58, cut.y)) * 1.16
			# Overlap only toward a neighbor. The folded roots already meet.
			var overlap := 0.4 if cut.x > 0 and (root == Vector3.ZERO or cut.y > 0.44) else 0.0
			for j: int in 10:
				var a := j * TAU / 10 + 0.13 * sin(phase)
				var radius := cut.x * (0.954 + 0.043 * sin(3 * a + phase))
				var x := cos(a) * radius
				var z := sin(a) * radius
				if center + Vector2(signf(x) * WalkArea.CELL_M, 0) in centers:
					x += cos(a) * overlap
				if center + Vector2(0, signf(z) * WalkArea.CELL_M) in centers:
					z += sin(a) * overlap
				# Keep the taller neighbors outside both ends of the rope's click boxes.
				if p.x == -2 and p.z == 8:
					x = minf(x, 1.1)
				if p.x == 4 and p.z == 8:
					x = maxf(x, -1.08)
				var tilt := 0.48 * z if notch else 0.122 * x * sin(phase) + 0.083 * z * cos(phase)
				row.append(Vector3(p.x + x, lerpf(low, high, cut.y) + tilt, p.z + z) + inset)
			rows.append(row)
		k.skin(rows, [rock.darkened(0.48), rock.darkened(0.28), rock.darkened(0.09), rock.darkened(0.31),
			rock.darkened(0.22), rock, rock.lightened(0.1), rock.lerp(BISCUIT, 0.39), rock.lerp(CREAM, 0.39)])


## Nine posts following the curve of the shelf. The four keepsakes hang in the gap between rails.
static func rail(k: RoundKit, tips: Array[Vector3]) -> void:
	for tip: Vector3 in tips:
		var foot := Vector3(tip.x, UmbraLedge.height(tip.x, tip.z) - 0.13, tip.z)
		k.rod(foot, tip, 0.069, IRON, 7)
		k.lathe([Vector2(0, -0.136), Vector2(0.077, -0.127), Vector2(0.085, -0.059),
			Vector2(0.104, 0.024), Vector2(0.086, 0.083), Vector2(0, 0.119)],
			[BARK, CLAY, BRASS, BISCUIT, CREAM], tip, Vector3.ZERO, 8)
		k.rod(tip - Vector3.UP * 0.569, tip - Vector3.UP * 0.427, 0.079, CHESTNUT, 7)
	var lower: Array[Vector3] = []
	for tip: Vector3 in tips:
		lower.append(tip - Vector3.UP * 0.49)
	k.tube(tips, 0.06, BISCUIT, 8)
	k.tube(lower, 0.048, CLAY)
	for i: int in [0, 2, 5, 7]:
		var across := tips[i].direction_to(tips[i + 1])
		k.frame = Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), tips[i].lerp(tips[i + 1], 0.5))
		if i in [0, 7]:
			_scarf(k, SAGE if i == 0 else ROSE)
		elif i == 2:
			_mittens(k)
		else:
			_field_bag(k)


## Two scarves in the colors of the ponchos, each folded over the handrail.
static func _scarf(k: RoundKit, dye: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var folds: Array[Vector3] = [Vector3(0, -0.396, 0), Vector3(0.252, -0.386, 0.041),
		Vector3(0.256, -0.34, 0.044), Vector3(0.248, -0.303, 0.042), Vector3(0.235, -0.111, 0.051),
		Vector3(0.216, 0.016, 0.091), Vector3(0.201, 0.082, 0.052), Vector3(0, 0.1, 0)]
	for fold: Vector3 in folds:
		var row := PackedVector3Array()
		for j: int in 12:
			var a := TAU * j / 12
			row.append(Vector3(fold.x * cos(a), fold.y + 0.107 * fold.x * cos(a),
				fold.z * sin(a) * (1 + 0.117 * cos(4 * a))))
		rows.append(row)
	k.skin(rows, [BARK, dye, CREAM, dye, dye, dye.lightened(0.12), dye])
	for i: int in 5:
		var x := (i - 2) * 0.088
		k.rod(Vector3(x, -0.376 + x * 0.107, 0), Vector3(x - 0.013, -0.43 + x * 0.107, 0), 0.012, CREAM, 4)


static func _mittens(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var x := side * 0.139
		k.tube([Vector3(side * 0.052, 0, 0), Vector3(x, -0.069, 0), Vector3(x, -0.164, 0)], 0.015, CREAM, 5)
		k.ball(Vector3(0.193, 0.259, 0.115), CLAY, Vector3(x, -0.27, 0), Vector3(0, 0, side * 9), 9)
		k.ball(Vector3(0.107, 0.136, 0.087), CLAY, Vector3(x * 0.46, -0.245, 0.01), Vector3(0, 0, -side * 30), 7)
		k.ball(Vector3(0.203, 0.094, 0.134), CREAM, Vector3(x, -0.155, 0), Vector3.ZERO, 8)


static func _field_bag(k: RoundKit) -> void:
	for x: float in [-0.164, 0.164]:
		k.ring(0.065, 0.016, BRASS, Vector3(x, 0, 0), AXLE, 9)
		k.rod(Vector3(x, -0.059, 0), Vector3(x, -0.185, 0), 0.021, CHESTNUT, 6)
	k.box(Vector3(0.543, 0.106, 0.254), PLUM, Vector3(0, -0.273, 0), FACE, 0.082)
	k.box(Vector3(0.514, 0.047, 0.145), BISCUIT, Vector3(0, -0.215, 0.043), FACE, 0.064)
	k.ball(Vector3(0.072, 0.076, 0.04), BARK, Vector3(0, -0.261, 0.065), Vector3.ZERO, 6)


## Two places on each bench. The padded back faces the camera, the sitters look out at Mars.
## With `low` the back is folded away, so a full bench shows its people and not its padding.
static func bench(k: RoundKit, center: Vector3, low: bool = false) -> void:
	k.frame = RoundKit.pose(center)
	var pad := MOSS if center.x < 0 else PLUM
	for side: int in [-1, 1]:
		var x := side * 1.32
		for dir: int in [-1, 1]:
			var z := dir * 0.283
			var floor_y := UmbraLedge.height(center.x + x, center.z + z) - center.y
			var foot := Vector3(x, floor_y, z)
			k.rod(foot - Vector3.UP * 0.06, Vector3(x, -0.054, z * 0.68), 0.058, IRON)
			k.lathe([Vector2(0, -0.097), Vector2(0.093, -0.065), Vector2(0.092, 0.043),
				Vector2(0.076, 0.076), Vector2(0, 0.088)], [BARK, CHESTNUT, BRASS, BISCUIT], foot, Vector3.ZERO, 7)
		k.box(Vector3(1.546, 0.143, 0.554), pad.lightened(0.21), Vector3(side * 0.79, 0.006, -0.092), Vector3.ZERO, 0.21, 0.064)
		if low:
			continue
		k.tube([Vector3(x, -0.122, 0.17), Vector3(x, 0.074, 0.258),
			Vector3(x, 0.574, 0.295), Vector3(x, 0.642, 0.258)], 0.065, IRON, 7)
		k.ball(Vector3(0.079, 0.077, 0.049), BISCUIT, Vector3(x, 0.435, 0.351), Vector3.ZERO, 6)
		k.box(Vector3(1.553, 0.127, 0.414), pad, Vector3(side * 0.791, 0.389, 0.228), FACE, 0.156, 0.057)
	k.box(Vector3(3.362, 0.166, 0.732), CLAY, Vector3(0, -0.114, 0), Vector3.ZERO, 0.18, 0.059)
	if not low:
		k.box(Vector3(3.238, 0.209, 0.124), CHESTNUT, Vector3(0, 0.154, 0.236), Vector3.ZERO, 0.058)
		k.box(Vector3(3.309, 0.139, 0.201), BISCUIT, Vector3(0, 0.61, 0.231), Vector3.ZERO, 0.091)
		for side: int in [-1, 1]:
			for i: int in 6:
				var x := side * (0.316 + i * 0.148)
				k.rod(Vector3(x - 0.041, 0.476, 0.296), Vector3(x + 0.041, 0.484, 0.296), 0.011, CREAM, 4)
		# One eclipse button across the meeting edges of the two back pads.
		k.can(0.148, 0.141, 0.063, BRASS, Vector3(0, 0.391, 0.263), FACE, 12)
		k.ball(Vector3(0.216, 0.223, 0.057), NIGHT, Vector3(0.019, 0.389, 0.328), Vector3.ZERO, 10)
	if center.x > 0:
		var hook: Array[Vector3] = [Vector3(1.59, -0.076, 0.27), Vector3(1.59, 1.29, 0.27)]
		for i: int in range(1, 11):
			var a := i * PI / 7
			hook.append(Vector3(1.4 + cos(a) * 0.19, 1.29 + sin(a) * 0.19, 0.27))
		k.tube(hook, 0.043, BRASS, 7)
		k.ball(Vector3.ONE * 0.125, CLAY, hook[-1], Vector3.ZERO, 7)


## Keep all twenty-two graduations. A dark moon bites into the brass sight at the top.
static func staff(k: RoundKit, foot: Vector3) -> void:
	k.frame = RoundKit.pose(foot)
	k.lathe([Vector2(0, 0), Vector2(0.107, 0.014), Vector2(0.108, 0.233),
		Vector2(0.086, 0.307), Vector2(0.073, 0.332), Vector2(0.072, 2.488),
		Vector2(0.098, 2.512), Vector2(0.083, 2.551), Vector2(0, 2.565)],
		[BARK, IRON, CLAY, BRASS, BISCUIT, BRASS, CHESTNUT, CREAM], Vector3.ZERO, Vector3.ZERO, 12)
	for i: int in 22:
		var p := Vector3.UP * (0.37 + i * 0.1)
		var big := i % 5 == 0
		k.rod(p, p + Vector3.UP * (0.047 if big else 0.03), 0.108 if big else 0.082, IRON if big else BARK)
		if big:
			k.ball(Vector3(0.052, 0.053, 0.036), CREAM, p + Vector3(0, 0.024, 0.09), Vector3.ZERO, 6)
	k.ring(0.084, 0.022, BRASS, Vector3.UP * 2.627, FACE, 12)
	k.ball(Vector3(0.113, 0.113, 0.068), PLUM, Vector3(0.031, 2.626, 0), Vector3.ZERO, 8)


## The original beads shine through two bent cage wires under each fluted shade.
static func hoods(k: RoundKit, lamps: Array[Vector3]) -> void:
	for p: Vector3 in lamps:
		k.frame = RoundKit.pose(p)
		k.lathe([Vector2(0, -0.083), Vector2(0.157, -0.072), Vector2(0.162, 0.086),
			Vector2(0.132, 0.126), Vector2(0.078, 0.152), Vector2(0.089, 0.206),
			Vector2(0.158, 0.233), Vector2(0.155, 0.27), Vector2(0, 0.271)],
			[NIGHT, IRON, PLUM, BRASS, CHESTNUT, IRON, BRASS, BARK], Vector3.ZERO, Vector3.ZERO, 10)
		for side: int in [-1, 1]:
			k.tube([Vector3(side * 0.127, 0.245, 0), Vector3(side * 0.14, 0.384, 0.043),
				Vector3(side * 0.127, 0.529, 0)], 0.016, BARK, 5)
		k.lathe([Vector2(0, 0.496), Vector2(0.145, 0.486), Vector2(0.164, 0.508),
			Vector2(0.159, 0.542), Vector2(0.11, 0.566), Vector2(0.087, 0.615),
			Vector2(0.045, 0.625), Vector2(0.036, 0.665), Vector2(0, 0.674)],
			[BISCUIT, BRASS, CLAY, PLUM, IRON, PLUM, BRASS, CREAM], Vector3.ZERO, Vector3.ZERO, 10)


static func beads(k: RoundKit, lamps: Array[Vector3]) -> void:
	for p: Vector3 in lamps:
		k.ball(Vector3(0.32, 0.34, 0.32), CREAM, p + Vector3.UP * 0.39, Vector3.ZERO, 10)
