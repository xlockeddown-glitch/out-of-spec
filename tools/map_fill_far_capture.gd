extends SceneTree
## Slice 370: before and after PNGs of the outer biomes, and the mean frame time at each
## view, from the farm scene at a fixed clear-day noon and seed.
## Needs a window (not headless) and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 --script res://tools/map_fill_far_capture.gd -- out=<abs dir> [only=<name part>] [before=1]
## The game has one look, so there is no look argument.
## before=1 removes this slice's OuterFill, so the pair differs by nothing else. It does not call
## new_farm: that picks a random seed first, and SurfaceScatter keeps its first keep-clear mask.

## [name, camera centre x, z, ortho size].
const VIEWS: Array = [
	["01_overview", 0.0, 0.0, 190.0],
	["02_basalt_wide", 40.0, -30.0, 56.0],
	["03_basalt_close", 34.0, -28.0, 26.0],
	["04_frost_wide", 0.0, -92.0, 64.0],
	["05_frost_close", 2.0, -84.0, 26.0],
	["06_lab_wide", -52.0, -50.0, 64.0],
	["07_landing_wide", 4.0, 96.0, 56.0],
	["08_frost_road", -3.0, -58.0, 30.0],
]
const MEASURE_FRAMES: int = 180
const SETTLE_FRAMES: int = 90

var _out: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("map_fill_far_capture: " + message)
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
	if _out == "":
		_fail("need out=<abs dir>")
		return
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			only = arg.substr(5)
	var save_game: Node = root.get_node_or_null("SaveGame")
	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	if save_game == null or game_clock == null or game_state == null:
		_fail("missing an autoload")
		return
	for view: Array in VIEWS:
		if only != "" and not str(view[0]).contains(only):
			continue
		save_game.set(&"farm_open", false)
		game_state.call("set_world_seed", 357)
		var weather: GDScript = load("res://scripts/world/weather.gd") as GDScript
		var day: int = 1
		while weather != null and bool(weather.call("storm_on", int(game_state.get(&"world_seed")), day)):
			day += 1
		game_clock.set(&"paused", true)
		game_clock.set(&"elapsed_days", float(game_clock.call("elapsed_at_hour", day, 12.0)))
		var packed: PackedScene = load("res://scenes/main_farm.tscn") as PackedScene
		var scene: Node = packed.instantiate()
		root.add_child(scene)
		save_game.set(&"farm_open", false)
		for i: int in SETTLE_FRAMES:
			await process_frame
		if "before=1" in OS.get_cmdline_user_args():
			var fill: Node = scene.find_child("OuterFill", true, false)
			if fill != null:
				fill.free()
				for i: int in SETTLE_FRAMES:
					await process_frame
		var world: Node = scene.find_child("World", true, false)
		var cam: Camera3D = null
		if world != null:
			cam = world.get_node_or_null("IsoCamera") as Camera3D
		if cam == null:
			_fail("no IsoCamera")
			return
		cam.set(&"follow_smoothing", 0.0)
		cam.size = float(view[3])
		# The scene keeps the camera on the rover, so stop its follow and place it here.
		cam.set_process(false)
		cam.global_position = Vector3(float(view[1]), 0.0, float(view[2])) + cam.global_transform.basis.z * maxf(float(cam.get(&"distance_m")), float(view[3]) * 1.5)
		for i: int in SETTLE_FRAMES:
			await process_frame
		var began: int = Time.get_ticks_usec()
		for i: int in MEASURE_FRAMES:
			await process_frame
		var frame_ms: float = float(Time.get_ticks_usec() - began) / 1000.0 / MEASURE_FRAMES
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		# Drop the field phone panel on the right.
		img = img.get_region(Rect2i(0, 0, int(img.get_width() * 0.744), img.get_height()))
		img.save_png(_out.path_join(str(view[0]) + ".png"))
		print("saved %s frame_ms=%.2f draws=%d prims=%d" % [view[0], frame_ms, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		root.remove_child(scene)
		scene.free()
		await process_frame
	save_game.set(&"farm_open", false)
	quit(0)
