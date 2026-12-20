extends RefCounted
## Slice 275: dust-storm days cut rover range (capacity x 0.7). Derived only from the
## synced day and world seed, so host and guest agree with no message or save field.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(7)
	return gs


func _find_day(storm: bool) -> int:
	for day: int in range(1, 401):
		if Weather.storm_on(7, day) == storm:
			return day
	return 0


func _set_day(day: int) -> void:
	GameClock.elapsed_days = float(day - 1) + 0.5


func test_storm_day_capacity_is_seventy_percent_of_clear_day() -> String:
	var storm_day: int = _find_day(true)
	var clear_day: int = _find_day(false)
	if storm_day == 0 or clear_day == 0:
		return "Seed 7 needs a storm day and a clear day within 400 days."
	var held: float = GameClock.elapsed_days
	var gs: GameStateScript = _state()
	_set_day(clear_day)
	var clear_cap: float = gs.rover_capacity(gs.ROVER)
	_set_day(storm_day)
	var storm_cap: float = gs.rover_capacity(gs.ROVER)
	gs.free()
	GameClock.elapsed_days = held
	if not is_equal_approx(storm_cap, 0.7 * clear_cap):
		return "Storm capacity must be 0.7 x clear (%f), got %f." % [clear_cap, storm_cap]
	return ""


func test_storm_day_drains_more_fuel_for_same_metres() -> String:
	var storm_day: int = _find_day(true)
	var clear_day: int = _find_day(false)
	var held: float = GameClock.elapsed_days
	var clear_gs: GameStateScript = _state()
	var storm_gs: GameStateScript = _state()
	_set_day(clear_day)
	clear_gs.drain_rover_fuel(clear_gs.ROVER, 1000.0)
	_set_day(storm_day)
	storm_gs.drain_rover_fuel(storm_gs.ROVER, 1000.0)
	GameClock.elapsed_days = held
	var clear_left: float = clear_gs.rover_fuel_liters(clear_gs.ROVER)
	var storm_left: float = storm_gs.rover_fuel_liters(storm_gs.ROVER)
	clear_gs.free()
	storm_gs.free()
	if not is_equal_approx(20.0 - storm_left, (20.0 - clear_left) / 0.7):
		return "Storm drain must be 1/0.7 of the clear drain, clear=%f storm=%f." % [clear_left, storm_left]
	return ""


func test_host_and_guest_agree_on_storm_range_factor() -> String:
	var held: float = GameClock.elapsed_days
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	for day: int in [_find_day(true), _find_day(false)]:
		_set_day(day)
		if not is_equal_approx(host.storm_range_factor(), guest.storm_range_factor()):
			GameClock.elapsed_days = held
			host.free()
			guest.free()
			return "Host and guest disagree on day %d." % day
	_set_day(_find_day(true))
	var storm: float = host.storm_range_factor()
	_set_day(_find_day(false))
	var clear: float = host.storm_range_factor()
	host.free()
	guest.free()
	GameClock.elapsed_days = held
	if not is_equal_approx(storm, 0.7) or not is_equal_approx(clear, 1.0):
		return "Factor must be 0.7 on storm and 1.0 on clear, got %f / %f." % [storm, clear]
	return ""


func test_factor_follows_the_world_seed() -> String:
	var held: float = GameClock.elapsed_days
	var a: GameStateScript = _state()
	var b: GameStateScript = _state()
	b.set_world_seed(8)
	var found: bool = false
	var bad: String = ""
	for day: int in range(1, 401):
		if Weather.storm_on(7, day) != Weather.storm_on(8, day):
			_set_day(day)
			found = true
			if is_equal_approx(a.storm_range_factor(), b.storm_range_factor()):
				bad = "Seeds 7 and 8 differ on day %d but the factor does not." % day
			break
	GameClock.elapsed_days = held
	a.free()
	b.free()
	if not found:
		return "Seeds 7 and 8 need a day where only one storms."
	return bad
