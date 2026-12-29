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


static var _glass: StandardMaterial3D
static var _worn: Dictionary[int, StandardMaterial3D] = {}


static func age(kind: String, wear: int) -> int:
	return int(wear / 25.0) if Structures.weathers(kind) else 0


static func add(parent: Node3D, kind: String, rot: int, wear: int, joins: int, drop: float, preview: StandardMaterial3D) -> void:
	var at := Vector3.DOWN * Structures.height_of(kind) * 0.5
	var turn := Vector3.UP * (90.0 * rot)
	var step := age(kind, wear)
	var key := "farm_%s_%d_%d" % [kind, step, joins]
	var shape := RoundKit.node(parent, "Shape", key, _draw.bind(kind, step, joins), at, turn)
	if step > 0:
		if not _worn.has(step):
			var matte := shape.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			matte.albedo_color = Color.WHITE.lerp(Color(0.52, 0.36, 0.25), step * 0.1125)
			_worn[step] = matte
		shape.set_surface_override_material(0, _worn[step])
	var foot := MeshInstance3D.new()
	foot.name = "Foot"
	foot.mesh = footing(kind, drop)
	foot.transform = shape.transform
	parent.add_child(foot)
	if Structures.family_of(kind) == "greenhouse":
		if _glass == null:
			_glass = StandardMaterial3D.new()
			_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_glass.vertex_color_use_as_albedo = true
			_glass.vertex_color_is_srgb = true
			_glass.albedo_color = Color(1, 1, 1, 0.26)
			_glass.roughness = 0.21
		shape.set_surface_override_material(1, _glass)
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
		var low := -0.012 if steps == 0 else -steps * 0.25
		_slab(k, half, low, top, SAND if sand else STONE, 0.18, top * 0.6))


static func _draw(k: RoundKit, kind: String, step: int, joins: int) -> void:
	match kind:
		"fence", "long_fence":
			_fence(k, 3 if kind == "long_fence" else 1, step, joins)
		"path", "wide_path":
			_path(k, kind == "wide_path")
			_pave(k, 2 if kind == "wide_path" else 1, joins)
		"stone_planter":
			_planter(k)
		"storage_crate":
			_crate(k)
		"water_butt":
			_barrel(k)
		"light_post":
			_lamp(k)
		"windbreak", "wind_wall_long":
			_wind(k, kind == "wind_wall_long", step)
		"small_greenhouse", "big_greenhouse":
			_greenhouse(k, kind == "big_greenhouse")
		"shed", "tool_barn", "workshop_shed":
			_hall(k, kind, step)
		"lookout_tower":
			_tower(k)
	if step > 0 and Structures.family_of(kind) not in ["fence", "windbreak"]:
		_dust(k, kind, step)


## Crescent drifts collect on the windward side.
static func _dust(k: RoundKit, kind: String, step: int) -> void:
	var half := Vector2(Structures.footprint_size(kind, 0)) * (Terrain.CELL_M * 0.46)
	for i: int in step:
		var x := half.x - 0.408 - i * 0.312
		var z := half.y - 0.338 + sin(i * 1.31) * 0.062
		var size := Vector3(0.632, 0.144 + 0.072 * step - 0.063 * i, 0.492)
		_stone(k, Vector3(x, 0.069, z), size, SAND)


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
	var profile: Array[Vector2] = [Vector2(1, 0), Vector2(0.8, 0.87), Vector2(0, 1)]
	if size.y > 0.12:
		profile[0] = Vector2(1, 0.45)
		profile.push_front(Vector2(0.91, 0))
	for step: Vector2 in profile:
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


## Taper the sand out to just the occupied part of a shared edge.
static func _pave(k: RoundKit, count: int, joins: int) -> void:
	for i: int in 2 + count * 2:
		if (joins & (1 << i)) == 0:
			continue
		var normal := (Vector3.RIGHT if i < 2 else Vector3.BACK) * (-1 if i % 2 == 0 else 1)
		var along := normal.cross(Vector3.UP)
		var span := count if i < 2 else 1
		var cell := Vector3.ZERO if i < 2 else Vector3.RIGHT * (2 * ((i - 2) >> 1) - count + 1)
		var rows: Array[PackedVector3Array] = []
		for edge: Vector2 in [Vector2(span * 0.92 - 0.114, 0.026), Vector2(span, 0.038), Vector2(span - 0.012, -0.25)]:
			var center := cell + normal * edge.x + Vector3.UP * edge.y
			rows.append(PackedVector3Array([center - along * 0.802 - Vector3.UP * 0.062, center - along * 0.714,
				center + along * 0.714, center + along * 0.802 - Vector3.UP * 0.062]))
		k.skin_from(rows, [SAND, SAND.darkened(0.16)], cell + Vector3.DOWN)


## The low eight bits mark joined edges. Six more per edge keep the downhill
## cleat lengths in the same key, rounded to half meters for mesh sharing.
const DROP_STEP_M := 0.5


static func join_edge(edge: int, drop: float) -> int:
	var steps := clampi(roundi(drop / DROP_STEP_M), 0, 63)
	return (1 << edge) | (steps << (8 + 6 * edge))


static func _drop(joins: int, edge: int) -> float:
	return ((joins >> (8 + 6 * edge)) & 63) * DROP_STEP_M


static func _fence(k: RoundKit, spans: int, step: int, joins: int) -> void:
	var width := 2.53 if spans == 3 else 0.68
	var posts: Array[float] = []
	var ends := spans == 3 or (joins & 12) == 0
	if ends and (joins & 1) == 0:
		posts.append(-width)
	for i: int in spans:
		var x := float(2 * i - spans + 1)
		if joins != 0:
			posts.append(x)
		elif i + 1 < spans:
			posts.append(lerpf(-width, width, (i + 1.0) / spans))
		for side: int in 2:
			var edge := 2 + side + 2 * i
			if joins & (1 << edge):
				_link(k, Vector3.RIGHT * x, Vector3.BACK * (side * 2 - 1), step, _drop(joins, edge))
	if ends and (joins & 2) == 0:
		posts.append(width)
	if joins & 1:
		_link(k, Vector3.RIGHT * posts[0], Vector3.LEFT, step, _drop(joins, 0))
	if joins & 2:
		_link(k, Vector3.RIGHT * posts[-1], Vector3.RIGHT, step, _drop(joins, 1))
	for i: int in posts.size():
		var x := posts[i]
		k.lathe([Vector2(0.153, 0.06), Vector2(0.14, 0.69), Vector2(0.182, 0.73),
			Vector2(0.174, 0.83), Vector2(0.117, 0.907), Vector2(0, 0.93)],
			[WOOD, BARK, CLAY, HONEY, CREAM], Vector3(x, 0, 0), Vector3(2, 0, 4 if i % 2 else -3), 8)
		if i > 0:
			_rails(k, Vector3.RIGHT * posts[i - 1], Vector3.RIGHT * x, step)
	for i: int in spans:
		var x := (2 * i - spans + 1) * 0.89
		for side: int in [-1, 1]:
			_stone(k, Vector3(x - 0.4 * side, 0.06, 0.48 * side), Vector3(0.91, 0.23, 0.79), STONE)
			_stone(k, Vector3(x + 0.31 * side, 0.07, 0.52 * side), Vector3(0.62, 0.16, 0.55), HONEY)
			for j: int in (2 if spans == 3 else 3):
				k.leaf(0.37, 0.17, MOSS if j == 1 else SAGE, Vector3(x + 0.58 * side, 0.085, 0.32 * side),
					Vector3(0, 75 * side + j * 105, 26 + j * 12))


## Leave 0.003 m between opposing faces. Only the higher cleat extends down.
static func _link(k: RoundKit, at: Vector3, way: Vector3, step: int, drop: float) -> void:
	_rails(k, at, at + way, step, true)
	var inset := 0.111 * cos(PI / 8.0)
	k.lathe([Vector2(0, 0.247 - drop), Vector2(0.111, 0.288 - drop), Vector2(0.111, 0.783), Vector2(0, 0.821)],
		[BARK, WOOD, HONEY], at + way * (1.0 - inset - 0.0015), Vector3.ZERO, 8)


## Rail ends meet on the same six points, even between straight and turning pieces.
static func _rails(k: RoundKit, a: Vector3, b: Vector3, step: int, linked: bool = false) -> void:
	var segments := 2 if linked else 3
	var across := (b - a).normalized().cross(Vector3.UP)
	for y: float in [0.401, 0.694]:
		var rows: Array[PackedVector3Array] = []
		for i: int in segments + 1:
			var bow := 0.0 if i == 0 or i == segments else 1.0
			var center := a.lerp(b, float(i) / segments) + Vector3.UP * (y - bow * (0.052 + 0.031 * step))
			var row := PackedVector3Array()
			for j: int in 6:
				var angle := TAU * j / 6.0
				row.append(center + across * (cos(angle) * 0.082) + Vector3.UP * (sin(angle) * 0.092))
			rows.append(row)
		if linked:
			var cap := PackedVector3Array()
			cap.resize(6)
			cap.fill(b.lerp(a, 0.016) + Vector3.UP * y)
			rows.append(cap)
		k.skin(rows, [HONEY if y > 0.5 else WOOD])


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


static func _wind(k: RoundKit, long_run: bool, step: int) -> void:
	if not long_run:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3.UP * 90)
	var count := 3 if long_run else 2
	var pitch := 1.68 if long_run else 1.58
	var tall := 1.6 if long_run else 1.4
	for i: int in count + 1:
		var x := pitch * (i - count * 0.5)
		var low := Vector3(x, 0.07, -0.11)
		var high := Vector3(x + (0.068 if i % 2 else -0.059), tall - 0.102, 0.076)
		k.rod(low, high, 0.097, WOOD, 7)
		k.lathe([Vector2(0.103, -0.113), Vector2(0.131, -0.035), Vector2(0.117, 0.056), Vector2(0, 0.119)],
			[BARK, CREAM, CLAY], high, Vector3.ZERO, 8)
		if i == count:
			break
		var rows: Array[PackedVector3Array] = []
		for h: int in 8:
			var row := PackedVector3Array()
			var v := h / 7.0
			for j: int in 7:
				var u := j / 6.0
				var bow := sin(u * PI)
				var p := low.lerp(high, v)
				p.x += u * (pitch + v * (0.127 if i % 2 == 0 else -0.127))
				p.y = lerpf(0.179, tall - 0.2, v) - bow * (0.066 + 0.054 * step * v)
				p.z += bow * (0.23 + sin(PI * v) * 0.265) + (0.033 if (h + j) % 2 else -0.033)
				row.append(p)
			rows.append(row)
		k.cloth(rows, _weave)
		for h: int in [0, 7]:
			var hem: Array[Vector3] = []
			for point: Vector3 in rows[h]:
				hem.append(point)
			k.tube(hem, 0.05, HONEY, 6)
		for side: int in [-1, 1]:
			_stone(k, Vector3(x + pitch * 0.5, 0.064, 0.47 * side), Vector3(1.46, 0.21, 0.86), STONE)


static func _weave(row: int, col: int) -> Color:
	var dye := SAGE if row % 3 else MOSS
	if row == 5 or col == 1:
		dye = CREAM
	return dye.darkened(0.14) if (row + col) % 2 else dye


## The big house has two low wings on either side of the high, rounded nave.
static func _greenhouse(k: RoundKit, big: bool) -> void:
	var deep := 2.56 if big else 1.66
	var bays := 6 if big else 4
	var arch: Array[Vector2] = [Vector2(0, 1.766), Vector2(0.83, 1.72), Vector2(1.304, 1.558),
		Vector2(1.595, 1.263), Vector2(1.723, 0.834), Vector2(1.73, 0.138)]
	if big:
		arch = [Vector2(0, 2.337), Vector2(0.599, 2.294), Vector2(0.938, 2.096),
			Vector2(1.12, 1.68), Vector2(1.751, 1.614), Vector2(2.193, 1.485),
			Vector2(2.49, 1.21), Vector2(2.611, 0.91), Vector2(2.623, 0.138)]
	var rows: Array[PackedVector3Array] = []
	for i: int in bays + 1:
		var z := lerpf(-deep, deep, float(i) / bays)
		var rib: Array[Vector3] = []
		for j: int in range(1 - arch.size(), arch.size()):
			var p := arch[absi(j)]
			rib.append(Vector3(p.x * signi(j), p.y, z))
		rows.append(PackedVector3Array(rib))
		k.tube(rib, 0.073 if i % 2 == 0 else 0.052, CREAM if i % 2 == 0 else HONEY)
	for side: int in [-1, 1]:
		var end := PackedVector3Array()
		end.resize(rows[0].size())
		end.fill(Vector3(0, 0.139, deep * side))
		rows.insert(0 if side < 0 else rows.size(), end)
		var sill := Vector3(arch[-1].x * side, 0.16, 0)
		k.rod(sill + Vector3.FORWARD * deep, sill + Vector3.BACK * deep, 0.104, CLAY)
		k.rod(Vector3(-arch[-1].x, 0.16, side * deep), Vector3(arch[-1].x, 0.16, side * deep), 0.097, CLAY)
		var eave := arch[3]
		k.rod(Vector3(eave.x * side, eave.y, -deep), Vector3(eave.x * side, eave.y, deep), 0.052, HONEY)
		_bench(k, (1.78 if big else 1.11) * side, deep - 0.27, 5 if big else 3)
	k.skin(rows, [Color("#f5efdb"), Color("#bbcdb8"), Color("#d5e0dd")], true, RoundKit.GLASS, false, false, true)
	k.rod(Vector3(0, arch[0].y, -deep), Vector3(0, arch[0].y, deep), 0.083, CLAY)
	_door(k, Vector3(0, 0, deep + 0.038), 1.794 if big else 1.464, SAGE)


static func _bench(k: RoundKit, x: float, length: float, count: int) -> void:
	k.box(Vector3(0.802, 0.15, length * 2), WOOD, Vector3(x, 0.488, 0))
	for side: int in [-1, 1]:
		var at := Vector3(x, 0.082, side * (length - 0.18))
		k.rod(at, at + Vector3.UP * 0.356, 0.11, BARK, 6)
	for i: int in count:
		var pot := Vector3(x, 0.551, length * ((i * 2.0 + 1.0) / count - 1.0))
		k.lathe([Vector2(0.173, 0), Vector2(0.258, 0.153), Vector2(0.261, 0.21), Vector2(0, 0.195)],
			[CLAY, HONEY, SOIL], pot, Vector3.ZERO, 8)
		for j: int in 3:
			k.leaf(0.39, 0.315, SAGE if (j + i) % 2 else MOSS, pot + Vector3.UP * 0.189,
				Vector3(0, j * 120 + i * 53, 17 + j * 16))


static func _door(k: RoundKit, at: Vector3, tall: float, paint: Color) -> void:
	var arch: Array[Vector3] = [at + Vector3(0.472, 0.098, 0)]
	for i: int in 11:
		var a := PI * i / 10.0
		arch.append(at + Vector3(0.472 * cos(a), tall - 0.44 + 0.44 * sin(a), 0))
	arch.append(at + Vector3(-0.472, 0.098, 0))
	k.tube(arch, 0.092, CREAM, 8)
	var mid := PackedVector3Array()
	mid.resize(arch.size())
	mid.fill(at + Vector3.UP * tall * 0.5)
	k.skin([mid, PackedVector3Array(arch)], [paint], true, RoundKit.MATTE, false, true)
	for side: int in [-1, 1]:
		var off := at + Vector3(side * 0.154, 0, 0.005)
		k.rod(off + Vector3.UP * 0.103, off + Vector3.UP * (tall - 0.08), 0.014, paint.darkened(0.23), 5)
	k.rod(at + Vector3(-0.452, 0.145, 0.018), at + Vector3(0.453, 0.145, 0.018), 0.071, BARK, 6)
	k.ball(Vector3(0.142, 0.145, 0.114), HONEY, at + Vector3(0.294, 0.724, 0.04), Vector3.ZERO, 7)


## A broad arch for the barn, a dipped ridge for the hut, a single pitch across the porch.
static func _roof_y(kind: String, u: float, v: float) -> float:
	match kind:
		"tool_barn":
			return 1.473 + 1.265 * sqrt(maxf(0, 1 - u * u)) + 0.048 * v * v
		"workshop_shed":
			return 2.083 + 0.302 * u + 0.05 * cos(u * PI) + 0.062 * v * v
	return 1.458 + 0.613 * (1.0 - pow(absf(u), 1.38)) + 0.124 * v * v + 0.055 * u


static func _hall(k: RoundKit, kind: String, step: int) -> void:
	var porch := kind == "workshop_shed"
	var wide := 2.654 if kind == "tool_barn" else 1.74
	var deep := 2.646 if porch else 1.751
	var left := -0.362 if porch else -wide + 0.218
	var right := wide - 0.218
	if porch:
		k.frame = RoundKit.pose(Vector3.ZERO, Vector3.UP * 90)
	var walls: Array[PackedVector3Array] = []
	for side: int in [-1, 1]:
		var z := side * (deep - 0.212)
		var wall := PackedVector3Array([Vector3(left, 0.081, z)])
		for i: int in 13:
			var x := lerpf(left, right, i / 12.0)
			wall.append(Vector3(x, _roof_y(kind, x / wide, 0) - 0.055, z))
		wall.append(Vector3(right, 0.081, z))
		var cap := PackedVector3Array()
		cap.resize(wall.size())
		cap.fill(Vector3((left + right) * 0.5, 0.8, z))
		if side < 0:
			walls.append(cap)
		walls.append(wall)
		if side > 0:
			walls.append(cap)
		for x: float in [left, right]:
			k.rod(Vector3(x, 0.063, z), Vector3(x, _roof_y(kind, x / wide, z / deep) - 0.088, z), 0.119, HONEY)
		for y: float in [0.236, 0.515, 0.802, 1.105, 1.417]:
			k.rod(Vector3(left, y, z), Vector3(right, y, z), 0.039, WOOD, 5)
			var edge := left if side < 0 else right
			k.rod(Vector3(edge, y, -absf(z)), Vector3(edge, y, absf(z)), 0.044, WOOD, 5)
	k.skin(walls, [HONEY, WOOD.lightened(0.16), HONEY])
	_roof(k, kind, wide, deep, step)
	k.frame = Transform3D.IDENTITY
	if porch:
		_workshop(k)
	elif kind == "tool_barn":
		_barn(k)
	else:
		_door(k, Vector3(-0.483, 0, 1.607), 1.687, SAGE)
		_window(k, Vector3(0.745, 1.017, 1.596))


static func _roof(k: RoundKit, kind: String, wide: float, deep: float, step: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 7:
		var v := (i - 3) / 3.0
		var top := PackedVector3Array()
		var lining := PackedVector3Array()
		var roll: Array[Vector3] = []
		for j: int in 15:
			var u := sin((j - 7) * PI / 14.0)
			var p := Vector3(u * wide, _roof_y(kind, u, v), v * deep)
			top.append(p)
			lining.append(p - Vector3.UP * 0.177)
			roll.append(p - Vector3.UP * (0.078 if i % 6 == 0 else 0.018))
		if i % 6 == 0:
			k.skin_from([top, lining], [BARK], Vector3.ZERO)
			k.tube(roll, 0.087, CREAM, 8)
		elif i % 2 == 0:
			k.tube(roll, 0.049, CLAY.lightened(0.21))
		lining.reverse()
		top.append_array(lining)
		rows.append(top)
	var tiles: Array[Color] = []
	for i: int in 14:
		tiles.append(CLAY.lightened(0.13) if i in [3, 6, 7, 10] else CLAY)
	for i: int in 16:
		tiles.append(PLUM if i % 15 == 0 else BARK)
	k.skin(rows, tiles, true, RoundKit.MATTE, false, false, true)
	if step >= 2:
		# A strapped patch follows two or three courses of tiles.
		var patch: Array[PackedVector3Array] = []
		for i: int in range(3, 5):
			var strip := PackedVector3Array()
			var seam: Array[Vector3] = []
			for j: int in range(8, 11 if step < 4 else 12):
				var point: Vector3 = rows[i][j] + Vector3.UP * 0.032
				strip.append(point)
				seam.append(point)
			k.tube(seam, 0.046, HONEY)
			patch.append(strip)
		k.skin_from(patch, [PLUM], Vector3.ZERO)


static func _window(k: RoundKit, at: Vector3) -> void:
	k.can(0.338, 0.324, 0.119, IRON, at - Vector3.BACK * 0.069, FACE, 14, 0.014)
	k.ring(0.33, 0.073, CREAM, at + Vector3.BACK * 0.043, FACE, 14)
	for way: Vector3 in [Vector3.UP, Vector3.RIGHT]:
		k.rod(at - way * 0.322 + Vector3.BACK * 0.057, at + way * 0.322 + Vector3.BACK * 0.057, 0.034, HONEY, 6)


static func _barn(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var x := side * 0.548
		k.box(Vector3(1.082, 1.754, 0.152), SAGE, Vector3(x, 0.954, 1.608), Vector3.ZERO, 0.061)
		for j: int in [-1, 0, 1]:
			k.rod(Vector3(x + j * 0.27, 0.169, 1.683), Vector3(x + j * 0.27, 1.782, 1.683), 0.021, MOSS, 5)
		for y: float in [0.217, 1.706]:
			k.rod(Vector3(x - 0.515, y, 1.72), Vector3(x + 0.515, y, 1.72), 0.067, CREAM)
		k.rod(Vector3(side * 0.982, 1.689, 1.705), Vector3(side * 0.105, 0.225, 1.705), 0.063, CREAM)
		k.rod(Vector3(side * 1.111, 0.095, 1.606), Vector3(side * 1.111, 1.886, 1.606), 0.109, BARK)
		k.ring(0.096, 0.028, IRON, Vector3(side * 0.16, 0.937, 1.71), FACE, 9)
	k.rod(Vector3(-1.218, 1.871, 1.615), Vector3(1.218, 1.871, 1.615), 0.099, CREAM)
	_window(k, Vector3(0, 2.264, 1.599))
	# The rake and spade hang by their handles.
	for side: int in [-1, 1]:
		var rack := Vector3(1.69 * side, 1.432, 1.587)
		k.box(Vector3(0.654, 0.149, 0.134), BARK, rack)
		k.rod(rack, rack + Vector3.BACK * 0.166, 0.053, CREAM)
		k.rod(rack + Vector3(0, 0.108, 0.114), rack + Vector3(0, -0.937, 0.114), 0.058, WOOD)
		var head := rack + Vector3(0, -0.826, 0.112)
		if side < 0:
			k.ball(Vector3(0.426, 0.518, 0.145), IRON, head - Vector3.UP * 0.135, Vector3.ZERO, 9)
		else:
			k.rod(head - Vector3.RIGHT * 0.317, head + Vector3.RIGHT * 0.317, 0.076, PLUM)
			for j: int in range(-2, 3):
				var tine := head + Vector3.RIGHT * j * 0.133
				k.rod(tine, tine + Vector3(0, -0.24, 0.06), 0.038, IRON, 6)


static func _workshop(k: RoundKit) -> void:
	_door(k, Vector3(-1.215, 0, 0.426), 1.626, PLUM)
	for side: int in [-1, 1]:
		var post := Vector3(2.356 * side, 0.077, 1.451)
		k.rod(post, post + Vector3.UP * 1.715, 0.137, WOOD)
		k.rod(post + Vector3.UP * 1.034, post + Vector3(-0.58 * side, 1.668, 0), 0.094, HONEY)
		for z: float in [0.708, 1.294]:
			var leg := Vector3(0.964 + side * 0.869, 0.083, z)
			k.rod(leg, leg + Vector3.UP * 0.656, 0.101, BARK)
	k.box(Vector3(2.178, 0.185, 0.974), HONEY, Vector3(0.965, 0.758, 1.016))
	k.box(Vector3(1.732, 0.281, 0.156), WOOD, Vector3(0.963, 0.537, 1.284))
	for x: float in [0.571, 1.376]:
		k.ball(Vector3(0.155, 0.127, 0.114), CREAM, Vector3(x, 0.542, 1.371), Vector3.ZERO, 7)
	k.rod(Vector3(0.273, 0.895, 1.256), Vector3(0.932, 0.899, 0.911), 0.056, WOOD)
	k.box(Vector3(0.178, 0.18, 0.41), IRON, Vector3(0.927, 0.936, 0.911), Vector3(0, 27, 0))
	k.lathe([Vector2(0.318, 1.89), Vector2(0.297, 2.329), Vector2(0.254, 2.438), Vector2(0.33, 2.476),
		Vector2(0.32, 2.599), Vector2(0.222, 2.618), Vector2(0.195, 2.507), Vector2(0, 2.48)],
		[IRON, PLUM, BARK, CLAY, HONEY, SOIL, SOIL], Vector3(1.654, 0, -0.653), Vector3.ZERO, 12)


static func _tower(k: RoundKit) -> void:
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var low := Vector3(x, 0, z) * 1.537
			var high := Vector3(x, 0, z) * 1.042 + Vector3.UP * 1.69
			k.rod(low + Vector3.UP * 0.084, high, 0.168, WOOD)
			k.can(0.272, 0.239, 0.245, STONE, low + Vector3.UP * 0.075, Vector3.ZERO, 9)
			k.rod(high - Vector3.UP * 0.167, high + Vector3.UP * 0.891, 0.085, BARK)
			k.rod(low.lerp(high, 0.55), high - Vector3.RIGHT * x * 0.754, 0.088, HONEY)
		_railings(k, Vector3(x * 1.052, 1.762, 0), Vector3.BACK, 5)
		_railings(k, Vector3(0, 1.762, 1.052), Vector3.RIGHT * x, 2, 0.381)
		var end := Vector3(x * 0.336, 0.083, 1.737)
		k.rod(end, Vector3(x * 0.336, 1.818, 1.242), 0.064, WOOD)
	_railings(k, Vector3(0, 1.762, -1.052), Vector3.RIGHT, 5)
	_slab(k, Vector2(1.286, 1.286), 1.565, 1.807, HONEY, 0.17, 0.06)
	for i: int in 7:
		var mid := Vector3(0, 0.258 + i * 0.22, 1.687 - i * 0.063)
		k.rod(mid - Vector3.RIGHT * 0.337, mid + Vector3.RIGHT * 0.337, 0.049, CREAM)
	k.lathe([Vector2(0, 2.485), Vector2(1.658, 2.474), Vector2(1.746, 2.558), Vector2(1.7, 2.637),
		Vector2(1.19, 2.714), Vector2(0.537, 2.924), Vector2(0.152, 3.15), Vector2(0, 3.238)],
		[BARK, PLUM, CREAM, CLAY, CLAY, CLAY.lightened(0.13), HONEY], Vector3.ZERO, Vector3.ZERO, 20)


static func _railings(k: RoundKit, edge: Vector3, along: Vector3, gaps: int, start: float = -1.052) -> void:
	for i: int in range(0 if start > 0 else 1, gaps):
		var bar := edge + along * lerpf(start, 1.052, float(i) / gaps)
		k.rod(bar, bar + Vector3.UP * 0.468, 0.049, WOOD, 6)
	edge.y = 2.226
	k.rod(edge + along * start, edge + along * 1.052, 0.078, CREAM)
