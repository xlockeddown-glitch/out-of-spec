class_name ServiceTunnelLook
extends DeepDeckLook.Sheet
## Station metalwork. Each sheet becomes one surface, including all its paint.

const STEEL: Color = MoonLook.PHOBOS_WING
const DARK: Color = MoonLook.DARK_METAL
const GOLD: Color = MoonLook.PHOBOS_DECK_EDGE
const PALE: Color = MoonLook.CREAM
const WALK_HALF_M := 1.8
## Which of the near channel's seven lengths is solid plate, under the old coolant.
const SPILL_LENGTH := 2
const LENGTH := PhobosServiceTunnel.HALF_LENGTH_M
const WIDTH := PhobosServiceTunnel.HALF_WIDTH_M
const HIGH := PhobosServiceTunnel.WALL_HEIGHT_M

static var _metal: StandardMaterial3D
static var _fixed: Dictionary[StringName, ArrayMesh] = {}


func attach(parent: Node3D, title: StringName, finish: Material = null) -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = verts
	parts[Mesh.ARRAY_NORMAL] = normals
	parts[Mesh.ARRAY_COLOR] = tints
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_mount(parent, title, mesh, finish)
	return mesh


static func _mount(parent: Node3D, title: StringName, mesh: ArrayMesh, finish: Material) -> void:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.vertex_color_is_srgb = true
		_metal.roughness = 0.75
	var part := TunnelLook.part(mesh, Vector3.ZERO, finish if finish != null else _metal)
	part.name = title
	MoonGround.unseen_by_trail(part)
	parent.add_child(part)


## The tunnel and lift don't change with the day.
static func fixed(parent: Node3D, title: StringName, build: Callable, finish: Material = null) -> void:
	if _fixed.has(title):
		_mount(parent, title, _fixed[title], finish)
		return
	var sheet := ServiceTunnelLook.new()
	build.call(sheet)
	_fixed[title] = sheet.attach(parent, title, finish)


## Rounded plate, measured from the exposed face. The back is against its support.
func panel(at: Vector3, size: Vector2, radius: float, depth: float, tint: Color, face: Vector3 = Vector3.BACK) -> void:
	var across: Vector3 = Vector3.BACK if face == Vector3.UP else Vector3.UP
	var half: Vector2 = size * 0.5 - Vector2.ONE * radius
	var points: Array[Vector3] = []
	var ways: Array[Vector3] = []
	for corner: int in 4:
		var middle: Vector3 = at + Vector3.RIGHT * (half.x if corner in [0, 3] else -half.x) + across * (half.y if corner < 2 else -half.y)
		for j: int in 4:
			var angle: float = (corner + j / 3.0) * PI * 0.5
			var way: Vector3 = Vector3.RIGHT * cos(angle) + across * sin(angle)
			points.append(middle + way * radius)
			ways.append(way)
	var shade: Color = tint.darkened(0.32)
	for i: int in points.size():
		var j: int = (i + 1) % points.size()
		var a: Vector3 = points[i]
		var b: Vector3 = points[j]
		tri(at, a, b, face, face, face, tint, tint, tint)
		if depth > 0.0:
			var c: Vector3 = b - face * depth
			var d: Vector3 = a - face * depth
			var na: Vector3 = (ways[i] + face * 0.24).normalized()
			var nb: Vector3 = (ways[j] + face * 0.24).normalized()
			tri(a, b, c, na, nb, ways[j], tint, tint, shade)
			tri(a, c, d, na, ways[j], ways[i], tint, shade, shade)


## Sweep rings along a planar run. Adjacent lengths share the bisector at a bend.
func pipe(path: Array[Vector3], radius: float, tint: Color, axis: Vector3 = Vector3.BACK, sides: int = 8) -> void:
	var last: Array[Vector3] = []
	for k: int in path.size():
		var along: Vector3 = Vector3.ZERO
		if k > 0:
			along += path[k - 1].direction_to(path[k])
		if k + 1 < path.size():
			along += path[k].direction_to(path[k + 1])
		var across: Vector3 = axis.cross(along).normalized()
		var ring: Array[Vector3] = []
		for i: int in sides:
			var angle: float = TAU * i / sides
			ring.append(axis * cos(angle) + across * sin(angle))
		for i: int in sides:
			var j: int = (i + 1) % sides
			var a: Vector3 = path[k] + ring[i] * radius
			var b: Vector3 = path[k] + ring[j] * radius
			if k == 0 or k == path.size() - 1:
				var end: Vector3 = along if k > 0 else -along
				tri(path[k], a, b, end, end, end, tint, tint, tint)
			if k > 0:
				var c: Vector3 = path[k - 1] + last[j] * radius
				var d: Vector3 = path[k - 1] + last[i] * radius
				tri(a, b, c, ring[i], ring[j], last[j], tint, tint, tint)
				tri(a, c, d, ring[i], last[j], last[i], tint, tint, tint)
		last = ring


func stroke(a: Vector3, b: Vector3, width: float, tint: Color) -> void:
	var side: Vector3 = a.direction_to(b).cross(Vector3.UP) * width * 0.5
	quad(a - side, a + side, b + side, b - side, Vector3.UP, tint)


func sill(at: Vector3, span: float, tint: Color) -> void:
	var start: Vector3 = at - Vector3.RIGHT * span * 0.5
	stroke(start, start + Vector3.RIGHT * span, 0.31, DARK)
	var skew := Vector3(0.085, 0.0, 0.14)
	for i: int in 7:
		var p: Vector3 = start + Vector3((i + 0.5) * span / 7.0, 0.003, 0)
		quad(p - skew, p + skew, p + skew + Vector3.RIGHT * 0.11, p - skew + Vector3.RIGHT * 0.11, Vector3.UP, tint)


static func add(parent: Node3D) -> void:
	fixed(parent, &"TunnelShell", _shell)
	fixed(parent, &"PipesAndVents", _conduits)
	fixed(parent, &"VentLight", _glow, TunnelLook.glow_mat(MoonLook.TUNNEL_VENT_GLOW, 0.85))


static func _shell(s: ServiceTunnelLook) -> void:
	var slate: Color = MoonLook.PHOBOS_DEEP["wall"]
	var span: float = LENGTH * 2.0
	var width: float = WIDTH * 2.0
	s.stroke(Vector3(-LENGTH, -0.17, 0), Vector3(LENGTH, -0.17, 0), width, DARK)
	# The grate has daylight between the bars, with two stringers underneath.
	for side: float in [-1.0, 1.0]:
		DeepDeckLook._bar(s, Vector3(0, -0.105, side * 0.78), Vector3(span, 0.08, 0.11), slate)
		DeepDeckLook._bar(s, Vector3(0, -0.072, side * (WALK_HALF_M - 0.09)), Vector3(span, 0.16, 0.18), STEEL)
		var z: float = side * (WIDTH - 0.6)
		for j: int in 2:
			var cable: Array[Vector3] = []
			for i: int in 15:
				cable.append(Vector3(-LENGTH + i * 2.0, -0.108, z + 0.12 * sin(i * 1.7) - side * j * 0.15))
			s.pipe(cable, 0.055, MoonLook.TUNNEL_PIPE_WARM if j == 0 else slate.lightened(0.28), Vector3.UP, 6)
	for i: int in 14:
		var x: float = -LENGTH + i * 2.0
		DeepDeckLook._bar(s, Vector3(x + 0.07, -0.05, 0), Vector3(0.14, 0.12, WALK_HALF_M * 2.0), slate)
		for side: float in [-1.0, 1.0]:
			DeepDeckLook._bolt(s, Vector3(x + 0.07, 0.01, side * 1.71), 0.06, PALE)
			s.stroke(Vector3(x + 0.22, 0.011, side * 1.71), Vector3(x + 0.66, 0.011, side * 1.71), 0.105, GOLD)
		for side: float in [-1.0, 1.0]:
			DeepDeckLook._bar(s, Vector3(x + 1.07, -0.024, side * 0.69), Vector3(1.86, 0.06, 0.055), slate)
		for j: int in 10:
			var p := Vector3(x + 0.23 + j * 0.186, -0.04, 0)
			var bar: Color = STEEL.lightened(0.09) if (i + j) % 3 == 0 else STEEL
			DeepDeckLook._bar(s, p, Vector3(0.125, 0.08, 3.26), bar)
			var edge := Vector3(0.0625, 0.04, 1.63)
			s.quad(p - edge, p - edge + Vector3.UP * 0.08, p - edge + Vector3(0, 0.08, 3.26), p - edge + Vector3.BACK * 3.26, Vector3.LEFT, slate)
	_channels(s, slate)
	# Old coolant on the near channel's cover plates, dried darker at the rim.
	for i: int in 2:
		var middle := Vector3(-4.1, 0.004 + i * 0.004, 2.5)
		var tint: Color = MoonLook.OLD_COOLANT.darkened(0.35 - i * 0.35)
		for j: int in 28:
			s.tri(middle, middle + _spill(j, i), middle + _spill(j + 1, i), Vector3.UP, Vector3.UP, Vector3.UP, tint, tint, tint)
	for x: float in [-4.8, -3.5]:
		s.stroke(Vector3(x, 0.012, 2.34), Vector3(x + 0.34, 0.012, 2.34), 0.036, STEEL)
	for i: int in 7:
		var x: float = (i - 3) * span / 7.0
		_bulkhead(s, Vector3(x, 0, -WIDTH - 0.32), Vector2(span / 7.0, 0.64), HIGH)
		_bulkhead(s, Vector3(x, 0, WIDTH + 0.25), Vector2(span / 7.0, 0.5), 0.55)
	var bay: float = (width + 1.14) / 3.0
	for i: int in 3:
		_bulkhead(s, Vector3(-LENGTH - 0.32, 0, (i - 1) * bay), Vector2(0.64, bay), HIGH)
	# A full-height observation frame keeps the hatch visible from the southeast.
	var east := Vector3(LENGTH + 0.32, 0, 0)
	_bulkhead(s, east + Vector3.FORWARD * bay, Vector2(0.64, bay), HIGH)
	var window: Vector3 = east + Vector3.BACK * bay * 0.5
	s.panel(window + Vector3.UP * 0.28, Vector2(0.78, bay * 2.0), 0.22, 0.46, slate, Vector3.UP)
	s.panel(window + Vector3.UP * HIGH, Vector2(0.68, bay * 2.0), 0.23, 0.19, STEEL, Vector3.UP)
	s.panel(window + Vector3.UP * (HIGH + 0.018), Vector2(0.45, bay * 2.0 - 0.22), 0.13, 0.02, slate, Vector3.UP)
	s.panel(window + Vector3.UP * (HIGH - 0.18), Vector2(0.73, bay * 2.0), 0.23, 0.12, GOLD, Vector3.UP)
	for z: float in [-1.06, 2.72, 3.55]:
		s.panel(east + Vector3(0, HIGH - 0.29, z), Vector2(0.75, 0.34), 0.14, HIGH - 0.56, STEEL, Vector3.UP)


## The side channels are walked on too, so an open grate lies over the cables, level with the walkway. Slats run
## the other way from the walkway's bars. Two solid plates stand in where the coolant dripped.
static func _channels(s: ServiceTunnelLook, slate: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var middle: float = side * (WALK_HALF_M + WIDTH) * 0.5
		var span: float = WIDTH - WALK_HALF_M
		for i: int in 7:
			var x: float = -LENGTH + 2.0 + i * 4.0
			if side > 0.0 and i == SPILL_LENGTH:
				for half: float in [-1.0, 1.0]:
					s.panel(Vector3(x + half, 0.0, middle), Vector2(1.95, span), 0.09, 0.05, slate, Vector3.UP)
					for bolt: Vector2 in [Vector2(-0.85, -0.56), Vector2(0.85, 0.5)]:
						DeepDeckLook._bolt(s, Vector3(x + half + bolt.x, 0.01, middle + bolt.y), 0.05, STEEL)
				continue
			for j: int in 3:
				DeepDeckLook._bar(s, Vector3(x + (j - 1) * 1.33, -0.026, middle), Vector3(0.09, 0.04, span), slate)
			for j: int in 6:
				var tint: Color = slate.lightened(0.16 if (i + j) % 3 == 0 else 0.1)
				DeepDeckLook._bar(s, Vector3(x, -0.02, middle + (j - 2.5) * 0.235), Vector3(3.94, 0.04, 0.14), tint)


## A point on the edge of the spilled coolant, `inner` for the wet part inside the rim.
static func _spill(step: int, inner: int) -> Vector3:
	var turn: float = TAU * step / 28.0
	var wide: float = 1.0 + 0.13 * sin(turn * 3.0 + 0.8) + 0.08 * sin(turn * 5.0) - 0.1 * inner
	return Vector3(cos(turn) * 1.25 * wide, 0.0, sin(turn) * 0.36 * wide)


static func _bulkhead(s: ServiceTunnelLook, at: Vector3, size: Vector2, high: float) -> void:
	var wall: Color = MoonLook.PHOBOS_DEEP["wall"]
	var cap: Color = MoonLook.PHOBOS_DEEP["cap"]
	var tall: bool = high > 1.0
	var foot: float = 0.27 if tall else 0.13
	var lip: float = 0.27 if tall else 0.18
	s.panel(at + Vector3.UP * foot, size + Vector2.ONE * 0.17, 0.22, foot + 0.18, cap, Vector3.UP)
	s.panel(at + Vector3.UP * (high - lip), size, 0.21, high - lip - foot, wall, Vector3.UP)
	s.panel(at + Vector3.UP * (high - lip * 0.52), size + Vector2.ONE * 0.1, 0.22, lip * 0.55, GOLD, Vector3.UP)
	s.panel(at + Vector3.UP * high, size + Vector2.ONE * 0.05, 0.23, lip * 0.53, wall.lightened(0.13), Vector3.UP)
	s.panel(at + Vector3.UP * (high + 0.018), size - Vector2.ONE * 0.18, 0.11, 0.02, cap, Vector3.UP)
	if tall:
		var rib := Vector2(0.32, 0.83) if size.x > size.y else Vector2(0.83, 0.32)
		s.panel(at + Vector3.UP * (high - lip), rib, 0.12, high - lip - foot, STEEL, Vector3.UP)


const VENTS: Array[float] = [-7.6, -2.2, 3.0, 8.4]


static func _conduits(s: ServiceTunnelLook) -> void:
	for i: int in 2:
		var radius: float = 0.18 if i == 0 else 0.13
		# The lower one runs high enough that the camera sees the whole sign under it.
		var center := Vector3(0, 2.92 - i * 0.44, -WIDTH + 0.34)
		var bend: float = LENGTH - 0.36 - i * 0.49
		var run: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var elbow: Vector3 = center + Vector3(side * (bend - 0.34), -0.34, 0)
			if side < 0.0:
				run.append(Vector3(-bend, 0.18, center.z))
			for j: int in 6:
				var angle: float = PI * 0.1 * (j if side < 0.0 else 5 - j)
				run.append(elbow + Vector3(side * cos(angle), sin(angle), 0) * 0.34)
			if side > 0.0:
				run.append(Vector3(bend, 0.18, center.z))
			var boot := Vector3(side * bend, 0.12, center.z)
			s.pipe([boot, boot + Vector3.UP * 0.3], radius + 0.06, STEEL)
		s.pipe(run, radius, MoonLook.TUNNEL_PIPE_WARM if i == 0 else STEEL, Vector3.BACK, 12)
		for x: float in [-10.0, -5.0, 2.6, 6.4, 11.0]:
			var joint: Vector3 = center + Vector3.RIGHT * x
			var lip := Vector3(0.105, 0, 0)
			s.pipe([joint - lip, joint + lip], radius + 0.05, DARK)
			s.pipe([joint - lip * 0.66, joint + lip * 0.66], radius + 0.065, GOLD)
			s.panel(joint + Vector3.FORWARD * 0.14, Vector2(0.33, 0.49), 0.08, 0.22, MoonLook.STEEL)
		if i == 0:
			for j: int in 6:
				var strip: Vector3 = center + Vector3.RIGHT * (4.1 + j * 0.113)
				s.pipe([strip, strip + Vector3.RIGHT * 0.116], radius + 0.022 + (j % 2) * 0.009, PALE.darkened(0.06 * (j % 3)))
	for x: float in VENTS:
		var vent := Vector3(x, 0.88, -WIDTH + 0.21)
		s.panel(vent, Vector2(1.74, 1.12), 0.19, 0.23, MoonLook.STEEL)
		s.panel(vent + Vector3.BACK * 0.035, Vector2(1.6, 0.96), 0.16, 0.04, DARK)
		for j: int in 4:
			var slat: Vector3 = vent + Vector3(0, -0.27 + 0.18 * j, 0.096)
			s.panel(slat, Vector2(1.46, 0.067), 0.029, 0.052, STEEL)
		for side: float in [-1.0, 1.0]:
			var pin: Vector3 = vent + Vector3(0.75 * side, 0, 0.034)
			s.pipe([pin, pin + Vector3.BACK * 0.032], 0.049, GOLD, Vector3.UP, 6)


static func _glow(s: ServiceTunnelLook) -> void:
	for x: float in VENTS:
		s.panel(Vector3(x, 0.88, -WIDTH + 0.292), Vector2(1.34, 0.78), 0.11, 0.0, PALE)


static func sign(s: ServiceTunnelLook) -> void:
	s.panel(Vector3.BACK * 0.025, Vector2(4.12, 0.68), 0.16, 0.13, GOLD)
	s.panel(Vector3.BACK * 0.055, Vector2(4.0, 0.56), 0.12, 0.04, DARK)


static func ladder(s: ServiceTunnelLook) -> void:
	s.panel(Vector3(0, 0.014, 0.35), Vector2(1.55, 1.22), 0.22, 0.18, MoonLook.STEEL, Vector3.UP)
	s.sill(Vector3(0, 0.02, 0.72), 1.42, GOLD)
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * 0.41, 0, 0)
		s.pipe([foot, foot + Vector3.UP * HIGH], 0.069, STEEL)
		s.pipe([foot, foot + Vector3.UP * 0.23], 0.104, GOLD)
		for y: float in [0.28, 1.55]:
			var p: Vector3 = foot + Vector3.UP * y
			s.pipe([p, p + Vector3.FORWARD * 0.7], 0.054, MoonLook.STEEL, Vector3.UP)
	for i: int in 8:
		var y: float = 0.38 + i * 0.42
		s.pipe([Vector3(-0.41, y, 0), Vector3(0.41, y, 0)], 0.054, GOLD)


static func collar(s: ServiceTunnelLook) -> void:
	var top := Vector3(0, HIGH, -0.04)
	s.panel(top, Vector2(1.76, 1.21), 0.26, 0.24, GOLD, Vector3.UP)
	s.panel(top + Vector3.UP * 0.045, Vector2(1.65, 1.1), 0.22, 0.05, STEEL, Vector3.UP)
	s.panel(top + Vector3.UP * 0.05, Vector2(1.32, 0.79), 0.19, 0.0, DARK, Vector3.UP)
	s.panel(top + Vector3(0.58, -0.115, 0.58), Vector2(0.27, 0.115), 0.05, 0.04, MoonLook.SCREEN_GLOW)


static func hatch(s: ServiceTunnelLook) -> void:
	s.panel(Vector3.UP * 0.006, Vector2(1.94, 1.94), 0.34, 0.17, GOLD, Vector3.UP)
	s.panel(Vector3.UP * 0.012, Vector2(1.74, 1.74), 0.28, 0.01, DARK, Vector3.UP)
	s.panel(Vector3.UP * 0.016, Vector2(1.59, 1.59), 0.25, 0.006, MoonLook.STEEL, Vector3.UP)
	# Recessed handwheel, flush even on the half over the grate.
	for i: int in 24:
		var a := Vector3(cos(i * TAU / 24), 0, sin(i * TAU / 24))
		var b := Vector3(cos((i + 1) * TAU / 24), 0, sin((i + 1) * TAU / 24))
		var top := Vector3.UP * 0.027
		s.quad(top + a * 0.36, top + b * 0.36, top + b * 0.48, top + a * 0.48, Vector3.UP, GOLD)
		if i % 6 == 0:
			s.stroke(Vector3.UP * 0.023, Vector3.UP * 0.023 + a * 0.42, 0.088, GOLD)
	s.pipe([Vector3.UP * 0.018, Vector3.UP * 0.029], 0.14, PALE)
	s.sill(Vector3(0, 0.019, 0.81), 1.54, GOLD)
