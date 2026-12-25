class_name HullabalooLand
extends Node3D
## Beyond Ta-Dah. Work in the town's local XZ plane, with south toward the camera.

const FIELD := Vector2(Footnotes.MIDDLE.x, -Footnotes.MIDDLE.y)
const PAD := Vector2(HullabalooHub.PAD_AT.x, -HullabalooHub.PAD_AT.y)
const BED := Color("#984E46")


## The two tiers follow the same spine, with a shorter run and a narrower cap upstairs.
const SPINES: Array[Array] = [
	[Vector2(-48, 0), Vector2(-58, 15), Vector2(-45, 20), Vector2(-40, 33)],
	[Vector2(-31, 23), Vector2(-23, 26), Vector2(-29, 38), Vector2(-22, 44)],
	[Vector2(-7, 48), Vector2(-5, 52), Vector2(-10, 58), Vector2(1, 61)],
	[Vector2(49, 39), Vector2(37, 51), Vector2(55, 53), Vector2(42, 65)],
	[Vector2(49, -5), Vector2(50, 11), Vector2(57, 11), Vector2(56, 24)],
	[Vector2(6, 75), Vector2(14, 79), Vector2(27, 78), Vector2(40, 75)],
]


# Headless renderers may discard the MultiMesh buffer.
var stones: Array[Transform3D] = []
var crowds: Dictionary[String, Array] = {}


static func build(town: HullabalooTown) -> void:
	var land := HullabalooLand.new()
	land.name = "Land"
	town.add_child(land)
	var field: Footnotes = town.get_node("Footnotes")
	var rocks: Array[Transform3D] = []
	for kind: String in ["FarMesa", "FarSpire"]:
		rocks.append_array(town.crowds.get(kind, []))
		rocks.append_array(field.copies.get(kind, []))
	var sheet := Sheet.new(HullabalooTown.GROUND)
	for rock: Transform3D in rocks:
		sheet.keep(rock, rock.basis.y.length() * 1.25)
	for pit: Transform3D in town.crowds.get("Craterlet", []):
		sheet.keep(pit, pit.basis.x.length())
	var ground: MeshInstance3D = town.get_node("Ground")
	ground.position = Vector3.ZERO
	ground.material_override = null
	ground.mesh = sheet.roll()
	var relief := Relief.new(HullabalooTown.GROUND)
	relief.terraces(sheet)
	relief.arch()
	var cliffs := MeshInstance3D.new()
	cliffs.name = "Sandstone"
	cliffs.mesh = relief.finish()
	land.add_child(cliffs)
	var ledges := relief.ledges.duplicate()
	land._clusters(town, sheet, rocks, relief)
	preload("res://scripts/world/hullabaloo_ground_form.gd").new().build(land, town, sheet, rocks, ledges)


## The old 96-sided disc, widened on the near side only. Keep every corner of the skyline.
static func _edge(i: int) -> Vector2:
	var angle := PI * i / 48.0
	var p: Vector2 = HullabalooTown.GROUND_AT + Vector2(sin(angle), -cos(angle)) * HullabalooTown.GROUND_M
	p.x *= 1.0 + 0.4 * clampf(p.y / 16.0, 0, 1)
	# At the east and west limits of the walk an ultrawide view reaches 59 meters.
	p.x = maxf(p.x, 61.0 * smoothstep(-28, -8, p.y) * (1 - smoothstep(10, 28, p.y)))
	p.y += 0.3 * maxf(0, p.y - HullabalooTown.GROUND_AT.y)
	return p


## The middle of the wash. It bends between the old far rocks and craters, so that none of them hangs over a bank.
static func _channel(z: float) -> float:
	return -30.4 - 6.1 * smoothstep(-18, -5.1, z) - 5.35 * smoothstep(-7.7, 15.9, z) + 6.25 * smoothstep(17.1, 30.35, z) \
		+ 16.0 * smoothstep(33, 67, z) + 2.2 * sin(z * 0.22) * smoothstep(20, 40, z)


## Half the wash along x. Where it runs aslant this grows, so its banks keep one slope. Seen from the south, a
## bank that falls away steeper than the camera looks down smears into the ink.
static func _lip(z: float) -> float:
	var lean := _channel(z + 0.5) - _channel(z - 0.5)
	return 0.57 + 1.34 * sqrt(1 + lean * lean)


static func _ridge(z: float) -> float:
	return 46.0 + 3.8 * sin(z * 0.18) - 42.0 * smoothstep(46, 77, z)


class Sheet extends MoonKit:
	var seats: Array[Vector3] = []
	var nearby: Array[Vector3] = []
	var seams := PackedInt32Array()
	# How far each corner lies past the quiet edge, over the crest line and under the basin line. NAN is the wash.
	var tones := PackedVector3Array()
	var rows: Array[float] = []
	var starts: Array[int] = []
	# The curves at the row being laid.
	var channel := 0.0
	var lip := 0.0
	var ridge := 0.0

	func keep(pose: Transform3D, radius: float) -> void:
		var p := Vector2(pose.origin.x, pose.origin.z)
		if p.length() + radius > HullabalooTown.WALK_M:
			seats.append(Vector3(p.x, p.y, radius))

	func roll() -> ArrayMesh:
		var before: Array[PackedInt32Array] = []
		for i: int in 49:
			var edge := HullabalooLand._edge(i)
			var last := HullabalooLand._edge(maxi(0, i - 1))
			var count := maxi(1, ceili((edge.y - last.y) / 2.4))
			for j: int in count:
				var at := last.lerp(edge, (j + 1.0) / count)
				var row := _row(at)
				rows.append(at.y)
				starts.append(_matte.indices.size())
				if before.size() == row.size():
					for k: int in row.size():
						_join(before[k], row[k])
				elif not before.is_empty():
					_join(_whole(before), _whole(row))
				before = row
		# A paint boundary shares lighting even though its two colors need separate vertices.
		for end: int in seams:
			var both: Vector3 = _matte.normals[end] + _matte.normals[end + 1]
			_matte.normals[end] = both
			_matte.normals[end + 1] = both
		for i: int in _matte.normals.size():
			_matte.normals[i] = _matte.normals[i].normalized()
		return _painted()

	# Cut the sheet along the lines where the paint changes, so a tone ends in a crisp edge. The uncut
	# triangles stay in _matte, where height() reads them.
	func _painted() -> ArrayMesh:
		var out := MoonKit.new(dust)
		var into := out._matte
		into.vertices = _matte.vertices.duplicate()
		into.normals = _matte.normals.duplicate()
		into.colours = _matte.colours.duplicate()
		var side := PackedInt32Array()
		side.resize(tones.size())
		for i: int in tones.size():
			var tone := tones[i]
			side[i] = 0 if is_nan(tone.x) else _side(tone)
			if not is_nan(tone.x):
				into.colours[i] = _tint(_matte.colours[i], side[i])
		var from := _matte.indices
		for t: int in range(0, from.size(), 3):
			var a := from[t]
			var b := from[t + 1]
			var c := from[t + 2]
			if side[a] == side[b] and side[b] == side[c] or side[a] * side[b] * side[c] == 0:
				into.indices.append(a)
				into.indices.append(b)
				into.indices.append(c)
			else:
				_cut(into, [a, b, c])
		return out.finish()

	func _side(tone: Vector3) -> int:
		if tone.x < 0:
			return 1
		return 2 if tone.y > 0 else 3 if tone.z > 0 else 4

	func _tint(color: Color, side: int) -> Color:
		match side:
			1: return HullabalooTown.GROUND
			2: return color.lerp(HullabalooTown.CREAM, 0.24)
			3: return color.lerp(HullabalooTown.RUST, 0.2)
		return color

	# Clip by each line in turn. Corners are [place, normal, tone].
	func _cut(into: MoonKit._Bucket, corners: Array[int]) -> void:
		var whole: Array[Array] = []
		for i: int in corners:
			whole.append([_matte.vertices[i], _matte.normals[i], tones[i]])
		var color := _matte.colours[corners[0]]
		var pieces: Array[Array] = [whole]
		for axis: int in 3:
			var next: Array[Array] = []
			for piece: Array in pieces:
				# The quiet ground is one tone, and most pieces miss the other two lines.
				var over := 0
				var quiet := axis > 0
				for corner: Array in piece:
					over += int(corner[2][axis] > 0)
					quiet = quiet and corner[2].x < 0.0001
				if over == 0 or over == piece.size() or quiet:
					next.append(piece)
					continue
				for keep_over: bool in [true, false]:
					var part: Array[Array] = []
					for k: int in piece.size():
						var p: Array = piece[k]
						var q: Array = piece[(k + 1) % piece.size()]
						var u: float = p[2][axis]
						var v: float = q[2][axis]
						if (u > 0) == keep_over:
							part.append(p)
						if (u > 0) != (v > 0):
							var t := u / (u - v)
							part.append([p[0].lerp(q[0], t), p[1].lerp(q[1], t), p[2].lerp(q[2], t)])
					if part.size() >= 3:
						next.append(part)
			pieces = next
		for piece: Array in pieces:
			var middle := Vector3.ZERO
			for corner: Array in piece:
				middle += corner[2]
			var tint := _tint(color, _side(middle / piece.size()))
			var start := into.vertices.size()
			for corner: Array in piece:
				into.vertices.append(corner[0])
				into.normals.append(corner[1].normalized())
				into.colours.append(tint)
			for k: int in range(1, piece.size() - 1):
				into.indices.append(start)
				into.indices.append(start + k)
				into.indices.append(start + k + 1)

	func _row(edge: Vector2) -> Array[PackedInt32Array]:
		var z := edge.y
		channel = HullabalooLand._channel(z)
		lip = HullabalooLand._lip(z)
		ridge = HullabalooLand._ridge(z)
		nearby.clear()
		for seat: Vector3 in seats:
			if absf(z - seat.y) < seat.z + 4.2:
				nearby.append(seat)
		var row: Array[PackedInt32Array] = []
		if edge.x < 0.1:
			row.append(PackedInt32Array([_point(0, z, HullabalooTown.GROUND, 0, false)]))
		elif z < -19.7 or z > 83.3:
			row.append(_band(-edge.x, edge.x, z, HullabalooTown.GROUND))
		else:
			var x := channel
			var width := lip
			var divide := minf(edge.x - 2, ridge)
			var strength := smoothstep(-19.7, -17.5, z) * (1 - smoothstep(74, 83.3, z))
			var depth := 0.8 * strength
			row.append(_band(-edge.x, x - width, z, HullabalooTown.GROUND.lerp(HullabalooTown.FLOOR_ROSE, strength)))
			var bank := HullabalooTown.GROUND.lerp(HullabalooTown.RUST, strength * 0.48)
			row.append(_band(x - width, x - 0.57, z, bank, 0, depth))
			row.append(_band(x - 0.57, x + 0.57, z, HullabalooTown.GROUND.lerp(BED, strength), depth, depth))
			row.append(_band(x + 0.57, x + width, z, bank, depth, 0))
			row.append(_band(x + width, divide, z, HullabalooTown.GROUND))
			seams.append(_matte.vertices.size() - 1)
			row.append(_band(divide, edge.x, z, HullabalooTown.GROUND.lerp(HullabalooTown.GROUND_HIGH, strength)))
		return row

	func _band(left: float, right: float, z: float, color: Color, start: float = 0, end: float = 0) -> PackedInt32Array:
		var wash := maxf(start, end) > 0
		var line := PackedInt32Array()
		var n := maxi(1, roundi((right - left) / 2.15))
		for i: int in n + 1:
			var t := float(i) / n
			var x := right if i == n else lerpf(left, right, t)
			line.append(_point(x, z, color, lerpf(start, end, t), wash))
		return line

	func _point(x: float, z: float, color: Color, depth: float, in_wash: bool) -> int:
		var p := Vector2(x, z)
		var clearance := minf(p.length() - HullabalooTown.WALK_M, minf(p.distance_to(FIELD) - Footnotes.RADIUS_M,
			p.distance_to(PAD) - MoonLook.CUTE_PAD_RADIUS_M))
		# Allow for a triangle's diagonal beyond the level apron and the old shelves.
		var rise := smoothstep(5, 9.5, clearance)
		var y := 0.0
		if rise > 0:
			var horizon := HullabalooTown.GROUND_M - p.distance_to(HullabalooTown.GROUND_AT)
			if z < 0:
				rise *= maxf(smoothstep(1.9, 5, horizon), smoothstep(-20, -10, z))
			for seat: Vector3 in nearby:
				rise *= smoothstep(seat.z + 0.65, seat.z + 4.1, p.distance_to(Vector2(seat.x, seat.y)))
			var wash := absf(x - channel)
			var wave := 0.16 + 0.53 * cos((x - ridge) * 0.33) + 0.36 * sin(0.39 * z + x * 0.13)
			y = wave * rise * smoothstep(0, 3.6, wash - lip)
		var index: int = _matte.vertices.size()
		_matte.vertices.append(Vector3(x, y - depth, z))
		_matte.normals.append(Vector3.ZERO)
		_matte.colours.append(color)
		tones.append(Vector3(NAN, 0, 0) if in_wash else Vector3(clearance - 8.6 - 0.9 * sin(x * 0.31) - 0.7 * cos(z * 0.27), y - 0.42, -0.3 - y))
		return index

	# At either end of the wash the six strips meet one continuous row.
	func _whole(row: Array[PackedInt32Array]) -> PackedInt32Array:
		var line := row[0].duplicate()
		for i: int in range(1, row.size()):
			line.append_array(row[i].slice(1))
		return line

	# Follow the shorter diagonal. Adjacent rows can have very different widths.
	func _join(a: PackedInt32Array, b: PackedInt32Array) -> void:
		var i := 0
		var j := 0
		while i + 1 < a.size() or j + 1 < b.size():
			var u := a[i]
			var v := b[j]
			var next: int
			if j + 1 == b.size() or (i + 1 < a.size() and absf(_matte.vertices[a[i + 1]].x - _matte.vertices[v].x) \
					< absf(_matte.vertices[b[j + 1]].x - _matte.vertices[u].x)):
				i += 1
				next = a[i]
			else:
				j += 1
				next = b[j]
			var normal: Vector3 = (_matte.vertices[v] - _matte.vertices[u]).cross(_matte.vertices[next] - _matte.vertices[u])
			_matte.indices.append(u)
			_matte.indices.append(next)
			_matte.indices.append(v)
			_matte.normals[u] += normal
			_matte.normals[next] += normal
			_matte.normals[v] += normal

	# _join writes triangles west to east. Each one's first and last vertices
	# span the left edge, so we can seat a rock without building a second mesh.
	func height(p: Vector2) -> float:
		var row: int = rows.bsearch(p.y)
		if row == 0 or row >= rows.size():
			return INF
		var t := inverse_lerp(rows[row - 1], rows[row], p.y)
		var low := starts[row]
		var high: int = starts[row + 1] if row + 1 < starts.size() else _matte.indices.size()
		while low < high:
			var mid := low + 3 * floori((high - low) / 6.0)
			var a: Vector3 = _matte.vertices[_matte.indices[mid]]
			var b: Vector3 = _matte.vertices[_matte.indices[mid + 2]]
			var left := a.lerp(b, t)
			if p.x < left.x:
				high = mid
				continue
			var next: Vector3 = _matte.vertices[_matte.indices[mid + 1]]
			var right := next.lerp(b, t) if next.z < b.z else a.lerp(next, t)
			if p.x > right.x:
				low = mid + 3
			elif right.x - left.x < 0.00001:
				return left.y
			else:
				return lerpf(left.y, right.y, inverse_lerp(left.x, right.x, p.x))
		return INF


class Relief extends MoonKit:
	var ledges: Array[Vector3] = []
	var crowns: Array[Vector3] = []

	func terraces(sheet: Sheet) -> void:
		for path: Array in SPINES:
			var start: Vector2 = path[0]
			var n := ceili(start.distance_to(path[3]) / 1.35)
			var inset := 2 + int(absf(start.x)) % 3
			var bottom: Array[Vector3] = []
			var upper: Array[Vector3] = []
			for i: int in n + 1:
				var t := float(i) / n
				var p := start.bezier_interpolate(path[1], path[2], path[3], t)
				var along := start.bezier_derivative(path[1], path[2], path[3], t).normalized()
				var out := Vector2(-along.y, along.x)
				var radius := 2.15 + 0.24 * sin(i * 0.87) + 0.18 * cos(i * 1.68)
				var across := Vector3(out.x, 0, out.y)
				var center := Vector3(p.x, 0, p.y)
				ledges.append(Vector3(p.x, p.y, radius))
				var left := sheet.height(p - out * radius)
				var right := sheet.height(p + out * radius)
				var top := 0.76 + 0.09 * sin(i * 0.71)
				var low := _section(center, across, radius * _width(i, n), left, right, top, 1.35)
				_tier(bottom, low, along, i, n, HullabalooTown.RUST, HullabalooTown.GROUND_HIGH)
				bottom = low
				if i >= inset and i <= n - 2:
					var width := (radius - 0.92 + 0.18 * cos(i * 0.53)) * _width(i - inset, n - inset - 2)
					var mid := (left + right) * 0.5 + top
					var tilt := (right - left) * 0.5 * width / radius
					var high := _section(center, across, width, mid - tilt, mid + tilt, 0.65 + 0.11 * cos(i), 0.92)
					_tier(upper, high, along, i - inset, n - inset - 2, HullabalooTown.ORANGE, HullabalooTown.GROUND_HIGH.lerp(HullabalooTown.CREAM, 0.32))
					# Three outcrops on the wider runs. Seat them on the actual cap edges.
					var j := i - roundi(n * (0.48 + 0.12 * sin(start.x)))
					if n >= 20 and absf(start.x) > 10 and absi(j) <= 1:
						crowns.append(high[2].lerp(high[3], 0.5 + 0.14 * j))
						if j != 0:
							crowns.append(high[2].lerp(high[3], 0.5 - 0.34 * j))
					upper = high

	func _width(i: int, n: int) -> float:
		return 0.32 + 0.68 * sqrt(minf(1, mini(i, n - i) * 0.5))

	func _section(p: Vector3, across: Vector3, width: float, left: float, right: float, rise: float, depth: float) -> Array[Vector3]:
		var a := p - across * width + Vector3.UP * (left + rise)
		var b := p + across * width + Vector3.UP * (right + rise)
		var lip := across * 0.18
		return [a + Vector3.DOWN * depth, a + Vector3.DOWN * 0.18, a + lip,
			b - lip, b + Vector3.DOWN * 0.18, b + Vector3.DOWN * depth]

	func _tier(last: Array[Vector3], line: Array[Vector3], along: Vector2, i: int, n: int, side: Color, cap: Color) -> void:
		if i > 0:
			_strip(last, line, [side, cap, cap, cap, side])
		if i == 0 or i == n:
			var normal := Vector3(along.x, 0, along.y) * (-1 if i == 0 else 1)
			for j: int in range(1, 5):
				_tri(_matte, [line[0], line[j], line[j + 1]], [normal, normal, normal], side, true, 0.5)

	# The west bend faces the road. The inner curve and both cheeks cast the shadow under the span.
	func arch() -> void:
		var last: Array[Vector3] = []
		for i: int in 19:
			var angle := PI * i / 18
			var radial := Vector3(-cos(angle), sin(angle), 0)
			var center := Vector3(-30.4, -0.44, -17.3) + radial * (2.32 + 0.1 * sin(angle * 5))
			center.y += 0.78 * sin(angle)
			var thick := 0.55 + 0.13 * cos(angle * 2) + 0.08 * sin(angle * 7)
			var front := Vector3.BACK * (0.64 + 0.11 * cos(angle * 6))
			var inside := center - radial * thick
			var outside := center + radial * thick
			var bevel := radial * 0.19
			var line: Array[Vector3] = [inside + front * 0.65, inside + bevel + front, outside - bevel + front,
				outside + front * 0.65, outside - front * 0.65, outside - bevel - front, inside + bevel - front,
				inside - front * 0.65, inside + front * 0.65]
			if i > 0:
				_strip(line, last, [HullabalooTown.RUST, HullabalooTown.ORANGE, HullabalooTown.GROUND_HIGH, HullabalooTown.GROUND_HIGH,
					HullabalooTown.GROUND_HIGH, HullabalooTown.ORANGE, HullabalooTown.RUST, BED])
			last = line

	func _strip(a: Array[Vector3], b: Array[Vector3], colors: Array[Color]) -> void:
		for j: int in colors.size():
			var edge := a[j + 1] - a[j]
			var normal := edge.cross(b[j] - a[j]).normalized()
			var near := normal
			var far := normal
			# Round the narrow bevel without carrying its normals onto the flat cap.
			if colors.size() == 5 and (j == 1 or j == 3):
				var along := b[j] - a[j]
				near = normal.lerp((a[j] - a[j - 1]).cross(along).normalized(), 0.6).normalized()
				far = normal.lerp((a[j + 2] - a[j + 1]).cross(along).normalized(), 0.6).normalized()
			_tri(_matte, [a[j], b[j], b[j + 1]], [near, near, far], colors[j], true, 0.4)
			_tri(_matte, [a[j], b[j + 1], a[j + 1]], [near, far, far], colors[j], true, 0.4)


func _clusters(town: HullabalooTown, sheet: Sheet, rocks: Array[Transform3D], relief: Relief) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 628
	var occupied := relief.ledges
	for pit: Vector3 in HullabalooTown.PITS:
		occupied.append(Vector3(pit.x, -pit.y, pit.z * 1.1))
	for rock: Transform3D in rocks:
		occupied.append(Vector3(rock.origin.x, rock.origin.z, rock.basis.y.length()))
	for rock: Transform3D in rocks:
		var at := Vector2(rock.origin.x, rock.origin.z)
		var size := rock.basis.y.length()
		# Along the skyline the old mesas and spires already stand shoulder to shoulder.
		if at.length() < HullabalooTown.WALK_M + 1.5:
			continue
		var nearby: Array[Vector3] = []
		for seat: Vector3 in occupied:
			if at.distance_squared_to(Vector2(seat.x, seat.y)) < 100:
				nearby.append(seat)
		var turn := rng.randf_range(0, TAU)
		for radius: float in [0.58 * size, 0.37 * size, 0.27, 0.19]:
			turn += rng.randf_range(0.8, 1.65)
			for attempt: int in 10:
				var angle := turn + attempt * 2.4
				var p := at + Vector2.from_angle(angle) * (size * 1.12 + radius)
				if not _room(p, radius, nearby):
					continue
				var y := sheet.height(p)
				if not is_finite(y):
					continue
				var tall := radius * rng.randf_range(0.9, 1.4)
				_stone(Vector3(p.x, y, p.y), angle, radius, tall)
				var spot := Vector3(p.x, p.y, radius)
				nearby.append(spot)
				occupied.append(spot)
				break
	var sizes: Array[float] = [0.39, 0.2, 0.68, 0.48, 0.23]
	for i: int in relief.crowns.size():
		var radius := sizes[i % sizes.size()]
		_stone(relief.crowns[i], rng.randf_range(0, TAU), radius, radius * rng.randf_range(1.1, 1.65))
	var chip := MoonKit.new(HullabalooTown.GROUND)
	chip.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, -0.32), Vector2(0.84, -0.22), Vector2(1, 0.28),
		Vector2(0.63, 0.84), Vector2(0, 1)]), HullabalooTown.ORANGE, [HullabalooTown.RUST, HullabalooTown.RUST, HullabalooTown.ORANGE, HullabalooTown.GROUND_HIGH], 7)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = chip.finish()
	crowd.instance_count = stones.size()
	for i: int in stones.size():
		crowd.set_instance_transform(i, stones[i])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "LandStones"
	drawn.multimesh = crowd
	# With the town's other crowds, so that whoever measures those finds these too.
	town.crowds[String(drawn.name)] = stones
	town.add_child(drawn)


func _stone(at: Vector3, angle: float, radius: float, tall: float) -> void:
	var axis := Basis(Vector3.UP, angle).scaled_local(Vector3(radius, tall, radius * 0.77))
	stones.append(Transform3D(axis, at))


func _room(p: Vector2, radius: float, nearby: Array[Vector3]) -> bool:
	if p.length() < HullabalooTown.WALK_M + 1.6 + radius or p.distance_to(PAD) < MoonLook.CUTE_PAD_RADIUS_M + 6 + radius \
			or p.distance_to(FIELD) < Footnotes.RADIUS_M + 7.6 + radius:
		return false
	if p.y < 0 and p.distance_to(HullabalooTown.GROUND_AT) + radius > HullabalooTown.GROUND_M - 0.3:
		return false
	if absf(p.x - _channel(p.y)) < _lip(p.y) + 0.3 + radius:
		return false
	for seat: Vector3 in nearby:
		if p.distance_to(Vector2(seat.x, seat.y)) < seat.z + radius:
			return false
	return true
