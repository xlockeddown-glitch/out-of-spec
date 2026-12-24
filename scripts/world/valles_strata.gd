class_name VallesStrata
extends RefCounted
## One cross section at each station along the cliff. Both sides use the same
## profile, measured toward the floor, and share the rim and end positions.

const STEP_M: float = 0.43
const SEAM_M: float = 0.03
const SIDES: int = 8

var _points := PackedVector3Array()
var _colors := PackedColorArray()
var _normals := PackedVector3Array()
var _indices := PackedInt32Array()
var _side: float
var _key: int
var _half: float
var _door_x: float = INF


static func build(wall: Node3D, size: Vector2, height: float, world_seed: int,
		salt: int, side: float, blocks: Array[Dictionary]) -> void:
	var cliff := VallesStrata.new()
	cliff._side = side
	cliff._half = size.y * 0.5
	cliff._key = world_seed * 31 + salt
	if side > 0.0 and salt == 1:
		var cell: Vector2i = ElevatorDoor.cell_for(VallesDepth.plan_for(world_seed))
		cliff._door_x = TunnelRock.at_in(VallesDepth.hub_grid_for(world_seed), cell).x - wall.position.x
	cliff._wall(wall, size.x, height, blocks)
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


func _wall(wall: Node3D, width: float, height: float, blocks: Array[Dictionary]) -> void:
	var count: int = ceili(width / STEP_M)
	var step: float = width / count
	var phase: float = PI * _noise(0, 1)
	var stride: int = 0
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
			stride = _points.size()
	var end: int = _points.size() - stride
	for i: int in _points.size():
		var row: int = i % stride
		var right: Vector3 = (_points[mini(i + stride, end + row)] - _points[i]).normalized()
		right += (_points[i] - _points[maxi(i - stride, row)]).normalized()
		var up: Vector3 = (_points[i + int(row < stride - 1)] - _points[i]).normalized()
		up += (_points[i] - _points[i - int(row > 0)]).normalized()
		_normals.append(right.cross(up).normalized() * _side)
		if i < end and row < stride - 1:
			_quad(i, i + 1, i + stride + 1, i + stride, _side)
	_split_creases()
	_draw(wall, "Run0")
	_close(wall, stride, end)


# Where a notch folds back sharply, averaging normals across it shades the
# underside like the sunlit lip. Give those corners the face's own normal.
func _split_creases() -> void:
	for t: int in range(0, _indices.size(), 3):
		var a: Vector3 = _points[_indices[t]]
		var normal: Vector3 = (_points[_indices[t + 2]] - a).cross(_points[_indices[t + 1]] - a).normalized()
		for j: int in range(t, t + 3):
			var i: int = _indices[j]
			if normal.dot(_normals[i]) <= 0.001:
				_indices[j] = _points.size()
				_points.append(_points[i])
				_colors.append(_colors[i])
				_normals.append(normal)


func _section(x: float, height: float, phase: float, blocks: Array[Dictionary], crack: bool) -> void:
	var wash: int = roundi(x / 4.5)
	var dx: float = x - 4.5 * wash - 0.69 * _noise(wash, 3)
	var swell: float = sin(x * 0.74 + phase)
	var wave: float = 0.25 * swell + 0.13 * sin(x * 1.62 - phase)
	var top: float = height - 0.05 + 0.30 * sin(x * 0.53 + phase) + 0.15 * sin(1.46 * x - phase)
	var arch: float = 1.0 - smoothstep(0.0, 2.9, absf(x - _door_x))
	var notch := Vector2.ZERO
	for block: Dictionary in blocks:
		var at: Vector3 = block["at"]
		var dims: Vector3 = Vector3(block["cells"]) * VallesLook.WALL_VOXEL_M
		var edge: float = absf(x - at.x) - dims.x * 0.5
		if edge < 0.72:
			notch = notch.max(Vector2(1.0 - smoothstep(-0.07, 0.72, edge), dims.y))
	var low: float = 0.0
	var last_depth: float = 0.0
	var last_shade: float = 1.0
	for band: int in VallesLook.BANDS.size():
		var tilt: float = PI * _noise(band, 4)
		var high: float = (band + 1) * (top - 0.48) / VallesLook.BANDS.size()
		high += wave * sin((band + 1) * PI / 6.0) + 0.19 * sin(0.75 * x + tilt) + 0.045 * sin(2.35 * x + tilt)
		high += arch * 0.28 * exp(-0.6 * (high - ElevatorDoor.TALL_M) ** 2)
		high = clampf(high, low + (1.04 if band == 0 else 0.54), low + 1.4)
		var gully: float = 1.0 - smoothstep(0.0, 0.91 + 0.24 * sin(tilt), absf(dx + 0.28 * sin(tilt + x)))
		var split: float = smoothstep(-0.7, 0.5, sin(band * 0.67 + phase + x)) if crack else 0.0
		var relief: float = 0.085 * _noise(band, 5) + 0.10 * sin(1.92 * x + tilt) + 0.045 * sin(x * 3.75 - tilt)
		var depth: float = _half + 0.075 * swell + relief - 0.42 * gully - 0.18 * split
		if band > 0:
			depth = clampf(depth, last_depth - 0.35, last_depth + 0.35)
		var shade: float = 1.0 + relief * 0.36 - 0.27 * gully - 0.37 * split
		var tint: Color = VallesLook.BANDS[VallesLook.wall_band(band * VallesLook.WALL_BAND_CELLS, 0)]
		# Paired vertices across each seam blend the two deposits over six centimeters.
		if band == 0:
			for y: float in [0.0, 0.18, 0.40, 0.54, 0.80]:
				var cut: float = notch.x * (1.0 - smoothstep(notch.y - 0.14, notch.y + 0.12, y))
				var foot: float = lerpf(depth + 0.06 * sin(4.0 * y), -_half + 0.14, cut)
				_point(x, y, foot, tint, shade * (0.75 + 0.25 * y - 0.14 * cut))
		else:
			_point(x, low + SEAM_M, last_depth - 0.13, tint, shade * 0.67)
			_point(x, low + 0.18, depth, tint, shade * 0.85)
			_point(x, lerpf(low, high, 0.54), depth + 0.105, tint, shade)
		_point(x, high - 0.15, depth + 0.065, tint, shade * 1.10)
		_point(x, high - SEAM_M, depth - 0.13, tint, shade * 0.81)
		low = high
		last_depth = depth
		last_shade = shade
	_point(x, low + SEAM_M, last_depth - 0.11, VallesLook.WALL_CAP, last_shade * 0.82)
	_point(x, lerpf(low, top, 0.55), last_depth + 0.06, VallesLook.WALL_CAP, last_shade)
	_point(x, top - 0.06, last_depth - 0.055, VallesLook.WALL_CAP, last_shade * 1.10)
	_point(x, top, maxf(last_depth - 0.28, -_half + 0.09), VallesLook.WALL_CAP, 1.05)
	_point(x, top, -_half, VallesLook.WALL_CAP, 0.92)


func _point(x: float, y: float, depth: float, tint: Color, shade: float) -> void:
	# The jambs and crown sink slightly into a raised lip of stone.
	var distance: float = maxf(absf(x - _door_x) - ElevatorDoor.WIDE_M * 0.5, y - ElevatorDoor.TALL_M)
	var lip: float = 1.0 - smoothstep(0.25, 0.93, distance)
	depth = lerpf(depth, _half + 0.12, lip)
	_points.append(Vector3(x, y, _side * clampf(depth, -_half, _half + VallesLook.WALL_OFFSET_M)))
	_colors.append(Color(tint * shade, 1.0))


func _close(wall: Node3D, stride: int, end: int) -> void:
	var back := VallesStrata.new()
	var normal: Vector3 = Vector3.FORWARD * _side
	for i: int in range(0, end + 1, stride):
		var p: Vector3 = _points[i + stride - 1]
		var start: int = back._points.size()
		back._pair(Vector3(p.x, 0.0, p.z), p, normal, VallesLook.TALUS_DARK, VallesLook.WALL_CAP)
		if i < end:
			back._quad(start, start + 1, start + 3, start + 2, -_side)
	for first: int in [0, end]:
		var sign_x: float = -1.0 if first == 0 else 1.0
		for row: int in stride - 1:
			var i: int = first + row
			var p: Vector3 = _points[i]
			var start: int = back._points.size()
			back._pair(p, Vector3(p.x, p.y, -_half * _side), Vector3.RIGHT * sign_x,
					_colors[i], _colors[i].darkened(0.2))
			if row < stride - 2:
				back._quad(start, start + 2, start + 3, start + 1, _side * sign_x)
	back._draw(wall, "Run1")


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
