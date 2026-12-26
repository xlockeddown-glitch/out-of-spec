extends "res://scripts/world/footnotes_form.gd"
## Broken sandstone. Cuts, colors and spacing are [PLACEHOLDER].

const HIGH := HullabalooTown.GROUND_HIGH
const ROSE := HullabalooTown.FLOOR_ROSE
const BLUSH := HullabalooTown.GROUND


func terrace() -> void:
	# Keep the whole landing. Cut into the riser below it.
	var edge := PackedVector3Array([
		Vector3(1.095, 0, 0.91), Vector3(0.51, 0, 0.91), Vector3(0.31, 0, 0.91),
		Vector3(-0.24, 0, 0.91), Vector3(-0.8, 0, 0.91), Vector3(-1.095, 0, 0.91),
		Vector3(-1.095, 0, 0.19), Vector3(-1.095, 0, -0.34), Vector3(-1.095, 0, -0.91),
		Vector3(-0.57, 0, -0.91), Vector3(0.14, 0, -0.91), Vector3(0.36, 0, -0.91),
		Vector3(1.095, 0, -0.91), Vector3(1.095, 0, -0.29), Vector3(1.095, 0, 0.48)])
	var foot := PackedVector3Array()
	var ledge := PackedVector3Array()
	var seam := PackedVector3Array()
	for i: int in edge.size():
		var p := edge[i]
		var chip := 0.5 + 0.5 * cos(i * 2.32)
		foot.append(p * (0.99 - 0.14 * chip))
		ledge.append(p * (0.96 - 0.15 * chip) + Vector3.UP * (0.11 + 0.13 * chip))
		seam.append(p * (0.995 - 0.07 * chip) + Vector3.UP * (0.21 + 0.11 * chip))
		edge[i].y = 0.4
	lid(foot, Vector3.ZERO, RUST, true)
	band(foot, ledge, RUST)
	band(ledge, seam, ORANGE)
	band(seam, edge, PLUM)
	var cap := PackedVector3Array()
	for i: int in edge.size():
		var p := edge[i]
		var inset := 0.79 if i in [2, 4, 7, 11] else 0.94
		cap.append(Vector3(p.x * inset, p.y, p.z * inset))
	band(edge, cap, BLUSH)
	lid(cap, Vector3.UP * 0.4, HIGH)


func rim(kind: int, h: float) -> void:
	# Broad at the toe, with a shoulder that tips toward the bowl.
	var before := PackedVector3Array()
	var colors := [RUST, ORANGE, PLUM, BLUSH]
	for level: int in 5:
		var row := PackedVector3Array()
		for i: int in 10:
			var angle := TAU * i / 10
			var cut := 0.5 + 0.5 * cos(3.1 * kind + i * 2.3)
			var width: float = [1.02, 1.04, 0.93, 0.96, 0.73][level]
			var deep: float = [0.63, 0.59, 0.5, 0.52, 0.36][level]
			var y: float = [0, 0.27 + cut * 0.11, 0.55 + cut * 0.16, 0.65 + cut * 0.15, 0.91 + cut * 0.09][level]
			row.append(Vector3(cos(angle) * width, h * y, sin(angle) * deep + cut * 0.08 - 0.04))
		if level == 0:
			lid(row, Vector3.ZERO, RUST, true)
		else:
			band(before, row, colors[level - 1])
		before = row
	lid(before, Vector3.UP * h, HIGH if kind else ORANGE)


func pit(dent: bool) -> void:
	# A single rolled edge. Lower it across the west and south trails.
	var count := 48 if dent else 14
	var before := PackedVector3Array()
	var colors := [RUST, ORANGE, HIGH, PLUM, RUST, ROSE]
	for level: int in 7:
		var row := PackedVector3Array()
		for i: int in count:
			var a := TAU * i / count
			var rise := 0.19 + 0.09 * cos(7 * a + 0.5)
			if dent and (cos(a) < -0.92 or sin(a) > 0.92):
				rise = 0.057
			var r: float = [1, 0.975, 0.92, 0.86, 0.81, 0.75, 0.64][level]
			var y: float = [0, rise * 0.56, rise, rise * 0.94, rise * 0.77, 0.037, 0.031][level]
			r *= (4.73 if dent else 1.0) * (0.977 + 0.023 * sin(5 * a))
			row.append(Vector3(r * cos(a), y if dent else y * 0.47, r * sin(a)))
		if level == 0:
			lid(row, Vector3.ZERO, RUST, true)
		else:
			band(before, row, colors[level - 1])
		before = row
	lid(before, Vector3.UP * (0.03 if dent else 0.012), HullabalooTown.FLOOR_ROSE.darkened(0.3))


func shelves() -> void:
	shelf(170, 420, 17.4, 23.4, 0, 0.5, 16)
	shelf(177, 292, 19.2, 22.2, 0.25, 1, 9)
	shelf(304, 412, 19.4, 22, 0.25, 1.15, 8)


func shelf(start: float, end: float, inside: float, outside: float, foot: float, top: float, count: int) -> void:
	var side := RUST if foot == 0 else ORANGE
	var step := (end - start) / count
	for i: int in count:
		var from := start + step * (i + 0.16 * sin(i * 2.1))
		var to := start + step * (i + 1 + 0.16 * sin((i + 1) * 2.1))
		if i == count - 1:
			to = end
		var cap := HIGH if foot == 0 else HullabalooTown.PATH
		var colors := [side, side, ORANGE, PLUM, HIGH, cap, BLUSH, PLUM, side]
		var high := top - 0.065 * (i % 3)
		var before := PackedVector3Array()
		for j: int in 4:
			var angle := deg_to_rad(lerpf(from + 0.06, to - 0.06, j / 3.0))
			var out := Vector3(cos(angle), 0, -sin(angle))
			var chip := 0.5 + 0.5 * sin(7 * i + j * 2.4)
			var near := inside + 0.95 * chip
			var far := outside - 0.76 * chip + 0.34 * cos(3 * i)
			if (i == 0 and j == 0) or (i == count - 1 and j == 3):
				near = (inside + outside) / 2 - 0.64
				far = near + 1.28
			var h := high - (0.06 * chip if j else 0.0)
			var row := PackedVector3Array()
			for p: Vector2 in [Vector2(near, foot), Vector2(far, foot), Vector2(far - 0.08, h - 0.21),
					Vector2(far - 0.23, h - 0.13), Vector2(far - 0.2, h - 0.08), Vector2(far - 0.44, h),
					Vector2(near + 0.38, h), Vector2(near + 0.14, h - 0.08), Vector2(near + 0.21, h - 0.16)]:
				row.append(out * p.x + Vector3.UP * p.y)
			if j == 0 or j == 3:
				lid(row, out * ((near + far) / 2) + Vector3.UP * ((foot + h) / 2), RUST, j == 0)
			if j > 0:
				for k: int in row.size():
					var next := (k + 1) % row.size()
					face(before[k], before[next], row[next], colors[k])
					face(before[k], row[next], row[k], colors[k])
			before = row
