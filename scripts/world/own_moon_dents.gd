class_name OwnMoonDents
extends RefCounted
## Gives the hollows of the farm's own moon their form (slice 638): a worn pale rim, a wall in shade and a wall in the
## light, in each rock's own colors. It is a skin of its own, a hair over the rock's: the rock's mesh and the ground a
## walker stands on stay as they were, and only what the light sees and the colors change.

## How far over the rock's skin it lies, m.
const PROUD_M := 0.025
## How many times finer than the rock's own it is, down the rock and round it.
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


## The hollows' own mesh, over the top half of a rock's skin (`rings` by `segments` squares, two triangles each, from
## the top down) wherever `hollows` lie. `sun` is the way to the sun, `look` the rock's colors, and `grain` roughens a
## color at a place as the rock's own are.
static func over(skin: ArrayMesh, segments: int, rings: int, half: Vector2, hollows: Array, sun: Vector3, look: Dictionary,
		noise: FastNoiseLite, grain: Callable) -> ArrayMesh:
	var parts: Array = skin.surface_get_arrays(0)
	var stone: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
	var facing: PackedVector3Array = parts[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = parts[Mesh.ARRAY_INDEX]
	var top: int = rings / 2
	var dents: Array[Dent] = []
	# Which hollows reach each square, a bit for each.
	var reached := PackedInt32Array()
	reached.resize(top * segments)
	for row: Array in hollows:
		var dent := Dent.new(row, Vector2(sun.x, sun.z).normalized(), noise)
		var bit: int = 1 << dents.size()
		dents.append(dent)
		var out: float = Vector2(dent.where.dot(OwnMoonGround.RIGHT) / half.x, dent.where.dot(OwnMoonGround.AWAY) / half.y).length()
		var width: float = dent.wide * REACH / minf(half.x, half.y)
		var first: int = floori(asin(clampf(out - width, 0.0, 1.0)) * rings / PI)
		var last: int = mini(ceili(asin(clampf(out + width, 0.0, 1.0)) * rings / PI), top - 1)
		for v: int in range(first * segments, (last + 1) * segments):
			var p: Vector3 = stone[order[v * 6]]
			if Vector2(p.x, p.z).distance_squared_to(dent.where) < pow(dent.wide * REACH, 2.0):
				# The point is a corner of four squares.
				var before: int = v - 1 if v % segments else v + segments - 1
				for square: int in [v, before, v - segments, before - segments]:
					if square >= 0:
						reached[square] |= bit
	var colors: Array[Color] = _colors(look)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	var known := PackedInt32Array()  # which point of this mesh a point of the fine net is, plus 1; 0 before it is made
	known.resize((top * DOWN + 1) * segments * ROUND)
	for square: int in reached.size():
		if reached[square] == 0:
			continue
		var net := PackedInt32Array()
		for i: int in DOWN + 1:
			for j: int in ROUND + 1:
				var k: int = (square / segments * DOWN + i) * segments * ROUND + (square % segments * ROUND + j) % (segments * ROUND)
				if known[k] == 0:
					# On the skin's own two triangles: [a, b, c] and [b, d, c].
					var down: float = float(i) / DOWN
					var along: float = float(j) / ROUND
					var low: bool = down + along > 1.0
					var corners: PackedInt32Array = order.slice(square * 6 + (3 if low else 0), square * 6 + (6 if low else 3))
					var share := Vector3(1.0 - down, down + along - 1.0, 1.0 - along) if low else Vector3(1.0 - down - along, along, down)
					var at := Vector3.ZERO
					var up := Vector3.ZERO
					for c: int in 3:
						at += stone[corners[c]] * share[c]
						up += facing[corners[c]] * share[c]
					up = up.normalized()
					verts.append(at + up * PROUD_M)
					normals.append(up)
					tints.append(grain.call(look["ground"], at))
					known[k] = verts.size()
					_shape(verts.size() - 1, at, dents, colors, normals, tints)
				net.append(known[k] - 1)
		for i: int in DOWN:
			for j: int in ROUND:
				var p: int = net[i * (ROUND + 1) + j]
				var q: int = net[i * (ROUND + 1) + j + 1]
				var r: int = net[(i + 1) * (ROUND + 1) + j]
				index.append_array([p, q, r, q, net[(i + 1) * (ROUND + 1) + j + 1], r])
	parts = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = verts
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	parts[Mesh.ARRAY_INDEX] = index
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


## Leans the light and colors point `v`, which lies at `at`, as the hollows there say.
static func _shape(v: int, at: Vector3, dents: Array[Dent], colors: Array[Color], normals: PackedVector3Array, tints: PackedColorArray) -> void:
	var lean := Vector2.ZERO
	var tint: Color = tints[v]
	for dent: Dent in dents:
		if dent.at(Vector2(at.x, at.z)):
			lean += dent.lean
			tint = tint.lerp(colors[0], minf(0.70 * dent.crest, 0.85)).lerp(colors[1], colors[1].a * dent.floors)
			tint = tint.lerp(colors[0], 0.75 * dent.sunny).lerp(colors[2], 0.78 * dent.shaded)
	lean = lean.limit_length(STEEP)
	var up: float = maxf(normals[v].y, 0.05)
	normals[v] = Vector3(normals[v].x / up - lean.x, 1.0, normals[v].z / up - lean.y).normalized()
	tint.a = 1.0
	tints[v] = tint


## A hollow's rim, floor (alpha: how much of it) and shade, out of the rock's own colors.
static func _colors(look: Dictionary) -> Array[Color]:
	var ground: Color = look["ground"]
	var hollow: Color = look["hollow"]
	# Where the hollow is lighter than the ground, pale dust has gathered in it and shows more.
	var dusty: bool = hollow.get_luminance() > ground.get_luminance()
	var floors: Color = hollow if dusty else ground.lerp(hollow, 0.6)
	return [ground.lightened(0.16), Color(floors, 0.62 if dusty else 0.45), ground.lerp(hollow, 0.0 if dusty else 0.4).darkened(0.42)]
