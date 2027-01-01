class_name HairbreadthArt
extends RoundKit
## The brick town's own brick and everything built from it. The brick is a soft block with one raised
## wave along its top that runs on into the next brick. Each size is worked out once and then stamped.

const CLAY := Color("#cf7450")
const CORAL := Color("#e98672")
const CREAM := Color("#f6e3c0")
const SAGE := Color("#8fb27c")
const LEAF := Color("#6f9f6a")
const MUSTARD := Color("#e9b04a")
const BLUE := Color("#7393bd")
const DUSK := Color("#6f638c")
const PLUM := Color("#4d3b57")
const MORTAR := Color("#7a5563")
const WATER := Color("#6fd0d6")
const LIT := Color("#ffd58a")
const INK := Color("#3b2b38")
## A wall brick: long, high and deep, m. Half of one closes every other row.
const LONG: float = 0.8
const HIGH: float = 0.4
const DEEP: float = 0.4
const GAP: float = 0.018
const WAVE: float = 0.055

static var _molds: Dictionary[String, Mold] = {}

## Set this before drawing something that stands still. The camera never turns, so faces that look away from it are left out.
var still: bool = false
## What a still drawing has stamped, by kind. Each row of `_laid_faces` holds the numbers of a face's three corners.
var _laid_at: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _laid_normals: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _laid_colors: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray()]
var _laid_faces: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
## Where stamps follow other shapes, by kind: how many corners those have so far, and how many faces the stamps have. The order
## matters: where two faces lie in the same place, the later one shows.
var _marks: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
var _back: Vector3 = to_camera()


## A shape that is worked out once. Its shared corners are found once too, and so are the faces that show each way it is turned.
class Mold:
	## Three corners for every face.
	var points: PackedVector3Array
	var normals: PackedVector3Array
	## Every corner once, and three corner numbers for every face.
	var at := PackedVector3Array()
	var soft := PackedVector3Array()
	var faces := PackedVector3Array()
	var _outs := PackedVector3Array()
	var _shown: Dictionary[Basis, Array] = {}


	func _init(kit: RoundKit) -> void:
		points = kit._points[RoundKit.MATTE]
		normals = kit._normals[RoundKit.MATTE]


	## The faces that the camera sees when the shape is turned by `turn`, and then the ones it sees from their edge.
	func shown(turn: Basis) -> Array:
		if _shown.has(turn):
			return _shown[turn]
		if faces.is_empty():
			_share()
		var way: Vector3 = (turn.inverse() * HairbreadthArt.to_camera() * turn.determinant()).normalized()
		var seen := PackedVector3Array()
		var edges := PackedVector3Array()
		for i: int in faces.size():
			var toward: float = _outs[i].dot(way)
			if absf(toward) < 0.01:
				edges.append(faces[i])
			elif toward > 0.0:
				seen.append(faces[i])
		_shown[turn] = [seen, edges]
		return _shown[turn]


	func _share() -> void:
		var known: Dictionary[Array, int] = {}
		for i: int in range(0, points.size(), 3):
			var three := Vector3.ZERO
			for n: int in 3:
				var corner: Array = [points[i + n], normals[i + n]]
				if not known.has(corner):
					known[corner] = at.size()
					at.append(points[i + n])
					soft.append(normals[i + n])
				three[n] = known[corner]
			faces.append(three)
			_outs.append((points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized())


# --- The brick -------------------------------------------------------------------------

## Adds a shape worked out before, in one go.
func _stamp(mold: Mold, at: Transform3D, tint: Color, kind: int = MATTE) -> void:
	var to: Transform3D = frame * at
	var turn := Transform3D(to.basis, Vector3.ZERO)
	var colors := PackedColorArray()
	if still:
		var shown: Array = mold.shown(to.basis)
		var points: PackedVector3Array = to * mold.at
		var start := Transform3D(Basis.IDENTITY, Vector3.ONE * _laid_at[kind].size())
		if _marks[kind].is_empty() or int(_marks[kind][-1].x) != _points[kind].size():
			_marks[kind].append(Vector2(_points[kind].size(), _laid_faces[kind].size()))
		_laid_faces[kind].append_array(start * (shown[0] as PackedVector3Array))
		# Nobody sees a face from its edge, but it still casts a shadow, so these go by their real corners, as in `_trim`.
		for face: Vector3 in shown[1]:
			if (points[int(face.z)] - points[int(face.x)]).cross(points[int(face.y)] - points[int(face.x)]).dot(_back) > 0.0:
				_laid_faces[kind].append(start * face)
		_laid_at[kind].append_array(points)
		_laid_normals[kind].append_array(turn * mold.soft)
		colors.resize(mold.at.size())
		colors.fill(tint)
		_laid_colors[kind].append_array(colors)
		return
	_points[kind].append_array(to * mold.points)
	_normals[kind].append_array(turn * mold.normals)
	colors.resize(mold.points.size())
	colors.fill(tint)
	_colors[kind].append_array(colors)


static func _mold(key: String, draw: Callable) -> Mold:
	if not _molds.has(key):
		var kit := RoundKit.new()
		draw.call(kit)
		_molds[key] = Mold.new(kit)
	return _molds[key]


## Hands everything drawn here to a kit that keeps shapes by name. Not for a still drawing, which makes its own mesh.
func give_to(kit: RoundKit) -> void:
	kit.shares = false
	for kind: int in KINDS:
		kit._points[kind].append_array(_points[kind])
		kit._normals[kind].append_array(_normals[kind])
		kit._colors[kind].append_array(_colors[kind])


## The mesh called `key`, drawn by `draw(art)` once and kept for later visits. `stands` is for things that stand still.
static func kept(key: String, draw: Callable, stands: bool) -> ArrayMesh:
	var named: String = "hairbreadth_" + key
	if not RoundKit._made.has(named):
		var art := HairbreadthArt.new()
		art.still = stands
		draw.call(art)
		RoundKit._made[named] = art.mesh()
	return RoundKit._made[named]


## In a still drawing the stamps know their shared corners, so only the other shapes have theirs looked for.
func mesh() -> ArrayMesh:
	if not still:
		return super()
	_trim()
	var out := ArrayMesh.new()
	for kind: int in KINDS:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points[kind]
		arrays[Mesh.ARRAY_NORMAL] = _normals[kind]
		arrays[Mesh.ARRAY_COLOR] = _colors[kind]
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
		if not _points[kind].is_empty():
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.index()
			arrays = tool.commit_to_arrays()
		elif _laid_faces[kind].is_empty():
			continue
		var faces: PackedVector3Array = Transform3D(Basis.IDENTITY, Vector3.ONE * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) * _laid_faces[kind]
		arrays[Mesh.ARRAY_VERTEX] += _laid_at[kind]
		arrays[Mesh.ARRAY_NORMAL] += _laid_normals[kind]
		arrays[Mesh.ARRAY_COLOR] += _laid_colors[kind]
		# Corner numbers come as vectors because Godot can move a whole row of those at once.
		arrays[Mesh.ARRAY_INDEX] = _in_order(kind, arrays[Mesh.ARRAY_INDEX], PackedInt32Array(Array(faces.to_byte_array().to_float32_array())))
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, _material(kind))
	return out


## The corner numbers of the other shapes and of the stamps, in the order they were drawn.
func _in_order(kind: int, others: PackedInt32Array, stamps: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var marks: PackedVector2Array = _marks[kind]
	var done: int = 0
	for i: int in marks.size():
		out.append_array(others.slice(done, int(marks[i].x)))
		done = int(marks[i].x)
		out.append_array(stamps.slice(int(marks[i].y) * 3, int(marks[i + 1].y) * 3 if i + 1 < marks.size() else stamps.size()))
	out.append_array(others.slice(done))
	return out


## The way from anything to the camera, which looks at every walk area from the same side.
static func to_camera() -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(-35.264), deg_to_rad(45.0), 0.0)).z


## Leaves out every face that looks away from the camera.
func _trim() -> void:
	for kind: int in KINDS:
		var points: PackedVector3Array = _points[kind]
		var normals: PackedVector3Array = _normals[kind]
		var colors: PackedColorArray = _colors[kind]
		var marks: PackedVector2Array = _marks[kind]
		var mark: int = 0
		var kept: int = 0
		for i: int in range(0, points.size(), 3):
			if mark < marks.size() and int(marks[mark].x) == i:
				marks[mark].x = kept
				mark += 1
			if (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).dot(_back) <= 0.0:
				continue
			for n: int in 3:
				points[kept] = points[i + n]
				normals[kept] = normals[i + n]
				colors[kept] = colors[i + n]
				kept += 1
		if mark < marks.size():
			marks[mark].x = kept
		_marks[kind] = marks
		points.resize(kept)
		normals.resize(kept)
		colors.resize(kept)
		_points[kind] = points
		_normals[kind] = normals
		_colors[kind] = colors


## Eight points round a rectangle with its corners cut by `cut`.
static func _eight(wide: float, deep: float, cut: float, up: float) -> PackedVector3Array:
	var x: float = wide * 0.5
	var z: float = deep * 0.5
	return PackedVector3Array([Vector3(x, up, z - cut), Vector3(x - cut, up, z), Vector3(cut - x, up, z), Vector3(-x, up, z - cut),
		Vector3(-x, up, cut - z), Vector3(cut - x, up, -z), Vector3(x - cut, up, -z), Vector3(x, up, cut - z)])


static func _four(wide: float, deep: float, up: float) -> PackedVector3Array:
	var x: float = wide * 0.5
	var z: float = deep * 0.5
	return PackedVector3Array([Vector3(x, up, z), Vector3(-x, up, z), Vector3(-x, up, -z), Vector3(x, up, -z)])


## A skin whose last row is closed by one flat face. The light turns softly over its edge.
static func _lidded(kit: RoundKit, rows: Array[PackedVector3Array]) -> void:
	kit.skin(rows, [Color.WHITE])
	var lid: PackedVector3Array = rows[-1]
	for i: int in kit._points[MATTE].size():
		if is_equal_approx(kit._points[MATTE][i].y, lid[0].y):
			kit._normals[MATTE][i] = (kit._normals[MATTE][i] + Vector3.UP * 1.3).normalized()
	for i: int in range(1, lid.size() - 1):
		kit._points[MATTE].append_array([lid[0], lid[i], lid[i + 1]])
		kit._normals[MATTE].append_array([Vector3.UP, Vector3.UP, Vector3.UP])


## `plain` has no cut corners: for small bricks and those far away.
static func _block(kit: RoundKit, size: Vector3, soft: float, plain: bool = false) -> void:
	if plain:
		_lidded(kit, [_four(size.x, size.z, 0.0), _four(size.x, size.z, size.y - soft), _four(size.x - soft * 2.0, size.z - soft * 2.0, size.y)])
		return
	_lidded(kit, [_eight(size.x, size.z, soft, 0.0), _eight(size.x, size.z, soft, size.y - soft),
		_eight(size.x - soft * 2.0, size.z - soft * 2.0, soft * 0.6, size.y)])


## Only the front of a brick, for walls whose other sides nobody sees. It looks along +Y.
static func _front(kit: RoundKit, wide: float, high: float) -> void:
	const SOFT: float = 0.05
	if wide > 0.9 or wide < 0.4:
		_lidded(kit, [_four(wide, high, -SOFT), _four(wide - SOFT * 2.0, high - SOFT * 2.0, 0.0)])
		return
	_lidded(kit, [_eight(wide, high, SOFT, -SOFT * 1.1), _eight(wide - SOFT * 1.6, high - SOFT * 1.6, SOFT * 0.7, 0.0)])


## One whole wave to a brick, so rows join up. `open` leaves out its two small ends.
static func _wave(kit: RoundKit, long: float, thick: float, swing: float, open: bool) -> void:
	const STEPS: int = 5
	var rows: Array[PackedVector3Array] = []
	for i: int in STEPS + 3:
		var bit: float = clampf((i - 1.0) / STEPS, 0.0, 1.0)
		var shut: bool = i == 0 or i == STEPS + 2
		if shut and open:
			continue
		var row := PackedVector3Array()
		var x: float = (bit - 0.5) * long
		var z: float = sin(bit * TAU) * swing
		for way: float in [0.0, 0.5, 1.0]:
			row.append(Vector3(x, 0.0 if shut else sin(way * PI) * thick * 0.95, z + (0.0 if shut else cos(way * PI) * thick)))
		rows.append(row)
	kit.skin(rows, [Color.WHITE], false)


## A whole brick standing on `at`.
func brick(at: Vector3, tint: Color, turn: float = 0.0, size: Vector3 = Vector3(LONG, HIGH, DEEP), waved: bool = true, tilt: Vector3 = Vector3.ZERO, far: bool = false) -> void:
	var soft: float = minf(0.06, minf(size.y, size.z) * 0.22)
	var body := Vector3(size.x - GAP, size.y - GAP * 0.5, size.z - GAP)
	var spot: Transform3D = pose(at, tilt + Vector3(0, turn, 0))
	var plain: bool = far or body.x < 0.74
	_stamp(_mold("%s%s" % ["plain" if plain else "block", body], _block.bind(body, soft, plain)), spot, tint)
	if waved:
		wave(spot * pose(Vector3.UP * (body.y - 0.008)), size.x, tint.lightened(0.2), WAVE * size.z / DEEP, size.z * 0.17, far)


func wave(at: Transform3D, long: float, tint: Color, thick: float = WAVE, swing: float = 0.068, open: bool = false) -> void:
	_stamp(_mold("wave%.3f/%.3f/%.3f/%s" % [long, thick, swing, open], _wave.bind(long, thick, swing, open)), at, tint)


## The same brick always has the same shade.
static func shade(tint: Color, x: int, y: int, much: float = 0.1) -> Color:
	var bit: float = (posmod(hash(Vector2i(x * 7 + 3, y * 13 + 5)), 1000) / 1000.0 - 0.5) * 2.0
	return tint.lightened(bit * much) if bit > 0.0 else tint.darkened(-bit * much)


## The paint on a brick of this size, in tenths of a millimeter over the drawing: blue is short and coral is long.
static func size_tint(size: float) -> Color:
	return CREAM.lerp(CORAL if size > 2.0 else BLUE, clampf(absf(size - 2.0) / 3.0, 0.0, 1.0))


# --- Walls ---------------------------------------------------------------------------

## Bricks on a wall that looks along +Z of `at`, whose origin is the wall's lower left corner.
## `holes` are left out: doors and windows, in m from that corner. `every` rows a band of `band` runs round.
func wall(at: Transform3D, wide: float, rows: int, tint: Color, holes: Array[Rect2] = [], band: Color = Color.TRANSPARENT, every: int = 0, long: float = LONG, high: float = HIGH) -> void:
	var was: Transform3D = frame
	frame = was * at
	var tall: float = rows * high
	skin([PackedVector3Array([Vector3(0, tall, -0.055), Vector3(wide, tall, -0.055)]),
		PackedVector3Array([Vector3(0, 0, -0.055), Vector3(wide, 0, -0.055)])] as Array[PackedVector3Array], [MORTAR], false, MATTE, false, true, false, true)
	for row: int in rows:
		var x: float = 0.0
		var next: float = long * (0.5 if row % 2 else 1.0)
		var n: int = 0
		while x < wide - 0.01:
			var end: float = minf(next, wide)
			_row_piece(x, end, row, high, n, band if every > 0 and row % every == every - 1 else tint, holes)
			x = end
			next = end + long
			n += 1
	frame = was


func _row_piece(from: float, to: float, row: int, high: float, n: int, tint: Color, holes: Array[Rect2]) -> void:
	for hole: Rect2 in holes:
		if hole.position.y >= (row + 0.99) * high or hole.end.y <= (row + 0.01) * high or hole.position.x >= to - 0.01 or hole.end.x <= from + 0.01:
			continue
		if from < hole.position.x - 0.05:
			_plate(from, hole.position.x, row, high, n, tint)
		if to > hole.end.x + 0.05:
			_row_piece(hole.end.x, to, row, high, n + 50, tint, holes)
		return
	_plate(from, to, row, high, n, tint)


func _plate(from: float, to: float, row: int, high: float, n: int, tint: Color) -> void:
	var wide: float = snappedf(to - from, 0.01)
	var proud: float = 0.03 if posmod(hash(Vector2i(n + roundi(frame.origin.x * 3), row)), 9) == 0 else 0.0
	_stamp(_mold("front%.2f/%.2f" % [wide, high], _front.bind(wide - GAP, high - GAP)),
		pose(Vector3((from + to) * 0.5, (row + 0.5) * high, proud), Vector3(90, 0, 0)), shade(tint, n + row * 31, row + roundi(frame.origin.z)))


## An arch of bricks standing on edge, over an opening `wide` across whose straight sides end at `at`.
func arch(at: Vector3, wide: float, tint: Color, other: Color, size: float = 0.34, stones: int = 7) -> void:
	var out: float = wide * 0.5 + size * 0.5
	var each: float = PI * out / stones
	for i: int in stones:
		var way: float = PI * (i + 0.5) / stones
		var spot := at + Vector3(cos(way) * out, sin(way) * out, 0.0)
		var to := Transform3D(Basis(Vector3.BACK, way - PI * 0.5), spot)
		var body := Vector3(each * 1.02, size, 0.3)
		_stamp(_mold("block%s" % body, _block.bind(body, 0.06)), to * pose(Vector3(0, -size * 0.5, 0.02)), shade(tint if i % 2 else other, i, 3, 0.05))


## A round-topped window whose glass is lit. `at` is the middle of its sill.
func window(at: Vector3, wide: float = 0.8, high: float = 0.8, frame_tint: Color = CREAM, glass: Color = LIT) -> void:
	pane(at + Vector3(0, high * 0.5, 0.0), wide, high, glass, GLOW)
	for x: float in [-0.5, 0.5]:
		brick(at + Vector3(x * wide, 0, 0.01), frame_tint, 0.0, Vector3(0.14, high, 0.18), false)
	brick(at + Vector3(0, high * 0.5 - 0.03, 0.0), frame_tint, 0.0, Vector3(wide, 0.07, 0.1), false)
	brick(at, frame_tint, 0.0, Vector3(0.07, high, 0.1), false)
	var lid := Vector3(wide + 0.24, 0.17, 0.26)
	brick(at + Vector3(0, high - 0.03, 0.0), frame_tint, 0.0, lid, false)
	brick(at + Vector3(0, -0.15, 0.04), frame_tint, 0.0, Vector3(wide + 0.32, 0.17, 0.36), false)
	# A box of clay flowers on the sill.
	lump(at + Vector3(0, 0.08, 0.13), Vector3(wide * 1.02, 0.17, 0.2), LEAF)
	for i: int in 3:
		var x: float = (i - 1) * wide * 0.32
		lump(at + Vector3(x + 0.03, 0.17, 0.17), Vector3(0.11, 0.1, 0.11), [CORAL, MUSTARD, CREAM][i])


## A small round thing, such as a flower.
func lump(at: Vector3, size: Vector3, tint: Color) -> void:
	_stamp(_mold("lump", func(kit: RoundKit) -> void:
		var rows: Array[PackedVector3Array] = []
		for step: Vector2 in [Vector2(0.48, -0.24), Vector2(0.4, 0.3), Vector2(0.0, 0.5)] as Array[Vector2]:
			var row := PackedVector3Array()
			for i: int in 6:
				row.append(Vector3(cos(TAU * i / 6.0) * step.x, step.y, -sin(TAU * i / 6.0) * step.x))
			rows.append(row)
		kit.skin(rows, [Color.WHITE])), pose(at) * Transform3D(Basis.from_scale(size), Vector3.ZERO), tint)


## A flat face that looks along +Z, with its middle at `at`.
func pane(at: Vector3, wide: float, high: float, tint: Color, kind: int = MATTE, soft: float = 0.03) -> void:
	var size := Vector2(snappedf(wide, 0.01), snappedf(high, 0.01))
	_stamp(_mold("pane%s/%s" % [size, soft], func(kit: RoundKit) -> void:
		_lidded(kit, [_four(size.x, size.y, -soft), _four(size.x - soft * 2.0, size.y - soft * 2.0, 0.0)])), pose(at, Vector3(90, 0, 0)), tint, kind)


func door(at: Vector3, tint: Color, wide: float = 1.2) -> void:
	pane(at + Vector3(0, 1.0, 0.02), wide * 0.98, 2.0, tint)
	for i: int in 3:
		pane(at + Vector3(0, 0.42 + i * 0.57, 0.06), wide * 0.74, 0.44, tint.lightened(0.13), MATTE, 0.045)
	ball(Vector3.ONE * 0.13, MUSTARD, at + Vector3(wide * 0.33, 0.95, 0.1), Vector3.ZERO, 8)
	brick(at + Vector3(0, 0, 0.3), CREAM, 0.0, Vector3(wide + 0.3, 0.13, 0.5), false)
	brick(at + Vector3(0, 2.0, 0.02), CREAM, 0.0, Vector3(wide + 0.36, 0.3, 0.34), true)


# --- Buildings -----------------------------------------------------------------------

## A house whose front looks along +Z, with its front left foot at `at`. Its gable climbs in steps of whole bricks.
## `seen` is the side of the roof the camera is on.
func house(at: Vector3, wide: float, deep: float, rows: int, tint: Color, roof: Color, holes: Array[Rect2], sides: Array[Rect2] = [], band: Color = CREAM, seen: float = 1.0) -> void:
	wall(pose(at), wide, rows, tint, holes, band, 5)
	if seen > 0.0:
		wall(pose(at + Vector3(wide, 0, 0), Vector3(0, 90, 0)), deep, rows, tint.darkened(0.05), sides, band, 5)
	var top: float = at.y + rows * HIGH
	var steps: int = roundi(wide / LONG)
	var lines: int = maxi(1, roundi(deep / LONG))
	var each: float = deep / lines
	for s: int in steps:
		var half: float = wide * 0.5 - s * LONG * 0.5
		var y: float = top + s * HIGH
		var mid: float = at.x + wide * 0.5
		var hue: Color = roof if s % 2 == 0 else roof.lightened(0.09)
		for side: float in [-1.0, 1.0]:
			var ridge: bool = half < LONG * 0.6
			if ridge and side < 0.0:
				continue
			var x: float = mid if ridge else mid + side * (half - DEEP * 0.5 + 0.05)
			# The slope that nobody sees only needs its end by the gable.
			for n: int in (lines if ridge or side == seen else 1):
				brick(Vector3(x, y, at.z + 0.06 - (n + 0.5) * each), shade(hue, n + s * 5, s + int(side), 0.07), 90.0, Vector3(each, HIGH, 0.8 if ridge else DEEP + 0.1), ridge or side == seen, Vector3.ZERO, true)
		if half > DEEP + 0.05:
			wall(pose(Vector3(mid - half + DEEP, y, at.z)), half * 2.0 - DEEP * 2.0, 1, tint)


## A round tower: `rows` of bricks in a ring and a stepped cap. Only the side the camera sees is drawn.
func tower(at: Vector3, wide: float, rows: int, tint: Color, roof: Color, from: float = -58.0, to: float = 148.0) -> void:
	var stones: int = 14
	var each: float = TAU * wide / stones
	can(wide - 0.1, wide - 0.1, rows * HIGH, MORTAR, at, Vector3.ZERO, 20, 0.0)
	for row: int in rows:
		for n: int in stones:
			var way: float = 360.0 * (n + 0.5 * (row % 2)) / stones
			if wrapf(way, -180.0, 180.0) < from or wrapf(way, -180.0, 180.0) > to:
				continue
			var way_out := Vector3(sin(deg_to_rad(way)), 0, cos(deg_to_rad(way)))
			_stamp(_mold("front%.2f/%.2f" % [snappedf(each, 0.01), HIGH], _front.bind(each - GAP, HIGH - GAP)),
				pose(at + way_out * wide + Vector3.UP * (row + 0.5) * HIGH) * Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(way), 0)) * Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3.ZERO),
				shade(CREAM if row % 5 == 4 else tint, n + row * 17, row))
	_cap(at + Vector3.UP * rows * HIGH, wide + 0.12, roof)


## A roof of brick rings, each smaller than the one below.
func _cap(at: Vector3, ring_wide: float, roof: Color) -> void:
	var y: float = at.y
	var step: int = 0
	while ring_wide > 0.35:
		var count: int = maxi(5, roundi(TAU * ring_wide / 0.8))
		can(ring_wide - 0.12, ring_wide - 0.12, HIGH * 0.92, roof.darkened(0.2), Vector3(at.x, y, at.z), Vector3.ZERO, 16, 0.0)
		for n: int in count:
			var way: float = TAU * (n + 0.5 * (step % 2)) / count
			if ring_wide > 0.8 and cos(way - PI * 0.25) < -0.45:
				continue
			var long: float = snappedf(TAU * ring_wide / count, 0.01)
			brick(Vector3(at.x, y, at.z) + Vector3(sin(way), 0, cos(way)) * (ring_wide - 0.16), shade(roof, n, step, 0.08), rad_to_deg(way), Vector3(long, HIGH, 0.4), true, Vector3.ZERO, true)
		y += HIGH
		ring_wide -= 0.34
		step += 1
	can(0.1, 0.07, 0.6, CREAM, Vector3(at.x, y - 0.1, at.z), Vector3.ZERO, 8)
	ball(Vector3.ONE * 0.34, MUSTARD, Vector3(at.x, y + 0.6, at.z), Vector3.ZERO, 10)


## A tree of bricks: each ring is turned a little from the one below.
func tree(at: Vector3, size: float = 1.0, leaf_tint: Color = SAGE) -> void:
	var unit := Vector3(LONG, HIGH, DEEP) * size
	for i: int in 2:
		brick(at + Vector3.UP * i * 0.34 * size, Color("#9a6248"), i * 40.0, Vector3(0.36, 0.34, 0.34) * size, false)
	var y: float = 0.62 * size
	for ring_no: int in 4:
		var out: float = [0.36, 0.46, 0.33, 0.0][ring_no] * size
		for n: int in (1 if out == 0.0 else 4):
			var way: float = 90.0 * n + ring_no * 24.0
			var spot := Vector3(sin(deg_to_rad(way)), 0, cos(deg_to_rad(way))) * out
			brick(at + Vector3.UP * y + spot, shade(leaf_tint.lightened(ring_no * 0.05), n + roundi(at.x), ring_no, 0.08), way, unit, ring_no == 3, Vector3.ZERO, true)
		y += unit.y * 0.97


func lamp(at: Vector3) -> void:
	brick(at, PLUM, 45.0, Vector3(0.5, 0.18, 0.5), false)
	for i: int in 5:
		brick(at + Vector3.UP * (0.17 + i * 0.29), CREAM if i % 2 else CORAL, i * 14.0, Vector3(0.27, 0.29, 0.25), false)
	ball(Vector3(0.42, 0.46, 0.42), LIT, at + Vector3.UP * 1.83, Vector3.ZERO, 10, GLOW)
	brick(at + Vector3.UP * 2.02, PLUM, 60.0, Vector3(0.46, 0.16, 0.42), true)


func bench(at: Vector3, turn: float, tint: Color) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, turn, 0))
	for x: float in [-0.5, 0.5]:
		brick(Vector3(x, 0, 0), PLUM, 90.0, Vector3(0.4, 0.3, 0.26), false)
	brick(Vector3(0, 0.29, 0), tint, 0.0, Vector3(1.5, 0.16, 0.5), false)
	brick(Vector3(0, 0.43, -0.2), tint.lightened(0.08), 0.0, Vector3(1.5, 0.36, 0.17), true)
	frame = was


## Small flags on a line between two houses.
func flags(from: Vector3, to: Vector3, dip: float = 0.5) -> void:
	var path: Array[Vector3] = []
	for i: int in 9:
		var bit: float = i / 8.0
		path.append(from.lerp(to, bit) + Vector3.DOWN * sin(bit * PI) * dip)
	tube(path, 0.018, CREAM, 4)
	var turn: float = rad_to_deg(atan2(-(to - from).z, (to - from).x))
	for i: int in 8:
		var mid: Vector3 = (path[i] + path[i + 1]) * 0.5
		brick(mid + Vector3.DOWN * 0.3, [CORAL, CREAM, SAGE, MUSTARD, BLUE][i % 5], turn, Vector3(0.27, 0.28, 0.07), false)


## The kiln: a round-topped oven with a fire in its mouth, looking along +Z.
func kiln(at: Vector3) -> void:
	const WIDE: float = 1.75
	can(WIDE - 0.12, WIDE - 0.12, 0.8, MORTAR, at, Vector3.ZERO, 20, 0.0)
	ball(Vector3(WIDE * 2 - 0.3, 3.5, WIDE * 2 - 0.3), MORTAR, at + Vector3.UP * 0.75, Vector3.ZERO, 16)
	for row: int in 7:
		var up: float = row * 0.36
		var lean: float = 0.0 if row < 2 else (row - 1.5) * 15.5
		var out: float = WIDE if row < 2 else WIDE * cos(deg_to_rad(lean))
		var y: float = up if row < 2 else 0.72 + sin(deg_to_rad(lean)) * WIDE - 0.18
		var count: int = maxi(4, roundi(TAU * out / 0.72))
		for n: int in count:
			var way: float = wrapf(360.0 * (n + 0.5 * (row % 2)) / count, -180.0, 180.0)
			if way < -62.0 or way > 150.0 or (row < 4 and absf(way) < 20.0):
				continue
			var spot := at + Vector3(sin(deg_to_rad(way)) * out, y, cos(deg_to_rad(way)) * out)
			var long: float = snappedf(TAU * out / count, 0.02)
			var body := Basis.from_euler(Vector3(0, deg_to_rad(way), 0)) * Basis.from_euler(Vector3(deg_to_rad(90.0 - lean), 0, 0))
			_stamp(_mold("front%.2f/%.2f" % [long, 0.42], _front.bind(long - GAP, 0.42 - GAP)), Transform3D(body, spot + Vector3.UP * 0.18), shade(CLAY if row % 3 else CORAL, n + row * 11, row, 0.12))
	can(0.42, 0.36, 0.9, CLAY.darkened(0.12), at + Vector3.UP * 2.35, Vector3.ZERO, 12)
	for n: int in 6:
		var way: float = TAU * n / 6.0
		brick(at + Vector3(sin(way) * 0.34, 3.1, cos(way) * 0.34), CREAM, rad_to_deg(way), Vector3(0.36, 0.26, 0.24), true)
	# The mouth: a dark hood, embers and an arch.
	box(Vector3(1.3, 1.3, 0.5), INK, at + Vector3(0, 0.65, WIDE - 0.32), Vector3.ZERO, 0.1)
	box(Vector3(1.0, 0.06, 0.95), Color("#ff9a45"), at + Vector3(0, 0.55, WIDE - 0.045), Vector3(90, 0, 0), 0.38, 0.01, GLOW)
	box(Vector3(0.62, 0.06, 0.55), Color("#ffe08a"), at + Vector3(0, 0.4, WIDE - 0.02), Vector3(90, 0, 0), 0.26, 0.01, GLOW)
	for x: float in [-0.68, 0.68]:
		for i: int in 2:
			brick(at + Vector3(x, i * 0.36, WIDE - 0.02), CREAM if i else MUSTARD, 0.0, Vector3(0.34, 0.36, 0.42), false)
	arch(at + Vector3(0, 0.72, WIDE - 0.08), 1.02, MUSTARD, CREAM, 0.34, 7)


## Bricks set out to dry on a rack.
func rack(at: Vector3, turn: float = 0.0) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, turn, 0))
	for level: int in 2:
		var y: float = 0.22 + level * 0.52
		brick(Vector3(0, y - 0.035, 0), Color("#a87352"), 0.0, Vector3(1.9, 0.07, 0.56), false)
		for n: int in 4:
			brick(Vector3(-0.68 + n * 0.45, y + 0.035, 0), shade(CLAY.lightened(0.12), n, level), 90.0, Vector3(0.46, 0.23, 0.28), true)
	for x: float in [-0.9, 0.9]:
		brick(Vector3(x, 0, 0), Color("#8a5a42"), 0.0, Vector3(0.11, 0.98, 0.5), false)
	frame = was


## A raised water channel along +X from `at`, `long` m, with its water moving toward its end.
func channel(at: Vector3, long: float) -> void:
	var count: int = roundi(long / LONG)
	var each: float = long / count
	for z: float in [-0.68, 0.68]:
		for n: int in count:
			brick(at + Vector3((n + 0.5) * each, 0, z), shade(BLUE, n, int(z * 3)), 0.0, Vector3(each, 0.34, 0.36), false)
			brick(at + Vector3((n + 0.5) * each, 0.33, z), shade(CREAM, n, int(z * 5), 0.06), 0.0, Vector3(each, 0.22, 0.42), true)
	box(Vector3(long, 0.3, 1.1), WATER, at + Vector3(long * 0.5, 0.27, 0), Vector3.ZERO, 0.01, 0.01, GLASS)
	for n: int in count:
		wave(pose(at + Vector3((n + 0.5) * each, 0.415, -0.25 + 0.25 * (n % 3))), each * 0.42, WATER.lightened(0.55), 0.022, 0.05)


## The brick mouth where a channel dives under the paving, looking along `side` X.
func mouth(at: Vector3, side: float) -> void:
	for z: float in [-0.68, 0.68]:
		brick(at + Vector3(0, 0, z), CORAL, 90.0, Vector3(0.44, 0.66, 0.4), false)
	brick(at + Vector3(0, 0.64, 0), CORAL.lightened(0.08), 90.0, Vector3(1.84, 0.26, 0.44), true)
	box(Vector3(0.1, 0.6, 1.0), INK, at + Vector3(-side * 0.1, 0.3, 0))


## The tower Hod is still building: a ring of bricks that is higher at the back than in front.
## The town's own tower (slice 1016), `standing` bricks high. Row by row, so every brick someone lays can be seen.
const TOWER_WIDE: float = 1.6


## Where the `nth` brick of the tower goes, and its turn in degrees: [spot, turn].
static func tower_spot(nth: int, in_a_row: int) -> Array:
	var row: int = nth / in_a_row
	var way: float = 360.0 * (nth % in_a_row + 0.5 * (row % 2)) / in_a_row
	return [Vector3(sin(deg_to_rad(way)), 0, cos(deg_to_rad(way))) * TOWER_WIDE + Vector3.UP * row * HIGH, way]


static func tower_tint(nth: int, in_a_row: int) -> Color:
	var row: int = nth / in_a_row
	if row < 2:
		return shade(CLAY, nth, row, 0.08)
	# Two stripes go round: coral moves over by one brick in every row.
	return shade(CORAL if posmod(nth % in_a_row - row, in_a_row / 2) == 0 else CREAM, nth * 5, row, 0.07)


func town_tower(standing: int, in_a_row: int, rows: int) -> void:
	var size := Vector3(snappedf(TAU * TOWER_WIDE / in_a_row, 0.01), HIGH, DEEP)
	for nth: int in standing:
		var spot: Array = tower_spot(nth, in_a_row)
		brick(spot[0], tower_tint(nth, in_a_row), spot[1], size, nth + in_a_row >= standing)
	var full: int = standing / in_a_row
	var done: bool = full >= rows
	can(TOWER_WIDE - 0.12, TOWER_WIDE - 0.12, maxf(full - 1.4, 0.08) * HIGH, CLAY.lightened(0.12), Vector3.ZERO, Vector3.ZERO, 16, 0.0)
	var was: Transform3D = frame
	# The door and the windows go in once the wall round them stands.
	for hole: Array in [[6, 24.0, 0.0], [8, 66.0, 1.9], [11, 18.0, 3.1]]:
		if full < hole[0]:
			continue
		frame = was * pose(Vector3.ZERO, Vector3(0, hole[1], 0)) * pose(Vector3(0, hole[2], TOWER_WIDE + DEEP * 0.5 + (0.05 if hole[2] == 0.0 else -0.02)))
		if hole[2] == 0.0:
			box(Vector3(1.24, 2.0, 0.3), CREAM.darkened(0.12), Vector3(0, 1.0, -0.14), Vector3.ZERO, 0.02)
		if hole[2] == 0.0:
			door(Vector3.ZERO, BLUE)
		else:
			window(Vector3.ZERO, 0.62, 0.72, BLUE)
	frame = was
	if done:
		_cap(Vector3.UP * rows * HIGH, TOWER_WIDE + 0.14, CORAL)
	else:
		_ladder(full * HIGH + 0.55)


## Leans on the side that the camera sees.
func _ladder(high: float) -> void:
	var was: Transform3D = frame
	frame = was * pose(Vector3.ZERO, Vector3(0, 112, 0)) * pose(Vector3(0, 0, TOWER_WIDE + 0.62), Vector3(-rad_to_deg(atan2(0.34, high)), 0, 0))
	for x: float in [-0.24, 0.24]:
		box(Vector3(0.07, high, 0.07), MUSTARD.darkened(0.2), Vector3(x, high * 0.5, 0), Vector3.ZERO, 0.02)
	for n: int in floori(high / 0.3):
		box(Vector3(0.46, 0.055, 0.06), MUSTARD, Vector3(0, 0.2 + n * 0.3, 0.01), Vector3.ZERO, 0.02)
	frame = was


## A round bed with a tree, two rows high.
func round_bed(at: Vector3) -> void:
	for row: int in 2:
		for n: int in 12:
			var way: float = 30.0 * (n + 0.5 * row)
			brick(at + Vector3(sin(deg_to_rad(way)), 0, cos(deg_to_rad(way))) * 1.42 + Vector3.UP * row * 0.3,
				shade(MUSTARD if row else CREAM, n, row, 0.07), way, Vector3(0.76, 0.3, 0.42), row == 1)
	can(1.25, 1.25, 0.5, SAGE.darkened(0.08), at, Vector3.ZERO, 16, 0.0)
	tree(at + Vector3.UP * 0.48, 0.8, Color("#e7a2a0"))
	for n: int in 7:
		var spot := at + Vector3(cos(n * 0.9), 0, sin(n * 0.9)) * 0.92 + Vector3.UP * 0.55
		lump(spot, Vector3(0.42, 0.34, 0.4), shade(LEAF, n, 4))
		lump(spot + Vector3(0.04, 0.17, 0.08), Vector3.ONE * 0.15, [CORAL, MUSTARD, CREAM][n % 3])


## Bricks stacked for the next row.
func stack(at: Vector3, tint: Color, turn: float = 0.0) -> void:
	var was: Transform3D = frame
	frame = was * pose(at, Vector3(0, turn, 0))
	for row: int in 3:
		for n: int in 3 - row:
			brick(Vector3((n - (2 - row) * 0.5) * 0.36, row * 0.25, 0), shade(tint, n, row), 90.0, Vector3(0.62, 0.26, 0.34), n == 2 - row)
	frame = was


## An open crate for bricks, 2.1 m long and 1.1 m deep. Its cream front board is free for a sign.
func crate(at: Vector3) -> void:
	var wood := Color("#c99a63")
	box(Vector3(2.1, 0.1, 1.06), wood.darkened(0.25), at + Vector3.UP * 0.05, Vector3.ZERO, 0.02)
	for z: float in [-0.515, 0.515]:
		box(Vector3(2.1, 0.38, 0.07), CREAM if z > 0 else wood, at + Vector3(0, 0.25, z), Vector3.ZERO, 0.03)
	for x: float in [-1.04, 1.04]:
		box(Vector3(0.07, 0.38, 1.06), wood.darkened(0.08), at + Vector3(x, 0.25, 0), Vector3.ZERO, 0.03)
		for z: float in [-0.5, 0.5]:
			box(Vector3(0.14, 0.5, 0.14), wood.darkened(0.16), at + Vector3(x, 0.27, z), Vector3.ZERO, 0.045)


## The second brick press: two posts on a brick base, a beam with a sign, and a tray for the new brick.
func press(at: Vector3) -> void:
	for n: int in 2:
		brick(at + Vector3(n * 0.76 - 0.38, 0, 0), shade(CORAL, n, 4), 0.0, Vector3(0.76, 0.42, 1.0), false)
	box(Vector3(1.0, 0.1, 0.72), PLUM, at + Vector3.UP * 0.46, Vector3.ZERO, 0.05)
	box(Vector3(0.7, 0.08, 0.5), DUSK, at + Vector3(-0.35, 0.44, 0.62), Vector3.ZERO, 0.05)
	for x: float in [-0.6, 0.6]:
		can(0.13, 0.11, 1.15, SAGE, at + Vector3(x, 0.4, 0), Vector3.ZERO, 14)
		can(0.17, 0.17, 0.1, MUSTARD, at + Vector3(x, 0.42, 0), Vector3.ZERO, 14)
		ball(Vector3(0.24, 0.2, 0.24), MUSTARD, at + Vector3(x, 1.9, 0), Vector3.ZERO, 12)
	box(Vector3(1.5, 0.36, 0.44), SAGE.darkened(0.08), at + Vector3.UP * 1.69, Vector3.ZERO, 0.1)
	box(Vector3(1.3, 0.25, 0.05), CREAM, at + Vector3(0, 1.69, 0.22), Vector3.ZERO, 0.05)


## The part of the press that goes up and down, from the middle of its plate.
func press_plate() -> void:
	box(Vector3(0.9, 0.16, 0.6), PLUM.lightened(0.14), Vector3.ZERO, Vector3.ZERO, 0.06)
	can(0.1, 0.1, 1.05, MUSTARD.darkened(0.1), Vector3.UP * 0.05, Vector3.ZERO, 12)
	ring(0.36, 0.06, CORAL, Vector3.UP * 1.08, Vector3.ZERO, 20)
	for turn: float in [0.0, 60.0, 120.0]:
		box(Vector3(0.7, 0.05, 0.07), CORAL.darkened(0.1), Vector3.UP * 1.08, Vector3(0, turn, 0), 0.03)
	ball(Vector3(0.2, 0.14, 0.2), CREAM, Vector3.UP * 1.1, Vector3.ZERO, 12)


## Dado's pictures, one for each opening, flat on a brick's front: 0.72 m wide and 0.46 m high around the middle.
func picture(nth: int) -> void:
	var ground: Color = [Color("#cfe3c4"), Color("#bfe0ee"), Color("#8fc9d6"), Color("#5a5288"), Color("#f4cdbf"), Color("#47517e")][nth]
	box(Vector3(0.68, 0.46, 0.02), ground, Vector3.ZERO, Vector3.ZERO, 0.07)
	match nth:
		0:
			_spot(Vector2(0, -0.13), Vector2(0.035, 0.2), LEAF)
			for side: float in [-1.0, 1.0]:
				_spot(Vector2(side * 0.08, -0.12), Vector2(0.16, 0.07), LEAF, side * 28)
			for n: int in 6:
				_spot(Vector2.from_angle(TAU * n / 6.0) * 0.095 + Vector2(0, 0.05), Vector2(0.125, 0.125), CORAL)
			_spot(Vector2(0, 0.05), Vector2(0.11, 0.11), MUSTARD, 0.0, 2)
		1:
			for n: int in 10:
				var way: float = TAU * n / 10.0
				_spot(Vector2.from_angle(way) * 0.155, Vector2(0.11, 0.045), MUSTARD, rad_to_deg(way))
			_spot(Vector2.ZERO, Vector2(0.22, 0.22), Color("#ffd05c"), 0.0, 1)
			for x: float in [-0.045, 0.045]:
				_spot(Vector2(x, 0.02), Vector2(0.025, 0.035), INK, 0.0, 2)
			_spot(Vector2(0, -0.035), Vector2(0.07, 0.022), CORAL.darkened(0.15), 0.0, 2)
		2:
			for side: float in [-1.0, 1.0]:
				_spot(Vector2(0.17, side * 0.055), Vector2(0.15, 0.085), CORAL, side * 38)
			_spot(Vector2(-0.03, 0), Vector2(0.32, 0.2), Color("#f09a5e"), 0.0, 1)
			_spot(Vector2(0.02, 0), Vector2(0.04, 0.15), CREAM, 0.0, 2)
			_spot(Vector2(-0.12, 0.03), Vector2(0.04, 0.045), INK, 0.0, 2)
			for bubble: Vector3 in [Vector3(-0.24, 0.06, 0.04), Vector3(-0.27, 0.13, 0.055)]:
				_spot(Vector2(bubble.x, bubble.y), Vector2.ONE * bubble.z, CREAM)
		3:
			for n: int in 5:
				var way: float = TAU * n / 5.0 + PI * 0.5
				_spot(Vector2.from_angle(way) * 0.085, Vector2(0.2, 0.09), Color("#ffd873"), rad_to_deg(way))
			_spot(Vector2.ZERO, Vector2(0.15, 0.15), Color("#ffd873"), 0.0, 1)
			for dot: Vector2 in [Vector2(-0.26, 0.13), Vector2(0.25, 0.1), Vector2(-0.22, -0.13), Vector2(0.27, -0.12)]:
				_spot(dot, Vector2(0.035, 0.035), CREAM)
		4:
			for side: float in [-1.0, 1.0]:
				_spot(Vector2(side * 0.06, 0.045), Vector2(0.155, 0.155), Color("#d9586a"))
				_spot(Vector2(side * 0.048, -0.045), Vector2(0.13, 0.215), Color("#d9586a"), side * -42)
			_spot(Vector2(-0.075, 0.075), Vector2(0.05, 0.035), CREAM, 30.0, 2)
		5:
			_spot(Vector2(-0.02, 0), Vector2(0.3, 0.3), Color("#ffe9a8"))
			_spot(Vector2(0.065, 0.045), Vector2(0.24, 0.24), ground, 0.0, 1)
			for dot: Vector2 in [Vector2(0.24, 0.13), Vector2(0.13, -0.02), Vector2(0.25, -0.12), Vector2(-0.26, 0.12)]:
				_spot(dot, Vector2(0.035, 0.035), CREAM, 0.0, 2)


## A flat dab of paint. A higher `coat` lies over a lower one.
func _spot(at: Vector2, size: Vector2, tint: Color, turn: float = 0.0, coat: int = 0) -> void:
	ball(Vector3(size.x, size.y, 0.018), tint, Vector3(at.x, at.y, 0.009 + coat * 0.007), Vector3(0, 0, turn), 10)


## The sun over the town: glazed bricks laid in rows inside a circle, and rays round it. It looks along +Z.
func sun(at: Vector3, wide: float) -> void:
	for row: int in range(-5, 6):
		var y: float = row * 0.3
		if absf(y) > wide:
			continue
		var half: float = sqrt(wide * wide - y * y)
		var count: int = maxi(1, roundi(half * 2.0 / 0.6))
		for n: int in count:
			var long: float = half * 2.0 / count
			var near: float = Vector2((n + 0.5) * long - half, y).length() / wide
			pane(at + Vector3((n + 0.5) * long - half, y, 0.12), long - 0.035, 0.265, Color("#ffe79a").lerp(Color("#f7a545"), clampf(near, 0.0, 1.0)), GLOW, 0.045)
	for n: int in 12:
		var way: float = TAU * n / 12.0
		var out := Vector3(cos(way), sin(way), 0)
		var long: float = 0.62 if n % 2 else 0.42
		_stamp(_mold("block%s" % Vector3(0.26, long, 0.2), _block.bind(Vector3(0.26, long, 0.2), 0.05)),
			Transform3D(Basis(Vector3.BACK, way - PI * 0.5), at + out * (wide + 0.16)), MUSTARD if n % 2 else CORAL)


# --- Ground --------------------------------------------------------------------------

## Paving bricks over one cell whose lower corner is `at`: pairs that turn from cell to cell.
func pavers(at: Vector3, cell: Vector2i, tint: Color, edge: Color) -> void:
	for n: int in 8:
		var block: int = (n / 2) % 4
		var across: bool = (block % 2 + block / 2) % 2 == 0
		var spot := Vector3(block % 2 + 0.5, 0.0, block / 2 + 0.5)
		var off: float = -0.25 if n % 2 == 0 else 0.25
		spot += Vector3(0, 0, off) if across else Vector3(off, 0, 0)
		var lift: float = 0.004 * posmod(hash(Vector3i(cell.x, cell.y, n)), 5)
		var hue: Color = edge if posmod(hash(Vector3i(cell.y, n, cell.x)), 7) == 0 else tint
		_stamp(_mold("paver", _paver), pose(at + spot + Vector3.UP * (lift - 0.03), Vector3(0, 0.0 if across else 90.0, 0)), shade(hue, cell.x * 8 + n, cell.y, 0.09))


## The mortar the paving lies in: one flat strip of `cells` cells from the lower corner `at`.
func bed(at: Vector3, cells: int) -> void:
	var back: Vector3 = at + Vector3.UP * 0.006
	var wide := Vector3(cells * WalkArea.CELL_M, 0, 0)
	skin([PackedVector3Array([back, back + wide]), PackedVector3Array([back + Vector3(0, 0, WalkArea.CELL_M), back + wide + Vector3(0, 0, WalkArea.CELL_M)])] as Array[PackedVector3Array],
		[MORTAR.lerp(CLAY, 0.4)], false, MATTE, false, true, false, true)


static func _paver(kit: RoundKit) -> void:
	const SOFT: float = 0.035
	var rows: Array[PackedVector3Array] = []
	rows.append(_four(0.982, 0.482, 0.02))
	rows.append(_four(0.982 - SOFT * 2.0, 0.482 - SOFT * 2.0, 0.05))
	_lidded(kit, rows)


# --- Gate, loose bricks and Hod --------------------------------------------------------

## A gate in a wall that looks along +Z, its middle at `at`. Behind it the passage is dark and has one lamp.
func gate(at: Vector3, wide: float, high: float, lamp: int = GLOW) -> void:
	# Round like the arch, and its lower corners are under the floor.
	box(Vector3(wide, 0.2, high + wide * 0.4 + 0.6), INK, at + Vector3(0, (high + wide * 0.4 - 0.6) * 0.5, -0.5), Vector3(90, 0, 0), wide * 0.48, 0.01)
	for i: int in 3:
		var bit: float = wide * (0.8 - i * 0.2)
		box(Vector3(bit, 0.04, high + wide * 0.36 - i * 0.28), PLUM.lerp(LIT, i * 0.16), at + Vector3(0, (high + wide * 0.36 - i * 0.28) * 0.5, -0.38 + i * 0.03), Vector3(90, 0, 0), bit * 0.48, 0.01)
	ball(Vector3(0.22, 0.26, 0.2), LIT, at + Vector3(0, high + 0.1, -0.2), Vector3.ZERO, 8, lamp)
	var rows: int = roundi(high / 0.36)
	for x: float in [-0.5, 0.5]:
		for i: int in rows:
			brick(at + Vector3(x * (wide + 0.4), i * high / rows, 0), [CREAM, CORAL, CREAM, MUSTARD][i % 4], 0.0, Vector3(0.52, high / rows, 0.62), false)
	arch(at + Vector3(0, high, 0.05), wide, CORAL, CREAM, 0.42, 9)
	brick(at + Vector3(0, 0, 0.28), CLAY, 0.0, Vector3(wide, 0.07, 0.6), false)


## Loose bricks to pick up, or the crumbs they leave.
static func loose(kit: RoundKit, row: Dictionary, gone: bool) -> void:
	var art := HairbreadthArt.new()
	var tint: Color = row.tint
	if gone:
		for i: int in 4:
			art.brick(Vector3(cos(i * 2.2) * 0.3, 0, sin(i * 2.2) * 0.24), shade(tint, i, 2), i * 50.0, Vector3(0.14, 0.08, 0.11), false)
	else:
		var size := Vector3(0.62, 0.3, 0.32)
		art.brick(Vector3(-0.2, 0, 0.14), tint, 12.0, size)
		art.brick(Vector3(0.24, 0, -0.2), shade(tint, 3, 1), 78.0, size)
		if int(row.count) > 2:
			art.brick(Vector3(0.36, 0, 0.36), tint.lightened(0.08), -30.0, size)
		art.brick(Vector3(0.02, 0.33, -0.02), tint.lightened(0.12), -24.0, size, true, Vector3(0, 0, 5))
	art.give_to(kit)


## Hod, looking along +Z: two bricks and a small one for each hand and foot. The wave on his head is his hair.
static func person(kit: RoundKit, who: String) -> void:
	var art := HairbreadthArt.new()
	art.call("_" + who)
	art.give_to(kit)


## Two eyes with a light in them, cheeks, brows and a smile on the front of a head at `at`.
func _looks(at: Vector3, apart: float, brow: Color, tilt: float = 0.0, size: float = 1.0) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector3(side * apart, 0, 0)
		ball(Vector3(0.15, 0.2, 0.08) * size, INK, eye, Vector3.ZERO, 12)
		ball(Vector3(0.055, 0.065, 0.03) * size, Color.WHITE, eye + Vector3(0.03, 0.04, 0.035) * size, Vector3.ZERO, 8)
		ball(Vector3(0.03, 0.03, 0.02) * size, Color.WHITE, eye + Vector3(-0.03, -0.04, 0.037) * size, Vector3.ZERO, 6)
		ball(Vector3(0.16, 0.09, 0.03) * size, CORAL.lerp(Color("#ff6f6f"), 0.4), at + Vector3(side * apart * 1.62, -0.12 * size, -0.005), Vector3.ZERO, 8)
		tube(curve([eye + Vector3(-0.07, 0.145 - side * tilt, 0.005) * size, eye + Vector3(0, 0.17, 0.012) * size, eye + Vector3(0.07, 0.145 + side * tilt, 0.005) * size] as Array[Vector3], 3), 0.014 * size, brow, 5)
	tube(curve([at + Vector3(-0.075, -0.12, 0.006) * size, at + Vector3(0, -0.155, 0.015) * size, at + Vector3(0.075, -0.12, 0.006) * size] as Array[Vector3], 4), 0.016 * size, INK, 5)


## Lintel: one tall brick on end, cream, with a flat cap, round glasses and a square in one hand.
func _lintel() -> void:
	var body := CREAM.darkened(0.05)
	for x: float in [-0.14, 0.14]:
		box(Vector3(0.21, 0.18, 0.32), PLUM, Vector3(x, 0.09, 0.05), Vector3.ZERO, 0.09, 0.06)
		box(Vector3(0.16, 0.24, 0.18), BLUE.darkened(0.25), Vector3(x, 0.27, 0), Vector3.ZERO, 0.06, 0.04)
	# A blue work coat with a pocket and two buttons.
	box(Vector3(0.56, 0.62, 0.42), BLUE, Vector3(0, 0.67, 0), Vector3.ZERO, 0.13, 0.09)
	box(Vector3(0.2, 0.05, 0.2), body.lightened(0.2), Vector3(0, 0.88, 0.2), Vector3(90, 0, 0), 0.05, 0.02)
	box(Vector3(0.17, 0.05, 0.16), BLUE.darkened(0.16), Vector3(0.15, 0.6, 0.205), Vector3(90, 0, 0), 0.04, 0.02)
	box(Vector3(0.035, 0.2, 0.035), MUSTARD, Vector3(0.17, 0.72, 0.235), Vector3(0, 0, -8), 0.01)
	for y: float in [0.56, 0.7]:
		ball(Vector3(0.06, 0.06, 0.03), CREAM, Vector3(-0.04, y, 0.225), Vector3.ZERO, 8)
	# The head is a brick on end.
	box(Vector3(0.6, 0.78, 0.54), body, Vector3(0, 1.37, 0.01), Vector3.ZERO, 0.22, 0.18)
	_looks(Vector3(0, 1.34, 0.275), 0.145, PLUM, 0.03, 0.9)
	for x: float in [-0.145, 0.145]:
		var ring: Array[Vector3] = []
		for n: int in 13:
			ring.append(Vector3(x + cos(TAU * n / 12.0) * 0.12, 1.34 + sin(TAU * n / 12.0) * 0.125, 0.315))
		tube(PackedVector3Array(ring), 0.014, MUSTARD.darkened(0.15), 5)
	tube(PackedVector3Array([Vector3(-0.03, 1.35, 0.322), Vector3(0.03, 1.35, 0.322)]), 0.013, MUSTARD.darkened(0.15), 5)
	# A mustache made of the wave on every brick, and a flat cap.
	wave(pose(Vector3(0, 1.185, 0.29), Vector3(90, 0, 0)), 0.3, PLUM.lightened(0.12), 0.06, 0.035)
	box(Vector3(0.66, 0.17, 0.6), DUSK, Vector3(0, 1.79, 0), Vector3(-3, 0, 0), 0.24, 0.08)
	box(Vector3(0.5, 0.06, 0.3), DUSK.darkened(0.12), Vector3(0, 1.735, 0.34), Vector3(9, 0, 0), 0.12, 0.025)
	# One hand is behind the back, and the other holds the square up.
	tube(curve([Vector3(-0.28, 0.86, 0), Vector3(-0.44, 0.7, -0.04), Vector3(-0.34, 0.56, -0.2)] as Array[Vector3], 4), 0.07, BLUE, 8)
	tube(curve([Vector3(0.28, 0.86, 0), Vector3(0.46, 0.76, 0.08), Vector3(0.48, 0.92, 0.26)] as Array[Vector3], 4), 0.07, BLUE, 8)
	box(Vector3(0.17, 0.17, 0.17), body, Vector3(0.48, 0.98, 0.3), Vector3.ZERO, 0.07, 0.06)
	box(Vector3(0.07, 0.62, 0.035), MUSTARD, Vector3(0.48, 1.24, 0.34), Vector3.ZERO, 0.012)
	box(Vector3(0.38, 0.09, 0.055), CLAY, Vector3(0.6, 0.98, 0.34), Vector3.ZERO, 0.02)


## Dado: half a brick, sage, with a leaf green scarf, a paint brush as tall as he is and paint on his face.
func _dado() -> void:
	var skin_tint := SAGE.lightened(0.16)
	for x: float in [-0.13, 0.13]:
		box(Vector3(0.2, 0.17, 0.28), CORAL.darkened(0.1), Vector3(x, 0.085, 0.04), Vector3.ZERO, 0.09, 0.06)
	box(Vector3(0.48, 0.32, 0.38), CREAM, Vector3(0, 0.32, 0), Vector3.ZERO, 0.12, 0.09)
	for blot: Array in [[Vector3(-0.12, 0.33, 0.19), CORAL], [Vector3(0.09, 0.26, 0.19), BLUE], [Vector3(0.13, 0.39, 0.185), MUSTARD]]:
		ball(Vector3(0.1, 0.08, 0.03), blot[1], blot[0], Vector3.ZERO, 8)
	# The head is half a brick, nearly a cube, with a tuft of wave on top.
	box(Vector3(0.62, 0.54, 0.52), skin_tint, Vector3(0, 0.77, 0.01), Vector3.ZERO, 0.22, 0.18)
	_looks(Vector3(0, 0.79, 0.265), 0.15, LEAF.darkened(0.3), -0.02, 1.05)
	ball(Vector3(0.1, 0.07, 0.025), BLUE, Vector3(0.23, 0.93, 0.25), Vector3(0, 20, 20), 8)
	for z: float in [-0.08, 0.08]:
		wave(pose(Vector3(0, 1.025, z)), 0.5, LEAF, 0.1, 0.06)
	# A scarf round the neck.
	tube(curve([Vector3(-0.23, 0.5, 0.1), Vector3(0, 0.47, 0.235), Vector3(0.23, 0.5, 0.1)] as Array[Vector3], 5), 0.055, CORAL, 8)
	box(Vector3(0.12, 0.2, 0.05), CORAL.darkened(0.06), Vector3(0.14, 0.38, 0.23), Vector3(0, 0, 10), 0.03, 0.02)
	# A pot of paint in one hand and the big brush in the other.
	tube(curve([Vector3(-0.24, 0.42, 0), Vector3(-0.36, 0.36, 0.06), Vector3(-0.38, 0.3, 0.15)] as Array[Vector3], 4), 0.06, skin_tint, 8)
	can(0.115, 0.13, 0.19, PLUM.lightened(0.2), Vector3(-0.4, 0.05, 0.2), Vector3.ZERO, 12)
	can(0.115, 0.115, 0.012, CORAL, Vector3(-0.4, 0.235, 0.2), Vector3.ZERO, 12, 0.0)
	tube(curve([Vector3(-0.51, 0.23, 0.2), Vector3(-0.4, 0.36, 0.2), Vector3(-0.29, 0.23, 0.2)] as Array[Vector3], 4), 0.012, INK, 5)
	tube(curve([Vector3(0.24, 0.42, 0), Vector3(0.38, 0.42, 0.05), Vector3(0.42, 0.55, 0.13)] as Array[Vector3], 4), 0.06, skin_tint, 8)
	box(Vector3(0.14, 0.14, 0.14), skin_tint, Vector3(0.43, 0.6, 0.15), Vector3.ZERO, 0.06, 0.05)
	tube(PackedVector3Array([Vector3(0.43, 0.12, 0.17), Vector3(0.44, 1.02, 0.17)]), 0.032, MUSTARD.darkened(0.1), 8)
	box(Vector3(0.2, 0.09, 0.09), DUSK, Vector3(0.44, 1.05, 0.17), Vector3.ZERO, 0.03, 0.02)
	box(Vector3(0.19, 0.2, 0.08), CREAM, Vector3(0.44, 1.18, 0.17), Vector3.ZERO, 0.035, 0.02)
	box(Vector3(0.195, 0.09, 0.085), CORAL, Vector3(0.44, 1.27, 0.17), Vector3.ZERO, 0.04, 0.02)


## Painted flowers on a wall that looks along +Z, the last one only begun.
func flowers() -> void:
	for row: Array in [[0.0, 0.5, CORAL], [0.42, 0.72, CREAM], [0.86, 0.44, BLUE], [1.3, 0.66, CORAL], [1.72, 0.46, Color.TRANSPARENT]]:
		var high: float = row[1]
		var head := Vector3(row[0], high + 0.1, 0.0)
		box(Vector3(0.05, high, 0.02), LEAF, Vector3(row[0], high * 0.5 + 0.1, 0), Vector3.ZERO, 0.0)
		for side: float in [-1.0, 1.0]:
			ball(Vector3(0.2, 0.1, 0.025), LEAF, Vector3(row[0] + side * 0.1, high * 0.4 + side * 0.04, 0), Vector3(0, 0, side * 32), 8)
		if row[2] == Color.TRANSPARENT:
			continue
		for n: int in 5:
			ball(Vector3(0.17, 0.17, 0.03), row[2], head + Vector3(cos(TAU * n / 5.0), sin(TAU * n / 5.0), 0) * 0.12, Vector3.ZERO, 8)
		ball(Vector3(0.13, 0.13, 0.045), CREAM if row[2] == CORAL else CORAL, head + Vector3.BACK * 0.01, Vector3.ZERO, 8)



func _hod() -> void:
	var skin_tint := Color("#eaa07c")
	for x: float in [-0.17, 0.17]:
		box(Vector3(0.23, 0.2, 0.33), PLUM.lightened(0.08), Vector3(x, 0.1, 0.05), Vector3.ZERO, 0.1, 0.06)
		box(Vector3(0.18, 0.16, 0.2), CLAY, Vector3(x, 0.24, 0), Vector3.ZERO, 0.07, 0.04)
	# The body, in an apron.
	box(Vector3(0.66, 0.5, 0.44), CLAY, Vector3(0, 0.55, 0), Vector3.ZERO, 0.13, 0.09)
	box(Vector3(0.5, 0.06, 0.4), SAGE, Vector3(0, 0.53, 0.215), Vector3(90, 0, 0), 0.1, 0.025)
	box(Vector3(0.24, 0.05, 0.13), CREAM, Vector3(0, 0.46, 0.25), Vector3(90, 0, 0), 0.05, 0.02)
	for x: float in [-0.2, 0.2]:
		box(Vector3(0.06, 0.05, 0.2), SAGE, Vector3(x, 0.76, 0.215), Vector3(90, 0, 0), 0.02, 0.02)
	# The head is one big brick with its long side forward.
	box(Vector3(0.86, 0.58, 0.56), skin_tint, Vector3(0, 1.1, 0.01), Vector3.ZERO, 0.24, 0.2)
	for z: float in [-0.1, 0.09]:
		wave(pose(Vector3(0, 1.375, z)), 0.74, Color("#8c4634"), 0.085, 0.055)
	for x: float in [-0.19, 0.19]:
		ball(Vector3(0.15, 0.2, 0.08), INK, Vector3(x, 1.12, 0.285), Vector3.ZERO, 12)
		ball(Vector3(0.055, 0.065, 0.03), Color.WHITE, Vector3(x + 0.03, 1.16, 0.32), Vector3.ZERO, 8)
		ball(Vector3(0.03, 0.03, 0.02), Color.WHITE, Vector3(x - 0.03, 1.08, 0.322), Vector3.ZERO, 6)
		ball(Vector3(0.16, 0.09, 0.03), CORAL.lerp(Color("#ff6f6f"), 0.4), Vector3(x * 1.62, 1.0, 0.28), Vector3.ZERO, 8)
		tube(curve([Vector3(x - 0.07, 1.265, 0.29), Vector3(x, 1.29, 0.297), Vector3(x + 0.07, 1.265, 0.29)] as Array[Vector3], 3), 0.014, Color("#8c4634"), 5)
	tube(curve([Vector3(-0.075, 1.0, 0.291), Vector3(0, 0.965, 0.3), Vector3(0.075, 1.0, 0.291)] as Array[Vector3], 4), 0.016, INK, 5)
	# One hand waves and the other steadies the bricks on his shoulder board.
	tube(curve([Vector3(0.33, 0.68, 0), Vector3(0.5, 0.66, 0.05), Vector3(0.6, 0.86, 0.08)] as Array[Vector3], 4), 0.075, CLAY, 8)
	box(Vector3(0.18, 0.2, 0.17), skin_tint, Vector3(0.62, 0.95, 0.08), Vector3(0, 0, -14), 0.07, 0.06)
	tube(curve([Vector3(-0.33, 0.68, 0), Vector3(-0.5, 0.62, 0.06), Vector3(-0.56, 0.5, 0.2)] as Array[Vector3], 4), 0.075, CLAY, 8)
	box(Vector3(0.18, 0.17, 0.19), skin_tint, Vector3(-0.56, 0.46, 0.25), Vector3.ZERO, 0.07, 0.06)
	brick(Vector3(-0.56, 0.52, 0.27), BLUE, 12.0, Vector3(0.44, 0.2, 0.24))
	brick(Vector3(-0.57, 0.72, 0.27), MUSTARD, -7.0, Vector3(0.44, 0.2, 0.24))
