extends SceneTree
## godot --windowed --script res://tools/shot_npcs.gd -- /tmp/npcs.png
## Append rill-front, rill-side, rill-back or rill-iso for the keeper lineup.

var _factory: GDScript


func _initialize() -> void:
	_shoot.call_deferred()


func _shoot() -> void:
	# Load after autoloads are available to WalkerModel dependencies.
	_factory = load("res://scripts/npc/npc_figure.gd")
	var stage := Node3D.new()
	root.add_child(stage)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#9b8175")
	plane.material = material
	ground.mesh = plane
	stage.add_child(ground)

	var sky := Environment.new()
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#edefff")
	sky.ambient_light_energy = 0.45
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -12, 0)
	sun.light_energy = 0.52
	sun.light_color = Color("#fff1dc")
	sun.shadow_enabled = true
	stage.add_child(sun)
	var camera := IsoCamera.new()
	camera.environment = sky
	camera.fade_occluders = false
	camera.ortho_size_m = 5.65
	stage.add_child(camera)
	camera.position = Vector3.UP * 1.32 + camera.basis.z * 16.0
	camera.current = true
	var across: Vector3 = camera.basis.x
	var args := OS.get_cmdline_user_args()
	var views := {"rill-front": -135.0, "rill-side": -45.0, "rill-back": 45.0, "rill-iso": -110.0}
	if args.size() > 1 and views.has(args[1]):
		var ids: Array[String] = ["tibby", "rill", "roz"]
		root.msaa_3d = Viewport.MSAA_4X
		camera.size = 2.85
		camera.far = 32.0
		sun.shadow_opacity = 0.56
		sun.rotation_degrees = Vector3(-41, 12, 0)
		sun.light_energy = 0.91
		sun.directional_shadow_max_distance = 20.0
		sky.ssao_enabled = true
		sky.ssao_radius = 0.34
		sky.ssao_intensity = 1.2
		if args[1] != "rill-iso":
			camera.rotation_degrees.x = -9.0
		camera.position = Vector3.UP * 1.1 + camera.basis.z * 10.0
		for i: int in ids.size():
			var figure := _place(stage, ids[i], "neutral", across * (i - 1) * 1.52)
			figure.rotation_degrees.y = views[args[1]]
	else:
		_lineup(stage, camera, across)
	await process_frame
	await RenderingServer.frame_post_draw
	var path: String = args[0] if not args.is_empty() else "user://npcs.png"
	var result: Error = root.get_texture().get_image().save_png(path)
	if result != OK:
		push_error("Cannot save %s (%s)" % [path, error_string(result)])
	quit(result)


func _lineup(stage: Node3D, camera: Camera3D, across: Vector3) -> void:
	var near_row: Vector3 = camera.basis.z.slide(Vector3.UP).normalized() * 2.32
	for i: int in 3:
		_place(stage, _factory.IDS[i], "neutral", across * (i - 1) * 2.85 - near_row)
	var moods: Array[String] = ["happy", "grumpy", "worried", "excited"]
	var ids: Array[String] = ["lin", "bram", "kestrel", "lin"]
	for i: int in 4:
		_place(stage, ids[i], moods[i], across * (i - 1.5) * 2.32 + near_row)


func _place(stage: Node3D, id: String, mood: String, at: Vector3) -> Node3D:
	var figure: Node3D = _factory.make(id)
	figure.position = at
	figure.rotation_degrees.y = -110.0 if mood == "neutral" else -145.0
	figure.set_mood(mood)
	figure.advance(0.24)
	figure.set_process(false)
	stage.add_child(figure)
	return figure
