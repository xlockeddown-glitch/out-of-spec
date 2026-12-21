extends RefCounted
## Fixture for test_runner_exit_code.gd: leaves the state behind that test_fixture_state_b.gd
## (the next file) must not see.


func test_leaves_state_behind() -> String:
	GameClock.elapsed_days += 5.0
	GameClock._host_days = 6.25
	GameClock._host_limit = 6.5
	CoopWalkers.out["player_1"] = []
	CoopWalkers._heard_at["player_1"] = 1
	return ""
