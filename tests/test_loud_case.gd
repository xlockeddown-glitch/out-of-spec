extends RefCounted
## The Claim Duel, from the farm that lends the meter to the one that keeps the sign.

const State := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const ID := LoudCase.QUEST_ID


static func offer(farm: Node) -> void:
	Offers._before_loud(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, [ID] as Array[String])
	for who: String in farm.players_present():
		farm.player_places[who] = [Shuttle.HULLABALOO, 0]


static func stand(farm: Node, who: String, near: bool) -> void:
	var at := HullabalooTown.spot(BigLoud.near_mark() if near else BigLoud.far_mark())
	farm._walkers().on_moon[who] = { "moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0] }


func _with(body: Callable) -> String:
	var waits := GameClock.morning_waits
	GameClock.morning_waits = false
	var why := Offers.new()._with(func() -> String:
		var farm := State.new()
		farm._set_up_farm(431)
		var walkers := Walkers.new()
		farm.walkers_node = walkers
		var result: Variant = body.call(farm, farm.local_player_id)
		walkers.free()
		farm.free()
		return result if result is String else "The duel stopped early.")
	GameClock.morning_waits = waits
	return why


func test_numbers_from_ottos_meter() -> String:
	var correction := LoudCase.num("calibrator_db") - LoudCase.num("meter_on_calibrator_db")
	var real := LoudCase.num("measured_db") + correction
	var drop := 20.0 * log(LoudCase.num("crowd_m") / LoudCase.num("claim_m")) / log(10.0)
	if correction != -2.0 or correction != LoudCase.correction() or real != 100.0 or real != LoudCase.real_near():
		return "Correct the reading by the reference minus the display."
	if LoudCase.times() != 10000 or LoudCase.picks() != [4, 40, 400, 10000]:
		return "Four tens of decibels means four factors of ten."
	if not is_equal_approx(real - drop, LoudCase.real_far()) or SP811.number(LoudCase.real_far(), 1) != "81.9" or SP811.number(LoudCase.meter_far(), 1) != "83.9":
		return "Use the unrounded distance loss before rounding the display."
	return ""


func test_every_hint_and_the_edges_of_each_tolerance() -> String:
	return _with(func(farm: State, who: String) -> String:
		offer(farm)
		if farm.loud_lend(who) != "":
			return "Otto did not lend the meter."
		var xp := farm.lab_xp
		var wallet := farm.credits
		for row: Array in [
			["loud_correct", [[2.0, "sign"], [-1.9, "other"]], -2.05],
			["loud_level", [[102.0, "uncorrected"], [104.0, "wrong_way"], [99.4, "other"]], 100.5],
			["loud_power", [[4, "power"], [40, "power"], [400, "power"]], 10000],
			["loud_crowd", [[12.5, "divided"], [94.0, "one_doubling"], [83.9, "meter_error"], [81.3, "other"]], LoudCase.real_far() - 0.5]]:
			stand(farm, who, row[0] != "loud_crowd")
			var stage := farm.loud_stage
			for miss: Array in row[1]:
				var before := GameClock.elapsed_days
				var result: Dictionary = farm.call(row[0], miss[0], who)
				var typed := SP811.number(miss[0], 0 if miss[1] == "power" else 1)
				if result.get("mistake") != miss[1] or not str(result.get("hint")).contains(typed) or farm.loud_stage != stage:
					return "Missing hint for %s: %s" % [miss, result]
				if not is_equal_approx(GameClock.elapsed_days - before, LoudCase.num("wrong_minutes") / 1440.0):
					return "A miss should take exactly one hour."
			var at := GameClock.elapsed_days
			if not farm.call(row[0], row[2], who).get("right", false) or GameClock.elapsed_days != at:
				return "Right answer refused or charged for %s." % row[0]
		if farm.loud_show(who) != "" or farm.loud_show(who) == "" or farm.lab_xp != xp + 80 or farm.credits != wallet:
			return "Award just the XP, once."
		return "" if QuestEngine.is_done(farm, ID) and farm.hullabaloo_stage == "shelved" else "The stamp and duel must both be complete.")


func test_free_refusals_and_no_answer_leak_tonight() -> String:
	return _with(func(farm: State, who: String) -> String:
		farm.player_places[who] = [Shuttle.HULLABALOO, 0]
		if farm.loud_lend(who) == "":
			return "Wait for the offer."
		offer(farm)
		var before := GameClock.elapsed_days
		if farm.loud_lend(who) != "" or farm.loud_lend(who) == "" or farm.loud_show(who) == "":
			return "Lend once and wait for a verdict."
		for bad: float in [NAN, INF, -INF]:
			if not farm.loud_correct(bad, who).get("refused", false):
				return "Refuse a non-number."
		farm.loud_correct(-2.0, who)
		stand(farm, who, false)
		if not farm.loud_level(100.0, who).get("refused", false):
			return "The crowd cannot take the near reading."
		# Half a step past the rim of the mark still counts, and no more.
		var mark := HullabalooTown.spot(BigLoud.near_mark())
		for past: float in [0.55, 0.45]:
			var at := mark + Vector3.RIGHT * (BigLoud.MARK_M + past)
			farm._walkers().on_moon[who]["pose"] = [at.x, at.y, at.z, 0.0, 0.0]
			if (farm.loud_level(100.0, who).get("refused", false)) != (past > 0.5):
				return "%.2f m past the rim of the mark." % past
		if farm.loud_stage != "measured":
			return "The near reading counts."
		if not farm.loud_power(0, who).get("refused", false) or GameClock.elapsed_days != before:
			return "No cost for refusals."
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 5.5)
		before = GameClock.elapsed_days
		for pick: int in LoudCase.picks():
			if farm.loud_power(pick, who).get("reason") != farm.NO_TIME_TONIGHT:
				return "A full evening must give nothing away."
		return "" if before == GameClock.elapsed_days and farm.loud_stage == "measured" else "Too late changed the farm.")


func _round_trip(farm: State) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var copy := State.new()
	copy._set_up_farm(431)
	var why := copy.farm_from_dict(saved)
	if why == "" and (copy.hullabaloo_state != farm.hullabaloo_state or copy.quest_state != farm.quest_state):
		why = "Lost a step at %s." % farm.loud_stage
	copy.free()
	return why


func test_save_each_stage_and_reject_damaged_parts() -> String:
	return _with(func(farm: State, who: String) -> String:
		offer(farm)
		for stage: String in LoudCase.STAGES:
			if farm.loud_stage != stage:
				return "Did not reach %s." % stage
			var why := _round_trip(farm)
			if why != "":
				return why
			match stage:
				"": farm.loud_lend(who)
				"lent": farm.loud_correct(-2.0, who)
				"checked":
					stand(farm, who, true)
					farm.loud_level(100.0, who)
				"measured": farm.loud_power(10000, who)
				"powered":
					stand(farm, who, false)
					farm.loud_crowd(82.0, who)
				"verdict": farm.loud_show(who)
		var saved := farm.farm_to_dict().duplicate(true)
		for bad: Variant in [null, [], "lent", {}, {"stage": 1}, {"stage": ""}, {"stage": "missing"}, {"stage": "x".repeat(1000)},
				{"stage": "shrunk", "extra": 0}, {"stage": "lent"}]:
			saved.hullabaloo_state.loud = bad
			if not farm.farm_dict_problem(saved).contains("hullabaloo_state"):
				return "Accepted %s." % [bad]
		saved.hullabaloo_state.loud = {"stage": "shrunk"}
		saved.hullabaloo_state.stage = "clock_done"
		return "" if farm.farm_dict_problem(saved).contains("hullabaloo_state") else "Duel before the stamp.")


func test_old_farm_gets_only_the_offer() -> String:
	return _with(func(farm: State, _who: String) -> String:
		Offers._before_loud(farm)
		var saved := farm.farm_to_dict().duplicate(true)
		saved.quests_known.erase(ID)
		var why := farm.farm_from_dict(saved)
		if why != "" or farm.quest_state.has(ID):
			return "Loading should leave the old farm alone: " + why
		farm.update_quests_on_load()
		if not farm.quest_state.has(ID) or farm.loud_stage != "" or farm.hullabaloo_state != saved.hullabaloo_state:
			return "Offer the duel with BIG LOUD still parading."
		var others := farm.quest_state.duplicate(true)
		others.erase(ID)
		return "" if others == saved.quest_state and farm.lab_xp == saved.lab_xp and farm.credits == saved.credits else "The offer changed another quest or reward.")
