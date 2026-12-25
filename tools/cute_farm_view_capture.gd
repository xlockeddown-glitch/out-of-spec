extends SceneTree
## Slice 365: the real farm view and close shots of its landmarks, at a fixed clear noon and seed.
## Needs a window and its own user folder:
##   godot --path . --resolution 1600x900 --script res://tools/cute_farm_view_capture.gd -- out=<abs dir>
## The game has one look, so there is no look argument.

## [name, spot on the ground, ortho size]
const VIEWS: Array = [
	["farm_wide", Vector2(0, 4), 64.0],
	["north", Vector2(10, -34), 40.0],
	["mine_east", Vector2(32, 4), 24.0],
	["west", Vector2(-22, 6), 24.0],
	["lab", Vector2(-4, -74), 40.0],
	["hab", Vector2(91, 10), 18.0],
]
const SETTLE_FRAMES: int = 60

var _out: String = ""
var _only: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("cute_farm_view_capture: " + message)
	var save_game: Node = root.get_node_or_null("SaveGame")
	if save_game != null:
		save_game.set(&"farm_open", false)
	quit(1)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("needs a window (DisplayServer is headless)")
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
		elif arg.begins_with("only="):
			_only = arg.substr(5).split(",")
	if _out == "":
		_fail("need out=<abs dir>")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var save_game: Node = root.get_node_or_null("SaveGame")
	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	if save_game == null or game_clock == null or game_state == null:
		_fail("missing an autoload")
		return
	save_game.set(&"farm_open", false)
	game_state.call("new_farm")
	game_state.call("set_world_seed", 357)
	var weather: GDScript = load("res://scripts/world/weather.gd") as GDScript
	var day: int = 1
	while weather != null and bool(weather.call("storm_on", int(game_state.get(&"world_seed")), day)):
		day += 1
	game_clock.set(&"paused", true)
	game_clock.set(&"elapsed_days", float(game_clock.call("elapsed_at_hour", day, 12.0)))
	var packed: PackedScene = load("res://scenes/main_farm.tscn") as PackedScene
	var started: int = Time.get_ticks_msec()
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	print("farm scene built in %d ms" % (Time.get_ticks_msec() - started))
	save_game.set(&"farm_open", false)
	for i: int in SETTLE_FRAMES:
		await process_frame
	var world: Node = scene.find_child("World", true, false)
	var cam: Camera3D = world.get_node_or_null("IsoCamera") as Camera3D if world != null else null
	if cam == null:
		_fail("no IsoCamera")
		return
	cam.set(&"follow_smoothing", 0.0)
	cam.set_process(false)
	for view: Array in VIEWS:
		if not _only.is_empty() and not _only.has(str(view[0]).substr(0, 2)):
			continue
		var at: Vector2 = view[1]
		cam.size = float(view[2])
		# A wide view stands further back, or the near plane cuts the ground away.
		var back: float = maxf(float(cam.get(&"distance_m")), float(view[2]))
		cam.far = maxf(cam.far, back * 3.0)
		cam.global_position = Vector3(at.x, 0.0, at.y) + cam.global_transform.basis.z * back
		for i: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		# Drop the field phone panel on the right.
		img = img.get_region(Rect2i(0, 0, int(img.get_width() * 0.744), img.get_height()))
		img.save_png(_out.path_join(str(view[0]) + ".png"))
		print("saved ", view[0])
	quit()
