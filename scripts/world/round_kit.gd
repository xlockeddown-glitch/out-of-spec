class_name RoundKit
extends RefCounted
## Draws rounded props in code. Every shape added goes into one mesh with its colours in the
## vertices, so a whole piece is one node and all of them share four materials.
##
## Shapes stand along +Y. `turn` is in degrees, and `frame` moves everything added after it is set.

const MATTE: int = 0
const GLASS: int = 1
const GLOW: int = 2
## Faceted gems: shaded like glass, with a modest emission so they stay teal in shade.
## The kind is teal only because its emission is; the vertex colours still carry each facet's tone.
const GEM: int = 3
const KINDS: int = 4
## How much brighter than its own colour a glowing part is drawn [PLACEHOLDER].
const GLOW_GAIN: float = 1.25

static var _materials: Array[StandardMaterial3D] = []
static var _made: Dictionary[String, ArrayMesh] = {}

var frame: Transform3D = Transform3D.IDENTITY
## Faces that meet share their points as they are drawn, which is quicker than looking for the shared ones at the end.
## Set it before the first shape. Without it every face has three points of its own until the mesh is made.
var shares: bool = false
## The way to a camera that never turns. When it is set, faces that look away from it are not drawn at all.
var _watched: Vector3 = Vector3.ZERO
var _points: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _normals: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _colors: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray()]
## When points are shared: three for each face, in the order they are drawn.
var _corners: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]


## The mesh called `key`, drawn by `draw(kit)` the first time it is asked for.
static func made(key: String, draw: Callable) -> ArrayMesh:
	if not _made.has(key):
		var kit := RoundKit.new()
		kit.shares = true
		draw.call(kit)
		_made[key] = kit.mesh()
	return _made[key]


## A node showing the mesh called `key`.
static func node(parent: Node3D, node_name: String, key: String, draw: Callable, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = node_name
	out.mesh = made(key, draw)
	out.position = at
	out.rotation_degrees = turn
	parent.add_child(out)
	return out


static func pose(at: Vector3, turn: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn * (PI / 180.0)), at)


## A smooth line through `knots`, with `steps` points from each to the next.
static func curve(knots: Array[Vector3], steps: int = 5) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in knots.size() - 1:
		var before: Vector3 = knots[maxi(i - 1, 0)]
		var after: Vector3 = knots[mini(i + 2, knots.size() - 1)]
		for s: int in steps:
			out.append(knots[i].cubic_interpolate(knots[i + 1], before, after, float(s) / steps))
	out.append(knots[-1])
	return out


func mesh() -> ArrayMesh:
	var out: ArrayMesh = null
	for kind: int in KINDS:
		if (_corners[kind] if shares else _points[kind]).is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points[kind]
		arrays[Mesh.ARRAY_NORMAL] = _normals[kind]
		arrays[Mesh.ARRAY_COLOR] = _colors[kind]
		if not shares:
			var tool := SurfaceTool.new()
			tool.create_from_arrays(arrays)
			tool.index()
			tool.set_material(_material(kind))
			out = tool.commit(out)
			continue
		arrays[Mesh.ARRAY_INDEX] = _corners[kind]
		if out == null:
			out = ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, _material(kind))
	return out


static func _material(kind: int) -> StandardMaterial3D:
	if _materials.is_empty():
		for i: int in KINDS:
			var made_one := StandardMaterial3D.new()
			made_one.vertex_color_use_as_albedo = true
			made_one.vertex_color_is_srgb = true
			made_one.roughness = [TunnelLook.MATTE_ROUGHNESS, 0.18, 1.0, 0.3][i]
			_materials.append(made_one)
		_materials[GLOW].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[GLOW].albedo_color = Color(GLOW_GAIN, GLOW_GAIN, GLOW_GAIN)
		_materials[GEM].emission_enabled = true
		_materials[GEM].emission = Color("#2fb5aa")
		_materials[GEM].emission_energy_multiplier = 0.45
	return _materials[kind]


## A skin over rows of points. `tints` is one colour, or one per row or per column of faces.
## It faces away from its own middle, or towards it with `inside`; `both` shows it from each side.
## `flat` leaves its edges sharp: every face is lit as it lies.
func skin(rows: Array[PackedVector3Array], tints: Array[Color], closed: bool = true, kind: int = MATTE, inside: bool = false, both: bool = false, by_column: bool = false, flat: bool = false) -> void:
	var high: int = rows.size()
	var wide: int = rows[0].size()
	var across: int = wide if closed else wide - 1
	# One flat run of points: a kit draws thousands of faces while a place opens.
	var at := PackedVector3Array()
	for row: PackedVector3Array in rows:
		at.append_array(row)
	var middle := Vector3.ZERO
	for p: Vector3 in at:
		middle += p
	middle /= float(high * wide)
	# A bent tube's own middle can lie outside it, so a closed skin looks out from the middle of each row.
	var hearts := PackedVector3Array()
	for i: int in high if closed else 0:
		var heart := Vector3.ZERO
		for j: int in wide:
			heart += at[i * wide + j]
		hearts.append(heart / wide)
	var ringed: float = 0.0
	var reach: float = 0.0
	var soft := PackedVector3Array()
	soft.resize(high * wide)
	var facing: float = 0.0
	for i: int in high - 1:
		for j: int in across:
			var a: int = i * wide + j
			var b: int = i * wide + (j + 1) % wide
			var pa: Vector3 = at[a]
			var pc: Vector3 = at[b + wide]
			var out: Vector3 = (pc - pa).cross(at[b] - at[a + wide])
			facing += out.dot(pa + pc - middle * 2.0)
			if closed:
				var arm: Vector3 = pa + pc - hearts[i] - hearts[i + 1]
				ringed += out.dot(arm)
				reach += out.length() * arm.length()
			soft[a] += out
			soft[b] += out
			soft[a + wide] += out
			soft[b + wide] += out
	for i: int in high:  # A row drawn in to one point has one normal.
		if closed and at[i * wide].is_equal_approx(at[i * wide + wide / 2]):
			var sum := Vector3.ZERO
			for j: int in wide:
				sum += soft[i * wide + j]
			for j: int in wide:
				soft[i * wide + j] = sum
	if absf(ringed) > 0.05 * reach:  # Rows lying in one flat face say nothing, so those keep the whole middle.
		facing = ringed
	var flip: bool = (facing > 0.0) != inside  # An unturned face looks against these sums.
	for side: int in (2 if both else 1):
		_faces(at, soft, wide, across, tints, kind, flip != (side == 1), by_column, flat)


## Two triangles for each four points. The corners come in the order Godot draws from the front: clockwise.
func _faces(at: PackedVector3Array, soft: PackedVector3Array, wide: int, across: int, tints: Array[Color], kind: int, turned: bool, by_column: bool, sharp: bool) -> void:
	# `soft` was summed the other way about from a clockwise face.
	var way: float = -1.0 if turned else 1.0
	var many: int = at.size()
	var placed: PackedVector3Array = frame * at
	var smooth := PackedVector3Array()
	smooth.resize(many)
	var bare := PackedByteArray()  # Points with no soft normal take their face's own.
	bare.resize(many)
	var own_faces: bool = sharp
	for i: int in many:
		var n: Vector3 = -soft[i] * way
		if sharp or n.length_squared() < 1e-16:
			bare[i] = 1
			own_faces = true
		else:
			smooth[i] = (frame.basis * n).normalized()
	var points: PackedVector3Array = _points[kind]
	var normals: PackedVector3Array = _normals[kind]
	var colors: PackedColorArray = _colors[kind]
	var corners: PackedInt32Array = _corners[kind]
	var tones: int = tints.size()
	# Where each point of the skin lies in the kit, and the tint it was put there with.
	var slot := PackedInt32Array()
	var slot_tone := PackedInt32Array()
	var base: int = points.size()
	var whole: bool = shares and tones == 1 and not own_faces  # Each point looks the same from every face it is in.
	if whole:
		points.append_array(placed)
		normals.append_array(smooth)
		var wash := PackedColorArray()
		wash.resize(many)
		wash.fill(tints[0])
		colors.append_array(wash)
	else:
		slot.resize(many)
		slot_tone.resize(many)
		slot_tone.fill(-1)
	var toward: Vector3 = frame.basis.inverse() * _watched * frame.basis.determinant() * way if _watched != Vector3.ZERO else Vector3.ZERO
	for a: int in many - wide:
		var j: int = a % wide
		if j >= across:
			continue
		var b: int = a - j + (j + 1) % wide
		var c: int = a + wide
		var d: int = b + wide
		var pa: Vector3 = at[a]
		var slant: Vector3 = at[d] - pa
		for half: int in 2:
			var second: int = d if half == 0 else c
			var third: int = b if half == 0 else d
			var flat: Vector3 = (at[b] - pa).cross(slant) if half == 0 else slant.cross(at[c] - pa)
			if flat.length_squared() < 1e-14 or flat.dot(toward) < -1e-7:
				continue
			if turned:
				var swap: int = second
				second = third
				third = swap
			if whole:
				corners.append(base + a)
				corners.append(base + second)
				corners.append(base + third)
				continue
			var tone: int = (j if by_column else a / wide) % tones
			for p: int in [a, second, third] as Array[int]:
				if bare[p] == 1 or not shares:
					if shares:
						corners.append(points.size())
					points.append(placed[p])
					normals.append((frame.basis * (flat * way)).normalized() if bare[p] == 1 else smooth[p])
					colors.append(tints[tone])
					continue
				if slot_tone[p] != tone:
					slot_tone[p] = tone
					slot[p] = points.size()
					points.append(placed[p])
					normals.append(smooth[p])
					colors.append(tints[tone])
				corners.append(slot[p])
	# The four runs above may be copies of their own by now.
	_points[kind] = points
	_normals[kind] = normals
	_colors[kind] = colors
	_corners[kind] = corners


func _put(rows: Array[PackedVector3Array], at: Transform3D) -> void:
	for i: int in rows.size():
		rows[i] = at * rows[i]


## Round about +Y: `line` is (radius, height) from the bottom up.
func lathe(line: Array[Vector2], tints: Array[Color], at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, sides: int = 16, kind: int = MATTE, inside: bool = false) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in line:
		var row := PackedVector3Array()
		for j: int in sides:
			var way: float = TAU * (j + 0.5) / sides
			row.append(Vector3(cos(way) * step.x, step.y, sin(way) * step.x))
		rows.append(row)
	_put(rows, pose(at, turn))
	skin(rows, tints, true, kind, inside)


## A drum standing on `at`, with its edges taken off by `soft`.
func can(low: float, top: float, height: float, tint: Color, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, sides: int = 14, soft: float = -1.0, kind: int = MATTE) -> void:
	var edge: float = minf(minf(low, top) * 0.35, height * 0.3) if soft < 0.0 else soft
	var line: Array[Vector2] = [Vector2(0, 0), Vector2(low, 0), Vector2(top, height), Vector2(0, height)]
	if edge > 0.0:
		line = [Vector2(0, 0), Vector2(low - edge, 0), Vector2(low - edge * 0.29, edge * 0.29), Vector2(low, edge), Vector2(top, height - edge), Vector2(top - edge * 0.29, height - edge * 0.29), Vector2(top - edge, height), Vector2(0, height)]
	lathe(line, [tint], at, turn, sides, kind)


func ball(size: Vector3, tint: Color, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, sides: int = 12, kind: int = MATTE) -> void:
	var line: Array[Vector2] = []
	var tall: int = maxi(sides / 2, 4)
	for i: int in tall + 1:
		var way: float = PI * i / tall
		line.append(Vector2(sin(way), -cos(way)))
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in line:
		var row := PackedVector3Array()
		for j: int in sides:
			var way: float = TAU * (j + 0.5) / sides
			row.append(Vector3(cos(way) * step.x, step.y, sin(way) * step.x) * size * 0.5)
		rows.append(row)
	_put(rows, pose(at, turn))
	skin(rows, [tint], true, kind)


## A box about its own middle. `corner` rounds the outline seen from above, `soft` its top and bottom edges.
func box(size: Vector3, tint: Color, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, corner: float = -1.0, soft: float = -1.0, kind: int = MATTE) -> void:
	var least: float = minf(size.x, size.z) * 0.5
	var edge: float = minf(0.045, minf(least, size.y * 0.5) * 0.5) if soft < 0.0 else minf(soft, minf(least, size.y * 0.5) * 0.95)
	var bend: float = maxf(edge, 0.001) if corner < 0.0 else minf(corner, least * 0.98)
	var half: float = size.y * 0.5
	var rows: Array[PackedVector3Array] = [_outline(size, bend, edge, -half, true), _outline(size, bend, edge, -half), _outline(size, bend, edge * 0.29, -half + edge * 0.29), _outline(size, bend, 0, -half + edge),
		_outline(size, bend, 0, half - edge), _outline(size, bend, edge * 0.29, half - edge * 0.29), _outline(size, bend, edge, half), _outline(size, bend, edge, half, true)]
	_put(rows, pose(at, turn))
	skin(rows, [tint], true, kind)


## A box with sharp edges and only 16 triangles: for what there is a lot of, or what is too small to see an edge on.
func square_box(size: Vector3, tint: Color, at: Vector3 = Vector3.ZERO, kind: int = MATTE) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)] as Array[Vector2]:
		var row := PackedVector3Array()
		for corner: Vector2 in [Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(-0.5, -0.5), Vector2(0.5, -0.5)] as Array[Vector2]:
			row.append(Vector3(corner.x * step.x, step.y, corner.y * step.x) * size)
		rows.append(row)
	_put(rows, pose(at))
	skin(rows, [tint], true, kind, false, false, false, true)


func _outline(size: Vector3, corner: float, inset: float, y: float, shut: bool = false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var turns: int = 3 if corner < 0.12 else 5
	var bend: float = maxf(corner - inset, 0.0)
	var reach := Vector2(size.x * 0.5 - inset - bend, size.z * 0.5 - inset - bend)
	for quarter: int in 4:
		var way: float = quarter * PI * 0.5
		var hub := Vector2(reach.x if quarter == 0 or quarter == 3 else -reach.x, reach.y if quarter < 2 else -reach.y)
		for i: int in turns:
			var bit: float = way + PI * 0.5 * i / (turns - 1)
			out.append(Vector3.UP * y if shut else Vector3(hub.x + cos(bit) * bend, y, hub.y + sin(bit) * bend))
	return out


## A ring lying flat: `wide` to the middle of its rim, which is `thick` in radius.
func ring(wide: float, thick: float, tint: Color, at: Vector3 = Vector3.ZERO, turn: Vector3 = Vector3.ZERO, sides: int = 20, kind: int = MATTE, squash: float = 1.0) -> void:
	var line: Array[Vector2] = []
	const ABOUT: int = 6
	for i: int in ABOUT + 1:
		var way: float = TAU * (i + 0.5) / ABOUT
		line.append(Vector2(wide + cos(way) * thick, sin(way) * thick * squash))
	lathe(line, [tint], at, turn, sides, kind)


## A rope, pipe or stalk along `path`, round, ending `tip` as thick as it starts.
func tube(path: Array[Vector3], thick: float, tint: Color, sides: int = 6, tip: float = 1.0, kind: int = MATTE) -> void:
	var rows: Array[PackedVector3Array] = []
	var side: Vector3 = Vector3.ZERO
	for i: int in path.size():
		var way: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT)
		side = (side - way * side.dot(way)).normalized()
		var up: Vector3 = side.cross(way)
		var here: float = thick * lerpf(1.0, tip, float(i) / (path.size() - 1))
		var row := PackedVector3Array()
		var end := PackedVector3Array()
		for j: int in sides:
			var bit: float = TAU * (j + 0.5) / sides
			row.append(path[i] + (side * cos(bit) + up * sin(bit)) * here)
			end.append(path[i])
		if i == 0:
			rows.append(end)
		rows.append(row)
		if i == path.size() - 1:
			rows.append(end)
	skin(rows, [tint], true, kind)


func rod(from: Vector3, to: Vector3, thick: float, tint: Color, sides: int = 8, kind: int = MATTE) -> void:
	tube([from, to] as Array[Vector3], thick, tint, sides, 1.0, kind)


## A leaf from `at`, pointing along +X before `turn`, folded a little down its middle and bent at the tip.
func leaf(length: float, width: float, tint: Color, at: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	var rows: Array[PackedVector3Array] = []
	const STEPS: int = 5
	for i: int in STEPS + 1:
		var along: float = float(i) / STEPS
		var half: float = sin(pow(along, 0.75) * PI) * width * 0.5
		var lift: float = sin(along * PI * 0.8) * length * 0.16
		rows.append(PackedVector3Array([Vector3(along * length, lift + half * 0.35, -half), Vector3(along * length, lift, 0), Vector3(along * length, lift + half * 0.35, half)]))
	_put(rows, pose(at, turn))
	skin(rows, [tint, tint.darkened(0.08)] as Array[Color], false, MATTE, false, true, true)


## A flat patch wrapped on a ball: `way` points at its middle from the ball's.
func on_ball(radius: float, way: Vector3, size: Vector2, tint: Color, at: Vector3 = Vector3.ZERO, spin: float = 0.0, round_it: bool = false, lift: float = 0.012, kind: int = MATTE) -> void:
	var rows: Array[PackedVector3Array] = []
	const N: int = 4
	for i: int in N + 1:
		var row := PackedVector3Array()
		for j: int in N + 1:
			row.append(ball_point(radius + (lift if i > 0 and i < N and j > 0 and j < N else -0.004), way, _pinch(Vector2(j, i) * 2.0 / N - Vector2.ONE, round_it) * size * 0.5, at, spin))
		rows.append(row)
	skin_from(rows, [tint], at, kind)


static func _pinch(at: Vector2, round_it: bool) -> Vector2:
	if round_it:
		return Vector2(at.x * sqrt(1.0 - at.y * at.y * 0.5), at.y * sqrt(1.0 - at.x * at.x * 0.5))
	return at * (1.0 - 0.1 * absf(at.x * at.y))


## The point `off` metres (right, up) from where `way` meets a ball.
static func ball_point(radius: float, way: Vector3, off: Vector2, at: Vector3 = Vector3.ZERO, spin: float = 0.0) -> Vector3:
	var out: Vector3 = way.normalized()
	var right: Vector3 = (Vector3.UP if absf(out.y) < 0.95 else Vector3.BACK).cross(out).normalized()
	var turned: Vector2 = off.rotated(deg_to_rad(spin))
	return at + (out * radius + right * turned.x + out.cross(right) * turned.y).normalized() * radius


## An open skin that faces away from `from`.
func skin_from(rows: Array[PackedVector3Array], tints: Array[Color], from: Vector3, kind: int = MATTE) -> void:
	var mid: int = rows.size() / 2
	var j: int = rows[0].size() / 2
	var out: Vector3 = (rows[mid][j] - rows[mid - 1][j - 1]).cross(rows[mid - 1][j] - rows[mid][j - 1])
	if out.dot(rows[mid][j] - from) > 0.0:
		rows.reverse()
	_open(rows, tints, kind)


## Adds rows that are already the right way round.
func _open(rows: Array[PackedVector3Array], tints: Array[Color], kind: int) -> void:
	var at: PackedVector3Array = _run(rows)
	_faces(at, _slopes(at, rows[0].size()), rows[0].size(), rows[0].size() - 1, tints, kind, false, false, false)


## The rows one after another.
static func _run(rows: Array[PackedVector3Array]) -> PackedVector3Array:
	var at := PackedVector3Array()
	for row: PackedVector3Array in rows:
		at.append_array(row)
	return at


## For each point of an open skin, the faces round it summed.
static func _slopes(at: PackedVector3Array, wide: int) -> PackedVector3Array:
	var soft := PackedVector3Array()
	soft.resize(at.size())
	for a: int in at.size() - wide:
		if a % wide == wide - 1:
			continue
		var out: Vector3 = (at[a + wide + 1] - at[a]).cross(at[a + 1] - at[a + wide])
		for p: int in [a, a + 1, a + wide, a + wide + 1] as Array[int]:
			soft[p] += out
	return soft


## A patch sewn on a ball, with its stitches.
func patch(radius: float, way: Vector3, size: Vector2, tint: Color, thread: Color, at: Vector3 = Vector3.ZERO, spin: float = 0.0) -> void:
	on_ball(radius, way, size, tint, at, spin, false, 0.02)
	var half: Vector2 = size * 0.5 - Vector2.ONE * 0.035
	for side: int in 4:
		var long: float = half.x if side < 2 else half.y
		var many: int = maxi(roundi(long * 2.0 / 0.11), 2)
		for i: int in many:
			var along: float = (float(i) + 0.5) / many * 2.0 * long - long
			var way_out: float = 1.0 if side % 2 == 0 else -1.0
			var from := Vector2(along - 0.025, way_out * half.y) if side < 2 else Vector2(way_out * half.x, along - 0.025)
			var to: Vector2 = from + (Vector2(0.05, 0) if side < 2 else Vector2(0, 0.05))
			rod(ball_point(radius + 0.024, way, from, at, spin), ball_point(radius + 0.024, way, to, at, spin), 0.009, thread, 4)


## Cloth seen from both sides. `tint_at(row, column)` colours each square of it.
func cloth(rows: Array[PackedVector3Array], tint_at: Callable) -> void:
	var wide: int = rows[0].size()
	var at: PackedVector3Array = _run(rows)
	var soft: PackedVector3Array = _slopes(at, wide)
	for i: int in rows.size() - 1:
		for j: int in wide - 1:
			var a: int = i * wide + j
			var four := PackedVector3Array([at[a], at[a + 1], at[a + wide], at[a + wide + 1]])
			var lean := PackedVector3Array([soft[a], soft[a + 1], soft[a + wide], soft[a + wide + 1]])
			var tint: Array[Color] = [tint_at.call(i, j)]
			for turned: bool in [false, true] as Array[bool]:
				_faces(four, lean, 2, 1, tint, MATTE, turned, false, false)
