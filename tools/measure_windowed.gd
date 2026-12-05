extends SceneTree
## Measures windowed GPU draw calls and frame times across the farm and biomes
## with SurfaceScatter visible vs hidden.
## Run: godot --path . --script res://tools/measure_windowed.gd -- [seed=N] [warmup=N] [frames=N]
## Game classes are loaded in _run because autoloads do not exist while this
## script compiles (same pattern as tools/measure_land.gd).

const DEFAULT_WARMUP: int = 120
const DEFAULT_FRAMES: int = 240
const SETTLE_FRAMES: int = 5


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("measure_windowed: requires a windowed display (DisplayServer is headless).")
		quit(1)
		return

	var has_seed: bool = false
	var world_seed: int = 0
	var warmup: int = DEFAULT_WARMUP
	var frames: int = DEFAULT_FRAMES
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("seed="):
			has_seed = true
			world_seed = int(arg.trim_prefix("seed="))
		elif arg.begins_with("warmup="):
			warmup = maxi(int(arg.trim_prefix("warmup=")), 0)
		elif arg.begins_with("frames="):
			frames = maxi(int(arg.trim_prefix("frames=")), 1)

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var measure: GDScript = load("res://scripts/world/window_measure.gd") as GDScript
	var terrain_script: GDScript = load("res://scripts/world/terrain.gd") as GDScript

	# Set up a new farm in memory only; never touch user:// saves.
	var save_game: Node = root.get_node("SaveGame")
	save_game.set(&"farm_open", false)
	var game_clock: Node = root.get_node("GameClock")
	game_clock.set(&"elapsed_days", 0.0)
	var game_state: Node = root.get_node("GameState")
	game_state.call("new_farm")
	if has_seed:
		game_state.call("set_world_seed", world_seed)
	else:
		world_seed = int(game_state.get(&"world_seed"))

	var farm_scene: PackedScene = load("res://scenes/main_farm.tscn") as PackedScene
	var farm: Node = farm_scene.instantiate()
	root.add_child(farm)

	var world_viewport: SubViewport = farm.get_node("WorldView/WorldViewport") as SubViewport
	var world: Node = world_viewport.get_node("World")
	var rover: Node3D = world.get_node("Rover") as Node3D
	var iso_camera: Camera3D = world.get_node("IsoCamera") as Camera3D
	# Snap camera immediately when the rover moves so settle frames see the target spot.
	iso_camera.set(&"follow_smoothing", 0.0)

	for i: int in warmup:
		await process_frame

	var win_size: Vector2i = DisplayServer.window_get_size()
	print("WINDOWED MEASURE renderer=%s adapter=%s window=%dx%d seed=%d warmup=%d frames=%d" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		win_size.x,
		win_size.y,
		world_seed,
		warmup,
		frames,
	])

	var spots: Array = measure.get("SPOTS")
	var sum_on_ms: float = 0.0
	var sum_off_ms: float = 0.0
	var sum_delta_ms: float = 0.0
	var sum_delta_draws: float = 0.0
	var sum_delta_world_draws: float = 0.0

	var no_digs: Dictionary[Vector2i, int] = {}
	for spot: Dictionary in spots:
		var at: Vector2 = spot["at"]
		var ground_y: float = float(terrain_script.call("height", at, no_digs, true))
		rover.global_position = Vector3(at.x, ground_y, at.y)
		for i: int in SETTLE_FRAMES:
			await process_frame

		measure.call("set_scatter_visible", world, true)
		for i: int in SETTLE_FRAMES:
			await process_frame
		var on_stats: Dictionary = await _measure_frames(measure, world_viewport, frames)
		print(measure.call("format_row", String(spot["name"]), true, on_stats))

		measure.call("set_scatter_visible", world, false)
		for i: int in SETTLE_FRAMES:
			await process_frame
		var off_stats: Dictionary = await _measure_frames(measure, world_viewport, frames)
		print(measure.call("format_row", String(spot["name"]), false, off_stats))

		var delta_draws: int = int(on_stats["draw_calls"]) - int(off_stats["draw_calls"])
		var delta_world: int = int(on_stats["world_draw_calls"]) - int(off_stats["world_draw_calls"])
		var delta_ms: float = float(on_stats["median_ms"]) - float(off_stats["median_ms"])
		print("DELTA %-14s  draw +%d (world +%d)  median %+.2f ms" % [
			String(spot["name"]),
			delta_draws,
			delta_world,
			delta_ms,
		])

		sum_on_ms += float(on_stats["median_ms"])
		sum_off_ms += float(off_stats["median_ms"])
		sum_delta_ms += delta_ms
		sum_delta_draws += float(delta_draws)
		sum_delta_world_draws += float(delta_world)

	var count: float = float(maxi(spots.size(), 1))
	print("TOTAL mean over %d spots: on %.2f ms  off %.2f ms  delta %+.2f ms  draw %+.1f (world %+.1f)" % [
		spots.size(),
		sum_on_ms / count,
		sum_off_ms / count,
		sum_delta_ms / count,
		sum_delta_draws / count,
		sum_delta_world_draws / count,
	])

	root.remove_child(farm)
	farm.free()
	quit(0)


func _measure_frames(measure: GDScript, viewport: Viewport, frames: int) -> Dictionary:
	var frame_us := PackedInt64Array()
	frame_us.resize(frames)
	var draw_calls := PackedInt32Array()
	draw_calls.resize(frames)
	var world_draws := PackedInt32Array()
	world_draws.resize(frames)
	var objects := PackedInt32Array()
	objects.resize(frames)
	var primitives := PackedInt32Array()
	primitives.resize(frames)

	var prev_us: int = Time.get_ticks_usec()
	for i: int in frames:
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_us[i] = now_us - prev_us
		prev_us = now_us
		var s: Dictionary = measure.call("sample", viewport)
		draw_calls[i] = int(s["draw_calls"])
		world_draws[i] = int(s["world_draw_calls"])
		objects[i] = int(s["objects"])
		primitives[i] = int(s["primitives"])

	var stats: Dictionary = measure.call("summary", frame_us)
	stats["draw_calls"] = int((measure.call("count_stats", draw_calls) as Dictionary)["median"])
	stats["world_draw_calls"] = int((measure.call("count_stats", world_draws) as Dictionary)["median"])
	stats["objects"] = int((measure.call("count_stats", objects) as Dictionary)["median"])
	stats["primitives"] = int((measure.call("count_stats", primitives) as Dictionary)["median"])
	return stats
