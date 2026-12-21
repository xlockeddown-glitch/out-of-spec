extends RefCounted
## Visual trim only. Moving and terrain-seated parts carry their own decorations.

enum Sign { FLIGHT, BEACONS, LIFT, BROKEN }

const INK := Color("#43516B")
const CREAM := Color("#FFE6B6")
const CORAL := Color("#F57951")
const GOLD := Color("#FFBD50")
const MINT := Color("#59EAD4")
const ROSE := Color("#FF6058")


static var _housings: Dictionary[Vector2, ArrayMesh] = {}
static var _lenses: Dictionary[float, SphereMesh] = {}
static var _panels: Dictionary[Vector3, ArrayMesh] = {}


static func block(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var piece := TunnelLook.part(CuteLook.box_mesh(size, 0.29), at, TunnelLook.flat_mat(color))
	parent.add_child(piece)
	return piece


static func round_part(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, bulb := false) -> MeshInstance3D:
	var mesh: Mesh = TunnelLook.sphere(radius) if bulb else TunnelLook.cylinder(radius, height)
	var piece := TunnelLook.part(mesh, at, TunnelLook.flat_mat(color))
	if bulb:
		piece.scale.y = height / (radius * 2.0)
	parent.add_child(piece)
	return piece


static func lamp(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var lens := round_part(parent, at, radius, radius * 1.85, color, true)
	lens.material_override = TunnelLook.glow_mat(color, 1.55)


static func plate(parent: Node3D, y: float, size: Vector3, color: Color) -> void:
	# Shape the corners before compressing the vertical bevel into a lip.
	var piece := block(parent, Vector3.UP * y, Vector3(size.x, size.z * 0.56, size.z), color)
	piece.scale.y = size.y / (size.z * 0.56)


static func column(post: MeshInstance3D, height: float, width: float, trim: Color) -> void:
	post.mesh = TunnelLook.cylinder(width * 0.41, height)
	post.material_override = TunnelLook.flat_mat(CREAM)
	var foot := Vector3.DOWN * height * 0.5
	round_part(post, foot + Vector3.UP * width * 0.67, width * 0.56, width * 1.34, trim)
	round_part(post, foot + Vector3.UP * width * 0.29, width * 0.79, width * 0.58, INK)
	round_part(post, foot + Vector3.UP * width * 1.28, width * 0.58, width * 0.25, GOLD)
	round_part(post, Vector3.UP * (height - width) * 0.5, width * 0.5, width, trim)


## Keeps a stretched column's trims their own size, at the same distance from its ends.
static func hold_trims(post: MeshInstance3D, height: float) -> void:
	for trim: Node3D in post.get_children():
		if not trim.has_meta(&"held"):
			trim.set_meta(&"held", Vector2(trim.position.y, trim.scale.y))
		var held: Vector2 = trim.get_meta(&"held")
		var end := height * 0.5 * signf(held.x)
		trim.position.y = end - (end - held.x) / post.scale.y
		trim.scale.y = held.y / post.scale.y


static func arch(span: float, width: float) -> Mesh:
	var blank := BoxMesh.new()
	blank.size = Vector3(span, width, width)
	blank.subdivide_width = 23
	var arrays := blank.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in points.size():
		var t := points[i].x * 2.0 / span
		points[i].y += width * (1.0 - t * t)
		normals[i].x += normals[i].y * 4.0 * width * t / span
		normals[i] = normals[i].normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var curved := ArrayMesh.new()
	curved.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return curved


static func header(beam: MeshInstance3D, span: float, width: float, trim: Color, sign_type := Sign.FLIGHT) -> void:
	var flight := sign_type == Sign.FLIGHT
	beam.mesh = arch(span, width) if flight else CuteLook.box_mesh(Vector3(span, width, width), 0.36)
	beam.material_override = TunnelLook.flat_mat(trim)
	var broken := sign_type == Sign.BROKEN
	var light := ROSE if broken else MINT
	for side: int in [-1, 1]:
		var x := side * (span - width) * 0.5
		block(beam, Vector3(x, 0, 0), Vector3(1.24, 1.46, 1.36) * width, INK)
		if flight:
			var brace := block(beam, Vector3(x - side * width, -width * 0.78, 0), Vector3(0.48, 2.86, 0.62) * width, GOLD)
			brace.rotation.z = side * PI * 0.25
			round_part(beam, Vector3(x, width * 0.7, 0), width * 0.4, width * 0.6, GOLD, true)
	if flight:
		var carriage := Vector3.UP * width
		block(beam, carriage, Vector3(3.6, 1.92, 1.56) * width, CREAM)
		round_part(beam, Vector3.ZERO, width * 1.08, width * 0.74, INK)
		round_part(beam, Vector3.DOWN * width * 0.38, width * 0.85, width * 0.72, GOLD, true)
		for face: int in [-1, 1]:
			var center := carriage + Vector3.BACK * face * width * 0.77
			block(beam, center, Vector3(2.96, 1.36, 0.44) * width, INK)
			lamp(beam, center + Vector3.BACK * face * width * 0.22, width * 0.54, MINT)
			for side: int in [-1, 1]:
				block(beam, center + Vector3(side, 0, face * 0.23) * width, Vector3(0.52, 0.24, 0.16) * width, GOLD)
		return
	block(beam, Vector3.ZERO, Vector3(2.9, 1.65, 1.04) * width, CREAM)
	for face: int in [-1, 1]:
		block(beam, Vector3(0, 0, face * 0.53) * width, Vector3(2.56, 1.32, 0.15) * width, INK)
		if sign_type == Sign.BEACONS:
			block(beam, Vector3(0, 0, face * 0.66) * width, Vector3(1.63, 0.57, 0.32) * width, GOLD)
			continue
		for side: int in [-1, 1]:
			var x := 0.0 if broken else side * 0.32
			var mark := block(beam, Vector3(x, 0, face * 0.63) * width, Vector3(0.26, 1.04, 0.13) * width, light)
			mark.rotation.z = side * 0.83
			mark.material_override = TunnelLook.glow_mat(light, 1.3)


static func dock(root: MeshInstance3D) -> void:
	# Keep the original solid box and its transform, including the collision child.
	root.mesh = null
	var frame := Node3D.new()
	root.add_child(frame)
	frame.rotation.y = PI * 0.5
	for side: int in [-1, 1]:
		column(block(frame, Vector3(side * 2.25, -0.2, 0), Vector3.ONE, INK), 3.6, 0.5, INK)
	header(block(frame, Vector3(0, 1.74, 0), Vector3.ONE, INK), 5.0, 0.5, CORAL)


static func rubble(parent: Node3D, at: Vector3, factor: float) -> void:
	var pile := TunnelLook.add_rubble_pile(parent, at, factor)
	for piece: MeshInstance3D in pile.get_children():
		var size := (piece.mesh as BoxMesh).size
		piece.mesh = CuteLook.box_mesh(size, 0.41)
		piece.material_override = TunnelLook.flat_mat(CORAL if size.y > 0.5 else Color("#986E70"))


static func damaged_socket(parent: Node3D) -> void:
	var socket := Vector3(1, 0.29, -1)
	round_part(parent, socket, 0.26, 0.18, INK)
	for i: int in 5:
		var angle := i * 1.13
		var shard := block(parent, socket + Vector3(0.18 * cos(angle), 0.12, 0.18 * sin(angle)), Vector3(0.12, 0.17 + 0.09 * (i % 2), 0.14), CORAL)
		shard.rotation = Vector3(0.42, -angle, 0.36)
	var cable: Array[Vector3] = [Vector3(0.95, 2.1, -1.02), Vector3(0.72, 1.8, -1.2), Vector3(0.7, 1.45, -1.21), Vector3(0.82, 1.18, -1.19), Vector3(0.78, 0.98, -1.18)]
	for i: int in range(1, cable.size()):
		var delta: Vector3 = cable[i] - cable[i-1]
		var wire := round_part(parent, cable[i] - delta * 0.5, 0.043, delta.length() + 0.025, INK)
		wire.quaternion = Quaternion(Vector3.UP, delta.normalized())
	round_part(parent, cable.back(), 0.064, 0.13, GOLD)


static func lift(parent: Node3D, repaired: bool) -> void:
	var trim := CORAL if repaired else Color("#A45C55")
	var signal_color := MINT if repaired else ROSE
	plate(parent, 0.09, Vector3(2.55, 0.18, 2.55), INK)
	plate(parent, 0.18, Vector3(2.39, 0.1, 2.39), trim)
	round_part(parent, Vector3(0, 0.23, 0), 1.09, 0.06, CREAM)
	round_part(parent, Vector3(0, 0.27, 0), 0.98, 0.04, signal_color).material_override = TunnelLook.glow_mat(signal_color, 1.05)
	round_part(parent, Vector3(0, 0.29, 0), 0.84, 0.04, INK)
	for side: int in [-1, 1]:
		var post := block(parent, Vector3(side * 1.04, 1.4, -0.85), Vector3.ONE, INK)
		column(post, 2.6, 0.34, trim)
		if not repaired and side == 1:
			post.rotation_degrees.z = 28
			post.position = Vector3(1.5, 1.21, -1)
		round_part(parent, Vector3(side * 0.89, 0.23, 0.89), 0.12, 0.065, GOLD)
		var bar := block(parent, Vector3(0.27 + side * 0.15 if repaired else 0.27, 0.32, -0.22), Vector3(0.16, 0.08, 0.63), signal_color)
		bar.rotation.y = side * 0.76
		bar.material_override = TunnelLook.glow_mat(signal_color, 1.3)
	var beam := block(parent, Vector3(0, 2.75, -0.89), Vector3.ONE, INK)
	header(beam, 2.55, 0.34, trim, Sign.LIFT if repaired else Sign.BROKEN)
	if not repaired:
		beam.rotation_degrees.z = -14
		beam.position.y = 2.4
		damaged_socket(parent)
		rubble(parent, Vector3(1.07, 0.21, -0.65), 0.42)
	parent.add_child(TunnelLook.label("LIFT" if repaired else "LIFT: BROKEN", Vector3(0 if repaired else 0.76, 3.78, -1), signal_color))


static func marker(post: MeshInstance3D, cap: MeshInstance3D) -> void:
	post.mesh = TunnelLook.cylinder(0.068, 2.4)
	cap.mesh = TunnelLook.sphere(0.17)
	for y: float in [-1.05, 1.06]:
		round_part(post, Vector3(0, y, 0), 0.105, 0.29, INK)
	round_part(cap, Vector3(0, -0.13, 0), 0.17, 0.09, CREAM)
	round_part(cap, Vector3(0, 0.14, 0), 0.16, 0.1, CORAL, true)


static func rack(parent: Node3D) -> void:
	plate(parent, 0.1, Vector3(2, 0.2, 0.84), INK)
	plate(parent, 0.22, Vector3(1.94, 0.12, 0.78), CORAL)
	for side: int in [-1, 1]:
		column(block(parent, Vector3(side * 0.85, 0.82, 0), Vector3.ONE, INK), 1.35, 0.2, INK)
	header(block(parent, Vector3(0, 1.57, 0), Vector3.ONE, INK), 2.05, 0.23, CORAL, Sign.BEACONS)


static func pad(parent: Node3D) -> void:
	round_part(parent, Vector3(0, 0.06, 0), 0.82, 0.12, INK)
	round_part(parent, Vector3(0, 0.12, 0), 0.69, 0.07, CORAL)
	round_part(parent, Vector3(0, 0.16, 0), 0.51, 0.05, MINT)
	round_part(parent, Vector3(0, 0.18, 0), 0.38, 0.05, INK)
	for i: int in 4:
		var angle := PI * 0.5 * i
		round_part(parent, Vector3(cos(angle) * 0.61, 0.16, sin(angle) * 0.61), 0.084, 0.12, GOLD, true)


static func beacon(parent: Node3D, x: float, stored: bool) -> void:
	var base := Vector3(x, 0.28 if stored else 0.0, 0)
	var height := 0.72 if stored else 1.44
	var r := 0.15 if stored else 0.24
	round_part(parent, base + Vector3.UP * 0.06, 0.19 if stored else 0.42, 0.12, INK)
	round_part(parent, base + Vector3.UP * 0.15, r, 0.15, GOLD)
	round_part(parent, base + Vector3.UP * height * 0.5, r * 0.48, height * 0.72, CREAM)
	var top := base + Vector3.UP * height
	round_part(parent, top - Vector3.UP * r, r, r, CORAL)
	round_part(parent, top - Vector3.UP * r * 0.67, r * 1.1, r * 0.4, INK)
	lamp(parent, top, r, MINT)
	round_part(parent, top + Vector3.UP * r * 0.85, r * 0.7, r * 0.45, GOLD, true)


# The same little lantern repeats along every road. Turn the painted housing as
# one mesh and keep the glass separate so Head still owns the day/night switch.
static func lantern(pole: MeshInstance3D, head: MeshInstance3D, height: float, diameter: float) -> void:
	var key := Vector2(height, diameter)
	var r := diameter * 0.5
	if not _housings.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Height above the foot, radius in lens units, colour up to this ring.
		var rings := [
			[0.0, 0.94, INK], [0.09, 0.94, INK], [0.14, 0.78, INK],
			[0.29, 0.66, CORAL], [0.33, 0.63, GOLD], [0.36, 0.43, GOLD],
			[height - 0.09, 0.39, CREAM], [height - 0.06, 0.73, INK],
			[height, 0.91, INK], [height + r * 0.32, 0.95, GOLD],
			[height + r * 0.32, 0.0, GOLD], [height + r * 1.62, 0.0, INK],
			[height + r * 1.62, 1.0, INK], [height + r * 1.78, 1.0, CORAL],
			[height + r * 2.05, 0.78, CORAL], [height + r * 2.19, 0.42, CORAL],
			[height + r * 2.19, 0.24, CORAL], [height + r * 2.37, 0.19, GOLD],
			[height + r * 2.41, 0.0, GOLD],
		]
		for i: int in range(1, rings.size()):
			var a := Vector2(rings[i - 1][1] * r, rings[i - 1][0] - height * 0.5)
			var b := Vector2(rings[i][1] * r, rings[i][0] - height * 0.5)
			if a.x == 0 and b.x == 0:
				continue
			var normal := (b - a).orthogonal().normalized()
			surface.set_color(rings[i][2])
			for j: int in 16:
				for k: int in [0, 1, 2, 2, 1, 3]:
					var angle := TAU * (j + k % 2) / 16.0
					var radial := Vector3(cos(angle), 0, sin(angle))
					var point := a if k < 2 else b
					surface.set_normal(radial * normal.x + Vector3.UP * normal.y)
					surface.add_vertex(radial * point.x + Vector3.UP * point.y)
		surface.index()
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		surface.set_material(paint)
		_housings[key] = surface.commit()
	if not _lenses.has(r):
		var lens := TunnelLook.sphere(r)
		lens.radial_segments = 16
		lens.rings = 8
		_lenses[r] = lens
	pole.mesh = _housings[key]
	head.mesh = _lenses[r]


# A thin board needs a generous corner radius independent of the thickness.
# Sweep the rounded perimeter from the front lip to the back, keeping the
# parent's axes and scale intact for lettering, hardware and terrain settling.
static func panel(size: Vector3) -> ArrayMesh:
	if _panels.has(size):
		return _panels[size]
	var horizontal := size.y < size.z
	var half := Vector2(size.x, size.z if horizontal else size.y) * 0.5
	var depth := (size.y if horizontal else size.z) * 0.5
	var radius := minf(half.x, half.y) * 0.46
	var lip := minf(depth * 0.84, radius * 0.42)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	const STEPS := 6
	const RING := 4 * (STEPS + 1)
	for row: int in 6:
		var angle: float = [PI / 2, PI / 4, 0.0, 0.0, -PI / 4, -PI / 2][row]
		var z := (depth - lip) * (1 if row < 3 else -1) + lip * sin(angle)
		for corner: int in 4:
			var center := (half - Vector2.ONE * radius) * Vector2.from_angle((corner + 0.5) * PI * 0.5).sign()
			for j: int in STEPS + 1:
				var radial := Vector2.from_angle((corner + float(j) / STEPS) * PI * 0.5)
				var xy := center + radial * (radius - lip + lip * cos(angle))
				var n := radial * cos(angle)
				var i := points.size()
				points.append(Vector3(xy.x, z, -xy.y) if horizontal else Vector3(xy.x, xy.y, z))
				normals.append(Vector3(n.x, sin(angle), -n.y) if horizontal else Vector3(n.x, n.y, sin(angle)))
				if row > 0:
					var next := row * RING + (i + 1) % RING
					indices.append_array([i - RING, next - RING, i, i, next - RING, next])
	for i: int in range(1, RING - 1):
		indices.append_array([0, i + 1, i, RING * 5, RING * 5 + i, RING * 5 + i + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_panels[size] = mesh
	return mesh


static func plaque(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var piece := TunnelLook.part(panel(size), at, TunnelLook.flat_mat(color))
	parent.add_child(piece)
	return piece


static func farm_post(post: MeshInstance3D, height: float, width: float) -> void:
	column(post, height, width, CORAL)
	# The trim closes both ends. Overlapping caps flicker in close views.
	var shaft := post.mesh as CylinderMesh
	shaft.cap_top = false
	shaft.cap_bottom = false


static func sign(pole: MeshInstance3D, board: MeshInstance3D, height: float, size: Vector3) -> void:
	# End the sleeve just inside the rim, clear of the original text plane.
	pole.mesh = null
	var stem := height - size.y - 0.044
	var sleeve := round_part(pole, Vector3.DOWN * (height - stem) * 0.5, 0.085, stem, CREAM)
	farm_post(sleeve, stem, 0.2)
	board.mesh = panel(size)
	plaque(board, Vector3(0, 0, -0.064), size + Vector3(0.13, 0.1, 0.09), CORAL)
	for side: int in [-1, 1]:
		round_part(board, Vector3(side * (size.x * 0.5 + 0.015), 0, 0.012), 0.036, 0.072, GOLD, true)


static func arrow_trim(arrow: Node3D) -> void:
	for bar: MeshInstance3D in arrow.get_children():
		var size := (bar.mesh as BoxMesh).size
		bar.mesh = CuteLook.box_mesh(Vector3(size.x, 0.075, size.z), 0.45)
		bar.material_override = TunnelLook.flat_mat(GOLD)


static func _hide_boxes(parent: Node3D) -> void:
	for child: Node in parent.get_children():
		if child is CSGBox3D:
			child.hide()


static func tunnel(mouth: StaticBody3D) -> void:
	var scene := load("res://assets/voxels_cute/tunnel_mouth.glb") as PackedScene
	if scene != null:
		_hide_boxes(mouth)
		mouth.add_child(scene.instantiate())


static func gate_leaf(leaf: MeshInstance3D, side: float) -> void:
	leaf.mesh = panel(Vector3(1.9, 2.8, 0.18))
	leaf.material_override = TunnelLook.flat_mat(INK)
	for face: float in [-1.0, 1.0]:
		plaque(leaf, Vector3(0, 0, face * 0.097), Vector3(1.66, 2.48, 0.075), Color("#528B92"))
		for y: float in [-0.85, 0.85]:
			block(leaf, Vector3(side * 0.56, y, face * 0.15), Vector3(0.85, 0.25, 0.16), GOLD)
			round_part(leaf, Vector3(side * 0.32, y, face * 0.22), 0.072, 0.145, INK, true)
			var stripe := block(leaf, Vector3(-side * 0.33, y * 0.47, face * 0.15), Vector3(0.92, 0.18, 0.065), CREAM)
			stripe.rotation.z = side * signf(y) * 0.65


static func gate_lock(leaves: Node3D) -> void:
	# The badge belongs to Leaves so the entire opening clears when unlocked.
	for face: float in [-1.0, 1.0]:
		var badge := Vector3(0, 1.4, face * 0.2)
		round_part(leaves, badge, 0.54, 0.18, CORAL).rotation.x = PI * 0.5
		round_part(leaves, badge + Vector3.BACK * face * 0.09, 0.43, 0.09, GOLD).rotation.x = PI * 0.5
		round_part(leaves, badge + Vector3(0, 0.09, face * 0.14), 0.146, 0.06, INK).rotation.x = PI * 0.5
		block(leaves, badge + Vector3(0, -0.1, face * 0.14), Vector3(0.128, 0.26, 0.06), INK)


static func cal_pad(pad_area: Area3D, entrance: bool) -> void:
	_hide_boxes(pad_area)
	# Each layer's top stands 12 mm over the last. Closer than a centimetre, they flicker.
	plaque(pad_area, Vector3.UP * 0.017, Vector3(4, 0.034, 4), INK)
	plaque(pad_area, Vector3.UP * 0.0355, Vector3(3.94, 0.021, 3.94), CORAL)
	plaque(pad_area, Vector3.UP * 0.048, Vector3(3.61, 0.02, 3.61), CREAM)
	round_part(pad_area, Vector3.UP * 0.064, 1.29, 0.012, Color("#589599"))
	round_part(pad_area, Vector3.UP * 0.076, 1.16, 0.012, Color("#FFE2A4"))
	for i: int in 4:
		var angle := PI * 0.5 * i
		var stud := Vector3(cos(angle), 0, sin(angle)) * 1.59
		round_part(pad_area, stud + Vector3.UP * 0.061, 0.13, 0.018, GOLD)
	if entrance:
		for side: float in [-1.0, 1.0]:
			for z: float in [-0.32, 0.31]:
				var bar := block(pad_area, Vector3(side * 0.31, 0.086, z), Vector3(0.89, 0.018, 0.23), INK)
				bar.rotation.y = -side * 0.61
	else:
		round_part(pad_area, Vector3.UP * 0.088, 0.42, 0.012, CORAL)
		for i: int in 4:
			var angle := PI * 0.5 * i
			var tick := Vector3(cos(angle), 0, sin(angle)) * 0.8
			block(pad_area, tick + Vector3.UP * 0.086, Vector3(0.34, 0.018, 0.16), INK).rotation.y = -angle


static func marker_deck(slab: MeshInstance3D, size: Vector3) -> void:
	slab.mesh = panel(size)
	slab.material_override = TunnelLook.flat_mat(CORAL)
	var y := size.y * 0.5
	plaque(slab, Vector3.UP * y, Vector3(size.x - 0.33, 0.025, size.z - 0.33), CREAM)
	for side: float in [-1.0, 1.0]:
		block(slab, Vector3(side * 1.1, y + 0.019, 0), Vector3(0.15, 0.022, 2.7), GOLD)
		for end: float in [-1.0, 1.0]:
			round_part(slab, Vector3(side * 1.38, y + 0.019, end * 1.32), 0.102, 0.024, INK)


static func parking_mark(board: MeshInstance3D, depth: float) -> void:
	for face: float in [-1.0, 1.0]:
		var mark := Label3D.new()
		mark.text = "P"
		mark.font_size = 64
		mark.pixel_size = 0.009
		mark.outline_size = 0
		mark.modulate = CREAM
		mark.position.z = depth + 0.005 if face > 0 else -depth - 0.15
		mark.rotation.y = 0.0 if face > 0 else PI
		board.add_child(mark)


static func notice_board(board: Node3D) -> void:
	for child: Node in board.get_children():
		if child is MeshInstance3D:
			child.hide()
	for side: float in [-1.0, 1.0]:
		farm_post(block(board, Vector3(side * 0.82, 0.8, 0), Vector3.ONE, INK), 1.6, 0.19)
	plaque(board, Vector3(0, 1.12, 0), Vector3(1.94, 1.04, 0.18), INK)
	var canopy := block(board, Vector3(0, 1.66, 0), Vector3.ONE, CORAL)
	canopy.mesh = arch(2.12, 0.21)
	for side: float in [-1.0, 1.0]:
		var note := plaque(board, Vector3(side * 0.37, 1.12 - side * 0.075, 0.115), Vector3(0.55, 0.61, 0.045), CREAM)
		note.rotation.z = side * 0.11
		round_part(note, Vector3(0, 0.23, 0.04), 0.062, 0.124, GOLD if side > 0 else CORAL, true)
		for line: int in 3:
			block(note, Vector3(0, 0.065 - line * 0.1, 0.025), Vector3(0.34 - line * 0.04, 0.032, 0.012), INK)


static func tool_rack(piece: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var post := round_part(piece, Vector3(side * 0.61, 0.55, 0), 0.085, 1.1, CREAM)
		round_part(post, Vector3.DOWN * 0.49, 0.13, 0.12, INK)
	plaque(piece, Vector3.UP * 0.18, Vector3(1.4, 0.13, 0.52), GOLD)
	plaque(piece, Vector3.UP * 1.06, Vector3(1.44, 0.18, 0.56), CORAL)
	plaque(piece, Vector3(0, 0.62, -0.13), Vector3(1.22, 0.81, 0.12), Color("#518888"))
	var reel := Vector3(-0.26, 0.59, 0.1)
	round_part(piece, reel, 0.32, 0.3, INK).rotation.x = PI * 0.5
	round_part(piece, reel + Vector3.BACK * 0.16, 0.275, 0.065, CREAM).rotation.x = PI * 0.5
	round_part(piece, reel + Vector3.BACK * 0.21, 0.11, 0.09, GOLD, true)
	for i: int in 3:
		var angle := i * TAU / 3
		var hole := reel + Vector3(0.17 * cos(angle), 0.17 * sin(angle), 0.2)
		round_part(piece, hole, 0.051, 0.026, INK).rotation.x = PI * 0.5
	round_part(piece, Vector3(0.31, 0.71, 0.11), 0.054, 0.53, GOLD)
	block(piece, Vector3(0.31, 0.46, 0.11), Vector3(0.39, 0.16, 0.17), INK)
	round_part(piece, Vector3(0.31, 0.84, 0.11), 0.069, 0.19, CORAL)


static func ice_post(post: MeshInstance3D) -> void:
	column(post, 3.0, 0.4, CORAL)
	round_part(post, Vector3.UP * 1.24, 0.27, 0.13, INK)
	round_part(post, Vector3.UP * 1.43, 0.23, 0.4, GOLD, true)


static func ice_ramp(wall: Node3D, slab: MeshInstance3D) -> void:
	# Roll the edges of each stratum and its frost seams in place.
	for band: MeshInstance3D in wall.get_children():
		band.mesh = panel(band.mesh.get_aabb().size)
		for seam: MeshInstance3D in band.get_children():
			seam.mesh = panel(seam.mesh.get_aabb().size)
	slab.mesh = panel(slab.mesh.get_aabb().size)
	# The terrain rises above the slab here. A frost shelf meets the arch.
	var shelf := plaque(wall, Vector3(0, 1.16, 2.05), Vector3(3.48, 0.39, 2.45), IceLook.ICE_BLUE)
	shelf.rotation_degrees.x = 3.0
	plaque(shelf, Vector3(0, 0.18, 0), Vector3(3.27, 0.09, 2.28), IceLook.ICE_PALE)
	for side: float in [-1.0, 1.0]:
		round_part(wall, Vector3(side * 1.65, 2.39, -0.05), 0.8, 0.52, IceLook.FROST_WHITE, true)
		round_part(wall, Vector3(side * 1.88, 1.12, 1.29), 0.51, 0.65, IceLook.ICE_PALE, true)

	# Nested blue hollows behind an uneven, snow-capped rim.
	plaque(wall, Vector3(0, 1.18, 0.81), Vector3(3.68, 2.32, 0.24), IceLook.ICE_DEEP)
	plaque(wall, Vector3(0, 1.03, 0.96), Vector3(3.08, 2.06, 0.18), Color("#385577"))
	for i: int in 9:
		var a := PI * i / 8.0
		var center := Vector3(1.86 * cos(a), 0.72 + 1.65 * sin(a), 0.8)
		var radius := 0.49 + 0.06 * cos(5.0 * a)
		var ice := round_part(wall, center, radius, 1.45, IceLook.GLACIER_CYAN if i % 2 else IceLook.ICE_BLUE, true)
		ice.rotation.z = a
		if i >= 2 and i <= 6:
			round_part(wall, center + Vector3(0, 0.34, -0.15), 0.76, 0.54, IceLook.FROST_WHITE, true)
