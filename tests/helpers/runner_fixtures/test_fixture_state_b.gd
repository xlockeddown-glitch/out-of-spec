extends RefCounted
## Fixture for test_runner_exit_code.gd: runs after test_fixture_state_a.gd. Its own tests must not
## reach each other either.

const FRESH_MODELS_EACH_TEST := true


func test_starts_clean() -> String:
	if GameClock.elapsed_days >= 5.0 or GameClock._host_days != 0.0 or GameClock._host_limit != 0.0:
		return "the clock kept the last file's time"
	if not CoopWalkers.out.is_empty() or not CoopWalkers._heard_at.is_empty():
		return "a player from the last file is still on foot"
	if CoopWalkers._was_guest or CoopWatch._was_guest:
		return "this machine still counts as a guest that just left a host"
	if GameState.rover_transforms.has("rover_fixture"):
		return "a rover from the last file is still parked"
	if not GameState.player_places.is_empty():
		return "a player from the last file is still away in a zone"
	if GameState.odalys_mug_sent:
		return "the last file's mug is still in the dome"
	if not GameState.camps_open.is_empty() or not GameState.player_skill_xp.is_empty() or not GameState.last_cal_records.is_empty():
		return "the live farm kept the last file's camp, skill experience or calibration"
	if GameState.credits >= 12345:
		return "the live farm kept the last file's money: %d CR" % GameState.credits
	if GameState.steering.error != 0.0:
		return "the steering kept the last file's drift of %.2f" % GameState.steering.error
	if ZoneDepth.arrive_pending:
		return "the last file's rover is still due to arrive in a zone"
	if Input.is_action_pressed(&"ui_up"):
		return "a button the last file pressed is still held"
	if GameSettings.path != "user://test_run_settings.cfg" or GameSettings.reduced_effects():
		return "the last file's setting is still on, or its settings file still in use: %s" % GameSettings.path
	if not ZoneScatter._model_meshes.is_empty():
		return "a model from the last file is still kept"
	if GameState.world_seed != 0:
		return "the farm kept the last file's seed %d" % GameState.world_seed
	if (Engine.get_main_loop() as SceneTree).root.size == Vector2i(844, 390):
		return "the window kept the last file's size"
	if WalkAreaScene.area_id != "":
		return "the last file's place is still open"
	# For the next test in this file.
	ZoneScatter._model_meshes[&"fixture"] = BoxMesh.new()
	GameState.world_seed = 357
	return ""


func test_the_next_test_starts_clean() -> String:
	if not ZoneScatter._model_meshes.is_empty():
		return "a model from the last test is still kept"
	return "" if GameState.world_seed == 0 else "the farm kept the last test's seed %d" % GameState.world_seed
