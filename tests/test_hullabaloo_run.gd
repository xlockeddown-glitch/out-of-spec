extends "res://tests/coop_net.gd"
## The fixed quest gadgets, shared story, independent shelf place and migration.

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const HOUR: float = 1.0 / 24.0


func _with(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	var held_waits: bool = GameClock.morning_waits
	var held_players: Array[String] = CoopSession.players.duplicate()
	FarmCommands.guest = false
	GameClock.morning_waits = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 10.0)
	CoopSession.players.assign([HOST, FRIEND])
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(430)
	farm.local_player_id = HOST
	farm.credits = 0
	farm.shuttle_licensed = true
	farm._count_quest_action(FRIEND, farm.REACHED_PREFIX + Shuttle.PHOBOS)
	for who: String in [HOST, FRIEND]:
		CoopWalkers.stand(who, Vector3(Shuttle.TERMINAL_AT.x, 0.0, Shuttle.TERMINAL_AT.y))
	var result: String = body.call(farm)
	farm.free()
	for who: String in [HOST, FRIEND]:
		CoopWalkers.out.erase(who)
	CoopSession.players.assign(held_players)
	GameClock.elapsed_days = held
	FarmCommands.guest = held_guest
	GameClock.morning_waits = held_waits
	return result


func _land(farm: GameStateScript) -> String:
	farm._deliver_leaflet()
	if farm.hullabaloo_stage != "offered" or farm.hullabaloo_voucher != Hullabaloo.HELD:
		return "The leaflet should give the voucher and offer the run."
	var why: String = farm.book_shuttle(Shuttle.HULLABALOO, [HOST, FRIEND], HOST)
	if why != "" or farm.hullabaloo_stage != "landed" or farm.credits != 0:
		return "The free trip should land both: %s" % why
	return ""


func _talk(farm: GameStateScript, id: String, next: String) -> bool:
	return farm.hullabaloo_talk(id, FRIEND) != "" and farm.hullabaloo_stage == next


func _test(farm: GameStateScript, id: String, answer: float, who: String = FRIEND) -> Dictionary:
	return farm.hullabaloo_test(id, HullabalooCase.shown(id)["test"], answer, who)


func _reach_boxes(farm: GameStateScript) -> String:
	if farm.hullabaloo_stage != "landed":
		var why: String = _land(farm)
		if why != "":
			return why
	if not _talk(farm, "bunting", "met_bunting") or not _talk(farm, "otto", "met_otto") or not _talk(farm, "fizz", "sampled"):
		return "The three conversations did not advance."
	if farm.hullabaloo_take("whisperer", FRIEND) != "" or farm.hullabaloo_stage != "read_two":
		return "The thermometer must be put in both baths."
	if not _test(farm, "whisperer", 20.0).get("right", false) or not _talk(farm, "fizz", "told_fizz") or not _talk(farm, "otto", "three_boxes"):
		return "The result and the boxes must follow."
	return ""


func test_fixed_readings_answers_and_verdicts() -> String:
	var expected: Dictionary = {
		"whisperer": [{"ice": 0.30, "warm": 40.50, "third": 20.40, "again": 20.52}, 20.0, false],
		"scale": [{"weighings": [100.412, 100.413, 100.411, 100.412, 100.414]}, 0.4124, true],
		"clock": [{"runs": [1.79, 1.81]}, 259.2, true],
		"gray": [{"ice": 0.01, "warm": 40.03, "third": 20.02, "again": 20.03}, 20.0, true],
	}
	for id: String in expected:
		var row: Dictionary = HullabalooCase.piece(id)
		var view: Dictionary = HullabalooCase.shown(id)
		var solved: Dictionary = CurioCase.solve(row["kind"], row["readings"], row["claim"])
		if view["readings"] != expected[id][0] or not is_equal_approx(solved["answer"], expected[id][1]) or solved["lives_up"] != expected[id][2]:
			return "%s: %s %s" % [id, view, solved]
		if HullabalooCase.verdict(id)["lives_up"] != solved["lives_up"] or view["text"].is_empty():
			return "The bench and verdict must show the fixed readings."
	var scale: String = HullabalooCase.verdict("scale")["text"]
	return "" if scale.contains("precise") and scale.contains("inaccurate") else "Say which is precise and which is accurate."


func test_the_whole_line_in_either_order_and_no_find_or_boast() -> String:
	for clock_first: bool in [false, true]:
		var result: String = _with(func(farm: GameStateScript) -> String:
			var why: String = _land(farm)
			if why != "":
				return why
			var day_index: int = GameClock.get_day_index()
			for index: int in CurioCase.carry_limit():
				if farm.take_hullabaloo_find(CurioCase.find_id(index), day_index, FRIEND) != "":
					return "Fill the ordinary carry limit before the quest gadgets arrive."
			farm.boasts = CurioCase.with_boast(farm.boasts, day_index)
			var before: Array = [farm.hullabaloo_finds_taken.duplicate(true), farm.curios.duplicate(true), farm.boasts.duplicate(true)]
			var xp: int = farm.lab_xp
			why = _reach_boxes(farm)
			if why != "":
				return why
			var day: float = GameClock.elapsed_days
			if not _test(farm, "gray", 20.0).get("refused", false) or GameClock.elapsed_days != day:
				return "Gray opens last, with no charge for asking early."
			if clock_first:
				if not _test(farm, "clock", 259.0).get("right", false) or farm.hullabaloo_stage != "three_boxes":
					return "The clock can go first."
				if not farm.hullabaloo_state["clock_done"] or not _test(farm, "scale", 0.412).get("right", false):
					return "The scale can go second."
			else:
				if not _test(farm, "scale", 0.412).get("right", false) or farm.hullabaloo_stage != "scale_done":
					return "The scale can go first."
				if not _test(farm, "clock", 259.0).get("right", false):
					return "The clock can go second."
			if farm.hullabaloo_stage != "clock_done" or not _test(farm, "gray", 20.0).get("right", false):
				return "The gray box can now open."
			if farm.hullabaloo_stage != "gray_done" or not HullabalooCase.shelf(farm.hullabaloo_state).is_empty():
				return "The stamp must be pinned first."
			if farm.hullabaloo_take("shelf", HOST) != "" or farm.hullabaloo_stage != "shelved" or not HullabalooCase.shelf(farm.hullabaloo_state).get("lives_up", false):
				return "The gray box should have its own Truth Stamp on the shelf."
			var pinned: Dictionary = HullabalooCase.shelf(farm.hullabaloo_state)
			if pinned["text"] != HullabalooCase.verdict("gray")["text"] or pinned["text"] == HullabalooCase.shown("gray")["text"] or not pinned["text"].contains(pinned["stamp"]):
				return "The shelf says the verdict, not the bench question: %s" % pinned["text"]
			for quest: String in HullabalooCase.QUESTS:
				if not QuestEngine.is_done(farm, quest):
					return "%s was not done." % quest
			if farm.lab_xp - xp != 200:
				return "The three quests award a total of 200 lab XP: %s." % (farm.lab_xp - xp)
			return "" if farm.credits == 0 and before == [farm.hullabaloo_finds_taken, farm.curios, farm.boasts] else "The story must be free and independent of the pile, carry and Boasts.")
		if result != "":
			return result
	return ""


func test_wrong_numbers_cost_an_hour_and_refusals_nothing() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var why: String = _land(farm)
		if why != "":
			return why
		_talk(farm, "bunting", "met_bunting")
		_talk(farm, "otto", "met_otto")
		_talk(farm, "fizz", "sampled")
		var at: float = GameClock.elapsed_days
		if not _test(farm, "whisperer", 20.0).get("refused", false) or GameClock.elapsed_days != at:
			return "Read the baths first."
		farm.hullabaloo_take("whisperer", FRIEND)
		var wrongs: Array = [["whisperer", 20.10, "offset_only", "0.30", 20.0], ["scale", 100.0, "", "100.411", 0.412], ["clock", 1.8, "per_run", "600", 259.0], ["gray", 50.0, "", "0.01", 20.0]]
		if CurioCase.judge(HullabalooCase.piece("gray"), 20.01)["mistake"] != "offset_only":
			return "Taking only the offset off must not open the gray box."
		for row: Array in wrongs:
			at = GameClock.elapsed_days
			var wrong: Dictionary = _test(farm, row[0], row[1])
			if wrong.get("right", true) or wrong.get("mistake") != row[2] or not str(wrong.get("hint", "")).contains(row[3]) or not is_equal_approx(GameClock.elapsed_days - at, HOUR):
				return "%s: wrong answer should cost one hour and show its own numbers: %s" % [row[0], wrong]
			at = GameClock.elapsed_days
			if not farm.hullabaloo_test(row[0], "meter", row[1], FRIEND).get("refused", false) or GameClock.elapsed_days != at:
				return "The wrong test must be refused for free."
			if not _test(farm, row[0], row[4]).get("right", false) or GameClock.elapsed_days != at:
				return "A right answer works again, and is free."
			if row[0] == "whisperer":
				_talk(farm, "fizz", "told_fizz")
				_talk(farm, "otto", "three_boxes")
		return "")


func test_saves_old_saves_and_damage() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var why: String = _reach_boxes(farm)
		if why != "":
			return why
		_test(farm, "clock", 259.0)
		farm.shuttle_home(FRIEND)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var loaded: GameStateScript = GameStateScript.new()
		loaded._set_up_farm(430)
		var result: String = loaded.farm_from_dict(saved)
		if result == "" and loaded.hullabaloo_state != farm.hullabaloo_state:
			result = "The clock-first state must survive loading."
		if result == "" and not _test(loaded, "scale", 0.412, HOST).get("right", false):
			result = "The other player can continue after loading."
		for bad: Variant in [null, {}, "landed", {"stage": "unknown", "clock_done": false}, {"stage": "shelved", "clock_done": false}, {"stage": "offered", "clock_done": true}, {"stage": "three_boxes", "clock_done": 1}]:
			saved["hullabaloo_state"] = bad
			if result == "" and not loaded.farm_dict_problem(saved).contains("hullabaloo_state"):
				result = "Accepted damaged state %s" % [bad]
		saved.erase("hullabaloo_state")
		for id: String in HullabalooCase.QUESTS:
			saved["quest_state"].erase(id)
			saved["quests_known"].erase(id)
		if result == "":
			result = loaded.farm_from_dict(saved)
		if result == "" and loaded.hullabaloo_stage != "":
			result = "A save without the field loads the clean state."
		loaded.update_quests_on_load()
		if result == "" and (loaded.hullabaloo_stage != "landed" or not loaded.quest_state.has("free_trip") or not loaded.quest_state["free_trip"]["steps_done"].has("landed")):
			result = "An old visitor gets the quest and never needs to land twice."
		loaded.free()
		return result)


func test_a_wide_tolerance_names_no_wrong_mistake() -> String:
	var clock: Dictionary = HullabalooCase.piece("clock")
	for answer: float in [0.0, -259.0, 12.0]:
		var judged: Dictionary = CurioCase.judge(clock, answer)
		if judged["right"] or judged["mistake"] != "" or judged["hint"] == "":
			return "%s s a day is not the gain of one run: %s" % [answer, judged]
	return "" if CurioCase.judge(clock, 1.8)["mistake"] == "per_run" else "1.8 s is the gain of one run."


func test_too_late_costs_nothing_and_tells_nothing() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var why: String = _reach_boxes(farm)
		if why != "":
			return why
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 5.5)
		var at: float = GameClock.elapsed_days
		var before: Dictionary = farm.hullabaloo_state.duplicate(true)
		for id: String in ["scale", "clock"]:
			for answer: float in [HullabalooCase.verdict(id)["measured"] + 50.0, CurioCase.solve(HullabalooCase.piece(id)["kind"], HullabalooCase.piece(id)["readings"], 1.0)["answer"]]:
				var late: Dictionary = _test(farm, id, answer)
				if not late.get("refused", false) or late["reason"] != GameState.NO_TIME_TONIGHT:
					return "No hour is left tonight, right or wrong: %s" % late
		if GameClock.elapsed_days != at or farm.hullabaloo_state != before:
			return "Too late must cost nothing and change nothing."
		GameClock.elapsed_days = at - 2.0 * HOUR
		if _test(farm, "clock", 0.0).get("right", true) or not is_equal_approx(GameClock.elapsed_days, at - HOUR):
			return "With time left, a wrong answer costs its whole hour."
		return "")


func test_buntings_daily_hello_leaves_the_welcome_for_the_story() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var why: String = _land(farm)
		if why != "":
			return why
		var xp: int = farm.skill_xp("relationships", FRIEND)
		var friends: float = NpcMoods.bond(farm, Hullabaloo.BUNTING, FRIEND)["friendship"]
		why = farm.talk_to_npc(Hullabaloo.BUNTING, FRIEND)
		if why != "" or farm.hullabaloo_stage != "landed":
			return "A daily hello swallowed the welcome: %s %s" % [why, farm.hullabaloo_stage]
		var once: Array = [farm.skill_xp("relationships", FRIEND), NpcMoods.bond(farm, Hullabaloo.BUNTING, FRIEND)["friendship"]]
		if once[0] <= xp or once[1] <= friends:
			return "The talk still gives XP and friendship: %s" % [once]
		if farm.hullabaloo_talk(Hullabaloo.BUNTING, FRIEND) != HullabalooCase.line("bunting_landed"):
			return "The first caller missed the welcome."
		if farm.hullabaloo_talk(Hullabaloo.BUNTING, HOST) != HullabalooCase.line("not_ready") or farm.talked_today(Hullabaloo.BUNTING, HOST):
			return "A second caller's refused welcome counted as a hello."
		why = farm.talk_to_npc(Hullabaloo.BUNTING, FRIEND)
		if why != "" or farm.hullabaloo_stage != "met_bunting" or once != [farm.skill_xp("relationships", FRIEND), NpcMoods.bond(farm, Hullabaloo.BUNTING, FRIEND)["friendship"]]:
			return "A second talk the same day changes nothing."
		return "")


func test_strangers_and_unknown_ids_are_refused_for_free() -> String:
	return _with(func(farm: GameStateScript) -> String:
		var why: String = _land(farm)
		if why != "":
			return why
		farm.robots["robot_430"] = {}
		for who: String in [farm.MANAGER_ID, "robot_430"]:
			farm.player_places[who] = [Shuttle.HULLABALOO, 0]
		var at: float = GameClock.elapsed_days
		for who: String in [farm.MANAGER_ID, "robot_430"]:
			if farm.hullabaloo_talk("bunting", who) != CurioCase.line("not_here") or farm.hullabaloo_stage != "landed":
				return "%s has no part in the story." % who
			farm.talk_to_npc("bunting", who)
			if farm.hullabaloo_stage != "landed":
				return "%s moved the story on with a normal talk." % who
		if farm.hullabaloo_talk("nobody", FRIEND) != HullabalooCase.line("not_ready") or farm.hullabaloo_talk("", FRIEND) == "" or farm.hullabaloo_stage != "landed":
			return "An unknown speaker says nothing new."
		_talk(farm, "bunting", "met_bunting")
		_talk(farm, "otto", "met_otto")
		_talk(farm, "fizz", "sampled")
		for call: Array in [["whisperer", farm.MANAGER_ID], ["whisperer", "robot_430"], ["nothing", FRIEND], ["", FRIEND]]:
			if farm.hullabaloo_take(call[0], call[1]) == "" or farm.hullabaloo_stage != "sampled":
				return "take %s must be refused." % [call]
		farm.hullabaloo_take("whisperer", FRIEND)
		for call: Array in [["whisperer", "two_baths", 20.0, farm.MANAGER_ID], ["whisperer", "two_baths", 20.0, "robot_430"],
				["nothing", "two_baths", 20.0, FRIEND], ["whisperer", "guess", 20.0, FRIEND], ["whisperer", "", 20.0, FRIEND],
				["whisperer", "two_baths", NAN, FRIEND], ["whisperer", "two_baths", INF, FRIEND], ["whisperer", "two_baths", -INF, FRIEND]]:
			var refused: Dictionary = farm.callv("hullabaloo_test", call)
			if not refused.get("refused", false) or str(refused.get("reason", "")) == "" or farm.hullabaloo_stage != "read_two":
				return "test %s must be refused: %s" % [call, refused]
		return "" if GameClock.elapsed_days == at else "Refusals take no time.")


func test_an_old_save_from_before_the_trip_is_offered_it() -> String:
	return _with(func(farm: GameStateScript) -> String:
		farm._deliver_leaflet()
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.erase("hullabaloo_state")
		for id: String in HullabalooCase.QUESTS:
			saved["quest_state"].erase(id)
			saved["quests_known"].erase(id)
		var loaded: GameStateScript = GameStateScript.new()
		loaded._set_up_farm(430)
		var result: String = loaded.farm_from_dict(saved)
		if result == "":
			loaded.update_quests_on_load()
			if loaded.hullabaloo_stage != "offered" or not loaded.quest_state.has("free_trip"):
				result = "Phobos seen and a voucher held: the run is offered, not %s." % loaded.hullabaloo_stage
			elif loaded.quest_state["free_trip"]["steps_done"] != ["offered"]:
				result = "The trip itself is still to come: %s" % loaded.quest_state["free_trip"]
		loaded.free()
		return result)
