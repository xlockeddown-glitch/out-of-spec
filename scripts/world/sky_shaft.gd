class_name SkyShaft
extends MultiMeshInstance3D
## Daylight falling through a hole in a cave's roof: brightest at the hole, soft at the sides,
## a little aslant and streaky, thinning toward a soft pool on the floor. The node itself is the
## dust that hangs in it, which drifts a hand's breadth, or not at all with reduced effects.
## Nothing here writes depth, and all of it is drawn before other see-through things, so it can't
## hide a find or its label. All numbers are [PLACEHOLDER].

const LEAN: float = 0.16  # meters aside per meter up
const COLUMNS: int = 20
const ROWS: int = 9
const SPREAD: float = 1.25  # the light's edge at the floor, in pool radii
const DRIFT_M: float = 0.10
const DRIFT_SPEED: float = 0.22

var _time: float = 0.0
var _still: bool = false


## `strength` is the alpha at the hole, `pool` the one in the middle of the floor's pool.
static func add_to(parent: Node3D, tint: Color, radius: float, high: float, strength: float, pool: float, motes: int) -> void:
	_sheet(parent, "Beam", _beam_mesh(radius, high), Color(tint, strength), Vector3.ZERO, BaseMaterial3D.BILLBOARD_FIXED_Y)
	_sheet(parent, "Pool", _disc_mesh(radius * 1.3, 0.55), Color(tint, pool), Vector3.UP * 0.035)
	var dust := SkyShaft.new()
	dust.name = "Motes"
	dust._scatter(tint, radius, high, motes)
	parent.add_child(dust)


static func _sheet(parent: Node3D, part: String, mesh: Mesh, color: Color, at: Vector3, turn: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_DISABLED) -> void:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh
	node.material_override = _light(color, turn)
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _light(color: Color, turn: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var light := StandardMaterial3D.new()
	light.albedo_color = color
	light.vertex_color_use_as_albedo = true
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	light.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	light.billboard_mode = turn
	light.billboard_keep_scale = true
	light.render_priority = -1
	return light


## How bright the beam is `across` it (-1 to 1) and `up` it (0 at the floor, 1 at the hole).
static func beam_alpha(across: float, up: float) -> float:
	var side: float = pow(maxf(1.0 - across * across, 0.0), 1.6)
	# Three soft streaks that shift a little on the way down.
	var streak: float = 0.80 + 0.20 * sin(across * 7.5 + 1.1 + up * 0.8) * cos(across * 3.1 - 0.6)
	# The very top rounds off, or the light would end in a ruled line in the air.
	var hole: float = 1.0 - smoothstep(0.80, 1.0, up + 0.10 * across * across)
	return side * streak * hole * lerpf(0.26, 1.0, pow(up, 1.35))


## One sheet that always turns to the camera: a round tube would show its outline.
static func _beam_mesh(radius: float, high: float) -> ArrayMesh:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for row: int in ROWS + 1:
		var up: float = float(row) / ROWS
		up = 1.0 - pow(1.0 - up, 1.5)  # rows lie closer at the top, which changes fastest
		for column: int in COLUMNS + 1:
			var across: float = column * 2.0 / COLUMNS - 1.0
			points.append(Vector3(across * radius * lerpf(SPREAD, 0.72, up) + LEAN * high * up, high * up + 0.05, 0.0))
			colors.append(Color(1, 1, 1, beam_alpha(across, up)))
			if row < ROWS and column < COLUMNS:
				var i: int = row * (COLUMNS + 1) + column
				order.append_array([i, i + COLUMNS + 1, i + 1, i + 1, i + COLUMNS + 1, i + COLUMNS + 2])
	return _mesh(points, colors, order)


## A flat patch, `firm` of its radius bright, with an uneven edge that fades to nothing.
static func _disc_mesh(radius: float, firm: float) -> ArrayMesh:
	const SIDES: int = 28
	const RINGS: int = 6
	var points: PackedVector3Array = [Vector3.ZERO]
	var colors: PackedColorArray = [Color.WHITE]
	var order := PackedInt32Array()
	for ring: int in RINGS:
		var out: float = (ring + 1.0) / RINGS
		for side: int in SIDES:
			var way: float = TAU * side / SIDES
			var wobble: float = 1.0 + out * (0.07 * sin(way * 3.0 + 0.7) + 0.05 * sin(way * 5.0))
			points.append(Vector3(cos(way) * 1.08, 0, sin(way) * 0.94) * radius * out * wobble)
			colors.append(Color(1, 1, 1, 1.0 - smoothstep(firm * 0.3, 1.0, out)))
			var next: int = (side + 1) % SIDES
			var here: int = 1 + ring * SIDES
			if ring == 0:
				order.append_array([0, here + side, here + next])
			else:
				var inner: int = here - SIDES
				order.append_array([inner + side, here + side, here + next, inner + side, here + next, inner + next])
	return _mesh(points, colors, order)


static func _mesh(points: PackedVector3Array, colors: PackedColorArray, order: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _scatter(tint: Color, radius: float, high: float, motes: int) -> void:
	var points: PackedVector3Array = [Vector3.ZERO]
	var colors: PackedColorArray = [Color.WHITE]
	var order := PackedInt32Array()
	for side: int in 7:
		points.append(Vector3(cos(TAU * side / 7.0), sin(TAU * side / 7.0), 0.0))
		colors.append(Color(1, 1, 1, 0.15))
		order.append_array([0, side + 1, (side + 1) % 7 + 1])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _mesh(points, colors, order)
	multimesh.instance_count = motes
	for i: int in motes:
		var pick := Vector3(fposmod(i * 0.618, 1.0), fposmod(i * 0.755 + 0.13, 1.0), fposmod(i * 0.570 + 0.4, 1.0))
		# Low ones are easier to see against the dark, so more of them hang there.
		var up: float = 0.35 + minf(high * 0.86, 4.6) * pow(pick.y, 1.2)
		var out: Vector3 = Vector3(cos(pick.x * TAU), 0, sin(pick.x * TAU)) * radius * 0.85 * sqrt(pick.z)
		var size: float = 0.026 + 0.03 * fposmod(i * 0.414, 1.0)
		# The beam leans to the camera's right, which is this way on the floor.
		var lean: Vector3 = Vector3(1, 0, -1).normalized() * LEAN * up
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), out + lean + Vector3.UP * up))
	material_override = _light(Color(tint.lightened(0.5), 0.75), BaseMaterial3D.BILLBOARD_ENABLED)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _enter_tree() -> void:
	var bus: Object = GameSettings.bus()
	if not bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.connect(&"reduced_effects_changed", set_reduced_effects)
	set_reduced_effects(GameSettings.reduced_effects())


func _exit_tree() -> void:
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.disconnect(&"reduced_effects_changed", set_reduced_effects)


func set_reduced_effects(enabled: bool) -> void:
	_still = enabled
	set_process(not enabled)
	if enabled:
		position = Vector3.ZERO


func _process(delta: float) -> void:
	if _still:
		return
	_time += delta * DRIFT_SPEED
	position = Vector3(sin(_time * 1.3), sin(_time), sin(_time * 0.7) * 0.6) * DRIFT_M
