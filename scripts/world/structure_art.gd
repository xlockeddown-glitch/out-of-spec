class_name StructureArt
extends RefCounted
## Farm buildings face +Z, with the middle of the ground at zero.

const CREAM := Color("#f7e3bf")
const HONEY := Color("#e1ae7c")
const WOOD := Color("#b87852")
const BARK := Color("#794838")
const SOIL := Color("#50343b")
const CLAY := Color("#c46d4e")
const PLUM := Color("#704761")
const IRON := Color("#494153")
const SAGE := Color("#95af72")
const MOSS := Color("#587544")
const STONE := Color("#b49b89")
const SAND := Color("#d49571")
const LIGHT := Vector3(0, 2.15, 0)
const FACE := Vector3(90, 0, 0)


static func add(parent: Node3D, kind: String, rot: int, drop: float, preview: StandardMaterial3D) -> void:
	var at := Vector3.DOWN * Structures.height_of(kind) * 0.5
	var turn := Vector3.UP * (90.0 * rot)
	var shape := RoundKit.node(parent, "Shape", "farm_" + kind, _draw.bind(kind), at, turn)
	var foot := MeshInstance3D.new()
	foot.name = "Foot"
	foot.mesh = footing(kind, drop)
	foot.transform = shape.transform
	parent.add_child(foot)
	if preview != null:
		shape.material_override = preview
		foot.material_override = preview


static func footing(kind: String, drop: float) -> ArrayMesh:
	var half := Vector2(Structures.footprint_size(kind, 0)) * (Terrain.CELL_M * 0.46)
	var sand := Structures.family_of(kind) == "path"
	var steps := ceili(maxf(0, drop) * 4.0)
	var key := "farm_foot_%s_%s_%d" % [half, sand, steps]
	return RoundKit.made(key, func(k: RoundKit) -> void:
		var top := 0.032 if sand else 0.1
		_slab(k, half, -0.025 - steps * 0.25, top, SAND if sand else STONE, 0.18, top * 0.6))


static func _draw(k: RoundKit, kind: String) -> void:
	match kind:
		"fence", "long_fence":
			_fence(k, kind == "long_fence")
		"path", "wide_path":
			_path(k, kind == "wide_path")
		"stone_planter":
			_planter(k)
		"storage_crate":
			_crate(k)
		"water_butt":
			_barrel(k)
		"light_post":
			_lamp(k)


## A clipped outline with a soft shoulder. Also used for the chest's slats.
static func _slab(k: RoundKit, half: Vector2, low: float, high: float, tint: Color, cut: float, bevel: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, low), Vector2(0, high - bevel), Vector2(bevel, high)]:
		var x := half.x - step.x
		var z := half.y - step.x
		var y := step.y
		rows.append(PackedVector3Array([Vector3(x, y, z - cut), Vector3(x - cut, y, z),
			Vector3(-x + cut, y, z), Vector3(-x, y, z - cut), Vector3(-x, y, -z + cut),
			Vector3(-x + cut, y, -z), Vector3(x - cut, y, -z), Vector3(x, y, -z + cut)]))
	var base := PackedVector3Array()
	base.resize(8)
	base.fill(Vector3.UP * low)
	rows.push_front(base)
	var cap := PackedVector3Array()
	cap.resize(8)
	cap.fill(Vector3.UP * high)
	rows.append(cap)
	k.skin(rows, [tint.darkened(0.35), tint.darkened(0.19), tint, tint.lightened(0.08)])


## Broad, worn tops and a crooked edge. The bottom is buried in the bed.
static func _stone(k: RoundKit, at: Vector3, size: Vector3, tint: Color, sides: int = 7) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.91, 0), Vector2(1, 0.45), Vector2(0.8, 0.9), Vector2(0, 1)]:
		var row := PackedVector3Array()
		for i: int in sides:
			var a := TAU * i / sides + 0.32 * at.z
			var r := step.x * (0.48 + 0.02 * sin(3 * a + at.x))
			row.append(at + size * Vector3(cos(a) * r, step.y, sin(a) * r))
		rows.append(row)
	k.skin(rows, [tint.darkened(0.22), tint, tint.lightened(0.11)])


static func _path(k: RoundKit, wide: bool) -> void:
	for side: int in [-1, 1]:
		var x := side * (0.92 if wide else 0.45)
		var tint := CREAM if side < 0 else STONE
		_stone(k, Vector3(x, 0.012, -0.31 * side), Vector3(0.92, 0.084, 1.18), tint, 8)
		_stone(k, Vector3(x, 0.014, 0.58 * side), Vector3(0.78, 0.062, 0.64), HONEY)
		if wide:
			_stone(k, Vector3(side * 1.57, 0.01, side * 0.08), Vector3(0.53, 0.081, 1.29), STONE)
	if wide:
		_stone(k, Vector3(0, 0.017, -0.1), Vector3(0.94, 0.09, 1.55), CREAM, 8)


static func _fence(k: RoundKit, long_run: bool) -> void:
	var width := 2.53 if long_run else 0.68
	var spans := 3 if long_run else 1
	for i: int in spans + 1:
		var x := lerpf(-width, width, float(i) / spans)
		k.lathe([Vector2(0.153, 0.06), Vector2(0.14, 0.69), Vector2(0.182, 0.73),
			Vector2(0.174, 0.83), Vector2(0.117, 0.907), Vector2(0, 0.93)],
			[WOOD, BARK, CLAY, HONEY, CREAM], Vector3(x, 0, 0), Vector3(2, 0, 4 if i % 2 else -3), 8)
		if i == spans:
			break
		var mid := x + width / spans
		for y: float in [0.4, 0.68]:
			k.tube([Vector3(x, y, 0), Vector3(mid, y - 0.065, 0.032), Vector3(2 * mid - x, y, 0)],
				0.075, HONEY if y > 0.5 else WOOD, 6)
	for i: int in spans:
		var x := (2 * i - spans + 1) * 0.89
		for side: int in [-1, 1]:
			_stone(k, Vector3(x - 0.4 * side, 0.06, 0.48 * side), Vector3(0.91, 0.23, 0.79), STONE)
			_stone(k, Vector3(x + 0.31 * side, 0.07, 0.52 * side), Vector3(0.62, 0.16, 0.55), HONEY)
			for j: int in 3:
				k.leaf(0.37, 0.17, MOSS if j == 1 else SAGE, Vector3(x + 0.58 * side, 0.085, 0.32 * side),
					Vector3(0, 75 * side + j * 105, 26 + j * 12))


static func _planter(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.52, 0.065), Vector2(0.76, 0.18), Vector2(0.81, 0.3),
			Vector2(0.89, 0.34), Vector2(0.87, 0.42), Vector2(0.79, 0.46), Vector2(0.68, 0.43), Vector2(0.64, 0.28)]:
		var row := PackedVector3Array()
		for j: int in 16:
			var a := TAU * j / 16.0
			row.append(Vector3(step.x * cos(a), step.y + 0.024 * sin(3 * a), step.x * sin(a) * (0.91 + 0.08 * cos(a))))
		rows.append(row)
	k.skin(rows, [STONE.darkened(0.22), STONE, PLUM, HONEY, CREAM, CREAM, STONE])
	k.ball(Vector3(1.48, 0.167, 1.3), SOIL, Vector3.UP * 0.296, Vector3.ZERO, 12)
	for j: int in 8:
		var root := Vector3(0.12, 0.367, 0.045) if j < 5 else Vector3(-0.28, 0.35, -0.12)
		k.leaf(0.42 if j < 5 else 0.31, 0.32, MOSS if j % 3 else SAGE, root, Vector3(0, 141 * j, 13 + j % 3 * 9))


static func _crate(k: RoundKit) -> void:
	_slab(k, Vector2(0.71, 0.58), 0.067, 0.491, BARK, 0.07, 0.025)
	for i: int in 3:
		_slab(k, Vector2(0.748, 0.625), 0.09 + i * 0.13, 0.215 + i * 0.13, WOOD if i == 1 else HONEY, 0.078, 0.021)
	var rows: Array[PackedVector3Array] = []
	for x: float in [-0.76, -0.7, 0.7, 0.76]:
		var row := PackedVector3Array()
		for i: int in 11:
			var a := PI * i / 10.0
			row.append(Vector3(x, 0.452 + sin(a) * (0.28 if absf(x) < 0.74 else 0.22), cos(a) * 0.66))
		rows.append(row)
	for side: int in [-1, 1]:
		var end := PackedVector3Array()
		end.resize(11)
		end.fill(Vector3(0.76 * side, 0.49, 0))
		rows.insert(0 if side < 0 else rows.size(), end)
		var strap: Array[Vector3] = []
		for i: int in 11:
			var a := PI * i / 10.0
			strap.append(Vector3(0.5 * side, 0.452 + sin(a) * 0.28, cos(a) * 0.656))
		k.tube(strap, 0.041, PLUM, 5)
		k.tube([Vector3(0.72 * side, 0.4, -0.254), Vector3(0.86 * side, 0.36, -0.21),
			Vector3(0.87 * side, 0.245, 0), Vector3(0.86 * side, 0.36, 0.21), Vector3(0.72 * side, 0.4, 0.254)], 0.043, CREAM)
	k.skin(rows, [BARK, WOOD, CLAY, WOOD, BARK])
	k.box(Vector3(0.245, 0.31, 0.092), IRON, Vector3(0, 0.433, 0.65))
	k.ball(Vector3(0.136, 0.13, 0.09), CREAM, Vector3(0, 0.37, 0.697), Vector3.ZERO, 7)


static func _barrel(k: RoundKit) -> void:
	k.lathe([Vector2(0.52, 0.068), Vector2(0.613, 0.18), Vector2(0.686, 0.47),
		Vector2(0.68, 0.7), Vector2(0.59, 0.98), Vector2(0.52, 1.035), Vector2(0, 1.047)],
		[BARK, WOOD, WOOD, HONEY, BARK, HONEY], Vector3.ZERO, Vector3.ZERO, 14)
	for band: Vector2 in [Vector2(0.647, 0.238), Vector2(0.706, 0.59), Vector2(0.638, 0.915)]:
		k.lathe([Vector2(band.x - 0.07, -0.065), Vector2(band.x, -0.039), Vector2(band.x, 0.041),
			Vector2(band.x - 0.07, 0.068)], [IRON, PLUM, IRON], Vector3.UP * band.y, Vector3.ZERO, 14)
	k.lathe([Vector2(0.5, 1.024), Vector2(0.519, 1.072), Vector2(0.46, 1.102), Vector2(0, 1.11)],
		[WOOD, HONEY, CREAM], Vector3.ZERO, Vector3.ZERO, 14)
	k.tube([Vector3(-0.167, 1.095, 0), Vector3(-0.125, 1.184, 0), Vector3(0.125, 1.184, 0), Vector3(0.167, 1.095, 0)], 0.043, BARK)
	k.can(0.132, 0.119, 0.101, IRON, Vector3(0, 0.392, 0.631), FACE, 9)
	k.tube([Vector3(0, 0.392, 0.704), Vector3(0, 0.392, 0.815), Vector3(0, 0.356, 0.853), Vector3(0, 0.266, 0.853)], 0.058, HONEY, 8)
	k.rod(Vector3(0, 0.408, 0.779), Vector3(0, 0.507, 0.779), 0.031, IRON)
	k.rod(Vector3(-0.116, 0.5, 0.779), Vector3(0.116, 0.5, 0.779), 0.043, CLAY)


static func _lamp(k: RoundKit) -> void:
	var foot := Vector3(-0.39, 0, 0)
	k.lathe([Vector2(0.46, 0.072), Vector2(0.394, 0.22), Vector2(0.22, 0.31), Vector2(0.17, 0.54), Vector2(0, 0.563)],
		[STONE, CREAM, PLUM, IRON], foot, Vector3.ZERO, 10)
	k.tube([foot + Vector3.UP * 0.43, Vector3(-0.472, 1.34, 0.027), Vector3(-0.48, 2.115, 0),
		Vector3(-0.432, 2.316, 0), Vector3(-0.308, 2.409, 0), Vector3(0, 2.403, 0)], 0.125, WOOD, 9, 0.526)
	k.ball(Vector3(0.482, 0.47, 0.482), Color("#ffe19a"), LIGHT, Vector3.ZERO, 12, RoundKit.GLOW)
	k.lathe([Vector2(0, 0.154), Vector2(0.32, 0.16), Vector2(0.334, 0.211),
		Vector2(0.163, 0.287), Vector2(0.095, 0.352), Vector2(0, 0.365)], [CREAM, PLUM, CLAY, CLAY, HONEY], LIGHT, Vector3.ZERO, 12)
	k.lathe([Vector2(0, -0.284), Vector2(0.127, -0.259), Vector2(0.15, -0.189), Vector2(0, -0.17)],
		[IRON, PLUM, HONEY], LIGHT, Vector3.ZERO, 10)
	for side: int in [-1, 1]:
		k.tube([LIGHT + Vector3(side * 0.126, -0.217, 0), LIGHT + Vector3(side * 0.265, -0.084, 0),
			LIGHT + Vector3(side * 0.276, 0.08, 0), LIGHT + Vector3(side * 0.216, 0.179, 0)], 0.022, PLUM)
