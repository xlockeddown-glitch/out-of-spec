extends SceneTree
## Slice 357 look test: saves the same 5 views as PNGs (farm, Olympus, tunnels, a
## character close-up, the phone), at a fixed clear-day noon, camera and seed.
## Needs a window (not headless) and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1600x900 \
##     --script res://tools/cute_look_capture.gd -- out=<abs dir>
## The game has one look, so there is no look argument.
## Also writes models.txt next to the shots: every ModelSlot model in view.
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

const VIEWS: Array = [
	["01_farm", "res://scenes/main_farm.tscn", 22.0],
	["02_olympus", "res://scenes/olympus_caves.tscn", 22.0],
	["03_tunnels", "res://scenes/basalt_tunnels.tscn", 22.0],
	["04_character", "res://scenes/main_farm.tscn", 4.2],
	["05_phone", "res://scenes/main_farm.tscn", 22.0],
	["06_rover", "res://scenes/main_farm.tscn", 5.0],
]
const SETTLE_FRAMES: int = 90

var _out: String = ""
var _models: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("cute_look_capture: " + message)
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
		var packed: PackedScene = load(view[1]) as PackedScene
		if packed == null:
			_fail("could not load " + str(view[1]))
			return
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
			cam = _first_camera(scene)
		if cam != null:
			cam.set(&"follow_smoothing", 0.0)
			cam.size = float(view[2])
			if view[0] == "04_character":
				_close_up(world, cam)
		for i: int in SETTLE_FRAMES:
			await process_frame
		_note_models(scene)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		if view[0] == "05_phone":
			var w: int = img.get_width()
			var x0: int = int(w * 0.744)
			img = img.get_region(Rect2i(x0, 0, w - x0, img.get_height()))
		img.save_png(_out.path_join(str(view[0]) + ".png"))
		print("saved ", view[0])
		root.remove_child(scene)
		scene.free()
		await process_frame
	var names: Array = _models.keys()
	names.sort()
	var f := FileAccess.open(_out.path_join("models.txt"), FileAccess.WRITE)
	f.store_string("\n".join(names) + "\n")
	f.close()
	save_game.set(&"farm_open", false)
	quit(0)


func _first_camera(node: Node) -> Camera3D:
	for c: Node in node.find_children("*", "Camera3D", true, false):
		return c as Camera3D
	return null


## A standing walker next to the rover, camera on its head and shoulders.
func _close_up(world: Node, cam: Camera3D) -> void:
	var walker_script: GDScript = load("res://scripts/walker/walker_model.gd") as GDScript
	var rover: Node3D = world.get_node_or_null("Rover") as Node3D if world != null else null
	if walker_script == null or rover == null:
		return
	var walker: Node3D = walker_script.new() as Node3D
	world.add_child(walker)
		# The farm keeps the camera on the rover, so the walker takes the rover's spot.
	rover.visible = false
	walker.global_position = rover.global_position
	cam.global_position += Vector3(0.0, 0.8, 0.0)


func _note_models(scene: Node) -> void:
	for n: Node in scene.find_children("*", "Node3D", true, false):
		var p: Variant = n.get(&"model_path")
		if typeof(p) == TYPE_STRING and str(p) != "" and n.get_class() == "Node3D":
			_models[str(p)] = true
