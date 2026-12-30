extends SceneTree
## godot --path . --resolution 320x240 --script res://tools/toolbar_cards.gd
## Use a real renderer. Pass -- sheet=<path> for a contact sheet with grayscale samples.

const OUT: String = "res://assets/ui/toolbar"
const MODELS: Dictionary[String, String] = {
	"probe": "soil_moisture_probe", "board": "skateboard",
	"scooter": "kick_scooter", "electric": "electric_scooter", "trail": "trail_board", "atv": "atv", "sidecar": "motorcycle",
	"mine cart": "mine_cart",
}
const INK := Color("#363049")
const CORAL := Color("#EF603C")
const GOLD := Color("#FFB13C")
const OAT := Color("#FFF2CE")
const LEAF := Color("#65A441")
var _clay: GDScript
var _toy: Node3D


func _initialize() -> void:
	_render.call_deferred()


func _part(at: Vector3, size: Vector3, tint: Color, tilt: float = 0.0) -> MeshInstance3D:
	var piece: MeshInstance3D = _clay.block(_toy, at, size, tint)
	piece.rotation_degrees.z = tilt
	return piece


func _glove() -> void:
	_part(Vector3.ZERO, Vector3(6.3, 4.8, 2.7), GOLD)
	for i: int in 4:
		var h: float = [3.7, 4.5, 4.0, 3.0][i]
		_part(Vector3((i - 1.5) * 1.61, 1.5 + h / 2, 0), Vector3(1.56, h, 2.25), GOLD, 5 - i * 4)
	_part(Vector3(-3.5, 0.2, 0.6), Vector3(2.25, 4.7, 2.4), GOLD, 40)
	_part(Vector3(0, -2.6, 0), Vector3(6.4, 2.1, 3.1), CORAL)
	_part(Vector3(0, -2.1, 0), Vector3(6.5, 0.48, 3.2), OAT)
	_part(Vector3(1.8, -2.9, 1.6), Vector3(1.0, 0.85, 0.35), INK)
	_toy.rotation_degrees = Vector3(9, -16, -14)


func _compass() -> void:
	_part(Vector3(0, 4, 0), Vector3(2.6, 2.2, 1.6), GOLD)
	for layer: Array in [[0, 4.5, 1.9, INK], [0.6, 4.35, 1.4, GOLD], [1.2, 3.65, 0.55, OAT]]:
		var dial: MeshInstance3D = _clay.round_part(_toy, Vector3(0, 0, layer[0]), layer[1], layer[2], layer[3])
		dial.rotation.x = PI / 2
	for s: int in [-1, 1]:
		_part(Vector3(1.1, 1.1, 0) * s + Vector3.BACK * 1.6, Vector3(1.65, 3.5, 0.7), INK if s < 0 else CORAL, -45)
		_part(Vector3(-2.1 * s, 2.1 * s, 1.5), Vector3(0.7, 1, 0.5), INK, 45)
	_clay.round_part(_toy, Vector3(0, 0, 2), 0.72, 1.44, GOLD, true)
	_toy.rotation_degrees = Vector3(16, -18, -8)


func _blocks(check: bool) -> void:
	# Take the steel pieces out of the dome display case and soften their edges.
	var decor: GDScript = load("res://scripts/dome/decor_look.gd")
	var finds: GDScript = load("res://scripts/dome/decor_look_finds.gd")
	var display: RefCounted = decor.Shapes.new()
	finds._gauge_blocks(display)
	for i: int in (1 if check else 3):
		var block: Array = display.get("_boxes")[-1 - i]
		var size: Vector3 = block[0].basis.get_scale() * 100
		var piece := _part(Vector3.UP * i * 4.8, Vector3(size.z, size.x, size.y), block[1])
		piece.rotation_degrees.y = [0, -22, 9][i]
		if not check:
			_part(piece.position + Vector3.DOWN * (size.x * 0.43), Vector3(8.1, 0.75, 6.1), INK).rotation = piece.rotation
	if check:
		_part(Vector3(-1.45, -0.25, 3), Vector3(1.35, 3.2, 1), INK, 46)
		_part(Vector3(0.95, 0.45, 3), Vector3(1.35, 5, 1), INK, -38)
	_toy.rotation_degrees = Vector3(20, -23, -7)


func _packet(crop: String) -> void:
	_part(Vector3.ZERO, Vector3(7.4, 8, 2), OAT)
	_part(Vector3(0, 3.55, 0), Vector3(8.1, 1.7, 2.4), CORAL)
	_part(Vector3(0, -3.7, 0), Vector3(7.9, 1, 2.2), GOLD)
	match crop:
		"biscuit_reed":
			for i: int in [-1, 0, 1]:
				_part(Vector3(i * 1.6, -1, 1.25), Vector3(0.8, 4, 0.9), LEAF, -17 * i)
				_part(Vector3(i * 2, 1 - abs(i) * 0.7, 1.6), Vector3(1.55, 2.55, 1.5), Color("#C7771B"), -17 * i)
		"dust_turnip":
			_part(Vector3(0, -2, 1.4), Vector3(1.4, 2, 1.2), INK, -24)
			_part(Vector3(0, -0.8, 1.6), Vector3(4.3, 3.1, 2.6), Color("#A16D99"))
			for s: int in [-1, 1]:
				_part(Vector3(s, 1.3, 1.45), Vector3(1.6, 2.6, 1.6), LEAF, -42 * s)
		"bubble_pods":
			_part(Vector3(0, -0.4, 1), Vector3(3, 7, 1.8), LEAF, -50)
			for s: int in [-1, 0, 1]:
				_clay.round_part(_toy, Vector3(s * 1.65, s * 1.3 - 0.4, 2), 1.05, 2.1, Color("#50BCEC"), true)
		"suncatch_squash":
			_part(Vector3(0, 1.25, 1.4), Vector3(1.35, 2, 1.3), LEAF, -24)
			for s: int in [-1, 0, 1]:
				_clay.round_part(_toy, Vector3(s * 1.52, -0.8, 1.9 - abs(s) * 0.45), 1.32, 4, GOLD if s == 0 else CORAL, true)
		"lensberry":
			_part(Vector3(-1, 1.55, 1.3), Vector3(3, 1.65, 1.2), LEAF, -22)
			for p: Vector2 in [Vector2(1.2, 0.6), Vector2(-1.4, -0.65), Vector2(0.8, -1.8)]:
				_clay.round_part(_toy, Vector3(p.x, p.y, 1.9), 1.4, 2.8, Color("#DD214D"), true)
		_:
			assert(false, "Missing crop: " + crop)
	_toy.rotation_degrees = Vector3(6, -13, 11)


func _make(id: String) -> void:
	match id:
		"hands": _glove()
		"survey": _compass()
		"check", "stack": _blocks(id == "check")
		"probe", "board", "scooter", "electric", "trail", "atv", "sidecar", "mine cart":
			var scene: PackedScene = load("res://assets/voxels_cute/%s.glb" % MODELS[id])
			_toy.add_child(scene.instantiate())
			_toy.rotation_degrees = Vector3(16, -118, 0)
			if id in ["board", "trail"]:
				_toy.rotation_degrees = Vector3(24, -122, 9)
			elif id == "sidecar":
				_toy.rotation_degrees = Vector3(-28, 148, 0)
			elif id == "mine cart":
				_toy.rotation_degrees = Vector3(-25, -151, 0)
			elif id == "atv":
				_toy.rotation_degrees = Vector3(-24, -139, 0)
			elif id == "electric":
				# A raised bolt above the battery stays legible even without the purple paint.
				_toy.rotation_degrees = Vector3(13, -132, 0)
				var bolt := Node3D.new()
				_toy.add_child(bolt)
				bolt.global_position = Vector3(-3.3, 7, 6)
				bolt.global_basis = Basis.IDENTITY
				for sign_x: float in [-1.0, 1.0]:
					var tip := _part(Vector3.ZERO, Vector3.ONE, GOLD)
					var wedge := PrismMesh.new()
					wedge.size = Vector3(3.3, 4.1, 0.8)
					wedge.left_to_right = 1.0
					tip.mesh = wedge
					tip.reparent(bolt, false)
					tip.position = Vector3(-0.42, 1.52, 0) * sign_x
					tip.rotation.z = 0 if sign_x > 0 else PI
			elif id == "probe":
				_clay.round_part(_toy, Vector3(0, 5.6, 1.5), 1.42, 2.84, GOLD, true)
				for s: int in [-1, 1]:
					_clay.round_part(_toy, Vector3(0.53 * s, 5.6, 2.82), 0.26, 0.68, INK, true)
				_toy.rotation_degrees = Vector3(8, -13, -35)
		_: _packet(id)


func _render() -> void:
	_clay = load("res://scripts/world/cute_props.gd")
	var out: String = ProjectSettings.globalize_path(OUT)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(out)
	var view := SubViewport.new()
	view.size = Vector2i(512, 512)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#FFE8DF")
	env.ambient_light_energy = 0.57
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-41, -36, 0)
	sun.light_energy = 1.42
	view.add_child(sun)
	var ids: Array[String] = ["hands", "probe", "check", "stack", "survey", "board", "scooter", "electric", "trail", "atv", "sidecar", "mine cart"]
	ids.append_array(root.get_node("GameState").call("crop_ids"))
	var sheet := Image.create_empty(880, 240 * ceili(ids.size() / 5.0), false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#EAE0CC"))
	for i: int in ids.size():
		var id: String = ids[i]
		_toy = Node3D.new()
		view.add_child(_toy)
		_make(id)
		var bounds := AABB()
		for mesh: MeshInstance3D in _toy.find_children("*", "MeshInstance3D", true, false):
			bounds = bounds.merge(mesh.global_transform * mesh.get_aabb())
		camera.position = bounds.get_center() + Vector3.BACK * 40
		camera.size = maxf(bounds.size.x, bounds.size.y) * 1.08
		await process_frame
		await RenderingServer.frame_post_draw
		var raw: Image = view.get_texture().get_image()
		var image: Image = _outline(raw.get_region(raw.get_used_rect()))
		var err: Error = image.save_png(out.path_join(id + ".png"))
		assert(err == OK)
		var at := Vector2i(i % 5 * 176, floori(i / 5.0) * 240)
		image.resize(176, 176, Image.INTERPOLATE_LANCZOS)
		sheet.blend_rect(image, Rect2i(0, 0, 176, 176), at)
		image.resize(44, 44, Image.INTERPOLATE_LANCZOS)
		for dx: int in [36, 96]:
			sheet.blend_rect(image, Rect2i(0, 0, 44, 44), at + Vector2i(dx, 182))
			image.adjust_bcs(1, 1, 0)
		_toy.free()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("sheet="):
			sheet.save_png(arg.trim_prefix("sheet="))
	quit()


func _outline(raw: Image) -> Image:
	raw.convert(Image.FORMAT_RGBA8)
	var longest: int = maxi(raw.get_width(), raw.get_height())
	var size := Vector2i((Vector2(raw.get_size()) * 152 / longest).round())
	raw.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var image := Image.create_empty(176, 176, false, Image.FORMAT_RGBA8)
	var at := (image.get_size() - size) / 2
	for y: int in size.y:
		for x: int in size.x:
			if raw.get_pixel(x, y).a > 0.5:
				for step: int in 16:
					image.set_pixelv(at + Vector2i(x, y) + Vector2i((Vector2.RIGHT.rotated(step * TAU / 16) * 4).round()), INK)
	image.blend_rect(raw, Rect2i(Vector2i.ZERO, size), at)
	image.resize(88, 88, Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	return image
