extends RefCounted
## Fixture for test_runner_exit_code.gd: runs after test_fixture_state_a.gd.


func test_starts_clean() -> String:
	if GameClock.elapsed_days >= 5.0 or GameClock._host_days != 0.0 or GameClock._host_limit != 0.0:
		return "the clock kept the last file's time"
	if not CoopWalkers.out.is_empty() or not CoopWalkers._heard_at.is_empty():
		return "a player from the last file is still on foot"
	if GameState.rover_transforms.has("rover_fixture"):
		return "a rover from the last file is still parked"
	if not GameState.player_places.is_empty():
		return "a player from the last file is still away in a zone"
	if GameState.odalys_mug_sent:
		return "the last file's mug is still in the dome"
	if GameState.steering.error != 0.0:
		return "the steering kept the last file's drift of %.2f" % GameState.steering.error
	if ZoneDepth.arrive_pending:
		return "the last file's rover is still due to arrive in a zone"
	if Input.is_action_pressed(&"ui_up"):
		return "a button the last file pressed is still held"
	return ""
