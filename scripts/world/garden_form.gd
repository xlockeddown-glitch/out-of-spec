extends RoundKit
## Sizes and colors are [PLACEHOLDER].

const P := preload("res://scripts/world/maybe_yard_props.gd")
const Art := preload("res://scripts/world/winter_garden_art.gd")
const ICE := Color("#d3edf4")
const SAND := Color("#c99b74")
const IRON := Color("#395563")
const SOIL := Color("#412f27")
const LOAM := Color("#74543e")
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


func peg(low: float, high: float, length: float, tint: Color, at: Vector3, turn: Vector3 = Vector3.ZERO, sides: int = 7) -> void:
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
	for j: int in 5:
		var angle: float = j * 0.35
		path.append(Vector3(x, 3.05 + 1.65 * sin(angle), 1.65 * (1 - cos(angle))))
	tube(path, 0.075, IRON, 5)
	peg(0.18, 0.12, 0.47, IRON, path[0], Vector3.ZERO, 6)
	peg(0.11, 0.11, 0.1, P.BRASS, Vector3(x, 0.34, 0), Vector3.ZERO, 6)
	# Small riveted brass/terracotta repair collar on alternating ribs.
	if posmod(int(roundf(x)), 4) == 1:
		peg(0.095, 0.095, 0.22, Art.TERRA_DARK, Vector3(x, 1.85, 0), Vector3.ZERO, 6)


# Lumpy bay-varied snow lip drooping over the lower pane, with a few small icicles.
func drift(bay: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var phase: float = bay * 1.9 + 0.6
	for i: int in 5:
		var x: float = bay * 2 - 1 + i * 0.5
		var drop: float = 0.14 * sin(x * 4.5 + phase) + 0.06 * cos(x * 9.5 + bay)
		var crest: float = 4.86 + 0.08 * sin(x * 2.7 + phase)
		var reach: float = 1.32 + 0.08 * cos(x * 3.1 + bay)
		var row := PackedVector3Array()
		for yz: Vector2 in [
				Vector2(4.06, 0.24), Vector2(3.90 + drop, 0.19),
				Vector2(3.94 + drop, 0.05), Vector2(4.42, 0.20),
				Vector2(crest, 0.82), Vector2(crest - 0.04, reach - drop),
				Vector2(4.66 + drop * 0.35, reach + 0.10 - drop), Vector2(4.46, 0.86)]:
			row.append(Vector3(x, yz.x, yz.y))
		rows.append(row)
	for side: int in [-1, 1]:
		var end := PackedVector3Array()
		end.resize(rows[0].size())
		end.fill(Vector3(bay * 2 + side, 4.45, 0.55))
		rows.insert(0 if side < 0 else rows.size(), end)
	skin(rows, [ICE])
	# Two small varied icicles hanging under the eaves on selected bays.
	if posmod(bay, 2) == 0:
		for k: int in 2:
			var ix: float = bay * 2 - 0.45 + k * 0.92
			var ilen: float = 0.24 + 0.12 * absf(sin(bay * 2.3 + k * 1.7))
			peg(0.012, 0.048, ilen, ICE, Vector3(ix, 3.92 - ilen, 0.20), Vector3.ZERO, 4)


func bed(at: Vector3, flowers: RoundKit, mix: int) -> void:
	frame = pose(at)
	flowers.frame = frame
	# Warm weathered timber bed box seated firmly below ground (no floating gap at y = 0).
	plank(Vector3(3.88, 0.52, 3.88), Art.WOOD_DARK, Vector3.UP * 0.12, Vector3.ZERO, 0.38, 0.08)
	plank(Vector3(3.98, 0.26, 3.98), SAND, Vector3.DOWN * 0.02, Vector3.ZERO, 0.06, 0.04)
	for i: int in 4:
		var corner: Vector3 = Vector3(1.6, 0.0, 1.6).rotated(Vector3.UP, i * PI / 2)
		ball(Vector3(0.74, 0.22 + 0.05 * (i % 2), 0.74), SAND, corner, Vector3.ZERO, 6)
	# Friendlier warm-timber & cream coping rim (no teal; cream lip sits at y = 0.68 for test_furrows).
	var rim: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.14, 0.36), Vector2(0.02, 0.44), Vector2(0, 0.59),
			Vector2(0.06, 0.68), Vector2(0.22, 0.68), Vector2(0.3, 0.6), Vector2(0.32, 0.41)]:
		rim.append(_outline(Vector3(3.98, 0, 3.98), 0.47, step.x, step.y))
	skin(rim, [Art.WOOD_DARK, P.WOOD, P.CREAM, P.CREAM, P.CREAM, Art.WOOD_DARK])
	# Brass corner repair bands on the visible outer corners of the timber rim.
	for i: int in [0, 1, 3]:
		var bc: Vector3 = Vector3(1.78, 0.42, 1.78).rotated(Vector3.UP, i * PI / 2)
		peg(0.12, 0.12, 0.16, P.BRASS, bc - Vector3.UP * 0.08, Vector3.ZERO, 5)
	_earth(mix)
	# Sleeping sprouts + grown plants.
	for i: int in 9:
		var p := Vector3(i % 3 - 1 + 0.08 * sin(i), 0.52, floorf(i / 3.0) - 1)
		if i in [1, 3, 8]:
			for j: int in 3:
				_leaf(self, 0.34, 0.18, LEAF if j == 1 else STEM, p, Vector3(0, i * 33 + j * 120, 38 + j * 14))
		_plant(flowers, p, i + mix)
	# Hand-made wooden plant tags with angled birch paddle and flush painted marks (no words).
	for i: int in 2:
		var tag := Vector3(i * 1.86 - 0.93, 0.88, 1.47)
		rod(tag - Vector3.UP * 0.42, tag, 0.032, Art.WOOD_DARK, 5)
		box(Vector3(0.46, 0.055, 0.26), P.CREAM, tag, Vector3(54, 0, 0), 0.018)
		rod(tag + Vector3(-0.14, 0.053, -0.003), tag + Vector3(0.12, 0.053, -0.003), 0.015, Art.WOOD_DARK, 4)
		rod(tag + Vector3(-0.11, -0.019, 0.050), tag + Vector3(0.09, -0.019, 0.050), 0.013, Art.TERRA_DARK, 4)
	frame = Transform3D.IDENTITY


# Dug, damp earth: three wandering rows heaped up at each plant, with crumbs in the furrows.
# Colours blend from corner to corner: dark in the hollows, lighter on the crowns. All of it stays under the rim.
func _earth(mix: int) -> void:
	var across: Array[float] = [-1.7, -1.4, -1.16, -0.94, -0.68, -0.4, -0.12, 0.12, 0.38, 0.64, 0.9, 1.14, 1.4, 1.7]
	var down: Array[float] = [-1.7, -1.46, -1.2, -0.96, -0.72, -0.48, -0.22, 0.04, 0.28, 0.52, 0.78, 1.02, 1.3, 1.7]
	var wide: int = across.size()
	var at := PackedVector3Array()
	var soft := PackedVector3Array()
	var tints := PackedColorArray()
	for z: float in down:
		for x: float in across:
			var inner: float = smoothstep(1.7, 1.3, maxf(absf(x), absf(z)))
			var spot := Vector2(x + 0.06 * sin(z * 7.0 + mix) * inner,
				z + (0.13 * sin(x * 2.3 + z * 1.4 + mix) + 0.04 * sin(x * 6.1 - z * 3.0)) * inner)
			at.append(Vector3(spot.x, _earth_height(spot, mix), spot.y))
			var lie := Vector3(_earth_height(spot - Vector2(0.09, 0), mix) - _earth_height(spot + Vector2(0.09, 0), mix), 0.18,
				_earth_height(spot - Vector2(0, 0.09), mix) - _earth_height(spot + Vector2(0, 0.09), mix))
			soft.append((frame.basis * lie).normalized())
			tints.append(SOIL.lerp(LOAM, smoothstep(0.435, 0.515, at[-1].y)))
	for i: int in down.size() - 1:
		for j: int in wide - 1:
			var a: int = i * wide + j
			for corner: int in [a, a + 1, a + wide, a + 1, a + wide + 1, a + wide]:
				_points[MATTE].append(frame * at[corner])
				_normals[MATTE].append(soft[corner])
				_colors[MATTE].append(tints[corner])
	for i: int in 11:
		var spot := Vector2(1.42 * sin(i * 2.4 + mix), 1.42 * sin(i * 3.7 + 1.0 + mix * 0.5))
		_clod(Vector3(spot.x, _earth_height(spot, mix), spot.y), 0.075 + 0.035 * absf(sin(i * 1.9)), i)


func _earth_height(spot: Vector2, mix: int) -> float:
	var row: float = clampf(roundf(spot.y - 0.1 * sin(spot.x * 2.3 + mix)), -1, 1)
	var off: float = spot.y - 0.1 * sin(spot.x * 2.3 + mix) - row
	var heap: float = exp(-off * off / 0.05) * (0.095 + 0.045 * sin(spot.x * 5.3 + row * 2.2 + mix))
	for i: int in 9:
		var away := spot - Vector2(i % 3 - 1 + 0.08 * sin(i), floorf(i / 3.0) - 1)
		heap = maxf(heap, (0.145 + 0.025 * sin(i * 2.7 + mix)) * exp(-away.length_squared() / 0.075))
	var bank: float = 0.05 * smoothstep(1.35, 1.62, maxf(absf(spot.x), absf(spot.y)))
	return 0.43 + maxf(heap, bank) + 0.012 * sin(spot.x * 4.7 + mix) * sin(spot.y * 5.9)


# A crumb of earth pressed into the soil: five faces, its open foot buried.
func _clod(at: Vector3, r: float, i: int) -> void:
	var foot := PackedVector3Array()
	for j: int in 5:
		foot.append(Vector3(r * (1 + 0.2 * sin(j * 2.6 + i)), 0, 0).rotated(Vector3.UP, j * TAU / 5 + i) + Vector3.DOWN * 0.03)
	var tip := Vector3(0.02 * sin(i), minf(r * 0.85, 0.66 - at.y), 0.02 * cos(i))
	for j: int in 5:
		for p: Vector3 in [tip, foot[(j + 1) % 5], foot[j]]:
			_points[MATTE].append(frame * (at + p))
			_normals[MATTE].append((frame.basis * (p + Vector3.UP * 0.05)).normalized())
			_colors[MATTE].append(LOAM.lightened(0.06) if p == tip else SOIL.lerp(LOAM, 0.5))


# A folded blade with a bent tip.
func _leaf(k: RoundKit, length: float, width: float, tint: Color, at: Vector3, turn: Vector3) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3.ZERO, Vector3(0.42, 0.15, 0.5), Vector3(0.78, 0.18, 0.38), Vector3(1, 0.06, 0)]:
		var mid := Vector3(step.x, step.y, 0) * length
		var edge := Vector3(0, 0.4, 1) * step.z * width
		rows.append(PackedVector3Array([mid + edge, mid, mid + edge.bounce(Vector3.BACK)]))
	_put(rows, pose(at, turn))
	k.skin(rows, [tint], false, MATTE, false, true)


# Four clearly different shapes: tall cupped tulip, bushy star-flowered potato, tiered basil, low ruffled lettuce.
func _plant(k: RoundKit, p: Vector3, i: int) -> void:
	var kind: int = i % 4
	var head := p + Vector3(0.1 * sin(i), 0.89 - kind * 0.14 + 0.1 * cos(i), 0.08 * cos(i))
	if kind == 0:
		# Tulip: slender stem, 2 asymmetric upright sword leaves, tall cupped 4-petal chalice (size.y >= 0.40).
		k.rod(p, head, 0.040, STEM, 5)
		for j: int in 2:
			_leaf(k, 0.72 if j == 0 else 0.62, 0.19, STEM if j == 0 else LEAF, p + Vector3.UP * 0.05, Vector3(0, i * 47 + j * 162, 62 + j * 6))
		for j: int in 4:
			var a: float = j * PI / 2.0 + 0.35 + i * 0.45
			var offset := Vector3.RIGHT.rotated(Vector3.UP, a) * 0.105
			k.ball(Vector3(0.24, 0.42, 0.24), P.RED if j % 2 == 0 else P.BRICK, head + offset, Vector3(0, rad_to_deg(a), -13), 6)
	elif kind == 1:
		# Flowering potato: bushy low-to-mid compound leaves + flat 5-petal cream star blossom with brass center.
		k.rod(p, head - Vector3.UP * 0.03, 0.042, STEM, 5)
		for j: int in 4:
			_leaf(k, 0.48, 0.28, STEM if j % 2 == 0 else LEAF, p.lerp(head, 0.25 + 0.14 * (j % 2)),
				Vector3(0, i * 53 + j * 90, 14 + 6 * (j % 2)))
		for j: int in 5:
			var pa: float = j * TAU / 5.0 + i * 0.45
			k.ball(Vector3(0.27, 0.11, 0.20), P.CREAM, head + Vector3.RIGHT.rotated(Vector3.UP, pa) * 0.175, Vector3(0, rad_to_deg(pa), 0), 5)
		k.ball(Vector3(0.19, 0.14, 0.19), P.BRASS, head + Vector3.UP * 0.05, Vector3.ZERO, 5)
	elif kind == 2:
		# Basil: upright stem with tiered opposite pairs of glossy cupped leaves + organic bushy dome at head.
		k.rod(p, head, 0.038, STEM, 5)
		for tier: int in 2:
			var at_t: Vector3 = p.lerp(head, 0.28 + tier * 0.34)
			for side: int in 2:
				_leaf(k, 0.36, 0.28, LEAF if (tier + side) % 2 == 0 else STEM, at_t, Vector3(0, i * 41 + tier * 90 + side * 180, 26))
		# Plump leafy basil crown right at head (>= 14 LEAF verts, width >= 0.22).
		k.ball(Vector3(0.26, 0.22, 0.26), LEAF, head, Vector3.ZERO, 6)
		k.ball(Vector3(0.16, 0.14, 0.16), LEAF, head + Vector3(0.06 * sin(i), 0.08, 0.06 * cos(i)), Vector3.ZERO, 5)
	else:
		# Lettuce: low wide ruffled rosette of 6 broad outer leaves + plump wide curled heart at head (width >= 0.36).
		k.rod(p, head - Vector3.UP * 0.06, 0.036, STEM, 5)
		for j: int in 6:
			_leaf(k, 0.46, 0.44, STEM if j % 2 == 0 else LEAF, p + Vector3.UP * 0.04, Vector3(0, i * 37 + j * 60, 8 + 5 * (j % 3)))
		k.ball(Vector3(0.40, 0.26, 0.40), LEAF, head, Vector3.ZERO, 7)
		k.ball(Vector3(0.24, 0.18, 0.24), LEAF, head + Vector3(0, 0.07, 0), Vector3.ZERO, 5)


func door(at: Transform3D, is_front: bool = false) -> void:
	frame = at
	# Warm cedar/terracotta panelled wooden door (no teal!).
	plank(Vector3(1.86, 0.13, 2.40), IRON, Vector3(0, 1.08, -0.86), Vector3(90, 0, 0), 0.57)
	plank(Vector3(1.69, 0.13, 2.30), Art.DOOR_TRIM, Vector3(0, 1.08, -0.785), Vector3(90, 0, 0), 0.50)
	plank(Vector3(1.52, 0.13, 2.20), Art.DOOR_WARM, Vector3(0, 1.08, -0.71), Vector3(90, 0, 0), 0.43)
	# Vertical plank grooves & two warm iron strap hinges.
	for px: float in [-0.36, 0.0, 0.36]:
		rod(Vector3(px, 0.16, -0.635), Vector3(px, 1.08, -0.635), 0.018, Art.DOOR_TRIM, 4)
	for hy: float in [0.46, 1.68]:
		box(Vector3(0.44, 0.09, 0.04), IRON, Vector3(-0.50, hy, -0.63), Vector3.ZERO, 0.015)
		ball(Vector3(0.055, 0.055, 0.045), P.BRASS, Vector3(-0.34, hy, -0.61), Vector3.ZERO, 4)
	# Low warm oak threshold strip under the door frame.
	rod(Vector3(-0.74, 0.012, -0.66), Vector3(0.74, 0.012, -0.66), 0.024, Art.WOOD_DARK, 4)
	# Framed round porthole window with cross mullion and shine mark.
	var pane := Vector3(0, 1.6, -0.62)
	ring(0.455, 0.075, IRON, pane, Vector3(90, 0, 0), 10)
	ball(Vector3(0.84, 0.84, 0.18), ICE, pane, Vector3.ZERO, 6)
	rod(pane + Vector3(-0.36, 0, 0.09), pane + Vector3(0.36, 0, 0.09), 0.022, Art.DOOR_TRIM, 4)
	rod(pane + Vector3(0, -0.36, 0.09), pane + Vector3(0, 0.36, 0.09), 0.022, Art.DOOR_TRIM, 4)
	rod(pane + Vector3(-0.18, 0.02, 0.10), pane + Vector3(0.02, 0.22, 0.10), 0.028, P.CREAM, 4)
	# Brass handle.
	tube([Vector3(0.56, 1.11, -0.66), Vector3(0.56, 1.1, -0.49),
		Vector3(0.56, 0.77, -0.49), Vector3(0.56, 0.76, -0.66)], 0.064, P.BRASS, 5)
	# Flat woven welcome mat right inside the house door (y <= 0.026).
	if not is_front:
		box(Vector3(1.18, 0.022, 0.62), Art.OAT, Vector3(0, 0.011, 0.04), Vector3.ZERO, 0.01)
		box(Vector3(0.92, 0.026, 0.40), Art.PLUM, Vector3(0, 0.013, 0.04), Vector3.ZERO, 0.01)


func crank(at: Transform3D) -> void:
	frame = at
	peg(0.16, 0.12, 3.75, IRON, Vector3.DOWN * 0.075, Vector3.ZERO, 8)
	peg(0.18, 0.18, 0.22, P.BRASS, Vector3.DOWN * 0.06, Vector3.ZERO, 7)
	for y: float in [0.61, 2.22, 3.42]:
		peg(0.154, 0.154, 0.11, P.STEEL, Vector3.UP * y, Vector3.ZERO, 6)
	var hub := Vector3(0, 1.38, 0.2)
	ring(0.595, 0.098, P.RED, hub, Vector3(90, 0, 0), 14)
	for i: int in 3:
		var spoke := Vector3.UP.rotated(Vector3.BACK, i * PI / 3) * 0.57
		rod(hub - spoke, hub + spoke, 0.050, P.BRASS, 5)
	peg(0.2, 0.17, 0.37, IRON, hub - Vector3.BACK * 0.18, Vector3(90, 0, 0), 7)
	ball(Vector3(0.23, 0.23, 0.09), P.BRASS, hub + Vector3.BACK * 0.19, Vector3.ZERO, 6)
	peg(0.09, 0.115, 0.49, P.WOOD, Vector3(0, 1.95, 0.2), Vector3(90, 0, 0), 6)
	# Taut pull cord running from the crank drum up toward the roof eaves.
	rod(Vector3(0.14, 1.48, 0.06), Vector3(0.28, 3.68, -0.02), 0.024, P.BRASS, 4)


func furniture(at: Vector3) -> void:
	frame = pose(at)
	var chair: bool = at.x > 8 and at.x < 9
	var wide: bool = at.x == 7
	var r: float = 0.82 if wide else 0.51
	for i: int in 4:
		var foot := Vector3(1, 0, 1).rotated(Vector3.UP, i * PI / 2) * (0.41 if wide else 0.16)
		tube([foot - Vector3.UP * 0.08, foot * 0.85 + Vector3.UP * 0.58], 0.072, Art.WOOD_DARK, 6, 1.35)
	peg(r * 0.78, r, 0.16, P.WOOD, Vector3.UP * 0.49, Vector3.ZERO, 10)
	if chair:
		# Slatted timber backrest with rounded finials + plump plum seat cushion + folded sage throw.
		for x: float in [-0.33, 0.33]:
			rod(Vector3(x, 0.57, -0.35), Vector3(x, 1.34, -0.46), 0.056, Art.WOOD_DARK, 5)
			ball(Vector3(0.11, 0.11, 0.11), Art.WOOD_DARK, Vector3(x, 1.36, -0.465), Vector3.ZERO, 4)
		box(Vector3(0.76, 0.13, 0.08), P.WOOD, Vector3(0, 1.24, -0.44), Vector3(8, 0, 0), 0.02)
		box(Vector3(0.70, 0.11, 0.07), Art.WOOD_LIGHT, Vector3(0, 0.94, -0.40), Vector3(8, 0, 0), 0.02)
		# Soft knitted sage-and-oat shawl draped over one side of the backrest.
		box(Vector3(0.32, 0.34, 0.12), Art.SAGE, Vector3(-0.14, 1.18, -0.43), Vector3(8, 0, 0), 0.03)
		box(Vector3(0.33, 0.06, 0.13), Art.OAT, Vector3(-0.14, 1.06, -0.42), Vector3(8, 0, 0), 0.015)
		# Plump stitched seat cushion + corner tie knots.
		ball(Vector3(0.98, 0.25, 0.96), Art.PLUM, Vector3.UP * 0.67, Vector3.ZERO, 7)
		for sx: float in [-0.32, 0.32]:
			ball(Vector3(0.09, 0.07, 0.09), P.CREAM, Vector3(sx, 0.65, -0.33), Vector3.ZERO, 4)
	elif wide:
		# Cozy round garden table: warm planked tabletop + draped cream/sage runner + teapot, mug & seed book.
		peg(r, r, 0.14, Art.WOOD_LIGHT, Vector3.UP * 0.59, Vector3.ZERO, 12)
		for p_i: int in range(-1, 2):
			box(Vector3(1.28 - absf(p_i) * 0.24, 0.022, 0.32), P.WOOD if p_i == 0 else Art.WOOD_LIGHT.darkened(0.06),
				Vector3(0, 0.735, p_i * 0.36), Vector3.ZERO, 0.008)
		# Draped woven cloth runner over the table edge (kept within 0.82 m radius of table center).
		box(Vector3(0.48, 0.028, 1.38), P.CREAM, Vector3(-0.10, 0.745, 0.0), Vector3.ZERO, 0.012)
		box(Vector3(0.36, 0.032, 1.30), Art.SAGE, Vector3(-0.10, 0.748, 0.0), Vector3.ZERO, 0.01)
		box(Vector3(0.48, 0.24, 0.042), P.CREAM, Vector3(-0.10, 0.62, 0.69), Vector3(-6, 0, 0), 0.014)
		# Chunky terracotta teapot with cream lid collar + cream mug on saucer + garden notebook.
		ball(Vector3(0.36, 0.28, 0.36), Art.TERRA, Vector3(-0.16, 0.88, -0.08), Vector3.ZERO, 6)
		peg(0.10, 0.10, 0.04, P.CREAM, Vector3(-0.16, 0.99, -0.08), Vector3.ZERO, 6)
		ball(Vector3(0.11, 0.09, 0.11), Art.TERRA_DARK, Vector3(-0.16, 1.04, -0.08), Vector3.ZERO, 4)
		tube([Vector3(-0.02, 0.86, -0.08), Vector3(0.12, 0.96, -0.08)], 0.038, Art.TERRA, 4, 0.65)
		ring(0.09, 0.024, Art.TERRA_DARK, Vector3(-0.35, 0.90, -0.08), Vector3(0, 0, 0), 5)
		peg(0.16, 0.17, 0.024, Art.OAT, Vector3(0.28, 0.742, 0.18), Vector3.ZERO, 6)
		peg(0.10, 0.11, 0.18, P.CREAM, Vector3(0.28, 0.76, 0.18), Vector3.ZERO, 6)
		ring(0.055, 0.018, Art.OAT, Vector3(0.39, 0.85, 0.18), Vector3(0, 0, 0), 5)
		box(Vector3(0.34, 0.046, 0.25), Art.PLUM, Vector3(-0.36, 0.766, 0.28), Vector3(0, 18, 0), 0.012)
		rod(Vector3(-0.46, 0.790, 0.24), Vector3(-0.26, 0.790, 0.31), 0.014, P.CREAM, 4)
	else:
		# Radio stool: warm timber top with dark edge band.
		peg(r, r, 0.15, P.WOOD, Vector3.UP * 0.59, Vector3.ZERO, 10)
		ring(r - 0.08, 0.024, Art.WOOD_DARK, Vector3.UP * 0.735, Vector3.ZERO, 8)


func radio(at: Transform3D) -> void:
	frame = at
	# Rounded warm-wood radio cheeks framing an oat fabric speaker grille (lit dial stays at (0, 0.19, 0.39)).
	plank(Vector3(1.24, 0.72, 0.91), Art.WOOD_DARK, Vector3.ZERO, Vector3(90, 0, 0), 0.24, 0.13)
	for sx: float in [-0.56, 0.56]:
		ball(Vector3(0.24, 0.88, 0.70), P.WOOD, Vector3(sx, 0.0, 0.0), Vector3.ZERO, 6)
	# Warm brass bezel bars framing the lit dial at (0, 0.19, 0.39) + small brass feet.
	rod(Vector3(-0.46, 0.305, 0.375), Vector3(0.46, 0.305, 0.375), 0.018, P.BRASS, 4)
	rod(Vector3(-0.46, 0.075, 0.375), Vector3(0.46, 0.075, 0.375), 0.018, P.BRASS, 4)
	for fx: float in [-0.42, 0.42]:
		peg(0.06, 0.07, 0.06, P.BRASS, Vector3(fx, -0.44, 0.22), Vector3.ZERO, 5)
	# Woven oat fabric speaker front below the lit dial.
	box(Vector3(1.02, 0.44, 0.07), Art.OAT, Vector3(0, -0.14, 0.35), Vector3.ZERO, 0.025)
	for x: float in [-0.38, 0.38]:
		peg(0.125, 0.105, 0.14, P.BRASS, Vector3(x, -0.14, 0.37), Vector3(90, 0, 0), 6)
	for i: int in 4:
		var y: float = -0.25 + 0.075 * i
		rod(Vector3(-0.20, y, 0.395), Vector3(0.20, y, 0.395), 0.018, Art.WOOD_DARK, 4)
	for i: int in 3:
		peg(0.078, 0.078, 0.15, P.CREAM, Vector3(i * 0.23 - 0.23, 0.43, 0.15), Vector3.ZERO, 5)
	# Rounded carry handle + crooked telescoping brass aerial.
	tube([Vector3(-0.40, 0.40, -0.10), Vector3(-0.34, 0.68, -0.10),
		Vector3(0.34, 0.68, -0.10), Vector3(0.40, 0.40, -0.10)], 0.048, IRON, 5)
	rod(Vector3(-0.46, 0.38, -0.24), Vector3(-0.62, 1.02, -0.28), 0.020, P.BRASS, 4)
	ball(Vector3(0.08, 0.08, 0.08), P.BRASS, Vector3(-0.62, 1.03, -0.28), Vector3.ZERO, 4)

	# Photo table at (-8, 0, -6.62): wooden table + draped cloth + clay jar with a dried flower beside Winifred's photo.
	frame = pose(Vector3(-8, 0, -6.62))
	plank(Vector3(1.68, 0.16, 0.74), P.WOOD, Vector3.UP, Vector3.ZERO, 0.18)
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.2, 0.2]:
			peg(0.07, 0.09, 1.05, Art.WOOD_DARK, Vector3(x, -0.1, z), Vector3.ZERO, 5)
	# Draped cream & sage cloth runner on the photo table (top at y = 1.082 so WinifredPhoto at 1.08 rests cleanly on it).
	box(Vector3(1.42, 0.016, 0.56), P.CREAM, Vector3(0, 1.076, 0.02), Vector3.ZERO, 0.008)
	box(Vector3(0.42, 0.22, 0.04), Art.SAGE, Vector3(0.42, 0.98, 0.37), Vector3(-8, 0, 0), 0.012)
	# Little terracotta jar with a dried Mars flower (in WOOD_DARK, STRAW & PLUM — never LEAF/STEM).
	peg(0.09, 0.075, 0.20, Art.TERRA, Vector3(0.56, 1.075, 0.04), Vector3.ZERO, 6)
	peg(0.085, 0.085, 0.035, P.CREAM, Vector3(0.56, 1.265, 0.04), Vector3.ZERO, 6)
	rod(Vector3(0.56, 1.27, 0.04), Vector3(0.61, 1.54, 0.02), 0.016, Art.WOOD_DARK, 4)
	rod(Vector3(0.56, 1.27, 0.04), Vector3(0.49, 1.48, 0.08), 0.014, Art.WOOD_DARK, 4)
	ball(Vector3(0.13, 0.13, 0.11), Art.STRAW, Vector3(0.61, 1.55, 0.02), Vector3.ZERO, 4)
	ball(Vector3(0.10, 0.10, 0.09), Art.PLUM, Vector3(0.49, 1.49, 0.08), Vector3.ZERO, 4)


func paving(at: Vector3) -> void:
	frame = pose(at)
	for i: int in 10:
		_flag(Vector2(i * 0.9 - 4.05, 0.03 * sin(i * 2.1)), Vector2(0.82 + 0.06 * sin(i * 3.1), 1.18 + 0.16 * cos(i * 2.3)), i)
	for i: int in 6:
		var away: float = 0.98 + i % 3 * 0.75
		_flag(Vector2(0.05 * sin(i * 5.1), away if i < 3 else -away), Vector2(1.52 + 0.18 * cos(i * 1.7), 0.68 + 0.06 * sin(i * 2.7)), i + 11)
	frame = Transform3D.IDENTITY


## One worn stepping stone of the path: varied sizes, shapes, and warm Mars stone tints.
func _flag(at: Vector2, size: Vector2, i: int) -> void:
	Art.draw_stone(self, at, size, i)
