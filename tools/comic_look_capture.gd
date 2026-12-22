extends SceneTree
## Slice 426: saves the comic test patch at every Brochure Style level, in the cute and the classic
## look, with a comparison shot, close-ups and pairs of frames a small camera step apart. Then it
## prints the GPU time of each level. Needs a window (not headless) and its own user folder:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1920x1080 \
##     --script res://tools/comic_look_capture.gd -- out=<abs dir> [shots=0] [gpu=0]
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

const LEVELS: Array[String] = ["off", "light", "full"]
const SETTLE_FRAMES: int = 40
const GPU_FRAMES: int = 240
## Camera steps for the shimmer pairs, in pixels: never a whole one.
const STEPS_PX: Array[float] = [0.0, 0.37, 0.81, 1.43]

var _out: String = ""
var _patch: Node
var _settings: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("comic_look_capture: " + message)
	quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("needs a window (DisplayServer is headless)")
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for arg: String in args:
		if arg.begins_with("out="):
			_out = arg.substr(4)
	if _out == "":
		_fail("need out=<abs dir>")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_settings = load("res://scripts/game_settings.gd") as GDScript
	_settings.set(&"path", "user://comic_look_capture.cfg")
	_settings.call("reset")
	_settings.call("set_reduced_effects", false)
	_patch = (load("res://scenes/comic_patch.tscn") as PackedScene).instantiate()
	root.add_child(_patch)
	print("size ", root.get_texture().get_size())
	for cute: bool in [true, false]:
		_patch.call("set_cute", cute)
		var look: String = "cute" if cute else "classic"
		if not args.has("shots=0"):
			await _shots(look)
		if not args.has("gpu=0"):
			await _gpu(look)
	root.remove_child(_patch)
	_patch.free()
	quit(0)


func _camera() -> Camera3D:
	return _patch.get(&"camera") as Camera3D


func _settle(frames: int = SETTLE_FRAMES) -> void:
	for i: int in frames:
		await process_frame


func _save(title: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(title + ".png"))
	print("saved ", title)


func _shots(look: String) -> void:
	var walker: Node3D = _patch.get(&"walker") as Node3D
	var start: Vector3 = walker.position
	for level: int in LEVELS.size():
		_settings.call("set_comic_look", level)
		var title: String = "%s_%s" % [look, LEVELS[level]]
		_camera().set(&"follow_smoothing", 0.0)
		# Longer than the fade in.
		await create_timer(1.0).timeout
		await _settle()
		await _save(title)
		_camera().call("show_height", 8.0)
		await _settle()
		await _save(title + "_near")
		walker.position = Vector3(5.0, 0.1, -4.5)
		await _settle()
		await _save(title + "_shade")
		walker.position = Vector3(-17.5, 1.3, -17.5)
		_camera().call("show_height", 22.0)
		await _settle()
		await _save(title + "_edge")
		walker.position = start
		await _settle()
		await _steps(title)
	_patch.call("set_split", true)
	await _settle()
	await _save(look + "_split")
	_patch.call("set_split", false)


## The same still scene from a camera moved by parts of a pixel.
func _steps(title: String) -> void:
	var camera: Camera3D = _camera()
	var was: Vector3 = camera.global_position
	_patch.process_mode = Node.PROCESS_MODE_DISABLED
	var look: Node = camera.get_node_or_null("ComicPost")
	look.process_mode = Node.PROCESS_MODE_ALWAYS
	var pixel_m: float = camera.size / root.get_texture().get_size().y
	for i: int in STEPS_PX.size():
		camera.global_position = was + (camera.global_basis.x + camera.global_basis.y * 0.6) * STEPS_PX[i] * pixel_m
		await _settle(4)
		await _save("%s_step%d" % [title, i])
	camera.global_position = was
	_patch.process_mode = Node.PROCESS_MODE_INHERIT


func _gpu(look: String) -> void:
	_patch.call("show_gpu", true)
	for level: int in LEVELS.size():
		_settings.call("set_comic_look", level)
		await create_timer(1.0).timeout
		var times: Array[float] = []
		for i: int in GPU_FRAMES:
			await process_frame
			times.append(float(_patch.call("gpu_ms")))
		times.sort()
		print("gpu %s %s median %.3f p95 %.3f" % [look, LEVELS[level], times[times.size() / 2], times[times.size() * 95 / 100]])
	_patch.call("show_gpu", false)
