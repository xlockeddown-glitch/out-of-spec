class_name HouseRoomArt
extends RefCounted
## Back left is the origin. The floor wears down from Y = 0 and the plaster
## swells back from Z = 0, leaving the furniture its whole footprint.

const BARK := Color("#593b36")
const OAK := Color("#966047")
const CUT := Color("#BC865D")
const HONEY := Color("#dbad79")
const MILK := Color("#f3dfbd")
const PLUM := Color("#776579")
const IRON := Color("#544451")
const STONE := Color("#97847a")
const SAGE := Color("#899377")
const LAMP := Color("#ffe2ad")
const FACE := Vector3(90, 0, 0)
const TILES: Dictionary = {
	"ground": [Color("#ac7953"), Color("#946345")],
	"loft": [Color("#bf966c"), Color("#a47c55")],
	"storey": [Color("#8c7376"), Color("#776069")],
	"sun_room": [Color("#dec8a6"), Color("#c7aa87")],
	"cellar": [Color("#817472"), Color("#6c6062")],
	"long_room": [Color("#98664c"), Color("#83543f")],
}
static var _glass: StandardMaterial3D


static func draw(root: Node3D, front: Node3D, id: String, cells: Vector2i, unit: float, tall: float, lamps: Array[Vector3]) -> void:
	var key := "house_%s_%s_%s_%s" % [id, cells, unit, tall]
	var w := cells.x * unit
	var d := cells.y * unit
	var shell := RoundKit.node(root, "Shell", key, _shell.bind(id, cells, unit, w, d, tall, lamps))
	if front != root:
		RoundKit.node(front, "Sides", key + "_sides", _sides.bind(id, w, d, tall))
	if id == "sun_room":
		# The kit's usual glossy surface is opaque. Only these panes transmit light.
		if _glass == null:
			_glass = StandardMaterial3D.new()
			_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_glass.albedo_color = Color(1.0, 0.94, 0.84, 0.1)
			_glass.roughness = 0.23
		for i: int in shell.mesh.get_surface_count():
			if shell.mesh.surface_get_material(i) == RoundKit._material(RoundKit.GLASS):
				shell.set_surface_override_material(i, _glass)


static func _shell(k: RoundKit, id: String, cells: Vector2i, unit: float, w: float, d: float, tall: float, lamps: Array[Vector3]) -> void:
	k.box(Vector3(w + 0.36, 0.12, d + 0.24), BARK, Vector3(w * 0.5, -0.09, d * 0.5 - 0.07), Vector3.ZERO, 0.1, 0.03)
	k.frame = Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO)
	for x: int in cells.x:
		for y: int in cells.y:
			var dye: Color = TILES[id][(x + y) % 2]
			var wear := 0.01 * ((3 * x + 7 * y) % 4)
			var at := Vector3(x + 0.5, -y - 0.5, 0) * unit
			_pad(k, at, Vector2.ONE * (unit - 0.012), 0.034 + wear * 0.3, dye.lightened(wear))
	k.frame = Transform3D.IDENTITY
	match id:
		"sun_room":
			_sun_room(k, w, d, tall)
			return
		"cellar":
			_cellar(k, w, d, tall, lamps)
			return
	_plaster(k, w, tall, _lime(id), 0.116)
	_trim(k, w, tall)
	match id:
		"ground":
			_window(k, Vector3(w * 0.32, 1.55, -0.006))
		"loft":
			for side: int in [-1, 1]:
				var peak := Vector2(w * 0.5, tall - 0.22)
				var end := Vector2(0.1 if side < 0 else w - 0.1, tall - 0.99)
				_beam(k, end, peak, 0.104, OAK)
				_peg(k, end.lerp(peak, 0.05))
			_beam(k, Vector2(w * 0.5, tall - 0.46), Vector2(w * 0.5, tall - 0.21), 0.11, OAK)
			_peg(k, Vector2(w * 0.5, tall - 0.38))
		"storey":
			_panels(k, w, cells.x * 2, PLUM, MILK)
		"long_room":
			_sides(k, id, w, d, tall)
			_panels(k, w, cells.x, OAK, CUT)
			for at: Vector3 in lamps:
				_picture_light(k, at, tall)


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
	return { "ground": Color("#e6cfac"), "loft": Color("#d5b089"), "storey": Color("#c8b6be"),
		"long_room": Color("#e4cead"), "cellar": STONE }[id]


## Sections through a hand plastered wall. The lip folds right over the top.
static func _plaster(k: RoundKit, length: float, tall: float, tint: Color, extra: float = 0.0) -> void:
	var rows: Array[PackedVector3Array] = [_cap(Vector3(-extra, tall * 0.5, -0.11), 12)]
	for i: int in 13:
		var x := lerpf(-extra, length + extra, i / 12.0)
		var swell := 0.0019 * sin(i * 1.6)
		var h := tall - 0.019 * (1.0 - cos(i * 1.3))
		rows.append(PackedVector3Array([
			Vector3(x, -0.042, -0.19), Vector3(x, -0.042, -0.017), Vector3(x, 0.15, -0.015),
			Vector3(x, h * 0.47, -0.018 + swell), Vector3(x, h - 0.32, -0.018 - swell),
			Vector3(x, h - 0.2, -0.016), Vector3(x, h - 0.105, 0.009),
			Vector3(x, h - 0.04, -0.019), Vector3(x, h, -0.105), Vector3(x, h - 0.022, -0.197),
			Vector3(x, h - 0.09, -0.244), Vector3(x, h - 0.21, -0.21)]))
	rows.append(_cap(Vector3(length + extra, tall * 0.5, -0.11), 12))
	var pale := tint.lightened(0.12)
	k.skin(rows, [BARK, tint.darkened(0.14), tint.darkened(0.05), tint, tint, tint, pale, pale,
		pale, tint, tint, tint.darkened(0.18)], true, RoundKit.MATTE, false, false, true)


## A broad timber let into the wall, with only its rounded cheek showing.
static func _beam(k: RoundKit, a: Vector2, b: Vector2, radius: float, color: Color) -> void:
	var side := (b - a).normalized().orthogonal()
	var rows: Array[PackedVector3Array] = [_cap(Vector3(a.x, a.y, -0.038), 10)]
	for t: float in [0.0, 0.045, 0.58, 0.96, 1.0]:
		var row := PackedVector3Array()
		var width := radius * (0.94 if t == 0.58 else 1.0)
		for i: int in 10:
			var angle := TAU * i / 10.0
			var xy := a.lerp(b, t) + side * width * sin(angle)
			row.append(Vector3(xy.x, xy.y, -0.038 + 0.034 * cos(angle)))
		rows.append(row)
	rows.append(_cap(Vector3(b.x, b.y, -0.038), 10))
	k.skin(rows, [BARK, color.darkened(0.16), color, color, color.lightened(0.09), CUT])


static func _peg(k: RoundKit, p: Vector2) -> void:
	k.can(0.042, 0.033, 0.019, HONEY, Vector3(p.x, p.y, -0.019), FACE, 8, 0.004)


static func _trim(k: RoundKit, w: float, tall: float) -> void:
	for side: int in [-1, 1]:
		var x := 0.064 if side < 0 else w - 0.064
		var head := Vector2(x - side * 0.067, tall - 0.17)
		_beam(k, Vector2(x, -0.026), head, 0.153, OAK)
		_peg(k, head - Vector2(0, 0.186))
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
		Vector2(0.538, 0), Vector2(0.465, 0.003), Vector2(0.435, -0.007),
		Vector2(0, -0.007)], [BARK, OAK, CUT, HONEY, BARK, Color("#eba981")], at, FACE, 28)
	var low := PackedVector3Array()
	var ridge := PackedVector3Array()
	for i: int in 17:
		var x := 0.426 * (i / 8.0 - 1.0)
		low.append(at + Vector3(x, -sqrt(0.45 * 0.45 - x * x), -0.003))
		ridge.append(at + Vector3(x, -0.07 + 0.064 * cos(x * 7.0 + 1.3), -0.001))
	k.skin_from([low, ridge], [Color("#c47552")], at - Vector3.BACK)
	k.can(0.107, 0.104, 0.011, MILK, at + Vector3(0.154, 0.165, -0.012), FACE, 16, 0)
	for i: int in 6:
		var a := TAU * i / 6.0
		k.can(0.024, 0.021, 0.012, OAK, at + Vector3(0.5 * cos(a), 0.5 * sin(a), -0.006), FACE, 6, 0)
	k.box(Vector3(1.34, 0.14, 0.28), CUT, at + Vector3(0, -0.582, -0.134), Vector3.ZERO, 0.107, 0.055)
	_beam(k, Vector2(at.x - 0.48, at.y - 0.689), Vector2(at.x + 0.48, at.y - 0.689), 0.059, OAK)


# --- The rooms off the house --------------------------------------------------

static func _sun_room(k: RoundKit, w: float, d: float, tall: float) -> void:
	var mid := w * 0.5
	k.box(Vector3(w, tall - 0.48, 0.07), Color("#ffdcb4"), Vector3(mid, tall * 0.5 - 0.11, -0.365))
	k.can(0.169, 0.17, 0.034, Color("#fffaf0"), Vector3(w * 0.67, 1.83, -0.344), FACE, 20)
	# Distant ridge, then the slip face of a nearer dune.
	for layer: int in 2:
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(0, 0.31), Vector2(0.21, 0.88), Vector2(0.36, 1),
				Vector2(0.54, 0.94), Vector2(0.84, 0.54), Vector2(1, 0)]:
			var row := PackedVector3Array()
			for i: int in 31:
				var u := i / 30.0
				var crest := 0.81 + 0.31 * sin(u * 7.0) + 0.105 * sin(u * 14.0 + 1.3)
				if layer == 1:
					crest = 0.6 - 0.21 * sin(u * 6.1 + 0.27)
				var z := -0.34 + layer * 0.162 + step.x * 0.145
				row.append(Vector3(w * u, 0.246 + step.y * crest, z))
			rows.append(row)
		var sand := Color("#cb815b") if layer == 0 else Color("#ac6242")
		k.skin(rows, [sand, sand.lightened(0.08), sand.lightened(0.18), sand, sand.darkened(0.11)], false)
	k.box(Vector3(w + 0.21, 0.474, 0.36), MILK, Vector3(mid, 0.2, -0.17), Vector3.ZERO, 0.08, 0.061)
	_rail(k, w, 0.442, SAGE)
	_rail(k, w, tall - 0.066, MILK)
	for i: int in 5:
		_pane(k, w * (i + 0.5) / 5.0, w / 5.0, tall)
	for i: int in 6:
		var x := w * i / 5.0
		k.tube([Vector3(x, 0.412, -0.091), Vector3(x, 1.38, -0.065),
			Vector3(x, tall - 0.29, -0.143), Vector3(x, tall - 0.064, -0.083)], 0.053, SAGE, 8)
	for side: int in [-1, 1]:
		var x := -0.119 if side < 0 else w + 0.119
		k.box(Vector3(0.215, 0.454, d + 0.08), MILK, Vector3(x, 0.194, d * 0.5 - 0.04))
		k.rod(Vector3(x, tall - 0.078, -0.11), Vector3(x, tall - 0.078, d), 0.074, SAGE)
		for i: int in 4:
			var z := lerpf(-0.06, d - 0.04, i / 3.0)
			k.tube([Vector3(x, 0.4, z), Vector3(x + side * 0.095, 1.5, z),
				Vector3(x + side * 0.078, tall - 0.39, z), Vector3(x, tall - 0.08, z)], 0.062, MILK, 8)


## One inflated seal around a pane. Bow the uprights and turn the four corners.
static func _pane(k: RoundKit, x: float, width: float, tall: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0.017, -0.21), Vector2(0, -0.086), Vector2(0.012, -0.019),
			Vector2(0.042, 0.002), Vector2(0.074, -0.006), Vector2(0.093, -0.044), Vector2(0.083, -0.21)]:
		var row := PackedVector3Array()
		for q: int in 4:
			var sx := 1.0 if q == 0 or q == 3 else -1.0
			var r := 0.312 if q < 2 else 0.172
			var hub := Vector3(x + sx * (width * 0.5 - r), tall - 0.064 - r if q < 2 else 0.424 + r, cut.y)
			for j: int in 5:
				var angle := PI * 0.5 * (q + j / 4.0)
				row.append(hub + Vector3(cos(angle), sin(angle), 0) * (r - cut.x))
			if q % 2 == 1:
				row.append(Vector3(x + sx * (width * 0.5 - cut.x - 0.018), 1.38, cut.y))
		rows.append(row)
	k.skin(rows, [SAGE, MILK, MILK.lightened(0.14), MILK, HONEY, SAGE])
	var half := width * 0.5
	k.skin_from([PackedVector3Array([Vector3(x - half, 0.42, -0.014), Vector3(x + half, 0.42, -0.014)]),
		PackedVector3Array([Vector3(x - half, tall - 0.07, -0.014), Vector3(x + half, tall - 0.07, -0.014)])],
		[MILK], Vector3(0, 0, -1), RoundKit.GLASS)


static func _cellar(k: RoundKit, w: float, d: float, tall: float, lamps: Array[Vector3]) -> void:
	_sides(k, "cellar", w, d, tall)
	k.box(Vector3(w + 0.26, tall, 0.2), IRON, Vector3(w * 0.5, tall * 0.5, -0.118))
	var levels: Array[float] = [-0.031, 0.394, 0.825, 1.205, 1.7, 2.097, tall - 0.082]
	for course: int in levels.size() - 1:
		var h := levels[course + 1] - levels[course]
		var left := -0.101
		var joint := 0.0
		var count := 6 + course % 2
		for i: int in count:
			var n := course * 17 + i * 5
			var right := w + 0.101 if i == count - 1 else (i + 1.0) * w / count + 0.118 * sin(n)
			var next := 0.0 if i == count - 1 else 0.084 * cos(n)
			var at := Vector3((left + right) * 0.5, levels[course] + h * 0.5, -0.005)
			_pad(k, at, Vector2(right - left - 0.012, h - 0.009), 0.073 + 0.019 * sin(n),
				STONE.darkened(0.042 * (n % 4)), Vector2(joint, next))
			left = right
			joint = next
	# Taper the arch stones to meet on radial lines. Sink the key a little lower.
	var center := Vector3(w * 0.5, 1.024, 0.004)
	for side: int in [-1, 1]:
		for i: int in 3:
			_pad(k, Vector3(center.x + side * 1.21, 0.166 + i * 0.342, 0.004),
				Vector2(0.329, 0.334), 0.054, STONE.lightened(0.13))
	for i: int in 11:
		var angle := (i + 0.5) * PI / 11.0
		var at := center + Vector3(cos(angle), sin(angle), 0) * 1.21
		k.frame = RoundKit.pose(at, Vector3(0, 0, rad_to_deg(angle) - 90.0))
		_pad(k, Vector3.ZERO, Vector2(0.286, 0.412 if i == 5 else 0.323), 0.038,
			STONE.lightened(0.24 if i == 5 else 0.12), Vector2(-0.044, 0.044))
	k.frame = Transform3D.IDENTITY
	k.box(Vector3(w + 0.23, 0.195, 0.221), BARK, Vector3(w * 0.5, tall - 0.1, -0.093))
	for at: Vector3 in lamps:
		var bell := at + Vector3(0, 0.118, 0.1)
		_arm(k, bell, tall)
		k.lathe([Vector2(0, -0.072), Vector2(0.061, -0.06), Vector2(0.083, -0.017),
			Vector2(0.075, 0.039), Vector2(0.054, 0.065), Vector2(0, 0.065)], [LAMP], bell, Vector3.ZERO, 10, RoundKit.GLOW)
		k.lathe([Vector2(0, 0.041), Vector2(0.105, 0.045), Vector2(0.103, 0.066), Vector2(0.065, 0.095),
			Vector2(0.044, 0.123), Vector2(0, 0.123)], [OAK, HONEY, IRON, IRON, CUT], bell, Vector3.ZERO, 10)


## Run above even the chandelier's ceiling plate, then turn down beside it.
static func _arm(k: RoundKit, at: Vector3, tall: float) -> void:
	var top := Vector3(at.x, tall - 0.022, at.z)
	# The room is seen from above: the arm crosses the pictures, so it is thin and pale.
	k.can(0.048, 0.032, 0.081, CUT, Vector3(at.x, tall - 0.091, -0.09), Vector3.ZERO, 8, 0)
	k.tube([Vector3(at.x, top.y, -0.09), top - Vector3.BACK * 0.083, top - Vector3(0, 0.022, 0.022),
		top - Vector3.UP * 0.081, at + Vector3.UP * 0.106], 0.012, HONEY, 7)


static func _picture_light(k: RoundKit, at: Vector3, tall: float) -> void:
	_arm(k, at, tall)
	# Lift the near lip so a sliver of the bulb shows from above.
	k.lathe([Vector2(0, -0.142), Vector2(0.039, -0.124), Vector2(0.044, 0.124), Vector2(0, 0.142)],
		[LAMP], at + Vector3.BACK * 0.023, Vector3(0, 0, 90), 8, RoundKit.GLOW)
	var rows: Array[PackedVector3Array] = [_cap(at + Vector3.UP * 0.024, 14)]
	for step: Vector3 in [Vector3(0.171, 0.019, 0.107), Vector3(0.178, 0.038, 0.116),
			Vector3(0.166, 0.06, 0.105), Vector3(0.127, 0.118, 0.061), Vector3(0.057, 0.144, 0.042)]:
		var row := PackedVector3Array()
		for i: int in 14:
			var angle := TAU * i / 14.0
			var z := sin(angle) * step.z
			row.append(at + Vector3(cos(angle) * step.x, step.y + z * 0.55, z))
		rows.append(row)
	rows.append(_cap(at + Vector3.UP * 0.145, 14))
	k.skin(rows, [MILK, HONEY, CUT, SAGE, SAGE.lightened(0.14), IRON])


# --- Seen from the dome -------------------------------------------------------

## One outline for DomeWalk. Local +Z looks into the dome after the turn.
static func door(k: RoundKit) -> void:
	k.frame = RoundKit.pose(Vector3.ZERO, Vector3(0, -90, 0))
	var rows: Array[PackedVector3Array] = [_cap(Vector3(0, 1, -0.119), 23)]
	# Radius, foot and depth of each arch, from the back to the inset leaf.
	for cut: Vector3 in [Vector3(0.617, 0.054, -0.119), Vector3(0.65, 0.021, -0.085),
			Vector3(0.649, 0.024, 0.044), Vector3(0.632, 0.05, 0.082), Vector3(0.571, 0.07, 0.1),
			Vector3(0.525, 0.086, 0.084), Vector3(0.502, 0.093, 0.002), Vector3(0.477, 0.108, -0.019),
			Vector3(0.454, 0.119, 0.002), Vector3(0.43, 0.132, 0.012)]:
		var row := PackedVector3Array([Vector3(cut.x, cut.y, cut.z)])
		for i: int in 21:
			var a := i * PI / 20.0
			row.append(Vector3(cut.x * cos(a), 1.75 + cut.x * sin(a), cut.z))
		row.append(Vector3(-cut.x, cut.y, cut.z))
		rows.append(row)
	rows.append(_cap(Vector3(0, 1, 0.012), 23))
	k.skin(rows, [BARK, OAK, CUT, HONEY, MILK, HONEY, OAK, BARK, IRON, SAGE.darkened(0.25), SAGE])
	k.box(Vector3(1.29, 0.118, 0.25), OAK, Vector3(0, 0.059, 0), Vector3.ZERO, 0.08, 0.034)
	for x: float in [-0.286, -0.094, 0.094, 0.286]:
		k.rod(Vector3(x, 0.12, 0.009), Vector3(x, 1.75 + sqrt(0.19 - x * x), 0.009), 0.009, SAGE.darkened(0.31), 6)
	# A bull's-eye, two strap hinges and a mushroom handle.
	k.lathe([Vector2(0, 0), Vector2(0.254, 0), Vector2(0.25, 0.038), Vector2(0.218, 0.063),
		Vector2(0.185, 0.055), Vector2(0.163, 0.028), Vector2(0, 0.033)],
		[BARK, BARK, CUT, HONEY, IRON, MILK], Vector3(0, 1.676, 0), FACE, 20)
	for y: float in [0.485, 1.36]:
		k.box(Vector3(0.31, 0.078, 0.038), IRON, Vector3(-0.371, y, 0.027))
		k.can(0.039, 0.045, 0.19, IRON, Vector3(-0.504, y - 0.095, 0.07), Vector3.ZERO, 8)
		k.can(0.021, 0.021, 0.03, HONEY, Vector3(-0.264, y, 0.039), FACE, 7)
	k.lathe([Vector2(0, 0), Vector2(0.092, 0.007), Vector2(0.082, 0.031), Vector2(0.03, 0.04),
		Vector2(0.035, 0.073), Vector2(0.069, 0.08), Vector2(0.064, 0.107), Vector2(0, 0.123)],
		[BARK, IRON, IRON, CUT, OAK, HONEY, CUT], Vector3(0.31, 0.973, 0), FACE, 12)


## Section through the worn nose, with the end grain turning under at both ends.
static func tread(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = [_cap(Vector3(0, 0, -0.398), 10)]
	for z: float in [-0.393, -0.36, -0.27, 0.036, 0.27, 0.36, 0.393]:
		var row := PackedVector3Array()
		for p: Vector2 in [Vector2(-0.234, 0.012), Vector2(-0.217, 0.055), Vector2(-0.167, 0.081),
				Vector2(0.145, 0.081), Vector2(0.2, 0.064), Vector2(0.219, 0.022), Vector2(0.204, -0.042),
				Vector2(0.157, -0.075), Vector2(-0.161, -0.075), Vector2(-0.21, -0.054)]:
			var scale := 0.81 if absf(z) > 0.38 else 1.0
			var dip := 0.012 if z == 0.036 and p.y > 0 else 0.0
			row.append(Vector3(p.x * scale, p.y * scale - dip, z))
		rows.append(row)
	rows.append(_cap(Vector3(0, 0, 0.398), 10))
	k.skin(rows, [CUT, HONEY, CUT, CUT, OAK, OAK, BARK, BARK, OAK, CUT], true, RoundKit.MATTE, false, false, true)
	for z: float in [-0.282, 0.282]:
		k.can(0.025, 0.021, 0.031, OAK, Vector3(0.104, 0.055, z), Vector3.ZERO, 7, 0)


## Two stringers meet the landing. Its back edge meets either depth of loft.
static func stringers(k: RoundKit, tall: float, gap: float) -> void:
	k.box(Vector3(0.81, 0.154, 0.81), OAK, Vector3(0.09, 0.014, 0), Vector3.ZERO, 0.11)
	for z: float in [-0.282, 0.282]:
		k.rod(Vector3(0.08, 0.05, z), Vector3(2.34, tall - 0.093, z), 0.079, BARK, 10)
	k.box(Vector3(0.71, 0.044, gap + 0.4), CUT, Vector3(2.538, tall - 0.022, (0.4 - gap) * 0.5))
	k.box(Vector3(0.71, 0.145, 0.81), BARK, Vector3(2.538, tall - 0.109, 0))


static func ladder(k: RoundKit, tall: float) -> void:
	for side: int in [-1, 1]:
		var x := side * 0.232
		k.box(Vector3(0.17, 0.108, 0.29), OAK, Vector3(x, -0.082, 0.159))
		k.tube([Vector3(x, -0.056, 0.231), Vector3(x, tall - 0.068, 0.205),
			Vector3(x, tall + 0.016, 0.205), Vector3(x, tall + 0.069, 0.183),
			Vector3(x, tall + 0.091, 0.13), Vector3(x, tall + 0.069, 0.077),
			Vector3(x, tall + 0.016, 0.055), Vector3(x, tall - 0.076, 0.055)], 0.046, CUT, 9)
		k.can(0.059, 0.052, 0.126, IRON, Vector3(x, -0.045, 0.231), Vector3.ZERO, 9)
	for i: int in 8:
		var y := (i + 1.0) * tall / 9.0
		var z := lerpf(0.231, 0.205, y / tall)
		k.rod(Vector3(-0.262, y, z), Vector3(0.262, y, z), 0.037, HONEY, 9)
