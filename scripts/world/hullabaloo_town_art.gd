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
const SAGE := Color("#92b588")
const MOSS := Color("#517759")


# --- Asterisk's show ring ---------------------------------------------------------

const BAYS := 10
const FLOOR_M := 0.08
const RAIL_M := 2.47


static func pen(parent: Node3D) -> void:
	RoundKit.node(parent, "Mat", "tadah_mat", _mat)
	RoundKit.node(parent, "Fence", "tadah_fence", _fence)
	RoundKit.node(parent, "Prize", "tadah_prize", _prize, Vector3(0, 0.55, 2.43), Vector3(-16, 0, -9))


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
		for j: int in BAYS * 3:
			var a := TAU * j / (BAYS * 3)
			var r := cut.x - (cut.z if j % 3 == 1 else 0.0)
			row.append(Vector3(r * cos(a), cut.y, r * sin(a)))
		rows.append(row)
	k.skin(rows, [BARK, CHESTNUT, CLAY, CREAM, BISCUIT, Color("#f8cf94")])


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
	var dye := PLUM if gate else (CLAY if i % 2 else MOSS)
	var cap := ROSE if gate else (BISCUIT if i % 2 else SAGE)
	# Radius, height and outward kick.
	var cuts: Array[Vector3] = [
		Vector3(0, -0.011, 0), Vector3(0.196, -0.011, 0), Vector3(0.18, 0.14, 0),
		Vector3(0.12, 0.23, -0.02), Vector3(0.131, lift - 0.185, -0.02),
		Vector3(0.203, lift - 0.122, 0.01), Vector3(0.169, lift - 0.043, 0.014),
		Vector3(0, lift, 0.014)]
	var rows: Array[PackedVector3Array] = []
	for cut: Vector3 in cuts:
		var row := PackedVector3Array()
		for j: int in 6:
			var a := TAU * j / 6
			var x := cut.x * cos(a) + lean * cut.y
			row.append(Vector3(x, cut.y, cut.z + cut.x * sin(a)))
		rows.append(row)
	k.skin(rows, [BARK, dye, BISCUIT, CREAM, dye, cap, CREAM])
	if gate:
		_horn(k, 1 if i == 2 else -1)


## The stripes turn with the curve, like a pair of little ram horns.
static func _horn(k: RoundKit, side: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var center := Vector3(0.044 * side, 0.744, 0.012)
	for i: int in 8:
		var a := -1.82 + 0.73 * i
		var spoke := Vector3(side * cos(a), sin(a), 0)
		var at := center + spoke * (0.171 - i * 0.014)
		var radius := 0.0 if i == 0 or i == 7 else 0.12 - 0.012 * i
		var row := PackedVector3Array()
		for j: int in 5:
			var turn := j * TAU / 5
			row.append(at + radius * (spoke * cos(turn) + Vector3.BACK * sin(turn)))
		rows.append(row)
	k.skin(rows, [CHESTNUT, BISCUIT, CREAM, BISCUIT, CREAM, BISCUIT, CREAM])


## Each rail runs right through the posts. Join the last section back to the first.
static func _rail(k: RoundKit, high: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	for j: int in BAYS * 3:
		var a := TAU * j / (BAYS * 3)
		var out := Vector3(cos(a), 0, sin(a))
		var dip := 0.0 if j % 3 == 0 else 1.0
		var front := j >= 6 and j <= 9
		var y := 0.68 - dip * 0.15 if high else 0.315 - dip * 0.057
		if front and high:
			y = 0.56 + dip * 0.046
		var radius := RAIL_M - dip * (0.068 if front else 0.019)
		var row := PackedVector3Array()
		for n: int in 5:
			var angle := n * TAU / 5
			var height := (0.112 if high else 0.075) * sin(angle)
			row.append(out * (radius + 0.074 * cos(angle)) + Vector3.UP * (y + height))
		rows.append(row)
	rows.append(rows[0])
	var tints: Array[Color] = [CLAY, BISCUIT, CHESTNUT, BARK, CHESTNUT]
	if high:
		tints = [ROSE, CREAM, PLUM, BARK, PLUM]
	k.skin(rows, tints, true, RoundKit.MATTE, false, false, true)


## A prize as big as the gate. Pin both tails behind the pleats.
static func _prize(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var tail: Array[PackedVector3Array] = []
		for cut: Vector3 in [Vector3(0, 0, 0), Vector3(0.09, -0.07, 0.04),
				Vector3(0.13, -0.28, 0.043), Vector3(0.135, -0.395, 0.032), Vector3(0, -0.44, 0)]:
			var row := PackedVector3Array()
			for i: int in 5:
				var a := TAU * i / 5
				var x := side * (0.055 - cut.y * 0.72) + cut.x * cos(a)
				row.append(Vector3(x, cut.y, cut.z * sin(a) - 0.055))
			tail.append(row)
		k.skin(tail, [BARK, PLUM, ROSE, CREAM])
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, -0.11), Vector2(0.295, -0.079), Vector2(0.357, -0.012),
			Vector2(0.31, 0.058), Vector2(0, 0.087)]:
		var row := PackedVector3Array()
		for i: int in 16:
			var a := TAU * i / 16
			var r := cut.x * (0.73 if i % 2 else 1.0)
			row.append(Vector3(r * cos(a), r * sin(a), cut.y))
		rows.append(row)
	k.skin(rows, [BARK, PLUM, ROSE, CLAY])
	k.lathe([Vector2(0, 0), Vector2(0.179, 0.03), Vector2(0.205, 0.089),
		Vector2(0.174, 0.132), Vector2(0.138, 0.123), Vector2(0, 0.159)],
		[CHESTNUT, BISCUIT, CREAM, CHESTNUT, BISCUIT], Vector3.ZERO, Vector3(90, 0, 0), 10)


# --- The yard --------------------------------------------------------------------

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
const FOLDS: Array[Color] = [Color.WHITE, Color.WHITE, Color("#ffe5d8"), Color("#e6b6b9"),
	Color("#ffe5d8"), Color.WHITE, Color("#ffe5d8")]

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
	var inks: Array[Color] = [ROSE, BISCUIT, SAGE, CREAM]
	var batches: Array[MeshInstance3D] = []
	for i: int in inks.size():
		var flags := RoundKit.node(town, "Flags%d" % i, _key(ribs, i, ""), _lines.bind(ribs, i, KITE))
		flags.material_override = _dyed(inks[i])
		town.window.banner(flags, inks[i])
		batches.append(flags)
	RoundKit.node(town, "FlagCords", _key(ribs, -1, ""), _lines.bind(ribs, -1, KITE))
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
		k.tube(knots, 0.028, BARK, 3)


## A padded fold with a ridge on each side. Kick the loose end out in the breeze.
static func _pennant(k: RoundKit, hook: Vector3, width: float, seam: float, drop: float,
		wind: float, cut: Array[Vector2]) -> void:
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	var edge := PackedVector3Array()
	var depth := 0.017 if drop >= 0.4 else 0.0
	var middle := hook + Vector3(wind * width * 0.07, seam - (seam + drop) * 0.32, depth)
	for p: Vector2 in cut:
		var x := p.x + 0.22 * wind * p.y * (1 - absf(p.x))
		var y := lerpf(seam, -drop, p.y) + wind * p.x * 0.017
		var z := depth - 0.008 + p.y * (0.012 + wind * 0.008)
		edge.append(hook + Vector3(x * width, y, z))
		back.append(middle + Vector3.FORWARD * 0.0145)
		front.append(middle + Vector3.BACK * 0.0145)
	k.skin([back, edge, front], FOLDS, true, RoundKit.MATTE, false, false, true, true)
