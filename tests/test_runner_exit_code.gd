extends RefCounted
## The test runner's process exit code, from a real child process (slice 243).
## Each child runs the fixture suites only (RUNNER_FIXTURES=1), so it cannot start this file
## again. It inherits the environment, so it keeps the gate's own user:// folder. Its output
## is captured here and never reaches this run's log.


func test_a_passing_run_exits_0() -> String:
	return _expect("--only=fixture_pass", 0, "Tests: 1 passed, 0 failed")


func test_a_failing_test_exits_1() -> String:
	return _expect("--only=fixture_fail", 1, "test_fails_on_purpose: deliberate failure")


func test_an_unmatched_pattern_exits_1() -> String:
	return _expect("--only=no_such_file", 1, "no test file matches 'no_such_file'")


func test_a_bad_pattern_exits_1() -> String:
	return _expect("--only=", 1, "empty value in '--only='")


## The marker shows the child ended for the reason under test, not some other fault.
func _expect(argument: String, code: int, marker: String) -> String:
	var output: Array = []
	var before: String = OS.get_environment("RUNNER_FIXTURES")
	OS.set_environment("RUNNER_FIXTURES", "1")
	var got: int = OS.execute(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/run_tests.gd", "--", argument,
	]), output, true)
	if before.is_empty():
		OS.unset_environment("RUNNER_FIXTURES")
	else:
		OS.set_environment("RUNNER_FIXTURES", before)
	var text: String = "".join(output)
	if got == code and text.contains(marker):
		return ""
	# One line, so none of the child's own lines read as results of this run.
	return "'%s' exited %d (wanted %d), output ends: %s" % [argument, got, code, text.right(400).replace("\r", "").replace("\n", " | ")]
