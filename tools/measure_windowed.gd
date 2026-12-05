extends SceneTree
## Measures windowed GPU draw calls and frame times across the farm and biomes
## with SurfaceScatter visible vs hidden (per spot: ON, OFF, ON2).
## Run: godot --path . --script res://tools/measure_windowed.gd -- [seed=N] [warmup=N] [frames=N]
## Game classes are loaded in _run because autoloads do not exist while this
## script compiles (same pattern as tools/measure_land.gd).


## WindowMeasure, loaded in _run (it references game classes that need the autoloads).
var _measure: GDScript


func _initialize() -> void:
	_run.call_deferred()


## Set once the farm is in the tree, so a failure can take it out before quitting.
var _farm: Node = null


func _fail(message: String) -> void:
	printerr("measure_windowed: " + message)
	# Never quit with the farm open: SaveGame saves on close while farm_open is true.
	var save_game: Node = root.get_node_or_null("SaveGame")
	if save_game != null:
		save_game.set(&"farm_open", false)
	if _farm != null and is_instance_valid(_farm):
		root.remove_child(_farm)
		_farm.free()
		_farm = null
	quit(1)


## Reads SaveGame.farm_open back; -1 when the property is missing or not a bool.
func _farm_open_state(save_game: Node) -> int:
	var value: Variant = save_game.get(&"farm_open")
	if typeof(value) != TYPE_BOOL:
		return -1
	return 1 if bool(value) else 0


## Waits at least int(_measure.get("SETTLE_PHYSICS_FRAMES")) physics frames and at
## least int(_measure.get("SETTLE_MSEC")) milliseconds.
func _settle() -> void:
	var start_ms: int = Time.get_ticks_msec()
	var physics_frames: int = 0
	while physics_frames < int(_measure.get("SETTLE_PHYSICS_FRAMES")) \
			or Time.get_ticks_msec() - start_ms < int(_measure.get("SETTLE_MSEC")):
		await physics_frame
		physics_frames += 1


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("measure_windowed: requires a windowed display (DisplayServer is headless).")
		quit(1)
		return

	_measure = load("res://scripts/world/window_measure.gd") as GDScript
	if _measure == null:
		_fail("could not load window_measure.gd")
		return
	var args: Dictionary = _measure.call("parse_args", OS.get_cmdline_user_args()) as Dictionary
	var has_seed: bool = bool(args["has_seed"])
	var world_seed: int = int(args["seed"])
	var warmup: int = int(args["warmup"])
	var frames: int = int(args["frames"])

	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	var terrain_script: GDScript = load("res://scripts/world/terrain.gd") as GDScript
	if terrain_script == null:
		_fail("could not load terrain.gd")
		return
	var farm_scene: PackedScene = load("res://scenes/main_farm.tscn") as PackedScene
	if farm_scene == null:
		_fail("could not load main_farm.tscn")
		return
	var save_game: Node = root.get_node_or_null("SaveGame")
	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	if save_game == null or game_clock == null or game_state == null:
		_fail("missing SaveGame, GameClock or GameState autoload")
		return
	if _farm_open_state(save_game) < 0:
		_fail("SaveGame.farm_open is missing or not a bool")
		return

	# Set up a new farm in memory only; never touch user:// saves.
	save_game.set(&"farm_open", false)
	game_clock.set(&"elapsed_days", 0.0)
	game_state.call("new_farm")
	# Order is right: new_farm() builds with a random seed (only the phone log and
	# morning dispatch used it), and set_world_seed() then reseeds rng and sensors.
	# Terrain and scatter read world_seed when the farm scene loads below.
	if has_seed:
		game_state.call("set_world_seed", world_seed)
	else:
		world_seed = int(game_state.get(&"world_seed"))

	var farm: Node = farm_scene.instantiate()
	if farm == null:
		_fail("could not instantiate main_farm.tscn")
		return
	root.add_child(farm)
	_farm = farm
	if _farm_open_state(save_game) != 0:
		_fail("SaveGame.farm_open is not false after adding the farm; refusing to measure (could autosave).")
		return

	var world_viewport: SubViewport = farm.get_node_or_null("WorldView/WorldViewport") as SubViewport
	if world_viewport == null:
		_fail("WorldView/WorldViewport not found")
		return
	var world: Node = world_viewport.get_node_or_null("World")
	if world == null:
		_fail("World not found")
		return
	var rover: Node3D = world.get_node_or_null("Rover") as Node3D
	var iso_camera: Camera3D = world.get_node_or_null("IsoCamera") as Camera3D
	if rover == null or iso_camera == null:
		_fail("World/Rover or World/IsoCamera not found")
		return
	# IsoCamera snaps to its target when follow_smoothing <= 0 (iso_camera.gd);
	# the per-spot offset check below guards against it not following.
	iso_camera.set(&"follow_smoothing", 0.0)

	for i: int in warmup:
		await process_frame

	if int(_measure.call("set_scatter_visible", world, true)) == 0:
		_fail("no SurfaceScatter node found under World; the measurement would be meaningless")
		return

	var win_size: Vector2i = DisplayServer.window_get_size()
	print("WINDOWED MEASURE renderer=%s adapter=%s window=%dx%d vsync_mode=%d seed=%d warmup=%d frames=%d" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_video_adapter_name(),
		win_size.x,
		win_size.y,
		DisplayServer.window_get_vsync_mode(),
		world_seed,
		warmup,
		frames,
	])

	var spots: Array = _measure.get("SPOTS")
	var sum_on_ms: float = 0.0
	var sum_off_ms: float = 0.0
	var sum_delta_ms: float = 0.0
	var sum_noise_ms: float = 0.0
	var sum_delta_draws: float = 0.0
	var sum_delta_world_draws: float = 0.0

	var first_offset: Vector2 = Vector2.ZERO
	var have_first_offset: bool = false
	var no_digs: Dictionary[Vector2i, int] = {}
	for spot: Dictionary in spots:
		var spot_name: String = String(spot["name"])
		var at: Vector2 = spot["at"]
		var ground_y: float = float(terrain_script.call("height", at, no_digs, true))
		rover.global_position = Vector3(at.x, ground_y, at.y)
		await _settle()

		var offset: Vector2 = Vector2(
			iso_camera.global_position.x - rover.global_position.x,
			iso_camera.global_position.z - rover.global_position.z)
		if not have_first_offset:
			first_offset = offset
			have_first_offset = true
		elif offset.distance_to(first_offset) > float(_measure.get("CAMERA_OFFSET_TOLERANCE_M")):
			_fail("camera did not follow the rover at %s: XZ offset %s vs first %s" % [
				spot_name, str(offset), str(first_offset)])
			return

		_measure.call("set_scatter_visible", world, true)
		await _settle()
		var on_stats: Dictionary = await _measure_frames(world_viewport, frames)
		print(_measure.call("format_row", spot_name, "ON", on_stats))

		_measure.call("set_scatter_visible", world, false)
		await _settle()
		var off_stats: Dictionary = await _measure_frames(world_viewport, frames)
		print(_measure.call("format_row", spot_name, "OFF", off_stats))

		_measure.call("set_scatter_visible", world, true)
		await _settle()
		var on2_stats: Dictionary = await _measure_frames(world_viewport, frames)
		print(_measure.call("format_row", spot_name, "ON2", on2_stats))

		var on_ms: float = (float(on_stats["median_ms"]) + float(on2_stats["median_ms"])) * 0.5
		var off_ms: float = float(off_stats["median_ms"])
		var noise_ms: float = absf(float(on_stats["median_ms"]) - float(on2_stats["median_ms"]))
		var noise_draws: float = absf(float(on_stats["draw_calls"]) - float(on2_stats["draw_calls"]))
		var delta_draws: float = (float(on_stats["draw_calls"]) + float(on2_stats["draw_calls"])) * 0.5 - float(off_stats["draw_calls"])
		var delta_world: float = (float(on_stats["world_draw_calls"]) + float(on2_stats["world_draw_calls"])) * 0.5 - float(off_stats["world_draw_calls"])
		var delta_ms: float = on_ms - off_ms
		print("DELTA %-14s  draw %+.1f (world %+.1f, noise ±%.1f)  median %+.3f ms  noise ±%.3f ms" % [
			spot_name,
			delta_draws,
			delta_world,
			noise_draws,
			delta_ms,
			noise_ms,
		])

		sum_on_ms += on_ms
		sum_off_ms += off_ms
		sum_delta_ms += delta_ms
		sum_noise_ms += noise_ms
		sum_delta_draws += delta_draws
		sum_delta_world_draws += delta_world

	var count: float = float(maxi(spots.size(), 1))
	# Frames locked to the display refresh make ms deltas meaningless (both states fit one interval).
	var refresh_hz: float = DisplayServer.screen_get_refresh_rate()
	if refresh_hz > 0.0:
		var interval_ms: float = 1000.0 / refresh_hz
		var on_mean: float = sum_on_ms / count
		var multiple: float = on_mean / interval_ms
		if multiple > 0.5 and absf(multiple - roundf(multiple)) < 0.02:
			print("WARNING frame time %.2f ms is a multiple of the %.1f Hz refresh interval; looks refresh-locked, ms deltas invalid" % [on_mean, refresh_hz])
	print("TOTAL mean over %d spots: on %.3f ms  off %.3f ms  delta %+.3f ms  noise ±%.3f ms  draw %+.1f (world %+.1f)" % [
		spots.size(),
		sum_on_ms / count,
		sum_off_ms / count,
		sum_delta_ms / count,
		sum_noise_ms / count,
		sum_delta_draws / count,
		sum_delta_world_draws / count,
	])

	if _farm_open_state(save_game) != 0:
		_fail("SaveGame.farm_open became true during the measurement.")
		return
	root.remove_child(farm)
	farm.free()
	quit(0)


func _measure_frames(viewport: Viewport, frames: int) -> Dictionary:
	var frame_us: PackedInt64Array = PackedInt64Array()
	frame_us.resize(frames)
	var draw_calls: PackedInt32Array = PackedInt32Array()
	draw_calls.resize(frames)
	var world_draws: PackedInt32Array = PackedInt32Array()
	world_draws.resize(frames)
	var objects: PackedInt32Array = PackedInt32Array()
	objects.resize(frames)
	var primitives: PackedInt32Array = PackedInt32Array()
	primitives.resize(frames)

	var prev_us: int = Time.get_ticks_usec()
	for i: int in frames:
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_us[i] = now_us - prev_us
		prev_us = now_us
		var s: Dictionary = _measure.call("sample", viewport) as Dictionary
		draw_calls[i] = int(s["draw_calls"])
		world_draws[i] = int(s["world_draw_calls"])
		objects[i] = int(s["objects"])
		primitives[i] = int(s["primitives"])

	var stats: Dictionary = _measure.call("summary", frame_us) as Dictionary
	stats["draw_calls"] = float((_measure.call("count_stats", draw_calls) as Dictionary)["median"])
	stats["world_draw_calls"] = float((_measure.call("count_stats", world_draws) as Dictionary)["median"])
	stats["objects"] = float((_measure.call("count_stats", objects) as Dictionary)["median"])
	stats["primitives"] = float((_measure.call("count_stats", primitives) as Dictionary)["median"])
	return stats
