extends SceneTree
## Slice 362 and 364 look test: saves the roads and the overall palette as PNGs, from the
## farm scene, at a fixed clear-day noon and seed. The camera follows a marker
## placed on a road instead of the rover.
## Needs a window (not headless) and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 \
##     --script res://tools/cute_paths_capture.gd -- out=<abs dir>
## The game has one look, so there is no look argument.
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

## [name, biome id whose road to follow, metres along that road from the farm's door
## (negative: back from the pad end), ortho size]. An empty id keeps the rover.
## A Vector2 instead of an id is a spot on the ground: the three 19 December playtest notes.
const VIEWS: Array = [
	["01_farm_road", "landing_field", 10.0, 18.0],
	["02_base_pad", "landing_field", -4.0, 22.0],
	["03_badlands_road", "badlands", -14.0, 22.0],
	["04_frost_road", "frost_flats", -14.0, 22.0],
	["05_wide_palette", "", 0.0, 64.0],
	["06_road_close", "badlands", -14.0, 10.0],
	["07_note_stall", Vector2(30.7, -0.5), 0.0, 22.0],
	["08_note_thresholds", Vector2(15.9, 20.1), 0.0, 22.0],
	["09_note_lamps", Vector2(-7.4, 26.0), 0.0, 22.0],
	["10_stall_close", Vector2(24.0, -4.0), 0.0, 10.0],
	["11_lab_quarter", "lab_quarter", -2.0, 22.0],
]
const SETTLE_FRAMES: int = 90

var _out: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("cute_paths_capture: " + message)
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
	var save_game: Node = root.get_node_or_null("SaveGame")
	var game_clock: Node = root.get_node_or_null("GameClock")
	var game_state: Node = root.get_node_or_null("GameState")
	if save_game == null or game_clock == null or game_state == null:
		_fail("missing an autoload")
		return
	var biome_data: GDScript = load("res://scripts/world/biome_data.gd") as GDScript
	for view: Array in VIEWS:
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
		var scene: Node = packed.instantiate()
		root.add_child(scene)
		save_game.set(&"farm_open", false)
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
		if view[1] is Vector2:
			_look_at(cam, view[1])
		elif str(view[1]) != "":
			var road: Array = biome_data.call("road", StringName(str(view[1])))
			if road.size() < 2:
				_fail("no road for " + str(view[1]))
				return
			_look_at(cam, _along(road, float(view[2])))
		for i: int in SETTLE_FRAMES:
			await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		# Drop the field phone panel on the right.
		img = img.get_region(Rect2i(0, 0, int(img.get_width() * 0.744), img.get_height()))
		img.save_png(_out.path_join(str(view[0]) + ".png"))
		print("saved ", view[0])
		root.remove_child(scene)
		scene.free()
		await process_frame
	save_game.set(&"farm_open", false)
	quit(0)


## The scene keeps the camera on the rover, so stop its follow and place it over `at`.
func _look_at(cam: Camera3D, at: Vector2) -> void:
	cam.set_process(false)
	cam.global_position = Vector3(at.x, 0.0, at.y) + cam.global_transform.basis.z * float(cam.get(&"distance_m"))


## The point `metres` along `line` from its start, or back from its end when negative.
func _along(line: Array, metres: float) -> Vector2:
	var points: Array = line.duplicate()
	if metres < 0.0:
		points.reverse()
		metres = -metres
	for i: int in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var step: float = a.distance_to(b)
		if metres <= step:
			return a.lerp(b, metres / maxf(step, 0.001))
		metres -= step
	return points[points.size() - 1]
