extends RefCounted
## Hangs on purpose for the watchdog case in test_runner_exit_code.gd; only RUNNER_FIXTURES=1 picks it up.


func test_hangs_on_purpose() -> String:
	OS.delay_msec(60000)
	return ""
