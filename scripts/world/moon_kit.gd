class_name MoonKit
extends RefCounted
## A small builder that joins rounded boxes, cans, domes and balls into one mesh. Colours ride on the
## vertices (one shared matte material for the lot); lit parts go in one extra surface per colour with
## the shared glow materials, so a whole prop is two or three draw calls. Soft wear is painted in: dust
## creeps up the foot, the top takes a little light and the underside a little shade.

const SEGMENTS: int = 14
## Dust climbs this far up a foot, and takes at most this much of the paint.
const DUST_RISE_M: float = 0.42
const DUST_MAX: float = 0.5
const TOP_LIGHT: float = 0.07
const UNDER_SHADE: float = 0.28

static var _paint: StandardMaterial3D = null

var dust: Color
var _matte := _Bucket.new()
var _glows: Dictionary = {}
## The box round every part added (a box, a lathe, a rod), so a test can tell a part that floats clear of the rest.
var _parts: Array[AABB] = []
## Upright rods already built, by size and colour, so a row of like poles is worked out once.
var _rods: Dictionary[String, _Bucket] = {}


class _Bucket extends RefCounted:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()


func _init(dust_colour: Color) -> void:
	dust = dust_colour


## The one material every kit mesh shares.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = TunnelLook.MATTE_ROUGHNESS
	return _paint


## A rounded box: `round_m` is the bevel in metres. `rot_deg` turns it about its centre. With `glow` > 0 the
## box is lit by that energy instead of painted.
func box(at: Vector3, size: Vector3, colour: Color, round_m: float = 0.06, yaw_deg: float = 0.0,
		glow: float = 0.0, rot_deg: Vector3 = Vector3.ZERO, wear: float = 1.0) -> void:
	var smallest: float = minf(size.x, minf(size.y, size.z))
	var mesh: Mesh = CuteLook.box_mesh(size, clampf(round_m / smallest, 0.02, 0.45))
	var arrays: Array = mesh.surface_get_arrays(0)
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(yaw_deg + rot_deg.y), deg_to_rad(rot_deg.z)))
	_emit(_bucket(colour, glow), arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX],
		Transform3D(basis, at), colour, glow <= 0.0, wear)


## A lathe: `profile` is (radius, height) rings from the bottom up, `colours` one per band (or empty for
## `colour`). Spins about the up axis through `at`.
func lathe(at: Vector3, profile: PackedVector2Array, colour: Color, colours: Array = [],
		segments: int = SEGMENTS, glow: float = 0.0, wear: float = 1.0, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var bucket: _Bucket = _bucket(colour, glow)
	var first_vertex: int = bucket.vertices.size()
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	for band: int in range(profile.size() - 1):
		var a: Vector2 = profile[band]
		var b: Vector2 = profile[band + 1]
		if a.x <= 0.0 and b.x <= 0.0:
			continue
		var edge: Vector2 = b - a
		var normal2 := Vector2(edge.y, -edge.x).normalized()
		var band_colour: Color = colour if colours.is_empty() else colours[mini(band, colours.size() - 1)]
		for k: int in range(segments):
			var a0: float = TAU * float(k) / float(segments)
			var a1: float = TAU * float(k + 1) / float(segments)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var p00: Vector3 = at + basis * (d0 * a.x + Vector3.UP * a.y)
			var p10: Vector3 = at + basis * (d1 * a.x + Vector3.UP * a.y)
			var p01: Vector3 = at + basis * (d0 * b.x + Vector3.UP * b.y)
			var p11: Vector3 = at + basis * (d1 * b.x + Vector3.UP * b.y)
			var n0: Vector3 = basis * (d0 * normal2.x + Vector3.UP * normal2.y)
			var n1: Vector3 = basis * (d1 * normal2.x + Vector3.UP * normal2.y)
			if a.x > 0.0:
				_tri(bucket, [p00, p10, p11], [n0, n1, n1], band_colour, glow <= 0.0, wear)
			if b.x > 0.0:
				_tri(bucket, [p00, p11, p01], [n0, n1, n0], band_colour, glow <= 0.0, wear)
	_mark(bucket, first_vertex)


## A can: a drum with a chamfered foot and lip, standing on `at`.
func can(at: Vector3, radius: float, height: float, colour: Color, round_m: float = 0.07,
		segments: int = SEGMENTS, glow: float = 0.0, lip_colour: Color = Color(0, 0, 0, 0), wear: float = 1.0, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var rim: float = minf(round_m, radius * 0.45)
	var top: Color = colour if lip_colour.a == 0.0 else lip_colour
	lathe(at, PackedVector2Array([Vector2(radius - rim, 0.0), Vector2(radius, rim), Vector2(radius, height - rim),
		Vector2(radius - rim, height), Vector2(0.0, height)]), colour, [colour, colour, top, top], segments, glow, wear, rot_deg)


## A frustum drum with a chamfered lip, wider at `r0` below than `r1` above.
func frustum(at: Vector3, r0: float, r1: float, height: float, colour: Color, segments: int = SEGMENTS,
		glow: float = 0.0) -> void:
	lathe(at, PackedVector2Array([Vector2(r0, 0.0), Vector2(r1, height), Vector2(0.0, height)]), colour, [], segments, glow)


## A dome sitting on `at`, `rise` high.
func dome(at: Vector3, radius: float, rise: float, colour: Color, segments: int = SEGMENTS, rings: int = 5,
		glow: float = 0.0) -> void:
	var profile := PackedVector2Array()
	for i: int in range(rings + 1):
		var angle: float = 0.5 * PI * float(i) / float(rings)
		profile.append(Vector2(radius * cos(angle), rise * sin(angle)))
	lathe(at, profile, colour, [], segments, glow)


## A ball centred on `at`.
func ball(at: Vector3, radius: float, colour: Color, segments: int = 10, glow: float = 0.0) -> void:
	var profile := PackedVector2Array()
	var rings: int = 6
	for i: int in range(rings + 1):
		var angle: float = PI * (float(i) / float(rings) - 0.5)
		profile.append(Vector2(radius * cos(angle), radius * sin(angle)))
	lathe(at, profile, colour, [], segments, glow, 0.0)


## A thin pole (a round rod, ends capped) from `from` to `to`.
func rod(from: Vector3, to: Vector3, radius: float, colour: Color, segments: int = 8) -> void:
	var length: float = from.distance_to(to)
	var up: Vector3 = (to - from) / maxf(length, 0.0001)
	var axis: Vector3 = Vector3.UP.cross(up)
	var turn: Basis = Basis.IDENTITY if axis.length() < 0.0001 else Basis(axis.normalized(), Vector3.UP.angle_to(up))
	var key: String = "%.4f|%.4f|%d|%s" % [radius, length, segments, colour.to_html()]
	if not _rods.has(key):
		var piece := MoonKit.new(dust)
		piece.can(Vector3.ZERO, radius, length, colour, radius * 0.5, segments, 0.0, Color(0, 0, 0, 0), 0.0)
		_rods[key] = piece._matte
	var source: _Bucket = _rods[key]
	var start: int = _matte.vertices.size()
	_matte.vertices.append_array(Transform3D(turn, from) * source.vertices)
	_matte.normals.append_array(Transform3D(turn, Vector3.ZERO) * source.normals)
	_matte.colours.append_array(source.colours)
	for idx: int in source.indices:
		_matte.indices.append(start + idx)
	_mark(_matte, start)


## Joins the lot into one mesh: surface 0 is painted, the rest are the lit colours.
func finish() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not _matte.vertices.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(_matte, true))
		mesh.surface_set_material(mesh.get_surface_count() - 1, paint())
	var keys: Array = _glows.keys()
	keys.sort()
	for key: Variant in keys:
		var entry: Dictionary = _glows[key]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(entry["bucket"] as _Bucket, false))
		mesh.surface_set_material(mesh.get_surface_count() - 1, TunnelLook.glow_mat(entry["colour"] as Color, entry["energy"] as float))
	return mesh


static func triangles(mesh: Mesh) -> int:
	var total: int = 0
	for surface: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface)
		total += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total


func _arrays(bucket: _Bucket, with_colour: bool) -> Array:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = bucket.vertices
	arrays[Mesh.ARRAY_NORMAL] = bucket.normals
	if with_colour:
		arrays[Mesh.ARRAY_COLOR] = bucket.colours
	arrays[Mesh.ARRAY_INDEX] = bucket.indices
	return arrays


func _bucket(colour: Color, glow: float) -> _Bucket:
	if glow <= 0.0:
		return _matte
	var key: String = "%s|%.3f" % [colour.to_html(false), glow]
	if not _glows.has(key):
		_glows[key] = {"colour": colour, "energy": glow, "bucket": _Bucket.new()}
	return (_glows[key] as Dictionary)["bucket"] as _Bucket


## The box round each part, in the order they were added.
func part_boxes() -> Array[AABB]:
	return _parts


func _mark(bucket: _Bucket, from_vertex: int) -> void:
	if bucket.vertices.size() <= from_vertex:
		return
	var low: Vector3 = bucket.vertices[from_vertex]
	var high: Vector3 = low
	for point: Vector3 in bucket.vertices.slice(from_vertex):
		low = low.min(point)
		high = high.max(point)
	_parts.append(AABB(low, high - low))


## One lit vertex colour: dust on the foot, light on top, shade underneath.
func _shade(base: Color, world_y: float, normal_y: float, wear: float) -> Color:
	var shade: Color = base
	if normal_y > 0.5:
		shade = shade.lerp(Color.WHITE, TOP_LIGHT)
	elif normal_y < -0.5:
		shade = shade.lerp(Color.BLACK, UNDER_SHADE)
	var rise: float = clampf(1.0 - world_y / DUST_RISE_M, 0.0, 1.0)
	return shade.lerp(dust, rise * rise * DUST_MAX * wear)


func _emit(bucket: _Bucket, vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		xform: Transform3D, colour: Color, painted: bool, wear: float) -> void:
	var start: int = bucket.vertices.size()
	var points: PackedVector3Array = xform * vertices
	var turned: PackedVector3Array = Transform3D(xform.basis, Vector3.ZERO) * normals
	bucket.vertices.append_array(points)
	bucket.normals.append_array(turned)
	for i: int in range(points.size()):
		bucket.colours.append(_shade(colour, points[i].y, turned[i].y, wear) if painted else colour)
	for idx: int in indices:
		bucket.indices.append(start + idx)
	_mark(bucket, start)


## One triangle, wound the way the engine wants (clockwise seen from outside).
func _tri(bucket: _Bucket, points: Array, normals: Array, colour: Color, painted: bool, wear: float) -> void:
	var p0: Vector3 = points[0]
	var p1: Vector3 = points[1]
	var p2: Vector3 = points[2]
	var outward: Vector3 = (normals[0] as Vector3) + (normals[1] as Vector3) + (normals[2] as Vector3)
	var flip: bool = (p1 - p0).cross(p2 - p0).dot(outward) > 0.0
	var start: int = bucket.vertices.size()
	for i: int in range(3):
		var normal: Vector3 = normals[i]
		var point: Vector3 = points[i]
		bucket.vertices.append(point)
		bucket.normals.append(normal)
		bucket.colours.append(_shade(colour, point.y, normal.y, wear) if painted else colour)
	if flip:
		bucket.indices.append_array(PackedInt32Array([start, start + 2, start + 1]))
	else:
		bucket.indices.append_array(PackedInt32Array([start, start + 1, start + 2]))
