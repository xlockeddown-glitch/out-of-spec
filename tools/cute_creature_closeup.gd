extends SceneTree
## Lane 358 close-ups: the four creatures on clay ground.
##   godot --path . --resolution 1200x700 --script res://tools/cute_creature_closeup.gd -- out=<abs png> [set=spiders]
## The game has one look, so there is no look argument.
var NAMES: Array = ["dome_hen", "dome_goat", "dome_rabbit", "live_tarantula"]
const SPIDERS: Array = ["live_tarantula", "curlyhair", "mexican_redknee", "brazilian_black"]
const SCALE: float = 0.1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
	var spiders: bool = OS.get_cmdline_user_args().has("set=spiders")
	if spiders:
		NAMES = SPIDERS
	var scene := Node3D.new()
	root.add_child(scene)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#BFD3E6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C9B8E8")
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, -35, 0)
	light.shadow_enabled = true
	scene.add_child(light)
	var ground := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(6, 0.1, 2.4)
	ground.mesh = plane
	ground.position.y = -0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#C99070")
	ground.material_override = mat
	scene.add_child(ground)
	for i: int in NAMES.size():
		var node: Node3D
		var id: String = NAMES[i]
		if id.begins_with("dome_"):
			var paws: GDScript = load("res://scripts/world/soft_paws.gd")
			node = paws.new(id.trim_prefix("dome_"), 0.06 if id == "dome_rabbit" else SCALE)
		else:
			var packed := load("res://assets/voxels_cute/" + id + ".glb") as PackedScene
			node = packed.instantiate() as Node3D
			node.scale = Vector3.ONE * SCALE
		node.position = Vector3(-2.2 + 1.1 * i, 0.0, 0.0) if spiders else Vector3(-1.8 + 1.2 * i, 0.0, 0.0)
		node.rotation_degrees.y = 205.0
		scene.add_child(node)
	if spiders:
		var rig: Node3D = (load("res://scripts/world/tarantula_rig.gd") as GDScript).new() as Node3D
		rig.scale = Vector3.ONE * 4.0
		rig.position = Vector3(-2.2 + 1.1 * 4, 0.0, 0.0)
		rig.rotation_degrees.y = 205.0
		scene.add_child(rig)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.8 if spiders else 2.6
	scene.add_child(cam)
	cam.position = Vector3(0, 1.6, 3.0)
	cam.look_at(Vector3(0.0, 0.25 if spiders else 0.6, 0.0))
	cam.current = true
	var look: GDScript = load("res://scripts/world/cute_look.gd") as GDScript
	look.call("install", cam)
	for i: int in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit(0)
