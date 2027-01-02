extends RefCounted
## Fixture for test_runner_exit_code.gd: leaves the state behind that test_fixture_state_b.gd
## (the next file) must not see.


func test_leaves_state_behind() -> String:
	GameClock.elapsed_days += 5.0
	GameClock._host_days = 6.25
	GameClock._host_limit = 6.5
	CoopWalkers.out["player_1"] = []
	CoopWalkers._heard_at["player_1"] = 1
	CoopWalkers._was_guest = true
	CoopWatch._was_guest = true
	GameState.rover_transforms["rover_fixture"] = Transform3D.IDENTITY
	GameState.player_places["player_1"] = [ZoneDepth.ZONE, 0]
	GameState.odalys_mug_sent = true
	# What a morning on the live farm can bring: a camp, skill experience, a calibration, money.
	GameState.camps_open.append(ZoneDepth.ZONE)
	GameState.player_skill_xp["player_1"] = { "uncertainty": 100 }
	GameState.last_cal_records["hygrometer"] = { "standard_uncertainty": 0.4 }
	GameState.credits += 12345
	GameState.steering.error += 3.0
	ZoneDepth.arrive_pending = true
	# A choice in the settings file, a file of its own, and a model drawn from a stand-in.
	GameSettings.set_reduced_effects(true)
	GameSettings.path = "user://fixture_settings.cfg"
	GameSettings.set_reduced_effects(true)
	ZoneScatter._model_meshes[&"fixture"] = BoxMesh.new()
	GameState.world_seed = 357
	(Engine.get_main_loop() as SceneTree).root.size = Vector2i(844, 390)
	WalkAreaScene.area_id = "fixture"
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_DPAD_UP
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	if not Input.is_action_pressed(&"ui_up"):
		return "the pad's up button must press ui_up, or the next file checks nothing"
	return ""
