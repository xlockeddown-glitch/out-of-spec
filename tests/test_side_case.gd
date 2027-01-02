extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const ID: String = "soup_for_two"
const HOST: String = GameState.HOST_PLAYER_ID
const QUEST: Dictionary = {
	"id": ID, "kind": "story", "title": "Soup", "giver": "lin", "scope": "farm", "side": true, "queue": false,
	"offer": {"when": "side_stage", "quest": ID, "is": ["read", "ask", "pick", "done"]},
	"steps": [{"id": "eat", "text": "Eat.", "check": "side_stage", "quest": ID, "is": ["done"]}],
	"rewards": {"credits": 0, "lab_xp": 60, "quest_points": 1},
}

class Soup extends SideRules:
	func stages() -> Array[String]:
		return ["read", "ask", "pick", "done"]

	func picks(stage: String) -> Array[String]:
		var options: Array[String] = ["pea", "bean"]
		return options if stage in ["pick", "done"] else []

	func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
		var walkers: Node = farm._walkers()
		if not (walkers.is_out_on_farm(who) or walkers.is_in_area(who, BurrowEnd.ID) or walkers.on_moon.has(who)):
			return "Walk here."
		match act:
			"step":
				if stage == "" and arg == "talk":
					return ""
			"read":
				if stage != "" and arg < 3:
					return ""
			"answer":
				if stage in ["pick", "done"]:
					return "It was six."
				if stage == "ask":
					return ""
			"choose":
				if stage in ["pick", "done"]:
					return ""
		return "Wait."

	func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
		row.stage = "read"
		return {"row": row, "line": "Look."}

	func read(farm: Node, row: Dictionary, thing: int) -> Dictionary:
		if row.found == 7:
			row.stage = "ask"
		return {"row": row, "line": str(SideCase.seeded(farm, ID, thing).randi())}

	func judge(_farm: Node, _row: Dictionary, value: float) -> Dictionary:
		return {"right": value == 6.0, "stage": "pick", "line": "Six!" if value == 6.0 else "Try again.", "hint": "Add them."}

	func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
		row.stage = "done"
		return {"row": row, "line": "Enjoy."}

static func fixture(body: Callable) -> String:
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table.quests
	table.quests = {StringName(ID): QUEST}
	SideCase.test_rules[ID] = Soup
	var result: Variant = body.call()
	SideCase.test_rules.erase(ID)
	table.quests = shipped
	return result if result is String else "Fixture stopped early."

func _solo(body: Callable) -> String:
	var farm := Farm.new()
	farm.build_registry()
	farm.set_world_seed(600)
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.walkers_node.out[HOST] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var held: Array = [GameClock.elapsed_days, GameClock.morning_waits, FarmCommands.guest]
	GameClock.elapsed_days = 0.25
	GameClock.morning_waits = true
	FarmCommands.guest = false
	var result: String = fixture(body.bind(farm))
	GameClock.elapsed_days = held[0]
	GameClock.morning_waits = held[1]
	FarmCommands.guest = held[2]
	farm.walkers_node.free()
	farm.free()
	return result

func test_solo() -> String:
	return _solo(func(farm: Farm) -> String:
		var heard: Array = []
		farm.side_changed.connect(func() -> void: heard.append([farm.side_state[ID].value, GameClock.elapsed_days]))
		var cr: int = farm.credits
		var xp: int = farm.lab_xp
		if not farm.side_step(ID, "talk").ok or not farm.quest_state.has(ID):
			return "No quest after talking."
		for thing: int in 3:
			var reply: Dictionary = farm.side_read(ID, thing)
			var saved: Dictionary = farm.side_state.duplicate(true)
			if not reply.ok or reply != farm.side_read(ID, thing) or saved != farm.side_state or heard.size() != thing + 2:
				return "Repeated reading changed the book."
		if farm.side_state[ID].found != 7 or GameClock.elapsed_days != 0.25:
			return "Three free readings expected."
		var wrong: Dictionary = farm.side_answer(ID, 4.0)
		if wrong.ok or not wrong.line.contains("Add them.") or heard.size() != 5 or heard.back() != [4.0, 0.25]:
			return "The signal must see the written answer before the hour passes."
		if not farm.side_answer(ID, 6.0).ok or not farm.side_choose(ID, "pea").ok or heard.size() != 7:
			return "The answer or first choice failed."
		if absf(GameClock.elapsed_days - 0.25 - 1.0 / 24.0) > 1e-9 or farm.side_state[ID].wait_until != 1.0:
			return "Wrong cost or deadline."
		GameClock.elapsed_days = 0.99
		if not farm.side_choose(ID, "bean").ok or farm.side_state[ID].wait_until != 1.0:
			return "Could not change the choice on its first day."
		GameClock.elapsed_days = 1.0
		if farm.side_choose(ID, "pea").ok or farm.side_state[ID].pick != "bean" or heard.size() != 8:
			return "The choice changed the next day."
		return "" if farm.lab_xp == xp + 60 and farm.credits == cr and QuestEngine.is_done(farm, ID) else "Wrong payment.")

func test_free_guards() -> String:
	return _solo(func(farm: Farm) -> String:
		var heard: Array = []
		farm.side_changed.connect(func() -> void: heard.append(true))
		farm.walkers_node.out["away"] = []
		var replies: Array = [farm.side_step(ID, "talk", "away"), farm.side_step("other", "talk"),
			farm.side_step(ID, "bogus"), farm.side_answer(ID, 6.0), farm.side_step(ID, "open")]
		FarmCommands.guest = true
		replies.append(farm.side_step(ID, "talk"))
		FarmCommands.guest = false
		farm.local_player_id = farm.MANAGER_ID
		farm.walkers_node.out[farm.MANAGER_ID] = []
		replies.append(farm.side_step(ID, "talk", farm.MANAGER_ID))
		farm.local_player_id = HOST
		farm.robots[HOST] = {}
		replies.append(farm.side_step(ID, "talk"))
		farm.robots.clear()
		farm.walkers_node.out.clear()
		replies.append(farm.side_step(ID, "talk"))
		farm.walkers_node.out[HOST] = []
		if farm.side_state != SideCase.clean():
			return "A refused talk wrote a row."
		for pair: Array in [["read", -1], ["read", 10], ["read", 3], ["choose", "bogus"],
				["answer", NAN], ["answer", INF], ["answer", 1000001.0], ["answer", -1000001.0]]:
			farm.side_state[ID].stage = {"read": "read", "choose": "pick", "answer": "ask"}[pair[0]]
			replies.append(farm.call("side_" + pair[0], ID, pair[1]))
		if GameClock.elapsed_days != 0.25 or replies.any(func(r: Dictionary) -> bool: return r.ok or r.line == ""):
			return "A free refusal failed."
		GameClock.elapsed_days = 0.99
		for answer: float in [6.0, 4.0]:
			if farm.side_answer(ID, answer) != {"ok": false, "line": GameState.NO_TIME_TONIGHT}:
				return "The evening gave away the answer."
		var want: Dictionary = SideCase.clean()
		want[ID].stage = "ask"
		return "" if heard.is_empty() and farm.side_state == want and GameClock.elapsed_days == 0.99 else "Refusal had effects.")

func test_book_and_check_limits() -> String:
	return fixture(func() -> String:
		for day: float in [-1.0, 0.0, 500.0]:
			if SideCase.problem(SideCase.clean(), day) != "":
				return "Empty book refused."
		var limits: Dictionary = {"stage": "done", "found": 1023, "value": -1000000.0, "wait_until": 122.0, "by": "x".repeat(64)}
		if SideCase.problem({ID: limits}, 0.0) != "":
			return "Valid limits refused."
		for pair: Array in [["found", 1024], ["found", -1], ["found", true], ["found", 0.5], ["unknown", 1],
				["value", 1e300], ["value", -1000001.0], ["value", INF], ["value", NAN], ["value", 1],
				["wait_until", 123.0], ["wait_until", -0.1], ["by", "x".repeat(65)], ["by", false],
				["stage", "bad"], ["pick", "bean"], ["pick", "bad"]]:
			var row: Dictionary = {"stage": "ask"}
			row[pair[0]] = pair[1]
			if SideCase.problem({ID: row}, 0.0) == "":
				return "Accepted %s." % [pair]
		for book: Dictionary in [{"other": {}}, {ID: {"pick": "pea"}}, {ID: {"found": 1}}, {ID: false}]:
			if SideCase.problem(book, null) == "":
				return "Accepted %s." % book
		if SideCase.problem({ID: {"stage": "ask", "wait_until": 1e300}}, null) == "":
			return "A huge day loaded without a clock."
		if SideCase.problem({ID: {"stage": "ask", "wait_until": 123.0}}, null) != "":
			return "Assumed a clock."
		for bad: Dictionary in [{"quest": "x"}, {"is": []}, {"is": ["other"]}]:
			var quest: Dictionary = QUEST.duplicate(true)
			quest.steps[0].merge(bad, true)
			if QuestEngine.data_problem(quest) == "":
				return "Invalid check passed."
		return QuestEngine.data_problem(QUEST))

func test_saves() -> String:
	var held: Dictionary = SaveGame.snapshot()
	var result: String = fixture(func() -> String:
		var full: Dictionary = SideCase.clean()
		full[ID].merge({"stage": "done", "value": 6.0, "pick": "pea", "found": 7, "wait_until": 1.0, "by": HOST}, true)
		GameState.side_state = full
		var saved: Dictionary = SaveGame.snapshot().duplicate(true)
		var broken: Dictionary = saved.duplicate(true)
		broken.farm.side_state[ID].wait_until = broken.clock.elapsed_days + 123.0
		if SaveGame.restore(broken) == "" or GameState.side_state != full:
			return "A bad book loaded."
		for missing: String in ["", "by", ID, "side_state"]:
			var want: Dictionary = full.duplicate(true)
			if missing == "by":
				saved.farm.side_state[ID].erase("by")
				want[ID].by = ""
			elif missing == ID:
				saved.farm.side_state.erase(ID)
				want = SideCase.clean()
			elif missing == "side_state":
				saved.farm.erase(missing)
				want = SideCase.clean()
			GameState.side_state = SideCase.clean() if missing == "" else full
			var heard: Array = []
			var hear: Callable = func() -> void: heard.append(GameState.side_state.duplicate(true))
			GameState.side_changed.connect(hear)
			var why: String = SaveGame.restore(saved.duplicate(true))
			GameState.side_changed.disconnect(hear)
			if heard != [want] or why != "" or GameState.side_state != want or SaveGame.snapshot().farm.side_state != want:
				return "Load missing '%s' failed. %s" % [missing, why]
		var parsed: Dictionary = JSON.parse_string(JSON.stringify(full))
		if SideCase.problem(parsed, 0.0) != "" or SideCase.filled(parsed) != full or not SideCase.filled(parsed)[ID].found is int:
			return "JSON round trip failed."
		return "")
	var restored: String = SaveGame.restore(held)
	return result + restored

func test_command_types() -> String:
	for task: Array in [[&"side_step", "talk"], [&"side_read", 0], [&"side_answer", 6.0], [&"side_choose", "pea"]]:
		if FarmCommands.problem(task[0], [ID, task[1]]) != "" or task[0] not in CoopWalkers.ON_FOOT:
			return "Missing command."
		for bad: Variant in [[], {}, true]:
			if FarmCommands.problem(task[0], [ID, bad]) == "":
				return "Accepted a bad argument."
	return ""

func test_both_pea_choices_still_load() -> String:
	for pick: String in ["some", "all"]:
		var why: String = SideCase.problem({"geralds_thirty": {"stage": "sown", "pick": pick}}, null)
		if why != "":
			return why
	return ""


func test_tune_stages_survive_the_book() -> String:
	for stage: String in ["heard", "apart", "one", "two", "three", "played"]:
		var why: String = SideCase.problem({"nana_says_its_in_tune": {"stage": stage, "found": 143}}, null)
		if why != "":
			return why
	return ""

func test_frostline_saved_stages() -> String:
	var rule: SideRules = SideCase.rules("the_frostline_clock")
	if rule == null or rule.stages() != ["asked", "read", "trip", "offset", "set", "ahead", "heard", "pair"]:
		return "The Frostline clock needs all five stages and three endings."
	return ""

func test_flag_rope_stages() -> String:
	if SideCase.rules("a_hands_width").stages() != ["asked", "hung", "why", "worked", "tied"]:
		return "Wrong flag rope stages."
	return ""

func test_no_real_quests() -> String:
	if SideCase.rules("soup_for_a_spider") == null or SideCase.problem({"soup_for_a_spider": {"stage": "asked"}}, null) != "":
		return "Missing soup rules or first stage."
	if SideCase.rules("the_honest_dipstick").stages() != ["asked", "looked", "caught", "marked", "known", "given"]:
		return "Wrong dipstick stages."
	var before: Dictionary = GameState.quest_state.duplicate(true)
	var book: Dictionary = GameState.side_state.duplicate(true)
	GameState.side_quests()
	for id: String in SideCase.KEYS:
		if SideCase.problem({id: {"stage": "ask"}}, null) == "" or GameState.side_step(id, "talk").ok \
				or GameState.side_read(id, 0).ok or GameState.side_answer(id, 6.0).ok or GameState.side_choose(id, "pea").ok:
			return "Unexpected rules for " + id
	return "" if GameState.quest_state == before and GameState.side_state == book else "The real log changed."

func test_survey_book() -> String:
	for pick: String in ["worse", "four"]:
		if SideCase.problem({"nine_out_of_ten": {"stage": "chosen", "pick": pick}}, null) != "" \
				or SideCase.problem({"nine_out_of_ten": {"stage": "seen", "pick": pick}}, null) == "":
			return "Wrong poster validation for " + pick
	return ""

func test_rules_without_their_own_check_refuse() -> String:
	var bare := SideRules.new()
	for act: Array in [["step", "talk"], ["read", 0], ["answer", 6.0], ["choose", "pea"]]:
		if bare.place_problem(null, "", "ask", act[0], act[1]) != SideCase.words("refused") or SideCase.words("refused") == "":
			return "A quest without its own check lets '%s' through." % act[0]
	return ""


func test_the_hotel_books_have_no_permanent_choice() -> String:
	for id: String in [PenhallowDoubleNine.ID, PenhallowWindowJam.ID, UpshawStoolMark.ID]:
		var rule := SideCase.rules(id) as UpshawJob
		if rule == null or rule.id != id:
			return "No hotel job for " + id
		for stage: String in rule.stages():
			if SideCase.problem({id: {"stage": stage, "pick": "jam"}}, null) == "":
				return "Bad choice at %s/%s." % [id, stage]
	return ""


func test_pims_map_book() -> String:
	for pick: String in PimMapQuest.PICKS:
		var why := SideCase.problem({PimMapQuest.ID: {"stage": "named", "pick": pick}}, null)
		if why != "":
			return why
	return "" if SideCase.problem({PimMapQuest.ID: {"stage": "asked", "pick": "rock"}}, null) != "" else "Early note."


func test_glow_saved_stages() -> String:
	var rule := SideCase.rules("thousand_year_glow")
	if rule == null or rule.stages() != ["asked", "read", "clean", "halved", "lasts", "boxed"]:
		return "Missing path lamp stages."
	return ""


func test_geralds_name_tag() -> String:
	var rule := SideCase.rules("gerald_underground")
	if rule == null or rule.stages() != ["asked", "weighed", "percent", "why", "watered", "named"]:
		return "Missing seedling stages."
	for pick: String in ["geraldine", "second", "other"]:
		if pick not in rule.picks("named") or pick in rule.picks("why"):
			return "Wrong stage for " + pick
	return ""


func test_swing_stages() -> String:
	if SideCase.rules("sorry_bolt").stages() != ["asked", "loose", "hung", "why", "worked", "tight"]:
		return "Wrong swing stages."
	return ""


func test_winter_stages() -> String:
	var rule := SideCase.rules("which_winter")
	if rule == null or rule.stages() != ["asked", "counted", "checked", "why", "dated", "opened"]:
		return "Wrong winter stages."
	return ""


func test_warmer_saved_stages() -> String:
	var rule := SideCase.rules("warm_for_six_hours")
	if rule == null or rule.stages() != ["asked", "ran", "hours", "why", "moved", "boxed"]:
		return "Missing hand warmer stages."
	return ""


func test_ice_map_book() -> String:
	var rule := SideCase.rules("how_thick_is_the_ice")
	if rule == null or rule.stages() != ["asked", "tapped", "speed", "thick", "why", "mapped"]:
		return "Missing ice map stages."
	for pick: String in ["ice", "fish", "robot"]:
		if SideCase.problem({IceEchoQuest.ID: {"stage": "mapped", "pick": pick}}, null) != "" \
				or SideCase.problem({IceEchoQuest.ID: {"stage": "thick", "pick": pick}}, null) == "":
			return "Check the timing of " + pick
	return ""


func test_plant_lamp_book() -> String:
	var rule := SideCase.rules("a_lamp_for_one_pea")
	if rule == null or rule.stages() != ["asked", "pots", "seen", "leaf", "why", "hours", "lit"]:
		return "Missing plant lamp stage."
	for pick: String in ["dot", "clover", "sunday"]:
		if SideCase.problem({PeaLampQuest.ID: {"stage": "lit", "pick": pick}}, null) != "":
			return "Lost the name " + pick
	return ""


func test_speeding_stages() -> String:
	var rule := SideCase.rules("nana_was_not_speeding")
	if rule == null or rule.stages() != ["asked", "read", "rolled", "turn", "speed", "cleared"]:
		return "Wrong stages for Nana's ticket."
	return "" if rule.picks("speed") == ["dial", "card", "frame"] else "Missing ticket choices."


func test_tank_stages() -> String:
	var rule := SideCase.rules("the_tank_that_wasnt_leaking")
	if rule == null or rule.stages() != ["asked", "dry", "dipped", "mean", "why", "jacked", "chosen"]:
		return "Missing tank stages."
	return ""


func test_bed_114_stages() -> String:
	var rule := SideCase.rules("thank_you_bed_114")
	if rule == null or rule.stages() != ["asked", "bells", "beans", "count", "told", "chosen"]:
		return "Missing bed 114 stages."
	return "" if rule.picks("chosen") == ["sheets", "all", "whose"] and rule.picks("count") == [] else "Wrong cards."


func test_beanbag_stages() -> String:
	var rule := SideCase.rules("nearest_the_peg")
	if rule == null or rule.stages() != ["asked", "taped", "depends", "told", "chosen"]:
		return "Missing beanbag stages."
	return "" if rule.picks("chosen") == ["edge", "middle"] and rule.picks("taped") == [] else "Wrong rules."


func test_cloud_stages() -> String:
	var rule := SideCase.rules("posy_waved_at_a_cloud")
	if rule == null or rule.stages() != ["asked", "fits", "half", "told", "chosen"]:
		return "Missing distance stick stages."
	return "" if rule.picks("chosen") == ["keep", "trade", "invite"] and rule.picks("half") == [] else "Wrong answers for Bram."


func test_blanket_stages() -> String:
	var rule := SideCase.rules("room_for_everyone")
	if rule == null or rule.stages() != ["asked", "leans", "square", "sewed", "told", "chosen"]:
		return "Missing supper blanket stages."
	return "" if rule.picks("chosen") == ["names", "thanks", "seat"] and rule.picks("sewed") == [] else "Wrong thanks for the steward."


func test_field_day_stages() -> String:
	for quest: Array in [["who_pulls_harder", ["asked", "guess", "post", "teams", "told", "chosen"], ["bell", "mitten", "pompom"]],
			["nobody_slides", ["asked", "seats", "ride", "snail", "told", "chosen"], ["cushions", "sheets", "straw"]],
			["how_far_the_snail_went", ["asked", "speed", "end", "told", "chosen"], ["comet", "mabel", "express"]],
			["catch_the_stick", ["asked", "marks", "told", "chosen"], ["snail", "steward", "hands"]]]:
		var rule := SideCase.rules(quest[0])
		if rule == null or rule.stages() != quest[1]:
			return "Missing stages of " + quest[0]
		if rule.picks("told") != quest[2] or rule.picks("chosen") != quest[2] or rule.picks("asked") != []:
			return "Wrong picks of " + quest[0]
	return ""


func test_green_hats_book() -> String:
	var rule := SideCase.rules("green_hats")
	if rule == null or rule.stages() != ["lamp", "day", "both", "sorted", "given"]:
		return "Missing green hat stages."
	return "" if rule.picks("sorted") == ["day", "lamp", "both"] and rule.picks("both") == [] else "Wrong cards."


func test_eleven_hooks_book() -> String:
	var rule := SideCase.rules("eleven_hooks")
	if rule == null or rule.stages() != ["asked", "slid", "hose", "middle", "level", "hung"]:
		return "Missing coat hook stages."
	return "" if rule.picks("level") == ["names", "rocks", "animals"] and rule.picks("middle") == [] else "Wrong cards."


func test_silver_bowl_book() -> String:
	var rule := SideCase.rules("the_soup_is_never_hot")
	if rule == null or rule.stages() != ["asked", "pointed", "taped", "dipped", "why", "off", "served"]:
		return "Missing soup stages."
	for pick: String in ["sorry", "more", "note"]:
		if pick not in rule.picks("served") or pick in rule.picks("why"):
			return "Wrong stage for " + pick
	return ""


func test_ruler_book() -> String:
	var rule := SideCase.rules("wendells_ruler")
	if rule == null or rule.stages() != ["asked", "looked", "worn", "counted", "sum", "height", "kept"]:
		return "Missing birthday ruler stages."
	for pick: String in ["ten", "hang", "give"]:
		if pick not in rule.picks("height") or pick not in rule.picks("kept") or pick in rule.picks("sum"):
			return "Wrong stage for " + pick
	return ""


func test_twenty_bricks_book() -> String:
	var rule := SideCase.rules("twenty_bricks")
	if rule == null or rule.stages() != ["asked", "predicted", "laid", "worst", "likely", "kept"]:
		return "Missing stages for the row of bricks."
	for pick: String in ["mixed", "longest", "trim"]:
		if pick not in rule.picks("likely") or pick not in rule.picks("kept") or pick in rule.picks("worst"):
			return "Wrong stage for " + pick
	return ""


func test_the_books_of_nearly() -> String:
	var wanted: Dictionary[String, Array] = {
		SunshineQuest.ID: [["ten", "turn", "why", "where", "lit"], ["bench", "garden", "window"]],
		TrolleyQuest.ID: [["plate", "load", "sign", "rolling"], ["bell", "flag", "tin"]],
		TeacupsQuest.ID: [["sweep", "night", "why", "hang", "quiet"], ["chimes", "ribbons", "fish"]],
		NightVisitorQuest.ID: [["tape", "width", "find", "door", "job", "met"], ["lamp", "duster", "napkins"]],
	}
	for id: String in wanted:
		var rule := SideCase.rules(id)
		var stages: Array = wanted[id][0]
		if rule == null or rule.stages() != stages:
			return "Missing stages for " + id
		for n: int in stages.size():
			if rule.picks(stages[n]) != (wanted[id][1] if n >= stages.size() - 2 else []):
				return "Wrong choices at %s/%s" % [id, stages[n]]
	return ""


func test_dados_picture_wall_book() -> String:
	var rule := SideCase.rules("dados_picture_wall")
	if rule == null or rule.stages() != ["asked", "trying", "count", "more", "why", "choice", "kept"]:
		return "Missing stages for the picture wall."
	for pick: String in ["sort", "old", "fix"]:
		if pick not in rule.picks("choice") or pick not in rule.picks("kept") or pick in rule.picks("why"):
			return "Wrong stage for " + pick
	return ""


## A fresh, solo farm with one of the lake jobs ready to be offered.
static func lake_solo(prepare: Callable, at: Vector2, body: Callable) -> String:
	var held: Array = [FarmCommands.guest, GameClock.elapsed_days, GameClock.morning_waits]
	FarmCommands.guest = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 10.0)
	GameClock.morning_waits = false
	var farm := Farm.new()
	farm._set_up_farm(1297)
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.walkers_node.out[HOST] = [at.x, 0.0, at.y, 0.0, 0.0]
	prepare.call(farm)
	farm.side_quests()
	var result: String = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	FarmCommands.guest = held[0]
	GameClock.elapsed_days = held[1]
	GameClock.morning_waits = held[2]
	return result


static func lake_reload(farm: Farm, id: String, resume: Callable) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var restored := Farm.new()
	restored.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	var why := restored.farm_from_dict(saved.duplicate(true))
	if why == "" and restored.side_state[id] != farm.side_state[id]:
		why = "The saved job lost its work."
	if why == "":
		restored.walkers_node.out = farm.walkers_node.out.duplicate(true)
		why = resume.call(restored)
	restored.walkers_node.free()
	restored.free()
	if why != "":
		return why
	saved.side_state.erase(id)
	saved.quest_state.erase(id)
	var old := Farm.new()
	why = old.farm_from_dict(saved)
	if why == "" and old.side_state[id] != SideCase.EMPTY:
		why = "An old farm did not start with an empty job."
	old.free()
	return why
