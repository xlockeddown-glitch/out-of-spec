extends RefCounted
## Door Grease (slice 405): the sums, the rules, saves, guests and the quest.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const Marmalade: GDScript = preload("res://tests/test_marmalade_run.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GAUGE: String = DoorGrease.GAUGE_ID
var _first: First = First.new()


## A farm whose last drum had this much cloudy wax, its gauge calibrated and `who` at the door.
func _asked(farm: Node, walkers: Node, cloudy: float = 0.02, who: String = HOST) -> void:
	_first._up(farm, walkers)
	farm.marmalade_state = { "sheet": MarmaladeRun.sheet_for(400.0, 400.0, cloudy) }
	_calibrated(farm)
	var at: Vector2 = DoorGrease.spot()
	walkers.stand(who, Vector3(at.x + 1.0, 0, at.y))
	farm.claim_quests()


func _calibrated(farm: Node) -> void:
	var gauge: DriftingSensor = farm.get_sensor(GAUGE)
	gauge.zero()
	gauge.last_cal_day = GameClock.get_day_index()
	gauge.cal_due_day = gauge.last_cal_day + gauge.cal_interval_days


func _dice(seed_value: int) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value
	return dice


func _hold(hours: float, p1: float, t1: float, p2: float, t2: float) -> Dictionary:
	return { "hours": hours, "p1": p1, "t1": t1, "p2": p2, "t2": t2 }


func test_the_loss_is_corrected_for_temperature_and_a_steady_offset_cancels() -> String:
	var flat: Dictionary = DoorGrease.result(_hold(2.0, 100.0, 20.0, 99.8, 20.0))
	if not is_equal_approx(flat.loss, 0.1):
		return "0.2 kPa over 2 h is 0.1 kPa/h, got %s." % flat.loss
	# The same air 1 degC warmer reads 0.341 kPa higher; that is not a leak running backwards.
	var warm: Dictionary = DoorGrease.result(_hold(2.0, 100.0, 20.0, 100.0 * 294.15 / 293.15, 21.0))
	if absf(warm.loss) > 0.0005:
		return "Warming air alone should show no loss, got %s." % warm.loss
	var offset: Dictionary = DoorGrease.result(_hold(2.0, 100.4, 20.0, 100.2, 20.0))
	return "" if offset.loss == flat.loss else "A steady 0.4 kPa offset should cancel."


func test_a_longer_hold_shrinks_only_the_reading_share() -> String:
	var u: Dictionary = {}
	for hours: float in [1.0, 4.0]:
		u[hours] = DoorGrease.result(_hold(hours, 100.0, 21.0, 99.9, 21.0)).u
	if u[4.0] >= u[1.0] or u[4.0] <= u[1.0] / 4.0:
		return "A longer hold should help, but drift keeps it from helping in full: %s" % u
	# Independent sum for one hour at a steady 21 degC.
	var step: float = 0.01 / sqrt(12.0)
	var noise: float = DoorGrease.num("NOISE") / sqrt(3.0)
	var degrees: float = 100.0 * 293.15 / 294.15 / 294.15 * 0.1 / sqrt(12.0)
	var by_hand: float = 2.0 * sqrt(2.0 * (step * step + noise * noise + degrees * degrees) + pow(0.024 / 24.0 / sqrt(3.0), 2))
	if absf(u[1.0] - by_hand) > 0.001 or u[1.0] < by_hand - 1e-9:
		return "Got %s for one hour, by hand %s." % [u[1.0], by_hand]
	var steady: float = DoorGrease.result(_hold(4.0, 100.0, 20.0, 99.8, 20.0)).u
	var swung: float = DoorGrease.result(_hold(4.0, 100.0, 20.0, 99.8, 21.2)).u
	return "" if swung > steady else "A room that changed temperature should widen the answer."


func test_better_needs_more_than_the_combined_uncertainty() -> String:
	var before: Dictionary = _hold(2.0, 100.0, 20.0, 99.88, 20.0)
	for drop: float in [0.12, 0.10, 0.08, 0.06, 0.04, 0.0]:
		var after: Dictionary = _hold(2.0, 100.0, 20.0, 100.0 - drop, 20.0)
		var both: Dictionary = DoorGrease.compare(before, after)
		var one: float = DoorGrease.result(before).u
		var two: float = DoorGrease.result(after).u
		if both.u < sqrt(one * one + two * two) - 1e-9 or both.better != (both.fall > both.u + 1e-6):
			return "Wrong verdict at a %s kPa drop: %s" % [drop, both]
	if not DoorGrease.compare(before, _hold(2.0, 100.0, 20.0, 99.98, 20.0)).better or DoorGrease.compare(before, _hold(2.0, 100.0, 20.0, 99.92, 20.0)).better:
		return "A 0.05 kPa/h fall is more than about 0.025, and a 0.02 fall is not."
	if DoorGrease.compare(before, before).better or not DoorGrease.compare(before, _hold(2.0, 100.0, 20.0, 100.0, 20.0)).better:
		return "No change is not better, and stopping the leak is."
	return ""


## What the real holds measure against the leak they were given: k = 2 should hold about 95 % of the time.
func test_the_uncertainty_covers_the_true_leak() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_asked(farm, walkers)
		var start: float = GameClock.elapsed_days
		for hours: float in DoorGrease.holds():
			var inside: int = 0
			for each: int in 300:
				GameClock.elapsed_days = start
				farm.door_state = {}
				farm.door_secret = DoorGrease.draw_secret(each)
				DoorGrease.hold(farm, HOST, hours, -1, _dice(each))
				var got: Dictionary = DoorGrease.result(farm.door_state.before)
				inside += int(absf(got.loss - farm.door_secret.leak) <= got.u)
			if inside < 282:
				return "Only %d of 300 holds of %s h hold the true leak." % [inside, hours]
		return ""
	)


func test_the_hint_names_the_weak_hold() -> String:
	var flat: Callable = func(hours: float) -> Dictionary: return _hold(hours, 100.0, 20.0, 100.0, 20.0)
	for one: Array in [[1.0, 1.0, "longer_both"], [1.0, 2.0, "longer_before"], [2.0, 1.0, "longer_after"], [4.0, 4.0, "again"]]:
		if not DoorGrease.verdict(flat.call(one[0]), flat.call(one[1])).ends_with(DoorGrease.line(one[2])):
			return "Wrong hint: %s" % [one]
	return ""


## Runs both holds many times on the real commands and counts how often the result is "better".
func _share_better(farm: Node, wax: String, first: float, second: float) -> float:
	var tries: int = 200
	var better: int = 0
	var start: float = GameClock.elapsed_days
	for each: int in tries:
		GameClock.elapsed_days = start
		farm.door_state = {}
		farm.door_secret = DoorGrease.draw_secret(each)
		if wax == "none":
			farm.door_secret.clear = 1.0
		farm.marmalade_state.sheet = MarmaladeRun.sheet_for(400.0, 400.0, 0.2 if wax == "cloudy" else 0.02)
		var dice: RandomNumberGenerator = _dice(each)
		if not DoorGrease.hold(farm, HOST, first, -1, dice).ok or not farm.door_grease().ok \
				or not DoorGrease.hold(farm, HOST, second, -1, dice).ok:
			return -1.0
		better += int(farm.door_state.done)
	GameClock.elapsed_days = start
	return float(better) / tries


func test_short_holds_cannot_tell_and_long_ones_can() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_asked(farm, walkers)
		var short: float = _share_better(farm, "clear", 0.1, 0.1)
		var long: float = _share_better(farm, "clear", 2.0, 2.0)
		var cloudy_short: float = _share_better(farm, "cloudy", 1.0, 1.0)
		var cloudy_long: float = _share_better(farm, "cloudy", 4.0, 4.0)
		var hour: float = _share_better(farm, "clear", 1.0, 1.0)
		var useless: float = maxf(_share_better(farm, "none", 4.0, 4.0), _share_better(farm, "none", 0.1, 0.1))
		if short < 0.0 or short > 0.08 or long < 0.95 or hour < 0.5 or hour > 0.95 or cloudy_short < 0.0 or cloudy_short > hour - 0.15 or cloudy_long < 0.9 or useless < 0.0 or useless > 0.07:
			return "Better: 6 min %s, 1 h %s, 2 h %s, cloudy 1 h %s, cloudy 4 h %s, no change %s." % [short, hour, long, cloudy_short, cloudy_long, useless]
		return ""
	)


func test_a_weak_first_hold_can_be_done_again() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_asked(farm, walkers)
		if farm.door_grease().ok or farm.door_wipe().ok or farm.door_hold(3.0).ok or not farm.door_state.is_empty():
			return "Grease needs a hold first, a wipe needs grease, and 3 h is not on the list."
		DoorGrease.hold(farm, HOST, 0.1, -1, _dice(1))
		farm.door_grease()
		var said: Dictionary = DoorGrease.hold(farm, HOST, 4.0, -1, _dice(2))
		if farm.door_state.done or said.sound != "unclear" or not said.line.contains(DoorGrease.line("longer_before")) or DoorGrease.hisses(farm):
			return "A 6 min first hold should be named the weak one: " + said.line
		if farm.door_grease().ok or not farm.door_wipe().ok or farm.door_stage != "held" or not farm.door_state.after.is_empty() \
				or not DoorGrease.hisses(farm):
			return "Wiping should bring back the bare seal and its hiss."
		DoorGrease.hold(farm, HOST, 4.0, -1, _dice(3))
		farm.door_grease()
		DoorGrease.hold(farm, HOST, 4.0, -1, _dice(4))
		if farm.door_stage != "done" or farm.door_hold(1.0).ok or farm.door_wipe().ok:
			return "Two long holds should settle it for good."
		return ""
	)


func test_the_wax_is_the_drums_and_no_line_warns_about_cloudy() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var said: Array[String] = []
		for cloudy: float in [0.02, 0.2]:
			_asked(farm, walkers, cloudy)
			farm.door_state = {}
			DoorGrease.hold(farm, HOST, 1.0, -1, _dice(1))
			said.append(farm.door_grease().line)
			if farm.door_state.wax != ("clear" if cloudy < 0.05 else "cloudy"):
				return "Wrong wax for %s cloudy." % cloudy
		# A later drum changes the next jar, never the wax already on the door.
		var before: Dictionary = farm.door_state.duplicate(true)
		farm.marmalade_state.sheet = MarmaladeRun.sheet_for(400.0, 400.0, 0.02)
		farm.claim_quests()
		if farm.door_state != before or farm.door_stage != "greased":
			return "A second sale should leave the test alone."
		return "" if said[0] == said[1] else "The player should find cloudy wax out by measuring."
	)


func test_an_untrusted_gauge_is_refused_and_takes_no_time() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_asked(farm, walkers)
		var gauge: DriftingSensor = farm.get_sensor(GAUGE)
		var now: float = GameClock.elapsed_days
		farm.suspect_units[GAUGE] = 1
		var recalled: Dictionary = farm.door_hold(1.0)
		farm.suspect_units.erase(GAUGE)
		gauge.last_cal_day = -1
		var never: Dictionary = farm.door_hold(1.0)
		_calibrated(farm)
		gauge.cal_due_day = GameClock.get_day_index() - 1
		var overdue: Dictionary = farm.door_hold(1.0)
		if recalled.ok or never.ok or overdue.ok or GameClock.elapsed_days != now or not farm.door_state.is_empty():
			return "A recalled, uncalibrated or overdue gauge can't test the door."
		_calibrated(farm)
		return "" if farm.door_hold(1.0).ok and GameClock.elapsed_days > now else "A good gauge should work and take an hour."
	)


## The real sale, then the whole job: offered once, 0 CR, one call from Roz.
func test_the_first_drum_sale_offers_the_quest_and_it_pays_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var run: Marmalade = Marmalade.new()
		run._first = _first
		var pad: Vector3 = run._sold(farm, walkers)
		if farm.door_stage != "" or farm.quest_state.has("door_grease") or farm.door_hold(1.0).ok:
			return "Roz's own tank isn't a drum sold to Bram."
		farm.marmalade_next()
		run._full(farm)
		var rid: String = farm.ensure_player_rover(HOST)
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
		farm.marmalade_seal()
		farm.marmalade_load()
		farm.claim_quests()
		if farm.door_stage != "" or farm.quest_state.has("door_grease"):
			return "Bram shouldn't ask before buying the drum."
		farm.update_quests_on_load()  # The quest is already "known" here, as in a save made before the sale.
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		farm.park_rover(rid, Transform3D(Basis.IDENTITY, bay))
		walkers.stand(HOST, bay)
		var sale: Dictionary = farm.marmalade_sell(1, rid)
		if not sale.ok or not farm.quest_state.has("door_grease") or farm.door_stage != "ask":
			return "The sale should bring Bram's request: %s" % [sale]
		_calibrated(farm)
		var at: Vector2 = DoorGrease.spot()
		walkers.stand(HOST, Vector3(at.x, 0, at.y))
		var credits: int = farm.credits
		DoorGrease.hold(farm, HOST, 4.0, -1, _dice(1))
		farm.door_grease()
		farm.door_secret.clear = 0.05
		farm.door_secret.cloudy = 0.05
		DoorGrease.hold(farm, HOST, 4.0, -1, _dice(2))
		if farm.door_stage != "done" or farm.quest_state.door_grease.done < 0 or farm.credits != credits:
			return "The job should finish the quest for 0 CR: %s" % [farm.quest_state.door_grease]
		farm.claim_quests()
		farm.update_quests_on_load()
		var calls: int = farm.phone_log.count(PlayerText.clean(DoorGrease.line("roz_call")))
		return "" if calls == 1 and farm.credits == credits else "Roz should ring once, not %d times." % calls
	)


func test_an_old_save_that_sold_a_drum_gets_the_quest_once() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var run: Marmalade = Marmalade.new()
		run._first = _first
		run._sold(farm, walkers)
		farm.marmalade_next()
		farm.marmalade_state.round = 2
		farm.marmalade_state.sheet = MarmaladeRun.sheet_for(400.0, 400.0, 0.02)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if not saved.erase("door_state") or not saved.erase("door_secret"):
			return "A save should hold the door."
		saved.quest_state.erase("door_grease")
		saved.quests_known.erase("door_grease")
		var why: String = farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		if why != "" or not farm.door_state.is_empty() or farm.door_stage != "ask" or not farm.quest_state.has("door_grease"):
			return "The older farm should be asked: " + why
		var given: Dictionary = farm.quest_state.door_grease.duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state.door_grease == given else "The quest should not start over: " + why
	)


func test_saves_keep_the_test_and_refuse_nonsense() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_asked(farm, walkers)
		farm.marmalade_state = {}  # Only the door's own fields matter here.
		farm.door_state = { "step": 3, "wax": "clear", "before": _hold(1.0, 100.0, 20.0, 99.9, 20.0),
			"after": _hold(1.0, 100.0, 20.0, 99.99, 20.0), "done": true }
		DoorGrease.ensure_secret(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var state: Dictionary = farm.door_state.duplicate(true)
		var secret: Dictionary = farm.door_secret.duplicate(true)
		farm.door_state = {}
		farm.door_secret = {}
		var why: String = farm.farm_from_dict(saved.duplicate(true))
		if why != "" or farm.door_state != state or farm.door_secret != secret:
			return "The test and the leak should come back: " + why
		for bad: Array in [["door_state", 4], ["door_state", { "step": 1 }], ["door_state", state.merged({ "step": 0 }, true)],
				["door_state", state.merged({ "wax": "jam" }, true)], ["door_state", state.merged({ "wax": "" }, true)],
				["door_state", state.merged({ "before": {} }, true)], ["door_state", state.merged({ "after": {} }, true)],
				["door_state", state.merged({ "before": _hold(0.0, 100.0, 20.0, 99.0, 20.0) }, true)],
				["door_state", state.merged({ "after": _hold(1.0, NAN, 20.0, 99.0, 20.0) }, true)],
				["door_secret", []], ["door_secret", { "leak": 0.1 }], ["door_secret", secret.merged({ "leak": INF }, true)]]:
			var data: Dictionary = saved.duplicate(true)
			data[bad[0]] = bad[1]
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad %s: %s" % bad
		return ""
	)


func test_the_leak_is_the_hosts_and_not_the_world_seeds() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		var drawn: Array[Dictionary] = []
		for each: int in 8:
			farm.door_secret = {}
			drawn.append(DoorGrease.ensure_secret(farm).duplicate())
		if drawn.all(func(one: Dictionary) -> bool: return one == drawn[0]):
			return "The same world seed always gives the same leak, so a guest could work it out."
		farm.door_secret = {}
		FarmCommands.guest = true
		var got: Dictionary = DoorGrease.ensure_secret(farm)
		FarmCommands.guest = false
		return "" if got.is_empty() and farm.door_secret.is_empty() else "A guest should never draw one."
	)


func test_a_guest_does_the_whole_job_and_never_gets_the_leak() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_asked(farm, walkers, 0.02, who)
		var step: int = 0
		var sounds: Array[String] = []
		for job: Array in [[&"door_hold", 4.0], [&"door_grease"], [&"door_wipe"], [&"door_grease"], [&"door_hold", 4.0]]:
			var action: StringName = job[0]
			var args: Array = job.slice(1) + [step]
			if not CoopSession.plain_arguments(args) or _first._commands.problem(action, args) != "" or action not in CoopWalkers.ON_FOOT:
				return "A guest can't ask for %s." % action
			var answer: Dictionary = _first._commands.execute(who, action, args)
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.keys() != ["ok", "line", "step", "sound"]:
				return "Bad reply to %s: %s" % [action, answer]
			if _first._commands.execute(who, action, args).ok:
				return "A second press on an old screen should do nothing: %s" % action
			if _first._commands.execute(who, action, args.slice(0, -1) + [-1]).ok:
				return "A guest can't skip the screen check: %s" % action
			step = answer.step
			sounds.append(answer.sound)
			var sheet: Dictionary = farm.marmalade_state
			farm.marmalade_state = {}  # This one is only a sheet, not a whole run.
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			farm.marmalade_state = sheet
			if got.has("problem"):
				return got.problem
			if got.data.farm.has("door_secret") or got.data.farm.door_state != farm.door_state:
				return "A guest should get the readings and not the leak."
		if farm.door_stage != "done":
			return "The guest should have finished it."
		if sounds != ["hold", "grease", "wipe", "grease", "better"]:
			return "The answers name the wrong sounds: %s" % [sounds]
		FarmCommands.guest = true
		var direct: Dictionary = farm.door_hold(1.0)
		farm.marmalade_state = {}
		var sent: Dictionary = farm.farm_to_dict()
		var why: String = farm.farm_from_dict(sent)
		FarmCommands.guest = false
		if direct.ok or direct.line != DoorGrease.line("not_host") or why != "" or not farm.door_secret.is_empty():
			return "A guest's own copy runs no test and drops any leak it is handed: " + why
		_asked(farm, walkers, 0.02, who)
		walkers.stand(who, Vector3(0, 0, 0))
		farm.door_state = {}
		return "" if not _first._commands.execute(who, &"door_hold", [1.0, 0]).ok else "The guest was nowhere near the door."
	)


func test_no_line_calls_the_wax_fuel() -> String:
	var said: String = FileAccess.get_file_as_string("res://data/door_grease.json").get_slice("\"model\"", 1)
	for key: String in ["door_grease_offer", "door_grease_done"]:
		var bram: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/bram/quests/" + key, ""))
		if bram == "":
			return "Bram's line is missing: " + key
		said += bram
	for word: String in ["fuel", "burn", "diesel", "candle", "flammable", "combust", "propellant", "fire"]:
		if said.to_lower().contains(word):
			return "Found '%s'." % word
	return "" if said.contains("basalt") else "Bram's lines are missing."
