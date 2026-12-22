extends SceneTree
## Makes a played save with an OLD build of the game, for today's build to play on from. tools/soak.sh
## copies this file and soak_words.gd into that build's own folder and runs it there, so it may only
## use what the oldest build already had.
##   -- days=10 seed=1 save=<abs file> user_root=<abs folder> [unlocked]

func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var options: Dictionary = {}
	for word: String in OS.get_cmdline_user_args():
		options[word.get_slice("=", 0)] = word.get_slice("=", 1) if "=" in word else "1"
	var inside: String = str(options.get("user_root", "")).simplify_path()
	if inside.length() < 4 or not OS.get_user_data_dir().simplify_path().begins_with(inside + "/"):
		print("SOAK REFUSED: user_root=<folder> must hold the game's user folder.")
		quit(2)
		return
	var script: GDScript = load("res://tools/soak_old_play.gd")
	if script == null or not script.can_instantiate():
		quit(3)
		return
	var code: Variant = await script.new().play(self, options)
	quit(code if code is int else 4)
