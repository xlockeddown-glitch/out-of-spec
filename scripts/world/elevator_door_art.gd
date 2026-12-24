class_name ElevatorDoorArt
extends RefCounted
## Brasswork in the door's own frame. Batch the castings by finish so the
## little details cost vertices, without a draw call for each one.

const GOLD := Color("#efbc61")
const BRONZE := Color("#966037")
const RECESS := Color("#553735")
const PATINA := Color("#43685c")
const DUST := Color("#bb5c3c")
const GLASS := Color("#275064")
const IVORY := Color("#ffe4a1")
const HALF_W: float = ElevatorDoor.WIDE_M * 0.5
const FRONT: float = ElevatorDoor.DEEP_M * 0.5
const OPEN: float = HALF_W - 0.25
const SPRING: float = 2.24
const DIAL := Vector3(0.0, ElevatorDoor.TALL_M - 0.25, 0.31)

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


static func build(door: Node3D) -> void:
	var frame := ElevatorDoorArt.new()
	var leaves := ElevatorDoorArt.new()
	var trim := ElevatorDoorArt.new()
	var glass := ElevatorDoorArt.new()
	var lights := ElevatorDoorArt.new()
	var dial := ElevatorDoorArt.new()
	frame._surround(trim, glass)
	for side: float in [-1.0, 1.0]:
		leaves._leaf(side, trim, glass)
		trim._lantern(side, lights)
	trim._indicator(dial)
	frame._draw(door, "ArchedFrameAndSill", 0.42, 0.38)
	leaves._draw(door, "RibbedLeaves", 0.46, 0.32)
	trim._draw(door, "BrassTrimAndHandles", 0.29, 0.52)
	glass._draw(door, "PortholesAndFanlight", 0.12)
	dial._draw(door, "FloorDial", 0.44, 0.0, 0.10)
	lights._draw(door, "LanternGlass", 0.32, 0.0, 0.19)


func _surround(trim: ElevatorDoorArt, glass: ElevatorDoorArt) -> void:
	var base := Vector3(0.0, SPRING, 0.23)
	var rise: float = ElevatorDoor.TALL_M - SPRING
	_fan(base, HALF_W, rise, BRONZE, -FRONT)
	trim._rail(_arc(base, HALF_W - 0.07, rise - 0.07, PI), 0.069, GOLD)
	trim._rail(_arc(base, HALF_W - 0.20, rise - 0.20, PI), 0.045, ElevatorDoor.BRASS)
	var fan := Vector3(0.0, SPRING + 0.055, 0.254)
	glass._fan(fan, 1.03, 0.55, GLASS)
	trim._rail(_arc(fan, 1.03, 0.55, PI), 0.051, GOLD)
	for i: int in range(1, 8):
		var angle: float = PI * i / 8.0
		trim._rail([fan, fan + Vector3(cos(angle) * 1.03, sin(angle) * 0.55, 0.0)], 0.021, GOLD)
	trim._disc(fan + Vector3.BACK * 0.025, 0.112, GOLD)
	for side: float in [-1.0, 1.0]:
		var x: float = side * (HALF_W - 0.125)
		_panel(Vector3(x, 1.15, 0.0), Vector3(0.25, 2.30, FRONT * 2.0), 0.060, ElevatorDoor.BRASS)
		_panel(Vector3(x, 1.19, 0.30), Vector3(0.16, 1.95, 0.032), 0.048, RECESS)
		for offset: float in [-0.055, 0.055]:
			trim._rail([Vector3(x + offset, 0.18, 0.313), Vector3(x + offset, 2.19, 0.313)], 0.021, GOLD)
		for y: float in [0.155, 2.17]:
			_panel(Vector3(x, y, 0.265), Vector3(0.248, 0.305, 0.16), 0.042, BRONZE)
			trim._panel(Vector3(x, y + 0.067, 0.338), Vector3(0.249, 0.067, 0.045), 0.027, GOLD)
	_panel(Vector3(0.0, SPRING, 0.18), Vector3(2.55, 0.14, 0.235), 0.046, RECESS)
	trim._panel(Vector3(0.0, SPRING, 0.297), Vector3(2.56, 0.064, 0.048), 0.025, GOLD)
	# Raised treads leave narrow, dusty grooves between them.
	_panel(Vector3(0.0, 0.047, 0.067), Vector3(2.51, 0.094, 0.734), 0.03, DUST)
	for i: int in 4:
		trim._panel(Vector3(0.0, 0.093, 0.217 + i * 0.059), Vector3(2.49, 0.032, 0.045), 0.013, GOLD)
	# One call button, with a dark collar and two screw heads.
	var button := Vector3(HALF_W - 0.125, 1.12, 0.362)
	_panel(button - Vector3.BACK * 0.027, Vector3(0.213, 0.468, 0.067), 0.055, BRONZE)
	trim._disc(button, 0.092, GOLD)
	trim._disc(button + Vector3.BACK * 0.022, 0.070, RECESS)
	trim._disc(button + Vector3.BACK * 0.044, 0.049, IVORY)
	for y: float in [-0.17, 0.17]:
		trim._disc(button + Vector3.UP * y, 0.017, GOLD, 8)


func _leaf(side: float, trim: ElevatorDoorArt, glass: ElevatorDoorArt) -> void:
	var x: float = side * (OPEN + 0.027) * 0.5
	var z: float = ElevatorDoor.LEAF_Z_M
	_panel(Vector3(x, 1.133, z), Vector3(OPEN - 0.027, 2.122, 0.10), 0.042, ElevatorDoor.LEAF)
	if side > 0.0:
		_panel(Vector3(0.0, 1.135, z), Vector3(0.096, 2.12, 0.065), 0.018, ElevatorDoor.DARK)
	_panel(Vector3(side * 0.032, 1.13, 0.197), Vector3(0.028, 2.096, 0.034), 0.012, RECESS)
	var center := Vector3(x, 1.13, 0.20)
	trim._rail(_outline(center, 0.535, 0.962, 0.104), 0.029, GOLD)
	_panel(Vector3(x, 0.793, 0.20), Vector3(0.79, 1.027, 0.026), 0.085, BRONZE)
	for i: int in range(-2, 3):
		var height: float = 0.92 - absf(i) * 0.083
		_panel(Vector3(x + i * 0.14, 0.344 + height * 0.5, 0.22), Vector3(0.073, height, 0.055), 0.033, ElevatorDoor.BRASS)
	var eye := Vector3(x, 1.70, 0.224)
	_disc(eye, 0.361, RECESS)
	trim._rail(_arc(eye + Vector3.BACK * 0.026, 0.309, 0.309), 0.05, GOLD)
	glass._disc(eye + Vector3.BACK * 0.024, 0.269, GLASS)
	glass._rail(_arc(eye + Vector3.BACK * 0.05, 0.193, 0.193, 0.94, 1.73, 7), 0.016, Color("#a5d5cb"))
	for i: int in 8:
		var angle: float = TAU * i / 8.0
		trim._disc(eye + Vector3(0.312 * cos(angle), 0.312 * sin(angle), 0.071), 0.017, BRONZE, 8)
	var grip: float = side * 0.184
	for y: float in [0.90, 1.43]:
		trim._disc(Vector3(grip, y, 0.21), 0.081, GOLD)
	trim._rail([Vector3(grip, 0.90, 0.219), Vector3(grip, 0.90, 0.344),
			Vector3(grip, 0.95, 0.398), Vector3(grip, 1.38, 0.398),
			Vector3(grip, 1.43, 0.344), Vector3(grip, 1.43, 0.219)], 0.042, GOLD, true)


func _lantern(side: float, lights: ElevatorDoorArt) -> void:
	var x: float = side * (HALF_W - 0.125)
	var at := Vector3(x, 1.822, 0.39)
	lights._panel(at, Vector3(0.177, 0.318, 0.185), 0.068, IVORY)
	for y: float in [-0.163, 0.163]:
		_panel(at + Vector3.UP * y, Vector3(0.229, 0.086, 0.21), 0.038, BRONZE)
		_panel(at + Vector3.UP * (y * 0.8), Vector3(0.235, 0.037, 0.221), 0.016, GOLD)
	_rail([at + Vector3(0, -0.15, 0.09), at + Vector3(0, 0.15, 0.09)], 0.012, GOLD)


func _indicator(dial: ElevatorDoorArt) -> void:
	_cast(DIAL, _arc(DIAL, 0.25, 0.25), 0.092, 0.018, RECESS)
	_rail(_arc(DIAL, 0.217, 0.217), 0.032, GOLD)
	dial._disc(DIAL, 0.192, IVORY)
	for i: int in 7:
		var angle: float = 0.24 + i * (PI - 0.48) / 6.0
		var dir := Vector3(cos(angle), sin(angle), 0.0)
		_rail([DIAL + dir * 0.126 + Vector3.BACK * 0.022, DIAL + dir * 0.166 + Vector3.BACK * 0.022], 0.009, RECESS)
	_rail([DIAL + Vector3(0.034, -0.042, 0.038), DIAL + Vector3(-0.094, 0.116, 0.038)], 0.014, RECESS)
	_disc(DIAL + Vector3.BACK * 0.042, 0.033, BRONZE)


# Counterclockwise paths as seen from the floor. Include the last point to close a ring.
func _arc(at: Vector3, rx: float, ry: float, span: float = TAU, start: float = 0.0, steps: int = 24) -> Array[Vector3]:
	var path: Array[Vector3] = []
	for i: int in steps + 1:
		var a: float = start + span * i / steps
		path.append(at + Vector3(rx * cos(a), ry * sin(a), 0.0))
	return path


func _outline(at: Vector3, w: float, h: float, radius: float) -> Array[Vector3]:
	var path: Array[Vector3] = []
	for i: int in 4:
		var angle: float = PI * 0.5 * i
		var corner := Vector3(w - radius, h - radius, 0.0)
		corner.x *= 1.0 if i == 0 or i == 3 else -1.0
		corner.y *= 1.0 if i < 2 else -1.0
		path.append_array(_arc(at + corner, radius, radius, PI * 0.5, angle, 2))
	path.append(path[0])
	return path


func _panel(at: Vector3, size: Vector3, radius: float, tint: Color) -> void:
	var front: Vector3 = at + Vector3.BACK * size.z * 0.5
	_cast(front, _outline(front, size.x * 0.5, size.y * 0.5, radius), size.z, radius * 0.72, tint, true)


func _disc(at: Vector3, radius: float, tint: Color, steps: int = 24) -> void:
	var front: Vector3 = at + Vector3.BACK * 0.018
	_cast(front, _arc(front, radius, radius, TAU, 0.0, steps), 0.038, minf(radius * 0.33, 0.016), tint)


# Three rings give a flat face, a polished bevel and an oxidized skirt.
func _cast(at: Vector3, path: Array[Vector3], depth: float, bevel: float, tint: Color, rectangular: bool = false) -> void:
	var center: int = _points.size()
	_vertex(at, Vector3.BACK, tint)
	bevel = minf(bevel, depth * 0.75)
	var count: int = path.size() - 1
	for i: int in count:
		var out: Vector3 = (path[i] - at).normalized()
		# The straight sides of a narrow rib must stay parallel at the bevel.
		if rectangular:
			var angle: float = (i / 3) * PI * 0.5 + (i % 3) * PI * 0.25
			out = Vector3(cos(angle), sin(angle), 0.0)
		var a: int = _points.size()
		var b: int = center + 1 + (i + 1) % count * 3
		_vertex(path[i] - out * bevel, Vector3.BACK, tint)
		_vertex(path[i] - Vector3.BACK * bevel, out, tint.lightened(0.12))
		_vertex(path[i] - Vector3.BACK * depth, out, tint.lerp(PATINA, 0.43))
		_indices.append_array([center, b, a])
		_strip(a, b, 2)


func _fan(at: Vector3, rx: float, ry: float, tint: Color, back: float = 0.23) -> void:
	var center: int = _points.size()
	_vertex(at, Vector3.BACK, tint)
	var path: Array[Vector3] = _arc(at, rx, ry, PI)
	for i: int in path.size():
		var p: Vector3 = path[i]
		var a: int = _points.size()
		var radial: Vector3 = (p - at).normalized()
		_vertex(p, (Vector3.BACK + radial * 0.32).normalized(), tint.lerp(PATINA, 0.26))
		_vertex(Vector3(p.x, p.y, back), radial, PATINA)
		if i > 0:
			_indices.append_array([center, a, a - 2])
			_strip(a - 2, a, 1)


# Half-round moldings lie on a surface. The handles turn out into space
# and need the other half of the section as well.
func _rail(path: Array[Vector3], radius: float, tint: Color, handle: bool = false) -> void:
	var steps: int = 8 if handle else 4
	var closed: bool = path[0].is_equal_approx(path[-1])
	for i: int in path.size():
		var tangent: Vector3 = (path[i] - path[maxi(0, i - 1)]).normalized()
		tangent += (path[mini(i + 1, path.size() - 1)] - path[i]).normalized()
		if closed and (i == 0 or i == path.size() - 1):
			tangent = path[1] - path[-2]
		tangent = tangent.normalized()
		var out: Vector3 = Vector3.RIGHT if handle else tangent.cross(Vector3.BACK)
		var face: Vector3 = out.cross(tangent)
		var a: int = _points.size()
		for j: int in steps + 1:
			var angle: float = j * PI * 0.25
			var normal: Vector3 = out * cos(angle) + face * sin(angle)
			_vertex(path[i] + normal * radius, normal, tint.lerp(BRONZE, 0.37 * absf(cos(angle))))
		if i > 0:
			_strip(a, a - steps - 1, steps)


func _strip(a: int, b: int, steps: int) -> void:
	for i: int in steps:
		_indices.append_array([a + i, b + i, b + i + 1, a + i, b + i + 1, a + i + 1])


func _vertex(p: Vector3, normal: Vector3, tint: Color) -> void:
	var color: Color = tint.lerp(PATINA, 0.78 * (1.0 - smoothstep(0.0, 0.84, p.y)))
	var dust: float = (1.0 - smoothstep(0.14, 0.57, p.y)) * (0.46 + 0.18 * sin(p.x * 27.0))
	_points.append(p)
	_normals.append(normal)
	_colors.append(color.lerp(DUST, dust))


func _draw(parent: Node3D, title: String, rough: float, metal: float = 0.0, glow: float = 0.0) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = rough
	finish.metallic = metal
	if glow > 0.0:
		finish.emission_enabled = true
		finish.emission = ElevatorFloorProps.WARM
		finish.emission_energy_multiplier = glow
	var node := MeshInstance3D.new()
	node.name = title
	node.mesh = mesh
	node.material_override = finish
	parent.add_child(node)
