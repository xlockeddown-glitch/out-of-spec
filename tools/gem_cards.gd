extends SceneTree
## Render the rough stones with Forward+ after importing the models.
## godot --path . --resolution 844x390 --script tools/gem_cards.gd

const SIZE: int = 256
const SUPER: int = 4
const PITCH := {"ruby": 21, "emerald": 20, "star_sapphire": 18, "alexandrite": 6,
	"watermelon_tourmaline": 16, "frostlight": 7, "dustrose": 18}


func _initialize() -> void:
	_draw_cards.call_deferred()


func _light(view: SubViewport, source: Vector3, tint: Color, power: float) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = power
	view.add_child(lamp)
	lamp.look_at_from_position(source, Vector3.ZERO)


func _draw_cards() -> void:
	var view := SubViewport.new()
	view.size = Vector2i.ONE * SIZE * SUPER
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#FFEFE9")
	env.ambient_light_energy = 0.36
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	_light(view, Vector3(-5, 7, 4), Color("#FFF1DE"), 1.13)
	_light(view, Vector3(5, 1, 4), Color("#DFEFFF"), 0.49)
	_light(view, Vector3(-3, 4, -4), Color("#FFDEAB"), 1.65)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	cam.current = true
	# Load after initialization so the scene scripts can resolve autoloads.
	var look: GDScript = load("res://scripts/world/cute_look.gd")
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gems.json"))
	for id: String in catalog.gems:
		var gem: Dictionary = catalog.gems[id]
		var model := load(look.model_path(gem.model)) as PackedScene
		var stone := model.instantiate() as Node3D
		view.add_child(stone)
		_frame(cam, stone, float(PITCH.get(id, 11)))
		await process_frame
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		var path := ProjectSettings.globalize_path(gem.icon)
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if image.save_png(path) != OK:
			push_error("Could not save " + path)
			quit(1)
			return
		print("Saved ", id)
		stone.free()
	quit()


func _frame(cam: Camera3D, stone: Node3D, pitch: float) -> void:
	cam.rotation_degrees = Vector3(-pitch, 0, 0)
	cam.position = Vector3.ZERO
	var low := Vector3.INF
	var high := -Vector3.INF
	for piece: MeshInstance3D in stone.find_children("*", "MeshInstance3D", true, false):
		var to_view := cam.global_transform.affine_inverse() * piece.global_transform
		for i: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(i) as StandardMaterial3D
			finish.vertex_color_use_as_albedo = true
			for vertex: Vector3 in piece.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				low = low.min(to_view * vertex)
				high = high.max(to_view * vertex)
	cam.size = maxf(high.x - low.x, high.y - low.y) / 0.90
	cam.global_position = cam.global_transform * ((low + high) * 0.5 + Vector3.BACK * 4.0)
