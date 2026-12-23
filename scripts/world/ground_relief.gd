class_name GroundRelief
extends RefCounted
## The small form of the farm's ground (slice 467): one tiling picture of swells that the ground shader bends the
## light with, and the rolling land past the map's edge. Sight only. The land's own points, heights and collision
## are TerrainGround's and are not touched here. The same on every computer: nothing here knows the world's seed.

## The picture is SIDE x SIDE points and lies over the ground every so many metres, set in the shader.
const SIDE: int = 128
## How high its swells count as when their slopes are worked out, in points of the picture [PLACEHOLDER].
const HIGH: float = 11.0
## How much of the picture is crests, 0 to 1 [PLACEHOLDER].
const CREST: float = 0.62
## Slopes from -SLOPE to SLOPE fill the picture's red and green.
const SLOPE: float = 1.0

## The rings of the apron: how far out each lies, m, and how many of the edge's points it skips between two of its own.
const RINGS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(3, 1), Vector2i(7, 2), Vector2i(12, 4), Vector2i(18, 4), Vector2i(26, 4),
	Vector2i(36, 4), Vector2i(48, 4), Vector2i(63, 4), Vector2i(80, 4)]
## [PLACEHOLDER] The cute look's rings (slice 504): close together where its bank stands up, wider apart behind it.
const CUTE_RINGS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 1), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(6, 2),
	Vector2i(7, 2), Vector2i(9, 4), Vector2i(18, 4), Vector2i(40, 4), Vector2i(80, 4)]
## The dunes past the edge: how high, how far from the edge until they are full, m, and how long [PLACEHOLDER].
const DUNE_M: float = 1.7
const DUNE_FROM_M: float = 16.0
const DUNE_LONG_M: float = 34.0
## A low bank just past the edge, broken by the same noise.
const BANK_M: float = 0.6
const BANK_AT_M: float = 8.0
const BANK_WIDE_M: float = 5.0
## [PLACEHOLDER] The cute look's bank (slice 504): a steep face with a clear top line, and land that sinks slowly
## behind it. How high it is, where its foot is, how far the foot wanders and how wide the face is.
const RIM_M: float = 2.5
const RIM_AT_M: float = 1.9
const RIM_WANDER_M: float = 1.3
const RIM_WIDE_M: float = 1.9
## [PLACEHOLDER] South and east the camera looks over the bank's back, so its top is a rounded lip there: how much of
## the bank the land behind the lip drops, where that starts and ends past the top, m, how high the bank is in the
## lip's gaps, and how long lips and gaps are, m.
const LIP_DROP: float = 0.56
const LIP_WIDE_M := Vector2(0.4, 2.1)
const LIP_GAP: float = 0.66
const LIP_LONG_M: float = 13.0
## How much of it is left far behind, and the most the drawn land may stand over its edge.
const RIM_LEFT: float = 0.45
const RIM_MOST_M: float = 2.9
## A face this steep is drawn as rock: the upward part of its normal where that starts and is full.
const RIM_ROCK := Vector2(0.95, 0.80)

## One picture and one noise for the whole run: neither changes with the world.
static var _picture: ImageTexture
static var _dunes: FastNoiseLite


## Red and green: the slope along x and z. Blue: the height. Tiles without a seam, with mipmaps so it never shimmers.
static func picture() -> ImageTexture:
	if _picture != null:
		return _picture
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 467
	noise.frequency = 1.0 / 52.0
	noise.fractal_octaves = 2
	noise.fractal_gain = 0.24
	var made: Image = noise.get_seamless_image(SIDE * 2, SIDE * 2)
	made.convert(Image.FORMAT_RF)
	# Four points to one, so 8-bit steps don't show as terraces in the light.
	made.resize(SIDE, SIDE, Image.INTERPOLATE_BILINEAR)
	var high: PackedFloat32Array = made.get_data().to_float32_array()
	# Part of it folds along the middle height, which draws out the winding crests that dunes have.
	for i: int in high.size():
		var from: float = high[i] - 0.5
		high[i] = clampf(0.5 + from * (1.0 - CREST) + CREST * (0.2 - sqrt(from * from + 0.0012)) * 1.5, 0.0, 1.0)
	var bytes := PackedByteArray()
	bytes.resize(SIDE * SIDE * 4)
	var last: int = SIDE - 1
	var at: int = 0
	for z: int in SIDE:
		var row: int = z * SIDE
		var above: int = ((z - 1) & last) * SIDE
		var below: int = ((z + 1) & last) * SIDE
		for x: int in SIDE:
			bytes[at] = _byte((high[row + ((x + 1) & last)] - high[row + ((x - 1) & last)]) * 0.5 * HIGH)
			bytes[at + 1] = _byte((high[below + x] - high[above + x]) * 0.5 * HIGH)
			bytes[at + 2] = int(high[row + x] * 255.0)
			bytes[at + 3] = 255
			at += 4
	var image := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, bytes)
	image.generate_mipmaps()
	_picture = ImageTexture.create_from_image(image)
	return _picture


static func _byte(slope: float) -> int:
	return clampi(roundi((slope / SLOPE * 0.5 + 0.5) * 255.0), 0, 255)


## How much the land past the edge stands over the edge it hangs from, `out_m` metres out. Nothing at the edge.
static func rise(at: Vector2, out_m: float) -> float:
	if out_m <= 0.0:
		return 0.0
	if _dunes == null:
		_dunes = FastNoiseLite.new()
		_dunes.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_dunes.seed = 290
		_dunes.frequency = 1.0 / DUNE_LONG_M
		_dunes.fractal_octaves = 2
		_dunes.fractal_gain = 0.3
	var noise: float = _dunes.get_noise_2dv(at)
	var bank: float = maxf(0.0, 1.0 - absf(out_m - BANK_AT_M) / BANK_WIDE_M)
	var dunes: float = DUNE_M * noise * smoothstep(0.0, DUNE_FROM_M, out_m)
	if CuteLook.enabled():
		# A real bank closes the land (slice 470), never as low as the ground it closes.
		var foot: float = _foot(at)
		var stands: float = smoothstep(foot, foot + RIM_WIDE_M, out_m) * lerpf(1.0, RIM_LEFT, smoothstep(6.0, 22.0, out_m))
		var lip: float = _lip(at)
		stands *= 1.0 - LIP_DROP * lip * _behind_top(at, out_m)
		stands *= lerpf(1.0, lerpf(LIP_GAP, 1.0, lip), _toward_camera(at))
		return minf(dunes + RIM_M * stands * clampf(0.88 + 0.5 * noise, 0.72, 1.0), RIM_MOST_M)
	return dunes + BANK_M * smoothstep(0.0, 1.0, bank) * clampf(0.6 + 1.6 * noise, 0.0, 1.0)


## Where the cute look's bank starts, m from the edge.
static func _foot(at: Vector2) -> float:
	return RIM_AT_M + RIM_WANDER_M * clampf(0.5 + 0.9 * _dunes.get_noise_2dv(at * 3.1 + Vector2(71.0, 13.0)), 0.0, 1.0)


## 1 past the south and east edges, 0 past the other two.
static func _toward_camera(at: Vector2) -> float:
	return smoothstep(0.0, 14.0, at.x + at.y)


## How much of a lip the bank has here: 0 in a gap, and past the north and west edges.
static func _lip(at: Vector2) -> float:
	var side: float = _toward_camera(at)
	if side <= 0.0:
		return 0.0
	return side * smoothstep(-0.32, 0.02, _dunes.get_noise_2dv(at * (DUNE_LONG_M / LIP_LONG_M) + Vector2(-37.0, 90.0)))


## How far down the lip's back a place is, 0 to 1.
static func _behind_top(at: Vector2, out_m: float) -> float:
	var top: float = _foot(at) + RIM_WIDE_M
	return smoothstep(top + LIP_WIDE_M.x, top + LIP_WIDE_M.y, out_m)


## The rock mark of the bank whose back the camera sees: a little on its top, which makes that pale, most on the
## lip's back, and none on the hidden face, whose last strip would show as a drawn line.
static func _lip_mark(at: Vector2, out_m: float) -> float:
	var past: float = out_m - _foot(at) - RIM_WIDE_M
	var lip: float = _lip(at)
	var top: float = 0.26 * smoothstep(-1.0, -0.2, past) * lerpf(0.35, 1.0, lip)
	return lerpf(top, 0.95 * lip, smoothstep(0.3, 1.1, past)) * (1.0 - smoothstep(1.7, 2.8, past))


## The rings of the look that is on.
static func rings() -> Array[Vector2i]:
	return CUTE_RINGS if CuteLook.enabled() else RINGS


## `rise` as the apron draws it: straight between two of its rings.
static func drawn_rise(at: Vector2, half_m: float) -> float:
	var reach: float = maxf(absf(at.x), absf(at.y))
	var out_m: float = reach - half_m
	if out_m <= 0.0:
		return 0.0
	var rows: Array[Vector2i] = rings()
	for k: int in range(1, rows.size()):
		var low: float = rows[k - 1].x
		var high: float = rows[k].x
		if out_m <= high:
			return lerpf(rise(at * ((half_m + low) / reach), low), rise(at * ((half_m + high) / reach), high), (out_m - low) / (high - low))
	return rise(at, out_m)


## The apron's triangles for an edge of `count` points: for each corner the ring and the edge point it stands on.
## The first ring's come first, six for each edge point, each six starting on the edge.
static func _faces(count: int, rows: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: int in rows.size() - 1:
		var step: int = rows[k].y
		var wide: int = rows[k + 1].y
		for i: int in range(0, count, wide):
			var j: int = (i + wide) % count
			if wide == step:
				out.append_array([Vector2i(k, i), Vector2i(k + 1, i), Vector2i(k, j), Vector2i(k, j), Vector2i(k + 1, i), Vector2i(k + 1, j)] as Array[Vector2i])
			else:
				var mid: int = i + step
				out.append_array([Vector2i(k, i), Vector2i(k + 1, i), Vector2i(k, mid), Vector2i(k, mid), Vector2i(k + 1, i), Vector2i(k + 1, j), Vector2i(k, mid), Vector2i(k + 1, j), Vector2i(k, j)] as Array[Vector2i])
	return out


## The land past the edge. `edge` is the closed loop of the land's edge points at their heights and `leans` their
## normals, so light runs on over the join. `ground_at` gives the height of the edge nearest a place and `colour_at` its colour.
static func apron(edge: PackedVector3Array, leans: PackedVector3Array, half_m: float, ground_at: Callable, colour_at: Callable) -> ArrayMesh:
	var count: int = edge.size()
	var rows: Array[Vector2i] = rings()
	var points: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var tints: Array[PackedColorArray] = []
	for k: int in rows.size():
		var row := PackedVector3Array()
		row.resize(count)
		var tint := PackedColorArray()
		tint.resize(count)
		var out_m: float = rows[k].x
		for i: int in range(0, count, rows[k].y):
			var flat := Vector2(edge[i].x, edge[i].z) * ((half_m + out_m) / half_m)
			row[i] = edge[i] if k == 0 else Vector3(flat.x, float(ground_at.call(flat)) + rise(flat, out_m), flat.y)
			tint[i] = colour_at.call(flat)
		points.append(row)
		tints.append(tint)
		var none := PackedVector3Array()
		none.resize(count)
		normals.append(none)
	var faces: Array[Vector2i] = _faces(count, rows)
	for t: int in range(0, faces.size(), 3):
		var a: Vector2i = faces[t]
		var b: Vector2i = faces[t + 1]
		var c: Vector2i = faces[t + 2]
		var from: Vector3 = points[a.x][a.y]
		var lean: Vector3 = (points[c.x][c.y] - from).cross(points[b.x][b.y] - from)
		normals[a.x][a.y] += lean
		normals[b.x][b.y] += lean
		normals[c.x][c.y] += lean
	normals[0] = leans
	var at := PackedVector3Array()
	var up := PackedVector3Array()
	var colours := PackedColorArray()
	at.resize(faces.size())
	up.resize(faces.size())
	colours.resize(faces.size())
	for n: int in faces.size():
		var f: Vector2i = faces[n]
		at[n] = points[f.x][f.y]
		up[n] = normals[f.x][f.y].normalized()
		colours[n] = tints[f.x][f.y]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_COLOR] = colours
	if CuteLook.enabled():
		# The ground's shader draws layers of rock where x is over 0; y is 1 at the foot and 2 at the top.
		# The land's own edge has none.
		var rock := PackedVector2Array()
		rock.resize(faces.size())
		for n: int in faces.size():
			var k: int = faces[n].x
			rock[n].y = 1.0
			if k > 0:
				var flat := Vector2(at[n].x, at[n].z)
				var high: float = clampf(rise(flat, rows[k].x) / (RIM_M * 0.85), 0.0, 1.0)
				# The lip's back has its shade at its own foot.
				high *= 1.0 - 0.75 * _lip(flat) * _behind_top(flat, rows[k].x)
				rock[n] = Vector2(smoothstep(RIM_ROCK.x, RIM_ROCK.y, up[n].y), 1.0 + high)
				var side: float = _toward_camera(flat)
				if side > 0.0:
					rock[n].x = lerpf(rock[n].x, _lip_mark(flat, rows[k].x), side)
		arrays[Mesh.ARRAY_TEX_UV2] = rock
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
