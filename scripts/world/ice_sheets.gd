class_name IceSheets
extends RefCounted
## The drawn shapes of the ice caves' floor: clear slippery ice, and the frost that is only for show.
## Every shape follows from its place, never from chance. Nothing here is solid.

const CELL_M: float = TunnelRock.CELL_M
## Slippery is the whole cell. The ice runs at most OVER_M past its edge, falls at most SHORT_M short of it
## along a side, and leaves at most CORNER_M (measured along the diagonal) of a free corner bare.
const OVER_M: float = 0.2
const SHORT_M: float = 0.12
const CORNER_M: float = 0.62
## How high the ice and the frost's crust stand, and the ice's rim: thin on bare floor. Where it meets frost it
## stands over the crust and the feathers and has an upright edge down to the floor, so the ice lies on top.
const ICE_TOP_M: float = 0.05
const FROST_TOP_M: float = 0.016
const RIM_M: float = 0.004
const RIM_ON_FROST_M: float = 0.036
## Cracks stay this far inside the ice's own line, and this far from a side shared with other ice.
const CRACK_FREE_M: float = 0.05
const CRACK_JOINED_M: float = 0.022
## A tuft of size 1 leans out this far from its middle.
const TUFT_REACH_M: float = 0.21

const _SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const _STEPS: int = 9
const _RINGS: Array[float] = [0.4, 0.7, 0.87, 0.95, 1.0]
const _MIDDLE := Color(0.25, 0.49, 0.68)

static var _ice: StandardMaterial3D
static var _crust: StandardMaterial3D
static var _rime: StandardMaterial3D
static var _tufts: Array[ArrayMesh] = []


## 0 to 1, the same for the same numbers.
static func _pick(cell: Vector2i, salt: int) -> float:
	return float(IceLook.hash_int(cell.x, cell.y, salt) % 1000) / 999.0


# ------------------------------------------------------------------ slippery ice

## The line round the ice of `cell` about the cell's middle, in meters. A side shared with another cell of
## `slick` stays straight on the cell's edge, so that neighbors make one sheet.
static func outline(cell: Vector2i, slick: Array[Vector2i]) -> PackedVector2Array:
	const HALF: float = CELL_M * 0.5
	var out := PackedVector2Array()
	var joined: Array[bool] = []
	for side: Vector2i in _SIDES:
		joined.append(cell + side in slick)
	for side: int in 4:
		var way := Vector2(_SIDES[side])
		var ahead := Vector2(-way.y, way.x)
		for step: int in _STEPS:
			var along: float = float(step) / _STEPS * CELL_M
			var at: Vector2 = way * HALF + ahead * (along - HALF)
			if joined[side]:
				out.append(at)
				continue
			var normal: Vector2 = way
			var calm: float = 1.0
			for end: int in 2:
				var beside: int = (side + 3) % 4 if end == 0 else (side + 1) % 4
				var from_end: float = along if end == 0 else CELL_M - along
				if joined[beside]:
					calm = minf(calm, smoothstep(0.0, 0.7, from_end))
					continue
				var corner: int = side if end == 0 else (side + 1) % 4
				var bend: float = lerpf(0.75, 1.2, _pick(cell, 40 + corner))
				if from_end < bend:
					var hub: Vector2 = way * (HALF - bend) + ahead * (HALF - bend) * (-1.0 if end == 0 else 1.0)
					normal = (at - hub).normalized()
					at = hub + normal * bend
			var round: float = TAU * (side + along / CELL_M) / 4.0
			var wave: float = 0.6 * sin(round * 3.0 + TAU * _pick(cell, 1)) + 0.4 * sin(round * 7.0 + TAU * _pick(cell, 2))
			out.append(at + normal * lerpf(-SHORT_M, OVER_M, 0.5 + 0.5 * wave) * calm)
	return out


## How far `at` (from the cell's middle) lies from the nearest cell without slippery ice; below zero in one.
static func _inside(at: Vector2, bare: Array[Vector2i]) -> float:
	var best: float = CELL_M
	for side: Vector2i in bare:
		var from: Vector2 = (at - Vector2(side) * CELL_M).abs() - Vector2.ONE * CELL_M * 0.5
		best = minf(best, from.max(Vector2.ZERO).length() + minf(maxf(from.x, from.y), 0.0))
	return best


## The ice of one slippery cell: a low sheet with a thick pale edge and a dark, clear middle, a few cracks and
## bubbles in it and one soft shine. `frost` holds the frost patches near it (see `frost_ground`), about the
## cell's middle.
static func slick_mesh(cell: Vector2i, slick: Array[Vector2i], frost: Array[Transform2D] = []) -> ArrayMesh:
	var bare: Array[Vector2i] = []
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			if not (cell + Vector2i(x, y)) in slick and Vector2i(x, y) != Vector2i.ZERO:
				bare.append(Vector2i(x, y))
	var edge: PackedVector2Array = outline(cell, slick)
	var tool := Sheet.new()
	tool.dot(Vector3(0, ICE_TOP_M, 0), _ice_color(_inside(Vector2.ZERO, bare)), Vector3.UP)
	var count: int = edge.size()
	for spoke: int in count:
		var rim: Vector2 = edge[spoke]
		var joined: bool = (cell + _SIDES[spoke / _STEPS]) in slick
		# At the rim the ice ends, wherever the cell's own edge is.
		var off: float = 0.0 if joined else -_inside(rim, bare)
		for part: float in _RINGS:
			var at: Vector2 = rim * part
			var deep: float = maxf(0.0, _inside(at, bare) + off * part * part)
			var world: Vector2 = at + Vector2(cell) * CELL_M
			# The surface swells a little; the light shows it more than the height does.
			var swell := Vector3(sin(world.x * 1.9 + world.y * 0.7), 0, sin(world.y * 2.3 - world.x * 0.9)) * 0.07
			var lean: float = 0.9 * (1.0 - smoothstep(0.02, 0.2, deep))
			var out := Vector3(rim.x, 0, rim.y).normalized() * lean
			var low: float = lerpf(RIM_M, RIM_ON_FROST_M, _on_frost(at, frost))
			tool.dot(Vector3(at.x, lerpf(low, ICE_TOP_M, smoothstep(0.0, 0.14, deep)), at.y), _ice_color(deep), Vector3.UP + out + swell)
	var wide: int = _RINGS.size()
	for spoke: int in count:
		var a: int = 1 + spoke * wide
		var b: int = 1 + (spoke + 1) % count * wide
		tool.indices.append_array([0, a, b])
		for ring: int in wide - 1:
			tool.indices.append_array([a + ring, a + ring + 1, b + ring, b + ring, a + ring + 1, b + ring + 1])
	for spoke: int in count:
		var next: int = (spoke + 1) % count
		if not (cell + _SIDES[spoke / _STEPS]) in slick and maxf(_on_frost(edge[spoke], frost), _on_frost(edge[next], frost)) > 0.0:
			_upright(tool, tool.vertices[(spoke + 1) * wide], tool.vertices[(next + 1) * wide])
	_ice_marks(tool, cell, edge, slick)
	return tool.mesh(_ice_mat())


## The ground a frost patch may cover, as the picture of a circle of radius 1. `yaw_deg` is its turn.
static func frost_ground(at: Vector2, size: Vector2, yaw_deg: float) -> Transform2D:
	return Transform2D(-deg_to_rad(yaw_deg), size * 0.5, 0.0, at)


## 1 on frost and up to 0.35 m from it (farther than two points of the ice's line lie apart), 0 well away.
static func _on_frost(at: Vector2, frost: Array[Transform2D]) -> float:
	var most: float = 0.0
	for ground: Transform2D in frost:
		var off: float = ((ground.affine_inverse() * at).length() - 1.0) * minf(ground.x.length(), ground.y.length())
		most = maxf(most, 1.0 - smoothstep(0.35, 0.75, off))
	return most


## The ice's edge between two points of its line, down to the floor.
static func _upright(tool: Sheet, from: Vector3, to: Vector3) -> void:
	var first: int = tool.vertices.size()
	var out: Vector3 = (to - from).cross(Vector3.DOWN)
	for at: Vector3 in [from, to]:
		tool.dot(at, _ice_color(0.0), out)
		tool.dot(Vector3(at.x, 0.0, at.z), _ice_color(0.0), out)
	tool.indices.append_array([first, first + 1, first + 2, first + 2, first + 1, first + 3])


static func _ice_color(deep: float) -> Color:
	var rim := Color(IceLook.FROST_WHITE, 0.92)
	var clear := Color(IceLook.GLACIER_CYAN.lerp(IceLook.ICE_PALE, 0.35), 0.76)
	if deep < 0.3:
		return rim.lerp(clear, smoothstep(0.03, 0.3, deep))
	return clear.lerp(Color(_MIDDLE, 0.78), smoothstep(0.3, 1.25, deep))


## Cracks, bubbles and the shine, just over the sheet.
static func _ice_marks(tool: Sheet, cell: Vector2i, edge: PackedVector2Array, slick: Array[Vector2i]) -> void:
	const HIGH: float = ICE_TOP_M + 0.006
	var white := Color(0.93, 0.98, 1.0, 0.8)
	var first: float = TAU * _pick(cell, 10)
	for crack: int in 3:
		var turn: float = first + TAU * (crack + 0.5 * _pick(cell, 11 + crack)) / 3.0
		var at: Vector2 = Vector2.from_angle(first) * 0.22
		var wide: float = 0.042
		var path: Array[Vector2] = [at]
		var branch: Array[Vector2] = []
		for piece: int in 3:
			turn += 0.9 * (_pick(cell, 20 + crack * 5 + piece) - 0.5)
			var to: Vector2 = at + Vector2.from_angle(turn) * lerpf(0.28, 0.5, _pick(cell, 60 + crack * 5 + piece))
			var part: float = _part_on_ice(at, to, cell, edge, slick)
			if piece == 1:
				branch = [at, at + Vector2.from_angle(turn + 0.9) * 0.24]  # ends within 1 m of the middle
			# A crack that meets the ice's edge ends there; a mere stub is left out.
			if part * at.distance_to(to) > 0.12:
				path.append(at.lerp(to, part))
			if part < 1.0:
				break
			at = to
		for piece: int in path.size() - 1:
			# It runs out thin wherever it ends.
			var narrow: float = 0.004 if piece == path.size() - 2 and piece < 2 else wide * 0.62
			tool.strip(path[piece], path[piece + 1], wide, narrow, HIGH, white)
			if piece == 1 and not branch.is_empty():
				tool.strip(branch[0], branch[1], wide * 0.7, 0.004, HIGH, white)
			wide *= 0.62
	for bubble: int in 6:
		var far: float = lerpf(0.35, 1.0, _pick(cell, 80 + bubble))
		var way: float = first + 0.6 + 2.1 * (bubble % 2) + 0.9 * _pick(cell, 90 + bubble)
		var size: float = lerpf(0.035, 0.09, _pick(cell, 100 + bubble))
		tool.disc(Vector2.from_angle(way) * far, Vector2.ONE * size, 0.0, HIGH + 0.004, Color(white, 0.25), Color(white, 0.8), 8)
	# Up and to the left on the screen, slanted as a shine is drawn.
	tool.disc(Vector2(-0.62, -0.2) + Vector2(_pick(cell, 5), _pick(cell, 6)) * 0.2, Vector2(0.5, 0.1), -0.35, HIGH + 0.008,
			Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.0), 12)


## How much of the way `from` `to` lies on the ice of `cell`, clear of its line: 1 is all of it.
static func _part_on_ice(from: Vector2, to: Vector2, cell: Vector2i, edge: PackedVector2Array, slick: Array[Vector2i]) -> float:
	const TRIES: int = 20
	# Nearly every crack ends far from the line, and no point of the line lies nearer than 1.3 m.
	if maxf(from.length(), to.length()) < 1.2:
		return 1.0
	for i: int in range(1, TRIES + 1):
		var at: Vector2 = from.lerp(to, float(i) / TRIES)
		var off: bool = not Geometry2D.is_point_in_polygon(at, edge)
		for spoke: int in edge.size():
			if off:
				break
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, edge[spoke], edge[(spoke + 1) % edge.size()])
			off = at.distance_to(near) < (CRACK_JOINED_M if (cell + _SIDES[spoke / _STEPS]) in slick else CRACK_FREE_M)
		if off:
			return float(i - 1) / TRIES
	return 1.0


static func _ice_mat() -> StandardMaterial3D:
	if _ice == null:
		# See-through on purpose: ZoneMood draws its moods before see-through things.
		_ice = IceLook.ice_mat(Color.WHITE, 0.1, 0.99)
		_ice.albedo_color = Color.WHITE
		_ice.rim_enabled = false
		_ice.vertex_color_use_as_albedo = true
		_ice.vertex_color_is_srgb = true
	return _ice


# ------------------------------------------------------------------ frost

## A thin matte crust that fades out over the floor, about `size` large, with scraps of it round the edge and
## feathers of frost on it. `key` is its place.
static func frost_mesh(size: Vector2, key: Vector2i) -> ArrayMesh:
	const SPOKES: int = 30
	var tool := Sheet.new()
	var half: Vector2 = size * 0.5
	var white := Color(0.95, 0.985, 1.0)
	tool.dot(Vector3(0, FROST_TOP_M, 0), Color(white, 0.9), Vector3.UP)
	const RINGS: Array[Vector2] = [Vector2(0.4, 0.88), Vector2(0.7, 0.8), Vector2(0.88, 0.5), Vector2(1.0, 0.0)]
	for spoke: int in SPOKES:
		var turn: float = TAU * spoke / SPOKES
		var wave: float = 0.55 * sin(turn * 3.0 + TAU * _pick(key, 1)) + 0.45 * sin(turn * 5.0 + TAU * _pick(key, 2))
		var reach: float = 0.8 + 0.12 * wave + 0.08 * (2.0 * _pick(key, 10 + spoke) - 1.0)
		for ring: Vector2 in RINGS:
			var at: Vector2 = Vector2.from_angle(turn) * half * reach * ring.x
			var thin: float = ring.y * lerpf(0.8, 1.0, _pick(key, 50 + spoke))
			tool.dot(Vector3(at.x, lerpf(0.006, FROST_TOP_M, minf(1.0, ring.y * 1.6)), at.y), Color(white, thin), Vector3.UP)
	for spoke: int in SPOKES:
		var a: int = 1 + spoke * RINGS.size()
		var b: int = 1 + (spoke + 1) % SPOKES * RINGS.size()
		tool.indices.append_array([0, a, b])
		for ring: int in RINGS.size() - 1:
			tool.indices.append_array([a + ring, a + ring + 1, b + ring, b + ring, a + ring + 1, b + ring + 1])
	for scrap: int in 5:
		var turn: float = TAU * (scrap + 0.7 * _pick(key, 90 + scrap)) / 5.0
		var big: float = lerpf(0.1, 0.22, _pick(key, 100 + scrap))
		tool.disc(Vector2.from_angle(turn) * (half - Vector2.ONE * big) * 0.98, Vector2(big, big * 0.7), turn, 0.009, Color(white, 0.85), Color(white, 0.1), 9)
	for feather: int in 5:
		_feather(tool, _tuft_at(key, size, feather), TAU * _pick(key, 120 + feather), lerpf(0.3, 0.48, _pick(key, 130 + feather)))
	return tool.mesh(_crust_mat())


## A star of frost: a few stems with barbs, as frost grows on a cold pane.
static func _feather(tool: Sheet, at: Vector2, turn: float, long: float) -> void:
	const HIGH: float = FROST_TOP_M + 0.006
	var blue := Color(0.60, 0.80, 0.93, 0.85)
	for stem: int in 5:
		var way: float = turn + TAU * stem / 5.0
		var end: Vector2 = at + Vector2.from_angle(way) * long * (1.0 if stem % 2 == 0 else 0.72)
		tool.strip(at, end, 0.04, 0.006, HIGH, blue)
		for barb: int in 2:
			var from: Vector2 = at.lerp(end, 0.4 + 0.27 * barb)
			for side: float in [-0.8, 0.8]:
				tool.strip(from, from + Vector2.from_angle(way + side) * long * (0.3 - 0.1 * barb), 0.024, 0.004, HIGH, blue)


## Where tuft `index` of a frost patch grows, well inside its crust.
static func _tuft_at(key: Vector2i, size: Vector2, index: int) -> Vector2:
	var turn: float = TAU * (index + 0.6 * _pick(key, 140 + index)) / 5.0
	return Vector2.from_angle(turn) * size * lerpf(0.13, 0.27, _pick(key, 150 + index))


## True where a tuft of size `big` at `at` would touch the ice inside one of the lines `ice`.
static func in_ice(at: Vector2, big: float, ice: Array[PackedVector2Array]) -> bool:
	for line: PackedVector2Array in ice:
		if Geometry2D.is_point_in_polygon(at, line):
			return true
		for i: int in line.size():
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[(i + 1) % line.size()])) < TUFT_REACH_M * big:
				return true
	return false


## Tufts of rime on a frost patch: position, turn and size.
static func tufts(size: Vector2, key: Vector2i) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i: int in 5:
		var at: Vector2 = _tuft_at(key, size, i)
		var big: float = lerpf(0.7, 1.25, _pick(key, 160 + i))
		out.append(Transform3D(Basis(Vector3.UP, TAU * _pick(key, 170 + i)).scaled(Vector3.ONE * big), Vector3(at.x, 0.0, at.y)))
	return out


## One of two ready tufts: stubby crystals that lean out of a small mound. Low enough to drive over.
static func tuft_mesh(shape: int) -> ArrayMesh:
	while _tufts.size() < 2:
		var number: int = _tufts.size()
		var key := Vector2i(number, 7)
		var tool := Sheet.new()
		tool.spike(Vector3.ZERO, Vector3(0, 0.07, 0), 0.17, 8)
		var many: int = 6 + number
		for i: int in many:
			var turn: float = TAU * (i + 0.5 * _pick(key, i)) / many
			var out: float = 0.0 if i == 0 else lerpf(0.05, 0.11, _pick(key, 10 + i))
			var foot := Vector3(cos(turn), 0, sin(turn)) * out
			var high: float = 0.25 if i == 0 else lerpf(0.1, 0.19, _pick(key, 20 + i))
			tool.spike(foot, foot * 1.9 + Vector3.UP * high, lerpf(0.04, 0.055, _pick(key, 30 + i)), 5)
		_tufts.append(tool.mesh(_rime_mat()))
	return _tufts[shape % 2]


static func _crust_mat() -> StandardMaterial3D:
	if _crust == null:
		_crust = StandardMaterial3D.new()
		_crust.vertex_color_use_as_albedo = true
		_crust.vertex_color_is_srgb = true
		_crust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_crust.roughness = 0.95
		_crust.render_priority = -1  # before the ice, which lies over it and is see-through
	return _crust


static func _rime_mat() -> StandardMaterial3D:
	if _rime == null:
		_rime = StandardMaterial3D.new()
		_rime.vertex_color_use_as_albedo = true
		_rime.vertex_color_is_srgb = true
		_rime.roughness = 0.7
	return _rime


## A mesh in the making: points with a color each, seen from above.
class Sheet extends RefCounted:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func dot(at: Vector3, color: Color, normal: Vector3) -> void:
		vertices.append(at)
		colors.append(color)
		normals.append(normal.normalized())

	## A flat line from `from` to `to`, `wide` across where it starts and `narrow` where it ends.
	func strip(from: Vector2, to: Vector2, wide: float, narrow: float, high: float, color: Color) -> void:
		var aside: Vector2 = (to - from).normalized().orthogonal() * 0.5
		var first: int = vertices.size()
		for at: Vector2 in [from - aside * wide, from + aside * wide, to - aside * narrow, to + aside * narrow]:
			dot(Vector3(at.x, high, at.y), color, Vector3.UP)
		indices.append_array([first, first + 1, first + 2, first + 2, first + 1, first + 3])

	## A flat oval, `half` its size each way, turned by `turn`.
	func disc(at: Vector2, half: Vector2, turn: float, high: float, middle: Color, rim: Color, sides: int) -> void:
		var first: int = vertices.size()
		dot(Vector3(at.x, high, at.y), middle, Vector3.UP)
		for i: int in sides:
			var to: Vector2 = at + (Vector2.from_angle(TAU * i / sides) * half).rotated(turn)
			dot(Vector3(to.x, high, to.y), rim, Vector3.UP)
			indices.append_array([first, first + 1 + i, first + 1 + (i + 1) % sides])

	## A crystal from `foot` to `tip`, thickest a third of the way up, its faces lit on their own.
	func spike(foot: Vector3, tip: Vector3, thick: float, sides: int) -> void:
		var low := Color(0.66, 0.82, 0.93)
		var white := Color(0.97, 0.99, 1.0)
		var belly: Vector3 = foot.lerp(tip, 0.35)
		for i: int in sides:
			var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides)) * thick
			var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides)) * thick
			for face: Array in [[foot + a * 0.8, belly + a, foot + b * 0.8], [foot + b * 0.8, belly + a, belly + b], [belly + a, tip, belly + b]]:
				var out: Vector3 = ((face[2] as Vector3) - face[0]).cross((face[1] as Vector3) - face[0]).normalized()
				for at: Vector3 in face:
					indices.append(vertices.size())
					dot(at, low.lerp(white, clampf(at.y / 0.12, 0.0, 1.0)), out)

	func mesh(material: Material) -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(0, material)
		return made
