class_name UmbraGround
extends RefCounted
## The form of the ground round a standing stone: low drifts, stony patches, dust in the lee of the rocks, and the
## rocks in three kinds. Sight only. Where one walks and stands is UmbraStonePlace.height(), which this never changes:
## the drawn ground lies a few centimeters over it at most, and its light is that of a rougher ground.

enum { BOULDER, SLAB, SHARDS, PEBBLE }

const STEP_M: float = 0.36  # The grid's step in the fine part.
const LIFT_M: float = 0.03  # The most the drawn ground stands over height() where one can walk.
const WILD_M: float = 0.16  # The same past the walkable ground.
const ROUGH: float = 4.5  # The light falls on drifts this many times as high.
const WIND := Vector2(0.92, 0.39)  # The way it blows; the paint's ripples lie across it.
const BIG: int = 24
const PEBBLES: int = 110
const FLAT_ONES: int = 14
const SMALL_M: float = 0.42  # A rock less wide than this is made with fewer faces.
const LOW_M: float = 0.07  # No stone on the walkable ground is taller: a foot steps over it.
const STEP_OVER_M: float = 0.098  # Nor does one stand higher than this over the ground beside it, dust and all.
const CLIMB_M: float = 0.045  # The most the ground may climb under one, or it would lie half buried.


## One rock: what kind, where, how wide, and how much of it is under the ground, 0 to 1.
class Rock:
	var kind: int
	var at: Vector2
	var wide: float
	var sunk: float
	var tall: float


var rocks: Array[Rock] = []
var _post: int
var _wall: Color
var _floor: Color
var _swell: FastNoiseLite
var _fine: FastNoiseLite
var _things: Array[Vector2] = []  # The middles of the cells things stand at.
var _axis: PackedFloat32Array  # The drawn ground: its grid's lines, and the height at each point.
var _drawn := PackedFloat32Array()


func _init(post: int, area: WalkArea) -> void:
	_post = post
	_floor = area.look["floor"]
	_wall = area.look["wall"]
	for cell: Vector2i in [UmbraStone.ROVER, UmbraStone.SHELF, UmbraStone.CARD]:
		var spot: Vector3 = area.cell_to_world(cell)
		_things.append(Vector2(spot.x, spot.z))
	_swell = _noise(565 + post, 0.16)
	_fine = _noise(665 + post, 0.55)
	_scatter()


static func _noise(from: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	noise.seed = from
	noise.frequency = frequency
	return noise


## How stony a spot is, 0 to 1: the wind has taken the dust there.
func stony(at: Vector2) -> float:
	return smoothstep(0.18, 0.5, _swell.get_noise_2d(at.x * 1.25 + 60.0, at.y * 1.25) + 0.25 * _fine.get_noise_2dv(at))


## How free of drifts a spot must stay, 0 to 1: things stand there, or wheels run.
func kept_flat(at: Vector2) -> float:
	var bare: float = smoothstep(1.7, 1.0, at.length())
	bare = maxf(bare, smoothstep(0.7, 0.3, absf(at.length() - UmbraStonePlace.RING_M)))
	for thing: Vector2 in _things:
		bare = maxf(bare, smoothstep(2.2, 1.3, at.distance_to(thing)))
	return maxf(bare, smoothstep(0.5, 0.0, _off_track(at)))


## How far a spot is from the lane the wheels run in, m.
static func _off_track(at: Vector2) -> float:
	if at.y <= 2.0:
		return INF
	return absf(at.x - 6.0 - 0.02 * pow(at.y - 4.0, 2.0)) - UmbraStonePlace.TRACK_HALF_M - 0.25


static func _off_floor(at: Vector2) -> float:
	return (at.abs() - UmbraStonePlace.FLOOR_HALF).max(Vector2.ZERO).length()


# --- Where the rocks lie ---------------------------------------------------------------

func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 565 + _post + (30 if _post == UmbraSky.FLAG else 0)  # A lie of the rocks with every kind in it.
	# Big ones on the rise round the edge, each with smaller ones at its foot.
	var laid: int = 0
	while laid < BIG:
		var at := Vector2(rng.randf_range(-15, 15), rng.randf_range(-13, 13))
		var near_camera: bool = at.dot(UmbraStonePlace.AWAY) < 0.0
		var wide: float = rng.randf_range(0.28, 0.42) if near_camera else rng.randf_range(0.4, 0.95)
		if not _fits(at, wide):
			continue
		_put([BOULDER, SLAB, SHARDS][laid % 3], at, wide, rng)
		laid += 1
		for k: int in rng.randi_range(1, 3):
			var less: float = wide * rng.randf_range(0.25, 0.5)
			var by: Vector2 = at + Vector2.from_angle(rng.randf() * TAU) * (wide * 1.15 + less)
			if _fits(by, less):
				_put([BOULDER, BOULDER, SLAB][k], by, less, rng)
	# Flat ones that look out of the walkable ground, and pebbles where it is stony.
	laid = 0
	var tries: int = 0
	while laid < FLAT_ONES + PEBBLES and tries < 6000:
		tries += 1
		var flat: bool = laid < FLAT_ONES
		var at := Vector2(rng.randf_range(-9, 9), rng.randf_range(-7, 7))
		var wide: float = rng.randf_range(0.2, 0.42) if flat else rng.randf_range(0.035, 0.11)
		if kept_flat(at) > 0.0 or _off_floor(at + at.sign() * wide) > 0.0:
			continue
		# A few pebbles lie anywhere.
		if stony(at) < (0.15 if flat else rng.randf_range(0.0, 0.9)) and (flat or laid % 6 != 0):
			continue
		if _crowded(at, wide) or _slopes(at, wide):
			continue
		_put(SLAB if flat else PEBBLE, at, wide, rng)
		rocks[-1].tall = minf(rocks[-1].tall, LOW_M)
		laid += 1


func _fits(at: Vector2, wide: float) -> bool:
	var off: float = _off_floor(at)
	return off > wide * 1.45 and off < 5.0 and _off_track(at) > wide * 1.3 and not _crowded(at, wide)


func _crowded(at: Vector2, wide: float) -> bool:
	for other: Rock in rocks:
		if at.distance_to(other.at) < (wide + other.wide) * 0.95:
			return true
	return false


## True where the ground falls away under a stone, whose low side would stand up too high, or climbs so far beside it
## that its other side would lie buried.
func _slopes(at: Vector2, wide: float) -> bool:
	var top: float = UmbraStonePlace.height(at, _post)
	for k: int in 6:
		var up: float = UmbraStonePlace.height(at + Vector2.from_angle(TAU * k / 6.0) * wide, _post) - top
		if up < -0.03 or up > CLIMB_M:
			return true
	return false


func _put(kind: int, at: Vector2, wide: float, rng: RandomNumberGenerator) -> void:
	var rock := Rock.new()
	rock.kind = kind
	rock.at = at
	rock.wide = wide
	rock.sunk = rng.randf_range(0.1, 0.55) if kind == BOULDER else rng.randf_range(0.05, 0.3)
	var tall: float = [1.35, 0.5, 1.25, 0.9][kind] * wide * rng.randf_range(0.85, 1.15)
	rock.tall = tall * (1.0 - rock.sunk)
	rocks.append(rock)


# --- The ground ------------------------------------------------------------------------

## The grid's lines along one side: fine to FINE_M out, then each step `wider` times the last.
static func lines(fine: float = STEP_M, wider: float = 1.2) -> PackedFloat32Array:
	var half := PackedFloat32Array([0.0])
	var step: float = fine
	while half[-1] < UmbraStonePlace.GROUND_HALF_M:
		if half[-1] >= UmbraStonePlace.FINE_M:
			step *= wider
		half.append(half[-1] + step)
	var out := PackedFloat32Array()
	for i: int in range(half.size() - 1, 0, -1):
		out.append(-half[i])
	out.append_array(half)
	return out


## The body under the feet: bare height() on a grid of its own, for the drifts are for the eye.
func solid() -> ConcavePolygonShape3D:
	var axis: PackedFloat32Array = lines(0.5, 1.16)
	var verts := PackedVector3Array()
	for z: float in axis:
		for x: float in axis:
			verts.append(Vector3(x, UmbraStonePlace.height(Vector2(x, z), _post), z))
	return _mesh(verts, _grid(axis.size())).create_trimesh_shape()


static func _grid(n: int) -> PackedInt32Array:
	var index := PackedInt32Array()
	index.resize((n - 1) * (n - 1) * 6)
	var next: int = 0
	for j: int in n - 1:
		for i: int in n - 1:
			var a: int = j * n + i
			for corner: int in [a, a + 1, a + n + 1, a, a + n + 1, a + n]:
				index[next] = corner
				next += 1
	return index


func ground() -> ArrayMesh:
	var axis: PackedFloat32Array = lines()
	var n: int = axis.size()
	var verts := PackedVector3Array()
	var stones := PackedVector2Array()
	var lift := PackedFloat32Array()
	var dust := PackedFloat32Array()
	verts.resize(n * n)
	stones.resize(n * n)
	lift.resize(n * n)
	dust.resize(n * n)
	for j: int in n:
		for i: int in n:
			var at := Vector2(axis[i], axis[j])
			var k: int = j * n + i
			verts[k] = Vector3(at.x, UmbraStonePlace.height(at, _post), at.y)
			var bed: float = stony(at)
			stones[k] = Vector2(bed, 0.0)
			# Long crests across the wind, broken up; the stony beds lie lower and bumpy.
			var along: float = at.dot(WIND)
			var across: float = at.dot(WIND.orthogonal())
			var crest: float = 1.0 - absf(_swell.get_noise_2d(along * 2.3, across * 0.9 + 30.0)) * 2.6
			lift[k] = clampf(crest, 0.0, 1.0) * (1.0 - 0.75 * bed) + bed * (0.25 + 0.4 * _fine.get_noise_2dv(at * 1.8))
	_lay_dust(axis, lift, dust)
	var rough := PackedFloat32Array()
	rough.resize(n * n)
	var tints := PackedColorArray()
	tints.resize(n * n)
	for k: int in n * n:
		var at := Vector2(verts[k].x, verts[k].z)
		var free: float = 1.0 - kept_flat(at) if lift[k] > 0.0 and absf(at.x) < 11.0 and absf(at.y) < 11.0 else 1.0
		var part: float = clampf(lift[k], 0.0, 1.0) * free
		var up: float = part * lerpf(LIFT_M, WILD_M, smoothstep(0.4, 2.5, _off_floor(at)))
		# Far out the grid is too wide for drifts.
		up *= smoothstep(26.0, 14.0, at.length())
		rough[k] = verts[k].y + minf(up * ROUGH, 0.3)
		verts[k].y += up
		stones[k].x *= 1.0 - dust[k]  # The dust has buried the gravel there.
		tints[k] = _tint(at, part, stones[k].x, dust[k])
	_axis = axis
	_drawn.resize(n * n)
	for k: int in n * n:
		_drawn[k] = verts[k].y
	var normals := PackedVector3Array()
	normals.resize(n * n)
	for j: int in n:
		for i: int in n:
			var west: int = maxi(i - 1, 0)
			var east: int = mini(i + 1, n - 1)
			var north: int = maxi(j - 1, 0)
			var south: int = mini(j + 1, n - 1)
			normals[j * n + i] = Vector3((rough[j * n + west] - rough[j * n + east]) / (axis[east] - axis[west]), 1.0,
				(rough[north * n + i] - rough[south * n + i]) / (axis[south] - axis[north])).normalized()
	return _mesh(verts, _grid(n), normals, tints, stones)


static func _mesh(verts: PackedVector3Array, index: PackedInt32Array, normals := PackedVector3Array(),
		tints := PackedColorArray(), stones := PackedVector2Array()) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = index
	if not normals.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = tints
		arrays[Mesh.ARRAY_TEX_UV] = stones
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Dust in the lee of every bigger rock: a mound at its back that runs out to a point, and a low collar round it.
func _lay_dust(axis: PackedFloat32Array, lift: PackedFloat32Array, dust: PackedFloat32Array) -> void:
	var n: int = axis.size()
	for rock: Rock in rocks:
		if rock.wide < 0.18:
			continue
		var long: float = rock.wide * 5.0
		var first := Vector2i(axis.bsearch(rock.at.x - rock.wide * 2.0), axis.bsearch(rock.at.y - rock.wide * 2.0))
		var last := Vector2i(axis.bsearch(rock.at.x + long), axis.bsearch(rock.at.y + long))
		for j: int in range(first.y, mini(last.y + 1, n)):
			for i: int in range(first.x, mini(last.x + 1, n)):
				var off: Vector2 = Vector2(axis[i], axis[j]) - rock.at
				var along: float = off.dot(WIND)
				var half: float = rock.wide * lerpf(1.25, 0.2, clampf(along / long, 0.0, 1.0))
				var tail: float = smoothstep(half, half * 0.2, absf(off.dot(WIND.orthogonal())))
				tail *= smoothstep(-0.2 * rock.wide, rock.wide * 0.6, along) * smoothstep(long, long * 0.35, along)
				var collar: float = 0.6 * smoothstep(rock.wide * 1.9, rock.wide, off.length())
				var much: float = maxf(tail, collar)
				var k: int = j * n + i
				lift[k] = maxf(lift[k] * (1.0 - much), much)
				dust[k] = maxf(dust[k], much)


func _tint(at: Vector2, part: float, bed: float, dust: float) -> Color:
	var color: Color = _floor.lerp(_wall, UmbraStonePlace.ridge_part(at) * 0.85)
	var shade: float = 0.10 * _swell.get_noise_2dv(at) + 0.04 * _fine.get_noise_2dv(at * 2.0)
	color = color.lightened(shade) if shade > 0.0 else color.darkened(-shade)
	# Bare beds are darker and redder, crests and fresh dust paler.
	color = color.lerp(Color("#8a4f38"), 0.5 * bed)
	color = color.lerp(Color("#dba47c"), clampf(0.32 * part * part * (1.0 - bed) + 0.6 * dust, 0.0, 0.65))
	color.a = UmbraStonePlace.ridge_weight(at)
	return color


## The height the ground is drawn at, on the triangle that lies there. Past the last line it is that of the edge.
func drawn(at: Vector2) -> float:
	if _drawn.is_empty():
		ground()
	var n: int = _axis.size()
	var i: int = clampi(_axis.bsearch(at.x, false) - 1, 0, n - 2)
	var j: int = clampi(_axis.bsearch(at.y, false) - 1, 0, n - 2)
	var x: float = clampf((at.x - _axis[i]) / (_axis[i + 1] - _axis[i]), 0.0, 1.0)
	var z: float = clampf((at.y - _axis[j]) / (_axis[j + 1] - _axis[j]), 0.0, 1.0)
	var a: float = _drawn[j * n + i]
	var d: float = _drawn[(j + 1) * n + i + 1]
	if x > z:
		var b: float = _drawn[j * n + i + 1]
		return a + (b - a) * x + (d - b) * z
	var c: float = _drawn[(j + 1) * n + i]
	return a + (c - a) * z + (d - c) * x


## How far drifts and dust stand over height() at a rock, at the most, m.
func _heaped(rock: Rock) -> float:
	var most: float = maxf(0.0, drawn(rock.at) - UmbraStonePlace.height(rock.at, _post))
	for k: int in 6:
		var at: Vector2 = rock.at + Vector2.from_angle(TAU * k / 6.0) * rock.wide
		most = maxf(most, drawn(at) - UmbraStonePlace.height(at, _post))
	return most


# --- The rocks -------------------------------------------------------------------------

## All of them, laid in one skin after the other with `high(rows, tints)`, or with `low` where a foot steps over them.
func shape(high: Callable, low: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1565 + _post
	for rock: Rock in rocks:
		var skin: Callable = low if rock.tall <= LOW_M else high
		var top: float = UmbraStonePlace.height(rock.at, _post)
		# The whole foot is in the ground, so the lowest ground under its edge counts: the dust as it lies, and between those
		# places the ground as it is drawn, as far out as the widest foot goes.
		var down: float = top
		for k: int in 6:
			down = minf(down, UmbraStonePlace.height(rock.at + Vector2.from_angle(TAU * k / 6.0) * rock.wide * 1.2, _post))
		var foot: float = down
		for k: int in 12:
			foot = minf(foot, drawn(rock.at + Vector2.from_angle(TAU * k / 12.0) * rock.wide * 1.25))
		# Its height counts from the ground one sees, or the dust would bury the low ones. A step still clears them.
		var heaped: float = _heaped(rock)
		if _off_floor(rock.at) == 0.0:
			# On a slope the lower side of its top, two thirds of the way out, stands the highest over the ground.
			heaped = clampf(STEP_OVER_M - rock.tall - (top - down) * 0.66, 0.0, heaped)
		top += heaped
		foot -= UmbraStonePlace.SUNK_M
		# Three tones: the ridge's red, a pale one and a dark one.
		var tone: Color = [_wall.darkened(0.08), Color("#b98a6c"), Color("#7a4b3c")][rng.randi() % 3]
		tone = tone.lerp(_wall, rng.randf_range(0.0, 0.4))
		tone.a = UmbraStonePlace.ridge_weight(rock.at)
		var stand := Vector3(rock.at.x, 0.0, rock.at.y)
		match rock.kind:
			BOULDER:
				_boulder(skin, rng, stand, rock, foot, top, tone)
			SLAB:
				_slab(skin, rng, stand, rock, foot, top, tone)
			SHARDS:
				_shards(skin, rng, stand, rock, foot, top, tone)
			_:
				_turned(skin, stand, rng.randf() * TAU, [Vector2(0.0, top + rock.tall), Vector2(rock.wide * 0.75, top + rock.tall * 0.72),
					Vector2(rock.wide, foot)], 6, 0.2, tone, foot, Vector2.ZERO)


## A skin turned round a middle line through `profile` (how far out, how high), top first. `rough` breaks its outline,
## `lean` moves its top aside. The tone is paler on top and darker at the foot.
func _turned(skin: Callable, stand: Vector3, turn: float, profile: Array, sides: int, rough: float, tone: Color,
		foot: float, lean: Vector2) -> void:
	var rows: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	var high: float = maxf(profile[0].y - foot, 0.01)
	for at: Vector2 in profile:
		var row := PackedVector3Array()
		var paint := PackedColorArray()
		var up: float = clampf((at.y - foot) / high, 0.0, 1.0)
		var tint: Color = tone.darkened(0.3 * (1.0 - up)).lightened(0.16 * smoothstep(0.75, 1.0, up))
		tint.a = tone.a
		for j: int in sides + 1:
			var angle: float = turn + TAU * (j % sides) / sides
			var bump: float = 1.0 + rough * (0.6 * sin(angle * 2.0 + turn * 3.0) + 0.4 * sin(angle * 3.0 + turn * 7.0))
			row.append(stand + Vector3(sin(angle) * at.x * bump + lean.x * up, at.y, cos(angle) * at.x * bump + lean.y * up))
			paint.append(tint)
		rows.append(row)
		tints.append(paint)
	skin.call(rows, tints)


## More block than ball: a broad worn top, full shoulders, and the widest part low down.
func _boulder(skin: Callable, rng: RandomNumberGenerator, stand: Vector3, rock: Rock, foot: float, top: float, tone: Color) -> void:
	var small: bool = rock.wide < SMALL_M
	var tall: float = rock.tall
	var profile: Array = []
	for step: Vector2 in [Vector2(0, 1), Vector2(0.62, 0.9), Vector2(0.96, 0.45)] if small \
			else [Vector2(0, 1), Vector2(0.42, 0.97), Vector2(0.74, 0.82), Vector2(0.93, 0.55), Vector2(1, 0.22)]:
		profile.append(Vector2(step.x * rock.wide, top + step.y * tall))
	profile.append(Vector2(rock.wide * 0.98, foot))
	_turned(skin, stand, rng.randf() * TAU, profile, 8 if small else 10, 0.17, tone, foot,
		Vector2.from_angle(rng.randf() * TAU) * rock.wide * 0.18)


## Two layers of flat rock with worn edges, the upper one set back.
func _slab(skin: Callable, rng: RandomNumberGenerator, stand: Vector3, rock: Rock, foot: float, top: float, tone: Color) -> void:
	var turn: float = rng.randf() * TAU
	var small: bool = rock.wide < SMALL_M
	var profile: Array = []
	for step: Vector2 in [Vector2(0, 1), Vector2(0.66, 0.95), Vector2(0.74, 0.6), Vector2(1.0, 0.46)] if small \
			else [Vector2(0, 1), Vector2(0.62, 0.97), Vector2(0.72, 0.84), Vector2(0.74, 0.6), Vector2(0.95, 0.52), Vector2(1.04, 0.34)]:
		profile.append(Vector2(step.x * rock.wide, top + step.y * rock.tall))
	profile.append(Vector2(rock.wide * 1.04, foot))
	_turned(skin, stand, turn, profile, 7 if small else 9, 0.2, tone, foot, Vector2.from_angle(turn) * rock.wide * 0.12)


## Three blunt splinters that lean apart, the middle one tallest, each broken off at a slant. One that
## stands higher up a slope counts its height from the ground there, out to the far edge of its top, or it would be buried.
func _shards(skin: Callable, rng: RandomNumberGenerator, stand: Vector3, rock: Rock, foot: float, top: float, tone: Color) -> void:
	var turn: float = rng.randf() * TAU
	for k: int in 3:
		var way := Vector2.from_angle(turn + TAU * k / 3.0)
		var tall: float = rock.tall * [1.0, 0.68, 0.45][k]
		var wide: float = rock.wide * [0.6, 0.5, 0.42][k]
		var by: Vector2 = way * rock.wide * [0.12, 0.55, 0.6][k]
		var from: float = maxf(top, maxf(drawn(rock.at + by), drawn(rock.at + by + way * wide * 0.6)))
		var slant: Vector2 = Vector2.from_angle(rng.randf() * TAU) * 0.3
		var rows: Array[PackedVector3Array] = []
		var tints: Array[PackedColorArray] = []
		# How far out, how high, and how pale: the break, its worn rim, the side, the foot.
		for step: Vector3 in [Vector3(0, 1, 0.24), Vector3(0.6, 1, 0.24), Vector3(0.74, 0.9, 0.12), Vector3(1, 0.1, -0.12), Vector3(1, 0, -0.3)]:
			var row := PackedVector3Array()
			var paint := PackedColorArray()
			var tint: Color = tone.lightened(step.z) if step.z > 0.0 else tone.darkened(-step.z)
			tint.a = tone.a
			for j: int in 13:
				# Six faces with worn edges between them: two points close to each corner.
				var side: int = (j / 2) % 6
				var angle: float = turn + k + TAU * (side + (0.0 if j % 2 == 0 else 0.42)) / 6.0
				var out := Vector2.from_angle(-angle) * wide * step.x * (1.0 + 0.16 * sin(side * 2.3 + turn * 5.0))
				var high: float = from + tall * step.y * (1.0 + out.dot(slant) / wide) if step.y > 0.0 else foot
				var lean: Vector2 = way * tall * 0.18 * step.y
				row.append(stand + Vector3(by.x + out.x + lean.x, high, by.y + out.y + lean.y))
				paint.append(tint.darkened(0.03 * (side % 3)))
			rows.append(row)
			tints.append(paint)
		skin.call(rows, tints)
