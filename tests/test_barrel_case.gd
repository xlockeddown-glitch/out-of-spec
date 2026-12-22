extends "res://tests/coop_net.gd"
## First Barrel, rules and saves (slice 385).

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 385

var _commands: CommandsScript


func _with_farm(body: Callable) -> String:
	# Every step takes time, and the game's own farm ages with it. Put it back after.
	var held: Dictionary = SaveGame.snapshot()
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	var players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	GameClock.time_advanced.connect(farm._on_time_advanced)
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	_commands = CommandsScript.new()
	_commands.state = farm
	_commands.walkers = walkers
	var result: Variant = body.call(farm, walkers)
	_commands.free()
	walkers.free()
	farm.free()
	var put_back: String = SaveGame.restore(held)
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	CoopSession.players.assign(players)
	if put_back != "":
		return "The game's own farm should go back as it was: " + put_back
	return result if result is String else "The test stopped early."


## One last pipe to go, on a real pad. No search or stake needed here.
func _well(farm: GameStateScript, walkers: Node) -> Vector3:
	var site: Vector2 = WellRig.site_of(Vector2i(9, 9))
	farm.well_state = { "stage": "drilling", "site": [site.x, site.y], "cell0": [9, 9], "valve": 10, "pipes": 2,
		"depth": 3, "mud": 6, "tries": 0, "burps": 0, "cracks": 0, "trim": 0.0, "dial": 0.0,
		"ref": -1.0, "last": "ok", "hours": 0.0 }
	var pad: Vector3 = Vector3(site.x, 0.0, site.y)
	walkers.stand(HOST, pad)
	return pad


func _up(farm: GameStateScript, walkers: Node, error: int = 0) -> void:
	_well(farm, walkers)
	farm.well_pipe(HOST)
	farm.barrel_setup()
	if error != 0:
		farm.barrel_secret.error = error


func _trim(farm: GameStateScript) -> String:
	if not farm.barrel_weight(true).ok:
		return "Could not hang the weight."
	var change: int = roundi(50.0 - float(farm.barrel_state.weight_reads))
	if not farm.barrel_span(farm.barrel_state.span + change).ok or farm.barrel_state.weight_reads != 50.0:
		return "The scale should read 50 kg after trimming."
	if not farm.barrel_weight(false).ok or farm.barrel_state.weight_reads != 0.0:
		return "Lifting the weight should clear its reading."
	return ""


func _snapshot(farm: GameStateScript) -> Array:
	return [farm.barrel_state.duplicate(), farm.barrel_secret.duplicate(), GameClock.elapsed_days, farm.credits]


func test_last_pipe_and_setup_on_the_same_pad() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var pad: Vector3 = _well(farm, walkers)
		var before: Array = _snapshot(farm)
		if farm.barrel_stage != "" or farm.barrel_setup().ok or not BarrelCase.legal(farm).is_empty() or before != _snapshot(farm):
			return "No pump before the well is capped."
		if not farm.well_pipe(HOST).ok or farm.barrel_stage != "capped" or BarrelCase.legal(farm) != ["setup"]:
			return "The last pipe should make setup legal."
		if not farm.quest_state.has("first_barrel") or farm.quest_state.first_barrel.done >= 0:
			return "Capping should offer First Barrel on the spot."
		var well: Dictionary = farm.well_state.duplicate(true)
		var start: float = GameClock.elapsed_days
		var answer: Dictionary = farm.barrel_setup()
		if not answer.ok or answer.view.stage != "set" or farm.barrel_state.keys() != BarrelCase.KEYS:
			return "A pump and tank should stand on the pad: %s" % [answer]
		if farm.well_state != well or not WellRig.on_pad(well, Terrain.cell_at(Vector2(pad.x, pad.z))) or farm.well_reset().ok:
			return "Keep the capped well and its pad."
		if not is_equal_approx((GameClock.elapsed_days - start) * GameClock.HOURS_PER_DAY, 1.0) or farm.barrel_state.hours != 1.0:
			return "Setup should cost one hour."
		if BarrelCase.problem(farm.barrel_state) != "" or BarrelCase.secret_problem(farm.barrel_secret) != "":
			return "Bad initial state or secret."
		return ""
	)


func test_seed_draw_and_zero() -> String:
	var signs: Dictionary = {}
	for seed_value: int in range(1, 61):
		var secret: Dictionary = BarrelCase.draw_secret(seed_value)
		if secret != BarrelCase.draw_secret(seed_value) or BarrelCase.secret_problem(secret) != "":
			return "Bad draw for seed %d." % seed_value
		var error: int = secret.error
		if absi(error) < 4 or absi(error) > 8 or secret.kg != 0.0:
			return "Expected four to eight notches on an empty scale."
		signs[error > 0] = true
		for notch: int in range(-12, 13):
			if BarrelCase.reads_for(0.0, BarrelCase.factor(error, notch)) != 0.0:
				return "Zero must be right at every span."
	return "" if signs.size() == 2 else "Both signs should occur."


func test_every_error_stops_outside_the_band_until_trimmed() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		var fresh: Dictionary = farm.barrel_state.duplicate()
		for error: int in [-8, -7, -6, -5, -4, 4, 5, 6, 7, 8]:
			for trimmed: bool in [false, true]:
				farm.barrel_state = fresh.duplicate()
				farm.barrel_secret = { "error": error, "kg": 0.0 }
				if trimmed and _trim(farm) != "":
					return "Could not trim error %d." % error
				if not farm.barrel_pump(true).ok:
					return "Could not start the pump."
				BarrelCase.fill(farm, 1.0)
				var kg: float = farm.barrel_secret.kg
				if farm.barrel_state.reads != 400.0 or farm.barrel_state.pumping or farm.barrel_state.last != "full":
					return "A full dial must stop the pump."
				if trimmed:
					if kg != 400.0 or farm.barrel_state.span != -error:
						return "Trimmed error %d gave %s kg." % [error, kg]
				elif (error > 0 and kg >= 390.0) or (error < 0 and kg <= 410.0) or kg != 400.0 / (1.0 + 0.02 * error):
					return "Untrimmed error %d gave %s kg." % [error, kg]
				if farm.barrel_pump(true).line != BarrelCase.line("already_full"):
					return "The scale already says full."
		return ""
	)


func test_fill_ticks_float_switch_and_phone() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers, -8)
		farm.barrel_weight(true)
		farm.barrel_span(-12)
		farm.barrel_weight(false)
		BarrelCase.fill(farm, 1.0)
		if farm.barrel_secret.kg != 0.0 or not farm.barrel_pump(true).ok:
			return "An idle pump should leave the tank empty."
		var empty: Dictionary = farm.barrel_state.duplicate()
		var count: Array[int] = [0]
		farm.barrel_changed.connect(func() -> void: count[0] += 1)
		var calls: int = farm.phone_count
		FarmCommands.guest = true
		BarrelCase.fill(farm, 1.0)
		var guest_secret: Dictionary = BarrelCase.ensure_secret(farm)
		FarmCommands.guest = false
		if not guest_secret.is_empty() or farm.barrel_secret.kg != 0.0:
			return "A guest should never fill or get the secret."
		BarrelCase.fill(farm, 0.5)
		var full: Dictionary = farm.barrel_state.duplicate()
		BarrelCase.fill(farm, 0.5)
		if farm.barrel_secret.kg != 480.0 or full.pumping or full.last != "brim" or full.reads != 288.0:
			return "The float must stop a low scale at the brim."
		if count[0] != 1 or farm.phone_count != calls + 1 or farm.barrel_pump(true).line != BarrelCase.line("at_brim"):
			return "One stop, one call and no restart at the brim."
		farm.barrel_state = empty
		farm.barrel_secret.kg = 0.0
		for tick: int in 1000:
			BarrelCase.fill(farm, 0.0005)
			if tick == 0 and (count[0] != 1 or farm.barrel_secret.kg <= 0.0):
				return "A sub-mark tick changes only the host's mass."
		if farm.barrel_state != full or farm.barrel_secret.kg != 480.0 or farm.phone_count != calls + 2:
			return "A thousand ticks should reach the same brim."
		return ""
	)


func test_cutout_uses_raw_reading_and_posts_once() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers, 4)
		var why: String = _trim(farm)
		if why != "":
			return why
		farm.barrel_pump(true)
		var calls: int = farm.phone_count
		BarrelCase.fill(farm, 399.5 / 40.0 / GameClock.HOURS_PER_DAY)
		var state: Dictionary = farm.barrel_state
		if state.reads != 400.0 or not state.pumping or farm.phone_count != calls or BarrelCase.problem(state) != "":
			return "Rounding up to the full mark must not trip the switch."
		BarrelCase.fill(farm, 0.5 / 40.0 / GameClock.HOURS_PER_DAY)
		BarrelCase.fill(farm, 1.0)
		if state.pumping or farm.barrel_secret.kg != 400.0 or state.last != "full" or farm.phone_count != calls + 1:
			return "The raw full mark stops the pump exactly once."
		return ""
	)


func test_weight_span_pump_and_tank_guards() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers, 6)
		var before: Array = _snapshot(farm)
		for answer: Dictionary in [farm.barrel_setup(), farm.barrel_wait(), farm.barrel_pump(false), farm.barrel_sell(),
				farm.barrel_drain(), farm.barrel_span(0), farm.barrel_weight(false)]:
			if answer.ok or answer.line == "" or _snapshot(farm) != before:
				return "A refusal on the empty tank changed something."
		farm.barrel_pump(true)
		farm.barrel_wait()
		before = _snapshot(farm)
		for answer: Dictionary in [farm.barrel_weight(true), farm.barrel_drain(), farm.barrel_sell(), farm.barrel_pump(true)]:
			if answer.ok or answer.line == "" or _snapshot(farm) != before:
				return "A refusal during pumping changed something."
		farm.barrel_pump(false)
		var said: Dictionary = farm.barrel_weight(true)
		if not said.ok or said.view.weight_reads != 56.0 or not said.line.contains("high") or farm.barrel_state.hours != 2.25:
			return "Hanging should show a high reading and cost a quarter hour."
		before = _snapshot(farm)
		for answer: Dictionary in [farm.barrel_weight(true), farm.barrel_span(13), farm.barrel_span(-13), farm.barrel_pump(true),
				farm.barrel_sell(), farm.barrel_drain()]:
			if answer.ok or answer.line == "" or _snapshot(farm) != before:
				return "A refusal with the weight on changed something."
		said = farm.barrel_span(-6)
		if not said.ok or said.view.weight_reads != 50.0 or said.view.reads != 40.0 or not farm.barrel_weight(false).ok:
			return "Span should correct both readings."
		if GameClock.elapsed_days != before[2]:
			return "Turning and lifting are free."
		said = farm.barrel_sell()
		if said.ok or not said.line.ends_with(BarrelCase.line("short")) or said.line.contains("test weight"):
			return "When the scales agree, Roz should just ask for more wax."
		if not farm.barrel_drain().ok or farm.barrel_state.hours != 3.0:
			return "Checking takes half an hour and draining takes a quarter."
		if not farm.barrel_drain().ok or absf(farm.barrel_secret.kg) > 1e-9:
			return "Two drains should empty an hour's pumping."
		return ""
	)


## Retuning during pumping cannot push the reading past full: the weight and the pump refuse each other,
## so no run of jobs reaches a state the load check refuses. Random runs, every state checked.
func test_no_run_of_jobs_reaches_a_state_the_load_check_refuses() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var dice := RandomNumberGenerator.new()
		dice.seed = 435
		for run: int in 40:
			_up(farm, walkers, dice.randi_range(-12, 12))
			for step: int in 60:
				var job: int = dice.randi_range(0, 6)
				match job:
					0: farm.barrel_weight(dice.randf() < 0.6)
					1: farm.barrel_span(dice.randi_range(-30, 30))
					2: farm.barrel_pump(dice.randf() < 0.6)
					3, 4: farm.barrel_wait()
					5: farm.barrel_drain()
					6: farm.barrel_sell()
				var why: String = BarrelCase.problem(farm.barrel_state)
				if why != "":
					return "Run %d step %d (job %d) left a state the load check refuses: %s" % [run, step, job, why]
				var back: String = _reload(farm)
				if back != "":
					return "Run %d step %d (job %d) saved a farm that would not load: %s" % [run, step, job, back]
		return ""
	)


func _pump_to_stop(farm: GameStateScript) -> String:
	if not farm.barrel_pump(true).ok:
		return "Could not start the pump."
	for hour: int in 13:
		if not farm.barrel_state.pumping:
			return ""
		if not farm.barrel_wait().ok:
			return "Could not wait beside the pump."
	return "The pump never stopped."


func _recover(farm: GameStateScript, walkers: Node, error: int) -> String:
	_up(farm, walkers, error)
	if farm.quest_state.first_barrel.steps_done != ["setup"]:
		return "Setup should tick the first step."
	var why: String = _pump_to_stop(farm)
	if why != "":
		return why
	var kg: float = farm.barrel_secret.kg
	var hours: float = farm.barrel_state.hours
	var credits: int = farm.credits
	var xp: int = farm.lab_xp
	var answer: Dictionary = farm.barrel_sell()
	var state: Dictionary = farm.barrel_state
	var hint: String = "high" if error > 0 else "low"
	if answer.ok or state.stage != "set" or state.last != ("short" if error > 0 else "over") or state.paid != 0:
		return "Roz should turn down the untrimmed tank."
	if state.checked != roundf(kg) or state.checked_reads != 400.0 or farm.barrel_secret.kg != kg or farm.credits != credits:
		return "A check must keep both readings and every kg."
	if state.hours != hours + 0.5 or not answer.line.contains(SP811.number(kg, 0) + " kg") or not answer.line.contains("400 kg") \
			or not answer.line.contains("390 to 410") or not answer.line.contains(BarrelCase.line(hint)):
		return "The half-hour check should explain the difference: %s" % [answer.line]
	why = _trim(farm)
	if why != "":
		return why
	if error > 0:
		why = _pump_to_stop(farm)
		if why != "":
			return why
	else:
		for drain: int in 3:
			if not farm.barrel_drain().ok:
				return "Could not let the excess back down."
	kg = farm.barrel_secret.kg
	var pay: int = roundi(kg * 0.5)
	answer = farm.barrel_sell()
	if not answer.ok or state.paid != pay or farm.barrel_secret.kg != kg or farm.barrel_stage != "sold" or BarrelCase.problem(state) != "":
		return "Roz should buy the corrected tank at true mass: %s" % [answer]
	if farm.quest_state.first_barrel.done < 0 or farm.lab_xp != xp + 80 or farm.credits != credits + pay + 100:
		return "The office and the quest must pay at once."
	var sold: Array = _snapshot(farm)
	farm.claim_quests()
	for again: Dictionary in [farm.barrel_setup(), farm.barrel_weight(true), farm.barrel_span(0), farm.barrel_pump(true),
			farm.barrel_wait(), farm.barrel_drain(), farm.barrel_sell()]:
		if again.ok or again.line != BarrelCase.line("done_already") or _snapshot(farm) != sold or farm.lab_xp != xp + 80:
			return "Once sold, the tank must stay sold and pay only once."
	state.pumping = true
	BarrelCase.fill(farm, 1.0)
	return "" if farm.barrel_secret.kg == kg else "A sold tank filled."


func test_short_can_be_topped_up() -> String:
	return _with_farm(_recover.bind(6))


func test_over_can_be_drained() -> String:
	return _with_farm(_recover.bind(-6))


func test_stale_and_malformed_views_cost_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		var before: Array = _snapshot(farm)
		for seen: Array in [[2.0, 0, false, false], [0.0, 1, false, false], [0.0, 0, true, false], [0.0, 0, false, true],
				[0.0], [0.0, 0, 0, false], ["0", 0, false, false]]:
			for answer: Dictionary in [BarrelCase.weight(farm, HOST, true, seen), BarrelCase.span(farm, HOST, 1, seen),
					BarrelCase.pump(farm, HOST, true, seen), BarrelCase.drain(farm, HOST, seen), BarrelCase.sell(farm, HOST, seen)]:
				if answer.ok or answer.line != BarrelCase.line("moved_on") or _snapshot(farm) != before:
					return "A stale screen changed the tank: %s" % [seen]
		return ""
	)


func test_every_job_checks_player_foot_and_reach() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var pad: Vector3 = _well(farm, walkers)
		farm.well_pipe()
		farm.robots["bot"] = {}
		walkers.stand("stranger", pad)
		var jobs: Array[Array] = [[&"barrel_setup", []], [&"barrel_weight", [true]], [&"barrel_span", [1]],
			[&"barrel_pump", [true]], [&"barrel_wait", []], [&"barrel_drain", []], [&"barrel_sell", []]]
		for job: Array in jobs:
			var before: Array = _snapshot(farm)
			var args: Array = job[1]
			if job[0] not in [&"barrel_setup", &"barrel_wait"]:
				args.append_array([-1.0, 0, false, false])
			for who: String in ["stranger", "bot", farm.MANAGER_ID]:
				if farm.callv(job[0], args + [who]).line != BarrelCase.line("players_only"):
					return "Only players may do %s." % job[0]
			walkers.stand(HOST, pad + Vector3.RIGHT * (WellRig.REACH_M + 1.0))
			if farm.callv(job[0], args + [HOST]).line != BarrelCase.line("too_far"):
				return "Too far for %s." % job[0]
			walkers.out.erase(HOST)
			if farm.callv(job[0], args + [HOST]).line != BarrelCase.line("on_foot"):
				return "Must be on foot for %s." % job[0]
			walkers.stand(HOST, pad)
			FarmCommands.guest = true
			var refused: Dictionary = farm.callv(job[0], args + [HOST])
			FarmCommands.guest = false
			if refused.line != BarrelCase.line("not_host") or before != _snapshot(farm):
				return "A refused %s changed the farm." % job[0]
			if job[0] == &"barrel_setup":
				farm.robots.clear()
				farm.barrel_setup()
		return ""
	)


func test_too_late_costs_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_well(farm, walkers)
		farm.well_pipe()
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.9)
		var before: Array = _snapshot(farm)
		if farm.barrel_setup().line != GameState.NO_TIME_TONIGHT or before != _snapshot(farm):
			return "Setup too late should spend nothing."
		GameClock.morning_waits = false
		farm.barrel_setup()
		farm.barrel_pump(true)
		farm.barrel_wait()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 5.9)
		GameClock.morning_waits = true
		before = _snapshot(farm)
		if farm.barrel_wait().line != GameState.NO_TIME_TONIGHT or before != _snapshot(farm) or not farm.barrel_pump(false).ok:
			return "Too late to wait, but stopping is free."
		before = _snapshot(farm)
		for answer: Dictionary in [farm.barrel_weight(true), farm.barrel_drain(), farm.barrel_sell()]:
			if answer.ok or answer.line != GameState.NO_TIME_TONIGHT or before != _snapshot(farm):
				return "The night can't take this job: %s" % [answer]
		return ""
	)


func test_save_mid_fill_and_sync_keep_the_mass_private() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		farm.barrel_pump(true)
		BarrelCase.fill(farm, 0.1234567)
		var kg: float = farm.barrel_secret.kg
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
		if got.has("problem"):
			return got.problem
		var sent: Dictionary = got.data.farm
		if sent.has("barrel_secret") or sent.barrel_state != farm.barrel_state or sent.barrel_state.keys() != BarrelCase.KEYS \
				or var_to_str(sent).contains(str(kg)) or FarmSync.SHOWN_BY[&"barrel_changed"] != ["barrel_state"]:
			return "Only shared readings should travel."
		BarrelCase.fill(farm, 1.0)
		var end: Dictionary = farm.barrel_secret.duplicate()
		var full: Dictionary = farm.barrel_state.duplicate()
		FarmCommands.guest = true
		var why: String = farm.farm_from_dict(sent)
		FarmCommands.guest = false
		if why != "" or not farm.barrel_secret.is_empty() or farm.barrel_state != sent.barrel_state:
			return "A guest must load the shared tank alone: " + why
		why = farm.farm_from_dict(saved)
		if why != "" or farm.barrel_secret.kg != kg or farm.barrel_state != saved.barrel_state:
			return "A save should keep the exact raw mass and pump switch: " + why
		BarrelCase.fill(farm, 1.0)
		if farm.barrel_secret != end or farm.barrel_state != full:
			return "The loaded pump should stop at exactly the same mass."
		return ""
	)


func test_bad_state_and_secret_load_safely() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		farm.barrel_pump(true)
		BarrelCase.fill(farm, 0.0765)
		var saved: Dictionary = farm.farm_to_dict()
		var state: Dictionary = saved.barrel_state
		for change: Dictionary in [{ "junk": 1 }, { "stage": "sold" }, { "weight": 1 }, { "pumping": 0 }, { "span": -13 },
				{ "span": 1.0 }, { "reads": INF }, { "reads": 700.0 }, { "weight_reads": 2.0 }, { "hours": NAN },
				{ "last": "bad" }, { "paid": 200 }, { "checked": 481.0 }, { "checked_reads": -2.0 }]:
			if BarrelCase.problem(state.merged(change, true)) == "":
				return "Bad barrel accepted: %s" % [change]
		for bad: Variant in [null, [], { "error": 0, "kg": 1.0 }, { "error": 8.0, "kg": 1.0 }, { "error": -9, "kg": 0.0 },
				{ "error": 4, "kg": NAN }, { "error": 4, "kg": 481.0 }, { "error": 4, "kg": 0.0, "junk": 1 }]:
			if BarrelCase.secret_problem(bad) == "":
				return "Bad secret accepted: %s" % [bad]
		var lost: Dictionary = saved.duplicate(true)
		lost.erase("barrel_secret")
		for damaged: Dictionary in [lost, saved.merged({ "barrel_secret": { "error": 0, "kg": NAN } }, true)]:
			if farm.farm_from_dict(damaged) != "" or farm.barrel_state != state:
				return "Keep a sound tank even with no usable secret."
			var error: int = BarrelCase.draw_secret(SEED).error
			if farm.barrel_secret.error != error or farm.barrel_secret.kg != state.reads / BarrelCase.factor(error, state.span):
				return "Rebuild the mass from the dial and the error from the seed."
		for change: Dictionary in [{ "barrel_state": state.merged({ "pumping": 1 }, true) }, { "barrel_state": [] }, { "well_state": {} }]:
			if farm.farm_from_dict(saved.merged(change, true)) != "" or not farm.barrel_state.is_empty() or not farm.barrel_secret.is_empty():
				return "A broken tank or missing well should leave no barrel."
		return ""
	)


func test_guest_can_work_every_job_through_farm_commands() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var pad: Vector3 = _well(farm, walkers)
		farm.well_pipe()
		var player: String = "player_2"
		CoopSession.players.assign([HOST, player])
		walkers.out.erase(HOST)
		walkers.stand(player, pad)
		var jobs: Array[Array] = [[&"barrel_setup"], [&"barrel_weight", true], [&"barrel_span", -BarrelCase.draw_secret(SEED).error],
			[&"barrel_weight", false], [&"barrel_pump", true], [&"barrel_wait"], [&"barrel_pump", false], [&"barrel_drain"],
			[&"barrel_pump", true], [&"barrel_sell"]]
		for job: Array in jobs:
			var action: StringName = job[0]
			var args: Array = job.slice(1)
			if action == &"barrel_sell":
				BarrelCase.fill(farm, 1.0)
			if action not in [&"barrel_setup", &"barrel_wait"]:
				var shown: Dictionary = BarrelCase.view(farm)
				args.append_array([shown.reads, shown.span, shown.weight, shown.pumping])
			if not CoopSession.plain_arguments(args) or _commands.problem(action, args) != "" or action not in CoopWalkers.ON_FOOT:
				return "A guest cannot send %s." % action
			var answer: Dictionary = _commands.execute(player, action, args)
			if action == &"barrel_setup":  # The draw is salted; the span job below needs a known one.
				farm.barrel_secret.error = BarrelCase.draw_secret(SEED).error
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.view.has("kg") or answer.view.has("error"):
				return "Guest's %s failed or leaked a secret: %s" % [action, answer]
		if NpcMoods.bond(farm, "roz", player).friendship <= 0 or NpcMoods.bond(farm, "lin", player).friendship != 0:
			return "Roz should thank the player who made the sale."
		return "" if farm.barrel_stage == "sold" else "The guest could not sell."
	)


## A farm saved before this slice knows neither the tank nor the quest.
func test_a_save_from_before_the_barrel_offers_it_on_load() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_well(farm, walkers)
		farm.well_pipe(HOST)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for key: String in ["barrel_state", "barrel_secret"]:
			if not saved.erase(key):
				return "A save should hold %s." % key
		if not saved.quest_state.erase("first_barrel") or not "first_barrel" in saved.quests_known:
			return "The capped well should have offered the quest."
		saved.quests_known.erase("first_barrel")
		var credits: int = farm.credits
		var why: String = farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		if why != "" or not farm.barrel_state.is_empty() or farm.barrel_stage != "capped" or BarrelCase.legal(farm) != ["setup"]:
			return "An older save should load with a capped well ready for the pump: " + why
		if not farm.quest_state.has("first_barrel") or farm.quest_state.first_barrel.done >= 0 or farm.credits != credits:
			return "Loading should offer First Barrel and pay nothing."
		if not farm.barrel_setup().ok or BarrelCase.secret_problem(farm.barrel_secret) != "" \
				or farm.quest_state.first_barrel.steps_done != ["setup"]:
			return "The older farm should set up the pump and tick the first step."
		return ""
	)


func test_loading_keeps_the_step_and_a_sold_tank_pays_once() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers, 6)
		var why: String = _reload(farm)
		if why != "" or farm.quest_state.first_barrel.steps_done != ["setup"] or farm.quest_state.first_barrel.done >= 0:
			return "The quest should come back at the same step: " + why
		why = _trim(farm)
		if why == "":
			why = _pump_to_stop(farm)
		if why != "" or not farm.barrel_sell().ok:
			return "Could not fill and sell the tank: " + why
		var sold: Array = _snapshot(farm)
		var quest: Dictionary = farm.quest_state.first_barrel.duplicate(true)
		var xp: int = farm.lab_xp
		for time: int in 2:
			why = _reload(farm)
			if why != "" or farm.barrel_stage != "sold" or _snapshot(farm) != sold or farm.lab_xp != xp or farm.quest_state.first_barrel != quest:
				return "Loading a sold tank should pay nothing more: " + why
		if quest.done < 0 or farm.barrel_sell().line != BarrelCase.line("done_already") or _snapshot(farm) != sold:
			return "A sold tank stays sold after a load."
		return ""
	)


## Save, load and look at the quests as opening a farm does.
func _reload(farm: GameStateScript) -> String:
	var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	farm.update_quests_on_load()
	farm.claim_quests()
	return why


## Nobody is at the well: the pump runs up to the held morning, through the sleep
## and past it, then stops by itself with one line on the phone.
func test_the_pump_stops_by_itself_while_everyone_sleeps() -> String:
	for stop: Array in [["full", 6, 400.0], ["brim", -8, 480.0]]:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			_up(farm, walkers, stop[1])
			var trimmed: String = _trim(farm) if stop[0] == "full" else ""
			if trimmed != "":
				return trimmed
			if stop[0] == "brim":
				farm.barrel_weight(true)
				farm.barrel_span(-12)
				farm.barrel_weight(false)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 22.0)
			farm.barrel_pump(true)
			walkers.out.clear()
			var calls: Array[String] = []
			var said: String = BarrelCase.line(stop[0]).split("%")[0]
			farm.phone_message.connect(func(text: String) -> void:
				if text.begins_with(said):
					calls.append(text))
			GameClock.morning_waits = true
			GameClock.advance(1.0)
			if GameClock.get_day_index() != 7 or not farm.barrel_state.pumping or absf(farm.barrel_secret.kg - 320.0) > 0.1 or not calls.is_empty():
				return "The pump should run through the night to the held morning: %s" % [farm.barrel_secret]
			GameClock.morning_waits = false
			GameClock.skip_to_next_morning()
			GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 22.0)
			GameClock.skip_to_next_morning()
			if GameClock.get_day_index() != 9 or farm.barrel_state.pumping or farm.barrel_state.last != stop[0] or farm.barrel_secret.kg != stop[2]:
				return "The pump should stop by itself in the night: %s %s" % [farm.barrel_state, farm.barrel_secret]
			GameClock.skip_to_next_morning()
			GameClock.advance(1.0)
			if calls.size() != 1 or farm.barrel_secret.kg != stop[2]:
				return "One stop should make one call: %s" % [calls]
			return ""
		)
		if why != "":
			return "%s: %s" % [stop[0], why]
	return ""


# --- The salt (slice 398) ------------------------------------------------------

func test_setting_up_the_pump_salts_the_error() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_well(farm, walkers)
		farm.well_pipe(HOST)
		var seen: Dictionary = {}
		var start: float = GameClock.elapsed_days
		for i: int in 40:
			GameClock.elapsed_days = start
			farm.barrel_state = BarrelCase.clean()
			farm.barrel_secret = {}
			if not farm.barrel_setup().ok or BarrelCase.secret_problem(farm.barrel_secret) != "":
				return "Set-up should draw a good secret."
			seen[farm.barrel_secret.error] = true
		# Only ten errors exist, so two farms can match; the seed alone would give one value.
		if seen.size() < 4:
			return "Farms with one seed should not share one error."
		return ""
	)


func test_saved_and_older_tanks_keep_their_error() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		var seed_only: int = BarrelCase.draw_secret(SEED).error
		# A salted draw, then the seed-only one an older farm saved, then another error.
		for error: int in [farm.barrel_secret.error, seed_only, -seed_only]:
			farm.barrel_secret.error = error
			var why: String = _reload(farm)
			if why != "" or farm.barrel_secret.error != error or BarrelCase.ensure_secret(farm).error != error:
				return "A tank mid-quest should load with the same error: " + why
		farm.barrel_secret = {}
		if BarrelCase.ensure_secret(farm).error != seed_only:
			return "A standing tank with a lost error should not get a new answer."
		return ""
	)


func test_a_guest_is_sent_nothing_of_the_error() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_up(farm, walkers)
		var first: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		farm.barrel_secret.error = -farm.barrel_secret.error
		var second: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync").data.farm
		if first.has("barrel_secret") or var_to_bytes(first) != var_to_bytes(second):
			return "What a guest gets should not depend on the error."
		return ""
	)
