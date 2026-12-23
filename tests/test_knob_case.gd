extends RefCounted
## Host rules, the saved ledger and the two sides of the window.

const State := preload("res://scripts/autoload/GameState.gd")
const Duel := preload("res://tests/test_loud_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const ID := KnobCase.QUEST_ID


static func offer(farm: Node) -> void:
	Offers._before_knob(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, [ID] as Array[String])
	for who: String in farm.players_present():
		farm.player_places[who] = [Shuttle.HULLABALOO, 0]


static func window(farm: Node, who: String) -> void:
	var at := HullabalooTown.spot(HullabalooHub.READ_AT["FieldHouse"])
	farm._walkers().on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


static func measured(farm: Node, who: String) -> void:
	offer(farm)
	farm.knob_start(who)
	window(farm, who)
	for pos: int in [4, 2, 3, 5, 1]:
		farm.knob_read(pos, who)


func test_readings_answers_ratios_and_all_slips() -> String:
	return Duel.new()._with(func(farm: State, who: String) -> String:
		measured(farm, who)
		var r := KnobCase.readings()
		var ratios: PackedStringArray = []
		for i: int in range(1, r.size()):
			ratios.append(SP811.number(float(r[i]) / r[i - 1], 1))
		if KnobCase.ratios() != ", ".join(ratios) or KnobCase.old_position() != 7:
			return "Use neighboring readings and the closest label."
		for pos: int in range(1, 8):
			if KnobCase.label_at(pos) != 1 << (pos - 1):
				return "A label did not double."
		var average: float = (r.back() - r.front()) / (r.size() - 1)
		var last: float = r.back() - r[-2]
		var six := KnobCase.label_at(r.size() + 1)
		var seven := six * 2
		for row: Array in [
				["knob_predict", [[r.back() + average, "average"], [r.back() + last, "last"], [float(seven), "ahead"], [28.7, "other"], [35.3, "other"]], six * 0.9],
				["knob_label", [[7.0, "index"], [six * 1.5, "add"], [float(seven * 2), "extra"], [63.9, "double"]], float(seven)],
				["knob_log", [[6, "compare"]], KnobCase.old_position()]]:
			for miss: Array in row[1]:
				var before := GameClock.elapsed_days
				var answer: Dictionary = farm.call(row[0], miss[0], who)
				if answer.get("mistake") != miss[1] or not is_equal_approx(GameClock.elapsed_days - before, KnobCase.num("wrong_minutes") / 1440.0):
					return "Wrong hint or cost for %s: %s" % [miss, answer]
				var hint: String = answer.hint
				if row[0] == "knob_predict" and (not hint.contains(KnobCase.ratios()) or hint.contains(SP811.number(six, 0))):
					return "Show the ratios and keep the answer back."
				if miss[1] in ["average", "last"] and not hint.contains(SP811.number(average if miss[1] == "average" else last, 1)):
					return "Compute the step from the readings."
			if not farm.call(row[0], row[2], who).get("right", false):
				return "Refused the right answer to %s." % row[0]
		return "" if farm.knob_stage == "dial_labelled" else "The plate is still blank.")


func test_refusals_are_free_and_tonight_gives_nothing_away() -> String:
	return Duel.new()._with(func(farm: State, who: String) -> String:
		var before := GameClock.elapsed_days
		if farm.knob_start(who) == "":
			return "Wait for the offer."
		offer(farm)
		if farm.knob_start(who) != "" or farm.knob_start(who) == "" or not farm.knob_read(1, who).get("refused", false):
			return "Start once and stand at the window."
		window(farm, who)
		for pos: int in [0, 6, 7, -1]:
			if not farm.knob_read(pos, who).get("refused", false):
				return "Outside working hours."
		for pos: int in range(1, 6):
			if not farm.knob_read(pos, who).get("right", false) or not farm.knob_read(pos, who).get("refused", false):
				return "Read each click once."
		for value: float in [NAN, INF, -INF]:
			if not farm.knob_predict(value, who).get("refused", false):
				return "Reject non-finite answers."
		if before != GameClock.elapsed_days or not farm.knob_choose("plain", "", who).get("refused", false):
			return "A refusal advanced time or the quest."
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(6, 5.5)
		before = GameClock.elapsed_days
		for guess: float in [20.0, 32.0]:
			if farm.knob_predict(guess, who).get("reason") != farm.NO_TIME_TONIGHT:
				return "Don't give away the answer tonight."
		return "" if GameClock.elapsed_days == before else "Time went by.")


func _reload(farm: State) -> String:
	var saved := Offers.new()._saved(farm)
	var why := farm.farm_from_dict(saved)
	farm.player_places[farm.local_player_id] = [Shuttle.HULLABALOO, 0]
	if why == "" and (farm.hullabaloo_state != saved.hullabaloo_state or farm.quest_state != saved.quest_state):
		return "Lost a step on reload."
	return why


func test_save_every_step_one_hour_both_editions_and_next_morning() -> String:
	return Duel.new()._with(func(farm: State, who: String) -> String:
		offer(farm)
		window(farm, who)
		var wallet := farm.credits
		var xp := farm.lab_xp
		for step: Array in [["knob_start", [who]], ["knob_read", [5, who]], ["knob_read", [3, who]], ["knob_read", [4, who]],
				["knob_read", [2, who]], ["knob_read", [1, who]], ["knob_predict", [35.2, who]], ["knob_label", [64.0, who]],
				["knob_log", [7, who]], ["knob_turn", [who]], ["knob_choose", ["festival", "", who]], ["knob_choose", ["plain", "festival", who]]]:
			var reply: Variant = farm.callv(step[0], step[1])
			if (reply != "" if reply is String else not reply.get("right", false)):
				return "Could not do %s: %s" % [step, reply]
			var why := _reload(farm)
			if why != "":
				return "%s: %s" % [step, why]
			if step[0] == "knob_choose":
				var keeps := QuestEngine.keepsakes_of(farm, who)
				if ("first_brochure" in keeps) != (step[1][0] == "festival") or ("dial_plate" in keeps) != (step[1][0] == "plain"):
					return "Only the current edition leaves a keepsake."
		var state := farm.hullabaloo_state
		if farm.credits != wallet or farm.lab_xp != xp + 150 or not QuestEngine.is_done(farm, ID):
			return "Pay only once."
		if not KnobCase.honest(state, GameClock.elapsed_days) or not is_equal_approx(state.knob.until - GameClock.elapsed_days, 1.0 / 24.0):
			return "The first hour must survive saving and a change of edition."
		GameClock.advance(2.0 / 24.0)
		if KnobCase.honest(state, GameClock.elapsed_days):
			return "The clock skipped the end."
		for hour: float in [16.99, 17.0, 17.99, 18.0]:
			if KnobCase.honest(state, GameClock.elapsed_at_hour(8, hour)) != (hour >= 17 and hour < 18):
				return "Plain's daily hour is out of place."
		GameClock.skip_to_next_morning()
		if not farm.knob_choose("festival", "plain", who).get("refused", false) or KnobCase.edition(state) != "plain":
			return "The choice must lock at dawn."
		return "")


func test_invalid_parts_and_step_mismatches_are_refused() -> String:
	return Duel.new()._with(func(farm: State, who: String) -> String:
		measured(farm, who)
		var saved := Offers.new()._saved(farm)
		for bad: Variant in [null, [], {}, {"stage": "asked"}, {"stage": 1, "read": []}, {"stage": "no", "read": []},
				{"stage": "dial_read", "read": [1, 2, 3, 4]}, {"stage": "dial_read", "read": [1, 1, 3, 4, 5]},
				{"stage": "dial_read", "read": [1, 2.0, 3, 4, 5]}, {"stage": "dial_read", "read": [1, 2, 3, 4, 6]},
				{"stage": "dial_read", "read": [1, 2, 3, 4, 5], "other": true}, {"stage": "asked", "read": [1]},
				{"stage": "doubled", "read": [1, 2, 3, 4, 5], "written": true}]:
			saved.hullabaloo_state.knob = bad
			if not farm.farm_dict_problem(saved).contains("hullabaloo_state"):
				return "Accepted %s." % [bad]
		for bad: Variant in [INF, NAN, -INF, -1.0, 1, 1.0e30, null]:
			if KnobCase.problem({"stage": "honest_hour", "read": [1, 2, 3, 4, 5], "until": bad}) == "":
				return "Accepted damaged time."
		return "")


func test_old_save_gets_only_the_new_offer() -> String:
	return Duel.new()._with(func(farm: State, _who: String) -> String:
		Offers._before_knob(farm)
		farm.quests_known.assign(QuestEngine.all_ids())
		var saved := Offers.new()._saved(farm)
		saved.quests_known.erase(ID)
		if farm.farm_from_dict(saved) != "" or farm.quest_state.has(ID):
			return "Offer only after loading."
		farm.update_quests_on_load()
		var others := farm.quest_state.duplicate(true)
		if not others.erase(ID) or others != saved.quest_state or farm.hullabaloo_state != saved.hullabaloo_state or farm.lab_xp != saved.lab_xp or farm.credits != saved.credits:
			return "The offer changed the old farm."
		return "")
