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
	RoundKit.node(parent, "Prize", "tadah_prize", _prize, Vector3(0, 0.55, 2.45), Vector3(-16, 0, -9))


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
