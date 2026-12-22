extends SceneTree
## Two real games with a made-up poor connection between them. Not part of the gate: tools/bad_link.sh
## starts both, and tools/bad_link_scenes.gd says what is played.


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var options: Dictionary = {}
	for word: String in OS.get_cmdline_user_args():
		options[word.get_slice("=", 0)] = word.get_slice("=", 1) if "=" in word else "1"
	# No run may touch a real farm: the game's own folder must lie inside the one given.
	var inside: String = str(options.get("user_root", "")).simplify_path()
	if inside.length() < 4 or not OS.get_user_data_dir().simplify_path().begins_with(inside + "/"):
		print("BAD LINK REFUSED: user_root=<folder> must hold the game's user folder (%s)." % OS.get_user_data_dir())
		quit(2)
		return
	# Loaded now, not above: the autoloads don't exist while this script is compiled.
	var trial: Node = (load("res://tools/bad_link_scenes.gd") as GDScript).new()
	root.add_child(trial)
	quit(await trial.play(options))
