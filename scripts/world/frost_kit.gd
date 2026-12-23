class_name FrostKit
extends MoonKit
## MoonKit with softer shapes for Frostline Base: boxes with truly round edges, cushions, smooth turned parts, tubes, and
## sheets of snow that follow what they lie on. The same one painted material and the same shared glows.
## Every shape goes through `frame`, so a small thing (a boot, a bag) can be built upright and then set down at an angle.

const SNOW := Color(0.90, 0.94, 0.97)
const RIME := Color(0.74, 0.87, 0.94)
## Rime climbs this far up a side that faces away from the sun (+x), and hides at most this much of the paint.
const RIME_RISE_M: float = 1.3
const RIME_MAX: float = 0.55

var frame := Transform3D.IDENTITY
## Above 0: faces turned up more steeply than this are painted as lying snow.
var snow_above: float = 0.0
## Whether the shaded side takes rime.
var rimed: bool = true
## A second colour for the faces turned this way (a wall's lining); none when the way is zero.
var lining_way := Vector3.ZERO
var lining := Color.WHITE

## Nothing goes lower than this: a drift or a mound ends flat on the ground.
var floor_y: float = -INF

## Faces turned this way are left out: a cushion's side that is pressed against its neighbour, or a back nobody can see.
var unseen: Array[Vector3] = []

var _normal := Vector3.UP


## A box with round edges of `radius`, whose faces swell out by `bulge` in the middle.
func round_box(at: Vector3, size: Vector3, radius: float, colour: Color, rot_deg: Vector3 = Vector3.ZERO, bulge: float = 0.0,
		mid: int = 1, seg: int = 2, glow: float = 0.0, wear: float = 1.0) -> void:
	var half: Vector3 = size * 0.5
	var r: float = clampf(radius, 0.004, minf(half.x, minf(half.y, half.z)) * 0.98)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for axis: int in range(3):
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		var us: PackedFloat32Array = _samples(half[u], r, seg, mid)
		var vs: PackedFloat32Array = _samples(half[v], r, seg, mid)
		for way: float in [-1.0, 1.0]:
			var first: int = points.size()
			for pu: float in us:
				for pv: float in vs:
					var cube := Vector3.ZERO
					cube[axis] = way * half[axis]
					cube[u] = pu
					cube[v] = pv
					var inner: Vector3 = cube.clamp(Vector3.ONE * r - half, half - Vector3.ONE * r)
					var normal: Vector3 = (cube - inner).normalized()
					var point: Vector3 = inner + normal * r
					if bulge > 0.0:
						var a: float = pu / half[u]
						var b: float = pv / half[v]
						point[axis] += way * bulge * (1.0 - a * a) * (1.0 - b * b)
						normal[u] += 2.0 * bulge * a / half[u] * (1.0 - b * b) * absf(normal[axis])
						normal[v] += 2.0 * bulge * b / half[v] * (1.0 - a * a) * absf(normal[axis])
					points.append(point)
					normals.append(normal.normalized())
			_grid(indices, first, us.size(), vs.size())
	_push(points, normals, indices, colour, _place(at, rot_deg), false, glow, wear)


## A smooth turned part: `profile` is (radius, height) from the bottom up, `colours` one per band. Bands that meet at a gentle
## angle are shaded as one curve; a sharp corner stays a corner.
func turned(at: Vector3, profile: Array[Vector2], colour: Color, rot_deg: Vector3 = Vector3.ZERO, colours: Array[Color] = [],
		segments: int = 16, glow: float = 0.0, wear: float = 1.0) -> void:
	_turn(_place(at, rot_deg), profile, colour, colours, segments, glow, wear)


func _turn(where: Transform3D, profile: Array[Vector2], colour: Color, colours: Array[Color], segments: int, glow: float, wear: float) -> void:
	var slopes: Array[Vector2] = []
	for band: int in range(profile.size() - 1):
		var edge: Vector2 = profile[band + 1] - profile[band]
		slopes.append(Vector2(edge.y, -edge.x).normalized())
	for band: int in range(slopes.size()):
		var low: Vector2 = slopes[band]
		var high: Vector2 = slopes[band]
		if band > 0 and slopes[band - 1].dot(slopes[band]) > 0.6:
			low = (slopes[band - 1] + slopes[band]).normalized()
		if band < slopes.size() - 1 and slopes[band + 1].dot(slopes[band]) > 0.6:
			high = (slopes[band + 1] + slopes[band]).normalized()
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		for k: int in range(segments + 1):
			var angle: float = TAU * float(k) / float(segments)
			var way := Vector3(cos(angle), 0.0, sin(angle))
			points.append(way * profile[band].x + Vector3.UP * profile[band].y)
			points.append(way * profile[band + 1].x + Vector3.UP * profile[band + 1].y)
			normals.append(way * low.x + Vector3.UP * low.y)
			normals.append(way * high.x + Vector3.UP * high.y)
		_grid(indices, 0, segments + 1, 2)
		_push(points, normals, indices, colour if colours.is_empty() else colours[mini(band, colours.size() - 1)], where, false, glow, wear)


## A round stick from `from` to `to`, thinner at the far end if `tip` says so.
func stick(from: Vector3, to: Vector3, radius: float, colour: Color, segments: int = 8, tip: float = -1.0) -> void:
	var up: Vector3 = to - from
	var length: float = up.length()
	var far: float = radius if tip < 0.0 else tip
	var turn := Basis(Quaternion(Vector3.UP, up / length)) if absf(up.y / length) < 0.9999 else Basis.from_euler(Vector3(0.0 if up.y > 0.0 else PI, 0.0, 0.0))
	var soft: float = minf(radius * 0.5, length * 0.2)
	_turn(frame * Transform3D(turn, from), [Vector2(0.0, 0.0), Vector2(radius * 0.8, 0.0), Vector2(radius, soft), Vector2(maxf(far, 0.002), length - soft * 0.5), Vector2(far * 0.6, length), Vector2(0.0, length)],
		colour, [], segments, 0.0, 0.0)


## An icicle hanging from `at`.
func icicle(at: Vector3, length: float, radius: float = 0.03) -> void:
	_turn(frame * Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), at + Vector3.UP * 0.02), [Vector2(radius, 0.0), Vector2(radius * 0.72, length * 0.35), Vector2(radius * 0.3, length * 0.8), Vector2(0.0, length)],
		RIME, [], 7, 0.0, 0.0)


## A ring: `reach` from the middle to the tube's core, `thick` the tube's own radius. Lies flat; `rot_deg` stands it up.
func ring(at: Vector3, reach: float, thick: float, colour: Color, rot_deg: Vector3 = Vector3.ZERO, segments: int = 20, sides: int = 7, wear: float = 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k: int in range(segments + 1):
		var a: float = TAU * float(k) / float(segments)
		var out := Vector3(cos(a), 0.0, sin(a))
		for s: int in range(sides + 1):
			var b: float = TAU * float(s) / float(sides)
			var normal: Vector3 = out * cos(b) + Vector3.UP * sin(b)
			points.append(out * reach + normal * thick)
			normals.append(normal)
	_grid(indices, 0, segments + 1, sides + 1)
	_push(points, normals, indices, colour, _place(at, rot_deg), false, 0.0, wear)


## A bent pipe through `path`, with round ends.
func tube(path: Array[Vector3], radius: float, colour: Color, sides: int = 8, wear: float = 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var across := Vector3.ZERO
	for i: int in range(path.size()):
		var ahead: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if across == Vector3.ZERO:
			across = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT).normalized()
		across = (across - ahead * across.dot(ahead)).normalized()
		var other: Vector3 = ahead.cross(across)
		for s: int in range(sides + 1):
			var b: float = TAU * float(s) / float(sides)
			var normal: Vector3 = across * cos(b) + other * sin(b)
			points.append(path[i] + normal * radius)
			normals.append(normal)
	_grid(indices, 0, path.size(), sides + 1)
	_push(points, normals, indices, colour, frame, false, 0.0, wear)
	lump(path[0], Vector3.ONE * radius, colour, Vector3.ZERO, 8, 0.0, 0, wear)
	lump(path[-1], Vector3.ONE * radius, colour, Vector3.ZERO, 8, 0.0, 0, wear)


## An egg of half-size `half`, made uneven by `rough` (a share of its size) and, with `cuts`, chipped flat like a boulder.
func lump(at: Vector3, half: Vector3, colour: Color, rot_deg: Vector3 = Vector3.ZERO, segments: int = 12, rough: float = 0.0,
		seed_number: int = 0, wear: float = 0.0, cuts: int = 0, glow: float = 0.0) -> void:
	var rings: int = maxi(segments / 2, 4)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var faces: Array[Vector3] = []
	for i: int in range(cuts):
		var turn: float = TAU * (float(i) + 0.6 * _noise(i, seed_number)) / float(cuts)
		var tilt: float = lerpf(-0.1, 0.75, _noise(i + 40, seed_number))
		faces.append(Vector3(cos(turn) * cos(tilt), sin(tilt), sin(turn) * cos(tilt)))
	for i: int in range(rings + 1):
		var up: float = PI * (float(i) / float(rings) - 0.5)
		for k: int in range(segments + 1):
			var angle: float = TAU * float(k % segments) / float(segments)
			var way := Vector3(cos(up) * cos(angle), sin(up), cos(up) * sin(angle))
			var reach: float = 1.0 + rough * (sin(way.x * 3.1 + float(seed_number)) + sin(way.z * 3.7 + float(seed_number) * 1.7) + sin(way.y * 4.3 + float(seed_number) * 2.3)) / 3.0
			for face: Vector3 in faces:
				var toward: float = way.dot(face)
				if toward > 0.01:
					reach = minf(reach, 0.8 / toward)
			points.append(way * reach * half)
			normals.append((way / half).normalized())
	_grid(indices, 0, rings + 1, segments + 1)
	_push(points, normals, indices, colour, _place(at, rot_deg), rough > 0.0 or cuts > 0, glow, wear)


## A soft sheet over `shape`, which gives a point for (u, v), each 0 to 1. `outward` is roughly the way it faces.
func sheet(shape: Callable, colour: Color, across: int, along: int, outward: Vector3 = Vector3.UP, wear: float = 0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i: int in range(across + 1):
		for j: int in range(along + 1):
			points.append(shape.call(float(i) / float(across), float(j) / float(along)))
			normals.append(outward)
	_grid(indices, 0, across + 1, along + 1)
	_push(points, normals, indices, colour, frame, true, 0.0, wear)


## Snow blown against a wall's foot, from `from` to `to`, running out along `out`: steep at the wall, a long thin tail.
func bank(from: Vector3, to: Vector3, out: Vector3, height: float, reach: float, seed_number: int) -> void:
	sheet(func(u: float, v: float) -> Vector3:
		var ends: float = pow(sin(PI * clampf(u, 0.0, 1.0)), 0.45)
		var lift: float = height * ends * (0.78 + 0.22 * sin(u * 7.0 + float(seed_number)))
		var far: float = reach * (0.35 + 0.65 * ends) * (0.86 + 0.09 * sin(u * 11.0 + float(seed_number) * 2.0) + 0.05 * sin(u * 23.0 + float(seed_number)))
		return from.lerp(to, u) + out * (far * v - 0.06) + Vector3.UP * (lift * pow(1.0 - v, 2.6) * (0.9 + 0.1 * sin(u * 17.0 + v * 5.0 + float(seed_number))) + 0.07 * ends * (1.0 - v * v) - 0.02 * v)
	, SNOW, 16, 8)


## A pillow of snow lying on a flat top of `size` (across, along), its edges tucked down on `at`.
func snow_cap(at: Vector3, size: Vector2, thick: float, seed_number: int, across: int = 10, along: int = 6) -> void:
	sheet(func(u: float, v: float) -> Vector3:
		var a: float = u * 2.0 - 1.0
		var b: float = v * 2.0 - 1.0
		# An uneven outline: the square of (a, b) is pulled round, then the edge wanders.
		var round_a: float = a * sqrt(1.0 - 0.32 * b * b)
		var round_b: float = b * sqrt(1.0 - 0.32 * a * a)
		var edge: float = 1.0 + 0.08 * sin(a * 5.0 + b * 4.0 + float(seed_number))
		var rise: float = pow(maxf((1.0 - pow(absf(a), 4.0)) * (1.0 - pow(absf(b), 4.0)), 0.0), 0.5)
		return at + Vector3(round_a * size.x * 0.5 * edge, thick * rise * (0.85 + 0.15 * sin(a * 6.0 + float(seed_number) * 1.3)) - 0.012, round_b * size.y * 0.5 * edge)
	, SNOW, across, along)


## A flat plate cut to `outline` (seen from the front, +z), `thick` deep.
func plate(at: Vector3, outline: Array[Vector2], thick: float, colour: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var points := PackedVector3Array([Vector3(0.0, 0.0, thick * 1.25)])
	var normals := PackedVector3Array([Vector3.BACK])
	var indices := PackedInt32Array()
	var count: int = outline.size()
	for i: int in range(count):
		points.append(Vector3(outline[i].x, outline[i].y, thick) * Vector3(0.9, 0.9, 1.0))
		normals.append(Vector3.BACK)
		points.append(Vector3(outline[i].x, outline[i].y, thick * 0.6))
		normals.append(Vector3(outline[i].x, outline[i].y, 0.05).normalized())
		points.append(Vector3(outline[i].x, outline[i].y, 0.0))
		normals.append(Vector3(outline[i].x, outline[i].y, 0.0).normalized())
	for i: int in range(count):
		var a: int = 1 + i * 3
		var b: int = 1 + ((i + 1) % count) * 3
		indices.append_array(PackedInt32Array([0, a, b, a, a + 1, b, b, a + 1, b + 1, a + 1, a + 2, b + 1, b + 1, a + 2, b + 2]))
	_push(points, normals, indices, colour, _place(at, rot_deg), false, 0.0, 0.0)


# --- Underneath -----------------------------------------------------------------

func _place(at: Vector3, rot_deg: Vector3) -> Transform3D:
	return frame * Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z))), at)


static func _noise(i: int, seed_number: int) -> float:
	return float(MoonLook.hash_int(i, seed_number, 73) % 1000) / 1000.0


## Where to cut one side of a round box: the round of the edge in `seg` steps, the flat between in `mid`.
static func _samples(half: float, r: float, seg: int, mid: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in range(seg, -1, -1):
		out.append(r - half - r * tan(PI * 0.25 * float(i) / float(seg)))
	for i: int in range(1, mid):
		out.append(lerpf(r - half, half - r, float(i) / float(mid)))
	for i: int in range(seg + 1):
		out.append(half - r + r * tan(PI * 0.25 * float(i) / float(seg)))
	return out


static func _grid(indices: PackedInt32Array, first: int, rows: int, columns: int) -> void:
	for i: int in range(rows - 1):
		for j: int in range(columns - 1):
			var a: int = first + i * columns + j
			var b: int = a + columns
			indices.append_array(PackedInt32Array([a, a + 1, b, b, a + 1, b + 1]))


## Turns every triangle to face the way its normals say, drops the flat ones, works out soft normals if `soft`, and adds the lot.
func _push(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, colour: Color, where: Transform3D,
		soft: bool, glow: float, wear: float) -> void:
	var kept := PackedInt32Array()
	var sums: Dictionary = {}
	for i: int in range(0, indices.size(), 3):
		var a: int = indices[i]
		var b: int = indices[i + 1]
		var c: int = indices[i + 2]
		var cross: Vector3 = (points[b] - points[a]).cross(points[c] - points[a])
		if cross.length_squared() < 1e-14:
			continue
		if cross.dot(normals[a] + normals[b] + normals[c]) > 0.0:
			kept.append_array(PackedInt32Array([a, c, b]))
		else:
			kept.append_array(PackedInt32Array([a, b, c]))
			cross = -cross
		if soft:
			for corner: int in [a, b, c]:
				var key := Vector3i(points[corner] * 5000.0)
				sums[key] = (sums.get(key, Vector3.ZERO) as Vector3) + cross
	if soft:
		for i: int in range(points.size()):
			var sum: Vector3 = sums.get(Vector3i(points[i] * 5000.0), normals[i])
			normals[i] = sum.normalized()
	_emit(_bucket(colour, glow), points, normals, kept, where, colour, glow <= 0.0, wear)


func _emit(bucket: _Bucket, vertices: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		xform: Transform3D, colour: Color, painted: bool, wear: float) -> void:
	var start: int = bucket.vertices.size()
	for i: int in range(vertices.size()):
		var point: Vector3 = xform * vertices[i]
		point.y = maxf(point.y, floor_y)
		_normal = (xform.basis * normals[i]).normalized()
		bucket.vertices.append(point)
		bucket.normals.append(_normal)
		bucket.colours.append(_shade(colour, point.y, _normal.y, wear) if painted else colour)
	# The camera always looks down, so faces turned straight at the ground are left out, and so is what the floor pressed flat.
	for i: int in range(0, indices.size(), 3):
		var a: int = start + indices[i]
		var b: int = start + indices[i + 1]
		var c: int = start + indices[i + 2]
		if maxf(bucket.normals[a].y, maxf(bucket.normals[b].y, bucket.normals[c].y)) < -0.8:
			continue
		if unseen.any(func(way: Vector3) -> bool: return bucket.normals[a].dot(way) > 0.6 and bucket.normals[b].dot(way) > 0.6 and bucket.normals[c].dot(way) > 0.6):
			continue
		if (bucket.vertices[b] - bucket.vertices[a]).cross(bucket.vertices[c] - bucket.vertices[a]).length_squared() < 1e-14:
			continue
		bucket.indices.append_array(PackedInt32Array([a, b, c]))
	_mark(bucket, start)


## MoonKit's shading, with the lining, the rime on the shaded side and the snow on top.
func _shade(base: Color, world_y: float, normal_y: float, wear: float) -> Color:
	var paint_colour: Color = base
	if lining_way != Vector3.ZERO and _normal.dot(lining_way) > 0.3:
		paint_colour = lining
	var shade: Color = super(paint_colour, world_y, normal_y, wear)
	if rimed and wear > 0.0 and _normal.x > 0.0:
		shade = shade.lerp(RIME, _normal.x * clampf(1.0 - world_y / RIME_RISE_M, 0.0, 1.0) * RIME_MAX * wear)
	if snow_above > 0.0:
		shade = shade.lerp(SNOW, smoothstep(snow_above, snow_above + 0.22, normal_y))
	return shade
