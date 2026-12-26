extends RoundKit
## Sizes and colors are [PLACEHOLDER].

const P := preload("res://scripts/world/maybe_yard_props.gd")
const DEEP := Color("#4889b9")
const ICE := Color("#91daf4")
const PALE := Color("#d3edf4")


func join(root: Node3D) -> void:
	var solid := JoinedParts.solid(root)
	var tool := SurfaceTool.new()
	tool.append_from(solid.mesh, 0, Transform3D.IDENTITY)
	tool.append_from(mesh(), 0, Transform3D.IDENTITY)
	solid.mesh = tool.commit()


func cluster(at: Vector3, mix: int) -> void:
	if mix % 5 in [1, 4]:
		return
	var count: int = 2 + mix % 3
	for i: int in count:
		var angle: float = i * TAU / count + mix * 1.7
		var way := Vector3(cos(angle), 0, sin(angle))
		var height: float = 1.27 + 0.32 * sin(mix * 4 + i) + (0.92 if i == 0 else 0.0)
		var base := at + way * 0.28 - Vector3.UP * 0.62
		var lean := way * (0.12 + 0.32 * absf(sin(mix + i)))
		crystal(base, Vector3.UP * height + lean, 0.33 if i == 0 else 0.24)


# Six faces, with a deep foot and a short, light cut at the tip.
func crystal(base: Vector3, axis: Vector3, width: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, 0), Vector2(0, 0.84), Vector2(0.38, 1),
			Vector2(0.81, 0.87), Vector2(1, 0)]:
		var row := PackedVector3Array()
		for j: int in 6:
			var angle: float = j * PI / 3 + 0.2
			row.append(base + axis * cut.x + Vector3(cos(angle), 0, sin(angle)) * width * cut.y)
		rows.append(row)
	skin(rows, [DEEP, DEEP, ICE, PALE], true, MATTE, false, false, false, true)


func pit_edge(at: Vector3, side: Vector2i, mix: int) -> void:
	var out := Vector3(side.x, 0, side.y)
	var across := out.cross(Vector3.UP)
	for i: int in 6:
		var wobble: float = sin(mix * 7 + i * 4)
		var foot := at + out * (0.79 + 0.024 * wobble) + across * (i - 2.5) * 0.32
		crystal(foot - Vector3.UP * 0.23, Vector3(0, 0.55 + 0.12 * wobble, 0), 0.18)


func curtain(n: int, tint: Color) -> void:
	var pole := Vector3(0, 1.82, -0.82)
	rod(pole - Vector3.RIGHT * 0.9, pole + Vector3.RIGHT * 0.9, 0.061, P.BRASS)
	for side: int in [-1, 1]:
		ball(Vector3.ONE * 0.19, P.WOOD, pole + Vector3.RIGHT * side * 0.89, Vector3.ZERO, 6)
	for i: int in 5:
		ring(0.096, 0.026, P.WOOD, pole + Vector3((i - 2) * 0.36, -0.05, 0), Vector3(0, 0, 90), 6)
	var rows: Array[PackedVector3Array] = []
	for t: float in [0.0, 0.09, 0.69, 1.0]:
		var row := PackedVector3Array()
		for i: int in 19:
			var wave: float = cos((i - 1) * PI / 2)
			var hem: float = 0.105 + 0.052 * sin(i * 1.55 + n)
			row.append(Vector3((i - 9) * (0.095 - 0.009 * t), lerpf(hem, 1.7, t),
				-0.8 + wave * (0.11 - t * 0.03) + 0.022 * sin(i + n)))
		rows.append(row)
	cloth(rows, func(row: int, col: int) -> Color:
		var stripe: int = floori(col / 2.0)
		var cream: bool = (stripe % 2 == 0) != (stripe == n - 1)
		return P.CREAM if cream != (row == 0) else tint)


func horn(tint: Color) -> void:
	lathe([Vector2(0, -0.08), Vector2(0.37, -0.08), Vector2(0.43, 0.07),
		Vector2(0.33, 0.24), Vector2(0.17, 0.26), Vector2(0, 0.26)], [P.INK, P.INK, P.CLOUD, P.STEEL, P.INK])
	can(0.13, 0.09, 1.17, P.BRASS, Vector3.UP * 0.2, Vector3.ZERO, 9)
	for y: float in [0.36, 1.12]:
		can(0.15, 0.15, 0.1, tint, Vector3.UP * y, Vector3.ZERO, 9)
	var tilt := Vector3(65, 0, 0)
	lathe([Vector2(0, -0.5), Vector2(0.13, -0.44), Vector2(0.15, -0.11),
		Vector2(0.25, 0.15), Vector2(0.46, 0.38), Vector2(0.43, 0.43),
		Vector2(0.35, 0.4), Vector2(0.22, 0.23), Vector2(0, 0.2)],
		[P.WOOD, P.BRASS, P.BRASS, P.BRASS, tint, P.BRASS, P.INK, P.INK],
		Vector3(0, 1.46, 0.15), tilt)
	ring(0.44, 0.045, P.BRASS, Vector3(0, 1.63, 0.515), tilt, 14)


func lantern() -> void:
	can(0.43, 0.48, 0.29, P.WOOD, Vector3.DOWN * 0.08, Vector3.ZERO, 10)
	can(0.49, 0.44, 0.12, P.BRASS, Vector3.UP * 0.16, Vector3.ZERO, 10)
	ball(Vector3(0.87, 0.99, 0.87), P.LAMP, Vector3.UP * 0.61, Vector3.ZERO, 10)
	for i: int in 4:
		var side := Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2)
		tube([side * 0.36 + Vector3.UP * 0.24, side * 0.48 + Vector3.UP * 0.6,
			side * 0.35 + Vector3.UP * 0.98], 0.038, P.WOOD)
	lathe([Vector2(0, 0.93), Vector2(0.5, 0.93), Vector2(0.5, 1.01), Vector2(0.24, 1.16),
		Vector2(0.19, 1.26), Vector2(0, 1.26)], [P.WOOD, P.BRASS, P.RUST, P.WOOD, P.BRASS])
	ring(0.17, 0.04, P.BRASS, Vector3.UP * 1.4, Vector3(90, 45, 0), 10)


func ramp() -> void:
	var tilt := Vector3(0, 0, -23)
	box(Vector3(1.83, 0.51, 1.29), P.WOOD, Vector3.UP * 0.17, tilt, 0.11)
	for i: int in 6:
		var tread := Vector3((i - 2.5) * 0.303, 0.3, 0).rotated(Vector3.BACK, deg_to_rad(-23))
		box(Vector3(0.294, 0.13, 1.32), P.RUST if i % 2 else P.WOOD, tread + Vector3.UP * 0.17, tilt, 0.069)
		rod(tread + Vector3(0.055, 0.218, -0.39), tread + Vector3(0.055, 0.218, 0.3 + i * 0.036), 0.022, P.BRICK)
	for z: float in [-0.67, 0.67]:
		box(Vector3(1.78, 0.48, 0.15), P.WOOD, Vector3(0, 0.32, z), tilt, 0.071)
		tube([Vector3(-0.73, 0.84, z), Vector3(-0.71, 1.02, z),
			Vector3(0.84, 0.36, z), Vector3(0.85, 0.19, z)], 0.096, P.BRASS, 8)


func stand() -> void:
	for side: int in [-1, 1]:
		var x: float = side * 0.55
		rod(Vector3(x, -0.09, -0.32), Vector3(x, 0.76, -0.29), 0.092, P.WOOD)
		rod(Vector3(x, -0.09, 0.26), Vector3(x, 0.52, 0.05), 0.091, P.WOOD)
	box(Vector3(1.97, 0.16, 1.39), P.WOOD, Vector3(0, 0.625, -0.07), Vector3(36, 0, 0), 0.14)
	rod(Vector3(-0.94, 0.29, 0.51), Vector3(0.94, 0.29, 0.51), 0.051, P.BRASS)


func bowl() -> void:
	lathe([Vector2(0, -0.07), Vector2(0.32, -0.07), Vector2(0.36, 0.12),
		Vector2(0.52, 0.35), Vector2(0.55, 0.49), Vector2(0.49, 0.55),
		Vector2(0.44, 0.49), Vector2(0.33, 0.25), Vector2(0, 0.23)],
		[P.WOOD, P.WOOD, P.RUST, P.WOOD, P.BRASS, P.WOOD, P.RUST, P.RUST])
	for i: int in 8:
		var at := Vector3(0.31, 0.52 + 0.05 * sin(i * 5), 0).rotated(Vector3.UP, i * TAU / 7)
		if i == 7:
			at = Vector3.UP * 0.62
		# A bite out of the edge of each apricot.
		var rows: Array[PackedVector3Array] = []
		for cut: Vector2 in [Vector2(0, -0.1), Vector2(1, 0), Vector2(0.72, 0.08), Vector2(0, 0.11)]:
			var row := PackedVector3Array()
			for j: int in 9:
				var way := Vector3.RIGHT.rotated(Vector3.UP, j * TAU / 9 + i)
				row.append(at + Vector3.UP * cut.y + way * cut.x * (0.06 if j == 0 else 0.16))
			rows.append(row)
		skin(rows, [P.LAMP])


static func tube_base(i: int) -> Vector3:
	var note: int = i >> 1 if i < 6 else i - 3
	return Vector3((i - 3.5) * 0.19, 1.8 - TuneQuest.LENGTHS[note] * 2.9, 0)

func chimes() -> void:
	frame = frame.rotated_local(Vector3.UP, PI / 4)
	for x: float in [-0.87, 0.87]:
		can(0.113, 0.08, 2.02, P.WOOD, Vector3(x, -0.09, 0), Vector3.ZERO, 8)
		can(0.13, 0.12, 0.14, P.BRASS, Vector3(x, 0.1, 0), Vector3.ZERO, 8)
	box(Vector3(1.98, 0.22, 0.26), P.WOOD, Vector3.UP * 1.91, Vector3.ZERO, 0.11)
	for i: int in 8:
		var foot: Vector3 = tube_base(i)
		var h: float = 1.8 - foot.y
		lathe([Vector2.ZERO, Vector2(0.059, 0.01), Vector2(0.08, 0.05), Vector2(0.08, h * 0.4),
			Vector2(0.073, h - 0.1), Vector2(0.085, h - 0.06), Vector2(0.065, h), Vector2(0, h)],
			[DEEP, DEEP, ICE, PALE, ICE, P.CREAM, ICE], foot, Vector3.ZERO, 8)
		if i in [1, 3, 5]:
			can(0.09, 0.09, 0.1, P.BRASS, foot + Vector3.UP * 0.2, Vector3.ZERO, 8)
