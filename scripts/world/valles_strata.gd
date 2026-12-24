class_name VallesStrata
extends RefCounted
## A canyon wall of jointed strata. Each station along the cliff carries one cross section: hard
## layers stand out as shelves, soft ones weather back under them. The camera never turns, so it
## sees the floor side of the north wall and the back of the south walls. The south walls get
## the same rock on both sides, the north wall a plain back.

const STEP_M: float = 0.43
const SEAM_M: float = 0.03
const SIDES: int = 8
## How far each layer stands out of the cliff's line, bottom to top. Hard over soft makes shelves.
const STAND: Array[float] = [0.03, -0.20, 0.13, -0.18, 0.09, -0.21]
const CAP_STAND: float = 0.03
## Below this the rock keeps to the line a walker or the rover is held at.
const WALKING_M: float = 2.0
const WALKING_OUT_M: float = 0.05
## The back's own line and relief, all inside the wall's footprint.
const REAR_IN_M: float = 0.18
const REAR_DEEP_M: float = 0.32
const RIM_IN_M: float = 0.45
## How deep a wash may cut the floor side, so that it never meets the back.
const WASH_DEEP_M: float = 0.58
## Faces that turn by more than this (as a cosine) meet in an edge, not in a soft bend.
const CREASE: float = 0.95

var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _normals := PackedVector3Array()
var _indices := PackedInt32Array()
var _side: float
var _key: int
var _half: float
var _door_x: float = INF
var _rear: bool = false
## The wall's other side, when it is drawn from the same cross sections.
var _twin: VallesStrata
var _rim: float
var _stride: int = 0
## The points of the cross sections, before any crease adds its own.
var _grid: int = 0


static func build(wall: Node3D, size: Vector2, height: float, world_seed: int,
		salt: int, side: float, blocks: Array[Dictionary]) -> void:
	var cliff := VallesStrata.new()
	cliff._side = side
	cliff._half = size.y * 0.5
	cliff._key = world_seed * 31 + salt
	var seen_behind: bool = side < 0.0
	cliff._rim = -cliff._half + (RIM_IN_M if seen_behind else 0.0)
	if side > 0.0 and salt == 1:
		var cell: Vector2i = ElevatorDoor.cell_for(VallesDepth.plan_for(world_seed))
		cliff._door_x = TunnelRock.at_in(VallesDepth.hub_grid_for(world_seed), cell).x - wall.position.x
	var back := VallesStrata.new()
	back._side = side
	back._half = cliff._half
	back._key = cliff._key
	back._rim = cliff._rim
	back._rear = true
	if seen_behind:
		cliff._twin = back
	cliff._sections(size.x, height, blocks)
	cliff._skin()
	if seen_behind:
		back._stride = cliff._stride
		back._skin()
	else:
		back._plain_back(cliff)
	back._ends(cliff, seen_behind)
	cliff._draw(wall, "Run0")
	back._draw(wall, "Run1")
	var fallen := Node3D.new()
	fallen.name = "Fallen"
	wall.add_child(fallen)
	for block: Dictionary in blocks:
		var stone := VallesStrata.new()
		stone._boulder(Vector3(block["cells"]) * VallesLook.WALL_VOXEL_M, block["colour"],
				cliff._key + int(block["salt"]))
		stone._draw(fallen, "FallenBlock%d" % fallen.get_child_count(), block["at"])


func _noise(i: int, channel: int) -> float:
	return float(VallesLook.hash_int(_key, i, channel) % 10001) * 0.0002 - 1.0


## Flat buttresses about `wide` meters long, from -1 to 1, with a short step between neighbors.
func _crag(x: float, wide: float, channel: int) -> float:
	var u: float = x / wide + _noise(0, channel + 100)
	var i: int = floori(u)
	return lerpf(_noise(i, channel), _noise(i + 1, channel), smoothstep(0.74, 1.0, u - i))


func _sections(width: float, height: float, blocks: Array[Dictionary]) -> void:
	var count: int = ceili(width / STEP_M)
	var step: float = width / count
	var phase: float = PI * _noise(0, 1)
	for i: int in count + 1:
		var x: float = step * i - width * 0.5
		# Two close shoulders keep occasional hairline fissures distinct from the washes.
		var crack: bool = i % 36 == 17 + roundi(_noise(i / 36, 2) * 9.0) and i < count
		if crack:
			_section(x - 0.085, height, phase, blocks, false)
		_section(x, height, phase, blocks, crack)
		if crack:
			_section(x + 0.085, height, phase, blocks, false)
		if i == 0:
			_stride = _points.size()


## Join the cross sections into one smooth face.
func _skin() -> void:
	var facing: float = -_side if _rear else _side
	_grid = _points.size()
	var end: int = _grid - _stride
	for i: int in _points.size():
		var row: int = i % _stride
		var right: Vector3 = (_points[mini(i + _stride, end + row)] - _points[i]).normalized()
		right += (_points[i] - _points[maxi(i - _stride, row)]).normalized()
		var up: Vector3 = (_points[i + int(row < _stride - 1)] - _points[i]).normalized()
		up += (_points[i] - _points[i - int(row > 0)]).normalized()
		_normals.append(right.cross(up).normalized() * facing)
		if i < end and row < _stride - 1:
			_quad(i, i + 1, i + _stride + 1, i + _stride, facing)
	_split_creases()


# Averaged normals round every edge off until the cliff looks poured. Give the corners of a
# sharp edge the face's own normal, so shelves and joints stay crisp and bends stay soft.
func _split_creases() -> void:
	for t: int in range(0, _indices.size(), 3):
		var a: Vector3 = _points[_indices[t]]
		var normal: Vector3 = (_points[_indices[t + 2]] - a).cross(_points[_indices[t + 1]] - a).normalized()
		for j: int in range(t, t + 3):
			var i: int = _indices[j]
			if normal.dot(_normals[i]) <= CREASE:
				_indices[j] = _points.size()
				_points.append(_points[i])
				_colors.append(_colors[i])
				_normals.append(normal)


func _section(x: float, height: float, phase: float, blocks: Array[Dictionary], crack: bool) -> void:
	var wash: int = roundi(x / 4.5)
	var dx: float = x - 4.5 * wash - 0.69 * _noise(wash, 3)
	var dip: float = 0.15 * sin(x * 0.33 + phase) + 0.05 * sin(x * 0.97 - phase)
	var top: float = height - 0.05 + 0.26 * sin(x * 0.41 + phase) + 0.18 * _crag(x, 1.9, 6)
	var arch: float = 1.0 - smoothstep(0.0, 2.9, absf(x - _door_x))
	var notch := Vector2.ZERO
	for block: Dictionary in blocks:
		var at: Vector3 = block["at"]
		var dims: Vector3 = Vector3(block["cells"]) * VallesLook.WALL_VOXEL_M
		var edge: float = absf(x - at.x) - dims.x * 0.5
		if edge < 0.72:
			notch = notch.max(Vector2(1.0 - smoothstep(-0.07, 0.72, edge), dims.y))
	var low: float = 0.0
	var last: float = 0.0
	var last_shade: float = 1.0
	for band: int in VallesLook.BANDS.size():
		var tilt: float = PI * _noise(band, 4)
		var high: float = (band + 1) * (top - 0.48) / VallesLook.BANDS.size() + (0.34 if band < 5 else 0.08) * _noise(band, 7)
		high += dip * sin((band + 1) * PI / 6.0) + 0.11 * _crag(x, 2.6, 20 + band)
		high += arch * 0.28 * exp(-0.6 * (high - ElevatorDoor.TALL_M) ** 2)
		high = minf(high, top - 0.42 - 0.56 * (5 - band))
		high = clampf(high, low + (1.04 if band == 0 else 0.54), low + 1.4)
		# Washes narrow toward the foot, where the ground has filled them.
		var gully: float = 1.0 - smoothstep(0.0, 0.80 + 0.24 * sin(tilt), absf(dx + 0.22 * sin(tilt + x)))
		gully *= 0.55 if band == 0 else 1.0
		var split: float = smoothstep(-0.7, 0.5, sin(band * 0.67 + phase + x)) if crack else 0.0
		var joint: float = _crag(x, 1.45, 30 + band)
		var relief: float = 0.15 * joint + 0.06 * _crag(x, 0.62, 40 + band)
		var out: float = STAND[band] + relief - 0.40 * gully - 0.18 * split
		if band > 0:
			out = clampf(out, last - 0.35, last + 0.35)
		out = clampf(out, -WASH_DEEP_M, VallesLook.WALL_OFFSET_M - 0.05)
		var shade: float = 0.87 + relief * 0.40 + 0.10 * _crag(x, 2.1, 50 + band) - 0.24 * gully - 0.34 * split
		var tint: Color = VallesLook.BANDS[VallesLook.wall_band(band * VallesLook.WALL_BAND_CELLS, 0)]
		# Paired vertices across each seam blend the two deposits over six centimeters.
		if band == 0:
			for y: float in [0.0, 0.18, 0.40, 0.54, 0.80]:
				var cut: float = notch.x * (1.0 - smoothstep(notch.y - 0.14, notch.y + 0.12, y))
				_point(x, y, out - 0.05 + 0.05 * y, tint, shade * (0.75 + 0.25 * y - 0.14 * cut), cut)
		else:
			_point(x, low + SEAM_M, minf(out, last) - 0.09, tint, shade * 0.70)
			_point(x, low + 0.20, out - 0.02, tint, shade * 0.92)
		_point(x, high - 0.15, out + 0.05, tint, shade * 1.06)
		_point(x, high - SEAM_M, out - 0.04, tint, shade * 1.17)
		low = high
		last = out
		last_shade = shade
	var crown: float = clampf(CAP_STAND + 0.12 * _crag(x, 1.9, 6), maxf(last - 0.2, -0.10), last + 0.35)
	_point(x, low + SEAM_M, minf(crown, last) - 0.08, VallesLook.WALL_CAP, last_shade * 0.74)
	_point(x, lerpf(low, top, 0.55), crown, VallesLook.WALL_CAP, last_shade)
	_point(x, top - 0.10, crown - 0.03, VallesLook.WALL_CAP, last_shade * 1.10)
	_point(x, top - 0.02, crown - 0.17, VallesLook.WALL_CAP, 1.05)
	for face: VallesStrata in [self, _twin]:
		if face != null:
			face._points.append(Vector3(x, top, _side * _rim))
			face._colors.append(Color(VallesLook.WALL_CAP, 1.0))


## A vertex `out` meters outside its side's line. `cut` hollows the foot behind a fallen block.
func _point(x: float, y: float, out: float, tint: Color, shade: float, cut: float = 0.0) -> void:
	if _twin != null:
		_twin._point(x, y, out, tint, shade, cut)
	out = lerpf(out, REAR_IN_M if _rear else 0.14 - 2.0 * _half, cut)
	var depth: float
	if _rear:
		depth = REAR_IN_M - _half - clampf(out, -REAR_DEEP_M, REAR_IN_M)
	else:
		# The jambs and crown sink slightly into a raised lip of stone.
		var distance: float = maxf(absf(x - _door_x) - ElevatorDoor.WIDE_M * 0.5, y - ElevatorDoor.TALL_M)
		out = lerpf(out, 0.12, 1.0 - smoothstep(0.25, 0.93, distance))
		out = clampf(out, 0.14 - 2.0 * _half, WALKING_OUT_M if y < WALKING_M else VallesLook.WALL_OFFSET_M)
		depth = _half + out
	_points.append(Vector3(x, y, _side * depth))
	# A channel past full would clip and change the hue.
	_colors.append(Color(tint * minf(shade, 1.0 / maxf(tint.r, maxf(tint.g, tint.b))), 1.0))


## A flat back up to the rim, for a wall nobody sees from behind.
func _plain_back(cliff: VallesStrata) -> void:
	var normal: Vector3 = Vector3.FORWARD * _side
	var stations: int = 0
	for i: int in range(cliff._stride - 1, cliff._grid, cliff._stride):
		var p: Vector3 = cliff._points[i]
		var start: int = _points.size()
		_pair(Vector3(p.x, 0.0, p.z), p, normal, VallesLook.TALUS_DARK, VallesLook.WALL_CAP)
		if stations > 0:
			_quad(start - 2, start - 1, start + 1, start, -_side)
		stations += 1


## Close both ends of the wall between the floor side and the back.
func _ends(cliff: VallesStrata, sculpted: bool) -> void:
	var last: int = cliff._grid - cliff._stride
	for first: int in [0, last]:
		var sign_x: float = -1.0 if first == 0 else 1.0
		for row: int in cliff._stride:
			var i: int = first + row
			var p: Vector3 = cliff._points[i]
			var behind: Vector3 = _points[i] if sculpted else Vector3(p.x, p.y, -_half * _side)
			var start: int = _points.size()
			_pair(p, behind, Vector3.RIGHT * sign_x, cliff._colors[i], cliff._colors[i].darkened(0.12))
			if row < cliff._stride - 2:
				_quad(start, start + 2, start + 3, start + 1, _side * sign_x)
			elif row == cliff._stride - 2:
				# Both sides meet at the rim, in one triangle.
				var up: bool = _side * sign_x > 0.0
				_indices.append_array([start, start + (3 if up else 1), start + (1 if up else 3)])


func _pair(a: Vector3, b: Vector3, normal: Vector3, ca: Color, cb: Color) -> void:
	_points.append(a)
	_points.append(b)
	_normals.append(normal)
	_normals.append(normal)
	_colors.append(ca)
	_colors.append(cb)


func _quad(a: int, b: int, c: int, d: int, facing: float) -> void:
	if facing > 0.0:
		_indices.append_array([a, b, c, a, c, d])
	else:
		_indices.append_array([a, c, b, a, d, c])


func _boulder(size: Vector3, tint: Color, key: int) -> void:
	_key = key
	var half: Vector3 = size * 0.5
	for ring: int in 3:
		for i: int in SIDES:
			var angle: float = TAU * i / SIDES
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			var radius: float = 1.0 if ring == 1 else 0.69 + 0.12 * _noise(i, ring)
			var y: float = (ring - 1) * 0.79 + 0.09 * _noise(i, 3)
			_points.append((radial * radius + Vector3.UP * y) * half)
			_normals.append(((radial * radius + Vector3.UP * (ring - 1)) / half).normalized())
			_colors.append(Color(tint * (0.78 + ring * 0.15 + 0.05 * _noise(i, 4)), 1.0))
			var a: int = ring * SIDES + i
			var b: int = ring * SIDES + (i + 1) % SIDES
			if ring < 2:
				_quad(a, b, b + SIDES, a + SIDES, 1.0)
			if ring == 0:
				_indices.append_array([3 * SIDES, b, a])
			elif ring == 2:
				_indices.append_array([3 * SIDES + 1, a, b])
	for sign_y: float in [-1.0, 1.0]:
		_points.append(Vector3.UP * half.y * sign_y)
		_normals.append(Vector3.UP * sign_y)
		_colors.append(Color(tint * (0.92 + sign_y * 0.18), 1.0))


func _draw(parent: Node3D, title: String, at: Vector3 = Vector3.ZERO) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = VoxelRock.material()
	node.position = at
	parent.add_child(node)
