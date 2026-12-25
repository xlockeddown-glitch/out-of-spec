class_name OwnMoonDents
extends RefCounted
## Gives the hollows of the farm's own moon their form (slice 638): a worn pale rim, a wall in shade and a wall in the
## light, in each rock's own colors. OwnMoonGround lays this over its finished mesh. Where the ground lies is left
## alone: the points added here lie on the skin that was there, and only what the light sees and the colors change.

## Points added between two rings, and between two segments, where a hollow lies.
const DOWN := 4
const ROUND := 2
## How far out a hollow changes anything, in radii.
const REACH := 1.45
const WAYS := 48
## The steepest a hollow tilts the light: past this the cute look's bands turn a wall black.
const STEEP := 0.60


## One hollow as the light sees it: its place, its worn rim round the way, and what `at` last found.
class Dent:
	var where: Vector2
	var wide: float
	var deep: float  # added to the ground's own depth, for the light only
	var toward: Vector2  # the way to the sun along the ground
	var worn := PackedFloat32Array()
	var high := PackedFloat32Array()
	var lean: Vector2
	var floors: float
	var crest: float
	var shaded: float
	var sunny: float

	func _init(row: Array, sun: Vector2, noise: FastNoiseLite) -> void:
		where = row[0]
		wide = row[1]
		deep = maxf(0.34 * wide - float(row[2]), 0.12 * wide)
		toward = sun
		for a: int in WAYS + 1:
			var way: Vector2 = Vector2.from_angle(TAU * (a % WAYS) / WAYS)
			worn.append(1.0 + 0.20 * noise.get_noise_2dv(where * 3.0 + way * 5.0))
			high.append(clampf(0.95 + 1.6 * noise.get_noise_2dv(where * 5.0 + way * 11.0), 0.30, 1.5))

	## Works out what this hollow does at (x, z); false if nothing.
	func at(flat: Vector2) -> bool:
		var from: Vector2 = (flat - where) / wide
		var far: float = from.length()
		if far >= REACH:
			return false
		var turn: float = fposmod(from.angle(), TAU) * WAYS / TAU
		var a: int = mini(int(turn), WAYS - 1)
		var off: float = far * lerpf(worn[a], worn[a + 1], turn - a)
		var tall: float = lerpf(high[a], high[a + 1], turn - a)
		var out: Vector2 = from / maxf(far, 0.001)
		var fade: float = 1.0 - smoothstep(1.25, REACH, far)
		lean = out * ((_form(off + 0.02, tall) - _form(off - 0.02, tall)) / (0.04 * wide)) * fade
		var lip: float = (off - 1.04) / (0.15 if off < 1.04 else 0.20)
		crest = exp(-lip * lip) * tall * fade
		floors = 1.0 - smoothstep(0.55, 1.0, off)
		shaded = 0.0
		sunny = 0.0
		if off < 1.1:
			# How far it is from here to the rim, straight toward the sun.
			var ahead: float = out.dot(toward) * off
			var gap: float = sqrt(maxf(ahead * ahead + 1.0 - off * off, 0.0)) - ahead
			shaded = (1.0 - smoothstep(0.08, 0.60, gap)) * smoothstep(1.02, 0.74, off)
			sunny = smoothstep(0.42, 0.72, off) * (1.0 - smoothstep(0.94, 1.08, off)) * smoothstep(0.05, 0.85, -out.dot(toward))
		return true

	func _form(off: float, tall: float) -> float:
		var lip: float = (off - 1.04) / (0.20 if off < 1.04 else 0.24)
		var bowl: float = -1.0 + 0.16 * smoothstep(0.0, 0.5, off) + 0.84 * smoothstep(0.38, 1.0, off)
		return deep * (bowl + 0.36 * tall * exp(-lip * lip))


## Changes the arrays of a rock's skin (`rings` by `segments` points, the top half first) where `hollows` lie, and
## makes its triangles anew. `sun` is the way to the sun, `look` the rock's colors.
static func lay(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, rings: int, segments: int,
		half: Vector2, hollows: Array, sun: Vector3, look: Dictionary, noise: FastNoiseLite) -> PackedInt32Array:
	var top: int = rings / 2
	var dents: Array[Dent] = []
	# Which hollows reach each point, a bit for each.
	var reached := PackedInt32Array()
	reached.resize((rings + 1) * segments)
	for row: Array in hollows:
		var dent := Dent.new(row, Vector2(sun.x, sun.z).normalized(), noise)
		var bit: int = 1 << dents.size()
		dents.append(dent)
		var out: float = Vector2(dent.where.dot(OwnMoonGround.RIGHT) / half.x, dent.where.dot(OwnMoonGround.AWAY) / half.y).length()
		var width: float = dent.wide * REACH / minf(half.x, half.y)
		var first: int = floori(asin(clampf(out - width, 0.0, 1.0)) * rings / PI)
		var last: int = mini(ceili(asin(clampf(out + width, 0.0, 1.0)) * rings / PI), top)
		for v: int in range(first * segments, (last + 1) * segments):
			if Vector2(verts[v].x, verts[v].z).distance_squared_to(dent.where) < pow(dent.wide * REACH, 2.0):
				reached[v] |= bit
	var colors: Array[Color] = _colors(look)
	var index := PackedInt32Array()
	var known := PackedInt32Array()  # the mesh's point for a point of the fine net, 0 before it is made
	known.resize((top * DOWN + 1) * segments * ROUND)
	var plain := PackedInt32Array()
	for ring: int in rings:
		for segment: int in segments:
			var next: int = ring * segments + (segment + 1) % segments
			var a: int = ring * segments + segment
			var mask: int = 0
			if ring < top:
				mask = reached[a] | reached[next] | reached[a + segments] | reached[next + segments]
			if mask == 0:
				plain.append(a)
				continue
			var net := PackedInt32Array()
			for i: int in DOWN + 1:
				for j: int in ROUND + 1:
					net.append(_point(ring * DOWN + i, segment * ROUND + j, segments, verts, normals, tints, known))
			for i: int in DOWN:
				for j: int in ROUND:
					var p: int = net[i * (ROUND + 1) + j]
					var q: int = net[i * (ROUND + 1) + j + 1]
					var r: int = net[(i + 1) * (ROUND + 1) + j]
					index.append_array([p, q, r, q, net[(i + 1) * (ROUND + 1) + j + 1], r])
	for a: int in plain:
		_join(a, segments, top, verts, normals, tints, known, index)
	# Now every point there is gets its form and color: those of the skin first, then the added ones.
	for v: int in verts.size():
		if v < reached.size() and reached[v] == 0:
			continue
		var flat := Vector2(verts[v].x, verts[v].z)
		var lean := Vector2.ZERO
		var tint: Color = tints[v]
		for d: int in dents.size():
			var dent: Dent = dents[d]
			if (v >= reached.size() or reached[v] >> d & 1) and dent.at(flat):
				lean += dent.lean
				tint = tint.lerp(colors[0], minf(0.70 * dent.crest, 0.85)).lerp(colors[1], colors[1].a * dent.floors)
				tint = tint.lerp(colors[0], 0.75 * dent.sunny).lerp(colors[2], 0.78 * dent.shaded)
		lean = lean.limit_length(STEEP)
		var up: float = maxf(normals[v].y, 0.05)
		normals[v] = Vector3(normals[v].x / up - lean.x, 1.0, normals[v].z / up - lean.y).normalized()
		tint.a = 1.0
		tints[v] = tint
	return index


## A hollow's rim, floor (alpha: how much of it) and shade, out of the rock's own colors.
static func _colors(look: Dictionary) -> Array[Color]:
	var ground: Color = look["ground"]
	var hollow: Color = look["hollow"]
	# Where the hollow is lighter than the ground, pale dust has gathered in it and shows more.
	var dusty: bool = hollow.get_luminance() > ground.get_luminance()
	var floors: Color = hollow if dusty else ground.lerp(hollow, 0.6)
	return [ground.lightened(0.16), Color(floors, 0.62 if dusty else 0.45), ground.lerp(hollow, 0.0 if dusty else 0.4).darkened(0.42)]


## The point (i, j) of the fine net: the skin's own, or a new one on the skin between its neighbors.
static func _point(i: int, j: int, segments: int, verts: PackedVector3Array, normals: PackedVector3Array,
		tints: PackedColorArray, known: PackedInt32Array) -> int:
	j %= segments * ROUND
	var a: int = i / DOWN * segments + j / ROUND
	if i % DOWN == 0 and j % ROUND == 0:
		return a
	var k: int = i * segments * ROUND + j
	if known[k] > 0:
		return known[k]
	var b: int = i / DOWN * segments + (j / ROUND + 1) % segments
	var down: float = float(i % DOWN) / DOWN
	var along: float = float(j % ROUND) / ROUND
	var below: int = segments if i % DOWN else 0
	known[k] = verts.size()
	verts.append(verts[a].lerp(verts[b], along).lerp(verts[a + below].lerp(verts[b + below], along), down))
	normals.append(normals[a].lerp(normals[b], along).lerp(normals[a + below].lerp(normals[b + below], along), down).normalized())
	tints.append(tints[a].lerp(tints[b], along).lerp(tints[a + below].lerp(tints[b + below], along), down))
	return known[k]


## The triangles of a square no hollow reaches. If a square next to it got more points, they are joined in, so that no
## gap shows.
static func _join(a: int, segments: int, top: int, verts: PackedVector3Array, normals: PackedVector3Array,
		tints: PackedColorArray, known: PackedInt32Array, index: PackedInt32Array) -> void:
	var ring: int = a / segments
	var segment: int = a % segments
	var b: int = ring * segments + (segment + 1) % segments
	var i: int = ring * DOWN
	var j: int = segment * ROUND
	var wide: int = segments * ROUND
	var round_it := PackedInt32Array([a])
	if ring <= top:
		for s: int in range(1, ROUND):
			_add(round_it, known[i * wide + j + s])
	round_it.append(b)
	if ring < top:
		for s: int in range(1, DOWN):
			_add(round_it, known[(i + s) * wide + (j + ROUND) % wide])
	round_it.append(b + segments)
	if ring < top:
		for s: int in range(1, ROUND):
			_add(round_it, known[(i + DOWN) * wide + j + ROUND - s])
	round_it.append(a + segments)
	if ring < top:
		for s: int in range(1, DOWN):
			_add(round_it, known[(i + DOWN - s) * wide + j])
	if round_it.size() == 4:
		index.append_array([a, b, a + segments, b, b + segments, a + segments])
		return
	var middle: int = verts.size()
	verts.append((verts[a] + verts[b] + verts[a + segments] + verts[b + segments]) * 0.25)
	normals.append((normals[a] + normals[b] + normals[a + segments] + normals[b + segments]).normalized())
	tints.append(tints[a].lerp(tints[b], 0.5).lerp(tints[a + segments].lerp(tints[b + segments], 0.5), 0.5))
	for c: int in round_it.size():
		index.append_array([middle, round_it[c], round_it[(c + 1) % round_it.size()]])


static func _add(round_it: PackedInt32Array, point: int) -> void:
	if point > 0:
		round_it.append(point)
