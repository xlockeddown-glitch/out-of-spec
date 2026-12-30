class_name HullabalooTownArt
extends RefCounted
## Ta-Dah's show ring and bunting. Work in town coordinates, with +Z toward the walker.

const CREAM := Color("#ffe9c4")
const BISCUIT := Color("#eeb17e")
const CLAY := Color("#cd654b")
const CHESTNUT := Color("#994c39")
const BARK := Color("#5b3443")
const PLUM := Color("#853e69")
const ROSE := Color("#e27889")
# The town's own loud paints, for what has to be seen across the road.
const MAGENTA := HullabalooTown.MAGENTA
const MUSTARD := HullabalooTown.MUSTARD
const TEAL := HullabalooTown.TEAL
const ORANGE := HullabalooTown.ORANGE


# --- Asterisk's show ring ---------------------------------------------------------

const BAYS := 10
const FLOOR_M := 0.08
const RAIL_M := 2.47


static func pen(parent: Node3D) -> void:
	_show(parent, "Mat", "tadah_mat", _mat)
	_show(parent, "Fence", "tadah_fence", _fence)
	_show(parent, "Prize", "tadah_prize", _prize, Vector3(0, 0.55, 2.43), Vector3(-16, 0, -9))


## A piece in the town's own flat paint.
static func _show(parent: Node3D, title: String, key: String, draw: Callable, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var piece := RoundKit.node(parent, title, key, draw, at, turn)
	piece.material_override = _dyed(Color.WHITE)
	return piece


## A fluted edge and a big sunburst in the weave. The center stays flat under all four feet.
static func _mat(k: RoundKit) -> void:
	# Radius, height, depth of the fold.
	var cuts: Array[Vector3] = [
		Vector3(0, -0.006, 0), Vector3(2.33, -0.006, 0.11), Vector3(2.4, 0.038, 0.11),
		Vector3(2.35, FLOOR_M, 0.11), Vector3(2.19, FLOOR_M, 0.11),
		Vector3(1.91, FLOOR_M, 0.49), Vector3(0, FLOOR_M, 0)]
	var rows: Array[PackedVector3Array] = []
	for cut: Vector3 in cuts:
		var row := PackedVector3Array()
		for j: int in BAYS * 6:
			var a := TAU * j / (BAYS * 6)
			var r: float = cut.x - cut.z * [0.0, 0.5, 1.0, 0.5, 0.0, 0.0][j % 6]
			row.append(Vector3(r * cos(a), cut.y, r * sin(a)))
		rows.append(row)
	k.skin(rows, [PLUM, MAGENTA, MAGENTA, CREAM, ORANGE, Color("#f8cf94")])


static func _fence(k: RoundKit) -> void:
	for i: int in BAYS:
		var a := TAU * i / BAYS
		var out := Vector3(cos(a), 0, sin(a))
		k.frame = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), out * RAIL_M)
		_post(k, i)
	k.frame = Transform3D.IDENTITY
	_rail(k, false)
	_rail(k, true)


## Splayed feet, a pinched waist and a mushroom cap. Two shorter posts wear the horns.
static func _post(k: RoundKit, i: int) -> void:
	var gate := i == 2 or i == 3
	var lean := 0.085 if i % 2 else -0.085
	if i > BAYS / 2:
		lean = -lean
	var lift := 0.73 if gate else (0.916 if i % 2 else 0.84)
	var dye := PLUM if gate else (ORANGE if i % 2 else TEAL)
	var cap := MAGENTA if gate else (MUSTARD if i % 2 else CREAM)
	# Radius, height and outward kick.
	var cuts: Array[Vector3] = [
		Vector3(0, -0.011, 0), Vector3(0.196, -0.011, -0.005), Vector3(0.18, 0.14, 0),
		Vector3(0.12, 0.23, -0.02), Vector3(0.131, lift - 0.185, -0.02),
		Vector3(0.196, lift - 0.15, -0.008), Vector3(0.203, lift - 0.11, -0.012), Vector3(0.169, lift - 0.043, 0.005),
		Vector3(0.09, lift - 0.008, 0.014), Vector3(0, lift, 0.014)]
	var rows: Array[PackedVector3Array] = []
	for cut: Vector3 in cuts:
		var row := PackedVector3Array()
		for j: int in 12:
			var a := TAU * j / 12
			var x := cut.x * cos(a) + lean * cut.y
			row.append(Vector3(x, cut.y, cut.z + cut.x * sin(a)))
		rows.append(row)
	k.skin(rows, [BARK, dye, MUSTARD, CREAM, dye, cap, cap, cap, cap.lightened(0.3)])
	if gate:
		_horn(k, 1 if i == 2 else -1)


## The stripes turn with the curve, like a pair of little ram horns.
static func _horn(k: RoundKit, side: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var center := Vector3(0.044 * side, 0.744, 0.012)
	for step: int in 15:
		var i := step * 0.5
		var a := -1.82 + 0.73 * i
		var spoke := Vector3(side * cos(a), sin(a), 0)
		var at := center + spoke * (0.171 - i * 0.014)
		var radius := 0.0 if step == 0 or step == 14 else 0.12 - 0.012 * maxf(i, 1.0)
		var row := PackedVector3Array()
		for j: int in 8:
			var turn := j * TAU / 8
			row.append(at + radius * (spoke * cos(turn) + Vector3.BACK * sin(turn)))
		rows.append(row)
	k.skin(rows, [ORANGE, MUSTARD, MUSTARD, CREAM, CREAM])


## Each rail runs right through the posts. Join the last section back to the first.
static func _rail(k: RoundKit, high: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	const STEPS := 6
	for j: int in BAYS * STEPS:
		var a := TAU * j / (BAYS * STEPS)
		var out := Vector3(cos(a), 0, sin(a))
		var dip := minf(1.0, 1.35 * sin(PI * (j % STEPS) / STEPS))
		var front := j >= 2 * STEPS and j <= 3 * STEPS
		var y := 0.68 - dip * 0.15 if high else 0.315 - dip * 0.057
		if front and high:
			y = 0.56 + dip * 0.046
		var radius := RAIL_M - dip * (0.068 if front else 0.019)
		var row := PackedVector3Array()
		for n: int in 8:
			var angle := n * TAU / 8
			var height := (0.112 if high else 0.075) * sin(angle)
			row.append(out * (radius + 0.074 * cos(angle)) + Vector3.UP * (y + height))
		rows.append(row)
	rows.append(rows[0])
	# Painted like a barber's pole, two bays of color to a stripe.
	var tints: Array[Color] = [MUSTARD, MUSTARD, ORANGE, ORANGE]
	if high:
		tints = [MAGENTA, MAGENTA, CREAM, CREAM]
	k.skin(rows, tints)


## A prize as big as the gate. Pin both tails behind the pleats.
static func _prize(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var tail: Array[PackedVector3Array] = []
		for cut: Vector3 in [Vector3(0, 0, 0), Vector3(0.09, -0.07, 0.04),
				Vector3(0.13, -0.28, 0.043), Vector3(0.135, -0.395, 0.032), Vector3(0, -0.44, 0)]:
			var row := PackedVector3Array()
			for i: int in 8:
				var a := TAU * i / 8
				var x := side * (0.055 - cut.y * 0.72) + cut.x * cos(a)
				row.append(Vector3(x, cut.y, cut.z * sin(a) - 0.055))
			tail.append(row)
		k.skin(tail, [PLUM, MAGENTA, CREAM, MAGENTA])
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, -0.11), Vector2(0.295, -0.079), Vector2(0.357, -0.012),
			Vector2(0.31, 0.058), Vector2(0, 0.087)]:
		var row := PackedVector3Array()
		for i: int in 32:
			var a := TAU * i / 32
			var r: float = cut.x * [1.0, 0.93, 0.75, 0.93][i % 4]
			row.append(Vector3(r * cos(a), r * sin(a), cut.y))
		rows.append(row)
	k.skin(rows, [PLUM, MAGENTA, MAGENTA, ORANGE])
	k.lathe([Vector2(0, 0), Vector2(0.179, 0.03), Vector2(0.205, 0.089),
		Vector2(0.174, 0.132), Vector2(0.138, 0.123), Vector2(0, 0.13)],
		[ORANGE, MUSTARD, CREAM, ORANGE, MUSTARD], Vector3.ZERO, Vector3(90, 0, 0), 16)
	var star := PackedVector2Array()
	for i: int in 10:
		star.append(Vector2.from_angle(PI / 2 + TAU * i / 10) * (0.048 if i % 2 else 0.102))
	_slab(k, star, Vector3.ZERO, 0.11, 0.155, 0.01, [PLUM])


# --- The yard --------------------------------------------------------------------

## What the parcel market sells: a hatbox on a fat basket, two parcels on a keg, and a pile that should have fallen.
static func market(parent: Node3D) -> void:
	_show(parent, "Parcels", "tadah_market", _parcels)


static func _parcels(k: RoundKit) -> void:
	var teal := HullabalooTown.TEAL
	var deep := teal.darkened(0.3)
	var loud := HullabalooTown.MAGENTA
	k.lathe([Vector2(0, 0), Vector2(0.27, 0), Vector2(0.375, 0.16), Vector2(0.382, 0.31), Vector2(0.3, 0.45),
		Vector2(0.37, 0.5), Vector2(0.36, 0.56), Vector2(0, 0.55)],
		[deep, deep, teal, teal, deep, BISCUIT, CREAM], Vector3(-0.84, 0, 0), Vector3.ZERO, 14)
	k.lathe([Vector2(0, 0), Vector2(0.28, 0), Vector2(0.31, 0.09), Vector2(0.38, 0.12), Vector2(0.385, 0.2),
		Vector2(0.35, 0.23), Vector2(0.35, 0.34), Vector2(0.385, 0.37), Vector2(0.38, 0.45), Vector2(0.31, 0.48),
		Vector2(0.29, 0.55), Vector2(0, 0.55)],
		[BARK, CHESTNUT, BARK, BISCUIT, BARK, CLAY, BARK, BISCUIT, BARK, CHESTNUT, CLAY], Vector3.ZERO, Vector3.ZERO, 14)
	k.lathe([Vector2(0, 0), Vector2(0.375, 0), Vector2(0.382, 0.1), Vector2(0.26, 0.21), Vector2(0.25, 0.32),
		Vector2(0.35, 0.44), Vector2(0.385, 0.54), Vector2(0, 0.55)],
		[PLUM, PLUM, loud, PLUM, loud, PLUM, CREAM], Vector3(0.84, 0, 0), Vector3.ZERO, 14)
	# The hatbox, its lid pushed up on one side by a bow.
	k.lathe([Vector2(0, 0), Vector2(0.235, 0), Vector2(0.255, 0.16), Vector2(0.3, 0.15), Vector2(0.3, 0.215), Vector2(0, 0.245)],
		[CLAY, CREAM, CLAY, CLAY, loud], Vector3(-0.84, 0.545, 0), Vector3(0, 0, 4), 16)
	_bow(k, Vector3(-0.86, 0.785, 0.02), 0.72, deep)
	_parcel(k, Vector3(0.02, 0.69, 0), Vector3(0.66, 0.29, 0.52), Vector3(0, 9, 2), HullabalooTown.MUSTARD, PLUM)
	_parcel(k, Vector3(-0.05, 0.955, 0.01), Vector3(0.44, 0.25, 0.42), Vector3(0, -17, -5), loud, CREAM)
	_bow(k, Vector3(-0.055, 1.07, 0.01), 0.55, CREAM)
	_parcel(k, Vector3(0.84, 0.68, 0), Vector3(0.67, 0.27, 0.52), Vector3(0, -7, -2), CREAM, CLAY)
	_parcel(k, Vector3(0.79, 0.93, 0.02), Vector3(0.5, 0.26, 0.46), Vector3(0, 14, 5), teal, BARK)
	_parcel(k, Vector3(0.87, 1.165, 0), Vector3(0.4, 0.23, 0.38), Vector3(0, -24, -8), CLAY, CREAM)
	_bow(k, Vector3(0.88, 1.26, 0), 0.66, loud)


## A plump parcel with ribbon both ways. The ribbon stands a little proud on every side.
static func _parcel(k: RoundKit, at: Vector3, size: Vector3, turn: Vector3, wrap: Color, tie: Color) -> void:
	k.box(size, wrap, at, turn, 0.09, 0.055)
	k.box(Vector3(0.1, size.y + 0.02, size.z + 0.024), tie, at, turn, 0.02, 0.055)
	k.box(Vector3(size.x + 0.024, size.y + 0.012, 0.085), tie, at, turn, 0.02, 0.055)


static func _bow(k: RoundKit, at: Vector3, big: float, tie: Color) -> void:
	for side: int in [-1, 1]:
		k.ball(Vector3(0.24, 0.11, 0.15) * big, tie, at + Vector3(side * 0.115, 0.025, 0) * big, Vector3(0, side * 14, side * 24), 8)
	k.ball(Vector3(0.12, 0.13, 0.13) * big, tie.darkened(0.16), at + Vector3.UP * 0.02 * big, Vector3.ZERO, 7)


## The spare lamps: bowed planks between four fat corner pegs, and more bulbs than the crate can hold.
static func lamp_crate(parent: Node3D) -> void:
	_show(parent, "Crate", "tadah_lamp_crate", _crate)


static func _crate(k: RoundKit) -> void:
	k.box(Vector3(1.12, 0.5, 0.78), BARK, Vector3.UP * 0.27, Vector3.ZERO, 0.06, 0.03)
	for i: int in 3:
		var y := 0.14 + i * 0.225
		var tilt: float = [1.5, -2.0, 1.0][i]
		var wood: Color = [CHESTNUT, CLAY, BISCUIT][i]
		for side: int in [-1, 1]:
			k.box(Vector3(1.2, 0.185, 0.075), wood, Vector3(0, y, side * 0.405), Vector3(0, 0, tilt * side), 0.03, 0.03)
			k.box(Vector3(0.075, 0.185, 0.8), wood, Vector3(side * 0.575, y, 0), Vector3(tilt, 0, 0), 0.03, 0.03)
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			k.lathe([Vector2(0, 0), Vector2(0.095, 0), Vector2(0.105, 0.06), Vector2(0.066, 0.12), Vector2(0.066, 0.6),
				Vector2(0.105, 0.65), Vector2(0.1, 0.72), Vector2(0, 0.78)],
				[PLUM, PLUM, BARK, HullabalooTown.MUSTARD, BARK, ROSE, ROSE], Vector3(x * 0.55, 0, z * 0.365), Vector3.ZERO, 8)
	# The board stands just behind the letters.
	k.box(Vector3(0.86, 0.31, 0.03), CREAM, Vector3(0, 0.41, 0.455), Vector3.ZERO, 0.012, 0.012)
	var loop: Array[Vector3] = []
	for i: int in 15:
		var t := TAU * i / 7.0
		loop.append(Vector3(0.45 * sin(t), 0.68 + 0.07 * cos(t * 3.5), 0.29 * sin(2 * t + t / 4)))
	k.tube(RoundKit.curve(loop, 3), 0.035, HullabalooTown.INK, 5)
	var spots: Array[Vector3] = [Vector3(-0.4, 0.72, 0.17), Vector3(-0.13, 0.74, 0.2), Vector3(0.17, 0.72, 0.22), Vector3(0.42, 0.72, 0.12),
		Vector3(-0.33, 0.74, -0.16), Vector3(0, 0.79, -0.06), Vector3(0.3, 0.76, -0.17)]
	for i: int in spots.size():
		var turn := Vector3([-38, 24, -20, 35, 30, -12, -30][i], i * 51, [50, -28, 34, -52, 44, -10, -40][i])
		_lamp(k, spots[i], turn, [HullabalooTown.MAGENTA, HullabalooTown.MUSTARD, CREAM, HullabalooTown.ORANGE,
			HullabalooTown.MUSTARD, HullabalooTown.MAGENTA, CREAM][i])


## A fat pear of a bulb with a ridged cap.
static func _lamp(k: RoundKit, at: Vector3, turn: Vector3, tint: Color) -> void:
	k.lathe([Vector2(0, -0.13), Vector2(0.055, -0.13), Vector2(0.065, -0.08), Vector2(0.05, -0.065), Vector2(0.065, -0.04),
		Vector2(0.11, 0.02), Vector2(0.125, 0.075), Vector2(0.09, 0.14), Vector2(0, 0.17)],
		[HullabalooTown.INK, HullabalooTown.INK, BARK, BARK, tint, tint, tint.lightened(0.18), tint.lightened(0.35)], at, turn, 9)


## The menders' board: a ticket with bitten corners in a wavy frame, on two pins with their heads showing.
static func lamp_board(parent: Node3D, wide: float) -> void:
	_show(parent, "Board", "tadah_lamp_board", _board.bind(wide * 0.5))


static func _board(k: RoundKit, half: float) -> void:
	for side: int in [-1, 1]:
		k.lathe([Vector2(0, 0), Vector2(0.09, 0), Vector2(0.095, 0.09), Vector2(0.06, 0.17), Vector2(0.06, 0.36),
			Vector2(0.095, 0.43), Vector2(0.095, 0.5), Vector2(0.06, 0.57), Vector2(0.06, 0.95), Vector2(0, 0.95)],
			[BARK, PLUM, ROSE, CLAY, BARK, CREAM, BARK, CLAY, CLAY], Vector3(side * 1.45, 0, 0), Vector3(0, 0, side * 2.5), 9)
	var frame := PackedVector2Array()
	# Even scallops all the way round, a dip between each two.
	var far := Vector2(half - 0.01, 0.755)
	var along := 14
	var up := 6
	for side: int in 4:
		var many := up if side % 2 == 0 else along
		var from := far * Vector2(1 if side in [0, 1] else -1, -1 if side in [0, 3] else 1)
		var to := far * Vector2(1 if side in [0, 3] else -1, 1 if side in [0, 1] else -1)
		for i: int in many * 2:
			var p := from.lerp(to, i / (many * 2.0))
			if i == 0:
				p -= p.sign() * 0.05
			elif i % 2 == 0:
				p -= p.sign() * (Vector2(0.045, 0) if side % 2 == 0 else Vector2(0, 0.045))
			frame.append(p)
	_slab(k, frame, Vector3(0, 1.55, 0), -0.07, 0.07, 0.03, [CHESTNUT, HullabalooTown.MUSTARD, HullabalooTown.MUSTARD, HullabalooTown.MUSTARD])
	var plate := PackedVector2Array()
	var size := Vector2(half - 0.13, 0.625)
	for corner: int in 4:
		var way := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1)
		for step: int in 5:
			var a := PI / 2 * (step if corner % 2 else 4 - step) / 4.0
			plate.append(way * (size - Vector2(cos(a), sin(a)) * 0.13))
	_slab(k, plate, Vector3(0, 1.55, 0), 0.05, 0.11, 0.015, [CREAM])
	for x: int in [-1, 1]:
		for y: int in [-1, 1]:
			k.ball(Vector3(0.19, 0.19, 0.11), HullabalooTown.MAGENTA if x == y else HullabalooTown.TEAL,
				Vector3(x * (half - 0.14), 1.55 + y * 0.61, 0.073), Vector3.ZERO, 10)


## A thick cut-out facing the walker, with its edges taken off. The outline must be seen whole from its middle.
static func _slab(k: RoundKit, outline: PackedVector2Array, at: Vector3, back: float, front: float, soft: float, tints: Array[Color]) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(-1, back), Vector2(soft, back), Vector2(0, back + soft), Vector2(0, front - soft),
			Vector2(soft, front), Vector2(-1, front)]:
		var row := PackedVector3Array()
		for p: Vector2 in outline:
			var flat := Vector2.ZERO if cut.x < 0 else p - p.normalized() * cut.x
			row.append(at + Vector3(flat.x, flat.y, cut.y))
		rows.append(row)
	var shades: Array[Color] = []
	for i: int in 5:
		shades.append(tints[mini(i, tints.size() - 1)])
	k.skin(rows, shades, true, RoundKit.MATTE, false, false, false, true)


## A clipped ticket for the parcel market, two tails for the festival, a kite otherwise.
## The cut runs clockwise from the top left. Heights are fractions of the drop.
const TICKET: Array[Vector2] = [
	Vector2(-0.94, 0), Vector2(0.94, 0), Vector2(1, 0.72), Vector2(0.69, 0.96),
	Vector2(-0.56, 1), Vector2(-0.94, 0.82), Vector2(-1, 0.35)]
const TAILS: Array[Vector2] = [
	Vector2(-0.78, 0), Vector2(0.8, 0), Vector2(0.91, 0.28), Vector2(1, 1),
	Vector2(0.07, 0.57), Vector2(-1, 0.93), Vector2(-0.88, 0.27)]
const KITE: Array[Vector2] = [
	Vector2(-0.62, 0), Vector2(0.62, 0), Vector2(1, 0.25), Vector2(0.83, 0.46),
	Vector2(0.14, 1), Vector2(-0.72, 0.52), Vector2(-1, 0.27)]
const FOLD := Color("#ffe5d8")
## A dark hem all round, drawn over the ink's own color.
const HEM := Color("#a8688a")

static var _cloth: Dictionary[Color, StandardMaterial3D] = {}


## Let the folds shade the window's ink without changing the paint on the rest of the town.
static func _dyed(ink: Color) -> StandardMaterial3D:
	if not _cloth.has(ink):
		var dye := HullabalooTown.paint(ink).duplicate() as StandardMaterial3D
		dye.vertex_color_use_as_albedo = true
		dye.vertex_color_is_srgb = true
		_cloth[ink] = dye
	return _cloth[ink]


## One batch per ink so the window can still paint all the flags at once.
static func bunting(town: HullabalooTown, ribs: bool) -> void:
	var inks: Array[Color] = [MAGENTA, MUSTARD, TEAL, CREAM]
	var batches: Array[MeshInstance3D] = []
	for i: int in inks.size():
		var flags := RoundKit.node(town, "Flags%d" % i, _key(ribs, i, ""), _lines.bind(ribs, i, KITE))
		flags.material_override = _dyed(inks[i])
		town.window.banner(flags, inks[i])
		batches.append(flags)
	_show(town, "FlagCords", _key(ribs, -1, ""), _lines.bind(ribs, -1, KITE))
	town.window.banners_changed.connect(_recut.bind(batches, ribs))


static func _key(ribs: bool, ink: int, edition: String) -> String:
	return "tadah_flags_%s_%d_%s" % ["high" if ribs else "low", ink, edition]


static func _recut(edition: String, batches: Array[MeshInstance3D], ribs: bool) -> void:
	var cut: Array[Vector2] = KITE
	if edition == "festival":
		cut = TAILS
	elif edition == "plain":
		cut = TICKET
	for i: int in batches.size():
		var ink := (batches[i].material_override as StandardMaterial3D).albedo_color
		batches[i].material_override = _dyed(ink)
		batches[i].mesh = RoundKit.made(_key(ribs, i, edition), _lines.bind(ribs, i, cut))


## The short runs still hang between lamp posts when the wall has lost its ribs.
static func _lines(k: RoundKit, ribs: bool, ink: int, cut: Array[Vector2]) -> void:
	var lamps: Array[float] = HullabalooTown.LAMPS
	for i: int in range(1, lamps.size()):
		var deg := lamps[i - 1]
		var start := HullabalooTown._lamp_top(deg)
		var end := HullabalooTown._lamp_top(lamps[i])
		var sag := Vector3.DOWN * (0.25 if ribs else 0.375)
		_span(k, ink, cut, start, end, sag, 9, 0.5 if ribs else 0.36, deg)
	if not ribs:
		return
	for deg: float in HullabalooTown.TOWER_LINES:
		var side := Vector2.from_angle(deg_to_rad(deg)) * 1.25
		var start := Vector3(side.x, 5.0, -side.y)
		# Bow the one over the chimes clear of their sign.
		var sag := Vector3(-0.34, -0.54, 0) if deg == 302 else Vector3.DOWN * 0.35
		_span(k, ink, cut, start, HullabalooTown._lamp_top(deg), sag, 11, 0.6, deg)
	for i: int in HullabalooTown.RIB_LINES.size():
		var first: float = HullabalooTown.RIB_LINES[i][0]
		var last: float = HullabalooTown.RIB_LINES[i][1]
		var start := HullabalooTown._rib_tip(first)
		var end := HullabalooTown._rib_tip(last)
		_span(k, ink, cut, start, end, Vector3.DOWN * 0.3, 9, 0.65, first)


## Bend each cord through the middle of every hanging edge. The high ends turn down
## into the orange collars on the ribs.
static func _span(k: RoundKit, ink: int, cut: Array[Vector2], start: Vector3, end: Vector3,
		sag: Vector3, count: int, drop: float, from_deg: float) -> void:
	var knots: Array[Vector3] = [start]
	var short := drop < 0.4
	for i: int in count:
		var t := (i + 0.5) / count
		if from_deg == 58 and i < 2:  # Leave the dial numbers clear.
			t += 0.034 * (2 - i)
		var hook := start.lerp(end, t) + sag * 4 * t * (1 - t)
		if ink == -1:
			knots.append(hook)
			# A pompom in each gap, clear of the two places a sign shows through.
			if i > 0 and not short and from_deg not in [58.0, 76.0]:
				var gap := (hook + knots[-2]) / 2
				k.ball(Vector3.ONE * 0.12, [CREAM, MAGENTA, MUSTARD, TEAL][i % 4], gap, Vector3.ZERO, 8)
		elif ink == i % 4:
			var half_width := 0.22 if short else drop * 0.42
			var seam := 0.12 if short else 0.05
			var wind := sin(hook.x * 2.3 + hook.z)
			# A shallower hem over the claim on the back wall.
			var hem := 0.48 if from_deg == 76 and i >= 2 and i <= 6 else drop
			_pennant(k, hook, half_width, seam, hem, wind, cut)
	if ink == -1:
		knots.append(end)
		if start.y > 6:
			knots.push_front(start + Vector3.DOWN * 0.57)
			knots.append(end + Vector3.DOWN * 0.57)
		k.tube(knots, 0.018, PLUM, 5)


## A padded fold with a ridge on each side. Kick the loose end out in the breeze.
static func _pennant(k: RoundKit, hook: Vector3, width: float, seam: float, drop: float,
		wind: float, cut: Array[Vector2]) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 5:
		rows.append(PackedVector3Array())
	var depth := 0.017 if drop >= 0.4 else 0.0
	var middle := hook + Vector3(wind * width * 0.07, seam - (seam + drop) * 0.32, depth)
	var line := PackedVector2Array()
	for i: int in cut.size():
		var next := cut[(i + 1) % cut.size()]
		line.append(cut[i])
		# Puff out the middle of every side but the one on the cord.
		line.append((cut[i] + next) / 2 + (next - cut[i]).orthogonal() * (0.07 if i > 0 else 0.0))
		line[-1].y = minf(line[-1].y, 1.0)
	for p: Vector2 in line:
		var x := p.x + 0.22 * wind * p.y * (1 - absf(p.x))
		var y := lerpf(seam, -drop, p.y) + wind * p.x * 0.017
		var z := depth - 0.008 + p.y * (0.012 + wind * 0.008)
		var at := hook + Vector3(x * width, y, z)
		var hem := at.lerp(middle, 0.24)
		rows[0].append(middle + Vector3.FORWARD * 0.0145)
		rows[1].append(hem + Vector3.FORWARD * 0.005)
		rows[2].append(at)
		rows[3].append(hem + Vector3.BACK * 0.005)
		rows[4].append(middle + Vector3.BACK * 0.0145)
	k.skin(rows, [Color.WHITE, HEM, HEM, FOLD], true, RoundKit.MATTE, false, false, false, true)
