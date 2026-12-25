extends SceneTree
## Slice 413: the parked shuttle at normal game zoom on each moon hub and on the farm's Landing Field.
## Needs a window and its own user folder:
##   godot --path . --resolution 1600x900 --script res://tools/shuttle_capture.gd -- out=<abs dir>
## The game has one look, so there is no look argument.
## Optional: only=<name,name>, near=1 (a close shot as well) and show=1 (close shots of the door
## open, a take-off and a landing as well).

## [name, scene, where the camera looks, ortho size]
const VIEWS: Array = [
	["phobos", "res://scenes/phobos_hub.tscn", Vector3(-12.0, 0.0, 2.0), 24.0],
	["deimos", "res://scenes/deimos_hub.tscn", Vector3(-12.0, 0.0, 2.0), 24.0],
	["belt", "res://scenes/belt_hub.tscn", Vector3(-12.0, 0.0, 2.0), 24.0],
	["frostline", "res://scenes/moon_hub.tscn", Vector3(-12.0, 0.0, 2.0), 24.0],
	["farm", "res://scenes/main_farm.tscn", Vector3(2.0, 0.0, 105.0), 22.0],
]
const NEAR_SIZE_M: float = 13.0
const SETTLE_FRAMES: int = 200


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = ""
	var only: PackedStringArray = []
	var near: bool = false
	var show: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
		elif arg.begins_with("only="):
			only = arg.substr(5).split(",")
		elif arg == "near=1":
			near = true
		elif arg == "show=1":
			show = true
	if out == "" or DisplayServer.get_name() == "headless":
		printerr("shuttle_capture: needs a window and out=<abs dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var save_game: Node = root.get_node("SaveGame")
	var game_clock: Node = root.get_node("GameClock")
	var game_state: Node = root.get_node("GameState")
	save_game.set(&"farm_open", false)
	game_state.call("new_farm")
	game_state.call("set_world_seed", 357)
	game_clock.set(&"paused", true)
	game_clock.set(&"elapsed_days", float(game_clock.call("elapsed_at_hour", 1, 12.0)))
	for view: Array in VIEWS:
		if not only.is_empty() and not only.has(str(view[0])):
			continue
		var scene: Node = (load(str(view[1])) as PackedScene).instantiate()
		if &"change_scene" in scene:
			scene.set(&"change_scene", func(_path: String) -> void: pass)
		root.add_child(scene)
		save_game.set(&"farm_open", false)
		for i: int in SETTLE_FRAMES:
			await process_frame
		var cam: Camera3D = scene.find_child("IsoCamera", true, false) as Camera3D
		cam.set_process(false)
		cam.set_physics_process(false)
		var shots: Array = [["", float(view[3])]]
		if near:
			shots.append(["_near", NEAR_SIZE_M])
		for shot: Array in shots:
			cam.size = float(shot[1])
			cam.global_position = (view[2] as Vector3) + cam.global_transform.basis.z * float(cam.get(&"distance_m"))
			for i: int in 20:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join("%s%s.png" % [view[0], shot[0]]))
		if show:
			await _show(scene, out.path_join(str(view[0])))
		print("saved ", view[0])
		scene.queue_free()
		await process_frame
	quit()


## The ship's moving parts. No game class is named here: this script is read before the
## autoloads those classes lean on.
func _show(scene: Node, stem: String) -> void:
	var ship := scene.find_child("Shuttle", true, false) as Node3D
	if ship == null:
		return
	var cam: Camera3D = scene.find_child("IsoCamera", true, false) as Camera3D
	cam.size = NEAR_SIZE_M
	var by_the_door := Node3D.new()
	ship.add_child(by_the_door)
	by_the_door.position = Vector3(3.6, 0.0, 5.4)
	# On the farm its holder would put it back where the slab wants it.
	ship.get_parent().set_process(false)
	ship.set(&"follow", by_the_door)
	ship.set(&"lit", true)
	await _wait_s(1.0)
	await _shoot(stem + "_door.png")
	ship.set(&"follow", null)
	cam.size = 22.0
	ship.call(&"take_off")
	for i: int in 3:
		await _wait_s(0.22)
		await _shoot(stem + "_off%d.png" % i)
	ship.call(&"finish")
	ship.call(&"land")
	for i: int in 5:
		await _wait_s(0.3)
		await _shoot(stem + "_land%d.png" % i)


func _wait_s(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shoot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
