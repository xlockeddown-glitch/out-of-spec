class_name StoryClay
extends RefCounted
## Slice 419: many soft shapes pressed into one mesh, so a whole head or arm is one drawing.
## Colours sit on the corners, and everyone shares the same three materials. Sizes are in
## tenths of a metre.

const UNIT_M: float = 0.1
## How much darker a side that looks down is than one that looks up. [PLACEHOLDER]
const UNDER: float = 0.12

static var _matte: StandardMaterial3D
static var _shiny: StandardMaterial3D
static var _glass: StandardMaterial3D

## Every shape goes through this first: set it to work on a tilted hat or a cheek.
var place := Transform3D.IDENTITY
## True while the shapes are eyes or metal.
var shine: bool = false
var _points: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _normals: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _tints: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
var _corners: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]


static func matte() -> StandardMaterial3D:
	if _matte == null:
		_matte = _painted(0.92)
		OperatorArt.edged(_matte)
		_matte.rim = 0.3
	return _matte


static func shiny() -> StandardMaterial3D:
	if _shiny == null:
		_shiny = _painted(0.35)
	return _shiny


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = _painted(0.1)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(1, 1, 1, 0.3)
	return _glass


static func _painted(rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = rough
	return material


## A closed skin over loops of equally many points, first to last.
func skin(loops: Array[PackedVector3Array], tint: Color) -> void:
	var across: int = loops[0].size()
	var closed: Array[PackedVector3Array] = [_middle(loops[0])]
	closed.append_array(loops)
	closed.append(_middle(loops[-1]))
	var points := PackedVector3Array()
	for loop: PackedVector3Array in closed:
		points.append_array(place * loop)
	var corners := PackedInt32Array()
	var volume: float = 0.0
	for row: int in closed.size() - 1:
		for i: int in across:
			var a: int = row * across + i
			var b: int = row * across + (i + 1) % across
			for three: Array in [[a, b, b + across], [a, b + across, a + across]]:
				var p: Vector3 = points[three[0]]
				var q: Vector3 = points[three[1]]
				var r: Vector3 = points[three[2]]
				if (q - p).cross(r - p).length_squared() < 1e-10:
					continue
				volume += (p - points[0]).dot((q - points[0]).cross(r - points[0]))
				corners.append_array(PackedInt32Array(three))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var turn: float = 1.0 if volume > 0.0 else -1.0
	for i: int in range(0, corners.size(), 3):
		var p: Vector3 = points[corners[i]]
		var face: Vector3 = (points[corners[i + 1]] - p).cross(points[corners[i + 2]] - p) * turn
		for k: int in 3:
			normals[corners[i + k]] += face
	for end: int in [0, (closed.size() - 1) * across]:
		var sum := Vector3.ZERO
		for i: int in across:
			sum += normals[end + i]
		for i: int in across:
			normals[end + i] = sum
	var set_at: int = 1 if shine else 0
	var first: int = _points[set_at].size()
	for i: int in points.size():
		var normal: Vector3 = normals[i].normalized()
		_points[set_at].append(points[i] * UNIT_M)
		_normals[set_at].append(normal)
		_tints[set_at].append(tint.darkened(UNDER * (0.5 - 0.5 * normal.y)))
	# The engine's front faces run clockwise.
	for i: int in range(0, corners.size(), 3):
		var back: int = 1 if turn > 0.0 else 2
		_corners[set_at].append_array(PackedInt32Array([first + corners[i], first + corners[i + 3 - back], first + corners[i + back]]))


static func _middle(loop: PackedVector3Array) -> PackedVector3Array:
	var sum := Vector3.ZERO
	for point: Vector3 in loop:
		sum += point
	var out := PackedVector3Array()
	out.resize(loop.size())
	out.fill(sum / loop.size())
	return out


## An egg of the full `size`; `square` under 1 makes it a soft box.
func ball(at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO, sides: int = 14, square: float = 1.0) -> void:
	var tilt := Basis.from_euler(turn)
	var rows: int = maxi(4, sides * 2 / 3)
	var loops: Array[PackedVector3Array] = []
	for row: int in range(1, rows):
		var up: float = PI * row / rows - PI * 0.5
		var loop := PackedVector3Array()
		for i: int in sides:
			var round_at: float = TAU * (i + 0.5) / sides
			var wide: float = _bent(cos(up), square)
			loop.append(at + tilt * (Vector3(wide * _bent(cos(round_at), square), _bent(sin(up), square), wide * _bent(sin(round_at), square)) * size * 0.5))
		loops.append(loop)
	skin(loops, tint)


## A flat round slab: the crown of a cap.
func disc(at: Vector3, wide: Vector2, high: float, tint: Color, sides: int = 22) -> void:
	var loops: Array[PackedVector3Array] = []
	for ring: Array in [[-0.5, 0.94], [-0.3, 1.0], [0.25, 1.0], [0.5, 0.9]]:
		var loop := PackedVector3Array()
		for i: int in sides:
			loop.append(at + Vector3(cos(TAU * i / sides) * wide.x * ring[1], ring[0] * high, sin(TAU * i / sides) * wide.y * ring[1]))
		loops.append(loop)
	skin(loops, tint)


func block(at: Vector3, size: Vector3, tint: Color, turn := Vector3.ZERO, square: float = 0.28) -> void:
	ball(at, size, tint, turn, 16, square)


static func _bent(value: float, power: float) -> float:
	return signf(value) * pow(absf(value), power)


## A soft tube through `path`, as thick as `radii` says at each point. `flat` squeezes it.
func tube(path: Array, radii: Array, tint: Color, sides: int = 10, flat := Vector2.ONE) -> void:
	var points: Array[Vector3] = []
	var thick: Array[float] = []
	var steps: int = 1 if path.size() < 3 or path.size() > 8 else 3
	for i: int in path.size() - 1:
		for step: int in steps:
			var t: float = float(step) / steps
			var before: Vector3 = path[maxi(i - 1, 0)]
			var after: Vector3 = path[mini(i + 2, path.size() - 1)]
			points.append((path[i] as Vector3).cubic_interpolate(path[i + 1], before, after, t))
			thick.append(lerpf(radii[i], radii[i + 1], smoothstep(0.0, 1.0, t)))
	points.append(path[-1])
	thick.append(radii[-1])
	var loops: Array[PackedVector3Array] = []
	var side := Vector3.RIGHT
	var last: int = points.size() - 1
	for i: int in points.size():
		var along: Vector3 = (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		if i == 0 and absf(along.x) > 0.8:
			side = Vector3.BACK
		side = (side - along * side.dot(along)).normalized()
		var over: Vector3 = along.cross(side)
		var ends: Array = [[0.0, 1.0]]
		if i == 0:
			ends = [[-0.7, 0.45], [-0.45, 0.8], [0.0, 1.0]] if thick[i] > 0.3 else [[-0.5, 0.7], [0.0, 1.0]]
		elif i == last:
			ends = [[0.0, 1.0], [0.45, 0.8], [0.7, 0.45]] if thick[i] > 0.3 else [[0.0, 1.0], [0.5, 0.7]]
		for end: Array in ends:
			var loop := PackedVector3Array()
			for k: int in sides:
				var a: float = TAU * k / sides
				loop.append(points[i] + along * end[0] * thick[i] + (side * cos(a) * flat.x + over * sin(a) * flat.y) * thick[i] * end[1])
			loops.append(loop)
	skin(loops, tint)


## A hoop round `turn`ed Z: spectacles, a rope, a hat band.
func hoop(at: Vector3, size: Vector2, thick: float, tint: Color, turn := Vector3.ZERO, sides: int = 18) -> void:
	var tilt := Basis.from_euler(turn)
	for half: int in 2:
		var path: Array = []
		var radii: Array = []
		for i: int in sides / 2 + 1:
			var a: float = PI * half + TAU * i / sides
			path.append(at + tilt * Vector3(cos(a) * size.x * 0.5, sin(a) * size.y * 0.5, 0))
			radii.append(thick)
		tube(path, radii, tint, 6)


func mesh() -> ArrayMesh:
	var out := ArrayMesh.new()
	for i: int in 2:
		if _points[i].is_empty():
			continue
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points[i]
		arrays[Mesh.ARRAY_NORMAL] = _normals[i]
		arrays[Mesh.ARRAY_COLOR] = _tints[i]
		arrays[Mesh.ARRAY_INDEX] = _corners[i]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, shiny() if i == 1 else matte())
	return out
