class_name HouseRoomArt
extends RefCounted
## Back left is the origin. The floor wears down from Y = 0 and the plaster
## swells back from Z = 0, leaving the furniture its whole footprint.

const BARK := Color("#593b36")
const OAK := Color("#966047")
const CUT := Color("#bc865d")
const HONEY := Color("#dbad79")
const MILK := Color("#f3dfbd")
const PLUM := Color("#776579")
const IRON := Color("#544451")
const FACE := Vector3(90, 0, 0)
const TILES: Dictionary = {
	"ground": [Color("#ac7953"), Color("#946345")],
	"loft": [Color("#bf966c"), Color("#a47c55")],
	"storey": [Color("#8c7376"), Color("#776069")],
}


static func draw(root: Node3D, close: Node3D, id: String, cells: Vector2i, unit: float, tall: float) -> void:
	var key := "house_%s_%s_%s_%s" % [id, cells, unit, tall]
	var w := cells.x * unit
	var d := cells.y * unit
	RoundKit.node(root, "Shell", key, _shell.bind(id, cells, unit, w, d, tall))
	RoundKit.node(close, "Sides", key + "_sides", _sides.bind(id, w, d, tall))


static func _shell(k: RoundKit, id: String, cells: Vector2i, unit: float, w: float, d: float, tall: float) -> void:
	k.box(Vector3(w + 0.36, 0.12, d + 0.24), BARK, Vector3(w * 0.5, -0.09, d * 0.5 - 0.07), Vector3.ZERO, 0.1, 0.03)
	k.frame = Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO)
	for x: int in cells.x:
		for y: int in cells.y:
			var dye: Color = TILES[id][(x + y) % 2]
			var wear := 0.01 * ((3 * x + 7 * y) % 4)
			var at := Vector3(x + 0.5, -y - 0.5, 0) * unit
			_pad(k, at, Vector2.ONE * (unit - 0.012), 0.034 + wear * 0.3, dye.lightened(wear))
	k.frame = Transform3D.IDENTITY
	_plaster(k, w, tall, _lime(id), 0.116)
	_trim(k, w, tall)
	match id:
		"ground":
			_window(k, Vector3(w * 0.32, 1.55, 0))
		"loft":
			for side: int in [-1, 1]:
				var peak := Vector2(w * 0.5, tall - 0.22)
				var end := Vector2(0.1 if side < 0 else w - 0.1, tall - 0.99)
				_beam(k, end, peak, 0.104, OAK)
				_peg(k, end.lerp(peak, 0.05))
			_beam(k, Vector2(w * 0.5, tall - 0.46), Vector2(w * 0.5, tall - 0.21), 0.11, OAK, 0.0)
			_peg(k, Vector2(w * 0.5, tall - 0.38))
		"storey":
			_panels(k, w, cells.x * 2, PLUM, MILK)


## Eight shoulders, a bevel and a flat face. Move the upper corners together
## where two stones share a sloping joint. The open back sinks into its bed.
static func _pad(k: RoundKit, at: Vector3, size: Vector2, corner: float, tint: Color, shear: Vector2 = Vector2.ZERO) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, -0.045), Vector2(0, -0.014), Vector2(0.006, -0.004), Vector2(0.022, 0)]:
		var half := size * 0.5 - Vector2.ONE * cut.x
		var row := PackedVector3Array()
		for i: int in 4:
			var sx := 1.0 if i == 0 or i == 3 else -1.0
			var sy := 1.0 if i < 2 else -1.0
			var shift := (shear.x if sx < 0 else shear.y) if sy > 0 else 0.0
			var tip := at + Vector3(half.x * sx + shift, half.y * sy, cut.y)
			var across := Vector3.RIGHT * sx * corner
			var down := Vector3.UP * sy * corner
			row.append(tip - (down if i % 2 == 0 else across))
			row.append(tip - (across if i % 2 == 0 else down))
		rows.append(row)
	rows.append(_cap(at, 8))
	k.skin(rows, [tint.darkened(0.25), tint.darkened(0.1), tint, tint])


static func _cap(at: Vector3, count: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	row.resize(count)
	row.fill(at)
	return row


static func _lime(id: String) -> Color:
	return { "ground": Color("#e6cfac"), "loft": Color("#d5b089"), "storey": Color("#c8b6be") }[id]


## Sections through a hand plastered wall. The lip folds right over the top.
static func _plaster(k: RoundKit, length: float, tall: float, tint: Color, extra: float = 0.0) -> void:
	var rows: Array[PackedVector3Array] = [_cap(Vector3(-extra, tall * 0.5, -0.11), 12)]
	for i: int in 13:
		var x := lerpf(-extra, length + extra, i / 12.0)
		var swell := 0.003 * sin(i * 1.6)
		var h := tall - 0.019 * (1.0 - cos(i * 1.3))
		rows.append(PackedVector3Array([
			Vector3(x, -0.042, -0.19), Vector3(x, -0.042, -0.017), Vector3(x, 0.15, -0.015),
			Vector3(x, h * 0.47, -0.015 + swell), Vector3(x, h - 0.32, -0.015 - swell),
			Vector3(x, h - 0.2, -0.016), Vector3(x, h - 0.105, 0.009),
			Vector3(x, h - 0.04, -0.019), Vector3(x, h, -0.105), Vector3(x, h - 0.022, -0.197),
			Vector3(x, h - 0.09, -0.244), Vector3(x, h - 0.21, -0.21)]))
	rows.append(_cap(Vector3(length + extra, tall * 0.5, -0.11), 12))
	var pale := tint.lightened(0.12)
	k.skin(rows, [BARK, tint.darkened(0.14), tint.darkened(0.05), tint, tint, tint, pale, pale,
		pale, tint, tint, tint.darkened(0.18)], true, RoundKit.MATTE, false, false, true)


## A broad timber let into the wall, with only its rounded cheek showing.
static func _beam(k: RoundKit, a: Vector2, b: Vector2, radius: float, color: Color, face: float = -0.004) -> void:
	var side := (b - a).normalized().orthogonal()
	var rows: Array[PackedVector3Array] = [_cap(Vector3(a.x, a.y, face - 0.034), 10)]
	for t: float in [0.0, 0.045, 0.58, 0.96, 1.0]:
		var row := PackedVector3Array()
		var width := radius * (0.94 if t == 0.58 else 1.0)
		for i: int in 10:
			var angle := TAU * i / 10.0
			var xy := a.lerp(b, t) + side * width * sin(angle)
			row.append(Vector3(xy.x, xy.y, face - 0.034 * (1.0 - cos(angle))))
		rows.append(row)
	rows.append(_cap(Vector3(b.x, b.y, face - 0.034), 10))
	k.skin(rows, [BARK, color.darkened(0.16), color, color, color.lightened(0.09), CUT])


static func _peg(k: RoundKit, p: Vector2) -> void:
	k.can(0.042, 0.033, 0.019, HONEY, Vector3(p.x, p.y, -0.012), FACE, 8, 0.004)


static func _trim(k: RoundKit, w: float, tall: float) -> void:
	for side: int in [-1, 1]:
		var x := 0.064 if side < 0 else w - 0.064
		var head := Vector2(x - side * 0.067, tall - 0.17)
		_beam(k, Vector2(x, -0.026), head, 0.153, OAK, 0.0)
		_peg(k, head - Vector2(0, 0.125))
		_peg(k, Vector2(x, 0.23))
	_rail(k, w, tall - 0.227, CUT)
	_rail(k, w, 0.078, BARK)


static func _rail(k: RoundKit, w: float, y: float, tint: Color) -> void:
	k.box(Vector3(w + 0.087, 0.131, 0.142), tint, Vector3(w * 0.5, y, -0.047), Vector3.ZERO, 0.05, 0.047)


static func _panels(k: RoundKit, w: float, count: int, tint: Color, rail: Color) -> void:
	for i: int in count:
		var at := Vector3((i + 0.5) * w / count, 0.45, -0.003)
		_pad(k, at, Vector2(w / count - 0.009, 0.761), 0.045, tint.lightened(0.025 * (i % 3)))
	_rail(k, w, 0.84, rail)


static func _sides(k: RoundKit, id: String, w: float, d: float, tall: float) -> void:
	for side: int in [-1, 1]:
		var edge := Vector3(-0.06 if side < 0 else w + 0.06, 0, d if side < 0 else 0)
		k.frame = RoundKit.pose(edge, Vector3(0, -side * 90, 0))
		_plaster(k, d, tall, _lime(id).darkened(0.09))
		_rail(k, d, 0.077, BARK)
		var x := 0.0 if side < 0 else d
		var base := Vector3(x, -0.037, -0.089)
		var tip := Vector3(x - side * 0.073, tall - 0.125, -0.096)
		k.tube([base, base.lerp(tip, 0.15), tip], 0.147, OAK, 9, 0.87)
		k.can(0.143, 0.153, 0.133, CUT, tip - Vector3.UP * 0.11, Vector3.ZERO, 9)
	k.frame = Transform3D.IDENTITY


static func _window(k: RoundKit, at: Vector3) -> void:
	# An inset sky, a dark reveal and a thick turned rim.
	k.lathe([Vector2(0, -0.033), Vector2(0.59, -0.031), Vector2(0.573, -0.006),
		Vector2(0.538, 0.003), Vector2(0.465, 0.006), Vector2(0.435, -0.007),
		Vector2(0, -0.007)], [BARK, OAK, CUT, HONEY, BARK, Color("#eba981")], at, FACE, 28)
	k.can(0.107, 0.104, 0.011, MILK, at + Vector3(0.154, 0.165, -0.012), FACE, 16, 0)
	for i: int in 6:
		var a := TAU * i / 6.0
		k.can(0.024, 0.021, 0.012, OAK, at + Vector3(0.5 * cos(a), 0.5 * sin(a), -0.001), FACE, 6, 0)
	k.box(Vector3(1.34, 0.14, 0.28), CUT, at + Vector3(0, -0.582, -0.109), Vector3.ZERO, 0.107, 0.055)
	_beam(k, Vector2(at.x - 0.48, at.y - 0.689), Vector2(at.x + 0.48, at.y - 0.689), 0.059, OAK)
