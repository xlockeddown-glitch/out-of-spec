extends RefCounted
## Forty-Eight Beds (slice 423): the count, the two plans, the night, the letters, saves, guests
## and the words.

const Quiet: GDScript = preload("res://tests/test_quiet_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const HEAR: Array[String] = ["hear_philippa", "hear_bertram", "hear_hush"]
const NIGHT: Array[String] = ["ready", "next", "next", "next", "next", "next"]
var _quiet: RefCounted = Quiet.new()


## A farm whose bell is set, with `who` inside and the last quest accepted.
func _called(farm: Node, walkers: Node, who: String = HOST) -> void:
	_quiet._invited(farm, walkers, who)
	farm.quiet_state = { "step": 13, "met": true, "fed": true, "letters": true, "asks": 2, "watch": true, "m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000 }
	for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
		farm.quest_state[quest] = _quiet._entry([], 9)
	farm.quest_state[BedsCase.QUEST] = _quiet._entry([], -1)


## The whole quest with `plan`, in order.
func _all(plan: String) -> Array:
	return ["beds", "places"] + HEAR + ["plan_" + plan] + NIGHT + ["hand_out"]


func _one(farm: Node, job: String) -> Dictionary:
	return farm.quiet_answer(job, 34) if job == "places" else farm.quiet_step(job)


func _do(farm: Node, jobs: Array) -> String:
	for job: String in jobs:
		var answer: Dictionary = _one(farm, job)
		if not answer.ok or answer.line == "":
			return "%s was refused: %s" % [job, answer]
	return ""


func _with_farm(body: Callable) -> String:
	return _quiet._first._with_farm(body)


# --- The sums -----------------------------------------------------------------

func test_the_air_keeps_34_people_or_45() -> String:
	# By hand: 500 x 1750e-6 x 1.8 x 24 = 37.8 kg, and 660 x 1750e-6 x 1.8 x 24 = 49.896 kg.
	if [BedsCase.removal(500.0), BedsCase.doubt(500.0), BedsCase.promise(500.0)] != [38, 4, 34]:
		return "500 m³/h takes out (38 ± 4) kg and keeps 34."
	return "" if [BedsCase.removal(660.0), BedsCase.doubt(660.0), BedsCase.promise(660.0)] == [50, 5, 45] else "660 m³/h takes out (50 ± 5) kg and keeps 45."


## Both plans have room for everybody by the low end, which is what the plans promise.
func test_both_plans_fit_everybody() -> String:
	var people: int = roundi(QuietCase.num("PLATES"))
	var stay: int = people - roundi(BedsCase.num("AWAY"))
	if people != 41 or stay != 30 or people <= BedsCase.promise(BedsCase.num("FLOW")):
		return "41 people are too many for the shelter as it is."
	for case: Array in [["one", people], ["two", stay]]:
		var room: int = BedsCase.room_for({ BedsCase.KEY: { "plan": case[0], "night": 1 } })
		if case[1] > room:
			return "Plan %s has room for %d, not for %d." % [case[0], room, case[1]]
		if not BedsCase.line("plan_text/" + case[0]).contains(str(room)):
			return "Plan %s should say its room, %d." % [case[0], room]
	return ""


func test_each_answer_gets_its_hint_and_costs_an_hour() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var why: String = _do(farm, ["beds"])
		for case: Array in [[48, "places_beds"], [38, "places_middle"], [42, "places_good_day"], [43, "places_most"], [99, "places_most"], [32, "places_few"], [0, "places_few"]]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
			var from: float = GameClock.elapsed_days
			var card: Dictionary = farm.quiet_state[BedsCase.KEY].duplicate()
			var answer: Dictionary = farm.quiet_answer("places", case[0])
			if why != "" or answer.ok or answer.line != BedsCase.line(case[1]) or answer.line == "" or answer.get("sound", "") != "bad":
				return "%d should say '%s': %s %s" % [case[0], case[1], why, answer]
			if absf((GameClock.elapsed_days - from) * GameClock.HOURS_PER_DAY - 1.0) > 0.001 or farm.quiet_state[BedsCase.KEY] != card:
				return "A wrong answer takes 1 h and changes nothing else."
		for value: int in 100:
			if (BedsCase.hint(value) == "") != (value in [33, 34]):
				return "%d is judged wrongly: '%s'" % [value, BedsCase.hint(value)]
		var right: Dictionary = farm.quiet_answer("places", 34)
		return "" if right.ok and farm.quiet_state[BedsCase.KEY].places == 34 and farm.beds_stage == "placed" else "34 should do: %s" % right
	)


# --- The steps ----------------------------------------------------------------

func test_steps_out_of_turn_change_nothing() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		farm.quest_state.erase(BedsCase.QUEST)
		if farm.beds_stage != "" or farm.quiet_step("beds").ok or farm.quiet_answer("places", 34).ok:
			return "The count waits for the quest."
		for plan: String in BedsCase.PLANS:
			_called(farm, walkers)
			var order: Array = _all(plan)
			for done: int in order.size() + 1:
				for job: String in BedsCase.JOBS.keys() + ["places"]:
					var now: String = farm.beds_stage
					if job == "places" and now == "counted" or BedsCase.JOBS.get(job, "") == now and job not in order.slice(0, done if now == "placed" else 0):
						continue
					var before: Dictionary = farm.quiet_state.duplicate(true)
					var from: float = GameClock.elapsed_days
					var answer: Dictionary = _one(farm, job)
					if answer.ok or answer.line == "" or farm.quiet_state != before or GameClock.elapsed_days != from:
						return "%s after %d steps should do nothing: %s" % [job, done, answer]
				if done < order.size():
					var why: String = _do(farm, [order[done]])
					if why != "":
						return why
			if farm.beds_stage != "settled" or farm.beds_plan != plan:
				return "Plan %s should be over: %s" % [plan, farm.quiet_state]
		return ""
	)


## Every station has its words at every stage, the way on is offered, and no gap is left open.
func test_no_stage_is_a_dead_end() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		for plan: String in BedsCase.PLANS:
			_called(farm, walkers)
			var order: Array = _all(plan)
			for done: int in order.size() + 1:
				var offered: Array = ["places"] if farm.beds_stage == "counted" else []
				for station: String in QuietHouse.CELLS:
					for day: int in 5:
						var page: Dictionary = QuietCase.page(farm, station, day)
						offered.append_array(page.jobs)
						if page.said == "" or _open_gap(page.said):
							return "After %d steps the %s says '%s'." % [done, station, page.said]
				var next: Array = [order[done]] if done < order.size() else ["ask"]
				if next[0] not in offered:
					return "After %d steps nobody offers '%s': %s" % [done, next[0], offered]
				if done < order.size():
					var why: String = _do(farm, next)
					if why != "":
						return why
		# The eleven go to B Shift's tunnel, or to the rock room if that wasn't open when the farm chose.
		if BedsCase.plan_text(farm, "two").contains(BedsCase.line("where_rock")) == BedsCase._tunnel_open(farm):
			return "The plan should say where the eleven go."
		var card: Dictionary = farm.quiet_state[BedsCase.KEY]
		for b_shift: bool in [false, true]:
			card.b_shift = b_shift
			var told: bool = false
			for night: int in range(1, BedsCase.SCENES + 1):
				card.night = night
				told = told or BedsCase.scene_text(farm.quiet_state).contains(BedsCase.line("away_b_shift" if b_shift else "away_rock"))
			if not told:
				return "The night should say how the eleven are."
		return ""
	)


func _open_gap(said: String) -> bool:
	return ["%s", "{", "}", "[", "PLACEHOLDER"].any(func(part: String) -> bool: return said.contains(part))


## The night waits for ever, and going from scene to scene needs no waiting.
func test_the_night_waits_and_moves_one_scene_a_press() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var why: String = _do(farm, _all("two").slice(0, 7))
		var held: Dictionary = farm.quiet_state.duplicate(true)
		var from: float = GameClock.elapsed_days
		# Everybody goes home and three days pass.
		walkers.leave_area(HOST)
		GameClock.elapsed_days += 3.0
		farm.update_quests_on_load()
		if why != "" or farm.quiet_state != held or not BedsCase.is_night(farm.quiet_state):
			return "The night waits for the players: " + why
		walkers.enter_area(HOST, QuietHouse.ID)
		from = GameClock.elapsed_days
		for night: int in range(2, BedsCase.SCENES + 2):
			why = _do(farm, ["next"]) if why == "" else why
			if why != "" or farm.quiet_state[BedsCase.KEY].night != night:
				return "One press is one scene: %s %s" % [why, farm.quiet_state[BedsCase.KEY].night]
		return "" if farm.beds_stage == "morning" and GameClock.elapsed_days == from else "The scenes should lead to the morning at once."
	)


# --- What it leaves -----------------------------------------------------------

## The board and Hush give the same numbers, each with its own decimals, before and after both endings.
func test_the_board_and_hush_give_each_endings_numbers() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		# With the no-break spaces of the data before each unit.
		var full: Array = ["CO₂ in the air: 0.24 %", "Warmth: 21.37 °C", "Radiation today: 0.21 mSv"]
		var plain: Array = ["CO₂ in the air: 0.18 %", "Warmth: 14 °C", "Radiation today: 0.21 mSv"]
		for case: Array in [["", full], ["one", plain], ["two", full]]:
			_called(farm, walkers)
			if case[0] != "":
				var why: String = _do(farm, _all(case[0]))
				if why != "":
					return why
			var shown: PackedStringArray = QuietCase.board_text(farm.quiet_state).split("\n")
			if Array(shown.slice(1, 4)) != case[1] or shown.size() != 5:
				return "Board after '%s': %s" % [case[0], shown]
			var how: String = BedsCase.line("ask_" + case[0]) if case[0] != "" else QuietCase.line("did_ask_twice")
			var said: Dictionary = farm.quiet_step("ask")
			if said.line != how % " ".join(case[1]):
				return "Hush after '%s': %s" % [case[0], said.line]
		return ""
	)


func test_the_endings_differ_and_pay_the_same() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		var def: Dictionary = _quiet._def(BedsCase.QUEST)
		if def.is_empty() or def.gates != { "quest_done": QuietCase.METER_QUEST } or def.rewards.credits != 0:
			return "It waits for the meter and pays no credits."
		var pay: Array = []
		for case: Array in [["one", "hush_first_card", "alarm_bell"], ["two", "alarm_bell", "hush_first_card"]]:
			_called(farm, walkers)
			farm.quest_points = {}
			var before: Array = [farm.credits, farm.lab_xp]
			var ticks: Array = []
			for job: String in _all(case[0]):
				var why: String = _do(farm, [job])
				if why != "":
					return why
				ticks.append((farm.quest_state[BedsCase.QUEST].steps_done as Array).size())
			if ticks != [1, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 4, 5]:
				return "The steps tick off in order: %s" % [ticks]
			farm.claim_quests()
			farm.update_quests_on_load()
			pay.append([farm.credits - before[0], farm.lab_xp - before[1], (farm.quest_points.get(HOST, {}) as Dictionary).get(BedsCase.QUEST, 0)])
			if farm.quest_state[BedsCase.QUEST].done < 0 or case[1] not in QuestEngine.keepsakes_of(farm, HOST) or case[2] in QuestEngine.keepsakes_of(farm, HOST):
				return "Plan %s should end with '%s'." % [case[0], case[1]]
		return "" if pay[0] == pay[1] and pay[0][0] == 0 else "Both endings pay the same: %s" % [pay]
	)


## The letters are one number, and the lines are right after they are handed out.
func test_the_letters_come_from_one_place() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		if QuietCase.letters() != 212:
			return "There are 212 letters, not %s." % QuietCase.letters()
		for file: String in ["quiet_house", "beds"]:
			var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
			table.erase("_note")
			table.erase("model")
			for number: String in ["212", "116", "96 "]:
				if JSON.stringify(table).contains(number):
					return "data/%s.json has '%s' written into a line." % [file, number]
		var before: String = QuietCase.board_text(farm.quiet_state)
		var why: String = _do(farm, _all("two"))
		var after: String = QuietCase.board_text(farm.quiet_state)
		if why != "" or not before.contains("212") or not after.contains("212") or before.get_slice("Post:", 1) == after.get_slice("Post:", 1):
			return "The board should say the letters are out: %s / %s" % [before, after]
		for station: String in QuietHouse.CELLS:
			for day: int in 5:
				var said: String = QuietCase.page(farm, station, day).said
				if said.contains("not delivered") or said.contains("in date order"):
					return "The %s still talks as if the letters were waiting: %s" % [station, said]
		return ""
	)


# --- Saves and guests ---------------------------------------------------------

func test_saves_keep_it_and_refuse_nonsense() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var no_card: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		no_card.quest_state.erase(BedsCase.QUEST)
		no_card.quests_known.erase(BedsCase.QUEST)
		for job: String in _all("one"):
			var why: String = _do(farm, [job])
			var half: Dictionary = farm.quiet_state.duplicate(true)
			var stage: String = farm.beds_stage
			if why == "":
				why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			if why != "" or farm.quiet_state != half or farm.beds_stage != stage:
				return "After %s it should all come back: %s" % [job, why]
			walkers.enter_area(HOST, QuietHouse.ID)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var card: Dictionary = saved.quiet_state[BedsCase.KEY]
		var bad_cards: Array = [4, null, {}, card.merged({ "extra": 1 })]
		for change: Dictionary in [{ "places": 0 }, { "places": -1 }, { "places": 34.0 }, { "places": QuietCase.MOST + 1 }, { "philippa": false }, { "hush": 1 }, { "plan": "" }, { "plan": "three" }, { "plan": 1 },
				{ "night": 0 }, { "night": 5 }, { "night": 7 }, { "night": -1 }, { "night": 6.0 }, { "given": 1 }, { "b_shift": 0 }]:
			bad_cards.append(card.merged(change, true))
		for bad: Variant in bad_cards:
			var data: Dictionary = saved.duplicate(true)
			data.quiet_state[BedsCase.KEY] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad card: %s" % [bad]
		var early: Dictionary = saved.duplicate(true)
		early.quiet_state.alarm = 0
		if farm.farm_from_dict(early) == "":
			return "The count can't come before the bell."
		var why: String = farm.farm_from_dict(no_card)
		return "" if why == "" and not farm.quiet_state.has(BedsCase.KEY) and farm.beds_plan == "" else "A save from before this quest should load: " + why
	)


## A guest plays all of it, the plan is taken once, and the answer isn't told before it is found.
func test_a_guest_does_every_step() -> String:
	return _with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_called(farm, walkers, who)
		var said: Array[String] = []
		for job: String in _all("one"):
			var step: int = farm.quiet_state.step
			var asks: bool = job == "places"
			var action: StringName = &"quiet_answer" if asks else &"quiet_step"
			var args: Array = [job, 34, step] if asks else [job, step]
			for station: String in QuietHouse.CELLS:
				said.append(QuietCase.page(farm, station, 0).said)
			if asks:
				for wrong: int in [48, 38, 41, 43, 20]:
					said.append(BedsCase.hint(wrong))
				for number: String in ["34", "33", "37.8", "45"]:
					if _quiet._has_number(said, number):
						return "%s was told before anybody worked it out." % number
			var answer: Dictionary = _quiet._first._commands.execute(who, action, args)
			if not answer.ok or not CoopSession.is_plain([answer]) or not QuietUI.SOUNDS.has(answer.sound):
				return "Bad reply to %s: %s" % [args, answer]
			if _quiet._first._commands.execute(who, action, args).ok or farm.quiet_state.step != step + 1:
				return "A double send should do nothing twice: %s" % job
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem") or got.data.farm.quiet_state != farm.quiet_state:
				return "A guest should see the same house after %s." % job
		return "" if farm.beds_stage == "settled" else "The guest should have finished it."
	)


# --- The words ----------------------------------------------------------------

func test_every_line_is_there() -> String:
	var keys: Array = ["did_beds", "did_ready", "did_next", "did_morning", "did_hand_out", "places_right", "ui_armed", "ui_sure", "ui_night", "ui_places", "ui_places_ask", "ui_places_send",
		"sign_places_small", "sign_post_small_done", "sign_card", "sign_kitchen", "station_night", "where_b_shift", "where_rock", "away_b_shift", "away_rock"]
	for plan: String in BedsCase.PLANS:
		for key: String in ["plan_title/%s", "ui_plan/%s", "did_plan_%s", "board_head_%s", "sign_wall_%s", "sign_door_small_%s"]:
			keys.append(key % plan)
		if BedsCase.line("ask_" + plan).count("%s") != 1:
			return "ask_%s needs one gap for Hush's numbers." % plan
		if (DataManager.get_value(&"beds", "night_" + plan, []) as Array).size() != BedsCase.SCENES:
			return "Plan %s needs %d scenes." % [plan, BedsCase.SCENES]
		if str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/%s_done_%s" % [BedsCase.QUEST, plan], "")) == "":
			return "Odalys says nothing about plan %s." % plan
	for job: String in BedsCase.JOBS:
		if not job.begins_with("plan_"):
			keys.append("ui_job/" + job)
	for who: String in BedsCase.HEARD:
		keys.append("did_hear_" + who)
	for key: String in keys:
		var text: String = BedsCase.line(key).replace("{n}", "")
		if text == "" or _open_gap(text):
			return "data/beds.json has a bad '%s': '%s'" % [key, text]
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beds.json"))
	table.erase("_note")
	var words: String = JSON.stringify(table).to_lower()
	for banned: String in ["in tolerance", "sticker", "subscribe", " cr ", "upgrade", "your meter", "your instrument", "dies", "died", "dead"]:
		if words.contains(banned):
			return "The words should not say '%s'." % banned
	return ""
