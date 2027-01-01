extends "res://tests/coop_net.gd"
## The river pump on the west bank, rules and saves (slice 389).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const WD1: String = "reference_gauge"


func _with_farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(389)
	farm.reset_credibility()
	farm.steering.error = 0.0
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	RiverPump.wake(farm)
	walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
	# The bench time spent here must not age the shared game: its steering drifts with the
	# clock, and a later test that drives would see it.
	var quiet: bool = GameClock.is_blocking_signals()
	GameClock.set_block_signals(true)
	var result: Variant = body.call(farm, walkers)
	GameClock.set_block_signals(quiet)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	return result if result is String else "The test stopped early."


func _meter(walkers: Node) -> void:
	walkers.stand(HOST, Vector3(RiverPump.METER_AT.x, 0.0, RiverPump.METER_AT.y))


func _prime(farm: GameStateScript) -> void:
	farm.river_secret = {"gauge": "after", "offset": 25.0, "meter": 1.12}
	RiverPump._settle(farm)


func _test_all(farm: GameStateScript) -> void:
	farm.river_test("before", MinigameScore.SKIPPED, HOST)
	farm.river_test("after", MinigameScore.SKIPPED, HOST)


func test_true_pressure_flow_and_edges() -> String:
	var state: Dictionary = {"on": true, "speed": 13}
	if RiverPump.true_before(state) != 47.0 or RiverPump.true_boost(state) != 78.0 or RiverPump.true_after(state) != 125.0:
		return "At speed 13, true before/boost/after should be 47/78/125 kPa."
	state.speed = 15
	if RiverPump.true_boost(state) != 90.0 or RiverPump.true_flow_state(state) != "steady" or RiverPump.true_flow_lpm_state(state) != 30.0:
		return "At the low healthy edge, flow should be steady at 30 L/min."
	state.speed = 18
	if RiverPump.true_boost(state) != 108.0 or RiverPump.true_flow_state(state) != "steady":
		return "The healthy high edge should remain steady."
	state.speed = 19
	if RiverPump.true_flow_state(state) != "relief" or RiverPump.true_flow_lpm_state(state) != 50.0:
		return "Above the healthy band the relief lifts, with flow capped."
	state.speed = 10
	if RiverPump.true_flow_state(state) != "none" or RiverPump.true_flow_lpm_state(state) != 0.0:
		return "At 60 kPa boost and under, nothing should come out of the pipe."
	state.speed = 11
	if RiverPump.true_flow_state(state) != "dribble" or RiverPump.true_flow_lpm_state(state) != 6.0:
		return "Just over 60 kPa boost the pipe should dribble at 6 L/min."
	state.on = false
	if RiverPump.true_before(state) != 60.0 or RiverPump.true_after(state) != 60.0 or RiverPump.true_flow_state(state) != "none":
		return "A stopped pump leaves both true gauges at 60 kPa with no flow."
	return ""


func test_secret_draw_and_initial_clue() -> String:
	var gauges: Dictionary = {"before": 0, "after": 0}
	for seed: int in 210:
		var secret: Dictionary = RiverPump.draw_secret(seed)
		gauges[secret.gauge] += 1
		var offset: float = float(secret.offset)
		if absf(offset) < 21.0 or absf(offset) > 30.0 or (secret.gauge == "before" and offset >= 0.0) \
				or (secret.gauge == "after" and offset <= 0.0) or secret.meter < 1.08 or secret.meter > 1.15:
			return "World %d drew a river secret out of range." % seed
		if RiverPump.draw_secret(seed) != secret:
			return "The same world should always hide the same errors."
	if gauges.before == 0 or gauges.after == 0:
		return "Both river gauges should be drawn over the seed set."
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.river_secret = {"gauge": "after", "offset": 25.0, "meter": 1.12}
		RiverPump.wake(farm)
		if farm.river_state.dial_before == farm.river_state.dial_after:
			return "The stopped pump should expose the lying dial."
		if not farm.river_power(true, HOST).ok or not farm.river_listen(HOST).ok or farm.river_state.last != "listen_low":
			return "At the start speed the shown boost may be healthy, but the true clue must say low."
		if GaugeRules.band_state(RiverPump.shown_boost(farm.river_state), RiverPump.band_lo(), RiverPump.band_hi()) != GaugeRules.IN:
			return "At the start speed the shown boost should be in band."
		return ""
	)


func test_hand_tests_trim_and_ready_path() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_prime(farm)
		farm.owned_standards[WD1] = 0
		if not farm.river_power(true, HOST).ok:
			return "Pump should turn on."
		var before_test: Dictionary = farm.river_state.tests.duplicate(true)
		if not farm.river_test("before", 49, HOST).ok or farm.river_state.tests != before_test:
			return "A poor score costs time but records nothing."
		if not farm.river_test("before", 50, HOST).ok or not farm.river_state.tests.before.ok:
			return "The true before gauge should test within tolerance."
		if farm.river_trim("before", HOST).ok:
			return "Trimming an agreeing gauge should be refused free."
		if not farm.river_test("after", MinigameScore.SKIPPED, HOST).ok or farm.river_state.tests.after.ok:
			return "A skipped test should run and find the liar."
		if not farm.river_trim("after", HOST).ok or not farm.river_state.tests.after.is_empty():
			return "Trim should clear the liar's old test."
		if not farm.river_test("after", 60, HOST).ok or not farm.river_state.tests.after.ok:
			return "The trimmed gauge should pass its retest."
		if not RiverPump.gauges_ok(farm):
			return "Both present trims should have passing tests."
		if not farm.river_speed(15, HOST).ok or farm.river_state.flowing != "steady":
			return "Speed 15 should be steady."
		return ""
	)


func test_tank_proof_and_factor_recheck() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		farm.river_power(true, HOST)
		farm.river_speed(18, HOST)
		_meter(walkers)
		var day: float = GameClock.elapsed_days
		var short: Dictionary = farm.river_prove(20.0, HOST)
		if not short.ok or farm.river_state.proof != {} or GameClock.elapsed_days == day:
			return "A short run costs time but leaves no proof."
		if farm.river_prove(0.0, HOST).ok or farm.river_prove(601.0, HOST).ok:
			return "Invalid durations should be refused."
		if not farm.river_prove(240.0, HOST).ok or not farm.river_state.proof.spilled or farm.river_state.proof.ok:
			return "A long tank run should spill and cannot prove the meter."
		if farm.river_set_meter(HOST).ok:
			return "A spilled proof cannot set the meter."
		farm.river_speed(15, HOST)
		var old_factor: float = float(farm.river_state.factor)
		if not farm.river_prove(120.0, HOST).ok:
			return "A 120 second tank run should complete."
		var proof: Dictionary = farm.river_state.proof.duplicate(true)
		if proof.spilled or not is_finite(float(proof.error_pct)):
			return "The 120 second proof should fit and have a finite error."
		if not farm.river_set_meter(HOST).ok or farm.river_state.proof != {} or farm.river_state.factor == old_factor:
			return "Setting the meter should adjust the factor and clear its proof."
		if not farm.river_prove(120.0, HOST).ok:
			return "The meter should be proved again after setting."
		return ""
	)


## The worksheet adds up from its own numbers, and one setting is enough on every farm at 120 s.
func test_a_set_meter_proves_on_every_farm() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var failed: Array[String] = []
		for seed_value: int in 100:
			farm.world_seed = seed_value
			farm.river_state = {}
			# A fixed draw per world, so a failure here can be run again.
			farm.river_secret = RiverPump.draw_secret(seed_value)
			farm.river_power(true, HOST)
			farm.river_speed(15 + seed_value % 4, HOST)
			_meter(walkers)
			for run: int in 2:
				farm.river_prove(120.0, HOST)
				var proof: Dictionary = farm.river_state.proof
				var net: float = float(proof.gross_kg) - float(proof.tare_kg)
				if absf((float(proof.meter_l) - net) / net * 100.0 - float(proof.error_pct)) > 0.051:
					failed.append("%d: %s does not add up" % [seed_value, proof])
				if bool(proof.ok) != (run == 1):
					failed.append("%d: run %d gave %s" % [seed_value, run + 1, proof])
				if run == 0:
					farm.river_set_meter(HOST)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
			walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
		return "" if failed.is_empty() else str(failed.slice(0, 4))
	)


func test_reach_roles_and_state_validation() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		var snapshot: Dictionary = farm.river_state.duplicate(true)
		walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x + RiverPump.REACH_M + 0.1, 0.0, RiverPump.PUMP_AT.y))
		if farm.river_power(true, HOST).line != RiverPump.line("too_far"):
			return "The pump reach should be enforced."
		walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
		if farm.river_power(true, farm.MANAGER_ID).line != RiverPump.line("players_only"):
			return "The manager must not work the pump."
		if RiverPump.problem(snapshot) != "":
			return "A fresh state should validate."
		for change: Dictionary in [{"speed": 13.5}, {"on": 1}, {"factor": NAN}, {"dial_after": INF}, {"flowing": "flood"}, {"last": "mystery"}, {"trim_before": "x"},
				{"runs": -1}, {"hours": -1.0}, {"tests": {"before": {}}}, {"proof": {"ok": true}}, {"wat": true}]:
			if RiverPump.problem(snapshot.merged(change, true)) == "":
				return "problem() accepted %s." % [change]
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for secret: Dictionary in [{"gauge": "middle", "offset": 25.0, "meter": 1.1}, {"gauge": "after", "offset": "x", "meter": 1.1},
				{"gauge": "after", "offset": 25.0, "meter": NAN}, {"gauge": "after", "offset": 25.0}, {"gauge": "after", "offset": 25.0, "meter": 1.1, "wat": 1}]:
			if RiverPump.secret_problem(secret) == "" or farm.farm_from_dict(saved.merged({"river_secret": secret}, true)) == "":
				return "A save with the secret %s must be refused." % [secret]
		if farm.farm_from_dict(saved.merged({"river_state": snapshot.merged({"speed": 13.5}, true)}, true)) == "":
			return "A save with half a speed notch must be refused."
		return ""
	)


func test_save_round_trip_and_legacy_state() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_prime(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if not saved.has("river_state") or not saved.has("river_secret"):
			return "The save should carry pump state and host secret."
		var state: Dictionary = farm.river_state.duplicate(true)
		var secret: Dictionary = farm.river_secret.duplicate(true)
		farm.river_state = {}
		farm.river_secret = {}
		if farm.farm_from_dict(saved) != "" or farm.river_state != state or farm.river_secret != secret:
			return "The river pump should survive a save round trip."
		var old: Dictionary = saved.duplicate(true)
		old.erase("river_state")
		old.erase("river_secret")
		if farm.farm_from_dict(old) != "" or not farm.river_state.is_empty() or not farm.river_secret.is_empty():
			return "An old save without pump keys should load with defaults."
		return ""
	)


## Guests have the world seed, so it alone must not decide the pump's hidden values (slice 393).
func test_the_first_secret_is_not_the_world_seeds_draw() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.set_world_seed(393)
		var drawn: Array[Dictionary] = []
		for each: int in 8:
			farm.river_state = {}
			farm.river_secret = {}
			RiverPump.wake(farm)
			var pump_part: Dictionary = farm.river_secret.duplicate(true)
			pump_part.erase("plant")
			if pump_part.size() != 3 or not RiverPump._secret_fits(pump_part):
				return "A fresh farm should draw a pump secret that fits."
			drawn.append(pump_part)
		# A fixed salt would also be something a guest can work out: the same seed must differ.
		if drawn.all(func(one: Dictionary) -> bool: return one == drawn[0]):
			return "Eight fresh farms on one world all drew the same pump: nothing host-only decides it."
		return ""
	)


## A farm saved before slice 393 holds the world seed's own draw, and keeps it with its work.
func test_a_saved_pump_keeps_its_values_and_its_work() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.set_world_seed(393)
		farm.river_secret = RiverPump.draw_secret(farm.world_seed)
		RiverPump.wake(farm)
		farm.owned_standards[WD1] = 0
		farm.river_power(true, HOST)
		var liar: String = farm.river_secret.gauge
		_test_all(farm)
		farm.river_trim(liar, HOST)
		farm.river_test(liar, MinigameScore.SKIPPED, HOST)
		farm.river_speed(16, HOST)
		_meter(walkers)
		farm.river_prove(180.0, HOST)
		farm.river_set_meter(HOST)
		farm.river_prove(180.0, HOST)
		if not RiverPump.ready(farm):
			return "The pump should be ready before this test saves it."
		var state: Dictionary = farm.river_state.duplicate(true)
		var secret: Dictionary = farm.river_secret.duplicate(true)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		farm.river_state = {}
		farm.river_secret = {}
		if farm.farm_from_dict(saved) != "":
			return "The save should load."
		RiverPump.wake(farm)
		if farm.river_secret != secret or farm.river_state != state or not RiverPump.ready(farm):
			return "A saved pump should come back with its values and finished work."
		return ""
	)


func _prime_before(farm: GameStateScript) -> void:
	farm.river_secret = {"gauge": "before", "offset": -25.0, "meter": 1.12}
	RiverPump._settle(farm)


func test_a_lying_before_gauge_flatters_the_pump_too() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_prime_before(farm)
		farm.owned_standards[WD1] = 0
		farm.river_power(true, HOST)
		if farm.river_state.dial_before != 22.0 or farm.river_state.dial_after != 125.0:
			return "At speed 13 the dials should read 22 and 125, got %s and %s." % [farm.river_state.dial_before, farm.river_state.dial_after]
		if GaugeRules.band_state(RiverPump.shown_boost(farm.river_state), RiverPump.band_lo(), RiverPump.band_hi()) != GaugeRules.IN:
			return "The low before gauge should make a weak pump look healthy."
		if farm.river_listen(HOST).line != RiverPump.line("listen_low"):
			return "The pipe should still sound weak."
		_test_all(farm)
		if farm.river_state.tests.before.ok or not farm.river_state.tests.after.ok:
			return "The hand test should catch the before gauge and clear the after gauge."
		if not farm.river_trim("before", HOST).ok or farm.river_state.trim_before != 25 or farm.river_state.dial_before != 47.0:
			return "The trim should bring the before gauge to 47 kPa, got %s." % [farm.river_state.dial_before]
		if not farm.river_test("before", MinigameScore.SKIPPED, HOST).ok or not RiverPump.gauges_ok(farm):
			return "The trimmed before gauge should pass its retest."
		return ""
	)


func test_every_drawn_liar_makes_the_first_look_healthy() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for seed: int in 120:
			farm.river_secret = RiverPump.draw_secret(seed)
			farm.river_state.on = true
			RiverPump._settle(farm)
			if GaugeRules.band_state(RiverPump.shown_boost(farm.river_state), RiverPump.band_lo(), RiverPump.band_hi()) != GaugeRules.IN \
					or farm.river_state.flowing != "dribble":
				return "World %d: the dials should say healthy while the pipe only dribbles." % seed
			farm.river_state.on = false
			RiverPump._settle(farm)
			if absf(RiverPump.shown_boost(farm.river_state)) < 21.0:
				return "World %d: a stopped pump should show the two dials apart." % seed
		return ""
	)


func test_the_sound_follows_the_water_not_the_dials() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for secret: Dictionary in [{"gauge": "after", "offset": 30.0, "meter": 1.12}, {"gauge": "before", "offset": -30.0, "meter": 1.08}]:
			farm.river_secret = secret
			farm.river_power(false, HOST)
			if farm.river_listen(HOST).line != RiverPump.line("listen_off"):
				return "A stopped pump should be quiet."
			farm.river_power(true, HOST)
			for step: Array in [[5, "listen_none", "none"], [10, "listen_none", "none"], [13, "listen_low", "dribble"],
					[15, "listen_steady", "steady"], [18, "listen_steady", "steady"], [19, "listen_high", "relief"]]:
				farm.river_speed(step[0], HOST)
				if farm.river_listen(HOST).line != RiverPump.line(step[1]) or farm.river_state.flowing != step[2] or farm.river_state.last != step[1]:
					return "Speed %d should sound like %s and look like %s." % step
		return ""
	)


func test_lines_are_filled_in_plain_numbers() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		farm.owned_standards[WD1] = 0
		var said: Array[String] = [farm.river_power(true, HOST).line, farm.river_speed(26, HOST).line, farm.river_speed(18, HOST).line,
			farm.river_test("before", MinigameScore.SKIPPED, HOST).line, farm.river_test("after", MinigameScore.SKIPPED, HOST).line, farm.river_trim("after", HOST).line]
		_meter(walkers)
		said.append_array([farm.river_prove(601.0, HOST).line, farm.river_prove(120.0, HOST).line, farm.river_set_meter(HOST).line])
		for words: String in said:
			if words == "" or words.contains("%") and not words.contains(" %;") or words.contains("[") or words.contains("%s"):
				return "A line is not filled in: '%s'" % words
		if not said[1].contains("25") or not said[6].contains("600"):
			return "A refused number should say the limit: '%s' / '%s'" % [said[1], said[6]]
		return ""
	)


func test_the_view_copes_with_a_farm_that_has_no_pump_yet() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.river_state = {}
		farm.river_secret = {}
		var shown: Dictionary = RiverPump.view(farm)
		if shown.ready or shown.boost_shown != 0.0 or shown.legal.river_prove or shown.legal.river_set_meter or shown.legal.river_trim_before:
			return "An empty pump should show nothing and offer no meter work."
		if RiverPump.ready(farm) or RiverPump.gauges_ok(farm) or RiverPump.meter_ok(farm) or RiverPump.meter_lpm(farm) != 0.0:
			return "The readers should be safe on an empty pump."
		RiverPump.wake(farm)
		var woken: Dictionary = farm.river_state.duplicate(true)
		RiverPump.wake(farm)
		if woken.is_empty() or farm.river_state != woken or RiverPump.problem(woken) != "" or RiverPump.secret_problem(farm.river_secret) != "":
			return "Waking should fill in one valid pump, once."
		return ""
	)


func test_the_whole_job_ends_ready_and_saves_at_every_step() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		for seed: int in [1, 2, 3, 4, 5, 6]:
			farm.river_state = {}
			farm.river_secret = RiverPump.draw_secret(seed)
			walkers.stand(HOST, Vector3(RiverPump.PUMP_AT.x, 0.0, RiverPump.PUMP_AT.y))
			farm.owned_standards[WD1] = 0
			GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.4
			farm.river_power(true, HOST)
			var liar: String = farm.river_secret.gauge
			_test_all(farm)
			farm.river_trim(liar, HOST)
			farm.river_test(liar, MinigameScore.SKIPPED, HOST)
			farm.river_speed(16, HOST)
			if RiverPump.ready(farm) or not RiverPump.gauges_ok(farm):
				return "World %d: good gauges alone should not make the pump ready." % seed
			_meter(walkers)
			farm.river_prove(180.0, HOST)
			if RiverPump.meter_ok(farm) or farm.river_state.proof.spilled:
				return "World %d: the meter should fail its first proof without a spill." % seed
			farm.river_set_meter(HOST)
			farm.river_prove(180.0, HOST)
			if not RiverPump.ready(farm):
				return "World %d: the pump should be ready, got %s." % [seed, farm.river_state]
			if absf(RiverPump.meter_lpm(farm) / RiverPump.true_flow_lpm(farm) - 1.0) > 0.02:
				return "World %d: the set meter should be within 2 %% of the truth." % seed
			if RiverPump.problem(bytes_to_var(var_to_bytes(farm.river_state))) != "":
				return "World %d: the finished pump should save." % seed
		return ""
	)


func test_the_meter_counts_on_when_the_tank_spills() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		farm.river_power(true, HOST)
		farm.river_speed(18, HOST)
		_meter(walkers)
		farm.river_prove(600.0, HOST)
		var proof: Dictionary = farm.river_state.proof
		if not proof.spilled or proof.gross_kg != 140.0 or proof.meter_l < 500.0:
			return "A ten minute run should leave a full tank and a meter far past it: %s" % [proof]
		return RiverPump.problem(farm.river_state)
	)


## A pump with both gauges tested, water running and the meter proved, as a save holds it.
func _worked_save(farm: GameStateScript, walkers: Node) -> Dictionary:
	_prime(farm)
	farm.owned_standards[WD1] = 0
	_test_all(farm)
	farm.river_trim("after", HOST)
	farm.river_test("after", MinigameScore.SKIPPED, HOST)
	farm.river_power(true, HOST)
	farm.river_speed(15, HOST)
	_meter(walkers)
	farm.river_prove(180.0, HOST)
	farm.river_set_meter(HOST)
	farm.river_prove(180.0, HOST)
	return bytes_to_var(var_to_bytes(farm.farm_to_dict()))


## Loads `saved`, wakes the pump, and says what is wrong if that isn't settled at once.
func _reload(farm: GameStateScript, saved: Dictionary) -> String:
	var refused: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(saved)))
	if refused != "":
		return "The save was refused: " + refused
	RiverPump.wake(farm)
	if RiverPump.problem(farm.river_state) != "" or RiverPump.secret_problem(farm.river_secret) != "":
		return "The repaired pump would not save."
	var state: Dictionary = farm.river_state.duplicate(true)
	var secret: Dictionary = farm.river_secret.duplicate(true)
	RiverPump.wake(farm)
	return "" if farm.river_state == state and farm.river_secret == secret else "A second wake changed the pump again."


func test_a_pump_saved_under_other_numbers_loads_and_is_put_right() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var saved: Dictionary = _worked_save(farm, walkers)
		if not RiverPump.ready(farm):
			return "The pump should be ready before this test starts: %s" % [farm.river_state]
		var good: Dictionary = saved.river_state
		var why: String = _reload(farm, saved)
		if why != "" or farm.river_state != good:
			return "A good save should come back as it was. " + why
		var other_test := {"ref": [100.0, 200.0], "dial": [100.0, 200.0], "ok": true}
		# What the save holds, then what a farm shows once it is awake.
		var cases: Array[Array] = [
			[{"speed": 40}, {"speed": RiverPump.whole("SPEED_MAX"), "tests": good.tests, "proof": good.proof}],
			[{"trim_before": 55}, {"trim_before": RiverPump.whole("TRIM_MAX"), "tests": {"before": {}, "after": good.tests.after}, "proof": good.proof}],
			[{"factor": 2.0}, {"factor": RiverPump.num("FACTOR_MAX"), "tests": good.tests, "proof": {}}],
			[{"proof": good.proof.merged({"tare_kg": 5.0}, true)}, {"factor": good.factor, "tests": good.tests, "proof": {}}],
			[{"tests": {"before": good.tests.before, "after": other_test}}, {"tests": {"before": good.tests.before, "after": {}}, "proof": good.proof}],
		]
		for case: Array in cases:
			why = _reload(farm, saved.merged({"river_state": good.merged(case[0], true)}, true))
			if why != "":
				return "%s: %s" % [case[0], why]
			for key: String in case[1]:
				if farm.river_state[key] != case[1][key]:
					return "Loaded with %s, %s should be %s, got %s." % [case[0], key, case[1][key], farm.river_state[key]]
		# An error today's numbers can't draw is drawn again, and the work done on it starts over.
		for secret: Dictionary in [{"gauge": "after", "offset": 60.0, "meter": 1.12}, {"gauge": "before", "offset": 25.0, "meter": 1.12},
				{"gauge": "after", "offset": 25.0, "meter": 1.5}]:
			why = _reload(farm, saved.merged({"river_secret": secret}, true))
			var state: Dictionary = farm.river_state
			# The plant's part (slice 390) is drawn on its own; the pump's part is the 389 draw.
			var pump_part: Dictionary = farm.river_secret.duplicate(true)
			pump_part.erase("plant")
			if why != "" or pump_part.size() != 3 or pump_part == secret or not RiverPump._secret_fits(pump_part):
				return "The secret %s should be drawn again. %s" % [secret, why]
			if state.trim_after != 0 or state.factor != RiverPump.num("FACTOR_START") or state.proof != {} or state.tests != {"before": {}, "after": {}}:
				return "With a new secret the old trims and results should go: %s" % [state]
			if not state.on or state.speed != 15 or state.hours != good.hours:
				return "A new secret should leave the pump running as it was: %s" % [state]
		return ""
	)


## Runs `body` with some of the data file's numbers changed.
func _with_numbers(changes: Dictionary, body: Callable) -> String:
	var model: Dictionary = DataManager._raw[&"river_pump"]["model"]
	var held: Dictionary = model.duplicate(true)
	model.merge(changes, true)
	var result: Variant = body.call()
	model.clear()
	model.merge(held)
	return result if result is String else "The test stopped early."


func test_changing_the_data_file_does_not_lock_a_farm_out() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var saved: Dictionary = _worked_save(farm, walkers)
		for change: Dictionary in [{"OFFSET_MIN": 31, "OFFSET_MAX": 35}, {"METER_MIN": 1.2, "METER_MAX": 1.3}, {"METER_STEP": 0.05},
				{"SPEED_MAX": 10}, {"TRIM_MAX": 20.0}, {"TARE_KG": 25.0}, {"TANK_L": 60.0}, {"PROVE_MIN_S": 200.0}, {"PROVE_MAX_S": 170.0},
				{"TEST_POINTS": [100.0, 200.0]}, {"FACTOR_MIN": 0.95}]:
			var why: String = _with_numbers(change, func() -> String:
				var refused: String = _reload(farm, saved)
				if refused != "":
					return refused
				return "" if farm.river_state != saved.river_state else "The change made no difference to the pump."
			)
			if why != "":
				return "With %s in the data file: %s" % [change, why]
		return _reload(farm, saved)
	)


func test_a_short_run_keeps_the_last_good_one() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_worked_save(farm, walkers)
		var proof: Dictionary = farm.river_state.proof.duplicate(true)
		var day: float = GameClock.elapsed_days
		var answer: Dictionary = farm.river_prove(RiverPump.num("PROVE_MIN_S") - 1.0, HOST)
		if not answer.ok or answer.line != RiverPump.line("prove_short") or farm.river_state.last != "prove_short" or GameClock.elapsed_days == day:
			return "A short run should cost its time and say it proves nothing: %s" % [answer.line]
		if farm.river_state.proof != proof or not RiverPump.ready(farm):
			return "A short run should leave the last good run standing."
		return ""
	)


func test_a_trim_says_what_it_really_changed() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		return _with_numbers({"TRIM_MAX": 20.0}, func() -> String:
			_prime(farm)
			farm.owned_standards[WD1] = 0
			farm.river_test("after", MinigameScore.SKIPPED, HOST)
			var said: String = farm.river_trim("after", HOST).line
			if farm.river_state.trim_after != -20 or said != RiverPump.line("trimmed") % [RiverPump.line("gauge_after"), SP811.number(-20.0, 0)]:
				return "A trim stopped by its limit should say what it changed: %s, %s." % [farm.river_state.trim_after, said]
			return ""
		)
	)


func test_a_spill_goes_by_the_stopwatch() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		farm.river_power(true, HOST)
		farm.river_speed(18, HOST)
		_meter(walkers)
		var day: float = GameClock.elapsed_days
		var full_s: float = RiverPump.num("TANK_L") * 60.0 / RiverPump.true_flow_lpm(farm)
		for run: int in 12:
			GameClock.elapsed_days = day
			farm.river_prove(full_s, HOST)
			if farm.river_state.proof.spilled or farm.river_state.proof.gross_kg > 140.0:
				return "Stopped as the tank fills, run %d should not spill: %s" % [run, farm.river_state.proof]
			GameClock.elapsed_days = day
			farm.river_prove(full_s + 0.5, HOST)
			if not farm.river_state.proof.spilled or farm.river_state.proof.gross_kg != 140.0:
				return "Stopped after the tank filled, run %d should have spilled: %s" % [run, farm.river_state.proof]
		return ""
	)


## The panel's hint: in a longer run, being one second off with the stopwatch matters less.
func test_a_long_run_always_proves_a_set_meter_and_a_short_one_may_not() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		farm.river_power(true, HOST)
		farm.river_speed(15, HOST)
		_meter(walkers)
		var day: float = GameClock.elapsed_days
		var failed: Dictionary[float, int] = {RiverPump.num("PROVE_MIN_S"): 0, 180.0: 0}
		for seconds: float in failed:
			for run: int in 60:
				GameClock.elapsed_days = day
				farm.river_state.factor = 1.0
				farm.river_state.proof = {}
				farm.river_state.runs = run * 2
				RiverPump._settle(farm)
				farm.river_prove(seconds, HOST)
				if RiverPump.meter_ok(farm):
					return "The meter as found should fail a %s s run." % seconds
				farm.river_set_meter(HOST)
				farm.river_prove(seconds, HOST)
				failed[seconds] += 0 if RiverPump.meter_ok(farm) else 1
		if failed[180.0] != 0 or failed[RiverPump.num("PROVE_MIN_S")] == 0 or failed[RiverPump.num("PROVE_MIN_S")] > 30:
			return "A set meter should always pass at 180 s, and mostly at the shortest run: %s of 60 failed." % [failed]
		return ""
	)
