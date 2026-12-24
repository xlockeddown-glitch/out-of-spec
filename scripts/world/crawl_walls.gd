class_name CrawlWalls
extends RefCounted
## The walls of the crawls that people built, as one mesh: rounded hull panels in the colony ruin, ducts with flanges
## and rock grown over them in the vent maze. Drawn only: WalkAreaScene builds the bodies. A piece is drawn once
## for each way its cell can lie among its neighbors, then stamped, so a big maze still opens fast.
##
## A cell's top is a field over how far a point is from the nearest open side: that rounds straight eaves, outer
## corners and inner corners alike, and two neighbors always meet.

## Nothing is drawn higher than the wall's own top; the skin lies this far under it, and the ribs reach it, m.
const LIFT_M: float = 0.045
## How far the eaves are rounded, m.
const ROUND_M: Dictionary[String, float] = {"ruin": 0.22, "duct": 0.34, "rock": 0.34, "fan": 0.2}
const ARC: Array[float] = [0.0, 0.52, 1.05, PI / 2.0]
## A foot starts a little under the floor, m.
const UNDER_M: float = 0.05
## Rows of a side that a band over it leaves out, m.
const SMALL_ROWS: Array[float] = [0.1, 0.18]
## West and north sides are never seen: the camera does not turn. They stay closed, for the shadows, but plain.
const SIDE: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const CORNER: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
const KINDS: Array[String] = ["ruin", "duct", "rock"]
const BANDS: Array[String] = ["seam", "rib", "flange", "hoop"]
## How a fitting drawn to face +Z is turned: to lie on a top, to face east, and to hang askew.
const UPWARD := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
const EASTWARD := Basis(Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0))
const STANDING := Basis(Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0))
static var BENT: Basis = Basis(Vector3.BACK, -0.1) * Basis(Vector3.RIGHT, -0.32)
const LEFT: int = 0
const RIGHT: int = 1
const UP: int = 2
const DOWN: int = 3

const HULL := Color("a3957f")
const HULL_PALE := Color("bcae94")
const STEP := Color("d3c8b2")
const HULL_KICK := Color("6d5a50")
const RUST := Color("a8603f")
const TEAL := Color("4f7f7a")
const INSIDE := Color("2c2526")
const PIPE := Color("8f7448")
const SAND := Color("8f7a6b")
const DUCT := Color("8a9ea3")
const DUCT_PALE := Color("b3c0bf")
const DUCT_FOOT := Color("4a5259")
## How far the foot of a duct stands in, m.
const DUCT_FOOT_IN: float = -0.09
const FLANGE := Color("b98a4c")
## No alpha: crawl_wall.gdshader draws rock there.
const ROCK := Color("84656a00")
const ROCK_PALE := Color("a0807f00")

## By a number for a cell or a band, by a name for a fitting.
static var _pieces: Dictionary = {}
static var _skins: Dictionary[String, ShaderMaterial] = {}

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _tints := PackedColorArray()
var _index := PackedInt32Array()
var _tops := PackedFloat32Array()  # Of every cell, with an empty one all around.
var _wide: int
var _vent: bool


static func is_vent(area: WalkArea) -> bool:
	return area.id == VentMaze.ID


static func skin(vent: bool) -> ShaderMaterial:
	var key: String = "vent" if vent else "ruin"
	if not _skins.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://assets/shaders/crawl_wall.gdshader") as Shader
		made.set_shader_parameter("dust", Color("8f6a5c") if key == "vent" else Color("9a6648"))
		made.set_shader_parameter("dusty", 0.35 if key == "vent" else 0.6)
		_skins[key] = made
	return _skins[key]


## The stairs between the ruin's floors. They climb away from the camera, so the steps show.
static func stairs(parent: Node3D, at: Vector3) -> void:
	_show(parent, "RuinStairs", false, at, _draw_stairs)


## A fan that fills the duct: a housing with a ringed mouth on top, and pale blades in it. `parent` is the middle of its
## body.
static func fan(parent: Node3D) -> void:
	_show(parent, "Fan", true, Vector3.DOWN * WalkArea.WALL_H_M / 2.0, _draw_fan)


static func _show(parent: Node3D, called: String, vent: bool, at: Vector3, draw: Callable) -> void:
	var all := CrawlWalls.new()
	draw.call(all)
	var out := MeshInstance3D.new()
	out.name = called
	out.mesh = all._mesh()
	out.material_override = skin(vent)
	out.position = at
	parent.add_child(out)


static func _draw_stairs(w: CrawlWalls) -> void:
	for step: int in 4:
		var top: float = 0.16 + step * 0.19
		var at_z: float = 0.4 - step * 0.4
		_draw_plate(w, Vector2(0.76, top / 2.0 + 0.02), 0.42, 0.03, HULL_KICK, Transform3D(Basis.IDENTITY, Vector3(0.0, top / 2.0 - 0.04, at_z)))
		_draw_plate(w, Vector2(0.78, 0.22), 0.05, 0.06, STEP, Transform3D(UPWARD, Vector3(0.0, top - 0.03, at_z + 0.22)))
	for side: float in [-0.83, 0.83]:
		w._add_turned(_fitting(&"rail_post"), Transform3D(STANDING, Vector3(side, 0.2, 0.74)))
		w._add_turned(_fitting(&"rail_tall"), Transform3D(STANDING, Vector3(side, 0.49, -0.74)))
		var up := Vector3(0.0, 0.6, -1.52).normalized()
		w._add_turned(_fitting(&"rail"), Transform3D(Basis(up, Vector3.RIGHT.cross(up), Vector3.RIGHT), Vector3(side, 0.68, 0.0)))


static func _draw_fan(w: CrawlWalls) -> void:
	var top: float = WalkArea.WALL_H_M - 0.05
	_draw_cell(w, "fan", top, [0.0, 0.0, 0.0, 0.0], [false, false, false, false], false, [false, false, false, false], [false, false, false, false])
	var mouth := Vector3.UP * (top - LIFT_M)
	_draw_plate(w, Vector2(0.78, 0.78), 0.004, 0.775, VentLook.BOWL, Transform3D(UPWARD, mouth))
	var first: int = w._verts.size()
	for i: int in 19:
		var out := Vector3(cos(TAU * i / 18.0), 0.0, sin(TAU * i / 18.0))
		for k: int in 4:
			var turn: float = PI * k / 3.0
			w._point(mouth + out * (0.78 + 0.08 * cos(turn)) + Vector3.UP * 0.085 * sin(turn), out * cos(turn) + Vector3.UP * sin(turn), FLANGE)
	w._net(first, 4, 19)
	for i: int in 5:
		var arm := Transform3D(Basis(Vector3.UP, i * TAU / 5.0), mouth + Vector3.UP * 0.05)
		_draw_plate(w, Vector2(0.16, 0.29), 0.02, 0.13, VentLook.BLADE, arm * Transform3D(Basis(Vector3.BACK, 0.16) * UPWARD, Vector3(0.0, 0.0, 0.42)))
	_draw_plate(w, Vector2(0.17, 0.17), 0.09, 0.165, FLANGE, Transform3D(UPWARD, mouth))
	for x: float in [-0.5, 0.5]:
		_draw_plate(w, Vector2(0.07, 0.5), 0.045, 0.06, FLANGE, Transform3D(Basis.IDENTITY, Vector3(x, 0.66, 1.0)))
		_draw_plate(w, Vector2(0.07, 0.5), 0.045, 0.06, FLANGE, Transform3D(EASTWARD, Vector3(1.0, 0.66, x)))


## The whole mesh. `tops` is CrawlGround's height of each cell, 0 where no wall is drawn.
static func build(area: WalkArea, tops: PackedFloat32Array) -> ArrayMesh:
	var all := CrawlWalls.new()
	all._wide = area.width() + 2
	all._vent = is_vent(area)
	# An empty cell all around, so that every wall has eight neighbors.
	all._tops.resize(all._wide * (area.height() + 2))
	for y: int in area.height():
		for x: int in area.width():
			all._tops[(y + 1) * all._wide + x + 1] = tops[y * area.width() + x]
	for y: int in area.height():
		for x: int in area.width():
			if tops[y * area.width() + x] > 0.0:
				all._stamp(Vector2i(x, y), area.cell_to_world(Vector2i(x, y)))
	return all._mesh()


## What a cell looks like never depends on the order the cells are drawn in.
static func _pick(cell: Vector2i, salt: int, of: int) -> int:
	var mixed: int = cell.x * 73856093 ^ cell.y * 19349663 ^ salt * 83492791
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7fffffff
	return (mixed ^ (mixed >> 16)) % of


## True where rock has grown over the ducts: a few cells together.
static func is_grown(cell: Vector2i) -> bool:
	return sin(cell.x * 1.1 + 0.6) * cos(cell.y * 0.9 - 0.4) + 0.35 * sin(cell.x * 0.37 + cell.y * 0.71) > 0.42


## How low a wall of height `top` is open to next to a cell of height `next`: -1 where the walls join.
static func _open_to(top: float, next: float) -> float:
	return next if next < top else -1.0


## One digit for how low a side is open to: joined, to the floor, or to a lower wall.
static func _digit(open: float) -> int:
	return 0 if open < 0.0 else 1 if open == 0.0 else 2


func _stamp(cell: Vector2i, at: Vector3) -> void:
	var here: int = (cell.y + 1) * _wide + cell.x + 1
	var top: float = _tops[here]
	var grown: bool = _vent and is_grown(cell)
	var open: Array[float] = [_open_to(top, _tops[here - 1]), _open_to(top, _tops[here + 1]), _open_to(top, _tops[here - _wide]), _open_to(top, _tops[here + _wide])]
	var holed: bool = not _vent and _pick(cell, 1, 9) == 0
	# The number of the shape: what it is, how high, what is open on each side, and each corner between two joined sides.
	var shape: int = (2 if grown else 1 if _vent else 0) + (4 if holed else 0) + (8 if top > 1.0 else 0)
	shape += (_digit(open[0]) + 3 * _digit(open[1]) + 9 * _digit(open[2]) + 27 * _digit(open[3])) * 16
	if open[0] < 0.0:
		shape += (2048 if open[2] < 0.0 and _tops[here - _wide - 1] < top else 0) + (8192 if open[3] < 0.0 and _tops[here + _wide - 1] < top else 0)
	if open[1] < 0.0:
		shape += (4096 if open[2] < 0.0 and _tops[here - _wide + 1] < top else 0) + (16384 if open[3] < 0.0 and _tops[here + _wide + 1] < top else 0)
	if grown:
		for side: int in 4:
			shape += 32768 << side if is_grown(cell + SIDE[side]) else 0
			var corner := Vector2i(CORNER[side])
			for next: Vector2i in [Vector2i(corner.x, 0), Vector2i(0, corner.y), corner]:
				if _tops[here + next.y * _wide + next.x] > 0.0 and not is_grown(cell + next):
					shape |= 524288 << side
	if not _pieces.has(shape):
		var notch: Array[bool] = [shape & 2048 != 0, shape & 4096 != 0, shape & 8192 != 0, shape & 16384 != 0]
		var beside: Array[bool] = [shape & 32768 != 0, shape & 65536 != 0, shape & 131072 != 0, shape & 262144 != 0]
		var plain: Array[bool] = [shape & 524288 != 0, shape & 1048576 != 0, shape & 2097152 != 0, shape & 4194304 != 0]
		_keep(shape, _draw_cell.bind(KINDS[shape & 3], top, open, notch, holed, beside, plain))
	_add(_pieces[shape], at)
	if open[RIGHT] < 0.0 and _tops[here + 1] == top and not (grown and is_grown(cell + Vector2i.RIGHT)):
		_band("flange" if _vent else "rib" if _pick(cell, 3, 3) == 0 else "seam", RIGHT, top, _open_to(top, minf(_tops[here - _wide], _tops[here - _wide + 1])), _open_to(top, minf(_tops[here + _wide], _tops[here + _wide + 1])), 1.0, at)
	if open[DOWN] < 0.0 and _tops[here + _wide] == top and not (grown and is_grown(cell + Vector2i.DOWN)):
		_band("flange" if _vent else "rib" if _pick(cell, 5, 3) == 0 else "seam", DOWN, top, _open_to(top, minf(_tops[here - 1], _tops[here + _wide - 1])), _open_to(top, minf(_tops[here + 1], _tops[here + _wide + 1])), 1.0, at)
	if not _vent:
		_dress_ruin(cell, at, top, open, holed)
	elif not grown:
		_dress_duct(cell, at, top, open)


## A strip over a joint, or over the middle of a cell. `low` and `high` say how low the wall is open to at its ends.
func _band(look: String, side: int, top: float, low: float, high: float, along: float, at: Vector3) -> void:
	var shape: int = -1 - (BANDS.find(look) + (4 if side == DOWN else 0) + (8 if top > 1.0 else 0) + 16 * _digit(low) + 48 * _digit(high))
	if not _pieces.has(shape):
		_keep(shape, _draw_band.bind(look, side, top, [low, high] as Array[float], along))
	_add(_pieces[shape], at)


## Draws a piece and keeps it: its points, normals, colors and indices.
static func _keep(key: Variant, draw: Callable) -> void:
	if _pieces.size() >= 400:
		_pieces.clear()
	var made := CrawlWalls.new()
	draw.call(made)
	_pieces[key] = [made._verts, made._normals, made._tints, made._index]


## A fitting by its name.
static func _fitting(name: StringName) -> Array:
	if not _pieces.has(name):
		_keep(name, _draw_fitting.bind(name))
	return _pieces[name]


func _add(piece: Array, at: Vector3) -> void:
	_index_from(piece[3])
	_verts.append_array(Transform3D(Basis.IDENTITY, at) * (piece[0] as PackedVector3Array))
	_normals.append_array(piece[1])
	_tints.append_array(piece[2])


func _add_turned(piece: Array, at: Transform3D) -> void:
	_index_from(piece[3])
	_verts.append_array(at * (piece[0] as PackedVector3Array))
	_normals.append_array(Transform3D(at.basis, Vector3.ZERO) * (piece[1] as PackedVector3Array))
	_tints.append_array(piece[2])


func _index_from(list: PackedInt32Array) -> void:
	var first: int = _verts.size()
	var next: int = _index.size()
	_index.resize(next + list.size())
	for i: int in list:
		_index[next] = i + first
		next += 1


func _mesh() -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _verts
	parts[Mesh.ARRAY_NORMAL] = _normals
	parts[Mesh.ARRAY_COLOR] = _tints
	parts[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


# --- Drawing ----------------------------------------------------------------------

func _point(at: Vector3, way: Vector3, tint: Color) -> void:
	_verts.append(at)
	_normals.append(way.normalized())
	_tints.append(tint)


func _triangle(a: int, b: int, c: int) -> void:
	var out: Vector3 = (_verts[b] - _verts[a]).cross(_verts[c] - _verts[a])
	if out.length_squared() < 0.0000000001:
		return
	_index.append(a)
	if out.dot(_normals[a] + _normals[b] + _normals[c]) < 0.0:
		_index.append(b)
		_index.append(c)
	else:
		_index.append(c)
		_index.append(b)


## Two triangles over four points of the lists, in order around, turned to face their normals.
func _quad(a: int, b: int, c: int, d: int) -> void:
	_triangle(a, b, c)
	_triangle(a, c, d)


## Triangles over a net of points already added, `wide` to a row, all turned the way its normals point. Where the net
## closes to a point there is only one triangle to draw.
func _net(first: int, wide: int, rows: int) -> void:
	var turned: float = 0.0
	for j: int in rows - 1:
		var a: int = first + j * wide + (wide - 1) / 2
		turned += (_verts[a + 1] - _verts[a]).cross(_verts[a + wide + 1] - _verts[a]).dot(_normals[a])
		turned += (_verts[a + wide + 1] - _verts[a]).cross(_verts[a + wide] - _verts[a]).dot(_normals[a])
	var right: int = 1 if turned < 0.0 else wide
	var left: int = wide if turned < 0.0 else 1
	for j: int in rows - 1:
		for a: int in range(first + j * wide, first + j * wide + wide - 1):
			var at: Vector3 = _verts[a]
			var across: Vector3 = _verts[a + wide + 1]
			if at.is_equal_approx(across):
				continue
			if not _verts[a + right].is_equal_approx(at) and not _verts[a + right].is_equal_approx(across):
				_index.append(a)
				_index.append(a + right)
				_index.append(a + wide + 1)
			if not _verts[a + left].is_equal_approx(at) and not _verts[a + left].is_equal_approx(across):
				_index.append(a)
				_index.append(a + wide + 1)
				_index.append(a + left)


## Where the net's lines run across a cell: close together only where an edge is rounded or a hole is cut. The far
## edges, which the camera never sees from the side, get one line fewer.
static func _lines(low: bool, high: bool, round_m: float, holed: bool, lumpy: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array([-1.0, 1.0])
	for k: int in range(1, 4):
		if low and k > 1:
			out.append(-1.0 + round_m * (1.0 - cos(ARC[k])))
		if high:
			out.append(1.0 - round_m * (1.0 - cos(ARC[k])))
	if holed:
		out.append_array([-0.62, -0.57, 0.57, 0.62])
	if lumpy:
		out.append(0.06)
	out.sort()
	return out


## One cell: its rounded top, and the sides that are open. `open` is how low each side of SIDE is open to (-1: joined),
## `notch` where only the corner between two joined sides is open. For rock, `beside` is the sides it goes on over, and
## `plain` the corners it shares with a bare duct.
static func _draw_cell(w: CrawlWalls, kind: String, top: float, open: Array[float], notch: Array[bool], holed: bool, beside: Array[bool], plain: Array[bool]) -> void:
	var round_m: float = ROUND_M[kind]
	var crown: float = top - LIFT_M
	var lumpy: bool = kind == "rock"
	var xs: PackedFloat32Array = _lines(open[0] >= 0.0 or notch[0] or notch[2], open[1] >= 0.0 or notch[1] or notch[3], round_m, holed, lumpy)
	var zs: PackedFloat32Array = _lines(open[2] >= 0.0 or notch[0] or notch[1], open[3] >= 0.0 or notch[2] or notch[3], round_m, holed, lumpy)
	var tint: Color = {"ruin": HULL, "duct": DUCT, "rock": ROCK, "fan": VentLook.HOUSING}[kind]
	var pale: Color = {"ruin": HULL.lightened(0.07), "duct": DUCT.lightened(0.08), "rock": ROCK_PALE, "fan": VentLook.HOUSING.lightened(0.08)}[kind]
	var sides: Array[int] = []
	var corners: Array[int] = []  # Where the edge turns, outward or inward.
	for k: int in 4:
		if open[k] >= 0.0:
			sides.append(k)
		if notch[k] or open[0 if CORNER[k].x < 0 else 1] == 0.0 and open[2 if CORNER[k].y < 0 else 3] == 0.0:
			corners.append(k)
	var edges: Array[Array] = [[], [], [], []]  # Points along each open side, the way out at each, and how free it is.
	var first: int = w._verts.size()
	for z: float in zs:
		for x: float in xs:
			var at := Vector3(x, crown, z)
			var way := Vector3.UP
			var near: float = round_m
			var out := Vector3.ZERO
			var gaps: Array[float] = [x + 1.0, 1.0 - x, z + 1.0, 1.0 - z]
			for side: int in sides:
				if gaps[side] < near:
					near = gaps[side]
					out = Vector3(SIDE[side].x, 0.0, SIDE[side].y)
			for k: int in corners:
				var a: int = 0 if CORNER[k].x < 0 else 1
				var b: int = 2 if CORNER[k].y < 0 else 3
				if gaps[a] >= round_m or gaps[b] >= round_m:
					continue
				if notch[k]:
					var off := Vector3(CORNER[k].x * gaps[a], 0.0, CORNER[k].y * gaps[b])
					if off.length() < near:
						near = off.length()
						out = off.normalized() if near > 0.001 else Vector3(CORNER[k].x, 0.0, CORNER[k].y).normalized()
				else:
					var q := Vector2(round_m - gaps[a], round_m - gaps[b])
					var far: float = maxf(q.x, q.y)
					q = q.normalized()
					near = round_m - far
					out = Vector3(CORNER[k].x * q.x, 0.0, CORNER[k].y * q.y)
					at.x = CORNER[k].x * (1.0 - round_m + q.x * far)
					at.z = CORNER[k].y * (1.0 - round_m + q.y * far)
			if near < round_m:
				var turn: float = acos(clampf(1.0 - near / round_m, -1.0, 1.0))
				at.y = crown - round_m + round_m * sin(turn)
				way = out * cos(turn) + Vector3.UP * sin(turn)
			var shade: Color = tint.lerp(pale, clampf(way.y, 0.0, 1.0))
			if holed and maxf(absf(x), absf(z)) < 0.6:
				at.y = crown - 0.24
				shade = INSIDE
			var free: float = 1.0  # 0 where the rock meets a bare duct and has to have its section, 1 away from it.
			if lumpy:
				var dip: float = 0.0
				for k: int in 4:
					if beside[k]:
						dip = maxf(dip, 0.17 * (1.0 - smoothstep(0.0, 0.62, gaps[k])))
					elif open[k] < 0.0:
						free = minf(free, smoothstep(0.0, 0.6, gaps[k]))
					if plain[k]:
						free = minf(free, smoothstep(0.0, 0.6, maxf(gaps[0 if CORNER[k].x < 0 else 1], gaps[2 if CORNER[k].y < 0 else 3])))
				dip *= free
				var inner: float = clampf(minf(minf(gaps[0], gaps[1]), minf(gaps[2], gaps[3])) * 2.0, 0.0, 1.0)
				var lump: float = 0.13 * inner * (0.5 + 0.5 * sin(x * 3.1 + 0.7) * cos(z * 2.7 + 2.0))
				at.y -= dip + lump
				way = (way + Vector3(cos(x * 3.1 + 0.7) * 0.16, 0.0, -sin(z * 2.7 + 2.0) * 0.16) * inner).normalized()
				shade = shade.darkened(dip * 1.6 + lump * 0.9)
			for side: int in sides:
				if gaps[side] < 0.0001:
					edges[side].append([at, out if near < round_m else Vector3(SIDE[side].x, 0.0, SIDE[side].y), free])
			w._point(at, way, shade)
	w._net(first, xs.size(), zs.size())
	for side: int in sides:
		var rows: Array = _side_rows(kind, crown - round_m, open[side], round_m)
		if side in [LEFT, UP]:
			rows = [rows[0], rows[-1]]
		first = w._verts.size()
		for j: int in rows.size():
			var row: Array = rows[j]
			# At a joint the rock's foot goes in as far as the duct's.
			var foot: float = DUCT_FOOT_IN if lumpy and j == 0 and open[side] == 0.0 else 0.0 if lumpy else row[1]
			for edge: Array in edges[side]:
				var at: Vector3 = edge[0]
				# The last row is the top's own edge, so that nothing gapes between them.
				w._point(Vector3(at.x, minf(row[0], at.y) if row != rows[-1] else at.y, at.z) + edge[1] * lerpf(foot, row[1], edge[2]), edge[1] + Vector3.UP * float(row[3]), row[2])
		w._net(first, edges[side].size(), rows.size())


## The rows of a side from the foot up: [height, how far it stands out, color, how far its light tilts up].
static func _side_rows(kind: String, eaves: float, low: float, round_m: float) -> Array:
	var tint: Color = {"ruin": HULL, "duct": DUCT, "rock": ROCK, "fan": VentLook.HOUSING}[kind]
	if low > 0.0:
		return [[low - round_m - 0.15, 0.0, tint, 0.0], [eaves, 0.0, tint, 0.0]]
	match kind:
		"ruin":
			return [[-UNDER_M, 0.05, HULL_KICK, 0.0], [0.13, 0.05, HULL_KICK, 0.3], [0.17, 0.0, HULL_KICK, 0.6], [0.18, 0.0, tint, 0.0], [eaves, 0.0, tint, 0.0]]
		"duct":
			return [[-UNDER_M, DUCT_FOOT_IN, DUCT_FOOT, -0.4], [0.1, -0.07, DUCT_FOOT, -0.7], [0.21, 0.0, tint, -0.2], [eaves, 0.0, tint, 0.0]]
		"fan":
			return [[-UNDER_M, 0.0, tint.darkened(0.3), 0.0], [eaves, 0.0, tint, 0.0]]
	return [[-UNDER_M, 0.13, ROCK.darkened(0.2), 0.3], [0.21, 0.07, ROCK, 0.35], [eaves, 0.0, ROCK, 0.1]]


## A strip that follows the wall's section over a joint: a dark seam, a raised rib, or a duct's flange. `ends` is how low
## the wall is open to at each end of the strip, -1 where another wall joins.
static func _draw_band(w: CrawlWalls, look: String, side: int, top: float, ends: Array[float], along: float) -> void:
	var kind: String = "duct" if look in ["flange", "hoop"] else "ruin"
	var round_m: float = ROUND_M[kind]
	var crown: float = top - LIFT_M
	var path: Array[Array] = []  # [across, height, way across, way up]
	for turn: int in 2:
		var hand: float = -1.0 if turn == 0 else 1.0
		var half: Array[Array] = []
		if ends[turn] < 0.0:
			half.append([hand, crown, 0.0, 1.0])
		else:
			for row: Array in _side_rows(kind, crown - round_m, ends[turn], round_m):
				if row[0] in SMALL_ROWS or turn == 0 and row[0] > 0.0 and row[0] < crown - round_m:
					continue
				half.append([hand * (1.0 + row[1]), row[0], hand, 0.0])
			for k: int in range(1, 4):
				half.append([hand * (1.0 - round_m * (1.0 - cos(ARC[k]))), crown - round_m + round_m * sin(ARC[k]), hand * cos(ARC[k]), sin(ARC[k])])
		if turn == 1:
			half.reverse()
		path.append_array(half)
	var tint: Color = {"seam": INSIDE, "rib": RUST, "flange": FLANGE, "hoop": DUCT_PALE}[look]
	var wide: float = {"seam": 0.028, "rib": 0.1, "flange": 0.12, "hoop": 0.055}[look]
	var lift: float = {"seam": 0.004, "rib": LIFT_M, "flange": LIFT_M, "hoop": 0.03}[look]
	var section: Array[Vector2] = [Vector2(-wide, 0.004), Vector2(wide, 0.004)]  # Along the wall, and out from it.
	if look != "seam":
		section = [Vector2(-wide, -0.01), Vector2(0.0, lift), Vector2(wide, -0.01)]
	var first: int = w._verts.size()
	for spot: Array in path:
		for k: int in section.size():
			var out := Vector2(spot[2], spot[3])
			var across: Vector2 = Vector2(spot[0], spot[1]) + out * section[k].y
			var lean: float = 0.0 if section.size() == 2 else k - 1.0
			var shade: Color = tint if section.size() == 2 or k == 1 else tint.darkened(0.35)
			if side == RIGHT:
				w._point(Vector3(along + section[k].x, across.y, across.x), Vector3(lean, out.y, out.x), shade)
			else:
				w._point(Vector3(across.x, across.y, along + section[k].x), Vector3(out.x, out.y, lean), shade)
	w._net(first, section.size(), path.size())


## A plate with round corners on a wall: `half` is half its size, `thick` how far it stands out. It lies in the
## piece's own X and Y, facing +Z.
static func _draw_plate(w: CrawlWalls, half: Vector2, thick: float, corner: float, tint: Color, at: Transform3D = Transform3D.IDENTITY) -> void:
	var rim: Array[Vector2] = []
	# A disc needs more points than the corners of a plate do.
	var steps: int = 3 if corner > half.x * 0.9 else 2
	for k: int in 4:
		var mid := Vector2([1, -1, -1, 1][k] * (half.x - corner), [1, 1, -1, -1][k] * (half.y - corner))
		for step: int in steps:
			rim.append(mid + Vector2.from_angle(k * PI / 2.0 + (step + 0.5) * PI / 2.0 / steps) * corner / cos(PI / 4.0 / steps))
	var first: int = w._verts.size()
	for ring: int in 2:
		for i: int in rim.size() + 1:
			var on: Vector2 = rim[i % rim.size()]
			var out: Vector2 = on.normalized()
			on -= out * (0.0 if ring == 0 else minf(0.035, corner))
			w._point(at * Vector3(on.x, on.y, -0.01 if ring == 0 else thick), at.basis * Vector3(out.x, out.y, 0.35 if ring == 0 else 1.6), tint.darkened(0.3) if ring == 0 else tint)
	w._net(first, rim.size() + 1, 2)
	var middle: int = w._verts.size()
	w._point(at * Vector3(0.0, 0.0, thick), at.basis.z, tint)
	for i: int in rim.size():
		w._triangle(first + rim.size() + 1 + i, first + rim.size() + 2 + i, middle)


## A dark slot of an inspection cover, facing +Z.
static func _draw_slot(w: CrawlWalls, up: float) -> void:
	var first: int = w._verts.size()
	for k: int in 4:
		w._point(Vector3([-0.32, 0.32, 0.32, -0.32][k], up + [-0.035, -0.035, 0.035, 0.035][k], LIFT_M), Vector3.BACK, INSIDE)
	w._quad(first, first + 1, first + 2, first + 3)


## A pipe along X with a collar at one end.
static func _draw_pipe(w: CrawlWalls, long: float, thick: float, tint: Color) -> void:
	var line: Array[Vector2] = [Vector2(-long, thick), Vector2(long - 0.22, thick), Vector2(long - 0.22, thick * 1.45), Vector2(long - 0.1, thick * 1.45), Vector2(long - 0.1, thick), Vector2(long, thick)]
	var first: int = w._verts.size()
	for spot: Vector2 in line:
		for i: int in 7:
			var out := Vector3(0.0, cos(TAU * i / 6.0), sin(TAU * i / 6.0))
			w._point(out * spot.y + Vector3.RIGHT * spot.x, out, tint if spot.y == thick else tint.lightened(0.2))
	w._net(first, 7, line.size())


## A soft mound pushed in against a wall: a quarter of an egg, facing +Z.
static func _draw_mound(w: CrawlWalls, size: Vector3, tint: Color, sides: int) -> void:
	var first: int = w._verts.size()
	for ring: int in 4:
		var up: float = [0.0, 0.5, 1.0, PI / 2.0][ring]
		for i: int in sides + 1:
			var turn: float = PI * i / sides
			var ragged: float = 1.0 + 0.12 * sin(turn * 5.0 + size.x * 9.0) * cos(up)
			var way := Vector3(cos(turn) * cos(up) * ragged, sin(up), sin(turn) * cos(up) * ragged)
			w._point(way * size, Vector3(way.x / size.x, way.y / size.y, way.z / size.z), tint.lightened(0.1 * sin(up)))
	w._net(first, sides + 1, 4)


## The frame of a side: +Z out of the wall, X along it, on the floor in the middle of the side.
## A piece lying on the top, turned to face up.
static func _draw_fitting(w: CrawlWalls, name: StringName) -> void:
	match name:
		&"panel":
			_draw_plate(w, Vector2(0.7, 0.7), LIFT_M, 0.16, HULL_PALE)
		&"teal_panel":
			_draw_plate(w, Vector2(0.7, 0.7), LIFT_M, 0.16, TEAL)
		&"port":
			_draw_plate(w, Vector2(0.42, 0.42), LIFT_M * 0.6, 0.415, RUST)
			_draw_plate(w, Vector2(0.3, 0.3), LIFT_M, 0.295, HULL_PALE)
		&"loose_panel":
			_draw_plate(w, Vector2(0.5, 0.3), 0.03, 0.1, HULL_PALE)
		&"low_panel", &"high_panel", &"low_gap", &"high_gap":
			var low: bool = name.begins_with("low")
			var half := Vector2(0.72, side_half(0.8 if low else 1.5))
			if name.ends_with("gap"):
				_draw_plate(w, half, 0.006, 0.1, INSIDE)
			else:
				_draw_plate(w, half, 0.035, 0.1, HULL_PALE)
		&"pipe":
			_draw_pipe(w, 0.64, 0.05, PIPE)
		&"thin_pipe":
			_draw_pipe(w, 0.64, 0.033, TEAL)
		&"foot_pipe":
			_draw_pipe(w, 1.0, 0.055, PIPE)
		&"rail_post":
			_draw_pipe(w, 0.21, 0.05, RUST)
		&"rail_tall":
			_draw_pipe(w, 0.5, 0.05, RUST)
		&"rail":
			_draw_pipe(w, 0.83, 0.05, RUST)
		&"drift":
			_draw_mound(w, Vector3(0.98, 0.15, 0.29), SAND, 7)
		&"stone":
			_draw_mound(w, Vector3(0.24, 0.26, 0.27), ROCK, 5)
		&"pale_stone":
			_draw_mound(w, Vector3(0.17, 0.15, 0.25), ROCK_PALE, 5)
		&"boulder":
			_draw_mound(w, Vector3(0.34, 0.34, 0.28), ROCK, 6)
		&"cover":
			# An inspection cover with its slots.
			_draw_plate(w, Vector2(0.5, 0.42), LIFT_M * 0.7, 0.12, DUCT_PALE)
			for k: int in 3:
				_draw_slot(w, -0.2 + 0.2 * k)


## Half the height of the flat part of a ruin wall's side.
static func side_half(top: float) -> float:
	return (top - LIFT_M - ROUND_M.ruin - 0.24) * 0.5


func _dress_ruin(cell: Vector2i, at: Vector3, top: float, open: Array[float], holed: bool) -> void:
	var on_top := Transform3D(UPWARD, at + Vector3.UP * (top - LIFT_M))
	if holed:
		# A panel is gone: pipes run in the dark, and the panel leans in its own hole, no higher than the wall.
		_add(_fitting(&"pipe"), on_top.origin + Vector3(0.0, -0.16, -0.32))
		_add(_fitting(&"thin_pipe"), on_top.origin + Vector3(0.0, -0.19, -0.1))
		_add_turned(_fitting(&"loose_panel"), Transform3D(Basis(Vector3.UP, 0.25) * UPWARD * Basis(Vector3.RIGHT, 0.3), on_top.origin + Vector3(0.08, -0.1, 0.24)))
	else:
		var look: int = _pick(cell, 4, 10)
		if look < 7:
			_add_turned(_fitting(&"panel" if look < 5 else &"teal_panel" if look == 5 else &"port"), on_top)
	for side: int in [RIGHT, DOWN]:
		if open[side] != 0.0:
			continue
		var turned: Basis = EASTWARD if side == RIGHT else Basis.IDENTITY
		var foot: Vector3 = at + turned.z + Vector3.DOWN * 0.01
		var middle: Vector3 = foot + Vector3.UP * (0.22 + side_half(top))
		var low: bool = top < 1.0
		var look: int = _pick(cell, 20 + side, 8)
		if look < 4:
			_add_turned(_fitting(&"low_panel" if low else &"high_panel"), Transform3D(turned, middle))
		elif look < 6:
			_add_turned(_fitting(&"low_gap" if low else &"high_gap"), Transform3D(turned, middle))
			if look == 4:
				_add_turned(_fitting(&"pipe"), Transform3D(turned, middle + Vector3.UP * 0.05 + turned.z * 0.03))
				_add_turned(_fitting(&"thin_pipe"), Transform3D(turned, middle + Vector3.DOWN * 0.07 + turned.z * 0.02))
			else:
				# A bent panel hangs over the dark behind it.
				_add_turned(_fitting(&"low_panel" if low else &"high_panel"), Transform3D(turned * BENT, middle + turned * Vector3(0.03, -0.02, 0.06)))
		match _pick(cell, 30 + side, 6):
			0, 1:
				_add_turned(_fitting(&"drift"), Transform3D(turned, foot))
				_add_turned(_fitting(&"pale_stone"), Transform3D(turned, foot - turned.x * 0.62))
			2:
				_add_turned(_fitting(&"stone"), Transform3D(turned, foot + turned.x * 0.45))
				_add_turned(_fitting(&"pale_stone"), Transform3D(turned, foot + turned.x * 0.12))
			3:
				_add_turned(_fitting(&"foot_pipe"), Transform3D(turned, foot + Vector3.UP * 0.11 + turned.z * 0.12))


func _dress_duct(cell: Vector2i, at: Vector3, top: float, open: Array[float]) -> void:
	var look: int = _pick(cell, 5, 5)
	if look == 0 and open[LEFT] < 0.0 and open[RIGHT] < 0.0 and open[UP] >= 0.0 and open[DOWN] >= 0.0:
		_band("hoop", RIGHT, top, open[UP], open[DOWN], 0.0, at)
	elif look == 0 and open[UP] < 0.0 and open[DOWN] < 0.0 and open[LEFT] >= 0.0 and open[RIGHT] >= 0.0:
		_band("hoop", DOWN, top, open[LEFT], open[RIGHT], 0.0, at)
	elif look < 4:
		_add_turned(_fitting(&"cover"), Transform3D(UPWARD, at + Vector3.UP * (top - LIFT_M)))
	for side: int in [RIGHT, DOWN]:
		if open[side] != 0.0:
			continue
		var by_rock: bool = is_grown(cell + Vector2i.LEFT) or is_grown(cell + Vector2i.RIGHT) or is_grown(cell + Vector2i.UP) or is_grown(cell + Vector2i.DOWN)
		if _pick(cell, 30 + side, 4 if by_rock else 10) > 1:
			continue
		var turned: Basis = EASTWARD if side == RIGHT else Basis.IDENTITY
		var foot: Vector3 = at + turned.z * 0.98 + Vector3.DOWN * 0.02
		if by_rock:
			_add_turned(_fitting(&"boulder"), Transform3D(turned, foot + turned.x * 0.5))
		_add_turned(_fitting(&"pale_stone"), Transform3D(turned, foot + turned.x * 0.08))
