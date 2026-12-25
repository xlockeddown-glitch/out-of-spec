class_name PadProps
extends RefCounted
## The pads the rover parks on: a rounded rim with worn slabs inside it, seated in packed earth.
## Everything is drawn into one or two meshes with painted corners, so a pad costs no more than two
## draw calls. Sizes are [PLACEHOLDER]s inside the old 4 m by 4 m outline, which GroundPieces lays its shade and earth round.

const HALF_M: float = 2.0
const ROUND_M: float = 0.92
## The slabs lie this far inside the outline, within the rim.
const FIELD_IN_M: float = 0.35
const GAP_M: float = 0.045
## Paint and studs stand this far over the slab under them. Closer than a centimeter, layers flicker.
const PAINT_M: float = 0.012

const EARTH := Color("#8f6248")
const EARTH_TOP := Color("#b98a5e")
const PEBBLE := Color("#c3a58c")
const JOINT := Color("#8d6d52")
const DUST := Color("#c1925f")
const SCUFF := Color("#a88865")
const SLABS: Array[Color] = [Color("#dfc798"), Color("#d6bd8f"), Color("#e4cfa4")]
const TEAL := Color("#438f95")

static var _made: Dictionary[String, ArrayMesh] = {}
static var _paints: Dictionary[Color, StandardMaterial3D] = {}

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var order := PackedInt32Array()
## Painted corners are multiplied by the material's own color, so they are divided by it here.
var base := Color.WHITE


static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.roughness = TunnelLook.MATTE_ROUGHNESS
		_paints[color] = made
	return _paints[color]


## A mesh drawn once by `draw` and kept, in the paint of `color`. Its key names every size and color it is drawn with.
static func made(key: String, color: Color, draw: Callable) -> ArrayMesh:
	if not _made.has(key):
		var kit := new()
		kit.base = color
		draw.call(kit)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = kit.points
		arrays[Mesh.ARRAY_NORMAL] = kit.normals
		arrays[Mesh.ARRAY_COLOR] = kit.colors
		arrays[Mesh.ARRAY_INDEX] = kit.order
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, paint(color))
		_made[key] = mesh
	return _made[key]


## A marker pad's coral body: the mesh of the slab itself, whose top is at `top`.
static func marker_body(coral: Color, top: float) -> ArrayMesh:
	return made(str("marker body ", [coral, top]), coral, func(kit: PadProps) -> void: kit.rim(coral, top, top + 0.02))


## What lies in and round that body: two rows of worn slabs, two parking lines and four studs.
static func marker_top(cream: Color, gold: Color, ink: Color, top: float) -> ArrayMesh:
	return made(str("marker top ", [cream, gold, ink, top]), cream, func(kit: PadProps) -> void:
		kit.seat(top, 0.42)
		kit.slabs(PackedFloat32Array([0.0]), PackedFloat32Array([-0.58, 0.60]), top, 0.8)
		for side: float in [-1.0, 1.0]:
			for part: Vector2 in [Vector2(-1.30, -0.66), Vector2(-0.50, 0.52), Vector2(0.68, 1.30)]:
				kit.stripe(Vector3(side * 1.1, top + PAINT_M, (part.x + part.y) * 0.5), Vector2(0.16, part.y - part.x), 0.0, gold.lerp(SLABS[0], 0.18))
			for end: float in [-1.0, 1.0]:
				kit.disc(Vector3(side * 1.40, top + 0.018, end * 1.38), 0.095, ink, 8))


## A calibration pad: four slabs with a round target on them.
static func cal_pad(coral: Color, gold: Color, ink: Color) -> ArrayMesh:
	const TOP: float = 0.058
	return made(str("cal ", [coral, gold, ink]), Color.WHITE, func(kit: PadProps) -> void:
		kit.rim(coral, TOP, 0.080)
		kit.seat(TOP, 0.09)
		kit.slabs(PackedFloat32Array([0.0]), PackedFloat32Array([0.0]), TOP, 0.0)
		kit.target(TOP)
		kit.disc(Vector3(0, 0.094, 0), 0.40, coral, 20)
		for i: int in 4:
			var way := Vector2.from_angle(PI * 0.5 * i)
			kit.stripe(Vector3(way.x * 0.8, 0.094, way.y * 0.8), Vector2(0.15, 0.34), PI * 0.5 - PI * 0.5 * i, ink)
			kit.disc(Vector3(way.x, 0.0, way.y).rotated(Vector3.UP, PI * 0.25) * 1.86 + Vector3.UP * (TOP + 0.018), 0.12, gold, 10))


## A pad before a way in: a teal rim, and two broad arrows over three rows of slabs.
static func entrance_pad(gold: Color, ink: Color) -> ArrayMesh:
	const TOP: float = 0.058
	return made(str("entrance ", [gold, ink]), Color.WHITE, func(kit: PadProps) -> void:
		kit.rim(TEAL, TOP, 0.080)
		kit.seat(TOP, 0.09)
		kit.slabs(PackedFloat32Array([-0.62, 0.62]), PackedFloat32Array([0.0]), TOP, 0.55)
		for row: float in [-0.46, 0.38]:
			for side: float in [-1.0, 1.0]:
				kit.stripe(Vector3(side * 0.42, TOP + 0.024, row + 0.10), Vector2(0.27, 1.14), PI * 0.5 - side * 0.61, ink)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				kit.disc(Vector3(x * 1.32, TOP + 0.018, z * 1.32), 0.12, gold, 10))


# --- The parts ----------------------------------------------------------------

## A square with round corners, `inset` inside the outline; three points along each side let it wander.
static func outline(inset: float, y: float, wobble: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var half: float = HALF_M - inset
	var bend: float = maxf(ROUND_M - inset, 0.12)
	for corner: int in 4:
		var middle: Vector2 = Vector2.ONE.rotated(corner * PI * 0.5) * (half - bend)
		for i: int in 6:
			var at: Vector2 = middle + Vector2.from_angle((corner + i / 5.0) * PI * 0.5) * bend
			out.append(Vector3(at.x, y, at.y))
		for i: int in 3:
			var from: Vector2 = Vector2(half, half - bend).rotated((corner + 1) * PI * 0.5)
			var to: Vector2 = Vector2(half, bend - half).rotated((corner + 1) * PI * 0.5)
			var at: Vector2 = to.lerp(from, (i + 1) * 0.25)
			out.append(Vector3(at.x, y, at.y))
	if wobble > 0.0:
		for i: int in out.size():
			var by: float = 0.5 + 0.5 * sin(i * 2.4)
			out[i] = Vector3(out[i].x * (1.0 - by * wobble * 0.5), out[i].y + by * wobble, out[i].z * (1.0 - by * wobble * 0.5))
	return out


## The raised rim: up out of the earth, over a round back and down to the slabs.
func rim(tint: Color, top: float, back: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.10, -0.15 if top > 0.1 else -0.05), Vector2(0.10, top - 0.05), Vector2(0.122, back - 0.018), Vector2(0.17, back), Vector2(0.24, back), Vector2(0.295, back - 0.014), Vector2(0.33, top - 0.03)]:
		rows.append(outline(step.x, step.y))
	sheet(rows, func(at: Vector3) -> Color:
		var worn: float = smoothstep(0.35, 0.95, sin(at.x * 3.1 + at.z * 1.3) * sin(at.z * 2.7 - at.x)) * 0.22
		return tint.darkened(lerpf(0.30, 0.0, smoothstep(back - 0.05, back - 0.004, at.y)) + worn * 0.5))


## The packed earth the pad sits in, `deep` down, with a few pebbles, and the bed under the slabs.
func seat(top: float, deep: float) -> void:
	var lip: float = top - 0.055 if top > 0.1 else 0.022
	var rows: Array[PackedVector3Array] = [outline(0.0, top - deep), outline(0.0, lip - 0.035), outline(0.022, lip, 0.012), outline(0.12, lip + 0.014, 0.012)]
	sheet(rows, func(at: Vector3) -> Color: return EARTH.lerp(EARTH_TOP, smoothstep(lip - 0.04, lip + 0.008, at.y)))
	var ring: PackedVector3Array = outline(0.075, lip)
	for i: int in 14:
		var at: Vector3 = ring[(i * 5 + (i % 3)) % ring.size()]
		pebble(at, 0.062 + 0.02 * sin(i * 2.1), PEBBLE.darkened(0.12 + 0.12 * sin(i * 1.7)))
	var bed: PackedVector3Array = outline(0.31, top - 0.022)
	var middle := PackedVector3Array()
	middle.resize(bed.size())
	middle.fill(Vector3(0, top - 0.022, 0))
	sheet([bed, middle] as Array[PackedVector3Array], func(_at: Vector3) -> Color: return JOINT)


func pebble(at: Vector3, size: float, tint: Color) -> void:
	const SIDES: int = 6
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(1.0, -0.5), Vector2(0.82, 0.35), Vector2(0.0, 0.7)]:
		var row := PackedVector3Array()
		for i: int in SIDES:
			var way := Vector2.from_angle(TAU * i / SIDES + at.x) * size * step.x
			row.append(at + Vector3(way.x, size * step.y, way.y))
		rows.append(row)
	sheet(rows, func(there: Vector3) -> Color: return tint.darkened(0.22 * smoothstep(at.y + size * 0.4, at.y - size * 0.3, there.y)))


## Worn slabs between the gaps at `across` and `along`. `tracks` is how strongly wheels have marked them.
func slabs(across: PackedFloat32Array, along: PackedFloat32Array, top: float, tracks: float) -> void:
	var edge: float = HALF_M - FIELD_IN_M
	var xs := PackedFloat32Array([-edge])
	xs.append_array(across)
	xs.append(edge)
	var zs := PackedFloat32Array([-edge])
	zs.append_array(along)
	zs.append(edge)
	for i: int in xs.size() - 1:
		for j: int in zs.size() - 1:
			var low := Vector2(xs[i] + (GAP_M * 0.5 if i > 0 else 0.0), zs[j] + (GAP_M * 0.5 if j > 0 else 0.0))
			var high := Vector2(xs[i + 1] - (GAP_M * 0.5 if i < xs.size() - 2 else 0.0), zs[j + 1] - (GAP_M * 0.5 if j < zs.size() - 2 else 0.0))
			_slab(low, high, top, SLABS[(i * 2 + j) % 3], tracks)


func _slab(low: Vector2, high: Vector2, top: float, tint: Color, tracks: float) -> void:
	# The outer three lines are the soft edge; the rest carry the dust and the scuffs.
	const IN: Array[float] = [0.0, 0.014, 0.05]
	const DROP: Array[float] = [0.02, 0.007, 0.0]
	const INNER: int = 4
	const LINES: int = 10
	var rows: Array[PackedVector3Array] = []
	for i: int in LINES:
		var row := PackedVector3Array()
		for j: int in LINES:
			var k: int = mini(mini(mini(i, LINES - 1 - i), mini(j, LINES - 1 - j)), 2)
			var at := Vector2(_line(low.x, high.x, j, IN, INNER), _line(low.y, high.y, i, IN, INNER))
			at = _held(at, IN[k])
			row.append(Vector3(at.x, top - DROP[k], at.y))
		rows.append(row)
	sheet(rows, func(at: Vector3) -> Color:
		var flat := Vector2(at.x, at.z)
		var out: Color = tint
		var wheel: float = maxf(0.0, 1.0 - absf(absf(at.x) - 0.62) / 0.34) * smoothstep(0.1, 1.5, absf(at.z))
		out = out.lerp(SCUFF, wheel * tracks)
		var dusty: float = smoothstep(1.35, 2.05, flat.length() + 0.12 * sin(at.x * 5.0 + at.z * 3.0))
		out = out.lerp(DUST, 0.9 * dusty)
		return out.darkened(0.22 * smoothstep(top - 0.002, top - 0.02, at.y)), false)


static func _line(low: float, high: float, i: int, edges: Array[float], inner: int) -> float:
	var most: int = edges.size() * 2 + inner - 1
	if i < edges.size():
		return low + edges[i]
	if i > most - edges.size():
		return high - edges[most - i]
	return lerpf(low + edges[-1], high - edges[-1], float(i - edges.size() + 1) / (inner + 1))


## Pulls a point in to the rounded field, `inset` from its edge.
static func _held(at: Vector2, inset: float) -> Vector2:
	var bend: float = ROUND_M - FIELD_IN_M - inset
	var square: Vector2 = Vector2.ONE * (HALF_M - FIELD_IN_M - inset - bend)
	var past: Vector2 = at.abs() - square
	if past.x <= 0.0 or past.y <= 0.0 or past.length() <= bend:
		return at
	return (square + past.normalized() * bend) * at.sign()


## The round target: a teal band about a pale worn plate.
func target(top: float) -> void:
	const SIDES: int = 32
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(1.31, top - 0.01), Vector2(1.29, top + 0.012), Vector2(1.17, top + 0.014), Vector2(1.15, top + 0.022), Vector2(1.10, top + 0.024), Vector2(0.62, top + 0.024), Vector2(0.0, top + 0.024)]:
		var row := PackedVector3Array()
		for i: int in SIDES:
			var way := Vector2.from_angle(TAU * i / SIDES) * step.x
			row.append(Vector3(way.x, step.y, way.y))
		rows.append(row)
	sheet(rows, func(at: Vector3) -> Color:
		var far: float = Vector2(at.x, at.z).length()
		if far > 1.16:
			return TEAL.darkened(0.12 + 0.10 * sin(at.x * 4.0 + at.z * 2.0))
		return SLABS[2].lerp(SCUFF, 0.30 * smoothstep(0.5, 1.15, far) + 0.12 * sin(at.x * 3.0 - at.z * 2.0) * far))


## A painted bar about `at`, `size` across and along, its top at `at.y`, its ends round and worn.
func stripe(at: Vector3, size: Vector2, turn: float, tint: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.0, -PAINT_M * 1.5), Vector2(0.012, 0.0)]:
		var row := PackedVector3Array()
		var wide: float = size.x * 0.5 - step.x
		for end: float in [1.0, -1.0]:
			for i: int in 4:
				var way := Vector2.from_angle(PI * i / 3.0 + (0.0 if end > 0.0 else PI))
				row.append(at + Vector3(way.x * wide, step.y, end * (size.y - size.x) * 0.5 + way.y * wide).rotated(Vector3.UP, turn))
		rows.append(row)
	var middle := PackedVector3Array()
	middle.resize(rows[0].size())
	middle.fill(at)
	rows.append(middle)
	sheet(rows, func(there: Vector3) -> Color: return tint.lerp(SLABS[1], 0.22 * smoothstep(size.y * 0.25, size.y * 0.5, there.distance_to(at))))


## A low round stud, its top at `at.y`.
func disc(at: Vector3, wide: float, tint: Color, sides: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(1.0, -0.03), Vector2(0.94, -0.006), Vector2(0.72, 0.0), Vector2(0.0, 0.0)]:
		var row := PackedVector3Array()
		for i: int in sides:
			var way := Vector2.from_angle(TAU * i / sides) * wide * step.x
			row.append(at + Vector3(way.x, step.y, way.y))
		rows.append(row)
	sheet(rows, func(there: Vector3) -> Color: return tint.darkened(0.25 * smoothstep(at.y - 0.004, at.y - 0.02, there.y)))


## A skin over rows of points, each corner painted by `tint_at`. It faces up, or outward where it stands.
func sheet(rows: Array[PackedVector3Array], tint_at: Callable, closed: bool = true) -> void:
	var first: int = points.size()
	var wide: int = rows[0].size()
	var plain: bool = base == Color.WHITE
	var own: Color = base.srgb_to_linear()
	own = Color(maxf(own.r, 0.001), maxf(own.g, 0.001), maxf(own.b, 0.001))  # Never divide by an empty channel.
	for row: PackedVector3Array in rows:
		for at: Vector3 in row:
			points.append(at)
			var want: Color = tint_at.call(at)
			if not plain:
				want = want.srgb_to_linear()
				want = Color(minf(want.r / own.r, 1.0), minf(want.g / own.g, 1.0), minf(want.b / own.b, 1.0)).linear_to_srgb()
			colors.append(want)
	var sums := PackedVector3Array()
	sums.resize(rows.size() * wide)
	var up: float = 0.0
	var faces := PackedInt32Array()
	for i: int in rows.size() - 1:
		for j: int in (wide if closed else wide - 1):
			var a: int = i * wide + j
			var b: int = i * wide + (j + 1) % wide
			var d: int = b + wide
			var c: int = a + wide
			var middle: Vector3 = points[first + b]
			var under: Vector3 = points[first + c]
			var out: Vector3 = (under - points[first + a]).cross(middle - points[first + a])
			if out.length_squared() >= 1e-14:
				up += out.y
				faces.append_array([a, b, c])
				sums[a] += out
				sums[b] += out
				sums[c] += out
			out = (under - middle).cross(points[first + d] - middle)
			if out.length_squared() >= 1e-14:
				up += out.y
				faces.append_array([b, d, c])
				sums[b] += out
				sums[d] += out
				sums[c] += out
	var way: float = 1.0 if up >= 0.0 else -1.0
	for i: int in range(0, faces.size(), 3):
		order.append_array([first + faces[i], first + faces[i + (1 if way > 0.0 else 2)], first + faces[i + (2 if way > 0.0 else 1)]])
	# Rows drawn in to one point share its normal.
	for i: int in rows.size():
		if wide > 2 and closed and rows[i][0].is_equal_approx(rows[i][wide / 2]):
			var all := Vector3.ZERO
			for j: int in wide:
				all += sums[i * wide + j]
			for j: int in wide:
				sums[i * wide + j] = all
	for sum: Vector3 in sums:
		normals.append((sum * way).normalized() if sum.length_squared() > 1e-16 else Vector3.UP)
