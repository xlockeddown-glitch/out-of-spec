class_name MoonGroundForm
extends RefCounted
## What gives the small moons' ground its form (slice 638): craters with a worn rim, a wall in shade and a wall in the
## light, and drifts of dust that run out in thin tongues. MoonGround lays it into its mesh. It only fills in the
## form the light sees and the tints: how high the walked ground lies stays MoonGround's to say.

## The way the wind blew the dust, and how far one drift's own wind may turn from it, radians.
const WIND := Vector2(0.94, -0.34)
const WIND_TURN := 0.45
const RIPPLE_M := 1.9


## How many ways round a crater its rim is worked out for.
const WAYS := 72
## The corners of a square of the net in turn, and the square that lies past the side after each.
const CORNERS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
const BESIDE: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## The steepest the light sees any ground: past this the cute look's bands turn a wall black.
const STEEP := 0.72
## The ice cave's floor: clear old ice, the frost between, and the way the sheen lies over the ice.
const CLEAR_ICE := Color(0.17, 0.44, 0.62)
const SHEEN := Color(0.62, 0.86, 0.95)
const FROST := Color(0.66, 0.80, 0.88)
const CLEFT := Color(0.09, 0.22, 0.36)
## Where the cave's cracks begin (x, z) and which way they run, radians.
const CRACKS: Array[Vector3] = [Vector3(-5.8, 5.9, -0.12), Vector3(3.4, -5.6, 0.55), Vector3(9.6, 2.2, 2.5), Vector3(-10.2, 0.4, 0.9)]
const SHEEN_WAY := Vector2(0.45, 0.89)


## What the craters do to the ground, on a net twice as fine as the ground's own, which has every second point of it:
## the form they add, as deep as it looks (m), and how much of each thing is there, 0 to 1.
class Field:
	var axis := PackedFloat32Array()  # the fine net's points along one side
	var wide: int
	var own: int  # points along one side of the ground's own net
	var reach: float  # half of the walked square
	var form := PackedFloat32Array()
	var floors := PackedFloat32Array()  # the middle of a crater
	var crest := PackedFloat32Array()  # its rim
	var thrown := PackedFloat32Array()  # the light dust thrown out round it
	var shaded := PackedFloat32Array()  # what the rim keeps the sun off
	var sunny := PackedFloat32Array()  # the wall that faces the sun
	var split := PackedByteArray()  # squares of the ground's own net: 2 gets points in between, 1 lies next to one

	func _init(coarse: PackedFloat32Array, walked: float) -> void:
		own = coarse.size()
		reach = walked - 0.5
		for i: int in own - 1:
			axis.append(coarse[i])
			axis.append((coarse[i] + coarse[i + 1]) * 0.5)
		axis.append(coarse[-1])
		wide = axis.size()
		form.resize(wide * wide)
		floors.resize(wide * wide)
		crest.resize(wide * wide)
		thrown.resize(wide * wide)
		shaded.resize(wide * wide)
		sunny.resize(wide * wide)
		split.resize(own * own)

	## Marks the square that starts at point (i, j) of the fine net, if people walk there.
	func mark(i: int, j: int) -> void:
		if maxf(absf(axis[i]), absf(axis[j])) > reach:
			return
		var a: int = (j >> 1) * own + (i >> 1)
		if split[a] == 2:
			return
		split[a] = 2
		split[a - 1] = maxi(split[a - 1], 1)
		split[a + 1] = maxi(split[a + 1], 1)
		split[a - own] = maxi(split[a - own], 1)
		split[a + own] = maxi(split[a + own], 1)


## A crater: `bowl` is where (x, z) and its radius, `sun` the way to the sun, `fresh` 1 for a planned one and less for
## a small old one that dust has softened.
static func crater(field: Field, bowl: Vector3, sun: Vector3, fresh: float, fine: FastNoiseLite) -> void:
	var axis: PackedFloat32Array = field.axis
	var toward := Vector2(sun.x, sun.z).normalized()
	var deep: float = bowl.z * lerpf(0.26, 0.37, fresh)
	var round_it: float = lerpf(1.35, 2.1, fresh)
	var reach: float = bowl.z * round_it
	# How far over the floor the rim's shadow falls, in radii.
	var cast: float = lerpf(0.42, 0.62, fresh)
	# The rim is worn: wider here and narrower there, high in places and almost gone in others.
	var worn := PackedFloat32Array()
	var high := PackedFloat32Array()
	var rays := PackedFloat32Array()
	for a: int in WAYS + 1:
		var way := Vector2.from_angle(TAU * (a % WAYS) / WAYS)
		worn.append(1.0 + 0.15 * fine.get_noise_2d(bowl.x + way.x * 3.6, bowl.y + way.y * 3.6))
		high.append(clampf(0.95 + 1.5 * fine.get_noise_2d(bowl.y + way.x * 8.0 + 60.0, bowl.x + way.y * 8.0), 0.35, 1.5))
		rays.append(smoothstep(-0.12, 0.30, fine.get_noise_2d(bowl.x + way.x * 11.0, bowl.y + way.y * 11.0 + 30.0)))
	for j: int in range(axis.bsearch(bowl.y - reach), axis.bsearch(bowl.y + reach)):
		for i: int in range(axis.bsearch(bowl.x - reach), axis.bsearch(bowl.x + reach)):
			var x: float = (axis[i] - bowl.x) / bowl.z
			var z: float = (axis[j] - bowl.y) / bowl.z
			var far: float = sqrt(x * x + z * z)
			# The points in between are only asked for near the rim and inside it.
			if far > (1.5 if (i | j) & 1 else round_it):
				continue
			var turn: float = fposmod(atan2(z, x), TAU) * WAYS / TAU
			var a: int = mini(int(turn), WAYS - 1)
			turn -= a
			var off: float = far * lerpf(worn[a], worn[a + 1], turn)
			var tall: float = lerpf(high[a], high[a + 1], turn)
			var k: int = j * field.wide + i
			if off < 1.2 and (i | j) & 1 == 0:
				field.mark(i, j)
			var lip: float = (off - 1.06) / (0.18 if off < 1.06 else 0.24)
			lip = exp(-lip * lip) * tall
			field.form[k] += 0.34 * deep * lip
			field.crest[k] = maxf(field.crest[k], lip * lerpf(0.55, 0.85, fresh))
			if off < 1.1:
				if off < 1.0:
					field.form[k] += deep * (-1.0 + 0.16 * smoothstep(0.0, 0.5, off) + 0.84 * smoothstep(0.40, 1.0, off))
					field.floors[k] = maxf(field.floors[k], 1.0 - smoothstep(0.55, 0.98, off))
					# How far it is from here to the rim, straight toward the sun.
					var ahead: float = (x * toward.x + z * toward.y) * off / maxf(far, 0.001)
					var gap: float = sqrt(maxf(ahead * ahead + 1.0 - off * off, 0.0)) - ahead
					field.shaded[k] = maxf(field.shaded[k], (1.0 - smoothstep(0.10, cast, gap)) * smoothstep(1.0, 0.86, off) * lerpf(0.65, 1.0, fresh))
				var wall: float = smoothstep(0.42, 0.72, off) * (1.0 - smoothstep(0.94, 1.08, off))
				field.sunny[k] = maxf(field.sunny[k], wall * smoothstep(0.05, 0.85, -(x * toward.x + z * toward.y) / maxf(far, 0.001)) * lerpf(0.65, 1.0, fresh))
			if off > 1.0:
				var ray: float = lerpf(rays[a], rays[a + 1], turn)
				field.thrown[k] = maxf(field.thrown[k], (0.35 + 0.65 * ray) * (1.0 - smoothstep(1.15, 1.5 + 0.55 * ray, off)) * fresh)


## A drift of tan dust round `pool` (x, z, radius), on the ground's own net: how much `dust` covers a point, how light
## and thick its `heap` is and the `form` it adds. No two are alike: each has its own wind and its own ragged edge.
static func drift(axis: PackedFloat32Array, dust: PackedFloat32Array, heap: PackedFloat32Array, form: PackedFloat32Array,
		pool: Vector3, broad: FastNoiseLite, fine: FastNoiseLite) -> void:
	var turn: float = _own(pool)
	var wind: Vector2 = WIND.rotated((turn - 0.5) * 2.0 * WIND_TURN)
	var side: Vector2 = wind.orthogonal()
	var shift: float = turn * 700.0
	var reach: float = pool.z * 1.75
	for j: int in range(axis.bsearch(pool.y - reach), axis.bsearch(pool.y + reach)):
		for i: int in range(axis.bsearch(pool.x - reach), axis.bsearch(pool.x + reach)):
			var at := Vector2(axis[i] - pool.x, axis[j] - pool.y)
			var along: float = at.dot(wind)
			var across: float = at.dot(side)
			var off: float = Vector2(along * 0.80, across * 1.16).length() / pool.z
			if off > 1.5:
				continue
			# Tongues: a noise drawn out along the wind.
			var tongue: float = fine.get_noise_2d(along * 0.42 + shift, across * 2.1)
			var bay: float = broad.get_noise_2d(along * 3.4 + shift, across * 3.4)
			var edge: float = 0.90 - off + 0.50 * bay + 0.60 * tongue * smoothstep(0.25, 0.9, off)
			var much: float = smoothstep(-0.05, 0.34, edge)
			if much <= 0.0:
				continue
			var k: int = j * axis.size() + i
			var thick: float = smoothstep(0.02, 0.85, edge)
			var ripple: float = sin(TAU * (along + 2.4 * bay + 0.16 * across) / RIPPLE_M + 1.6 * tongue)
			ripple *= smoothstep(0.10, 0.45, thick) * smoothstep(-0.30, 0.15, bay + 0.5 * tongue)
			dust[k] = maxf(dust[k], much)
			heap[k] = maxf(heap[k], clampf(thick + 0.22 * ripple, 0.0, 1.0))
			form[k] += 1.6 * thick + 0.17 * ripple


## Loose grains past the edge of a drift, where the last of it lies on the bare ground.
static func grains(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		axis: PackedFloat32Array, dust: PackedFloat32Array, pool: Vector3, tint: Color, reach: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i((pool * 100.0).round())) + 638
	for _k: int in 260:
		var at: Vector2 = Vector2(pool.x, pool.y) + Vector2.from_angle(rng.randf_range(0.0, TAU)) * pool.z * rng.randf_range(0.45, 1.5)
		var size: float = lerpf(0.05, 0.15, pow(rng.randf(), 2.0))
		var light: float = rng.randf_range(-0.10, 0.12)
		var turn: float = rng.randf_range(0.0, TAU)
		if maxf(absf(at.x), absf(at.y)) > reach - 0.5:
			continue
		var covered: float = dust[axis.bsearch(at.y) * axis.size() + axis.bsearch(at.x)]
		if covered <= 0.02 or covered > 0.75:
			continue
		var first: int = verts.size()
		var made: Color = tint.lightened(light) if light > 0.0 else tint.darkened(-light)
		for i: int in 5:
			var way := Vector2.from_angle(turn + TAU * i / 5.0)
			verts.append(Vector3(at.x + way.x * size * 1.25, -0.03, at.y + way.y * size))
			normals.append(Vector3(way.x, 0.7, way.y).normalized())
			tints.append(made.darkened(0.12))
		verts.append(Vector3(at.x, 0.012 + size * 0.28, at.y))
		normals.append(Vector3.UP)
		tints.append(made)
		for i: int in 5:
			index.append_array([first + i, first + (i + 1) % 5, first + 5])


## A number from 0 to 1 that belongs to this one drift.
static func _own(pool: Vector3) -> float:
	return float(posmod(hash(Vector3i((pool * 100.0).round())), 1009)) / 1009.0


## The ground's color at point `k` of the field, over the `bare` one without craters.
static func paint(field: Field, k: int, bare: Color, look: Dictionary) -> Color:
	var rim: Color = look["rim"]
	var made: Color = bare.lerp(look["light"], 0.55 * field.thrown[k])
	made = made.lerp(look["hollow"], 0.32 * field.floors[k])
	made = made.lerp(rim, minf(0.78 * field.crest[k], 0.9))
	made = made.lerp(rim.lightened(0.10), 0.85 * field.sunny[k])
	return made.lerp(Color(look["hollow"]).darkened(0.40), 0.80 * field.shaded[k])


## Joins the ground's own points, and puts points in between in every square a crater's wall or rim lies in. `bare` is
## the ground's color without craters, `light` the form the sun sees without them.
static func weave(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		field: Field, bare: PackedColorArray, light: PackedFloat32Array, look: Dictionary) -> void:
	var n: int = field.own
	var known := PackedInt32Array()  # which point of the mesh a point in between is, 0 before it is made
	known.resize(field.wide * field.wide)
	for j: int in n - 1:
		for i: int in n - 1:
			var a: int = j * n + i
			var near: int = field.split[a]
			if near == 0:
				if (i + j) & 1 == 0:
					index.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
				else:
					index.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
				continue
			var lean := Vector2(normals[a].x, normals[a].z) / normals[a].y
			if lean.length_squared() > STEEP * STEEP:
				lean = lean.limit_length(STEEP)
				normals[a] = Vector3(lean.x, 1.0, lean.y).normalized()
			# Round the square: its corners, and the middle of each side that a split square has a part in.
			var ring := PackedInt32Array()
			for side: int in 4:
				ring.append(a + CORNERS[side].y * n + CORNERS[side].x)
				if near == 2 or field.split[a + BESIDE[side].y * n + BESIDE[side].x] == 2:
					var mid: Vector2i = CORNERS[side] + CORNERS[(side + 1) & 3]
					var k: int = (j * 2 + mid.y) * field.wide + i * 2 + mid.x
					if known[k] == 0:
						known[k] = _between(i * 2 + mid.x, j * 2 + mid.y, verts, normals, tints, field, bare, light, look)
					ring.append(known[k])
			if near == 2:
				var middle: int = _between(i * 2 + 1, j * 2 + 1, verts, normals, tints, field, bare, light, look)
				for c: int in 8:
					index.append_array([middle, ring[c], ring[(c + 1) & 7]])
				continue
			# A fan from a middle of a side, so that no triangle is flat.
			var from: int = 1
			while ring[from] < n * n:
				from += 1
			for c: int in range(1, ring.size() - 1):
				index.append_array([ring[from], ring[(from + c) % ring.size()], ring[(from + c + 1) % ring.size()]])


## Adds the point (i, j) of the fine net to the mesh and says which one it is there.
static func _between(i: int, j: int, verts: PackedVector3Array, normals: PackedVector3Array,
		tints: PackedColorArray, field: Field, bare: PackedColorArray, light: PackedFloat32Array, look: Dictionary) -> int:
	var w: int = field.wide
	var k: int = j * w + i
	var n: int = field.own
	var from: int = (j >> 1) * n + (i >> 1)
	var to: int = ((j + 1) >> 1) * n + ((i + 1) >> 1)
	var across: float = field.axis[i + 1] - field.axis[i - 1]
	var down: float = field.axis[j + 1] - field.axis[j - 1]
	# The bare ground is soft, so its slope is taken from the ground's own net and the crater's from the fine one.
	var slope := Vector2(light[from + 1] - light[from - 1] + light[to + 1] - light[to - 1], light[from + n] - light[from - n] + light[to + n] - light[to - n]) * 0.25
	slope += Vector2(field.form[k + 1] - field.form[k - 1], field.form[k + w] - field.form[k - w])
	verts.append(Vector3(field.axis[i], MoonGround.walked((light[from] + light[to]) * 0.5 + field.form[k]), field.axis[j]))
	slope = Vector2(-slope.x / across, -slope.y / down).limit_length(STEEP)
	normals.append(Vector3(slope.x, 1.0, slope.y).normalized())
	tints.append(paint(field, k, bare[from].lerp(bare[to], 0.5), look))
	return verts.size() - 1


## The ice cave's floor at (x, z), `into` m past the foot of its wall: how smooth the ice is there, how thick the
## frost lies, both 0 to 1, and the form they add (m).
static func cave_floor(x: float, z: float, into: float, broad: FastNoiseLite, lumps: FastNoiseLite) -> Vector3:
	var lie: float = broad.get_noise_2d(x * 1.5 + 50.0, z * 1.5 - 20.0) + 0.16 * lumps.get_noise_2d(x * 1.7, z * 1.7 + 9.0)
	# Snow and rubble bank up at the foot of the wall.
	var foot: float = smoothstep(-1.25, 0.0, into + 0.9 * lumps.get_noise_2d(x * 0.8 - 40.0, z * 0.8))
	var clear: float = smoothstep(-0.01, 0.045, lie) * (1.0 - smoothstep(0.05, 0.4, foot))
	var frost: float = maxf(smoothstep(-0.02, -0.16, lie) * 0.75, foot)
	var grit: float = lumps.get_noise_2d(x * 4.0, z * 4.0)
	# The frost ends in a low lip where the ice begins.
	var lip: float = exp(-pow((lie + 0.03) / 0.04, 2.0)) * (1.0 - foot)
	return Vector3(clear, frost, 0.10 * (1.0 - clear) + 0.07 * lip + 0.10 * grit * frost + 0.60 * foot * foot)


## The floor's color for what `cave_floor` said of it, over the bare `tint`.
static func cave_tint(tint: Color, x: float, z: float, lie: Vector3, into: float, lumps: FastNoiseLite) -> Color:
	var made: Color = tint.lerp(FROST, clampf(lie.y * (0.60 + 0.5 * lumps.get_noise_2d(x * 3.0 + 7.0, z * 3.0)), 0.0, 0.8))
	# Long soft streaks lie across the clear ice, all one way.
	var across: float = Vector2(x, z).dot(SHEEN_WAY)
	var streak: float = smoothstep(0.55, 1.0, sin(across * 2.1 + 5.0 * lumps.get_noise_2d(x * 0.25, z * 0.25)))
	made = made.lerp(CLEAR_ICE.lerp(SHEEN, 0.42 * streak), 0.85 * lie.x)
	return made.darkened(0.12 * smoothstep(-2.2, -0.9, into) * (1.0 - lie.y))


## A few pressure cracks across the cave's floor: a dark cleft with a raised lip on both sides.
static func cave_cracks(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		half: Vector2, lamps: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 638
	var clear_of: Array[Vector3] = [MoonDepth.HATCH_UP_AT, MoonDepth.HATCH_DOWN_AT, MoonDepth.LIFT_AT]
	clear_of.append_array(lamps)
	for start: Vector3 in CRACKS:
		var at := Vector2(start.x, start.y)
		var way: float = start.z
		var line := PackedVector2Array([at])
		for _k: int in 13:
			way += rng.randf_range(-0.9, 0.9)
			way = lerpf(way, start.z, 0.45)
			at += Vector2.from_angle(way) * rng.randf_range(0.28, 0.6)
			var far: float = 1.0 if absf(at.x) < half.x - 0.6 and absf(at.y) < half.y - 0.6 else 0.0
			for spot: Vector3 in clear_of:
				far = minf(far, Vector2(spot.x, spot.z).distance_to(at) - 1.3)
			if far <= 0.0:
				break
			line.append(at)
			if _k == 5:
				_cleft(verts, normals, tints, index, _branch(at, way + (0.9 if rng.randf() < 0.5 else -0.9), rng), 0.035)
		if line.size() > 3:
			_cleft(verts, normals, tints, index, line, 0.06)


static func _branch(from: Vector2, way: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var line := PackedVector2Array([from])
	for _k: int in 4:
		way += rng.randf_range(-0.4, 0.4)
		line.append(line[-1] + Vector2.from_angle(way) * rng.randf_range(0.22, 0.42))
	return line


## One cleft along `line`, `wide` m to each lip in the middle and closed at both ends.
static func _cleft(verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array,
		line: PackedVector2Array, wide: float) -> void:
	var first: int = verts.size()
	for i: int in line.size():
		var way: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		var open: float = wide * (0.10 + 0.90 * sin(PI * (i + 0.5) / line.size()))
		# From one side to the other: the foot of a lip, its top, the cleft's two edges and the far lip.
		for part: Vector4 in [Vector4(-2.6, -0.03, -0.35, 0.0), Vector4(-1.1, 0.030, -0.15, 0.0), Vector4(-0.7, 0.022, 0.9, 1.0),
				Vector4(0.7, 0.022, -0.9, 1.0), Vector4(1.1, 0.030, 0.15, 0.0), Vector4(2.6, -0.03, 0.35, 0.0)]:
			var at: Vector2 = line[i] + way * part.x * open
			verts.append(Vector3(at.x, part.y, at.y))
			normals.append(Vector3(way.x * part.z, 1.0, way.y * part.z).normalized())
			tints.append(CLEFT if part.w > 0.0 else (FROST if absf(part.x) < 2.0 else FROST.lerp(CLEAR_ICE, 0.45)))
	for i: int in line.size() - 1:
		for c: int in 5:
			var a: int = first + i * 6 + c
			MoonGround._face(index, verts, a, a + 1, a + 6, Vector3.UP)
			MoonGround._face(index, verts, a + 1, a + 7, a + 6, Vector3.UP)
