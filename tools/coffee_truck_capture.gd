extends SceneTree
## Slice 425: The Ice Point at each stop, on the road, and a shift at its hatch, in the real farm.
## Needs a window and its own user folder:
##   godot --path . --resolution 1600x900 --script res://tools/coffee_truck_capture.gd -- out=<abs dir> [only=park,drive,shift]
## The game has one look, so there is no look argument.

const SETTLE_FRAMES: int = 45
## Hours to look for the truck on the road at.
const DRIVE_HOURS: Array[float] = [9.2, 11.8, 18.3]

var _out: String = ""
var _only: PackedStringArray = ["park", "drive", "shift"]
var _state: Node
var _clock: Node
var _walkers: Node
var _cam: Camera3D
var _day: int = 1


func _initialize() -> void:
	_run.call_deferred()


func _fail(message: String) -> void:
	printerr("coffee_truck_capture: " + message)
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
	_clock = root.get_node_or_null("GameClock")
	_state = root.get_node_or_null("GameState")
	_walkers = root.get_node_or_null("CoopWalkers")
	if save_game == null or _clock == null or _state == null or _walkers == null:
		_fail("missing an autoload")
		return
	save_game.set(&"farm_open", false)
	_state.call("new_farm")
	_state.call("set_world_seed", 357)
	var weather: GDScript = load("res://scripts/world/weather.gd") as GDScript
	while bool(weather.call("storm_on", int(_state.get(&"world_seed")), _day)):
		_day += 1
	_clock.set(&"paused", true)
	_put_truck(7.0)
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	save_game.set(&"farm_open", false)
	await _settle()
	_cam = scene.find_child("IsoCamera", true, false) as Camera3D
	if _cam == null:
		_fail("no IsoCamera")
		return
	_cam.set(&"follow_smoothing", 0.0)
	_cam.set_process(false)
	var truck: GDScript = load("res://scripts/systems/coffee_truck.gd") as GDScript
	if _only.has("park"):
		for stop: Dictionary in truck.call("stops"):
			_put_truck(fposmod(float(stop["until"]) - 0.5, 24.0))
			await _shoot("park_" + str(stop["id"]), 15.0)
	if _only.has("drive"):
		for hour: float in DRIVE_HOURS:
			_put_truck(hour)
			await _shoot("drive_%04d" % roundi(hour * 100.0), 18.0)
	if _only.has("shift"):
		await _shift(scene)
	quit()


func _put_truck(hour: float) -> void:
	_clock.set(&"elapsed_days", float(_clock.call("elapsed_at_hour", _day, hour)))
	var truck: GDScript = load("res://scripts/systems/coffee_truck.gd") as GDScript
	_state.set(&"coffee_truck", truck.call("placed", float(_clock.get(&"elapsed_days"))))


func _settle(frames: int = SETTLE_FRAMES) -> void:
	for i: int in frames:
		await process_frame


func _shoot(shot: String, size: float) -> void:
	var pose: Dictionary = _state.call("coffee_truck_pose")
	if pose.is_empty():
		printerr("no truck for ", shot)
		return
	var at: Vector2 = pose["at"]
	_cam.size = size
	_cam.global_position = Vector3(at.x, 1.5, at.y) + _cam.global_transform.basis.z * maxf(float(_cam.get(&"distance_m")), size)
	await _settle()
	await _save(shot, true)
	print("%s at %s driving %s stop %s serving %s" % [shot, at, pose["driving"], pose["stop"], pose["serving"]])


func _save(shot: String, crop: bool) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if crop:
		# Drop the field phone panel on the right.
		img = img.get_region(Rect2i(0, 0, int(img.get_width() * 0.744), img.get_height()))
	img.save_png(_out.path_join(shot + ".png"))


## On foot at the hatch in Market Square: Maple's panel, then the order game.
func _shift(scene: Node) -> void:
	_put_truck(20.0)
	var pose: Dictionary = _state.call("coffee_truck_pose")
	var hatch: Vector2 = pose["hatch"]
	var me: String = str(_state.get(&"local_player_id"))
	var terrain: GDScript = load("res://scripts/world/terrain.gd") as GDScript
	(_walkers.get(&"out") as Dictionary)[me] = [hatch.x, float(terrain.call("height", hatch, _state.get(&"dug"))), hatch.y, 0.0, 0.0]
	await _shoot("shift_0_hatch", 11.0)
	var panel: GDScript = load("res://scripts/ui/coffee_truck_ui.gd") as GDScript
	if not bool(panel.call("open_for", scene, "talk")):
		printerr("the panel did not open")
		return
	await _settle()
	await _save("shift_1_panel", false)
	var screen: Node = get_first_node_in_group(&"coffee_truck_screen")
	(screen.call("button_for", "shift") as Button).pressed.emit()
	var game: Node = screen.get(&"_game")
	for i: int in 900:
		await process_frame
		if float(game.call("level")) >= float(game.call("target")) * 0.75 and float(game.call("target")) > 0.0:
			break
	await _save("shift_2_pour", false)
	# Pour the rest on the lines, then see the customer's answer.
	for i: int in 3000:
		await process_frame
		if not bool(game.call("is_playing")):
			break
		if float(game.call("target")) > 0.0 and float(game.call("level")) >= float(game.call("target")):
			game.call("press")
	for i: int in 600:
		await process_frame
		if int((_state.get(&"coffee_book") as Dictionary).get("served", {}).get(me, 0)) > 0:
			break
	await _settle(20)
	await _save("shift_3_paid", false)
	panel = null
	screen.call("close")
	_put_truck(6.0)
	(_walkers.get(&"out") as Dictionary).erase(me)
	await _settle(5)
