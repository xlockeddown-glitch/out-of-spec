class_name DeepDeckLook
extends RefCounted
## The floor and walls of the deep decks in the cute look (slice 468): laid plates with seams, bolts, worn places and
## grates, and bulkheads with rounded corners, a foot rail and a capped top. One mesh for a whole deck, so one draw.
## Art only: the decks keep their own flat floor and wall colliders, and their rooms are what the layout says.

const SEAM_M := 0.035
const BEVEL_M := 0.045
const LOW_M := -0.06
const CORNER_M := 0.55
const CORNER_STEPS := 5
## The face of a bulkhead from the floor up: how far it stands out, how high (over 0 from the floor, under 0 from the
## top), and its paint.
enum Paint { FOOT, FACE, TRIM, CAP }
const FACE: Array[Array] = [[0.10, 0.0, Paint.FOOT], [0.10, 0.24, Paint.FOOT], [0.0, 0.32, Paint.FOOT], [0.0, 0.32, Paint.FACE], [0.0, -0.34, Paint.FACE],
		[0.06, -0.31, Paint.TRIM], [0.06, -0.17, Paint.TRIM], [0.02, -0.12, Paint.CAP], [0.0, -0.05, Paint.CAP], [-0.09, 0.0, Paint.CAP]]

static var _made: Dictionary = {}
static var _skin: StandardMaterial3D


## Lays one deck. `grid` is the layout's ("." is floor), `low_m` the height of the cut-away south row.
static func add(parent: Node3D, grid: PackedStringArray, cell_m: float, high_m: float, low_m: float, colours: Dictionary) -> MeshInstance3D:
	var key: String = "%s:%s:%s" % ["".join(grid), high_m, colours]
	if not _made.has(key):
		if _made.size() >= 8:  # a new layout every day: keep a few
			_made.clear()
		_made[key] = _build(grid, cell_m, high_m, low_m, colours)
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.roughness = 0.75
	var deck := MeshInstance3D.new()
	deck.name = "DeckShell"
	deck.mesh = _made[key]
	deck.material_override = _skin
	MoonGround.unseen_by_trail(deck)
	parent.add_child(deck)
	return deck


class Sheet:
	extends RefCounted
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()

	## Point by point: arrays of three would be made and thrown away for every triangle.
	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ta: Color, tb: Color, tc: Color) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
			verts.push_back(a)
			normals.push_back(na)
			tints.push_back(ta)
			verts.push_back(c)
			normals.push_back(nc)
			tints.push_back(tc)
			verts.push_back(b)
			normals.push_back(nb)
			tints.push_back(tb)
		else:
			verts.push_back(a)
			normals.push_back(na)
			tints.push_back(ta)
			verts.push_back(b)
			normals.push_back(nb)
			tints.push_back(tb)
			verts.push_back(c)
			normals.push_back(nc)
			tints.push_back(tc)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, way: Vector3, tint: Color) -> void:
		tri(a, b, c, way, way, way, tint, tint, tint)
		tri(a, c, d, way, way, way, tint, tint, tint)


static func _solid(grid: PackedStringArray, cell: Vector2i) -> bool:
	if _open(grid, cell):
		return false
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if (dx != 0 or dy != 0) and _open(grid, cell + Vector2i(dx, dy)):
				return true
	return false


static func _open(grid: PackedStringArray, cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < grid.size() and cell.x >= 0 and cell.x < grid[cell.y].length() and grid[cell.y][cell.x] == "."


static func _build(grid: PackedStringArray, cell_m: float, high_m: float, low_m: float, colours: Dictionary) -> ArrayMesh:
	var sheet := Sheet.new()
	for y: int in grid.size():
		for x: int in grid[y].length():
			var cell := Vector2i(x, y)
			var at := Vector3((x - (grid[y].length() - 1) * 0.5) * cell_m, 0.0, (y - (grid.size() - 1) * 0.5) * cell_m)
			if _open(grid, cell):
				_floor(sheet, grid, cell, at, cell_m, colours)
			elif _solid(grid, cell):
				var tall: bool = y < grid.size() - 1
				_wall(sheet, grid, cell, at, cell_m, high_m if tall else low_m, tall, colours)
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = sheet.verts
	parts[Mesh.ARRAY_NORMAL] = sheet.normals
	parts[Mesh.ARRAY_COLOR] = sheet.tints
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


## How dark the floor is at a point of a cell: darker in the lee of a wall.
static func _lee(grid: PackedStringArray, cell: Vector2i, u: float, v: float) -> float:
	var shade: float = 0.0
	for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if not _open(grid, cell + way):
			var off: float = 0.5 - (u * way.x + v * way.y)
			shade = maxf(shade, 0.42 * (1.0 - smoothstep(0.0, 0.42, off)))
	return shade


## Which way the plates of a cell are laid.
static func _pattern(cell: Vector2i) -> int:
	return MoonLook.hash_int(cell.x, cell.y, 468)


## True where the floor of a cell has a grate in it: no place for paint.
static func has_grate(cell: Vector2i) -> bool:
	return _pattern(cell) % 6 == 5


static func _floor(sheet: Sheet, grid: PackedStringArray, cell: Vector2i, at: Vector3, cell_m: float, colours: Dictionary) -> void:
	var half: float = cell_m * 0.5
	var seam: Color = colours["seam"]
	sheet.quad(at + Vector3(-half, LOW_M, -half), at + Vector3(half, LOW_M, -half), at + Vector3(half, LOW_M, half), at + Vector3(-half, LOW_M, half), Vector3.UP, seam)
	var pick: int = _pattern(cell)
	var plates: Array[Rect2] = []
	match pick % 6:
		0, 1: plates = [Rect2(0, 0, 1, 1)]
		2: plates = [Rect2(0, 0, 0.5, 1), Rect2(0.5, 0, 0.5, 1)]
		3: plates = [Rect2(0, 0, 1, 0.5), Rect2(0, 0.5, 1, 0.5)]
		4: plates = [Rect2(0, 0, 0.62, 0.5), Rect2(0.62, 0, 0.38, 0.5), Rect2(0, 0.5, 0.38, 0.5), Rect2(0.38, 0.5, 0.62, 0.5)]
		5: plates = [Rect2(0, 0, 1, 0.3), Rect2(0, 0.7, 1, 0.3), Rect2(0, 0.3, 0.2, 0.4), Rect2(0.8, 0.3, 0.2, 0.4)]
	for i: int in plates.size():
		var bit: int = MoonLook.hash_int(cell.x * 5 + i, cell.y, 77)
		var tint: Color = colours["floor"]
		tint = tint.lightened(0.10) if bit % 5 == 0 else (tint.darkened(0.14) if bit % 5 == 1 else tint.lightened(0.02 * (bit % 3)))
		_plate(sheet, grid, cell, at, cell_m, plates[i], 0.0, tint, colours["bolt"], bit)
	if pick % 6 == 5:
		# A grate over the dark, on two bearers.
		var bars: int = 9
		for i: int in bars:
			var u: float = lerpf(-0.27, 0.27, float(i) / (bars - 1)) * cell_m
			_bar(sheet, at + Vector3(u, -0.012, 0.0), Vector3(0.05, 0.03, 0.4 * cell_m - 0.05), (colours["bolt"] as Color).darkened(0.12))
		for v: float in [-0.1, 0.1]:
			_bar(sheet, at + Vector3(0.0, -0.022, v * cell_m), Vector3(0.6 * cell_m - 0.05, 0.02, 0.05), (colours["bolt"] as Color).darkened(0.35))
	elif pick % 6 < 2 and (pick >> 5) % 3 != 0:
		_tread(sheet, at, cell_m, (colours["floor"] as Color).lightened(0.13))


## A plate with a slanted edge and a bolt in every corner. `part` is its share of the cell.
static func _plate(sheet: Sheet, grid: PackedStringArray, cell: Vector2i, at: Vector3, cell_m: float, part: Rect2, top: float, tint: Color, bolt: Color, bit: int) -> void:
	var from := Vector2(part.position.x - 0.5, part.position.y - 0.5) * cell_m + Vector2.ONE * SEAM_M
	var to := Vector2(part.end.x - 0.5, part.end.y - 0.5) * cell_m - Vector2.ONE * SEAM_M
	# The top, in a few pieces, so the lee of a wall and a worn middle can show.
	var steps := Vector2i(maxi(2, roundi(part.size.x * 6.0)), maxi(2, roundi(part.size.y * 6.0)))
	var a := from + Vector2.ONE * BEVEL_M
	var b := to - Vector2.ONE * BEVEL_M
	var worn: bool = bit % 4 == 0
	var spot := Vector2(float(bit % 7) / 7.0 * 0.5 + 0.25, float((bit >> 4) % 7) / 7.0 * 0.5 + 0.25)
	var points: Array[Vector3] = []
	var paints: Array[Color] = []
	for j: int in steps.y + 1:
		for i: int in steps.x + 1:
			var uv := Vector2(float(i) / steps.x, float(j) / steps.y)
			var flat: Vector2 = a + (b - a) * uv
			points.append(at + Vector3(flat.x, top, flat.y))
			var paint: Color = tint
			if worn:
				paint = paint.lightened(0.17 * (1.0 - smoothstep(0.08, 0.5, uv.distance_to(spot))))
			elif bit % 4 == 1:
				paint = paint.darkened(0.24 * (1.0 - smoothstep(0.05, 0.38, uv.distance_to(spot))))
			paints.append(paint.darkened(_lee(grid, cell, flat.x / cell_m, flat.y / cell_m)))
	var wide: int = steps.x + 1
	for j: int in steps.y:
		for i: int in steps.x:
			var k: int = j * wide + i
			sheet.tri(points[k], points[k + 1], points[k + wide + 1], Vector3.UP, Vector3.UP, Vector3.UP, paints[k], paints[k + 1], paints[k + wide + 1])
			sheet.tri(points[k], points[k + wide + 1], points[k + wide], Vector3.UP, Vector3.UP, Vector3.UP, paints[k], paints[k + wide + 1], paints[k + wide])
	var inner: Array[Vector2] = [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	var outer: Array[Vector2] = [from, Vector2(to.x, from.y), to, Vector2(from.x, to.y)]
	var ways: Array[Vector3] = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	for i: int in 4:
		var next: int = (i + 1) % 4
		# The edges away from the camera catch what light there is, the near ones fall dark.
		var edge: Color = tint.lightened(0.16) if i == 0 or i == 3 else tint.darkened(0.30)
		sheet.quad(at + Vector3(inner[i].x, top, inner[i].y), at + Vector3(inner[next].x, top, inner[next].y), at + Vector3(outer[next].x, top - 0.06, outer[next].y),
				at + Vector3(outer[i].x, top - 0.06, outer[i].y), (Vector3.UP + ways[i]).normalized(), edge)
	if minf(b.x - a.x, b.y - a.y) > 0.7:
		for corner: Vector2 in inner:
			var in_to: Vector2 = ((a + b) * 0.5 - corner).sign() * 0.15 + corner
			_bolt(sheet, at + Vector3(in_to.x, top, in_to.y), 0.062, bolt)


static func _bolt(sheet: Sheet, at: Vector3, wide: float, tint: Color) -> void:
	var up: Vector3 = at + Vector3.UP * 0.018
	for i: int in 6:
		var a := Vector3(cos(TAU * i / 6.0), 0.0, sin(TAU * i / 6.0))
		var b := Vector3(cos(TAU * (i + 1) / 6.0), 0.0, sin(TAU * (i + 1) / 6.0))
		sheet.tri(up, up + a * wide * 0.7, up + b * wide * 0.7, Vector3.UP, Vector3.UP, Vector3.UP, tint, tint, tint)
		sheet.quad(up + a * wide * 0.7, up + b * wide * 0.7, at + b * wide, at + a * wide, (a + b + Vector3.UP).normalized(), tint.darkened(0.45))


static func _bar(sheet: Sheet, at: Vector3, size: Vector3, tint: Color) -> void:
	var h: Vector3 = size * 0.5
	sheet.quad(at + Vector3(-h.x, h.y, -h.z), at + Vector3(h.x, h.y, -h.z), at + Vector3(h.x, h.y, h.z), at + Vector3(-h.x, h.y, h.z), Vector3.UP, tint)
	sheet.quad(at + Vector3(h.x, h.y, -h.z), at + Vector3(h.x, h.y, h.z), at + Vector3(h.x, -h.y, h.z), at + Vector3(h.x, -h.y, -h.z), Vector3.RIGHT, tint.darkened(0.4))
	sheet.quad(at + Vector3(-h.x, h.y, h.z), at + Vector3(h.x, h.y, h.z), at + Vector3(h.x, -h.y, h.z), at + Vector3(-h.x, -h.y, h.z), Vector3.BACK, tint.darkened(0.4))


## Short raised dashes, one way and the other, for grip.
static func _tread(sheet: Sheet, at: Vector3, cell_m: float, tint: Color) -> void:
	for j: int in 5:
		for i: int in 5:
			var way: float = PI * 0.25 if (i + j) % 2 == 0 else -PI * 0.25
			var along := Vector3(cos(way), 0.0, sin(way)) * 0.13
			var side := Vector3(-sin(way), 0.0, cos(way)) * 0.028
			var to: Vector3 = at + Vector3((i - 2) * 0.17 * cell_m, 0.008, (j - 2) * 0.17 * cell_m)
			sheet.quad(to - along, to + side, to + along, to - side, Vector3.UP, tint)


static func _wall(sheet: Sheet, grid: PackedStringArray, cell: Vector2i, at: Vector3, cell_m: float, high: float, tall: bool, colours: Dictionary) -> void:
	var half: float = cell_m * 0.5
	var paints: Dictionary = { Paint.FOOT: colours["foot"], Paint.FACE: colours["wall"], Paint.TRIM: colours["trim"], Paint.CAP: (colours["wall"] as Color).lightened(0.12) }
	var ways: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	var bare: Array[bool] = []
	for way: Vector2i in ways:
		var beside: Vector2i = cell + way
		bare.append(not _solid(grid, beside) or (tall and beside.y >= grid.size() - 1))
	# The outline as [point, the way out] pairs; corners between two bare sides are rounded.
	var line: Array[Array] = []
	for s: int in 4:
		var next: int = (s + 1) % 4
		var way := Vector2(ways[s])
		var turn := Vector2(ways[next])
		var corner: Vector2 = (way + turn) * half
		if bare[s] and bare[next]:
			var middle: Vector2 = corner - (way + turn) * CORNER_M
			for i: int in CORNER_STEPS + 1:
				var out: Vector2 = way.rotated(PI * 0.5 * i / CORNER_STEPS)
				line.append([middle + out * CORNER_M, out, out, true])
		else:
			line.append([corner, way if bare[s] else Vector2.ZERO, turn if bare[next] else Vector2.ZERO, bare[s] or bare[next]])
	var cap: Color = colours["cap"]
	var top: Array[Vector3] = []
	for i: int in line.size():
		var here: Array = line[i]
		var next: Array = line[(i + 1) % line.size()]
		var out_a: Vector2 = here[2]
		var out_b: Vector2 = next[1]
		var inward: Vector2 = here[1] + here[2] if here[1] != here[2] else here[1]
		top.append(at + Vector3(here[0].x - 0.09 * inward.x, high, here[0].y - 0.09 * inward.y))
		if out_a == Vector2.ZERO or out_b == Vector2.ZERO:
			continue
		for r: int in FACE.size() - 1:
			var low: Array = FACE[r]
			var up: Array = FACE[r + 1]
			var low_y: float = _height(low[1], high, r > 3)
			var up_y: float = _height(up[1], high, r + 1 > 3)
			if absf(low_y - up_y) < 0.001 and low[0] == up[0]:
				continue
			var tint_a: Color = paints[low[2]] if low[2] == up[2] or int(up[2]) != Paint.TRIM else paints[Paint.TRIM]
			var tint_b: Color = paints[up[2]]
			if int(low[2]) == Paint.FACE and int(up[2]) == Paint.FACE:
				tint_a = tint_a.darkened(0.30)  # darker toward the foot
			var tilt: float = float(low[0]) - float(up[0])
			var rise: float = maxf(up_y - low_y, 0.001)
			var na := Vector3(out_a.x * rise, tilt, out_a.y * rise).normalized()
			var nb := Vector3(out_b.x * rise, tilt, out_b.y * rise).normalized()
			var a := at + Vector3(here[0].x + out_a.x * low[0], low_y, here[0].y + out_a.y * low[0])
			var b := at + Vector3(next[0].x + out_b.x * low[0], low_y, next[0].y + out_b.y * low[0])
			var c := at + Vector3(next[0].x + out_b.x * up[0], up_y, next[0].y + out_b.y * up[0])
			var d := at + Vector3(here[0].x + out_a.x * up[0], up_y, here[0].y + out_a.y * up[0])
			sheet.tri(a, b, c, na, nb, nb, tint_a, tint_a, tint_b)
			sheet.tri(a, c, d, na, nb, na, tint_a, tint_b, tint_b)
	var peak: Vector3 = at + Vector3.UP * high
	for i: int in top.size():
		sheet.tri(peak, top[i], top[(i + 1) % top.size()], Vector3.UP, Vector3.UP, Vector3.UP, cap, cap, cap)
	_plate(sheet, grid, cell, at, cell_m, Rect2(0.13, 0.13, 0.74, 0.74), high + 0.05, cap.lightened(0.07), colours["bolt"], MoonLook.hash_int(cell.x, cell.y, 5) * 4 + 3)
	# A strengthening rib in the middle of every straight bare side.
	for s: int in 4:
		if bare[s]:
			_rib(sheet, at, Vector3(ways[s].x, 0.0, ways[s].y), half, high, colours)


static func _height(mark: float, high: float, from_top: bool) -> float:
	return high + mark if from_top else minf(mark, high)


static func _rib(sheet: Sheet, at: Vector3, out: Vector3, half: float, high: float, colours: Dictionary) -> void:
	var side: Vector3 = out.cross(Vector3.UP)
	var tint: Color = (colours["wall"] as Color).lightened(0.10)
	var foot: Vector3 = at + out * half
	var low: float = 0.28
	var top: float = high - 0.32
	if top < low + 0.2:
		return
	for t: float in [-1.0, 1.0]:
		sheet.quad(foot + side * 0.20 * t + Vector3.UP * low, foot + side * 0.20 * t + Vector3.UP * top, foot + side * 0.13 * t + out * 0.07 + Vector3.UP * top,
				foot + side * 0.13 * t + out * 0.07 + Vector3.UP * low, (side * t + out).normalized(), tint)
	sheet.quad(foot + side * 0.13 + out * 0.07 + Vector3.UP * low, foot + side * 0.13 + out * 0.07 + Vector3.UP * top, foot - side * 0.13 + out * 0.07 + Vector3.UP * top,
			foot - side * 0.13 + out * 0.07 + Vector3.UP * low, out, tint)
