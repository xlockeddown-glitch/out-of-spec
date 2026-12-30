class_name PitStones
extends RefCounted
## The broken rock round the Lower Gallery's pit (slice 931): uneven boulders shouldered together along its rim, drawn
## into CrawlGround's own mesh, so they have the cave rock's facets and light. Looks only: the pit's boxes stay as they are.
## No stone leaves the pit's own cells, so nobody walks into one.

const SIDES: int = 7
## Of the lower course, which is mostly in shade.
const LOW_SIDES: int = 5
## Shapes of each course. Every stone is stretched, tilted and tinted its own way, so none is seen twice.
const CUTS: int = 6
## A stone stops this far inside its cell, m.
const INSIDE_M: float = 0.985
## How far the stones go down into the pit, and how far their feet draw back under the bank there, m.
const SUNK_M: float = 0.34
const TUCK_M: float = 0.12
## [how high, how wide] of each ring over the foot, as parts of the stone's own size.
const RINGS: Array[Vector2] = [Vector2(0.42, 1.0), Vector2(0.82, 0.8), Vector2(1.0, 0.4)]

var _verts: PackedVector3Array
var _normals: PackedVector3Array
var _tints: PackedColorArray
var _index: PackedInt32Array
var _rng := RandomNumberGenerator.new()
var _area: WalkArea
# The box the stones of the side being laid stay in.
var _from: Vector3
var _to: Vector3
var _cuts: Array[Dictionary] = []
var _low_cuts: Array[Dictionary] = []


## Adds the stones of every pit side to a mesh's arrays.
static func lay(area: WalkArea, verts: PackedVector3Array, normals: PackedVector3Array, tints: PackedColorArray, index: PackedInt32Array) -> void:
	var maker := PitStones.new()
	maker._area = area
	maker._verts = verts
	maker._normals = normals
	maker._tints = tints
	maker._index = index
	maker._rng.seed = 932
	for i: int in CUTS:
		maker._cuts.append(maker._cut(SIDES))
		maker._low_cuts.append(maker._cut(LOW_SIDES))
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if not maker._pit(cell):
				continue
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if not maker._pit(cell + side):
					maker._side(cell, side)


func _pit(cell: Vector2i) -> bool:
	return _area.char_at(cell) == WalkArea.LEDGE


# One side of one cell. Each corner and each seam gets one stone of its own across it, so no line runs through the rim.
func _side(cell: Vector2i, side: Vector2i) -> void:
	var at: Vector3 = _area.cell_to_world(cell)
	var out := Vector3(side.x, 0, side.y)
	var ends: Array[float] = [0.0, 0.0]
	_from = at - Vector3(2, 5, 2)
	_to = at + Vector3(2, 5, 2)
	_wall_off(at, side)
	for step: Vector2i in [Vector2i(side.y, -side.x), Vector2i(-side.y, side.x)]:
		if not _pit(cell + step):
			_wall_off(at, step)
	for way: int in 2:
		var step := Vector2i(-side.y, side.x) * (way * 2 - 1)
		var along := Vector3(step.x, 0, step.y)
		if not _pit(cell + step):  # An outer corner of the pit.
			ends[way] = 0.56
			if way == 1:
				_stone(at + (out + along) * 0.75, (out + along).normalized(), Vector2(0.30, 0.25), _rng.randf_range(0.24, 0.31))
		elif not _pit(cell + step + side):  # The rim runs straight on into the next cell.
			ends[way] = 0.80
			if way == 1:
				_stone(at + out * 0.80 + along, out, Vector2(0.23, 0.18), _rng.randf_range(0.17, 0.24))
		else:  # The bank's own corner stands into the pit here.
			ends[way] = 0.92
			if side.x != 0:
				_stone(at + out * 0.83 + along * 1.17, (out - along).normalized(), Vector2(0.27, 0.24), _rng.randf_range(0.25, 0.30), 0.0, true)
	var across := Vector3(-side.y, 0, side.x)
	var wide: Array[float] = []
	var sum: float = 0.0
	var span: float = ends[0] + ends[1]
	while sum < span:
		wide.append(_rng.randf_range(0.24, 0.33) if wide.size() % 2 == 0 else _rng.randf_range(0.14, 0.21))
		sum += wide[-1] * 1.7
	var u: float = -ends[0]
	for half: float in wide:
		half *= span / sum
		var deep: float = clampf(half * _rng.randf_range(0.72, 1.0), 0.14, 0.24)
		_stone(at + out * (1.0 - deep * _rng.randf_range(0.95, 1.35)) + across * (u + half * 0.85), out, Vector2(half * 1.12, deep),
				lerpf(0.15, 0.31, clampf((half - 0.12) / 0.2, 0.0, 1.0)) + _rng.randf_range(-0.02, 0.03))
		u += half * 1.7
	# A lower, broken course under them, down the pit's wall.
	u = -ends[0] - 0.1
	while u < ends[1] + 0.1:
		var half: float = _rng.randf_range(0.13, 0.27)
		_stone(at + out * _rng.randf_range(0.63, 0.72) + across * (u + half * 0.8), out, Vector2(half * 1.1, _rng.randf_range(0.14, 0.19)), _rng.randf_range(-0.12, 0.05), 0.12)
		u += half * 1.6


func _wall_off(at: Vector3, side: Vector2i) -> void:
	for axis: int in [0, 2]:
		var way: int = side.x if axis == 0 else side.y
		if way > 0:
			_to[axis] = at[axis] + INSIDE_M
		elif way < 0:
			_from[axis] = at[axis] - INSIDE_M


# A lumpy boulder: `size` is half its width along the rim and half its depth, `out` the way to the bank.
func _stone(at: Vector3, out: Vector3, size: Vector2, high: float, dark: float = 0.0, bend: bool = false) -> void:
	var low: bool = dark > 0.0
	var cut: Dictionary = (_low_cuts if low else _cuts)[_rng.randi() % CUTS]
	var sides: int = LOW_SIDES if low else SIDES
	var first: int = _verts.size()
	var across := out.cross(Vector3.UP)
	var foot: float = -SUNK_M if low else 0.0
	var set_down := Transform3D(Basis(across * size.x, Vector3.UP * (high - foot), out * size.y), at + Vector3.UP * foot)
	set_down.basis.y += across * _rng.randf_range(-0.05, 0.05)
	var points: PackedVector3Array = set_down * (cut.points as PackedVector3Array)
	for i: int in sides:
		points[i].y = -SUNK_M - (0.4 * dark * _rng.randf_range(1.0, 3.0) if low else 0.0)
		points[i] += out * TUCK_M
	for i: int in points.size() - 1:
		points[i] = _held(points[i]) if bend else points[i].clamp(_from, _to)
	_verts.append_array(points)
	_normals.append_array(Transform3D(Basis(across, Vector3.UP, out)) * (cut.normals as PackedVector3Array))
	var tint: Color = Color(_area.look["wall"]).lightened(_rng.randf_range(0.10, 0.27)).lerp(Color(_area.look["floor"]), _rng.randf_range(0.0, 0.13)).darkened(dark)
	var shade := PackedColorArray()
	shade.resize(sides)
	for one: Color in [tint.darkened(0.6), tint.darkened(0.22), tint, tint.lightened(0.05)]:
		shade.fill(one)
		_tints.append_array(shade)
	_tints.append(tint.lightened(0.07))
	for corner: int in cut.index as PackedInt32Array:
		_index.append(first + corner)


# One boulder's shape, 1 m high and 1 m from its middle to its sides: x along the rim, z to the bank.
func _cut(sides: int) -> Dictionary:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	var turn: float = _rng.randf_range(0.0, TAU)
	var uneven: Array[float] = []
	for i: int in sides:
		uneven.append(_rng.randf_range(0.86, 1.1))
	for ring: int in RINGS.size() + 1:
		var shape: Vector2 = Vector2(0.0, 0.92) if ring == 0 else RINGS[ring - 1]
		for i: int in sides:
			var angle: float = turn + TAU * (i + 0.25 * (ring % 2)) / sides
			var way := Vector3(cos(angle), 0, sin(angle))
			points.append(way * shape.y * uneven[i] * _rng.randf_range(0.93, 1.05) + Vector3.UP * shape.x * _rng.randf_range(0.9, 1.0))
			normals.append((way * (1.2 - shape.x) + Vector3.UP * (0.15 + shape.x)).normalized())
	points.append(Vector3.UP * 1.03)
	normals.append(Vector3.UP)
	for ring: int in RINGS.size():
		for i: int in sides:
			var a: int = ring * sides + i
			var b: int = ring * sides + (i + 1) % sides
			# The back of a low stone is inside the bank, where nobody sees it.
			if sides == LOW_SIDES and (points[a].z + points[b].z) / 2.0 > 0.6:
				continue
			index.append_array([a, a + sides, b, b, a + sides, b + sides])
	var top: int = RINGS.size() * sides
	for i: int in sides:
		index.append_array([top + i, top + sides, top + (i + 1) % sides])
	return {"points": points, "normals": normals, "index": index}


# `p` moved back into the pit's cells by the shortest way: for the stone round a bend, which no one box holds.
func _held(p: Vector3) -> Vector3:
	var best := p
	var least: float = INF
	var here: Vector2i = _area.world_to_cell(p)
	var from: Vector3 = p - _area.cell_to_world(here)
	if absf(from.x) <= INSIDE_M and absf(from.z) <= INSIDE_M and _pit(here):
		return p
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell := here + Vector2i(x, y)
			if not _pit(cell):
				continue
			var middle: Vector3 = _area.cell_to_world(cell)
			var off := p - middle
			for axis: int in [0, 2]:
				var toward := Vector2i(signi(roundi(signf(off.x))), 0) if axis == 0 else Vector2i(0, signi(roundi(signf(off.z))))
				if not _pit(cell + toward):
					off[axis] = clampf(off[axis], -INSIDE_M, INSIDE_M)
				else:
					off[axis] = clampf(off[axis], -1.0, 1.0)
			var held := Vector3(middle.x + off.x, p.y, middle.z + off.z)
			if held.distance_squared_to(p) < least:
				least = held.distance_squared_to(p)
				best = held
	return best
