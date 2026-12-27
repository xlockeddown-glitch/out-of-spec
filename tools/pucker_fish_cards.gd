extends SceneTree
## Draws the ten Pucker Lake catch-card pictures (slice 490): 256x160, see-through, from the models.
## Needs a real window (not --headless). Run from the project folder:
##   godot --path . --resolution 800x600 --script tools/pucker_fish_cards.gd
## The game has one look, so there is no look argument.
## Optional: -- out=<folder> to write somewhere else (the default is assets/ui/pucker_fish).

const CARD := Vector2i(256, 160)
const SUPER: int = 4
const YAW_DEG: float = 128.0
const PITCH_DEG: float = 11.0
const SCULPTS: String = "res://.godot/fish-cards/"
const EDGE_FILL: float = 0.90


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var out: String = "res://assets/ui/pucker_fish"
	var portraits: bool = "portraits" in OS.get_cmdline_user_args()
	if portraits:
		out = "res://assets/ui/fish"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out) if out.begins_with("res://") else out)
	var view := SubViewport.new()
	view.size = CARD * SUPER
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff0e0")
	env.ambient_light_energy = 0.65
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	view.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 160, 0)
	sun.light_energy = 1.25
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(cam)
	cam.current = true
	# Loaded here, not named above: the autoloads do not exist yet while this script itself compiles.
	var fish_script: GDScript = null if portraits else load("res://scripts/world/pucker_fish.gd")
	var ids: Array[String] = []
	if portraits:
		for file: String in DirAccess.get_files_at(SCULPTS):
			if file.ends_with(".glb"):
				ids.append(file.get_basename().trim_prefix("cast_fish_"))
	else:
		ids.assign(fish_script.IDS)
	for id: String in ids:
		var fish: Node3D = _portrait(id) if portraits else fish_script.make(id)
		fish.rotation_degrees.y = YAW_DEG
		view.add_child(fish)
		await _frame_fish(cam, fish, portraits)
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(CARD.x, CARD.y, Image.INTERPOLATE_LANCZOS)
		image.fix_alpha_edges()
		var path: String = "%s/%s.png" % [out, id]
		var err: int = image.save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
		print("saved ", id, " ", err)
		fish.free()
	quit()


## Aims the camera so the fish fills the card: look from the side and a little above, size to its outline.
func _frame_fish(cam: Camera3D, fish: Node3D, portraits: bool) -> void:
	cam.rotation_degrees = Vector3(-PITCH_DEG, 0, 0)
	cam.position = Vector3(0, 0, 0)
	await process_frame
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for node: Node in fish.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if portraits:
			# A single mesh includes the whole tail. Frame its actual curve.
			var to_view: Transform3D = cam.global_transform.affine_inverse() * piece.global_transform
			for surface: int in piece.mesh.get_surface_count():
				for vertex: Vector3 in piece.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					low = low.min(to_view * vertex)
					high = high.max(to_view * vertex)
			continue
		var box: AABB = piece.get_aabb()
		for corner: int in 8:
			var point: Vector3 = cam.global_transform.affine_inverse() * (piece.global_transform * box.get_endpoint(corner))
			low = low.min(point)
			high = high.max(point)
	var centre: Vector3 = (low + high) * 0.5
	var width: float = high.x - low.x
	var height: float = high.y - low.y
	cam.size = maxf(height, width / (float(CARD.x) / float(CARD.y))) / EDGE_FILL
	cam.global_position = cam.global_transform * Vector3(centre.x, centre.y, 3.0)


func _portrait(id: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: Error = doc.append_from_file(SCULPTS + "cast_fish_%s.glb" % id, state)
	assert(err == OK)
	var fish := doc.generate_scene(state) as Node3D
	var art: GDScript = load("res://scripts/walker/operator_art.gd")
	for piece: MeshInstance3D in fish.find_children("*", "MeshInstance3D", true, false):
		for i: int in piece.mesh.get_surface_count():
			var finish := piece.mesh.surface_get_material(i) as StandardMaterial3D
			finish.vertex_color_use_as_albedo = true
			finish.vertex_color_is_srgb = true
			art.edged(finish)
	return fish
