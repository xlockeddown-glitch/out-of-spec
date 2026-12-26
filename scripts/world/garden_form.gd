extends RoundKit
## Sizes and colors are [PLACEHOLDER].

const P := preload("res://scripts/world/maybe_yard_props.gd")
const ICE := Color("#d3edf4")
const SAND := Color("#c99b74")
const IRON := Color("#395563")
const SOIL := Color("#614039")
const LOAM := Color("#80523e")
const LEAF := Color("#68aa63")
const STEM := Color("#368572")


# All these parts face one fixed orthographic camera and cast no shadows.
func visible_mesh() -> ArrayMesh:
	var points: PackedVector3Array = _points[MATTE]
	var out := RoundKit.new()
	for i: int in range(0, points.size(), 3):
		var normal := (points[i + 2] - points[i]).cross(points[i + 1] - points[i])
		if normal.dot(Vector3.ONE) <= 0:
			continue
		for j: int in range(i, i + 3):
			out._points[MATTE].append(points[j])
			out._normals[MATTE].append(_normals[MATTE][j])
			out._colors[MATTE].append(_colors[MATTE][j])
	return out.mesh()


func peg(low: float, high: float, length: float, tint: Color, at: Vector3, turn: Vector3 = Vector3.ZERO, sides: int = 8) -> void:
	can(low, high, length, tint, at, turn, sides, 0)


func plank(size: Vector3, tint: Color, at: Vector3, turn: Vector3, bend: float, soft: float = 0.035) -> void:
	var rows: Array[PackedVector3Array] = []
	for level: float in [-0.5, 0.5]:
		var y: float = level * size.y
		var row := _outline(size, bend, 0, y - level * soft)
		var cap := _outline(size, bend, soft, y)
		var center := _outline(size, bend, soft, y, true)
		for line: PackedVector3Array in ([center, cap, row] if level < 0 else [row, cap, center]):
			var corners := PackedVector3Array()
			for i: int in line.size():
				if line.size() == 12 or i % 5 % 2 == 0:
					corners.append(line[i])
			rows.append(corners)
	_put(rows, pose(at, turn))
	skin(rows, [tint])


func finish(parent: Node3D) -> void:
	var part := MeshInstance3D.new()
	part.name = "Solid"
	part.mesh = visible_mesh()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func rib(x: float) -> void:
	var path: Array[Vector3] = [Vector3(x, -0.1, 0), Vector3(x, 2.78, 0)]
	for j: int in 6:
		var angle: float = j * 0.28
		path.append(Vector3(x, 3.05 + 1.65 * sin(angle), 1.65 * (1 - cos(angle))))
	tube(path, 0.075, IRON, 5)
	peg(0.18, 0.12, 0.47, IRON, path[0], Vector3.ZERO, 8)
	peg(0.11, 0.11, 0.1, P.BRASS, Vector3(x, 0.34, 0), Vector3.ZERO, 8)


# A rolled lip droops over the lower pane.
func drift(bay: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 7:
		var x: float = bay * 2 - 1 + i / 3.0
		var drop: float = 0.13 * sin(x * 6 + 1) + 0.052 * cos(x * 12)
		var crest: float = 4.86 + 0.06 * sin(x * 3)
		var row := PackedVector3Array()
		for yz: Vector2 in [Vector2(4.08, 0.24), Vector2(3.92 + drop, 0.2),
				Vector2(3.89 + drop, 0.09), Vector2(4.02 + drop, 0.02), Vector2(4.42, 0.21),
				Vector2(crest, 0.83), Vector2(crest, 1.31 - drop), Vector2(4.74 + drop * 0.4, 1.43 - drop),
				Vector2(4.62 + drop * 0.35, 1.32 - drop), Vector2(4.46, 0.87)]:
			row.append(Vector3(x, yz.x, yz.y))
		rows.append(row)
	for side: int in [-1, 1]:
		var end := PackedVector3Array()
		end.resize(rows[0].size())
		end.fill(Vector3(bay * 2 + side, 4.45, 0.55))
		rows.insert(0 if side < 0 else rows.size(), end)
	skin(rows, [ICE])


func bed(at: Vector3, flowers: RoundKit, mix: int) -> void:
	frame = pose(at)
	flowers.frame = frame
	plank(Vector3(3.88, 0.51, 3.88), P.STEEL, Vector3.UP * 0.17, Vector3.ZERO, 0.38, 0.09)
	plank(Vector3(3.98, 0.16, 3.98), SAND, Vector3.UP * 0.04, Vector3.ZERO, 0.06, 0.05)
	for i: int in 4:
		# Blown sand fills the corners that the round bed leaves open.
		var corner: Vector3 = Vector3(1.6, 0.02, 1.6).rotated(Vector3.UP, i * PI / 2)
		ball(Vector3(0.74, 0.22 + 0.05 * (i % 2), 0.74), SAND, corner, Vector3.ZERO, 8)
	var rim: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.14, 0.36), Vector2(0.02, 0.44), Vector2(0, 0.59),
			Vector2(0.06, 0.68), Vector2(0.22, 0.68), Vector2(0.3, 0.6), Vector2(0.32, 0.41)]:
		rim.append(_outline(Vector3(3.98, 0, 3.98), 0.47, step.x, step.y))
	skin(rim, [P.TEAL, P.TEAL, P.CREAM, P.CREAM, P.CREAM, P.WOOD])
	var field: Array[PackedVector3Array] = []
	for z: int in 13:
		var row := PackedVector3Array()
		for x: int in 11:
			var y: float = 0.51 - 0.05 * cos(z * PI / 2) + 0.018 * sin(x * 4 + z + mix)
			row.append(Vector3((x - 5) * 0.345, y, (z - 6) * 0.287))
		field.append(row)
	skin_from(field, [SOIL, LOAM, LOAM, SOIL], Vector3.DOWN)
	for i: int in 14:
		var frost: bool = i % 3 == 0
		var p := Vector3(sin(i * 42 + mix) * 1.47, 0.535, 1.61 if frost else cos(i * 17) * 1.4)
		ball(Vector3(0.22 + i % 4 * 0.09, 0.17, 0.24), ICE if frost else SOIL,
			p.rotated(Vector3.UP, i * PI / 2), Vector3.ZERO, 6)
	for i: int in 9:
		var p := Vector3(i % 3 - 1 + 0.08 * sin(i), 0.52, floorf(i / 3.0) - 1)
		if i in [1, 3, 8]:
			for j: int in 3:
				_leaf(self, 0.34, 0.18, LEAF if j == 1 else STEM, p, Vector3(0, i * 33 + j * 120, 38 + j * 14))
		_plant(flowers, p, i + mix)
	for i: int in 2:
		var tag := Vector3(i * 1.86 - 0.93, 0.88, 1.47)
		rod(tag - Vector3.UP * 0.4, tag, 0.035, P.WOOD)
		plank(Vector3(0.45, 0.07, 0.25), P.CREAM, tag, Vector3(54, 0, 0), 0.07)
		rod(tag + Vector3(-0.12, 0.03, 0.04), tag + Vector3(0.12, 0.03, 0.04), 0.023, P.WOOD)
	frame = Transform3D.IDENTITY


# A folded blade with a bent tip.
func _leaf(k: RoundKit, length: float, width: float, tint: Color, at: Vector3, turn: Vector3) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3.ZERO, Vector3(0.42, 0.15, 0.5), Vector3(0.78, 0.18, 0.38), Vector3(1, 0.06, 0)]:
		var mid := Vector3(step.x, step.y, 0) * length
		var edge := Vector3(0, 0.4, 1) * step.z * width
		rows.append(PackedVector3Array([mid + edge, mid, mid + edge.bounce(Vector3.BACK)]))
	_put(rows, pose(at, turn))
	k.skin(rows, [tint], false, MATTE, false, true)


# Tulips, flowering potatoes, basil and a low lettuce rosette.
func _plant(k: RoundKit, p: Vector3, i: int) -> void:
	var kind: int = i % 4
	var head := p + Vector3(0.1 * sin(i), 0.89 - kind * 0.14 + 0.1 * cos(i), 0.08 * cos(i))
	k.rod(p, head, 0.047, STEM, 6)
	for j: int in [3, 4, 5, 6][kind]:
		var lift: float = j * 0.13 if kind == 2 else 0.08
		_leaf(k, 0.62 if kind == 0 else 0.47, [0.23, 0.32, 0.38, 0.48][kind],
			STEM if j % 2 == 0 else LEAF, p.lerp(head, lift),
			Vector3(0, i * 47 + j * 137, 56 if kind == 0 else 18 + 6 * j))
	if kind == 0:
		for j: int in 4:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, j * PI / 2) * 0.11
			k.ball(Vector3(0.27, 0.4, 0.28), P.RED if j % 2 else P.BRICK, head + offset, Vector3.ZERO, 6)
	elif kind == 1:
		for j: int in 5:
			k.ball(Vector3(0.25, 0.14, 0.25), P.CREAM, head + Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 5) * 0.17, Vector3.ZERO, 6)
		k.ball(Vector3.ONE * 0.21, P.BRASS, head + Vector3.UP * 0.07, Vector3.ZERO, 6)
	else:
		k.ball(Vector3(0.38, 0.3, 0.38) * (0.58 if kind == 2 else 1.0), LEAF, head, Vector3.ZERO, 7)


func door(at: Transform3D) -> void:
	frame = at
	for i: int in 3:
		plank(Vector3(1.86 - i * 0.17, 0.13, 2.4 - i * 0.1), [IRON, P.BRASS, P.TEAL][i],
			Vector3(0, 1.08, -0.86 + 0.075 * i), Vector3(90, 0, 0), 0.57 - i * 0.07)
	var pane := Vector3(0, 1.6, -0.62)
	ring(0.455, 0.075, IRON, pane, Vector3(90, 0, 0), 14)
	ball(Vector3(0.85, 0.85, 0.19), ICE, pane)
	rod(pane + Vector3(-0.19, 0, 0.09), pane + Vector3(0, 0.22, 0.09), 0.037, P.CREAM)
	tube([Vector3(0.56, 1.11, -0.66), Vector3(0.56, 1.1, -0.49),
		Vector3(0.56, 0.77, -0.49), Vector3(0.56, 0.76, -0.66)], 0.067, P.BRASS)


func crank(at: Transform3D) -> void:
	frame = at
	peg(0.16, 0.12, 3.75, IRON, Vector3.DOWN * 0.075, Vector3.ZERO, 10)
	peg(0.18, 0.18, 0.22, P.BRASS, Vector3.DOWN * 0.06)
	for y: float in [0.61, 2.22, 3.42]:
		peg(0.154, 0.154, 0.11, P.STEEL, Vector3.UP * y)
	var hub := Vector3(0, 1.38, 0.2)
	ring(0.595, 0.098, P.RED, hub, Vector3(90, 0, 0), 24)
	for i: int in 3:
		var spoke := Vector3.UP.rotated(Vector3.BACK, i * PI / 3) * 0.57
		rod(hub - spoke, hub + spoke, 0.052, P.BRASS)
	peg(0.2, 0.17, 0.37, IRON, hub - Vector3.BACK * 0.18, Vector3(90, 0, 0))
	ball(Vector3(0.23, 0.23, 0.09), P.BRASS, hub + Vector3.BACK * 0.19)
	peg(0.09, 0.115, 0.49, P.WOOD, Vector3(0, 1.95, 0.2), Vector3(90, 0, 0))


func furniture(at: Vector3) -> void:
	frame = pose(at)
	var chair: bool = at.x > 8 and at.x < 9
	var wide: bool = at.x == 7
	var r: float = 0.82 if wide else 0.51
	for i: int in 4:
		var foot := Vector3(1, 0, 1).rotated(Vector3.UP, i * PI / 2) * (0.41 if wide else 0.16)
		tube([foot - Vector3.UP * 0.08, foot * 0.85 + Vector3.UP * 0.58], 0.072, P.WOOD, 7, 1.35)
	peg(r * 0.78, r, 0.17, P.WOOD, Vector3.UP * 0.49)
	if chair:
		for x: float in [-0.33, 0.33]:
			rod(Vector3(x, 0.57, -0.35), Vector3(x, 1.31, -0.46), 0.06, P.WOOD)
		plank(Vector3(0.91, 0.21, 0.58), P.BRICK, Vector3(0, 1.18, -0.44), Vector3(97, 0, 0), 0.22)
		ball(Vector3(1.05, 0.27, 1.05), P.BRICK, Vector3.UP * 0.66)
	else:
		peg(r, r, 0.15, P.RUST, Vector3.UP * 0.59, Vector3.ZERO, 18)
		ring(r - 0.11, 0.022, P.WOOD, Vector3.UP * 0.735, Vector3.ZERO, 14)


func radio(at: Transform3D) -> void:
	frame = at
	plank(Vector3(1.24, 0.72, 0.91), P.RUST, Vector3.ZERO, Vector3(90, 0, 0), 0.19, 0.12)
	plank(Vector3(1.1, 0.08, 0.74), IRON, Vector3.BACK * 0.34, Vector3(90, 0, 0), 0.15)
	for x: float in [-0.38, 0.38]:
		peg(0.125, 0.11, 0.14, P.BRASS, Vector3(x, -0.14, 0.37), Vector3(90, 0, 0))
	for i: int in 4:
		var y: float = -0.24 + 0.077 * i
		rod(Vector3(-0.19, y, 0.39), Vector3(0.19, y, 0.39), 0.021, P.STEEL)
	for i: int in 3:
		peg(0.083, 0.083, 0.17, P.CREAM, Vector3(i * 0.23 - 0.23, 0.43, 0.15), Vector3.ZERO, 8)
	tube([Vector3(-0.42, 0.4, -0.1), Vector3(-0.37, 0.69, -0.1),
		Vector3(0.37, 0.69, -0.1), Vector3(0.42, 0.4, -0.1)], 0.05, IRON)
	frame = pose(Vector3(-8, 0, -6.62))
	plank(Vector3(1.68, 0.16, 0.74), P.WOOD, Vector3.UP, Vector3.ZERO, 0.18)
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.2, 0.2]:
			peg(0.07, 0.09, 1.05, P.WOOD, Vector3(x, -0.1, z), Vector3.ZERO, 7)


func paving(at: Vector3) -> void:
	frame = pose(at)
	for i: int in 10:
		_flag(Vector2(i * 0.9 - 4.05, 0), Vector2(0.85, 1.24 + 0.1 * cos(i * 2.3)), i)
	for i: int in 6:
		var away: float = 0.98 + i % 3 * 0.75
		_flag(Vector2(0.03 * sin(i * 5.1), away if i < 3 else -away), Vector2(1.6 + 0.14 * cos(i * 1.7), 0.7), i + 11)
	frame = Transform3D.IDENTITY


## One worn stone of the path: each lies a little differently.
func _flag(at: Vector2, size: Vector2, i: int) -> void:
	plank(Vector3(size.x, 0.158, size.y), P.STEEL.lightened(0.07 * (i * 5 % 4)),
		Vector3(at.x, -0.056 + 0.006 * sin(i * 3.7), at.y), Vector3(0, 2.2 * sin(i * 2.9), 0), 0.17, 0.05)
