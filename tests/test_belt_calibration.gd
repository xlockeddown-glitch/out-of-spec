extends "res://tests/coop_net.gd"
## Slice 53: the belt calibration twist (docs/design/belt_and_outer_moons.md section 4.5).
## The hanging scale reads nothing at the belt; the inertial balance weighs the day's sample
## if it and the relay timebase are in tolerance. One accepted weighing a farm a day.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const BELT: String = BeltDepth.ZONE
const BALANCE: String = GameState.INERTIAL_BALANCE_ID
const SCALE: String = GameState.HANGING_SCALE_ID


func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var commands: Node = CommandsScript.new()
	var farm: GameStateScript = GameStateScript.new()
	commands.state = farm
	farm.build_registry()
	farm.local_player_id = HOST
	farm.set_world_seed(535353)
	var result: String = body.call(farm, commands)
	CoopWalkers.out.clear()
	commands.free()
	farm.free()
	GameClock.elapsed_days = held
	return result


func _arrive(farm: GameStateScript, who: String) -> void:
	farm.shuttle_trips[who] = { "moon": BELT, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	farm._set_place(who, BELT, 0)


func _tune(farm: GameStateScript) -> void:
	var balance: DriftingSensor = farm.get_sensor(BALANCE)
	balance.error = 0.0
	balance.cal_due_day = GameClock.get_day_index() + 5


func _reach_belt(farm: GameStateScript, who: String) -> void:
	(farm.action_counts.get_or_add(who, {}) as Dictionary)["reached_" + BELT] = { "count": 1, "xp": 0 }
	farm.update_quests()


func test_the_balance_drifts_goes_overdue_and_the_bench_resets_it() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var balance: DriftingSensor = farm.get_sensor(BALANCE)
		if balance == null or balance.error_unit != "kg":
			return "The inertial balance must be registered, in kg."
		if not farm.bench_unit_ids().has(BALANCE):
			return "The balance must be calibratable at the bench."
		balance.error = 0.0
		balance.advance_days(10.0)
		if balance.get_band() != DriftingSensor.Band.OUT_OF_TOLERANCE:
			return "Ten days of drift should take the balance out of tolerance, error %f." % balance.error
		balance.cal_due_day = 3
		if not balance.is_overdue(GameClock.get_day_index()):
			return "The balance should be overdue past its due day."
		var record: Dictionary = farm.calibrate_at_bench(BALANCE, HOST)
		if record.is_empty() or record.get("refused", false):
			return "The bench refused the balance: %s." % [record]
		if absf(balance.error) > balance.mpe or balance.is_overdue(GameClock.get_day_index()):
			return "Bench calibration must put the balance in tolerance and in date."
		return ""
	)


func test_the_scale_reads_near_zero_in_the_belt_and_normally_at_the_farm() -> String:
	var belt_g: float = GameState.gravity_at(BELT)
	var farm_g: float = GameState.gravity_at("farm")
	var at_belt: float = GameState.scale_reading_kg(3.0, belt_g, 0.0)
	var at_farm: float = GameState.scale_reading_kg(3.0, farm_g, 0.0)
	if at_belt > 0.05:
		return "The scale must read about nothing at the belt, got %f." % at_belt
	if absf(at_farm - 3.0) > 1e-6:
		return "The scale must read the mass at the farm, got %f." % at_farm
	if GameState.scale_reading_kg(3.0, belt_g, -5.0) != 0.0:
		return "A reading is never below zero."
	var timed: float = GameState.balance_reading_kg(3.0, 0.0, 0.0)
	if absf(timed - 3.0) > 1e-6:
		return "A true balance reads the mass, got %f." % timed
	var offset: float = GameState.balance_reading_kg(3.0, 0.5, 0.0)
	if absf(offset - 3.5) > 1e-6:
		return "The balance error is an offset, got %f." % offset
	var slow: float = GameState.balance_reading_kg(3.0, 0.0, 1000.0)
	if absf(slow - 3.0 * (1.0 + 2.0 * 1000.0 * 1e-6)) > 1e-6:
		return "The timebase error scales the reading twice over, got %f." % slow
	return ""


func test_the_scale_is_refused_and_a_tuned_balance_is_accepted() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		_arrive(farm, HOST)
		_tune(farm)
		var heard: Array[int] = [0]
		farm.belt_weigh_changed.connect(func() -> void: heard[0] += 1)
		var scale_try: Dictionary = farm.weigh_belt_sample(SCALE, HOST)
		if bool(scale_try.get("accepted", true)) or str(scale_try.get("reason", "")) != Shuttle.text("belt_weigh_no_weight"):
			return "The scale must refuse with 'no weight here': %s." % [scale_try]
		if farm.belt_weighed_today():
			return "A refused scale weighing must not spend the day."
		if heard[0] != 0:
			return "A refused weighing must not raise belt_weigh_changed."
		var xp: int = farm.skill_xp("calibration", HOST)
		var done: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if not bool(done.get("accepted", false)) or not farm.belt_weighed_today():
			return "A tuned balance should be accepted: %s." % [done]
		if farm.skill_xp("calibration", HOST) != xp + 5:
			return "An accepted weighing should give 5 calibration XP."
		if heard[0] != 1:
			return "An accepted weighing must raise belt_weigh_changed once, got %d." % heard[0]
		if absf(float(done["reading_kg"]) - float(done["true_kg"])) > 0.01:
			return "A tuned balance reads the true mass: %s." % [done]
		var unknown: Dictionary = farm.weigh_belt_sample("hygrometer", HOST)
		if bool(unknown.get("accepted", true)):
			return "An unknown instrument cannot weigh."
		return ""
	)


func test_a_drifted_or_overdue_balance_or_timebase_refuses_and_spends_nothing() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		_arrive(farm, HOST)
		var today: int = GameClock.get_day_index()
		var balance: DriftingSensor = farm.get_sensor(BALANCE)
		_tune(farm)
		balance.error = balance.mpe * 3.0
		var off: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if bool(off.get("accepted", true)) or str(off["reason"]) != Shuttle.text("belt_weigh_balance_off"):
			return "A balance out of tolerance must refuse: %s." % [off]
		_tune(farm)
		balance.cal_due_day = today - 1
		var late: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if bool(late.get("accepted", true)) or str(late["reason"]) != Shuttle.text("belt_weigh_balance_off"):
			return "An overdue balance must refuse: %s." % [late]
		_tune(farm)
		# No timebase in service: there is nothing to drift, so it does not block.
		var timebase: DriftingSensor = farm.get_sensor(GameState.TIMEBASE_ID)
		timebase.error = timebase.mpe * 3.0
		if not bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", false)):
			return "A timebase the colony does not own must not block the balance."
		farm.belt_weigh_day = -1
		farm.owned_standards["rubidium_reference"] = true
		var timed_off: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if bool(timed_off.get("accepted", true)) or str(timed_off["reason"]) != Shuttle.text("belt_weigh_timebase_off"):
			return "A timebase out of tolerance must refuse once in service: %s." % [timed_off]
		timebase.error = 0.0
		timebase.cal_due_day = today - 1
		if bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", true)):
			return "An overdue timebase must refuse."
		timebase.cal_due_day = today + 5
		if not bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", false)):
			return "A tuned balance and timebase should be accepted."
		if farm.belt_weigh_day != today:
			return "Refusals spend nothing; the accepted one spends today."
		return ""
	)


func test_one_accepted_weighing_a_day_and_only_on_the_belt() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		_tune(farm)
		var away: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if bool(away.get("accepted", true)) or str(away["reason"]) != Shuttle.text("belt_weigh_wrong"):
			return "There is no bench away from the belt: %s." % [away]
		_arrive(farm, HOST)
		farm._set_place(HOST, BELT, 1)
		if bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", true)):
			return "A claim is not the bench."
		farm._set_place(HOST, BELT, 0)
		if not bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", false)):
			return "The first weighing should be accepted."
		var second: Dictionary = farm.weigh_belt_sample(BALANCE, HOST)
		if bool(second.get("accepted", true)) or str(second["reason"]) != Shuttle.text("belt_weigh_done"):
			return "A second weighing the same day must be refused: %s." % [second]
		GameClock.elapsed_days += 1.0
		_tune(farm)
		if not bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", false)):
			return "The next day weighs again."
		return ""
	)


func test_the_quest_is_offered_at_the_belt_and_counts_weighings() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		farm.update_quests()
		if farm.quest_state.has(farm.BELT_WEIGH_QUEST):
			return "The weighing job must not be offered before the belt is reached."
		_reach_belt(farm, HOST)
		if not farm.quest_state.has(farm.BELT_WEIGH_QUEST):
			return "Reaching the belt should offer the weighing job."
		_arrive(farm, HOST)
		var credits: int = farm.credits
		for day: int in 3:
			if day > 0:
				GameClock.elapsed_days += 1.0
			_tune(farm)
			if not bool(farm.weigh_belt_sample(BALANCE, HOST).get("accepted", false)):
				return "Weighing %d should be accepted." % day
			farm.update_quests()
			if day < 2 and QuestEngine.is_done(farm, farm.BELT_WEIGH_QUEST):
				return "The job is not done before the third weighing."
		if not QuestEngine.is_done(farm, farm.BELT_WEIGH_QUEST):
			return "Three belt weighings should finish the job."
		if farm.credits <= credits:
			return "The job should pay credits."
		return ""
	)


func test_a_refused_weighing_does_not_count_for_the_quest() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		_reach_belt(farm, HOST)
		_arrive(farm, HOST)
		_tune(farm)
		farm.weigh_belt_sample(SCALE, HOST)
		farm.get_sensor(BALANCE).error = 9.0
		farm.weigh_belt_sample(BALANCE, HOST)
		if farm.action_count("weigh_belt_sample", HOST) != 0:
			return "Refusals must not count."
		return ""
	)


func test_the_balance_is_audited_only_after_the_offer_and_one_calibration() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		var balance: DriftingSensor = farm.get_sensor(BALANCE)
		if farm.unit_ids().has(BALANCE):
			return "The balance must stay out of audits before the job is offered."
		_reach_belt(farm, HOST)
		if farm.unit_ids().has(BALANCE):
			return "The balance must stay out of audits until it is calibrated once."
		balance.last_cal_day = 1
		if not farm.unit_ids().has(BALANCE):
			return "Offered and calibrated once, the balance is audited."
		if not farm.inertial_balance_in_service():
			return "inertial_balance_in_service should be true."
		return ""
	)


func test_the_save_round_trips_and_the_validator_refuses_bad_values() -> String:
	return _with_farm(func(farm: GameStateScript, _commands: Node) -> String:
		farm.belt_weigh_day = 6
		var saved: Dictionary = farm.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		other.local_player_id = HOST
		var problem: String = other.farm_from_dict(saved)
		if problem == "" and other.belt_weigh_day != 6:
			problem = "The weighing day should round-trip, got %d." % other.belt_weigh_day
		if problem == "":
			for bad: Variant in ["x", -5, 1.5, 99999999999]:
				var broken: Dictionary = saved.duplicate(true)
				broken["belt_weigh_day"] = bad
				if other.farm_dict_problem(broken) == "":
					problem = "belt_weigh_day %s must be refused." % [bad]
					break
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			old.erase("belt_weigh_day")
			if other.farm_from_dict(old) != "" or other.belt_weigh_day != -1:
				problem = "A save from before the balance must load with day -1."
		if problem == "":
			var older: Dictionary = saved.duplicate(true)
			older.erase("belt_weigh_day")
			(older["sensors"] as Dictionary).erase(BALANCE)
			if other.farm_from_dict(older) != "":
				problem = "A save from before the balance must load without its sensor."
			else:
				_reach_belt(other, HOST)
				if BALANCE in other.unit_ids():
					problem = "The balance must stay unaudited until the offer and a calibration."
		if problem == "":
			other.belt_weigh_day = 5
			other.new_farm()
			if other.belt_weigh_day != -1:
				problem = "A new farm starts unweighed."
		other.free()
		return problem
	)


func test_the_command_rules_and_the_guest_path() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var host: GameStateScript = GameStateScript.new()
	host.build_registry()
	host.local_player_id = HOST
	host.set_world_seed(535353)
	var host_cmd: Node = CommandsScript.new()
	host_cmd.state = host
	var guest_state: GameStateScript = GameStateScript.new()
	guest_state.build_registry()
	var guest_cmd: Node = CommandsScript.new()
	guest_cmd.state = guest_state
	guest_cmd.guest = true
	var routed: Array[StringName] = []
	guest_cmd.remote = func(action: StringName, arguments: Array) -> Variant:
		routed.append(action)
		return host_cmd.execute(OTHER, action, arguments)
	var problem: String = ""
	_arrive(host, OTHER)
	_tune(host)
	if not "belt_weigh_day" in (FarmSync.SHOWN_BY.get(&"belt_weigh_changed", []) as Array):
		problem = "belt_weigh_day must be shown by FarmSync on belt_weigh_changed."
	elif CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		problem = "CoopSession.PROTOCOL is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
	elif host_cmd.problem(&"weigh_belt_sample", []) == "" or host_cmd.problem(&"weigh_belt_sample", [1]) == "":
		problem = "The command takes one instrument id string."
	elif host_cmd.problem(&"weigh_belt_sample", [BALANCE]) != "":
		problem = "A well-formed command should pass the argument check."
	elif not &"weigh_belt_sample" in CommandsScript.BELOW_ONLY or not &"weigh_belt_sample" in CommandsScript.ON_A_MOON:
		problem = "The weighing is asked for from a moon, below-only."
	else:
		var first: Variant = await guest_cmd.request(&"weigh_belt_sample", [BALANCE])
		var second: Variant = await guest_cmd.request(&"weigh_belt_sample", [BALANCE])
		if routed.size() != 2:
			problem = "A guest's weighing must go to the host."
		elif not (first is Dictionary and bool((first as Dictionary).get("accepted", false))):
			problem = "The host should accept the guest's weighing: %s." % [first]
		elif second is Dictionary and bool((second as Dictionary).get("accepted", false)):
			problem = "The guest's second weighing the same day must be refused."
		elif host.skill_xp("calibration", OTHER) != 5:
			problem = "The weighing guest gets the XP on the host."
		elif guest_state.belt_weigh_day != -1:
			problem = "A guest does not set the day itself."
		else:
			var held_guest: bool = FarmCommands.guest
			FarmCommands.guest = false
			var bytes: PackedByteArray = FarmSync.capture(host)
			FarmCommands.guest = true
			var emitted: Array[bool] = [false]
			guest_state.belt_weigh_changed.connect(func() -> void: emitted[0] = true)
			var sync_err: String = FarmSync.update(bytes, guest_state)
			FarmCommands.guest = held_guest
			if sync_err != "":
				problem = "FarmSync.update failed: %s" % sync_err
			elif not emitted[0] or guest_state.belt_weigh_day != host.belt_weigh_day:
				problem = "FarmSync must deliver belt_weigh_day and raise belt_weigh_changed on the guest."
	host_cmd.free()
	guest_cmd.free()
	host.free()
	guest_state.free()
	GameClock.elapsed_days = held
	return problem
