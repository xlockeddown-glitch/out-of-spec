class_name HullabalooLand
extends Node3D
## Beyond Ta-Dah. Work in the town's local XZ plane, with south toward the camera.

const Town := HullabalooTown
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


static func build(town: HullabalooTown) -> void:
	var land := HullabalooLand.new()
	land.name = "Land"
	town.add_child(land)
	var field: Footnotes = town.get_node("Footnotes")
	var rocks: Array[Transform3D] = []
	for kind: String in ["FarMesa", "FarSpire"]:
		rocks.append_array(town.crowds.get(kind, []))
		rocks.append_array(field.copies.get(kind, []))
	var sheet := Sheet.new(Town.GROUND)
	for rock: Transform3D in rocks:
		sheet.keep(rock, rock.basis.y.length() * 1.25)
	for pit: Transform3D in town.crowds.get("Craterlet", []):
		sheet.keep(pit, pit.basis.x.length())
	var ground: MeshInstance3D = town.get_node("Ground")
	ground.position = Vector3.ZERO
	ground.material_override = null
	ground.mesh = sheet.roll()
	var relief := Relief.new(Town.GROUND)
	relief.terraces(sheet)
	relief.arch()
	var cliffs := MeshInstance3D.new()
	cliffs.name = "Sandstone"
	cliffs.mesh = relief.finish()
	land.add_child(cliffs)
	land._clusters(sheet, rocks, relief)


## The old 96-sided disc, widened on the near side only. Keep every corner of the skyline.
static func _edge(i: int) -> Vector2:
	var angle := PI * i / 48.0
	var p: Vector2 = Town.GROUND_AT + Vector2(sin(angle), -cos(angle)) * Town.GROUND_M
	p.x *= 1.0 + 0.4 * clampf(p.y / 16.0, 0, 1)
	# At the east and west limits of the walk an ultrawide view reaches 59 meters.
	p.x = maxf(p.x, 61.0 * smoothstep(-28, -8, p.y) * (1 - smoothstep(10, 28, p.y)))
	p.y += 0.3 * maxf(0, p.y - Town.GROUND_AT.y)
	return p


static func _channel(z: float) -> float:
	return -29.45 - 6.9 * smoothstep(-18, -6, z) - 4.4 * smoothstep(-4, 7, z) + 6.0 * smoothstep(13, 34, z) \
		+ 16.0 * smoothstep(33, 67, z) + 2.2 * sin(z * 0.22) * smoothstep(20, 40, z)


static func _ridge(z: float) -> float:
	return 46.0 + 3.8 * sin(z * 0.18) - 42.0 * smoothstep(46, 77, z)


class Sheet extends MoonKit:
	var seats: Array[Vector3] = []
	var nearby: Array[Vector3] = []
	var seams := PackedInt32Array()
	var rows: Array[float] = []
	var starts: Array[int] = []

	func keep(pose: Transform3D, radius: float) -> void:
		var p := Vector2(pose.origin.x, pose.origin.z)
		if p.length() + radius > Town.WALK_M:
			seats.append(Vector3(p.x, p.y, radius))

	func roll() -> ArrayMesh:
		var before: Array[PackedInt32Array] = []
		for i: int in 49:
			var edge := HullabalooLand._edge(i)
			var last := HullabalooLand._edge(maxi(0, i - 1))
			var count := maxi(1, ceili((edge.y - last.y) / 2.0))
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
		return finish()

	func _row(edge: Vector2) -> Array[PackedInt32Array]:
		var z := edge.y
		nearby.clear()
		for seat: Vector3 in seats:
			if absf(z - seat.y) < seat.z + 3:
				nearby.append(seat)
		var row: Array[PackedInt32Array] = []
		if edge.x < 0.1:
			row.append(PackedInt32Array([_point(0, z, Town.GROUND, 0)]))
		elif z < -19.7 or z > 83.3:
			row.append(_band(-edge.x, edge.x, z, Town.GROUND))
		else:
			var x := HullabalooLand._channel(z)
			var width := 1.75 + 0.16 * cos(z * 0.38)
			var divide := minf(edge.x - 2, HullabalooLand._ridge(z))
			var strength := smoothstep(-19.7, -17.5, z) * (1 - smoothstep(74, 83.3, z))
			var depth := 0.8 * strength
			row.append(_band(-edge.x, x - width, z, Town.GROUND.lerp(Town.FLOOR_ROSE, strength)))
			var bank := Town.GROUND.lerp(Town.RUST, strength * 0.48)
			row.append(_band(x - width, x - 0.57, z, bank, 0, depth))
			row.append(_band(x - 0.57, x + 0.57, z, Town.GROUND.lerp(BED, strength), depth, depth))
			row.append(_band(x + 0.57, x + width, z, bank, depth, 0))
			row.append(_band(x + width, divide, z, Town.GROUND))
			seams.append(_matte.vertices.size() - 1)
			row.append(_band(divide, edge.x, z, Town.GROUND.lerp(Town.GROUND_HIGH, strength)))
		return row

	func _band(left: float, right: float, z: float, color: Color, start: float = 0, end: float = 0) -> PackedInt32Array:
		var line := PackedInt32Array()
		var n := maxi(1, roundi((right - left) / 1.68))
		for i: int in n + 1:
			var t := float(i) / n
			var x := right if i == n else lerpf(left, right, t)
			line.append(_point(x, z, color, lerpf(start, end, t)))
		return line

	func _point(x: float, z: float, color: Color, depth: float) -> int:
		var p := Vector2(x, z)
		var clearance := minf(p.length() - Town.WALK_M, minf(p.distance_to(FIELD) - Footnotes.RADIUS_M,
			p.distance_to(PAD) - MoonLook.CUTE_PAD_RADIUS_M))
		# Allow for a triangle's diagonal beyond the level apron and the old shelves.
		var rise := smoothstep(5, 9.5, clearance)
		var y := 0.0
		if rise > 0:
			var horizon := Town.GROUND_M - p.distance_to(Town.GROUND_AT)
			if z < 0:
				rise *= maxf(smoothstep(1.9, 5, horizon), smoothstep(-20, -10, z))
			for seat: Vector3 in nearby:
				rise *= smoothstep(seat.z + 0.65, seat.z + 2.9, p.distance_to(Vector2(seat.x, seat.y)))
			var wash := absf(x - HullabalooLand._channel(z))
			var wave := 0.16 + 0.53 * cos((x - HullabalooLand._ridge(z)) * 0.33) + 0.30 * sin(0.39 * z + x * 0.13)
			y = wave * rise * smoothstep(1.8, 5.5, wash)
		var index: int = _matte.vertices.size()
		_matte.vertices.append(Vector3(x, y - depth, z))
		_matte.normals.append(Vector3.ZERO)
		_matte.colours.append(Town.GROUND.lerp(color, smoothstep(7, 10, clearance)) if depth <= 0 else color)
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
				_tier(bottom, low, along, i, n, Town.RUST, Town.GROUND_HIGH)
				bottom = low
				if i >= inset and i <= n - 2:
					var width := (radius - 0.92 + 0.18 * cos(i * 0.53)) * _width(i - inset, n - inset - 2)
					var mid := (left + right) * 0.5 + top
					var tilt := (right - left) * 0.5 * width / radius
					var high := _section(center, across, width, mid - tilt, mid + tilt, 0.65 + 0.11 * cos(i), 0.92)
					_tier(upper, high, along, i - inset, n - inset - 2, Town.ORANGE, Town.GROUND_HIGH.lerp(Town.CREAM, 0.32))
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
			var center := Vector3(-29.45, -0.44, -17.3) + radial * (2.32 + 0.1 * sin(angle * 5))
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
				_strip(line, last, [Town.RUST, Town.ORANGE, Town.GROUND_HIGH, Town.GROUND_HIGH,
					Town.GROUND_HIGH, Town.ORANGE, Town.RUST, BED])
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


func _clusters(sheet: Sheet, rocks: Array[Transform3D], relief: Relief) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 628
	var occupied := relief.ledges
	for pit: Vector3 in Town.PITS:
		occupied.append(Vector3(pit.x, -pit.y, pit.z * 1.1))
	for rock: Transform3D in rocks:
		occupied.append(Vector3(rock.origin.x, rock.origin.z, rock.basis.y.length()))
	for rock: Transform3D in rocks:
		var at := Vector2(rock.origin.x, rock.origin.z)
		var size := rock.basis.y.length()
		# Along the skyline the old mesas and spires already stand shoulder to shoulder.
		if at.length() < Town.WALK_M + 1.5:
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
	var chip := MoonKit.new(Town.GROUND)
	chip.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0, -0.32), Vector2(0.84, -0.22), Vector2(1, 0.28),
		Vector2(0.63, 0.84), Vector2(0, 1)]), Town.ORANGE, [Town.RUST, Town.RUST, Town.ORANGE, Town.GROUND_HIGH], 7)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = chip.finish()
	crowd.instance_count = stones.size()
	for i: int in stones.size():
		crowd.set_instance_transform(i, stones[i])
	var drawn := MultiMeshInstance3D.new()
	drawn.name = "Stones"
	drawn.multimesh = crowd
	add_child(drawn)


func _stone(at: Vector3, angle: float, radius: float, tall: float) -> void:
	var axis := Basis(Vector3.UP, angle).scaled_local(Vector3(radius, tall, radius * 0.77))
	stones.append(Transform3D(axis, at))


func _room(p: Vector2, radius: float, nearby: Array[Vector3]) -> bool:
	if p.length() < Town.WALK_M + 1.6 + radius or p.distance_to(PAD) < MoonLook.CUTE_PAD_RADIUS_M + 6 + radius \
			or p.distance_to(FIELD) < Footnotes.RADIUS_M + 7.6 + radius:
		return false
	if p.y < 0 and p.distance_to(Town.GROUND_AT) + radius > Town.GROUND_M - 0.3:
		return false
	if absf(p.x - _channel(p.y)) < 2.2 + radius:
		return false
	for seat: Vector3 in nearby:
		if p.distance_to(Vector2(seat.x, seat.y)) < seat.z + radius:
			return false
	return true
