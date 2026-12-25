extends RoundKit
## Sizes and colours are [PLACEHOLDER].

const P := MaybeYardProps
const ICE := Color("#d3edf4")
const IRON := Color("#395563")
const SOIL := Color("#614039")
const LOAM := Color("#80523e")
const LEAF := Color("#68aa63")
const STEM := Color("#368572")


func finish(parent: Node3D) -> void:
	var part := MeshInstance3D.new()
	part.name = "Solid"
	part.mesh = mesh()
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func rib(x: float) -> void:
	var path: Array[Vector3] = [Vector3(x, -0.1, 0), Vector3(x, 2.78, 0)]
	for j: int in 6:
		var angle: float = j * 0.28
		path.append(Vector3(x, 3.05 + 1.65 * sin(angle), 1.65 * (1 - cos(angle))))
	tube(path, 0.075, IRON)
	can(0.18, 0.12, 0.47, IRON, path[0], Vector3.ZERO, 8)
	can(0.11, 0.11, 0.1, P.BRASS, Vector3(x, 0.34, 0), Vector3.ZERO, 8)


# A rolled lip droops over the lower pane.
func drift(bay: int) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 13:
		var x: float = bay * 2 - 1 + i / 6.0
		var drop: float = 0.13 * sin(x * 6 + 1) + 0.052 * cos(x * 12)
		var crest: float = 4.86 + 0.06 * sin(x * 3)
		var row := PackedVector3Array()
		for yz: Vector2 in [Vector2(4.08, 0.24), Vector2(3.92 + drop, 0.2),
				Vector2(3.89 + drop, 0.09), Vector2(4.02 + drop, 0.02), Vector2(4.42, 0.21),
				Vector2(crest, 0.83), Vector2(crest, 1.34), Vector2(4.69, 1.4), Vector2(4.46, 0.87)]:
			row.append(Vector3(x, yz.x, yz.y))
		rows.append(row)
	for side: int in [-1, 1]:
		var end := PackedVector3Array()
		end.resize(rows[0].size())
		end.fill(Vector3(bay * 2 + side, 4.45, 0.55))
		rows.insert(0 if side < 0 else rows.size(), end)
	skin(rows, [ICE])


func bed(at: Vector3, flowers: RoundKit, seed: int) -> void:
	frame = pose(at)
	flowers.frame = frame
	box(Vector3(3.88, 0.57, 3.88), P.STEEL, Vector3.UP * 0.19, Vector3.ZERO, 0.38, 0.09)
	var rim: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.14, 0.36), Vector2(0.02, 0.44), Vector2(0, 0.59),
			Vector2(0.06, 0.68), Vector2(0.22, 0.68), Vector2(0.3, 0.6), Vector2(0.32, 0.41)]:
		rim.append(_outline(Vector3(4, 0, 4), 0.47, step.x, step.y))
	skin(rim, [P.TEAL, P.TEAL, P.CREAM, P.CREAM, P.CREAM, P.WOOD])
	var field: Array[PackedVector3Array] = []
	for z: int in 13:
		var row := PackedVector3Array()
		for x: int in 11:
			var y: float = 0.51 - 0.05 * cos(z * PI / 2) + 0.018 * sin(x * 4 + z + seed)
			row.append(Vector3((x - 5) * 0.345, y, (z - 6) * 0.287))
		field.append(row)
	skin_from(field, [SOIL, LOAM, LOAM, SOIL], Vector3.DOWN)
	for i: int in 24:
		var frost: bool = i % 3 == 0
		var p := Vector3(sin(i * 42 + seed) * 1.47, 0.535, 1.61 if frost else cos(i * 17) * 1.4)
		ball(Vector3(0.22 + i % 4 * 0.09, 0.17, 0.24), ICE if frost else SOIL,
			p.rotated(Vector3.UP, i * PI / 2), Vector3.ZERO, 6)
	for i: int in 9:
		var p := Vector3(i % 3 - 1 + 0.08 * sin(i), 0.52, floorf(i / 3.0) - 1)
		if i in [1, 3, 8]:
			for j: int in 3:
				leaf(0.34, 0.18, LEAF if j == 1 else STEM, p, Vector3(0, i * 33 + j * 120, 38 + j * 14))
		_plant(flowers, p, i + seed)
	for i: int in 2:
		var tag := Vector3(i * 1.86 - 0.93, 0.88, 1.47)
		rod(tag - Vector3.UP * 0.4, tag, 0.035, P.WOOD)
		box(Vector3(0.45, 0.07, 0.25), P.CREAM, tag, Vector3(54, 0, 0), 0.07)
		rod(tag + Vector3(-0.12, 0.03, 0.04), tag + Vector3(0.12, 0.03, 0.04), 0.023, P.WOOD)
	frame = Transform3D.IDENTITY


# Tulips, flowering potatoes, basil and a low lettuce rosette.
func _plant(k: RoundKit, p: Vector3, i: int) -> void:
	var kind: int = i % 4
	var head := p + Vector3(0.1 * sin(i), 0.89 - kind * 0.14 + 0.1 * cos(i), 0.08 * cos(i))
	k.rod(p, head, 0.047, STEM, 6)
	for j: int in [3, 5, 6, 8][kind]:
		var lift: float = j * 0.078 if kind == 2 else 0.08
		k.leaf(0.62 if kind == 0 else 0.47, [0.23, 0.32, 0.38, 0.48][kind],
			STEM if j % 2 == 0 else LEAF, p.lerp(head, lift), Vector3(0, i * 47 + j * 137, 56 if kind == 0 else 18 + 6 * j))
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
