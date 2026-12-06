extends RefCounted
## Slice 133: steering usage drift tuned from 0.03 to 0.015 deg/m (playtest #11).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func test_steering_usage_drift_rate_and_tolerance_distance() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(42)
	var steering: DriftingSensor = gs.steering
	var problem: String = ""
	if not is_equal_approx(steering.usage_drift_rate, 0.015):
		problem = "Expected steering usage_drift_rate 0.015, got %s." % steering.usage_drift_rate
	else:
		steering._sign = 1.0
		steering.error = steering.as_left_residual
		gs.add_rover_usage(250.0, gs.local_player_id, gs.ROVER)
		if steering.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE:
			problem = "Steering exceeded tolerance after 250 m from as_left_residual: %s." % steering.error
		else:
			gs.add_rover_usage(30.0, gs.local_player_id, gs.ROVER)
			if steering.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE:
				problem = "Steering stayed within tolerance after 280 m from as_left_residual: %s." % steering.error
	gs.free()
	return problem
