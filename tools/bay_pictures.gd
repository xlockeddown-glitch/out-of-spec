extends SceneTree
## Run with Forward+ and --script tools/bay_pictures.gd. The card only needs the cutouts.

const SIDES: int = 72
var out: String = "res://assets/ui/bottle_chart"
var view := SubViewport.new()
var stage := Node3D.new()
var camera := Camera3D.new()


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	view.size = Vector2i(1280, 1280)
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(stage)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("#fff0e4")
	camera.environment.ambient_light_energy = 0.45
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -44, 0)
	sun.light_energy = 0.91
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 32
	view.add_child(sun)
	# Wait for the autoloads before loading the world scripts.
	var kit: GDScript = load("res://scripts/world/round_kit.gd")
	var river: GDScript = load("res://scripts/world/river_look.gd")
	var mail: GDScript = load("res://scripts/world/bottle_view.gd")
	var cove: MeshInstance3D = kit.node(stage, "Shore", "chart", _shore.bind(river))
	_water(cove, river)
	await _save(cove, "cove", 11, 0, 49)
	await _save(kit.node(stage, "Tree", "tree", _tree), "tree", 3.6, 1.6, 17)
	for i: int in 3:
		var id: String = ["tall", "twin", "three"][i]
		await _save(kit.node(stage, id, id, _rock.bind(i)), id, 3.6, 1.4, 22)
	var letter: MeshInstance3D = kit.node(stage, "Post", "river_mail", mail._bottle.bind(0), Vector3.ZERO, Vector3(0, 20, -26))
	mail._glass(letter)
	await _save(letter, "bottle", 0.85, 0.24, 17)
	quit()


func _save(piece: Node3D, id: String, span: float, height: float, pitch: float) -> void:
	camera.size = span
	camera.rotation_degrees.x = -pitch
	camera.position = camera.basis.z * 14 + Vector3.UP * height
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = view.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	image = image.get_region(image.get_used_rect())
	image.resize(roundi(image.get_width() / 3.0), roundi(image.get_height() / 3.0), Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	print(id, " ", image.get_size(), " ", error_string(image.save_png(out.path_join(id + ".png"))))
	piece.free()


func _tree(kit: RefCounted) -> void:
	kit.can(0.31, 0.19, 1.7, Color("#994832"), Vector3.ZERO)
	for side: int in [-1, 1]:
		kit.rod(Vector3.UP * 0.54, Vector3(0.72 * side, 1.47, 0.22), 0.13, Color("#ac5a35"))
		kit.ball(Vector3(1.39, 1.44, 1.46), Color("#62ab48"), Vector3(0.56 * side, 1.74, 0))
	kit.box(Vector3(1.85, 1.82, 1.77), Color("#95c840"), Vector3(0, 2.29, -0.1), Vector3(0, 18, -7), 0.83, 0.8)
	kit.ball(Vector3(1.37, 1.28, 1.1), Color("#7cb935"), Vector3(0.05, 1.98, 0.51))
	for p: Vector3 in [Vector3(-0.78, 2.08, 0.62), Vector3(0.3, 2.44, 0.91), Vector3(0.81, 1.79, 0.68)]:
		kit.ball(Vector3.ONE * 0.32, Color("#ff9635"), p)


func _rock(kit: RefCounted, kind: int) -> void:
	var h: float = [2.85, 1.52, 1.08][kind]
	var rows: Array[PackedVector3Array] = []
	for step: Vector3 in [Vector3(0.81, 0, 0), Vector3(1, 0.12, 0), Vector3(0.92, 0.54, 0), Vector3(0.72, 0.88, 0.09), Vector3(0.53, 0.96, 0.05), Vector3(0, 1, 0)]:
		var row := PackedVector3Array()
		for i: int in 7:
			var a: float = TAU * i / 7.0
			row.append(Vector3(step.x * cos(a) + 0.13 * step.y, h * (step.y + step.z * cos(a)), 0.79 * step.x * sin(a)))
		rows.append(row)
	kit.skin(rows, [Color("#53435e"), Color("#746782"), Color("#8d829e"), Color("#b3a5bc"), Color("#cabaca")] as Array[Color])


func _rim(i: int, edge: float, y: float) -> Vector3:
	var a: float = TAU * i / SIDES
	var p := Vector2(cos(a), sin(a))
	var outer: Vector2 = p.sign() * Vector2(pow(absf(p.x), 0.68), pow(absf(p.y), 0.68)) * Vector2(5, 4.2)
	var inner: Vector2 = Vector2(0.48, 0) + p * Vector2(4.1, 2.47) * (1 + 0.07 * sin(5 * a) - 0.06 * cos(3 * a))
	var at: Vector2 = inner.lerp(outer, edge)
	return Vector3(at.x, y, at.y)


func _shore(kit: RefCounted, river: GDScript) -> void:
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0.91, -0.69), Vector2(1, -0.44), Vector2(1, 0), Vector2(0.88, 0.24), Vector2(0.42, 0.27), Vector2(0.1, 0.1), Vector2(-0.03, -0.06)]:
		var row := PackedVector3Array()
		for i: int in SIDES:
			row.append(_rim(i, step.x, step.y))
		rows.append(row)
	kit.skin(rows, [river.WET, river.GROUND, river.SAND, Color("#f2c781"), Color("#e8b779"), river.SAND] as Array[Color])
	for i: int in 5:
		kit.box(Vector3(0.33, 0.17, 1.12), Color("#c57645").lightened(i % 2 * 0.12), Vector3(-4.48 + i * 0.37, 0.35, 0), Vector3(0, 2 - i, 0))
	for z: float in [-0.56, 0.56]:
		kit.can(0.12, 0.12, 0.64, Color("#91452e"), Vector3(-3.12, 0, z))
	for side: int in [-1, 1]:
		for i: int in 7:
			kit.leaf(0.76 + 0.15 * (i % 3), 0.34, Color("#76a52b"), Vector3(side * 4.36, 0.2, 1.23 + 0.15 * i), Vector3(14 * i - 36, 0, 57 - 18 * i))


# Feed the river shader the same distance from shore, current and depth as the world.
func _water(parent: Node3D, river: GDScript) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RG_FLOAT)
	for r: int in 11:
		for i: int in SIDES:
			var edge: float = 0.38 * r
			tool.set_normal(Vector3.UP)
			tool.set_color(river.SHALLOW.lerp(river.DEEP, smoothstep(0.2, 2.2, edge)).srgb_to_linear())
			tool.set_uv(Vector2(edge, i / 3.0))
			tool.set_uv2(Vector2(0, 1 - smoothstep(0, 1.6, edge)))
			tool.set_custom(0, Color(0, 0, 0))
			tool.add_vertex(_rim(i, 0.02, 0).lerp(Vector3.ZERO, r / 10.0))
			if r > 0:
				var a: int = (r - 1) * SIDES + i
				var b: int = (r - 1) * SIDES + (i + 1) % SIDES
				for index: int in [a, b, b + SIDES, a, b + SIDES, a + SIDES]:
					tool.add_index(index)
	var water := MeshInstance3D.new()
	water.mesh = tool.commit()
	var look := ShaderMaterial.new()
	look.shader = river.SOFT
	look.set_shader_parameter(&"moving", 0.0)
	water.material_override = look
	parent.add_child(water)
