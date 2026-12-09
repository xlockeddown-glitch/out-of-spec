extends RefCounted
## Fails on purpose, for test_runner_exit_code.gd; only a RUNNER_FIXTURES=1 run picks it up.


func test_fails_on_purpose() -> String:
	return "deliberate failure"
