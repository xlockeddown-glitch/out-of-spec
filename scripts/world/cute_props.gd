extends RefCounted
## Visual trim only. Moving and terrain-seated parts carry their own decorations.

enum Sign { FLIGHT, BEACONS, LIFT, BROKEN }

const INK := Color("#43516B")
const CREAM := Color("#FFE6B6")
const CORAL := Color("#F57951")
const GOLD := Color("#FFBD50")
const MINT := Color("#59EAD4")
const ROSE := Color("#FF6058")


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
