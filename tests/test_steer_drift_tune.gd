extends RefCounted
## Slice 133 tuned steering usage drift to 0.015 deg/m (playtest #11); slice 292
## halves it again to 0.0075 (Ryan, 2026-12-10), old saves and co-op guests included.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const NEW_RATE: float = 0.0075
const OLD_RATE: float = 0.015


func _fresh() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(42)
	return gs


## A save as an old build wrote it: the steering rate and treads as given.
func _old_save(rate: float, treads: bool) -> Dictionary:
	var src: GameStateScript = _fresh()
	src.steering.usage_drift_rate = rate
	src.has_wide_treads = treads
	src.steering.error = 1.25
	var saved: Dictionary = bytes_to_var(var_to_bytes(src.farm_to_dict()))
	src.free()
	return saved


func test_steering_usage_drift_rate_and_tolerance_distance() -> String:
	var gs: GameStateScript = _fresh()
	var steering: DriftingSensor = gs.steering
	var problem: String = ""
	if not is_equal_approx(steering.usage_drift_rate, NEW_RATE):
		problem = "Expected steering usage_drift_rate %s, got %s." % [NEW_RATE, steering.usage_drift_rate]
	else:
		steering._sign = 1.0
		steering.error = steering.as_left_residual
		gs.add_rover_usage(500.0, gs.local_player_id, gs.ROVER)
		if steering.get_band() == DriftingSensor.Band.OUT_OF_TOLERANCE or absf(steering.error) > 4.0:
			problem = "Steering exceeded tolerance after 500 m from as_left_residual: %s." % steering.error
		else:
			gs.add_rover_usage(60.0, gs.local_player_id, gs.ROVER)
			if steering.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE:
				problem = "Steering stayed within tolerance after 560 m: %s." % steering.error
	gs.free()
	return problem


func test_old_save_loads_at_the_new_rate() -> String:
	var saved: Dictionary = _old_save(OLD_RATE, false)
	var gs: GameStateScript = _fresh()
	gs.put_farm(saved)
	var problem: String = ""
	if not is_equal_approx(gs.steering.usage_drift_rate, NEW_RATE):
		problem = "An old save's steering rate should load as %s, got %s." % [NEW_RATE, gs.steering.usage_drift_rate]
	elif not is_equal_approx(gs.steering.error, 1.25):
		problem = "The saved steering error must stay: %s." % gs.steering.error
	gs.free()
	return problem


func test_old_save_with_wide_treads_loads_at_new_rate_times_multiplier() -> String:
	var saved: Dictionary = _old_save(OLD_RATE * 0.5, true)
	var gs: GameStateScript = _fresh()
	gs.put_farm(saved)
	var want: float = NEW_RATE * DataManager.get_number(&"items", "wide_treads/usage_drift_multiplier", 0.5)
	var problem: String = ""
	if not is_equal_approx(gs.steering.usage_drift_rate, want):
		problem = "Wide treads should load at %s, got %s." % [want, gs.steering.usage_drift_rate]
	gs.free()
	return problem


func test_loading_twice_does_not_halve_again() -> String:
	var saved: Dictionary = _old_save(OLD_RATE * 0.5, true)
	var gs: GameStateScript = _fresh()
	gs.put_farm(saved)
	var first: float = gs.steering.usage_drift_rate
	var again: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var gs2: GameStateScript = _fresh()
	gs2.put_farm(again)
	gs2.put_farm(again)
	var problem: String = ""
	if not is_equal_approx(gs2.steering.usage_drift_rate, first):
		problem = "A second load changed the rate: %s then %s." % [first, gs2.steering.usage_drift_rate]
	gs.free()
	gs2.free()
	return problem


func test_coop_guest_matches_host_rate() -> String:
	# The host's payload may carry a stale rate (a host that loaded an old save
	# and sent it before correcting); the guest works it out from the data file.
	var problem: String = ""
	for treads: bool in [false, true]:
		var stale: float = OLD_RATE * (0.5 if treads else 1.0)
		var sent: Dictionary = _old_save(stale, treads)
		var want: float = NEW_RATE * (0.5 if treads else 1.0)
		var guest: GameStateScript = _fresh()
		FarmCommands.guest = true
		guest.put_farm(sent)
		FarmCommands.guest = false
		var host: GameStateScript = _fresh()
		host.put_farm(sent)
		if not is_equal_approx(guest.steering.usage_drift_rate, host.steering.usage_drift_rate) 				or not is_equal_approx(guest.steering.usage_drift_rate, want):
			problem = "Guest rate %s must equal host rate %s (%s, treads %s)." % [guest.steering.usage_drift_rate, host.steering.usage_drift_rate, want, treads]
		host.free()
		guest.free()
		if problem != "":
			break
	return problem


func test_save_without_treads_key_loads_full_rate() -> String:
	var saved: Dictionary = _old_save(OLD_RATE, false)
	saved.erase("has_wide_treads")
	var gs: GameStateScript = _fresh()
	gs.put_farm(saved)
	var problem: String = ""
	if not is_equal_approx(gs.steering.usage_drift_rate, NEW_RATE):
		problem = "A save with no treads key should load at %s, got %s." % [NEW_RATE, gs.steering.usage_drift_rate]
	gs.free()
	return problem
