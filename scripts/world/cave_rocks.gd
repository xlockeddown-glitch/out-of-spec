class_name CaveRocks
extends RefCounted
## Rounded broken rock for the caves and the canyon: scree at a wall's foot, fallen roof blocks, the
## small rubble round them and the rock arches. A stone is cut by planes whose edges melt into each
## other, so it keeps flat faces and worn edges. The colors ride on the vertices.

## Samples along a stone's edge, close together where two faces meet.
const FINE: Array[float] = [-1.0, -0.78, -0.3, 0.3, 0.78, 1.0]
const PLAIN: Array[float] = [-1.0, -0.62, 0.0, 0.62, 1.0]
const ROUGH: Array[float] = [-1.0, -0.5, 0.5, 1.0]
const SMALL: Array[float] = [-1.0, 0.0, 1.0]
## A big rock stands straight up to here, so a walker stops where the rock is drawn.
const WALK_M: float = 1.3
const EDGE_SOFT: float = 0.35
const DUST_RISE_M: float = 0.4
## The heaps come in this many shapes, shared by every canyon wall.
const HEAPS: int = 3
const HEAP_WIDTH_M: float = 5.0
const HEAP_HEIGHT_M: float = 1.35
## A heap's middle to the wall's foot behind it, and to the thin end of its run-out.
const HEAP_BACK_M: float = 1.0
const HEAP_FRONT_M: float = 0.86

static var _made: Dictionary[String, ArrayMesh] = {}
static var _stones: Dictionary[String, Array] = {}


## Stones gathered into one mesh.
class Pile extends RefCounted:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	## Ready stones already broken up, three points to a triangle. Only `broken` draws them.
	var chip_vertices := PackedVector3Array()
	var chip_normals := PackedVector3Array()
	var chip_colors := PackedColorArray()
	var dust: Color
	## How much dust lies on what faces up.
	var settled: float = 0.3

	func _init(dust_color: Color) -> void:
		dust = dust_color

	## One stone about `at`. `faces` holds each face's outward normal divided by its distance from `at`;
	## `box` is the size the samples are spread over. `sharp` faces keep crisper edges, for a rock that
	## must fill its solid. With a `floor_y` the stone runs on below the floor and is cut off there.
	func stone(at: Vector3, box: Vector3, faces: PackedVector3Array, body: Color, steps: Array[float] = PLAIN,
			sharp: bool = false, floor_y: float = -INF) -> void:
		var half: Vector3 = box * 0.5
		var n: int = steps.size()
		for side: int in 6:
			if side == 3 and floor_y > -INF:
				continue  # its underside lies in the floor
			var axis: int = side / 2
			var out: float = 1.0 if side % 2 == 0 else -1.0
			var first: int = vertices.size()
			for row: int in n:
				for column: int in n:
					var q := Vector3.ZERO
					q[axis] = half[axis] * out
					q[(axis + 1) % 3] = half[(axis + 1) % 3] * steps[column]
					q[(axis + 2) % 3] = half[(axis + 2) % 3] * steps[row]
					if q.y < 0.0 and floor_y > -INF:
						q.y *= 1.0 + 0.6 / half.y
					var sum: float = 0.0
					var most: float = 0.0
					var facing := Vector3.ZERO
					for face: Vector3 in faces:
						var s: float = face.dot(q)
						if s <= 0.0:
							continue
						var w: float = s * s
						w *= w
						w *= w
						if sharp:
							w *= w
						sum += w
						most = maxf(most, w)
						facing += face * (w * w / s)
					var p: Vector3 = at + q / pow(sum, 0.0625 if sharp else 0.125)
					facing = facing.normalized()
					# A worn edge is paler than the faces beside it, and dust gathers on top and round the foot.
					var tint: Color = body.lightened(0.16 * minf(1.0, 2.0 * (1.0 - most / sum)) * maxf(0.0, 0.6 + facing.y))
					tint = tint.darkened(0.16 * maxf(0.0, -facing.y))
					tint = tint.lerp(dust, settled * smoothstep(0.55, 0.95, facing.y))
					if floor_y > -INF:
						tint = tint.lerp(dust, 0.55 * clampf(1.0 - (p.y - floor_y) / DUST_RISE_M, 0.0, 1.0))
						p.y = maxf(p.y, floor_y)
					vertices.append(p)
					normals.append(facing)
					colors.append(tint)
			for row: int in n - 1:
				for column: int in n - 1:
					var a: int = first + row * n + column
					if out > 0.0:
						indices.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
					else:
						indices.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])

	## A ready stone (`loose`) moved into place.
	func add(ready: Array, place: Transform3D) -> void:
		chip_vertices.append_array(place * (ready[0] as PackedVector3Array))
		chip_normals.append_array(Transform3D(place.basis.inverse().transposed(), Vector3.ZERO) * (ready[1] as PackedVector3Array))
		chip_colors.append_array(ready[2])

	## A round log from `from` to `to`, its ends sawn.
	func beam(from: Vector3, to: Vector3, radius: float, body: Color) -> void:
		const SIDES: int = 8
		var way: Vector3 = (to - from).normalized()
		var up: Vector3 = way.cross(Vector3.RIGHT if absf(way.x) < 0.7 else Vector3.UP).normalized()
		var aside: Vector3 = way.cross(up)
		var first: int = vertices.size()
		for i: int in SIDES:
			var out: Vector3 = up * cos(TAU * i / SIDES) + aside * sin(TAU * i / SIDES)
			for end: int in 2:
				vertices.append((from if end == 0 else to) + out * radius)
				normals.append(out)
				colors.append(body.darkened(0.09 * (i % 3)))
		for i: int in SIDES:
			var a: int = first + i * 2
			var b: int = first + (i + 1) % SIDES * 2
			indices.append_array([a, a + 1, b, b, a + 1, b + 1])
		for end: int in 2:
			var hub: int = vertices.size()
			vertices.append(from if end == 0 else to)
			normals.append(-way if end == 0 else way)
			colors.append(body.lightened(0.25))
			for i: int in SIDES:
				vertices.append(vertices[first + i * 2 + end])
				normals.append(normals[hub])
				colors.append(body.lightened(0.12))
			for i: int in SIDES:
				var a: int = hub + 1 + i
				var b: int = hub + 1 + (i + 1) % SIDES
				indices.append_array([hub, a, b] if end == 0 else [hub, b, a])

	## Stretches the pile to fill `size` exactly, its middle at `center`.
	func fit(size: Vector3, center: Vector3) -> void:
		var every: PackedVector3Array = vertices + chip_vertices
		var bounds := AABB(every[0], Vector3.ZERO)
		for p: Vector3 in every:
			bounds = bounds.expand(p)
		var by := Basis.from_scale(size / bounds.size)
		var place := Transform3D(by, center - by * bounds.get_center())
		vertices = place * vertices
		normals = Transform3D(by.inverse(), Vector3.ZERO) * normals
		chip_vertices = place * chip_vertices
		chip_normals = Transform3D(by.inverse(), Vector3.ZERO) * chip_normals

	func arrays() -> Array:
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = vertices
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_COLOR] = colors
		out[Mesh.ARRAY_INDEX] = indices
		return out

	func mesh() -> ArrayMesh:
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
		made.surface_set_material(0, VoxelRock.material())
		return made

	## The same, each face lit on its own: broken rock, like the cave walls.
	func broken() -> ArrayMesh:
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, broken_arrays())
		made.surface_set_material(0, VoxelRock.material())
		return made

	func broken_arrays() -> Array:
		var points := PackedVector3Array()
		var lit := PackedVector3Array()
		var tints := PackedColorArray()
		for i: int in indices:
			points.append(vertices[i])
			lit.append(normals[i])
			tints.append(colors[i])
		for i: int in range(0, points.size(), 3):
			var flat: Vector3 = (points[i + 2] - points[i]).cross(points[i + 1] - points[i]).normalized()
			for j: int in 3:
				# A little of the round shading stays, so a worn edge does not break up into slivers.
				lit[i + j] = (flat + lit[i + j].normalized() * EDGE_SOFT).normalized()
		var out: Array = []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = points + chip_vertices
		out[Mesh.ARRAY_NORMAL] = lit + chip_normals
		out[Mesh.ARRAY_COLOR] = tints + chip_colors
		out[Mesh.ARRAY_INDEX] = PackedInt32Array(range((out[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))
		return out


## 0 to 1, the same for the same numbers.
static func _pick(key: int, channel: int) -> float:
	return float(OlympusLook.hash_int(key, channel, 554) % 1000) / 999.0


static func _face(normal: Vector3, distance: float) -> Vector3:
	return normal.normalized() / distance


## A loose stone one meter across, centered: eleven cuts, each a little off true. Ready to be moved about.
static func loose(shape: int, body: Color, dust: Color, steps: Array[float] = PLAIN) -> Array:
	var key: String = "%d%s%s%d" % [shape, body.to_html(), dust.to_html(), steps.size()]
	if not _stones.has(key):
		var faces := PackedVector3Array()
		for i: int in 6:
			var normal := Vector3.ZERO
			normal[i / 2] = 1.0 if i % 2 == 0 else -1.0
			normal += Vector3(_pick(shape, i) - 0.5, _pick(shape, i + 10) - 0.5, _pick(shape, i + 20) - 0.5) * 0.5
			faces.append(_face(normal, 0.44 + 0.1 * _pick(shape, i + 30)))
		for i: int in 5:
			var turn: float = TAU * (i + 0.6 * _pick(shape, i + 40)) / 5.0
			faces.append(_face(Vector3(cos(turn), 0.35 + 0.7 * _pick(shape, i + 50), sin(turn)), 0.46 + 0.08 * _pick(shape, i + 60)))
		var pile := Pile.new(dust)
		pile.stone(Vector3.ZERO, Vector3.ONE, faces, body, steps)
		var cut: Array = pile.broken_arrays()
		_stones[key] = [cut[Mesh.ARRAY_VERTEX], cut[Mesh.ARRAY_NORMAL], cut[Mesh.ARRAY_COLOR]]
	return _stones[key]


## A stone of `size` lying at `at`, sunk a fifth into what it lies on.
static func _lay(pile: Pile, key: int, at: Vector3, size: Vector3, body: Color, steps: Array[float] = PLAIN) -> void:
	var turn := Basis.from_euler(Vector3(0.5 * _pick(key, 1) - 0.25, TAU * _pick(key, 2), 0.5 * _pick(key, 3) - 0.25))
	pile.add(loose(key % 4, body, pile.dust, steps), Transform3D(turn * Basis.from_scale(size), at + Vector3.UP * size.y * 0.28))


# ------------------------------------------------------------------ scree

## How high the scree lies at `x` along the wall and `z` out from the heap's middle.
static func scree_height(shape: int, x: float, z: float) -> float:
	var u: float = x / (HEAP_WIDTH_M * 0.5 + 0.35)
	var lobe: float = 1.0 + 0.24 * sin(2.3 * x + shape * 2.1) + 0.1 * sin(5.1 * x - shape)
	var reach: float = HEAP_FRONT_M * (1.0 - 0.42 * u * u) * (0.86 + 0.14 * sin(3.1 * x + shape * 1.7))
	var out: float = clampf((z + HEAP_BACK_M + 0.2) / (reach + HEAP_BACK_M + 0.2), 0.0, 1.0)
	# Steep where it leans on the wall and long and thin at the foot.
	return HEAP_HEIGHT_M * maxf(0.0, 1.0 - u * u) * lobe * pow(1.0 - out, 1.15)


## Scree for a wall's foot, the wall behind it at -z: a rounded slope that thins out over the floor, a
## few boulders sunk in it and small stones that rolled to its edge.
static func scree(shape: int, tones: Array[Color], dust: Color) -> ArrayMesh:
	var key: String = "scree%d" % shape
	if _made.has(key):
		return _made[key]
	var pile := Pile.new(dust)
	const ACROSS: int = 14
	const OUT: int = 6
	for row: int in OUT + 1:
		for column: int in ACROSS + 1:
			var u: float = 2.0 * column / ACROSS - 1.0
			var x: float = u * (HEAP_WIDTH_M * 0.5 + 0.35)
			var z: float = lerpf(-HEAP_BACK_M - 0.2, HEAP_FRONT_M, pow(float(row) / OUT, 0.8))
			var y: float = scree_height(shape, x, z)
			var slope := Vector3(scree_height(shape, x - 0.05, z) - scree_height(shape, x + 0.05, z), 0.1,
				scree_height(shape, x, z - 0.05) - scree_height(shape, x, z + 0.05))
			pile.vertices.append(Vector3(x, y - 0.03 * (1.0 - smoothstep(0.0, 0.08, y)), z))
			pile.normals.append(slope.normalized())
			pile.colors.append(dust.lerp(tones[0], 0.7 * smoothstep(0.03, 0.5, y)))
	for row: int in OUT:
		for column: int in ACROSS:
			var a: int = row * (ACROSS + 1) + column
			pile.indices.append_array([a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1])
	for i: int in 8:
		var salt: int = shape * 40 + i
		var big: float = lerpf(0.5, 1.1, _pick(salt, 4))
		var at := Vector3((i - 3.5 + 0.7 * (_pick(salt, 5) - 0.5)) * HEAP_WIDTH_M * 0.122, 0, (0.08 if i % 2 == 0 else -0.52) + lerpf(0.0, 0.26, _pick(salt, 6)))
		at.y = scree_height(shape, at.x, at.z)
		_lay(pile, salt, at, Vector3(big, big * 0.78, big * 0.85), tones[1 + i % (tones.size() - 1)], ROUGH)
	for i: int in 12:
		var salt: int = shape * 40 + 10 + i
		var small: float = lerpf(0.12, 0.32, pow(_pick(salt, 4), 2.0))
		var at := Vector3((_pick(salt, 5) - 0.5) * HEAP_WIDTH_M * 0.98, 0, lerpf(-0.3, 0.74, _pick(salt, 6)))
		at.y = scree_height(shape, at.x, at.z)
		_lay(pile, salt, at, Vector3(small * 1.2, small * 0.8, small), tones[i % tones.size()], SMALL)
	_made[key] = pile.broken()
	return _made[key]


# ------------------------------------------------------------------ fallen roof blocks

## A fallen piece of roof, `size` large and centered: big stones packed side by side. Straight and
## full up to walking height, broken and leaning in above it. One stone stands to the full height.
static func block(size: Vector3, tones: Array[Color], dust: Color, key: int) -> ArrayMesh:
	var pile := Pile.new(dust)
	for cell: Dictionary in _cells(size, key):
		_fallen(pile, key * 7 + int(cell["i"]), cell["low"], cell["high"], cell["outer"], tones[cell["tone"]])
	pile.fit(size, Vector3.ZERO)
	return pile.broken()


## The stones a block of `size` is packed from: their corners, which sides are the block's own, and a tone each.
static func _cells(size: Vector3, key: int) -> Array[Dictionary]:
	var columns: int = clampi(roundi(size.x / 2.2), 1, 3)
	var rows: int = clampi(roundi(size.z / 2.6), 1, 2)
	var tallest: int = key % (columns * rows)
	var split: float = (0.16 * _pick(key, 1) - 0.08) * size.z
	var out: Array[Dictionary] = []
	for i: int in columns * rows:
		var row: int = i / columns
		var column: int = i % columns
		var shift: float = 0.22 * size.x / columns * (_pick(key, 5 + row) - 0.5)
		var low := Vector3((float(column) / columns - 0.5) * size.x + (shift if column > 0 else 0.0), -size.y * 0.5, -size.z * 0.5 if row == 0 else split)
		var high := Vector3((float(column + 1) / columns - 0.5) * size.x + (shift if column < columns - 1 else 0.0),
			size.y * ((1.0 if i == tallest else lerpf(0.46, 0.66, _pick(key, 10 + i))) - 0.5), size.z * 0.5 if row == rows - 1 else split)
		out.append({"i": i, "low": low, "high": high, "tone": (i * 2 + i / 3) % 3, "full": i == tallest,
			"outer": [column == 0, column == columns - 1, row == 0, row == rows - 1]})
	return out


## One stone of a block between two corners; `outer` says which of its -x, +x, -z, +z sides are the block's own.
static func _fallen(pile: Pile, key: int, low: Vector3, high: Vector3, outer: Array, body: Color) -> void:
	# Neighbors overlap a little, so a crease and no gap runs between them.
	low -= Vector3(0.0 if outer[0] else 0.12, 0, 0.0 if outer[2] else 0.12)
	high += Vector3(0.0 if outer[1] else 0.12, 0, 0.0 if outer[3] else 0.12)
	var box: Vector3 = high - low
	var at: Vector3 = (low + high) * 0.5
	var walk: float = clampf(WALK_M - box.y * 0.5, 0.0, box.y * 0.25)
	# The cuts of a tall stone are steeper, so its crown stays broad and does not run to a point.
	var tilt: float = clampf(minf(box.x, box.z) / box.y, 0.3, 1.0)
	var faces := PackedVector3Array([
		_face(Vector3(0.7 * (_pick(key, 1) - 0.5), 1, 0.7 * (_pick(key, 2) - 0.5)), box.y * 0.47),
		Vector3.DOWN / (box.y * 0.5 + 1.5)])
	for side: int in 4:
		var normal: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][side]
		var reach: float = (box.x if side < 2 else box.z) * 0.5
		faces.append(normal / reach)
		var skew: Vector3 = normal.cross(Vector3.UP) * (0.5 * _pick(key, 20 + side) - 0.25)
		var lean := (normal + skew + Vector3.UP * lerpf(0.25, 0.75, _pick(key, 3 + side)) * tilt).normalized()
		faces.append(lean / lean.dot(normal * reach + Vector3.UP * lerpf(walk, box.y * 0.36, _pick(key, 24 + side))))
	for corner: int in 4:
		var way := Vector3(1 if corner % 2 == 0 else -1, lerpf(0.5, 1.4, _pick(key, 8 + corner)) * tilt, 1 if corner < 2 else -1).normalized()
		var through := Vector3(signf(way.x) * box.x * 0.5, lerpf(walk, box.y * 0.4, _pick(key, 12 + corner)), signf(way.z) * box.z * lerpf(0.15, 0.4, _pick(key, 16 + corner)))
		faces.append(way / way.dot(through))
	pile.stone(at, box, faces, body, FINE, true, low.y)


## What lies on and round a block of `size` (whose middle stands on the floor at the origin): broken
## pieces on its lower stones, and along its foot a low bank of dust with small stones, too low to stop
## a walker. The bank also covers the seam where a depth's floor ends at the block.
static func block_rubble(size: Vector3, tones: Array[Color], dust: Color, key: int) -> ArrayMesh:
	var pile := Pile.new(dust)
	_bank(pile, size, key)
	for cell: Dictionary in _cells(size, key):
		var i: int = cell["i"]
		if cell["full"] or i % 2 == 0 and _pick(key, 40 + i) < 0.4:
			continue
		var low: Vector3 = cell["low"]
		var high: Vector3 = cell["high"]
		var wide: Vector3 = high - low
		var piece := Vector3(wide.x * 0.74, minf(size.y * 0.3, wide.x * 0.55), wide.z * 0.72)
		# Pulled in toward the block's middle, where the taller stone holds it up.
		var at := Vector3((low.x + high.x) * 0.42, high.y + size.y * 0.5 + piece.y * 0.24, (low.z + high.z) * 0.42)
		pile.add(loose((key + i) % 4, tones[(int(cell["tone"]) + 1) % 3], dust), Transform3D(Basis.from_euler(
			Vector3(0.24 * _pick(key, 50 + i) - 0.12, 0.5 * _pick(key, 54 + i) - 0.25, 0.24 * _pick(key, 58 + i) - 0.12)) * Basis.from_scale(piece), at))
	for i: int in 26:
		var salt: int = key + i * 3
		var turn: float = TAU * (i / 13 * 0.5 + 0.022 * (i % 13) + 0.1 * _pick(salt, 5)) + _pick(key, 2)
		# Out from the middle to the block's edge, then a little further.
		var way := Vector3(cos(turn) / size.x, 0, sin(turn) / size.z)
		var rim: Vector3 = way / maxf(absf(way.x) / size.x, absf(way.z) / size.z) * 0.5
		var small: float = lerpf(0.14, 0.42, pow(_pick(salt, 6), 1.6))
		_lay(pile, salt, rim + rim.normalized() * small * lerpf(0.1, 0.9, _pick(salt, 7)), Vector3(small * 1.25, small * 0.8, small), tones[i % tones.size()], SMALL)
	return pile.broken()


static func _bank(pile: Pile, size: Vector3, key: int) -> void:
	const ROUND: int = 48
	var first: int = pile.vertices.size()
	for i: int in ROUND:
		var turn: float = TAU * i / ROUND
		# Points along the block's outline, a quarter of them on each side so the corners are met.
		var along: float = fposmod(float(i) / (ROUND / 4.0), 1.0) * 2.0 - 1.0
		var side: int = i * 4 / ROUND
		var edge := Vector3(along * size.x * 0.5, 0, -size.z * 0.5) if side % 2 == 0 else Vector3(size.x * 0.5, 0, along * size.z * 0.5)
		if side >= 2:
			edge = -edge
		var way := Vector3(edge.x / size.x, 0, edge.z / size.z).normalized()
		var wide: float = 0.24 + 0.1 * sin(turn * 5.0 + key) + 0.05 * sin(turn * 11.0 - key)
		for step: Vector2 in [Vector2(-0.25, 0.2), Vector2(0.03, 0.1), Vector2(wide * 0.5, 0.035), Vector2(wide, -0.02)]:
			pile.vertices.append(edge + way * step.x + Vector3.UP * step.y)
			pile.normals.append((Vector3.UP + way * 0.3).normalized())
			pile.colors.append(pile.dust)
	for i: int in ROUND:
		for ring: int in 3:
			var a: int = first + i * 4 + ring
			var b: int = first + (i + 1) % ROUND * 4 + ring
			pile.indices.append_array([a, a + 1, b, b, a + 1, b + 1])


# ------------------------------------------------------------------ rock arches

## An arch of broken rock `width` meters wide between its pillars' middles, along x, its foot at the
## origin. Surfaces, for the caller to paint: the pillars, the stones over the opening, and two old
## logs that hold those. Built once for each width and `shape`.
## The pillars fill their solids; over the opening nothing hangs lower than `low`.
static func arch(width: float, pillar: float, low: float, high: float, shape: int) -> ArrayMesh:
	var name: String = "arch%.2f,%.2f,%.2f,%.2f,%d" % [width, pillar, low, high, shape]
	if _made.has(name):
		return _made[name]
	var key: int = shape * 17
	const DEPTH_M: float = 2.0
	const LINTEL_M: float = 0.62
	var made := ArrayMesh.new()
	var outer: float = (width + pillar) * 0.5
	var spring: float = high - LINTEL_M
	# How far the haunch reaches in from the pillar's outer side where the lintel lies on it.
	var reach: float = minf(pillar + 1.4, outer - 0.15)
	var pillars := Pile.new(Color.WHITE)
	pillars.settled = 0.0
	var above := Pile.new(Color.WHITE)
	above.settled = 0.0
	for side: int in 2:
		var out: float = -1.0 if side == 0 else 1.0
		var salt: int = key + side * 5
		var joint: float = low * lerpf(0.44, 0.62, _pick(salt, 1))
		for part: int in 2:
			var from: float = 0.0 if part == 0 else joint - 0.05
			var to: float = joint + 0.05 if part == 0 else low + 0.06
			_course(pillars, salt + part, Vector3(out * width * 0.5, (from + to) * 0.5, 0.0), Vector3(pillar, to - from, DEPTH_M), 0.07, part == 0)
		var middle: float = lerpf(low, spring, lerpf(0.42, 0.6, _pick(salt, 2)))
		for part: int in 2:
			var from: float = low if part == 0 else middle - 0.04
			var to: float = middle + 0.04 if part == 0 else spring + 0.08
			var box := Vector3(reach, to - from, DEPTH_M + 0.1 * _pick(salt + part, 3))
			var at := Vector3(out * (outer - reach * 0.5), (from + to) * 0.5, 0.0)
			# The underside of the vault, from the pillar's inner top corner up to the lintel.
			var under := Vector3(-out * (spring - low), -(reach - pillar), 0.0).normalized()
			_course(above, salt + 2 + part, at, box, 0.12, false, under, Vector3(out * (outer - pillar), low, 0.0) - at,
				Vector3(out * reach * 0.22, 0.0, 0.0))
	var stones: int = maxi(3, 2 * roundi((width + pillar) / 3.4) + 1)
	for i: int in stones:
		var from: float = (width + pillar) * (float(i) / stones - 0.5)
		var wide: float = (width + pillar) / stones
		var tall: float = LINTEL_M + 0.2 * _pick(key + i, 4)
		# The middle stone is the key: it hangs a little lower and stands a little higher.
		var drop: float = 0.14 if i == stones / 2 else 0.0
		_course(above, key + 20 + i, Vector3(from + wide * 0.5, spring - drop + (tall + drop) * 0.5, 0.0),
			Vector3(wide + 0.1, tall + drop, DEPTH_M + 0.16 * _pick(key + i, 5)), 0.16)
	var logs := Pile.new(Color.WHITE)
	for side: float in [-1.0, 1.0]:
		var tip: float = outer + 0.06
		logs.beam(Vector3(-tip, spring + 0.13 + 0.1 * _pick(key, 6), side * 1.04), Vector3(tip, spring + 0.13 + 0.1 * _pick(key, 7), side * 1.04), 0.13, Color(0.86, 0.86, 0.86))
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pillars.broken_arrays())
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, above.broken_arrays())
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, logs.arrays())
	_made[name] = made
	return made


## A laid stone that fills `size` but for its worn corners, cut `cut` deep; `under`, if any, is one more
## cut through `through`. That one can pass close by the stone's middle, so the stone is drawn out from
## `heart`, a point well inside it. Both are measured from the middle.
static func _course(pile: Pile, key: int, at: Vector3, size: Vector3, cut: float, grounded: bool = false, under := Vector3.ZERO, through := Vector3.ZERO, heart := Vector3.ZERO, body := Color.WHITE) -> void:
	var half: Vector3 = size * 0.5
	var faces := PackedVector3Array()
	for side: int in 6:
		var normal := Vector3.ZERO
		normal[side / 2] = 1.0 if side % 2 == 0 else -1.0
		faces.append(normal / (half[side / 2] - normal.dot(heart) + (1.0 if grounded and side == 3 else 0.0)))
	for corner: int in 8:
		var way := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
		if grounded and way.y < 0.0:
			continue
		var tip: Vector3 = way * half - heart
		way *= Vector3(lerpf(0.5, 1.0, _pick(key, 30 + corner)), lerpf(0.5, 1.0, _pick(key, 40 + corner)), lerpf(0.5, 1.0, _pick(key, 50 + corner)))
		faces.append(_face(way, way.normalized().dot(tip) - cut * lerpf(0.7, 2.0, _pick(key, 60 + corner))))
	if under != Vector3.ZERO:
		faces.append(under / under.dot(through - heart))
	var shade: float = lerpf(0.78, 0.92, _pick(key, 8))
	pile.stone(at + heart, size, faces, body * Color(shade, shade, shade), PLAIN, true, at.y - half.y if grounded else -INF)


## A timber support arch `span` meters wide and `height` high: round posts on stone feet, a log across
## them, a brace in each corner, and bands round the posts and the log.
static func support_arch(span: float, height: float, wood: Color, foot: Color, metal: Color) -> ArrayMesh:
	var key: String = "support%.2f/%.2f" % [span, height]
	if _made.has(key):
		return _made[key]
	var pile := Pile.new(foot)
	var half: float = span * 0.5
	for out: float in [-1.0, 1.0]:
		var x: float = out * half
		_course(pile, 3 + int(out), Vector3(x, 0.09, 0.0), Vector3(0.44, 0.18, 0.44), 0.05, true, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, foot)
		pile.beam(Vector3(x, 0.1, 0.0), Vector3(x, height + 0.04, 0.0), 0.15, wood)
		pile.beam(Vector3(x, height - 0.64, 0.0), Vector3(x - out * 0.56, height + 0.02, 0.0), 0.095, wood.darkened(0.08))
		for ring: Vector2 in [Vector2(height - 0.32, 0.2), Vector2(height - 0.78, 0.16)]:
			pile.beam(Vector3(x, ring.x, 0.0), Vector3(x, ring.x + ring.y, 0.0), 0.185, metal)
	pile.beam(Vector3(-half - 0.27, height + 0.1, 0.0), Vector3(half + 0.27, height + 0.13, 0.0), 0.19, wood.lightened(0.1))
	for out: float in [-1.0, 1.0]:
		pile.beam(Vector3(out * half - 0.07, height + 0.115, 0.0), Vector3(out * half + 0.07, height + 0.115, 0.0), 0.215, metal)
	_made[key] = pile.mesh()
	return _made[key]


## What a cave-in leaves, about a meter wide: a low bank of grit, a heap of broken rock and two snapped props.
static func rubble(tones: Array[Color], dust: Color, wood: Color) -> ArrayMesh:
	var key: String = "rubble%s%s" % [tones[0].to_html(), dust.to_html()]
	if _made.has(key):
		return _made[key]
	var pile := Pile.new(dust)
	const GRIT: Array[Vector2] = [Vector2(0.0, 0.2), Vector2(0.32, 0.13), Vector2(0.62, -0.01)]
	for ring: int in GRIT.size():
		for i: int in 12:
			var turn: float = TAU * i / 12.0
			var reach: float = GRIT[ring].x * (1.0 + 0.16 * sin(turn * 3.0 + 1.0) + 0.08 * sin(turn * 5.0))
			pile.vertices.append(Vector3(cos(turn) * reach, GRIT[ring].y, sin(turn) * reach * 0.88))
			pile.normals.append(Vector3(cos(turn) * 0.3, 1.0, sin(turn) * 0.3).normalized())
			pile.colors.append(dust)
	for ring: int in GRIT.size() - 1:
		for i: int in 12:
			var a: int = ring * 12 + i
			var b: int = ring * 12 + (i + 1) % 12
			pile.indices.append_array([a, a + 12, b, b, a + 12, b + 12])
	const STONES: Array[Vector4] = [Vector4(-0.16, 0.12, -0.1, 0.52), Vector4(0.24, 0.1, 0.06, 0.44), Vector4(0.04, 0.36, -0.06, 0.36),
		Vector4(-0.3, 0.07, 0.24, 0.27), Vector4(0.12, 0.08, 0.34, 0.24), Vector4(0.42, 0.04, -0.24, 0.2), Vector4(-0.5, 0.0, 0.04, 0.17), Vector4(0.5, 0.0, 0.3, 0.13)]
	for i: int in STONES.size():
		var s: Vector4 = STONES[i]
		_lay(pile, 11 + i, Vector3(s.x, s.y, s.z), Vector3(s.w * 1.1, s.w * 0.86, s.w), tones[i % tones.size()], ROUGH if i < 5 else SMALL)
	pile.beam(Vector3(-0.5, 0.05, 0.36), Vector3(-0.12, 0.62, 0.14), 0.07, wood)
	pile.beam(Vector3(0.46, 0.08, -0.3), Vector3(0.24, 0.5, -0.12), 0.06, wood.lightened(0.06))
	_made[key] = pile.broken()
	return _made[key]


# ------------------------------------------------------------------ the small scatter

## Stones for one kind of the zone scatter, filling `size` and centered.
static func scatter(kind: StringName, size: Vector3, tones: Array[Color], dust: Color) -> ArrayMesh:
	var pile := Pile.new(dust)
	var key: int = hash(String(kind)) % 97
	if kind == &"fallen_layer":
		# Two thin beds that slid off each other.
		pile.add(loose(1, tones[0], dust, ROUGH), Transform3D(Basis.from_scale(Vector3(1.0, 0.2, 0.62)), Vector3(0, 0.08, 0)))
		pile.add(loose(2, tones[1], dust, ROUGH), Transform3D(Basis(Vector3.UP, 0.4) * Basis.from_scale(Vector3(0.62, 0.17, 0.46)), Vector3(0.1, 0.22, -0.03)))
		_lay(pile, 7, Vector3(-0.42, 0, 0.3), Vector3(0.2, 0.13, 0.16), tones[1], SMALL)
	else:
		var places: Array[Vector3] = [Vector3(-0.12, 0.78, -0.06), Vector3(0.3, 0.56, 0.14), Vector3(-0.32, 0.42, 0.3), Vector3(0.12, 0.3, 0.42), Vector3(0.44, 0.24, -0.28)]
		for i: int in places.size():
			var wide: float = places[i].y
			_lay(pile, key + i, Vector3(places[i].x, 0, places[i].z), Vector3(wide * 1.1, wide * 0.85, wide), tones[i % tones.size()], ROUGH if i < 1 else SMALL)
	pile.fit(size, Vector3.ZERO)
	return pile.broken()


# ------------------------------------------------------------------ pools

## The shore of still water that fills `water_cells`, its surface `water` meters above the floor (or
## below it). Cells of CELL_M; `corner` is where cell 0, 0 begins. Surfaces: the wet rock, and a tint
## for the shelf under the water and the damp floor outside. No loose stones along the `rocky` cells or
## near the spots in `clear`, no shore at all along the `taken` ones. `wet` is false for a drained pool.
static func shore(water_cells: Array[Vector2i], corner: Vector2, water: float, tones: Array[Color], shelf: Color, wet: bool,
		rocky: Array[Vector2i], taken: Array[Vector2i], clear: Array[Vector2], rock: Material, tint: Material) -> ArrayMesh:
	var pile := Pile.new(tones[0].lightened(0.1))
	var film := Pile.new(shelf)
	var crest: float = maxf(water, 0.0) + 0.05
	var damp := Color(tones[1], 0.5)
	for line: Array in _outlines(water_cells):
		var round: int = line.size()
		var key: int = absi(roundi((line[0]["at"] as Vector2).dot(Vector2(3, 7)))) % 89
		var bank_from: int = pile.vertices.size()
		var film_from: int = film.vertices.size()
		var open: Array[bool] = []
		# A long shore carries its stones further apart.
		var bare: float = 1.0 - 0.8 * minf(1.0, 90.0 / round)
		for i: int in round:
			var spoke: Dictionary = line[i]
			var flat: Vector2 = (spoke["at"] as Vector2) * TunnelRock.CELL_M + corner
			var at := Vector3(flat.x, 0, flat.y)
			var way := Vector3(spoke["way"].x, 0, spoke["way"].y)
			var beyond: Array = spoke["beyond"]
			open.append(beyond.any(func(cell: Vector2i) -> bool: return not taken.has(cell)))
			# Waves that close up after one time round.
			var along: float = TAU * i / round
			var wave: float = 0.6 * sin(along * roundf(round / 7.0) + key) + 0.4 * sin(along * roundf(round / 3.4) - key)
			var broad: float = 0.5 + 0.5 * sin(along * roundf(round / 17.0) + key * 2)
			var edge: float = -0.42 + 0.22 * wave
			for step: Vector3 in [Vector3(edge - 0.3, water - 0.06, 0.0), Vector3(edge, water + 0.004, 0.45), Vector3(-0.12 + 0.06 * wave, crest, 1.0),
					Vector3(0.36, maxf(crest * 0.7, 0.03), 0.7), Vector3(0.74 + 0.16 * wave, -0.02, 0.3)]:
				pile.vertices.append(at + way * step.x + Vector3.UP * step.y)
				pile.normals.append(Vector3.UP)
				pile.colors.append(tones[1].lerp(tones[0], step.z * (0.62 + 0.38 * wave)))
			var high: float = water + 0.012
			for step: Vector3 in [Vector3(edge - 0.6 - 0.7 * broad, high, 0.0), Vector3(edge - 0.2 - 0.4 * broad, high, 0.42), Vector3(edge + 0.02, high, 0.72)]:
				film.vertices.append(at + way * step.x + Vector3.UP * step.y)
				film.colors.append(Color(shelf, step.z if open[i] else 0.0))
			for step: Vector2 in [Vector2(0.6, 0.6), Vector2(1.05 + 0.2 * wave, 0.35), Vector2(1.6 + 0.35 * wave, 0.0)]:
				film.vertices.append(at + way * step.x + Vector3.UP * 0.012)
				film.colors.append(Color(damp, step.y if open[i] else 0.0))
			for ring: int in 6:
				film.normals.append(Vector3.UP)
			if beyond.any(func(cell: Vector2i) -> bool: return rocky.has(cell) or taken.has(cell)):
				continue
			for more: int in 2:
				var salt: int = key + i * 5 + more * 311
				if _pick(salt, 4) < (bare if more == 0 else (1.0 + bare) * 0.5):
					continue
				var big: float = lerpf(0.26, 0.95, pow(_pick(salt, 5), 2.2)) if more == 0 else lerpf(0.12, 0.3, _pick(salt, 5))
				var out: float = lerpf(-0.5, 0.25, _pick(salt, 6)) if more == 0 else lerpf(-1.0, 0.75, _pick(salt, 6))
				var place: Vector3 = at + way * out + way.cross(Vector3.UP) * 0.4 * (_pick(salt, 7) - 0.5)
				if clear.any(func(spot: Vector2) -> bool: return Vector2(place.x, place.z).distance_to(spot) < 1.1):
					continue
				place.y = (water - 0.05) if out < -0.4 else crest * 0.5 if out < 0.4 else 0.0
				_lay(pile, salt, place, Vector3(big * 1.2, minf(big * 0.6, 0.34), big), tones[salt % tones.size()], ROUGH if big > 0.42 else SMALL)
		_rings(pile, bank_from, open, 5, [0, 1, 2, 3])
		_rings(film, film_from, open, 6, [0, 1, 3, 4] if wet else [3, 4])
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pile.broken_arrays())
	made.surface_set_material(0, rock)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, film.arrays())
	made.surface_set_material(1, tint)
	return made


## The closed lines round a set of cells, in cells, the cells on the inside. Every line is a row of
## spokes about half a meter apart: "at", the "way" out, and the cells "beyond" it. Corners are rounded.
static func _outlines(cells: Array[Vector2i]) -> Array[Array]:
	const CORNER: float = 0.3
	const STEPS: int = 6
	const BEND: int = 3
	# Every open side of a cell, by the point it starts from and the way it runs.
	var sides: Dictionary[Vector4i, bool] = {}
	for cell: Vector2i in cells:
		for turn: int in 4:
			var ahead: Vector2i = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP][turn]
			if not cells.has(cell + Vector2i(ahead.y, -ahead.x)):
				var from: Vector2i = cell + [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)][turn]
				sides[Vector4i(from.x, from.y, ahead.x, ahead.y)] = true
	var out: Array[Array] = []
	while not sides.is_empty():
		var line: Array[Vector4i] = []
		var side: Vector4i = sides.keys()[0]
		while sides.has(side):
			sides.erase(side)
			line.append(side)
			var ahead := Vector2i(side.z, side.w)
			var end: Vector2i = Vector2i(side.x, side.y) + ahead
			for next: Vector2i in [Vector2i(-ahead.y, ahead.x), ahead, Vector2i(ahead.y, -ahead.x)]:
				side = Vector4i(end.x, end.y, next.x, next.y)
				if sides.has(side):
					break
		var spokes: Array[Dictionary] = []
		for i: int in line.size():
			side = line[i]
			var ahead := Vector2(side.z, side.w)
			var way := Vector2(ahead.y, -ahead.x)
			var before := Vector2(line[i - 1].z, line[i - 1].w)
			var after := Vector2(line[(i + 1) % line.size()].z, line[(i + 1) % line.size()].w)
			var from := Vector2(side.x, side.y)
			var beyond: Vector2i = _beyond(side)
			var first: float = 0.0 if before == ahead else CORNER
			var last: float = 1.0 if after == ahead else 1.0 - CORNER
			var steps: int = maxi(roundi((last - first) * STEPS), 2)
			for step: int in steps + (0 if after == ahead else 1):
				spokes.append({"at": from + ahead * lerpf(first, last, float(step) / steps), "way": way, "beyond": [beyond]})
			if after == ahead:
				continue
			var next_way := Vector2(after.y, -after.x)
			# Inside the water at an outer corner, outside it at an inner one.
			var bulge: float = 1.0 if after.dot(way) < 0.0 else -1.0
			var hub: Vector2 = from + ahead - (way + next_way) * CORNER * bulge
			for step: int in range(1, BEND):
				var turned: Vector2 = way.slerp(next_way, float(step) / BEND)
				spokes.append({"at": hub + turned * CORNER * bulge, "way": turned, "beyond": [beyond, _beyond(line[(i + 1) % line.size()])]})
		out.append(spokes)
	return out


## The cell on the far side of an open side.
static func _beyond(side: Vector4i) -> Vector2i:
	var middle := Vector2(side.x, side.y) + Vector2(side.z, side.w) * 0.5
	return Vector2i((middle + Vector2(side.w, -side.z) * 0.5).floor())


## Joins rings of points that were laid `wide` to a spoke, from the inside out, where the shore is open.
static func _rings(pile: Pile, first: int, open: Array[bool], wide: int, joins: Array) -> void:
	for i: int in open.size():
		var next: int = (i + 1) % open.size()
		if not open[i] and not open[next]:
			continue
		for ring: int in joins:
			var a: int = first + i * wide + ring
			var b: int = first + next * wide + ring
			pile.indices.append_array([a, a + 1, b, b, a + 1, b + 1])
