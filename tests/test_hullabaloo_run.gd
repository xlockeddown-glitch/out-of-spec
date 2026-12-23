extends "res://tests/coop_net.gd"
## The fixed quest gadgets, shared story, independent shelf place and migration.

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const HOUR: float = 1.0 / 24.0


func _with(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	var held_players: Array[String] = CoopSession.players.duplicate()
	FarmCommands.guest = false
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
