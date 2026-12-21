extends "res://tests/coop_net.gd"
## The clean water plant on the west bank pad, rules and saves (slice 390).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const WD1: String = "reference_gauge"
const SECRET_WORDS: Array[String] = ["clog", "stuck", "urv", "gain", "tank", "dir"]


## Copied from tests/test_river_pump.gd: the clock's signals are blocked, so moving it here
## never ages the live GameState.
func _with_farm(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(390)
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
	walkers.stand(HOST, Vector3(WaterPlant.PANEL_AT.x, 0.0, WaterPlant.PANEL_AT.y))
	var quiet: bool = GameClock.is_blocking_signals()
	GameClock.set_block_signals(true)
	GameClock.morning_waits = false
	var result: Variant = body.call(farm, walkers)
	GameClock.set_block_signals(quiet)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	return result if result is String else "The test stopped early."


func _at(walkers: Node, spot: Vector2) -> void:
	walkers.stand(HOST, Vector3(spot.x, 0.0, spot.y))


## A pump that RiverPump.ready() trusts, as a finished 389 job leaves it.
func _ready_pump(farm: GameStateScript) -> void:
	var test: Dictionary = {"ref": [62.5, 125.0, 187.5], "dial": [62.5, 125.0, 187.5], "ok": true}
	var state: Dictionary = farm.river_state
	state.on = true
	state.speed = 15
	state.tests = {"before": test.duplicate(true), "after": test.duplicate(true)}
	state.proof = {"seconds": 180.0, "tare_kg": 20.0, "gross_kg": 110.0, "meter_l": 90.0, "spilled": false, "ok": true, "error_pct": 0.0}
	RiverPump._settle(farm)


## A known plant: blocked filter with a stuck gauge, panel set to 80, sensor 10 % high.
func _prime(farm: GameStateScript) -> void:
	farm.river_secret["plant"] = {"clog": 0.6, "stuck": true, "urv": 80.0, "gain": 0.1, "tank": 90.0, "dir": 1}
	WaterPlant._settle(farm)
	farm.owned_standards[WD1] = 0


func _plant(farm: GameStateScript) -> Dictionary:
	return farm.river_state.plant


func _secret(farm: GameStateScript) -> Dictionary:
	return farm.river_secret.plant


func _feed_all(farm: GameStateScript) -> void:
	for ma: int in WaterPlant.MAS:
		farm.plant_feed(ma, HOST)


## Every check passed, so the plant runs.
func _fix_all(farm: GameStateScript, walkers: Node) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
	_at(walkers, WaterPlant.FILTER_AT)
	farm.plant_filter_check(HOST)
	if not bool(_plant(farm).filter.ok):
		farm.plant_filter_service(HOST)
		farm.plant_filter_check(HOST)
	_at(walkers, WaterPlant.PANEL_AT)
	farm.plant_set_range(60, HOST)
	_feed_all(farm)
	_at(walkers, WaterPlant.TANK_AT)
	farm.plant_dip(HOST)
	if not bool(_plant(farm).level.ok):
		farm.plant_zero_level(HOST)
		farm.plant_dip(HOST)
	_at(walkers, WaterPlant.PANEL_AT)
	var run: Dictionary = farm.plant_balance(HOST)
	if not WaterPlant.running(farm):
		return "The plant should run once all four check out: %s / %s" % [run.line, _plant(farm)]
	return ""


func _keys_in(value: Variant, found: Array[String]) -> void:
	if value is Dictionary:
		for key: Variant in value:
			found.append(str(key))
			_keys_in(value[key], found)
	elif value is Array:
		for item: Variant in value:
			_keys_in(item, found)


func _leaks(value: Variant) -> String:
	var found: Array[String] = []
	_keys_in(value, found)
	for word: String in SECRET_WORDS:
		if word in found:
			return word
	return ""


func test_draw_secret_is_deterministic_and_in_range() -> String:
	for seed: int in 200:
		var secret: Dictionary = WaterPlant.draw_secret(seed)
		if WaterPlant.draw_secret(seed) != secret:
			return "The same world should always hide the same plant."
		if WaterPlant.secret_problem(secret) != "" or not WaterPlant.secret_fits(secret):
			return "World %d drew a plant secret that does not fit." % seed
		var urv: float = float(secret.urv)
		if urv == 60.0 or urv < 30.0 or urv > 100.0 or fmod(urv, 5.0) != 0.0:
			return "World %d: the panel range must start wrong, on a 5 step." % seed
		if float(secret.tank) < 70.0 or float(secret.tank) > 110.0 or not bool(secret.stuck):
			return "World %d: the tank starts 70..110 L with the filter gauge stuck." % seed
		if absf(float(secret.gain)) * float(secret.tank) < WaterPlant.num("LEVEL_TOL_L") + 2.0:
			return "World %d: the sensor must start far enough out to be found." % seed
		if WaterPlant.dp_true(secret) <= WaterPlant.num("DP_LIMIT_KPA"):
			return "World %d: the filter must start blocked." % seed
	return ""


func test_the_filter_path() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_ready_pump(farm)
		_prime(farm)
		_at(walkers, WaterPlant.FILTER_AT)
		if float(_plant(farm).filter.gauge) != 0.0:
			return "The stuck filter gauge should show 0."
		if farm.plant_filter_service(HOST).line != WaterPlant.line("check_first"):
			return "Servicing before a check should be refused."
		var said: Dictionary = farm.plant_filter_check(HOST)
		var ref: float = float(_plant(farm).filter.ref)
		if not said.ok or bool(_plant(farm).filter.ok) or absf(ref - WaterPlant.dp_true(_secret(farm))) > 1.0 or ref <= 12.0:
			return "WD-1 should find the real, high drop: %s" % [_plant(farm).filter]
		if _plant(farm).last != "filter_bad":
			return "The last word should say the filter is bad."
		if not farm.plant_filter_service(HOST).ok or _plant(farm).filter.ref != -1.0 or _plant(farm).filter.swaps != 1:
			return "The service should clear the check and count the swap."
		if float(_plant(farm).filter.gauge) <= 0.0:
			return "A freed gauge should show the real drop."
		if not farm.plant_filter_check(HOST).ok or not bool(_plant(farm).filter.ok):
			return "A clean cartridge should check out: %s" % [_plant(farm).filter]
		if farm.plant_filter_service(HOST).line != WaterPlant.line("filter_fine"):
			return "A good filter should not be swapped."
		return ""
	)


func test_the_panel_path() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		_at(walkers, WaterPlant.PANEL_AT)
		_feed_all(farm)
		var points: Dictionary = _plant(farm).panel.points
		if points.size() != 5 or bool(_plant(farm).panel.ok) or float(points["20"]) != 80.0 or float(points["4"]) != 0.0:
			return "Feeding a panel set to 80 should show 80 at 20 mA and fail: %s" % [points]
		for bad: int in [0, 5, 21, -4]:
			if farm.plant_feed(bad, HOST).line != WaterPlant.line("bad_ma"):
				return "%d mA should be refused." % bad
		for bad: int in [25, 105, 62, 0]:
			if farm.plant_set_range(bad, HOST).ok:
				return "A range of %d should be refused." % bad
		if not farm.plant_set_range(60, HOST).ok or not (_plant(farm).panel.points as Dictionary).is_empty() or _plant(farm).panel.ok:
			return "Setting the range should clear the old points."
		farm.plant_feed(4, HOST)
		if bool(_plant(farm).panel.ok) or _plant(farm).last != "feed":
			return "One point alone proves nothing."
		_feed_all(farm)
		if not bool(_plant(farm).panel.ok) or float(_plant(farm).panel.points["12"]) != 30.0:
			return "The set panel should agree at every point: %s" % [_plant(farm).panel]
		return ""
	)


func test_the_level_path() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		_at(walkers, WaterPlant.TANK_AT)
		if farm.plant_zero_level(HOST).line != WaterPlant.line("dip_first"):
			return "Zeroing before a dip should be refused."
		if not farm.plant_dip(HOST).ok or _plant(farm).level.dip != 90.0 or bool(_plant(farm).level.ok) or _plant(farm).level.shown != 99.0:
			return "The dip should show the true 90 L against the sensor's 99: %s" % [_plant(farm).level]
		if not farm.plant_zero_level(HOST).ok or _plant(farm).level.dip != -1.0 or _plant(farm).level.shown != 90.0:
			return "Zeroing should clear the dip and bring the sensor true: %s" % [_plant(farm).level]
		if not farm.plant_dip(HOST).ok or not bool(_plant(farm).level.ok):
			return "The zeroed sensor should agree with the dipstick."
		_secret(farm).tank = 10.0
		WaterPlant._settle(farm)
		var held: Dictionary = _plant(farm).level.duplicate(true)
		if farm.plant_dip(HOST).line != WaterPlant.line("tank_low") or _plant(farm).level != held:
			return "A tank too low to dip should be refused and change nothing."
		return ""
	)


func test_balance_finds_a_liar_but_never_names_it() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		_at(walkers, WaterPlant.PANEL_AT)
		if farm.plant_balance(HOST).line != WaterPlant.line("not_ready"):
			return "The balance needs a proved pump."
		_ready_pump(farm)
		var run: Dictionary = farm.plant_balance(HOST)
		var bal: Dictionary = _plant(farm).balance
		if not run.ok or bool(bal.ok) or float(bal.gap) <= 0.0 or not run.line.contains("More went in"):
			return "A panel reading high should fail the balance with more in than out: %s / %s" % [run.line, bal]
		for word: String in ["filter gauge", "WD-1"]:
			if run.line.contains(word):
				return "The balance should not name one instrument: %s" % run.line
		if run.line.contains("the panel may read high or the tank sensor low") == false:
			return "The balance should give both ways the gap could come from."
		_secret(farm).urv = 40.0
		_secret(farm).gain = 0.0
		farm.plant_balance(HOST)
		if bool(_plant(farm).balance.ok) or float(_plant(farm).balance.gap) >= 0.0:
			return "A panel reading low should fail the other way: %s" % [_plant(farm).balance]
		_secret(farm).urv = 60.0
		_secret(farm).tank = 80.0
		farm.plant_balance(HOST)
		if not bool(_plant(farm).balance.ok) or _plant(farm).last != "balance_ok":
			return "With every instrument true the balance should pass: %s" % [_plant(farm).balance]
		if float(_secret(farm).tank) > WaterPlant.num("TANK_CAP_L"):
			return "The balance run must not overfill the tank."
		return ""
	)


func test_daily_water_only_when_running_and_drift() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_ready_pump(farm)
		_prime(farm)
		var held: Dictionary = farm.river_secret.duplicate(true)
		WaterPlant.day_started(farm)
		if farm.river_secret != held or _plant(farm).days != 0:
			return "An idle plant should neither make water nor age."
		var why: String = _fix_all(farm, walkers)
		if why != "":
			return why
		var pump_before: Dictionary = farm.river_state.duplicate(true)
		pump_before.erase("plant")
		_secret(farm).tank = 100.0  # Leave room for a day's water.
		var tank: float = float(_secret(farm).tank)
		WaterPlant.day_started(farm)
		var plant: Dictionary = _plant(farm)
		if plant.days != 1 or plant.last != "made" or float(plant.made) <= 0.0 or float(_secret(farm).tank) <= tank:
			return "A running plant should make water at day start: %s" % [plant]
		for day: int in 200:
			WaterPlant.day_started(farm)
		var pump_after: Dictionary = farm.river_state.duplicate(true)
		pump_after.erase("plant")
		if pump_after != pump_before or not RiverPump.ready(farm):
			return "Drift must never touch the pump."
		if not WaterPlant.running(farm):
			return "Drift does not clear a passed check: the player finds out by checking."
		if float(_secret(farm).tank) > WaterPlant.num("TANK_CAP_L"):
			return "The tank must never overflow."
		_secret(farm).tank = 0.0  # Drained, so the whole day's water fits.
		WaterPlant.day_started(farm)
		if absf(WaterPlant.efficiency(farm) - 0.3) > 0.0001 or plant.eff != 30 or absf(float(plant.made) - 30.0) > 0.01:
			return "After many days the plant should make 30 %% and no less: %s" % [plant]
		# The player rechecks and fixes: it never breaks for good.
		_plant(farm).filter.ok = false
		_plant(farm).panel.ok = false
		_plant(farm).level.ok = false
		why = _fix_all(farm, walkers)
		if why != "":
			return "After drift: " + why
		if WaterPlant.efficiency(farm) < 0.9:
			return "A freshly fixed plant should be near full output, got %s." % WaterPlant.efficiency(farm)
		return ""
	)


func test_deliver_lands_on_top_of_the_free_refill() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_ready_pump(farm)
		_prime(farm)
		var why: String = _fix_all(farm, walkers)
		if why != "":
			return why
		_secret(farm).tank = 290.0
		WaterPlant._settle(farm)
		var cap: float = farm.CISTERN_CAPACITY_L
		farm.cistern_liters = cap
		_at(walkers, WaterPlant.TANK_AT)
		var said: Dictionary = farm.plant_deliver("farm", 120, HOST)
		if not said.ok or farm.cistern_liters != cap + 120.0 or _plant(farm).sent != 120.0 or _plant(farm).last != "sent":
			return "Sent water should land on top of a full cistern: %s / %s" % [farm.cistern_liters, said.line]
		if farm.farm_dict_problem(bytes_to_var(var_to_bytes(farm.farm_to_dict()))) != "":
			return "A cistern above capacity should still save."
		farm.plant_deliver("farm", 500, HOST)
		if farm.cistern_liters != cap + WaterPlant.top_up_l():
			return "The cistern should stop at capacity + top up, got %s." % farm.cistern_liters
		if farm.plant_deliver("farm", 5, HOST).line != WaterPlant.line("cistern_full"):
			return "A cistern full to the top should be refused."
		if CisternGauge.steps_for(farm.cistern_liters, cap) != CisternGauge.STEPS:
			return "The gauge should show full, never overflow."
		var credits: int = farm.credits
		said = farm.plant_deliver("colony", 50, HOST)
		if not said.ok or farm.credits != credits + 25 or _plant(farm).sold != 50.0:
			return "Selling 50 L should pay 25 credits: %s" % said.line
		if farm.plant_deliver("colony", 1, HOST).line != WaterPlant.line("too_little"):
			return "Too little water to pay for should be refused."
		var left: float = float(_secret(farm).tank)
		said = farm.plant_deliver("colony", 9999, HOST)
		if not said.ok or float(_secret(farm).tank) != left - floorf(left - WaterPlant.num("HEEL_L")):
			return "An over-ask takes only what is above the heel."
		# A day start with the plant running: the free refill stays exactly as it is.
		farm.cistern_liters = cap + 50.0
		farm._on_day_started(GameClock.get_day_index())
		if farm.cistern_liters != cap:
			return "The morning refill should leave exactly capacity, got %s." % farm.cistern_liters
		if _plant(farm).days < 1:
			return "The day start should run the plant."
		return ""
	)


func test_refusals() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		_at(walkers, WaterPlant.FILTER_AT)
		farm.owned_standards.erase(WD1)
		if farm.plant_filter_check(HOST).line != WaterPlant.line("no_wd1"):
			return "The filter check needs WD-1."
		farm.owned_standards[WD1] = 0
		if farm.plant_filter_check(HOST).line != WaterPlant.line("no_flow"):
			return "The filter check needs water through the pump."
		if farm.plant_filter_check(farm.MANAGER_ID).line != WaterPlant.line("players_only"):
			return "The manager must not work the plant."
		var robot: String = "robot_test"
		farm.robots[robot] = {}
		var robot_line: String = farm.plant_dip(robot).line
		farm.robots.erase(robot)
		if robot_line != WaterPlant.line("players_only"):
			return "A robot must not work the plant."
		_at(walkers, WaterPlant.TANK_AT + Vector2(WaterPlant.REACH_M + 0.1, 0.0))
		if farm.plant_dip(HOST).line != WaterPlant.line("too_far"):
			return "The plant's reach should be enforced."
		_at(walkers, WaterPlant.TANK_AT)
		if farm.plant_deliver("farm", 10, HOST).line != WaterPlant.line("not_running"):
			return "A plant that isn't running has nothing to send."
		if farm.plant_deliver("moon", 10, HOST).line != WaterPlant.line("bad_dest"):
			return "Only the farm or the colony."
		FarmCommands.guest = true
		var guest_line: String = farm.plant_dip(HOST).line
		FarmCommands.guest = false
		if guest_line != WaterPlant.line("not_host"):
			return "A guest's direct call should be refused."
		return ""
	)


func test_an_old_389_save_loads_and_wakes() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.river_state.erase("plant")
		saved.river_secret.erase("plant")
		if saved.river_secret.size() != 3:
			return "The old secret should have three keys."
		if farm.farm_dict_problem(saved) != "":
			return "A 389 save should pass the save check: %s" % farm.farm_dict_problem(saved)
		if farm.farm_from_dict(saved) != "" or farm.river_state.has("plant"):
			return "A 389 save should load as it is."
		RiverPump.wake(farm)
		if not farm.river_state.has("plant") or not WaterPlant.secret_fits(farm.river_secret.get("plant", null)) \
				or RiverPump.secret_problem(farm.river_secret) != "":
			return "Waking should fill in the plant and draw a secret that fits."
		var pump_part: Dictionary = farm.river_secret.duplicate(true)
		pump_part.erase("plant")
		if pump_part != saved.river_secret:
			return "Waking must not change the pump's 389 secret."
		var state: Dictionary = farm.river_state.duplicate(true)
		RiverPump.wake(farm)
		if farm.river_state != state or RiverPump.problem(state) != "" or RiverPump.secret_problem(farm.river_secret) != "":
			return "A second wake should change nothing and the result should save."
		return ""
	)


func test_day_start_before_any_wake() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.river_state = {}
		farm.river_secret = {}
		farm.cistern_liters = 10.0
		farm._on_day_started(GameClock.get_day_index())
		if not farm.river_state.has("plant") or RiverPump.problem(farm.river_state) != "" or RiverPump.secret_problem(farm.river_secret) != "":
			return "A day start should wake the pump and the plant."
		if farm.cistern_liters != farm.CISTERN_CAPACITY_L:
			return "The free refill should be exactly as before."
		return ""
	)


func test_the_secret_never_reaches_view_lines_or_sync() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_ready_pump(farm)
		_prime(farm)
		var said: Array[String] = []
		var views: Array[Dictionary] = []
		for answer: Dictionary in [farm.plant_feed(20, HOST), farm.plant_set_range(55, HOST), farm.plant_balance(HOST)]:
			said.append(answer.line)
			views.append(answer.view)
		_at(walkers, WaterPlant.FILTER_AT)
		for answer: Dictionary in [farm.plant_filter_check(HOST), farm.plant_filter_service(HOST)]:
			said.append(answer.line)
			views.append(answer.view)
		_at(walkers, WaterPlant.TANK_AT)
		for answer: Dictionary in [farm.plant_dip(HOST), farm.plant_zero_level(HOST)]:
			said.append(answer.line)
			views.append(answer.view)
		views.append(WaterPlant.view(farm))
		for shown: Dictionary in views:
			var word: String = _leaks(shown)
			if word != "":
				return "The view carries the hidden '%s'." % word
		var leaked: String = _leaks(farm.river_state)
		if leaked != "":
			return "The public state carries the hidden '%s'." % leaked
		for words: String in said:
			if words == "" or words.contains("%s") or words.contains("clog") or words.contains("urv"):
				return "A line is not filled in or names a hidden value: '%s'" % words
		var snapshot: String = var_to_str(SaveGame.from_bytes(FarmSync.capture(farm), "sync"))
		if snapshot.contains("river_secret") or snapshot.contains("\"clog\"") or snapshot.contains("\"urv\""):
			return "The plant secret is present in sync."
		return ""
	)


func test_problem_rejects_a_malformed_plant() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var good: Dictionary = farm.river_state.duplicate(true)
		if RiverPump.problem(good) != "" or WaterPlant.problem(good.plant) != "":
			return "A woken plant should validate."
		var plant: Dictionary = good.plant
		for change: Dictionary in [{"made": -1.0}, {"eff": 1.5}, {"days": -1}, {"last": "mystery"}, {"wat": 1}, {"balance": {"ok": true}},
				{"filter": plant.filter.merged({"ok": 1}, true)}, {"filter": {"gauge": 0.0}}, {"panel": {"points": {"5": 1.0}, "ok": false}},
				{"panel": {"points": {"4": "x"}, "ok": false}}, {"level": plant.level.merged({"dip": NAN}, true)}, {"total": INF}]:
			if RiverPump.problem(good.merged({"plant": plant.merged(change, true)}, true)) == "":
				return "problem() accepted the plant %s." % [change]
		if RiverPump.problem(good.merged({"plant": []}, true)) == "":
			return "problem() accepted a plant that isn't a dictionary."
		var secret: Dictionary = farm.river_secret.duplicate(true)
		for bad: Dictionary in [{"clog": "x"}, {"dir": 0}, {"stuck": 1}, {"wat": 1}]:
			var changed_secret: Dictionary = secret.merged({"plant": secret.plant.merged(bad, true)}, true)
			if RiverPump.secret_problem(changed_secret) == "":
				return "secret_problem() accepted a plant secret with a bad %s." % [bad.keys()]
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.cistern_liters = farm.CISTERN_CAPACITY_L + WaterPlant.TOP_UP_MAX_L + 1.0
		if farm.farm_dict_problem(saved) == "":
			return "A cistern over the top-up ceiling should be refused."
		return ""
	)


func test_a_balance_run_never_fills_the_tank() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_ready_pump(farm)
		_prime(farm)
		_at(walkers, WaterPlant.PANEL_AT)
		for tank: float in [0.0, WaterPlant.num("TANK_CAP_L")]:
			_secret(farm).tank = tank
			WaterPlant._settle(farm)
			if not farm.plant_balance(HOST).ok or float(_secret(farm).tank) != tank:
				return "A balance run must leave the tank as it was (empty or full)."
		var why: String = _fix_all(farm, walkers)
		if why != "":
			return why
		var held: float = WaterPlant.num("HEEL_L") + 10.0
		_secret(farm).tank = held
		WaterPlant._settle(farm)
		_at(walkers, WaterPlant.PANEL_AT)
		for run: int in 3:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 7.0)
			if not farm.plant_balance(HOST).ok or float(_secret(farm).tank) != held:
				return "Balance run %d changed the tank." % (run + 1)
		_at(walkers, WaterPlant.TANK_AT)
		var credits: int = farm.credits
		var said: Dictionary = farm.plant_deliver("colony", 9999, HOST)
		if not said.ok or float(_plant(farm).sold) != 10.0 or farm.credits != credits + 5:
			return "After balancing, only the 10 L already above the heel can be sold: %s" % said.line
		return ""
	)


## The plant runs, with known values set after the fixes: eff = 0.7 exactly.
func _running_at_70(farm: GameStateScript, walkers: Node) -> String:
	_ready_pump(farm)
	_prime(farm)
	var why: String = _fix_all(farm, walkers)
	if why != "":
		return why
	var secret: Dictionary = _secret(farm)
	secret.clog = 0.5
	secret.urv = WaterPlant.num("RANGE_HI_LPM")
	secret.gain = 0.0
	WaterPlant._settle(farm)
	if absf(WaterPlant.efficiency(farm) - 0.7) > 0.0001:
		return "The known plant should run at 70 %."
	return ""


func test_a_full_tank_makes_nothing_and_a_nearly_full_one_only_its_room() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _running_at_70(farm, walkers)
		if why != "":
			return why
		var cap: float = WaterPlant.num("TANK_CAP_L")
		_secret(farm).tank = cap
		var total: float = float(_plant(farm).total)
		WaterPlant.day_started(farm)
		if float(_plant(farm).made) != 0.0 or float(_plant(farm).total) != total or float(_secret(farm).tank) != cap:
			return "A full tank should record nothing made: made %s, total %s (was %s)." % [_plant(farm).made, _plant(farm).total, total]
		_secret(farm).clog = 0.5
		_secret(farm).urv = WaterPlant.num("RANGE_HI_LPM")
		_secret(farm).gain = 0.0
		_secret(farm).tank = cap - 50.0
		total = float(_plant(farm).total)
		WaterPlant.day_started(farm)
		if float(_plant(farm).made) != 50.0 or float(_plant(farm).total) != total + 50.0 or float(_secret(farm).tank) != cap:
			return "With 50 L of room only 50 L counts as made: made %s, total %s (was %s)." % [_plant(farm).made, _plant(farm).total, total]
		return ""
	)


func test_the_day_makes_its_water_before_it_drifts() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _running_at_70(farm, walkers)
		if why != "":
			return why
		_secret(farm).tank = 0.0
		WaterPlant.day_started(farm)
		if absf(float(_plant(farm).made) - 70.0) > 0.0001 or _plant(farm).eff != 70:
			return "The day's water should be 100 L x 70 %% = 70 L, from before the drift: made %s." % _plant(farm).made
		if absf(WaterPlant.efficiency(farm) - 0.7) < 0.001:
			return "The day should still drift after it makes its water."
		return ""
	)


func test_the_plant_makes_water_while_the_host_is_away() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _running_at_70(farm, walkers)
		if why != "":
			return why
		for place: Array in [["lava_tubes", 1], [Shuttle.DEIMOS, 0]]:
			farm.player_places[HOST] = place
			_secret(farm).tank = 0.0
			var days: int = int(_plant(farm).days)
			farm._on_day_started(GameClock.get_day_index())
			if int(_plant(farm).days) != days + 1 or float(_plant(farm).made) <= 0.0 or float(_secret(farm).tank) <= 0.0:
				return "With the host at %s the day start should still run the plant: %s" % [place[0], _plant(farm)]
		return ""
	)


func test_the_first_secret_is_not_the_world_seeds_draw() -> String:
	var from_seed: Dictionary = WaterPlant.draw_secret(390)
	var differs: bool = false
	var drawn_secrets: Array[Dictionary] = []
	for each: int in 6:
		var farm: GameStateScript = GameStateScript.new()
		farm.build_registry()
		farm.set_world_seed(390)
		RiverPump.wake(farm)
		var drawn: Variant = farm.river_secret.get("plant", null)
		var fits: bool = WaterPlant.secret_fits(drawn)
		if fits:
			differs = differs or drawn != from_seed
			drawn_secrets.append((drawn as Dictionary).duplicate(true))
		farm.free()
		if not fits:
			return "A fresh farm should draw a plant secret that fits."
	if not differs:
		return "Six fresh farms on world 390 all drew the secret a guest could work out from the seed."
	# A fixed salt (hash of the seed and 0, say) is also something a guest can work out: the same
	# seed must give different secrets on different farms.
	var alike: bool = true
	for drawn: Dictionary in drawn_secrets:
		alike = alike and drawn == drawn_secrets[0]
	if alike:
		return "Six fresh farms on world 390 all drew the same secret: nothing host-only decides it."
	return ""


func test_a_retest_is_the_last_point_shown() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_prime(farm)
		_at(walkers, WaterPlant.PANEL_AT)
		for ma: int in [4, 8, 4]:
			farm.plant_feed(ma, HOST)
		var keys: Array = (_plant(farm).panel.points as Dictionary).keys()
		if keys.size() != 2 or str(keys[-1]) != "4":
			return "A re-test at 4 mA should be the last point: %s" % [keys]
		return ""
	)
