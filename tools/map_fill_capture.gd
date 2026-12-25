extends SceneTree
## Slice 369 look test: the ground near the farm, the Badlands and the station plazas, as
## PNGs at a fixed clear-day noon and seed, and the frame time at each view.
## Needs a window (not headless) and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 --disable-vsync \
##     --script res://tools/map_fill_capture.gd -- out=<abs dir> [only=01,02]
## The game has one look, so there is no look argument.
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

## [name, spot on the ground, ortho size]
const VIEWS: Array = [
	["01_overview", Vector2(22, 10), 150.0],
	["02_farm_wide", Vector2(0, 4), 64.0],
	["03_south_farm", Vector2(8, 30), 26.0],
	["04_west_farm", Vector2(-27, 8), 26.0],
	["05_gate_east", Vector2(40, 12), 30.0],
	["06_badlands", Vector2(72, 26), 40.0],
	["07_badlands_south", Vector2(60, 40), 30.0],
	["08_east_post", Vector2(90, 28), 26.0],
	["09_works_yard", Vector2(8, -40), 28.0],
	["10_market_square", Vector2(-14, 84), 30.0],
	["11_science_plaza", Vector2(-40, -60), 28.0],
	["12_south_road", Vector2(0, 56), 40.0],
	["13_wash_pool", Vector2(62, 9), 18.0],
]
const SETTLE_FRAMES: int = 60
const TIMED_FRAMES: int = 240

var _out: String = ""
var _only: PackedStringArray = []


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("map_fill_capture: " + message)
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
	# SurfaceScatter and what it draws on keep tables from the first seed they saw.
	# Drop them, or the pinned seed still lays out differently on every run.
	for table: String in ["hill_dressing", "farm_boulders", "frost_dressing", "basalt_dressing", "landing_dressing", "env_scatter", "surface_scatter"]:
		(load("res://scripts/world/%s.gd" % table) as GDScript).call("reset")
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
	var view_rid: RID = cam.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view_rid, true)
	var rows: PackedStringArray = ["view,frame_ms,cpu_ms,gpu_ms,draw_calls,primitives"]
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
		var cpu: float = 0.0
		var gpu: float = 0.0
		var from: int = Time.get_ticks_usec()
		for i: int in TIMED_FRAMES:
			await process_frame
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view_rid)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view_rid)
		var frame_ms: float = float(Time.get_ticks_usec() - from) / 1000.0 / TIMED_FRAMES
		rows.append("%s,%.2f,%.2f,%.2f,%d,%d" % [view[0], frame_ms, cpu / TIMED_FRAMES, gpu / TIMED_FRAMES,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		# Drop the field phone panel on the right.
		img = img.get_region(Rect2i(0, 0, int(img.get_width() * 0.744), img.get_height()))
		img.save_png(_out.path_join(str(view[0]) + ".png"))
		print("saved ", view[0])
	var file := FileAccess.open(_out.path_join("frame_times.csv"), FileAccess.WRITE)
	file.store_string("\n".join(rows) + "\n")
	file.close()
	print("\n".join(rows))
	save_game.set(&"farm_open", false)
	quit(0)
