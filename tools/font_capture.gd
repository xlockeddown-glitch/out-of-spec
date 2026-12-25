extends SceneTree
## Slice 412: the same five screens in the cute look, for comparing UI fonts.
## Needs a window and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --resolution 1920x1080 \
##     --script res://tools/font_capture.gd -- out=<abs dir> \
##     [font=res://... size=<design px> body_font=res://... body_size=<design px>]
## The game has one look, so there is no look argument.
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

const QUESTS: int = 6

var _out: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("font_capture: needs a window")
		quit(1)
		return
	var theme_script: GDScript = load("res://scripts/ui/scope_theme.gd") as GDScript
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
		elif arg.begins_with("font="):
			theme_script.set(&"display_font_path", arg.substr(5))
		elif arg.begins_with("size="):
			theme_script.set(&"display_pixel_size", int(arg.substr(5)))
		elif arg.begins_with("body_size="):
			theme_script.set(&"body_pixel_size", int(arg.substr(10)))
		elif arg.begins_with("body_font="):
			theme_script.set(&"body_font_path", arg.substr(10))
	# An autoload has already built the theme: build it again with these fonts.
	theme_script.call("reset")
	if _out == "":
		printerr("font_capture: need out=<abs dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	var save_game: Node = root.get_node("SaveGame")
	var game_state: Node = root.get_node("GameState")
	save_game.set(&"farm_open", false)
	game_state.call("new_farm")
	game_state.call("set_world_seed", 357)
	root.get_node("GameClock").set(&"paused", true)
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	save_game.set(&"farm_open", false)
	await _frames(90)
	await _shot("1_phone")
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)

	var bench: Control = (load("res://ui/cal_bench_ui.tscn") as PackedScene).instantiate()
	layer.add_child(bench)
	bench.call("open", "hygrometer")
	await _shot("2_bench")
	bench.free()

	var zero: Control = _game("res://ui/minigames/set_the_zero.tscn", layer)
	await _shot("3_set_the_zero")
	zero.free()

	var torque: Control = _game("res://ui/minigames/torque_to_spec.tscn", layer)
	await _shot("4_torque")
	torque.free()

	var engine: GDScript = load("res://scripts/quests/quest_engine.gd") as GDScript
	var all: Array = (engine.call("quests") as Dictionary).values() if engine.call("quests") is Dictionary else engine.call("quests")
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a).length() > str(b).length())
	var player: String = str(game_state.get(&"local_player_id"))
	for quest: Dictionary in all.slice(0, QUESTS):
		var present: Array[String] = [player]
		var entry: Variant = engine.call("_accepted", game_state, quest, present, player)
		if str(quest.get("scope", "")) == "player":
			(game_state.get(&"player_quest_state") as Dictionary).get_or_add(player, {})[quest["id"]] = entry
		else:
			(game_state.get(&"quest_state") as Dictionary)[quest["id"]] = entry
	var quests: Control = (load("res://scripts/ui/quests_ui.gd") as GDScript).new()
	layer.add_child(quests)
	quests.call("open")
	await _shot("5_quests")
	save_game.set(&"farm_open", false)
	quit(0)


func _game(path: String, layer: CanvasLayer) -> Control:
	var game: Control = (load(path) as PackedScene).instantiate()
	layer.add_child(game)
	game.call("play", 0.5, 1, 7, "Hygrometer")
	game.set_process(false)
	return game


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _shot(name: String) -> void:
	await _frames(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("saved ", name)
