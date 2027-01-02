extends SceneTree
## Each test_*.gd extends RefCounted and provides test_*() -> String methods.
## An empty string passes. A non-empty string explains a failure.
## `-- --only=<pattern>` runs a subset of the files (see helpers/test_filter.gd).
## `-- --shuffle=<number>` or `--shuffle=reverse` runs them in another order, the same one each time.


## Only catches a hung run. Game time spent waiting, for every file in the run together: a third of
## the suite reached 180 s in batch 27. The last lines of a run say how much it used.
const TIMEOUT_S: float = 600.0
## A mixed run is one process for every file, so it gets longer.
const SHUFFLE_TIMEOUT_S: float = 900.0
const MAX_MESSAGES: int = 5
const TestFilter: GDScript = preload("res://tests/helpers/test_filter.gd")
const LookHelper: GDScript = preload("res://tests/helpers/look.gd")
const SETTINGS_FILE: String = "user://test_run_settings.cfg"
const MINIGAME_SETTINGS_FILE: String = "user://test_run_minigames.cfg"
## A file whose tests leave stand-ins in the model caches says `const FRESH_MODELS_EACH_TEST := true`.
const FRESH_MODELS_EACH_TEST: String = "FRESH_MODELS_EACH_TEST"
## RUNNER_FIXTURES=1 runs the throwaway suites there instead, for test_runner_exit_code.gd.
const FIXTURE_DIR: String = "res://tests/helpers/runner_fixtures"
## State the runner puts back before each file, beside the live farm (GameState, see _farm_values):
## it notes these once and restores them. An autoload's variables, or a script's static ones by
## its path. Other state is not reset, so a file can still be affected by what an earlier one
## left. `--shuffle` mixes the order to look for a result that depends on it.
const RESET_PER_FILE: Dictionary = {
	"GameClock": [&"elapsed_days", &"seconds_per_day", &"paused", &"morning_waits", &"_host_days", &"_host_limit"],
	# A test that waits a frame as a guest leaves _was_guest on, and the next tick then forgets everybody.
	"CoopWalkers": [&"out", &"riding", &"in_area", &"in_zone", &"_heard_at", &"_was_guest"],
	"CoopWatch": [&"_was_guest"],
	"res://scripts/world/zone_depth.gd": [&"arrive_pending"],
	"res://scripts/world/walk_area_scene.gd": [&"area_id", &"parked_on_entry", &"arrive_cell"],
}

## Put back before each file too: a test that fails halfway keeps the window it was testing.
const WINDOW: Array[StringName] = [&"size", &"content_scale_size", &"content_scale_factor", &"content_scale_mode", &"content_scale_aspect"]

var _limit_s: float = TIMEOUT_S
var _limit: SceneTreeTimer = null


## Counts script errors (a runtime error inside GDScript, such as a call on null) as they
## are logged. Only ERROR_TYPE_SCRIPT counts. Plain engine errors, warnings, shader errors
## and push_error() calls a test makes on purpose are other types and are ignored.
## The engine may call _log_error from any thread, so every field is read and written
## under a mutex, through the methods below only.
class ScriptErrorLog extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _count: int = 0
	var _messages: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_mutex.lock()
		_count += 1
		if _messages.size() < MAX_MESSAGES:
			_messages.append("%s (%s:%d in %s)" % [rationale if not rationale.is_empty() else code, file, line, function])
		_mutex.unlock()

	func count() -> int:
		_mutex.lock()
		var n: int = _count
		_mutex.unlock()
		return n

	## The first kept message at or after the given count (a snapshot), or a bare note
	## when that message was not kept.
	func message_from(snapshot: int) -> String:
		_mutex.lock()
		var text: String = _messages[snapshot] if snapshot < _messages.size() else "(message not kept)"
		_mutex.unlock()
		return text

	## The kept messages from the snapshot on, joined for printing (at most MAX_MESSAGES in all).
	func messages_from(snapshot: int) -> String:
		_mutex.lock()
		var parts: Array[String] = []
		for i: int in range(snapshot, _messages.size()):
			parts.append(_messages[i])
		_mutex.unlock()
		return "; ".join(parts)


var _errors: ScriptErrorLog = ScriptErrorLog.new()
## Script errors already pinned on a test, a suite construction or the guard probe.
var _accounted: int = 0


func _init() -> void:
	# As early as possible, so autoload _init and _ready errors are counted too.
	OS.add_logger(_errors)


func _initialize() -> void:
	# Wait for the project's autoloads to finish loading their data.
	_run_tests.call_deferred()
	# Watchdog: if a suite aborts before quit(), fail instead of hanging.
	var mixed: bool = "".join(OS.get_cmdline_user_args()).contains(TestFilter.SHUFFLE)
	_limit_s = SHUFFLE_TIMEOUT_S if mixed else TIMEOUT_S
	_limit = create_timer(_limit_s)
	_limit.timeout.connect(_on_timeout)


func _finish(code: int) -> void:
	OS.remove_logger(_errors)
	quit(code)


func _on_timeout() -> void:
	print("FAIL runner timed out after %d s" % int(_limit_s))
	_finish(2)


func _run_tests() -> void:
	# Prompts follow the device at once here; the settle has its own tests. Loaded at run
	# time: naming Controls here would compile it (and, through it, scripts that need the
	# autoloads) before the autoloads exist, as this runner is the --script main loop.
	(load("res://scripts/ui/controls.gd") as GDScript).set(&"settle_text", false)
	var passed: int = 0
	var failed: int = 0
	# No suite may write the player's real hazard-hint file (slice 173); loaded at run time like Controls.
	(load("res://scripts/world/hazard_hints.gd") as GDScript).set(&"path", "user://test_run_hazards_seen.cfg")
	(load("res://scripts/ui/coop_addresses.gd") as GDScript).set(&"path", "user://test_run_coop_addresses.cfg")
	# Nor the player's real settings file (slice 195).
	_reset_settings()
	# Nor which quests the player has already looked at.
	(load("res://scripts/quests/quest_seen.gd") as GDScript).set(&"path", "user://test_run_quests_seen.cfg")
	DirAccess.remove_absolute("user://test_run_quests_seen.cfg")
	var files: Array[String] = []
	var dir: String = "res://tests"
	if OS.get_environment("RUNNER_FIXTURES") == "1":
		dir = FIXTURE_DIR
		print("RUNNER FIXTURES RUN. This is not the full gate.")
		# test_runner_exit_code.gd checks that its child got its own user:// folder.
		print("USER_DATA_DIR %s" % OS.get_user_data_dir())
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(file)
	var parsed: Dictionary = TestFilter.parse(OS.get_cmdline_user_args(), OS.get_cmdline_args())
	var patterns: Array[String] = parsed["patterns"]
	var stale: String = _stale_look_argument(OS.get_cmdline_args() + OS.get_cmdline_user_args())
	var problem: String = parsed["error"] if stale.is_empty() else stale
	var shuffle: String = parsed["shuffle"]
	if problem.is_empty() and not shuffle.is_empty():
		files.assign(TestFilter.mix(PackedStringArray(files), shuffle))
		print("MIXED ORDER: --shuffle=%s gives this order again." % shuffle)
	var subset: String = ""
	if problem.is_empty() and not patterns.is_empty():
		var picked: Dictionary = TestFilter.select(PackedStringArray(files), patterns)
		problem = picked["error"]
		if problem.is_empty():
			var total: int = files.size()
			files = picked["files"]
			subset = "SUBSET RUN: %d of %d test files (--only=%s). This is not the full gate." % [files.size(), total, ",".join(patterns)]
			print(subset)
	if not problem.is_empty():
		print("FAIL %s" % problem)
		print("Tests: 0 passed, 1 failed")
		_finish(1)
		return
	failed += await _guard_probe(OS.get_environment("RUNNER_SELFTEST") == "1")
	# Some tests move the game clock, tie it to a pretend host or leave a player on foot.
	# Moving the clock past a morning also hands the live farm its new quests, camps, jobs and
	# skill experience, so the whole farm goes back to a new one, as when the file runs alone.
	# That, the few values in RESET_PER_FILE and held input actions are put back before each file.
	# Other state is not reset, so a result can still depend on which files ran before it.
	var start: Dictionary = {}
	for owner_name: String in RESET_PER_FILE:
		for property: StringName in RESET_PER_FILE[owner_name]:
			var holder: Object = load(owner_name) if owner_name.begins_with("res://") else root.get_node_or_null(owner_name)
			if holder == null or not property in holder:
				# Skipping it quietly would let files affect each other again.
				print("FAIL the runner cannot reset %s.%s: it no longer exists" % [owner_name, property])
				failed += 1
				continue
			var value: Variant = holder.get(property)
			start[[holder, property]] = _copy(value)
	var farm: Node = root.get_node(^"GameState")
	var farm_values: Dictionary = _farm_values(farm)
	if farm_values.is_empty():
		print("FAIL the runner cannot reset GameState: it found no variables")
		failed += 1
	for property: StringName in farm_values:
		start[[farm, property]] = farm_values[property]
	# A window left at phone size made the next file's pages and settings the small ones.
	for property: StringName in WINDOW:
		start[[root, property]] = root.get(property)
	# The instruments are objects, so their state goes back through their own dictionaries.
	# Steering drift that one file left behind turned the rover in the next.
	var start_sensors: Dictionary = farm.call(&"sensors_to_dict")
	for file: String in files:
		_put_back(start, start_sensors)
		# Nor may it leave a setting, or a model, mesh or layout that the next file would be drawn with.
		_reset_settings()
		LookHelper.forget_models()
		# Nor the title's screen keys: their PhoneZoom would grow the next file's pages on a
		# small window, and whether it did would depend on which files share a group.
		await _drop_screen_keys()
		var script: GDScript = load(dir.path_join(file)) as GDScript
		if script == null or not script.can_instantiate() or script.get_instance_base_type() != &"RefCounted":
			print("FAIL %s: expected a loadable RefCounted script" % file)
			failed += 1
			continue

		var methods: Array[String] = []
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = str(method["name"])
			if method_name.begins_with("test_"):
				methods.append(method_name)
		methods.sort()
		if methods.is_empty():
			print("FAIL %s: no test methods found" % file)
			failed += 1
			continue

		var errors_before_new: int = _errors.count()
		var suite: RefCounted = script.new() as RefCounted
		var new_errors: int = _errors.count() - errors_before_new
		_accounted += new_errors
		if suite == null:
			print("FAIL %s: could not construct the suite" % file)
			failed += 1
			continue
		if new_errors > 0:
			print("FAIL %s: script error while the suite was constructed: %s" % [file, _errors.message_from(errors_before_new)])
			failed += 1
			continue
		var fresh_models: bool = script.get_script_constant_map().get(FRESH_MODELS_EACH_TEST, false) == true
		for method_name: String in methods:
			var label: String = "%s::%s" % [file, method_name]
			# A test that must wait for a physics frame may await; the rest return at once.
			var nodes: Array[Node] = root.get_children()
			var errors_before: int = _errors.count()
			var reason: String = await _run_one(suite, method_name)
			if _errors.count() > errors_before:
				# A script error ends the test before its own tidying. The world it had open would stand
				# around the next tests' walkers, and make those fail too.
				_clear_left(nodes)
				_put_back(start, start_sensors)
			if fresh_models:
				LookHelper.forget_models()
			if reason.is_empty():
				print("PASS %s" % label)
				passed += 1
			else:
				print("FAIL %s: %s" % [label, reason])
				failed += 1

	# Deferred calls and queue_free work from the last tests run on the next frames.
	await process_frame
	await process_frame
	var stray: int = _errors.count() - _accounted
	if stray > 0:
		print("FAIL %d script error(s) outside any test: %s" % [stray, _errors.messages_from(_accounted)])
		failed += 1

	if passed + failed == 0:
		print("FAIL no test scripts found")
		failed += 1
	print("Tests: %d passed, %d failed" % [passed, failed])
	print("Waited %d s of game time (limit %d s)." % [int(_limit_s - _limit.time_left), int(_limit_s)])
	if not subset.is_empty():
		print(subset)
	if not shuffle.is_empty():
		print("MIXED ORDER: --shuffle=%s gives this order again." % shuffle)
	_finish(1 if failed > 0 else 0)


## The switch between two looks is gone. A script that still passes it must hear so, and not get a
## green run of something it did not ask for.
static func _stale_look_argument(args: PackedStringArray) -> String:
	for arg: String in args:
		if arg.trim_prefix("--").begins_with("cute_look"):
			return "'%s' is gone: there is one look and no switch for it. Leave the argument out." % arg
	return ""


## The noted state, the instruments and the held buttons, as they were before the first file.
func _put_back(start: Dictionary, sensors: Dictionary) -> void:
	for key: Array in start:
		(key[0] as Object).set(key[1], _copy(start[key]))
	root.get_node(^"GameState").call(&"sensors_from_dict", sensors)
	# A test that pressed a button and never let go would steer the next file's menus.
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)


## Frees what a broken test left in the tree beside `before`.
func _clear_left(before: Array[Node]) -> void:
	for node: Node in root.get_children():
		if node not in before:
			node.free()


## start_screen() adds the keys with a deferred call. Freeing them while that call was still
## waiting crashed the engine in about half the runs, in whichever file came next. So first
## let the call finish, then free them at once.
func _drop_screen_keys() -> void:
	var settings: GDScript = load("res://scripts/game_settings.gd") as GDScript
	var keys: Variant = settings.get(&"_screen_keys")
	if is_instance_valid(keys):
		if not (keys as Node).is_inside_tree():
			await process_frame
		(keys as Node).free()
	settings.set(&"_screen_keys", null)


## Every setting back to a new player's, in files of the runner's own.
func _reset_settings() -> void:
	var settings: GDScript = load("res://scripts/game_settings.gd") as GDScript
	settings.set(&"path", SETTINGS_FILE)
	DirAccess.remove_absolute(SETTINGS_FILE)
	settings.call(&"reset")
	var minigames: GDScript = load("res://scripts/minigames/minigame_settings.gd") as GDScript
	minigames.set(&"path", MINIGAME_SETTINGS_FILE)
	DirAccess.remove_absolute(MINIGAME_SETTINGS_FILE)
	minigames.set(&"_file", null)


## Every variable of the live farm that is plain data, copied. Those that hold an object (the
## instruments, the random generator, other autoloads) are left alone.
func _farm_values(farm: Node) -> Dictionary:
	var values: Dictionary = {}
	for property: Dictionary in farm.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var name: StringName = StringName(property["name"])
		if _is_plain(farm.get(name)):
			values[name] = _copy(farm.get(name))
	return values


static func _is_plain(value: Variant) -> bool:
	if value is Dictionary:
		return _is_plain(value.keys()) and _is_plain(value.values())
	if value is Array:
		return value.all(_is_plain)
	return not typeof(value) in [TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL]


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Dictionary or value is Array else value


## Runs one test method. Returns "" on a pass, else the reason it failed. A test fails if
## a script error was logged while it ran, or if it returns anything but a String. A test
## that hits a script error is aborted by Godot and a typed `-> String` method then returns
## "", which the old runner counted as a pass; the logger is what catches it.
func _run_one(suite: RefCounted, method_name: String) -> String:
	var errors_before: int = _errors.count()
	# The ring around the farm follows the world seed (slice 300): every test starts on seed 0, the base ring.
	var state: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"GameState")
	if state != null:
		state.set(&"world_seed", 0)
		# Props cached for a seed hold the plants of the seed that was live then, so forget them too.
		(load("res://scripts/world/surface_scatter.gd") as GDScript).call(&"reset")
	# The cave map is shared by every script, so one an earlier test drove down to must not be left lying about.
	(load("res://scripts/world/zone_depth.gd") as GDScript).call(&"set_local", 0, {})
	var result: Variant = await suite.call(method_name)
	var new_errors: int = _errors.count() - errors_before
	_accounted += new_errors
	if new_errors > 0:
		return "script error while this test ran: %s" % _errors.message_from(errors_before)
	if not result is String:
		return "expected a String result, got %s" % type_string(typeof(result))
	return result


## Proves the guard on every run: a method that crashes must fail and a plain pass must
## pass. The crash logs one SCRIPT ERROR block, which is expected. With RUNNER_SELFTEST=1
## the rest of the probe runs too (null return, a failure message, and an await then a
## crash or a pass). Returns the number of guard faults found (0 when it works).
func _guard_probe(full: bool) -> int:
	print("Guard probe: one SCRIPT ERROR block below is expected (crash_on_null); it is not a failure.")
	var helper: RefCounted = (load("res://tests/helpers/crashing_suite.gd") as GDScript).new() as RefCounted
	var faults: int = 0
	var expect_fail: Array[String] = ["crash_on_null"]
	var expect_pass: Array[String] = ["plain_pass"]
	if full:
		expect_fail.append_array(["return_null", "await_then_crash"])
		expect_pass.append("await_then_pass")
	for method_name: String in expect_fail:
		var reason: String = await _run_one(helper, method_name)
		print("PROBE %s -> %s" % [method_name, reason if not reason.is_empty() else "PASSED (guard broken)"])
		if reason.is_empty():
			faults += 1
	for method_name: String in expect_pass:
		var reason: String = await _run_one(helper, method_name)
		if not reason.is_empty():
			print("PROBE %s wrongly failed: %s" % [method_name, reason])
			faults += 1
	if full and await _run_one(helper, "plain_fail") != "nope":
		print("PROBE plain_fail lost its message")
		faults += 1
	if faults > 0:
		print("FAIL the runner's script-error guard is broken (%d fault(s))" % faults)
	return faults
