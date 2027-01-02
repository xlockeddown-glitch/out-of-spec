extends RefCounted
## The test runner's process exit code, from real child processes (slice 243).
## Each child runs the fixture suites only (RUNNER_FIXTURES=1), so it cannot start this file
## again. Its output goes to its own log file and never reaches this run's log.
## The children run side by side (each spends several seconds loading the project), each
## with its own user:// folder, and each is killed if it outlives its time limit (slice 247).


const LIMIT_S: float = 90.0
const WATCHDOG_LIMIT_S: float = 8.0
const KILL_WAIT_MS: int = 5000
const POLL_MS: int = 50
## The variables Godot builds user:// from: Windows and Linux only (not macOS).
const DATA_VARS: Array[String] = ["APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"]
## Case name -> [arguments with a space between, wanted exit code, marker, time limit]. The marker shows the child
## ended for the reason under test, not some other fault. "watchdog" runs a fixture that
## sleeps far longer than its time limit so the parent must kill it.
const CASES: Dictionary = {
	"pass": ["--only=fixture_pass", 0, "Tests: 1 passed, 0 failed", LIMIT_S],
	"fail": ["--only=fixture_fail", 1, "test_fails_on_purpose: deliberate failure", LIMIT_S],
	"unmatched": ["--only=no_such_file", 1, "no test file matches 'no_such_file'", LIMIT_S],
	"state": ["--only=fixture_state", 0, "Tests: 3 passed, 0 failed", LIMIT_S],
	"broken": ["--only=fixture_broken", 1, "Tests: 1 passed, 1 failed", LIMIT_S],
	"bad": ["--only=", 1, "empty value in '--only='", LIMIT_S],
	"look_off": ["--only=fixture_pass cute_look=0", 1, "FAIL 'cute_look=0' is gone", LIMIT_S],
	"look_on": ["cute_look=1 --only=fixture_pass", 1, "FAIL 'cute_look=1' is gone", LIMIT_S],
	"look_bare": ["cute_look", 1, "FAIL 'cute_look' is gone", LIMIT_S],
	"watchdog": ["--only=fixture_hang", 0, "", WATCHDOG_LIMIT_S],
}

## Case name -> {"pid", "mkdir_error", "timed_out", "exited", "code", "text", "root", "removed"}; filled by the first test.
var _results: Dictionary = {}


func test_a_passing_run_exits_0() -> String:
	return _expect("pass")


func test_a_failing_test_exits_1() -> String:
	return _expect("fail")


func test_an_unmatched_pattern_exits_1() -> String:
	return _expect("unmatched")


func test_a_bad_pattern_exits_1() -> String:
	return _expect("bad")


## A script that still asks for one of the two old looks must not get a green run, nor any run at all.
func test_a_look_argument_exits_1_and_runs_nothing() -> String:
	for name: String in ["look_off", "look_on", "look_bare"]:
		var problem: String = _expect(name)
		if problem != "":
			return problem
		var text: String = _result(name)["text"]
		if not text.contains("Tests: 0 passed, 1 failed") or text.contains("PASS "):
			return "'%s' still ran tests: %s" % [CASES[name][0], _tail(text)]
	return ""


## The first fixture moves the clock, leaves a player on foot, a setting and a model; the second must not see it.
func test_every_file_starts_from_the_same_state() -> String:
	return _expect("state")


## A test that a script error ends leaves its world open; the next test must not fail because of it.
func test_a_broken_test_leaves_nothing_to_the_next() -> String:
	return _expect("broken")


func test_a_child_over_its_time_limit_is_killed() -> String:
	var result: Dictionary = _result("watchdog")
	if result["mkdir_error"] != OK:
		return "could not create watchdog dir %s (error %d)" % [result["root"], result["mkdir_error"]]
	if result["pid"] <= 0:
		return "'%s' failed to spawn (pid %d)" % [CASES["watchdog"][0], result["pid"]]
	if not result["timed_out"]:
		return "a child with a %.1f s limit was not stopped (exit %d)" % [WATCHDOG_LIMIT_S, result["code"]]
	if not result["exited"]:
		return "killed watchdog child (pid %d) is still running" % result["pid"]
	return "" if result["removed"] else "its folder was left behind: %s" % result["root"]


func _expect(name: String) -> String:
	var argument: String = CASES[name][0]
	var code: int = CASES[name][1]
	var result: Dictionary = _result(name)
	if result["mkdir_error"] != OK:
		return "'%s' could not create child dir %s (error %d)" % [argument, result["root"], result["mkdir_error"]]
	if result["pid"] <= 0:
		return "'%s' failed to spawn (pid %d)" % [argument, result["pid"]]
	var text: String = result["text"]
	if not result["exited"]:
		return "'%s' (pid %d) is still running" % [argument, result["pid"]]
	if result["timed_out"]:
		return "'%s' hung: killed after %d s, output ends: %s" % [argument, int(CASES[name][3]), _tail(text)]
	if result["code"] != code or not text.contains(CASES[name][2]):
		return "'%s' exited %d (wanted %d), output ends: %s" % [argument, result["code"], code, _tail(text)]
	# The child prints its own user:// folder; it must be inside the one made for it.
	if not text.replace("\\", "/").contains("USER_DATA_DIR %s/" % result["root"]):
		return "'%s' did not use its own user:// under %s: %s" % [argument, result["root"], _tail(text)]
	return "" if result["removed"] else "'%s' left its folder behind: %s" % [argument, result["root"]]


## One line, so none of the child's own lines read as results of this run.
func _tail(text: String) -> String:
	return text.right(400).replace("\r", "").replace("\n", " | ")


func _result(name: String) -> Dictionary:
	if _results.is_empty():
		_run_all()
	return _results[name]


func _run_all() -> void:
	var running: Dictionary = {}
	for name: String in CASES:
		var root: String = OS.get_user_data_dir().replace("\\", "/").path_join("runner_child_%d_%s" % [OS.get_process_id(), name])
		var mk_err: Error = DirAccess.make_dir_recursive_absolute(root)
		if mk_err != OK:
			_results[name] = {
				"pid": -1,
				"mkdir_error": mk_err,
				"timed_out": false,
				"exited": false,
				"code": -1,
				"text": "",
				"root": root,
				"removed": false,
			}
			continue
		var pid: int = _spawn(CASES[name][0], root)
		var deadline: int = Time.get_ticks_msec() + int(float(CASES[name][3]) * 1000.0)
		running[name] = {"pid": pid, "root": root, "deadline": deadline}
	while not running.is_empty():
		for name: String in running.keys():
			var pid: int = running[name]["pid"]
			var alive: bool = pid > 0 and OS.is_process_running(pid)
			if alive and Time.get_ticks_msec() < running[name]["deadline"]:
				continue
			var exited: bool = false
			var exit_code: int = -1
			if pid > 0:
				if alive:
					OS.kill(pid)
					var wait_until: int = Time.get_ticks_msec() + KILL_WAIT_MS
					while OS.is_process_running(pid) and Time.get_ticks_msec() < wait_until:
						OS.delay_msec(POLL_MS)
				exited = not OS.is_process_running(pid)
				if exited:
					exit_code = OS.get_process_exit_code(pid)
			var root: String = running[name]["root"]
			var log_path: String = root.path_join("run.log")
			var text: String = FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
			_results[name] = {
				"pid": pid,
				"mkdir_error": OK,
				"timed_out": alive,
				"exited": exited,
				"code": exit_code,
				"text": text,
				"root": root,
				"removed": _remove(root),
			}
			running.erase(name)
		OS.delay_msec(POLL_MS)


## Starts one child with its user:// under root, then puts this process's environment back.
func _spawn(argument: String, root: String) -> int:
	var before: Dictionary = {}
	for variable: String in DATA_VARS + ["RUNNER_FIXTURES"]:
		before[variable] = OS.get_environment(variable) if OS.has_environment(variable) else null
		OS.set_environment(variable, "1" if variable == "RUNNER_FIXTURES" else root)
	var pid: int = OS.create_process(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", root.path_join("run.log"),
		"--script", "res://tests/run_tests.gd", "--",
	]) + argument.split(" "))
	for variable: String in before:
		if before[variable] == null:
			OS.unset_environment(variable)
		else:
			OS.set_environment(variable, before[variable])
	return pid


## Deletes a child's folder. A killed process can hold its files a moment, so it retries.
func _remove(path: String) -> bool:
	if not _is_safe_child_root(path):
		return false
	for attempt: int in 20:
		_remove_tree(path)
		if not DirAccess.dir_exists_absolute(path):
			return true
		OS.delay_msec(POLL_MS)
	return false


func _is_safe_child_root(path: String) -> bool:
	if path.is_empty() or not path.is_absolute_path():
		return false
	var clean: String = path.replace("\\", "/").rstrip("/")
	var user_dir: String = OS.get_user_data_dir().replace("\\", "/").rstrip("/")
	var folder_name: String = clean.get_file()
	if clean.get_base_dir() != user_dir or not folder_name.begins_with("runner_child_"):
		return false
	var parent: DirAccess = DirAccess.open(user_dir)
	if parent == null or parent.is_link(folder_name):
		return false
	return true


func _remove_tree(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.include_hidden = true
	for folder: String in dir.get_directories():
		if dir.is_link(folder):
			dir.remove(folder)
		else:
			_remove_tree(path.path_join(folder))
	for file: String in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
