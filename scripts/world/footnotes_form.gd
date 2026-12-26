extends MoonKit
## Flat comic paint. Sizes and cuts are [PLACEHOLDER].

const INK := HullabalooTown.INK
const PLUM := HullabalooTown.PLUM
const CREAM := HullabalooTown.CREAM
const TEAL := HullabalooTown.TEAL
const MAGENTA := HullabalooTown.MAGENTA
const MUSTARD := HullabalooTown.MUSTARD
const ORANGE := HullabalooTown.ORANGE
const WOOD := HullabalooTown.WOOD
const SAGE := HullabalooTown.SAGE
const RUST := HullabalooTown.RUST
const FRONT := Vector3(90, 0, 0)
const SIDE := Vector3(0, 0, -90)


# Clockwise from the outside. Keep the folds sharp.
func face(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	var start := _matte.vertices.size()
	_matte.vertices.append(a)
	_matte.vertices.append(b)
	_matte.vertices.append(c)
	for i: int in 3:
		_matte.normals.append(n)
		_matte.colours.append(color)
		_matte.indices.append(start + i)


func band(low: PackedVector3Array, high: PackedVector3Array, color: Color) -> void:
	for i: int in low.size():
		var j := (i + 1) % low.size()
		face(low[i], low[j], high[j], color)
		face(low[i], high[j], high[i], color)


func lid(row: PackedVector3Array, center: Vector3, color: Color, bottom := false) -> void:
	for i: int in row.size():
		var j := (i + 1) % row.size()
		if bottom:
			face(center, row[j], row[i], color)
		else:
			face(center, row[i], row[j], color)


# Each step gives half width, height and half depth. Round the four corners in plan.
func course(at: Vector3, steps: Array[Vector3], bend: float, colors: Array[Color], turn := Vector3.ZERO) -> void:
	var pose := RoundKit.pose(at, turn)
	var before := PackedVector3Array()
	for i: int in steps.size():
		var p := steps[i]
		var row := PackedVector3Array()
		for z: float in [1, -1]:
			for x: float in [z, -z]:
				var a := Vector3((p.x - bend) * x, p.y, p.z * z)
				var b := Vector3(p.x * x, p.y, (p.z - bend) * z)
				row.append(b if x == z else a)
				row.append(Vector3((p.x - bend * 0.29) * x, p.y, (p.z - bend * 0.29) * z))
				row.append(a if x == z else b)
		row = pose * row
		if i == 0:
			lid(row, pose * (Vector3.UP * p.y), colors[0], true)
		else:
			band(before, row, colors[i - 1])
		before = row
	lid(before, pose * (Vector3.UP * steps[-1].y), colors[-1])


func wheel(at: Vector3, line: Array[Vector2], colors: Array[Color], sides: int, turn := Vector3.ZERO, scale := Vector3.ONE) -> void:
	var pose := RoundKit.pose(at, turn).scaled_local(scale)
	var before := PackedVector3Array()
	for i: int in line.size():
		var p := line[i]
		var row := PackedVector3Array()
		for k: int in sides:
			var angle := TAU * k / sides
			row.append(Vector3(cos(angle) * p.x, p.y, sin(angle) * p.x))
		row = pose * row
		if i == 0:
			lid(row, pose * (Vector3.UP * p.y), colors[0], true)
		else:
			band(before, row, colors[i - 1])
		before = row
	lid(before, pose * (Vector3.UP * line[-1].y), colors[-1])


func star() -> void:
	var center := Vector3.UP * 1.5
	var outline := PackedVector3Array()
	for i: int in 6:
		var turn := Basis(Vector3.FORWARD, i * TAU / 6)
		for p: Vector3 in [Vector3(-0.23, 1.36, 0), Vector3(-0.13, 1.5, 0), Vector3(0.13, 1.5, 0),
				Vector3(0.23, 1.36, 0), Vector3(0.31, 0.537, 0)]:
			outline.append(turn * p)
	var before := PackedVector3Array()
	var colors := [INK, INK, ORANGE, MUSTARD]
	var steps := [Vector2(1, -0.19), Vector2(1, 0.13), Vector2(0.93, 0.16), Vector2(0.83, 0.22), Vector2(0.64, 0.265)]
	for i: int in steps.size():
		var p: Vector2 = steps[i]
		var row := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * p.x), center + Vector3.BACK * p.y) * outline
		if i == 0:
			lid(row, center + Vector3.BACK * p.y, INK, true)
		else:
			band(before, row, colors[i - 1])
		before = row
	for step: Vector2 in [Vector2(0.34, 0.27), Vector2(0.285, 0.326)]:
		var hub := PackedVector3Array()
		for point: Vector3 in outline:
			hub.append(center + point.normalized() * step.x + Vector3.BACK * step.y)
		band(before, hub, CREAM if step.x > 0.3 else ORANGE)
		before = hub
	lid(before, center + Vector3.BACK * 0.33, MUSTARD)


func tower() -> void:
	# The broad plinth and cornice spend the old trim allowance only at the trim.
	course(Vector3.ZERO, [
		Vector3(1.68, 0, 1.68), Vector3(1.78, 0.17, 1.78), Vector3(1.8, 0.23, 1.8),
		Vector3(1.8, 0.39, 1.8), Vector3(1.78, 0.43, 1.78), Vector3(1.66, 0.55, 1.66),
		Vector3(1.66, 0.81, 1.66), Vector3(1.78, 0.93, 1.78), Vector3(1.78, 1.09, 1.78),
		Vector3(1.56, 1.25, 1.56)],
		0.37, [INK, PLUM, CREAM, MUSTARD, TEAL, INK, ORANGE, MUSTARD, CREAM, INK])
	course(Vector3.ZERO, [
		Vector3(1.54, 1.22, 1.54), Vector3(1.62, 1.42, 1.78), Vector3(1.62, 5.51, 1.78),
		Vector3(1.72, 5.61, 1.72), Vector3(1.75, 5.75, 1.75), Vector3(1.58, 5.96, 1.58),
		Vector3(1.58, 9.04, 1.58), Vector3(1.71, 9.2, 1.71), Vector3(1.71, 9.32, 1.71),
		Vector3(1.78, 9.52, 1.78), Vector3(1.78, 9.77, 1.78), Vector3(1.65, 9.9, 1.65)],
		0.28, [PLUM, TEAL, INK, MUSTARD, CREAM, TEAL, INK, PLUM, TEAL, CREAM, MUSTARD, TEAL])
	# A ruler up the sunny side.
	for i: int in 15:
		var width := 0.95 if i % 3 == 0 else 0.47
		box(Vector3(1.63, 1.67 + i * 0.49, 1.03 - width / 2), Vector3(0.15, 0.14, width),
			MUSTARD if i % 3 == 0 else CREAM)
	course(Vector3(0, 8, 0), [Vector3(1.5, 1.5, 0.64), Vector3(1.77, 1.68, 0.74),
		Vector3(1.77, 1.74, 0.74), Vector3(1.67, 1.78, 0.64)], 0.27,
		[PLUM, INK, INK, MAGENTA], FRONT)
	# A pair of eyes peeks out from under the cap.
	course(Vector3(0.89, 0, 0), [
		Vector3(0.8, 9.9, 1.63), Vector3(0.89, 10.06, 1.78), Vector3(0.89, 10.26, 1.78),
		Vector3(0.78, 10.35, 1.57), Vector3(0.78, 11.29, 1.57), Vector3(0.89, 11.37, 1.78),
		Vector3(0.89, 11.49, 1.78), Vector3(0.89, 11.77, 1.78), Vector3(0.89, 12, 1.51)],
		0.37, [INK, MUSTARD, ORANGE, CREAM, INK, PLUM, MAGENTA, MUSTARD, CREAM])
	for x: float in [0.61, 1.17]:
		wheel(Vector3(x, 10.87, 1.53), [Vector2(0.17, 0), Vector2(0.17, 0.1)], [INK, INK], 10, FRONT)
		wheel(Vector3(x - 0.04, 10.93, 1.61), [Vector2(0.06, 0), Vector2(0.06, 0.04)], [CREAM, CREAM], 6, FRONT)
	wheel(Vector3(1.64, 10.83, 0), [Vector2(0.44, 0), Vector2(0.44, 0.07), Vector2(0.33, 0.1),
		Vector2(0.21, 0.13)], [INK, PLUM, MAGENTA, MUSTARD], 12, SIDE)


func pole() -> void:
	wheel(Vector3.ZERO, [Vector2(0.092, 0), Vector2(0.092, 0.22), Vector2(0.061, 0.32),
		Vector2(0.061, 0.58), Vector2(0.061, 0.83), Vector2(0.061, 1.12), Vector2(0.083, 1.19),
		Vector2(0.083, 1.34)], [INK, MUSTARD, CREAM, MAGENTA, CREAM, INK, TEAL, PLUM], 8)
	course(Vector3.ZERO, [Vector3(0.082, 1.2, 0.08), Vector3(0.082, 1.33, 0.17),
		Vector3(0.082, 1.39, 0.17)], 0.04, [PLUM, INK, TEAL])
	wheel(Vector3(0, 1.36, 0.045), [Vector2(0.14, 0), Vector2(0.14, 0.13), Vector2(0.105, 0.14),
		Vector2(0.044, 0.15)], [MAGENTA, INK, MUSTARD, PLUM], 12, FRONT, Vector3(0.65, 1, 1))
