extends RefCounted
## Fixture for test_runner_exit_code.gd: runs after test_fixture_state_a.gd.


func test_starts_clean() -> String:
	if GameClock.elapsed_days >= 5.0 or GameClock._host_days != 0.0 or GameClock._host_limit != 0.0:
		return "the clock kept the last file's time"
	if not CoopWalkers.out.is_empty() or not CoopWalkers._heard_at.is_empty():
		return "a player from the last file is still on foot"
	return ""
