class_name HullabalooLand
extends Node3D
## Beyond Ta-Dah. Work in the town's local XZ plane, with south toward the camera.

const Town := HullabalooTown
const FIELD := Vector2(Footnotes.MIDDLE.x, -Footnotes.MIDDLE.y)
const PAD := Vector2(HullabalooHub.PAD_AT.x, -HullabalooHub.PAD_AT.y)
const BED := Color("#AB6054")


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


## The old 96-sided disc, widened on the near side only. Keep every corner of the skyline.
static func _edge(i: int) -> Vector2:
	var angle := PI * i / 48.0
	var p: Vector2 = Town.GROUND_AT + Vector2(sin(angle), -cos(angle)) * Town.GROUND_M
	p.x *= 1.0 + 0.4 * clampf(p.y / 16.0, 0, 1)
	p.y += 0.3 * maxf(0, p.y - Town.GROUND_AT.y)
	return p


static func _channel(z: float) -> float:
	return -30.35 - 6.0 * smoothstep(-17, -6, z) - 4.4 * smoothstep(-4, 7, z) + 6.0 * smoothstep(13, 34, z) \
		+ 16.0 * smoothstep(33, 67, z) + 2.2 * sin(z * 0.22) * smoothstep(20, 40, z)


static func _ridge(z: float) -> float:
	return 46.0 + 3.8 * sin(z * 0.18) - 42.0 * smoothstep(46, 77, z)


class Sheet extends MoonKit:
	var seats: Array[Vector3] = []
	var nearby: Array[Vector3] = []
	var seams := PackedInt32Array()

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
				var row := _row(last.lerp(edge, (j + 1.0) / count))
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
			var strength := smoothstep(-19.7, -16.5, z) * (1 - smoothstep(74, 83.3, z))
			var depth := 0.8 * strength
			row.append(_band(-edge.x, x - width, z, Town.GROUND.lerp(Town.FLOOR_ROSE, strength)))
			var bank := Town.GROUND.lerp(Town.RUST, strength * 0.65)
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
			line.append(_point(lerpf(left, right, t), z, color, lerpf(start, end, t)))
		return line

	func _point(x: float, z: float, color: Color, depth: float) -> int:
		var p := Vector2(x, z)
		var clearance := minf(p.length() - Town.WALK_M, minf(p.distance_to(FIELD) - Footnotes.RADIUS_M,
			p.distance_to(PAD) - MoonLook.CUTE_PAD_RADIUS_M))
		# Allow for a triangle's diagonal beyond the level apron and the old shelves.
		var rise := smoothstep(4.5, 9, clearance)
		var y := 0.0
		if rise > 0:
			var horizon := Town.GROUND_M - p.distance_to(Town.GROUND_AT)
			if z < 0:
				rise *= smoothstep(1.9, 5, horizon)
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
