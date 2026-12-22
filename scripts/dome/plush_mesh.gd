class_name PlushMesh
extends RefCounted
## Collects round shapes into one mesh with one surface, each corner bound to one bone: balls,
## zones and caps of balls, fat limbs, sleeves around limbs, loops of yarn and small gems.
## What a corner is made of goes with it (colour, how long its fur is, and its `kind`), so
## one material draws the whole spider in one go (PlushSpider).

## What a part is made of: felt, polished metal, a wet eye, the light in an eye, a gem.
const FELT: float = 0.0
const METAL: float = 0.5
const EYE: float = 1.0
const SHINE: float = 2.0
const GEM: float = 3.0

## The bone, fur length (0.0 to 1.0) and kind of the shapes added next.
var bone: int = 0
var fuzz: float = 1.0
var kind: float = FELT

var _at := PackedVector3Array()
var _normal := PackedVector3Array()
var _color := PackedColorArray()
## The corner's own place and kind again, for the fur and the grain: they must not move with a bone.
var _rest := PackedFloat32Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _index := PackedInt32Array()


func triangles() -> int:
	@warning_ignore("integer_division")
	return _index.size() / 3


## A ball of radii `r` at `c`, its poles along `turn`'s Y. `from` and `to` keep only a part of
## the way from the top pole to the bottom one: a cap, or a belt around it.
func ball(c: Vector3, r: Vector3, color: Color, around: int = 12, rings: int = 6, turn: Basis = Basis.IDENTITY,
		from: float = 0.0, to: float = 1.0) -> void:
	var rows: Array[int] = []
	for ring: int in rings + 1:
		var down: float = PI * lerpf(from, to, float(ring) / float(rings))
		if is_zero_approx(sin(down)):
			var pole := Vector3(0.0, cos(down), 0.0)
			rows.append(_point(c + turn * (pole * r), turn * pole, color))
			continue
		rows.append(_at.size())
		for i: int in around:
			var angle: float = TAU * float(i) / float(around)
			var unit := Vector3(sin(down) * cos(angle), cos(down), -sin(down) * sin(angle))
			_point(c + turn * (unit * r), (turn * (unit / r)).normalized(), color)
	for ring: int in rings:
		_join(rows[ring], _is_pole(ring, rings, from, to), rows[ring + 1], _is_pole(ring + 1, rings, from, to), around)


## A fat limb from `a` to `b`, round at both ends, `ra` thick at `a` and `rb` at `b`. `bands`
## paint stretches of it another colour: each is [from, to, colour] in parts of the way along,
## in order and not overlapping. A band's edge is sharp.
func limb(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, around: int = 8, bands: Array = []) -> void:
	var along: Basis = facing(a, b)
	# Stretches of one colour: [from, to, colour].
	var runs: Array[Array] = []
	var done: float = 0.0
	for band: Array in bands:
		if float(band[0]) > done:
			runs.append([done, float(band[0]), color])
		runs.append([float(band[0]), float(band[1]), band[2]])
		done = float(band[1])
	if done < 1.0:
		runs.append([done, 1.0, color])
	var first: Color = runs[0][2]
	var last: Color = runs[runs.size() - 1][2]
	var cap_a: Array[int] = [_point(a - along.y * ra, -along.y, first), _ring(a, along, ra, -0.7071, 0.7071, first, around),
		_ring(a, along, ra, 0.0, 1.0, first, around)]
	_join(cap_a[1], false, cap_a[0], true, around)
	_join(cap_a[2], false, cap_a[1], false, around)
	for run: Array in runs:
		var from: float = run[0]
		var to: float = run[1]
		var lower: int = _ring(a.lerp(b, from), along, lerpf(ra, rb, from), 0.0, 1.0, run[2], around)
		var upper: int = _ring(a.lerp(b, to), along, lerpf(ra, rb, to), 0.0, 1.0, run[2], around)
		_join(upper, false, lower, false, around)
	var cap_b: Array[int] = [_ring(b, along, rb, 0.0, 1.0, last, around), _ring(b, along, rb, 0.7071, 0.7071, last, around),
		_point(b + along.y * rb, along.y, last)]
	_join(cap_b[1], false, cap_b[0], false, around)
	_join(cap_b[2], true, cap_b[1], false, around)


## A loop of yarn: `share` of a circle of `radius` in `turn`'s XY plane, `thick` through.
func loop(c: Vector3, turn: Basis, radius: float, thick: float, color: Color, share: float = 0.6,
		steps: int = 5, around: int = 4) -> void:
	var rows: Array[int] = []
	for step: int in steps + 1:
		var angle: float = TAU * share * (float(step) / float(steps) - 0.5) + PI / 2.0
		var out: Vector3 = turn * Vector3(cos(angle), sin(angle), 0.0)
		rows.append(_at.size())
		for i: int in around:
			var side: float = TAU * float(i) / float(around)
			var unit: Vector3 = out * cos(side) + turn.z * sin(side)
			_point(c + out * radius + unit * thick, unit, color)
	for step: int in steps:
		_join(rows[step + 1], false, rows[step], false, around)


## A small cut stone, its long way along `turn`'s Y. Flat faces.
func gem(c: Vector3, turn: Basis, r: Vector3, color: Color) -> void:
	var tips: Array[Vector3] = [Vector3.UP, Vector3.DOWN]
	var waist: Array[Vector3] = [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
	for tip: Vector3 in tips:
		for i: int in waist.size():
			var corners: Array[Vector3] = [tip, waist[i], waist[(i + 1) % 4]]
			if tip == Vector3.UP:
				corners.reverse()
			var face: Vector3 = (turn * ((corners[0] + corners[1] + corners[2]) / r)).normalized()
			# Each face a little lighter or darker, as a stone's are.
			var lit: Color = color.lightened(0.25) if (i + int(tip.y > 0.0)) % 2 == 0 else color
			for corner: Vector3 in corners:
				_index.append(_point(c + turn * (corner * r), face, lit))


## The mesh. Its only surface has `material`.
func commit(material: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _at
	arrays[Mesh.ARRAY_NORMAL] = _normal
	arrays[Mesh.ARRAY_COLOR] = _color
	arrays[Mesh.ARRAY_CUSTOM0] = _rest
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, material)
	return mesh


## A basis whose Y runs from `a` to `b`.
static func facing(a: Vector3, b: Vector3) -> Basis:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


static func _is_pole(ring: int, rings: int, from: float, to: float) -> bool:
	return is_zero_approx(sin(PI * lerpf(from, to, float(ring) / float(rings))))


## A ring of `around` points about `middle`, `thick` out, leaning `up` along the limb.
func _ring(middle: Vector3, along: Basis, thick: float, up: float, out: float, color: Color, around: int) -> int:
	var start: int = _at.size()
	for i: int in around:
		var angle: float = TAU * float(i) / float(around)
		var unit: Vector3 = (along.x * cos(angle) - along.z * sin(angle)) * out + along.y * up
		_point(middle + unit * thick, unit, color)
	return start


func _point(at: Vector3, normal: Vector3, color: Color) -> int:
	_at.append(at)
	_normal.append(normal)
	var lit: Color = color.srgb_to_linear()
	lit.a = fuzz if kind == FELT else 0.0
	_color.append(lit)
	_rest.append_array([at.x, at.y, at.z, kind])
	_bones.append_array([bone, 0, 0, 0])
	_weights.append_array([1.0, 0.0, 0.0, 0.0])
	return _at.size() - 1


## Skin between two rows of `around` points, either of which may be one point (a pole).
## Seen from outside, `upper` is the row on the left when the rows run to the right.
func _join(upper: int, upper_pole: bool, lower: int, lower_pole: bool, around: int) -> void:
	for i: int in around:
		var next: int = (i + 1) % around
		var a: int = upper if upper_pole else upper + i
		var b: int = upper if upper_pole else upper + next
		var c: int = lower if lower_pole else lower + i
		var d: int = lower if lower_pole else lower + next
		if not lower_pole:
			_index.append_array([a, d, c])
		if not upper_pole:
			_index.append_array([a, b, d])
