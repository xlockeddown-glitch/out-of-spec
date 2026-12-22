extends SceneTree
## Plays the farm by machine for many days and writes down what broke. Not part of the gate.
##   godot --headless --path . --script res://tools/soak.gd -- farmer=careful days=100 seed=1 out=<abs folder> user_root=<abs folder>
## farmer: careful, forgetful or random. More words: unlocked (the playtest's open start), views (opens the
## game's real scenes now and then), load=<save> (plays on from a copy of it), host or join (with a guest,
## both with mail=<abs folder>). tools/soak.sh runs a whole set. See playtest/soak/README.md.

## Every script error, with what the farmer was doing. Filled from any thread.
class ErrorLog extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _rows: Array[Dictionary] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		var steps: Array[String] = []
		for trace: ScriptBacktrace in backtraces:
			for i: int in mini(trace.get_frame_count(), 6):
				steps.append("%s:%d %s" % [trace.get_frame_file(i).get_file(), trace.get_frame_line(i), trace.get_frame_function(i)])
		_mutex.lock()
		_rows.append({ "script": error_type == ERROR_TYPE_SCRIPT, "warning": error_type == ERROR_TYPE_WARNING,
			"text": rationale if rationale != "" else code, "at": "%s:%d %s" % [file.get_file(), line, function], "trace": steps })
		_mutex.unlock()

	func take() -> Array[Dictionary]:
		_mutex.lock()
		var out: Array[Dictionary] = _rows
		_rows = []
		_mutex.unlock()
		return out


var _errors: ErrorLog = ErrorLog.new()


func _init() -> void:
	OS.add_logger(_errors)


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var options: Dictionary = {}
	for word: String in OS.get_cmdline_user_args():
		options[word.get_slice("=", 0)] = word.get_slice("=", 1) if "=" in word else "1"
	# No run may touch a real farm: the game's own folder must lie inside the one given.
	var inside: String = str(options.get("user_root", "")).simplify_path()
	if inside.length() < 4 or not OS.get_user_data_dir().simplify_path().begins_with(inside + "/"):
		print("SOAK REFUSED: user_root=<folder> must hold the game's user folder (%s)." % OS.get_user_data_dir())
		quit(2)
		return
	# Loaded now, not above: the autoloads don't exist while this script is compiled.
	var script: GDScript = load("res://tools/soak_run.gd")
	if script == null or not script.can_instantiate():
		quit(3)
		return
	var run: RefCounted = script.new()
	var code: Variant = await run.play(self, options, _errors)
	OS.remove_logger(_errors)
	quit(code if code is int else 4)  # nothing comes back when the tool's own script broke
