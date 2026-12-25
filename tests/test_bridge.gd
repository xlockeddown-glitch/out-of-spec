extends RefCounted
## The Bridge That Doesn't Fit and Whose Meter? (slice 421): the steps, the sums, every wrong
## answer, the choice and its day, saves, guests, the quests, the keepsakes and the words.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GREETED: Dictionary = { "step": 5, "boots": true, "met": true, "read": true, "said": "who", "day": 1 }
const TABLE: Array[String] = ["look", "gap", "gap", "gap", "match", "temps"]
var _first: First = First.new()


func _entry() -> Dictionary:
	return { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }


## A farm Odalys has called about the beam, with `who` on foot at the table.
func _called(farm: Node, walkers: Node, who: String = HOST) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	farm.sticks_state = GREETED.duplicate()
	farm.groundfall_state = {}
	farm.quest_state[BridgeCase.QUEST] = _entry()
	farm.quest_state.erase(BridgeCase.CHOICE_QUEST)
	_at(farm, walkers, who)


func _at(farm: Node, walkers: Node, who: String = HOST) -> void:
	var at: Vector2 = BridgeCase.spot(farm)
	walkers.stand(who, Vector3(at.x, 0, at.y))


func _do(farm: Node, walkers: Node, jobs: Array) -> String:
	for job: String in jobs:
		_at(farm, walkers)
		var answer: Dictionary = farm.bridge_step(job)
		if not answer.ok or answer.line == "" or str(answer.line).contains("%s") or str(answer.line).contains("{"):
			return "%s was refused or says something odd: %s" % [job, answer]
		if not BridgeUI.SOUNDS.has(answer.sound):
			return "%s has no sound." % job
	return ""


## As far as `stage`, by the host.
func _to(farm: Node, walkers: Node, stage: String) -> String:
	_called(farm, walkers)
	if stage == "called":
		return ""
	var why: String = _do(farm, walkers, ["look"] if stage == "misfit" else TABLE)
	if why != "" or stage in ["misfit", "measured"]:
		return why
	if not farm.bridge_answer("cause", "temperature").ok:
		return "The cold is the cause."
	if stage == "caused":
		return ""
	if not farm.bridge_answer("span", "", 24000).ok:
		return "24.000 m fits."
	farm.quest_state[BridgeCase.CHOICE_QUEST] = _entry()
	_at(farm, walkers)
	return "" if stage == "bridged" else _do(farm, walkers, ["hear_b", "hear_s"])


# --- The sums -----------------------------------------------------------------

func test_the_numbers_by_hand() -> String:
	# 24.033 m x 23e-6 x 60 = 33.17 mm; 24 m x 12e-6 x 60 = 17.28 mm for steel.
	for case: Array in [[BridgeCase.corrected_mm(), 23999.83], [BridgeCase.wrong_way_mm(), 24066.17], [BridgeCase.steel_mm(), 17.28],
			[BridgeCase.miss_mm(), 33.0], [BridgeCase.spread_mm(), 2.0]]:
		if absf(case[0] - case[1]) > 0.01:
			return "%.3f should be %.3f." % case
	if BridgeCase.meters(24033) != "24.033\u00a0m" or not BridgeCase.fits(BridgeCase.corrected_mm()):
		return "The correction should land on the pins, written in meters: %s" % BridgeCase.meters(24033)
	return "" if not BridgeCase.fits(BridgeCase.wrong_way_mm()) and not BridgeCase.fits(BridgeCase.read_mm()) else "The wrong ways must not fit."


# --- The table ----------------------------------------------------------------

func test_the_table_goes_in_any_order() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for order: Array in [["gap", "gap", "gap", "match", "temps"], ["temps", "match", "gap", "gap", "gap"], ["gap", "match", "gap", "temps", "gap"]]:
			_called(farm, walkers)
			var days: float = GameClock.elapsed_days
			if farm.bridge_stage != "called":
				return "After the call there is a beam to look at."
			var why: String = _do(farm, walkers, ["look"])
			for i: int in order.size():
				if why == "" and farm.bridge_stage != "misfit":
					why = "The table isn't finished after %d of %s." % [i, order]
				if why == "" and farm.bridge_answer("cause", "temperature").line != BridgeCase.line("table_first"):
					why = "The cause needs the whole table."
				if why == "":
					why = _do(farm, walkers, [order[i]])
				if why == "" and order.slice(0, i + 1).count(order[i]) == (3 if order[i] == "gap" else 1) and farm.bridge_step(order[i]).ok:
					why = "%s is done." % order[i]
			if why == "" and (farm.bridge_stage != "measured" or GameClock.elapsed_days != days):
				why = "The table is done and took no time: %s" % farm.bridge_stage
			if why != "":
				return why
		return ""
	)


func test_steps_out_of_turn_change_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		farm.quest_state.erase(BridgeCase.QUEST)
		if farm.bridge_stage != "" or farm.bridge_step("look").line != BridgeCase.line("not_yet"):
			return "There is no beam before Odalys calls."
		_called(farm, walkers)
		for case: Array in [["gap", "look_first"], ["sign", "look_first"], ["sing", "bad_job"], ["hear_b", "look_first"]]:
			var answer: Dictionary = farm.bridge_step(case[0])
			if answer.ok or answer.line != BridgeCase.line(case[1]) or farm.sticks_state.has("bridge"):
				return "%s should answer '%s': %s" % [case[0], case[1], answer]
		if farm.bridge_answer("span", "", 24000).line != BridgeCase.line("look_first") or farm.bridge_choose("bar").line != BridgeCase.line("bridge_first"):
			return "Nothing can be cut or chosen yet."
		walkers.stand(HOST, Vector3.ZERO)
		if farm.bridge_step("look").line != BridgeCase.line("too_far"):
			return "The table is out of reach from the farm."
		walkers.out.erase(HOST)
		if farm.bridge_step("look").line != BridgeCase.line("on_foot"):
			return "This is done on foot."
		for who: String in [farm.MANAGER_ID, "player_9"]:
			walkers.stand(who, Vector3(BridgeCase.TABLE_AT.x, 0, BridgeCase.TABLE_AT.y))
			if farm.bridge_step("look", 0, who).line != BridgeCase.line("players_only"):
				return "%s is no player here." % who
		var why: String = _to(farm, walkers, "measured")
		if why == "" and (farm.bridge_answer("span", "", 24000).line != BridgeCase.line("cause_first") or farm.bridge_step("hear_b").line != BridgeCase.line("bridge_first")):
			why = "First the cause, then the cut, then the talk."
		if why == "":
			why = _to(farm, walkers, "bridged")
		if why == "" and (farm.bridge_choose("bar").line != BridgeCase.line("hear_first") or farm.bridge_step("sign").line != BridgeCase.line("choose_first")):
			why = "Hear both sides before choosing, and choose before signing."
		walkers.stand(HOST, Vector3(BridgeCase.TABLE_AT.x, 0, BridgeCase.TABLE_AT.y))
		if why == "" and farm.bridge_step("hear_b").line != BridgeCase.line("too_far_bridge"):
			why = "The talk is in the middle of the bridge."
		return why
	)


# --- Wrong answers ------------------------------------------------------------

func test_every_wrong_cause_is_answered_with_the_players_own_data() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "measured")
		if why != "":
			return why
		var before: Dictionary = farm.sticks_state.duplicate(true)
		var days: float = GameClock.elapsed_days
		for case: Array in [["careless", ["24.033", "24.034", "24.032", "33"]], ["stick", ["0.1", "1.2", "33"]]]:
			var answer: Dictionary = farm.bridge_answer("cause", case[0])
			if answer.ok or answer.sound != "bad" or str(answer.line).contains("%s"):
				return "%s is wrong: %s" % [case[0], answer]
			for number: String in case[1]:
				if not str(answer.line).contains(number):
					return "%s should be answered with %s: %s" % [case[0], number, answer.line]
		if farm.sticks_state != before or GameClock.elapsed_days != days:
			return "A wrong cause is free and changes nothing."
		for bad: Array in [["cause", "magic", 0], ["cause", "stick", 5], ["cause", "", 0], ["why", "stick", 0]]:
			if farm.bridge_answer(bad[0], bad[1], bad[2]).line != BridgeCase.line("bad_job"):
				return "%s is no answer." % [bad]
		return "" if farm.bridge_answer("cause", "temperature").ok and farm.bridge_stage == "caused" else "The cold is right."
	)


func test_every_wrong_span_jams_and_costs_an_hour() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for case: Array in [[24033, "span_same", "33"], [24066, "span_wrong_way", "66"], [24010, "span_long", "10"], [24006, "span_long", "6"], [23994, "span_short", "6"], [23900, "span_short", "100"], [24200, "span_long", "200"]]:
			var why: String = _to(farm, walkers, "caused")
			if why != "":
				return why
			var step: int = farm.sticks_state.bridge.step
			var days: float = GameClock.elapsed_days
			var answer: Dictionary = farm.bridge_answer("span", "", case[0], step)
			if answer.ok or answer.sound != "bad" or answer.line != BridgeCase.line(case[1]).replace("{them}", BridgeCase.them(farm)) % case[2]:
				return "%d mm should answer %s: %s" % [case[0], case[1], answer]
			if absf((GameClock.elapsed_days - days) * GameClock.HOURS_PER_DAY - 1.0) > 0.001:
				return "%d mm should cost one hour." % case[0]
			if farm.bridge_stage != "caused" or farm.sticks_state.bridge.cut != case[0] or answer.step != step + 1:
				return "The beam should lie there as it was cut: %s" % farm.sticks_state
			days = GameClock.elapsed_days
			if farm.bridge_answer("span", "", case[0], step).line != BridgeCase.line("moved_on") or GameClock.elapsed_days != days:
				return "The same cut sent twice is charged once."
		for right: int in [23995, 24000, 24005]:
			var why: String = _to(farm, walkers, "caused")
			var days: float = GameClock.elapsed_days
			if why != "" or not farm.bridge_answer("span", "", right).ok or farm.bridge_stage != "bridged" or GameClock.elapsed_days != days:
				return "%d mm should drop on the pins for free. %s" % [right, why]
		var last: String = _to(farm, walkers, "caused")
		for bad: Array in [["span", "", 23899], ["span", "", 24201], ["span", "bar", 24000], ["span", "", -1]]:
			if farm.bridge_answer(bad[0], bad[1], bad[2]).line != BridgeCase.line("bad_job"):
				return "%s is out of range." % [bad]
		return last
	)


func test_no_cut_late_at_night_or_onto_a_rover() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "caused")
		if why != "":
			return why
		var rover: String = farm.rover_for(HOST)
		var held: Variant = farm.rover_transforms.get(rover)
		farm.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3(81, 0, -50))
		var blocked: Dictionary = farm.bridge_answer("span", "", 24000)
		farm.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3(60, 0, -50))
		if blocked.line != BridgeCase.line("rover_in_way") or farm.bridge_stage != "caused":
			return "Nobody drops a bridge on a rover: %s" % blocked
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 23.9)
		if GameClock.waits_within(1.0 / GameClock.HOURS_PER_DAY):
			for mm: int in [24000, 24033]:
				if farm.bridge_answer("span", "", mm).line != GameState.NO_TIME_TONIGHT:
					return "Late at night no cut is judged, right or wrong."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
		var good: bool = farm.bridge_answer("span", "", 24000).ok
		farm.rover_transforms[rover] = held
		return "" if good else "With the rover moved the cut goes on."
	)


# --- The choice ---------------------------------------------------------------

func test_the_choice_changes_until_the_day_ends_and_then_stands() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for case: Array in [["bar", "cards", "wendells_card"], ["cards", "bar", "aggies_stick"]]:
			var why: String = _to(farm, walkers, "heard")
			if why != "":
				return why
			var credits: int = farm.credits
			if not farm.bridge_choose(case[0]).ok or farm.bridge_choice != case[0] or farm.sticks_state.bridge.by != HOST:
				return "%s can be chosen." % case[0]
			if farm.bridge_choose(case[0]).line != BridgeCase.line("same_choice") or farm.bridge_choose("both").line != BridgeCase.line("bad_job"):
				return "The same choice, or none, is refused."
			if farm.bridge_step("sign").line != BridgeCase.line("sleep_first"):
				return "The form waits for the next day."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20.0)
			if not farm.bridge_choose(case[1]).ok or farm.bridge_choice != case[1]:
				return "The same day a mind can change."
			if not QuestEngine.keepsakes_of(farm, HOST).filter(func(id: String) -> bool: return id in ["wendells_card", "aggies_stick"]).is_empty():
				return "No keepsake before the form is signed."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 8.0)
			if farm.bridge_choose(case[0]).line != BridgeCase.line("final") or farm.bridge_choice != case[1]:
				return "The next day it is final."
			why = _do(farm, walkers, ["sign"])
			if why == "":
				why = BridgeCase.problem(farm.sticks_state.bridge)
			if why != "":
				return why
			if farm.bridge_stage != "relieved" or farm.quest_state[BridgeCase.CHOICE_QUEST].done < 0 or farm.credits != credits:
				return "Signing ends the quest, for 0 CR: %s" % farm.quest_state[BridgeCase.CHOICE_QUEST]
			var kept: Array = QuestEngine.keepsakes_of(farm, HOST).filter(func(id: String) -> bool: return id in ["wendells_card", "aggies_stick"])
			if kept != [case[2]]:
				return "%s should leave %s, got %s." % [case[1], case[2], kept]
			var phone: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/odalys/quests/whose_meter_done_" + case[1], ""))
			if phone == "" or not farm.phone_log.any(func(entry: Variant) -> bool: return str(entry).contains(phone.trim_prefix("[PLACEHOLDER] ").left(40)) or str(entry).contains(phone.left(40))):
				return "The ending has its own message: %s" % [farm.phone_log.slice(-3)]
			if farm.bridge_choose(case[0]).line != BridgeCase.line("all_signed") or farm.bridge_step("sign").ok:
				return "Signed is signed."
		return ""
	)


func test_the_quests_tick_and_follow_on() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var defs: Dictionary = {}
		for def: Dictionary in DataManager.get_value(QuestEngine.TABLE, "quests", []):
			defs[def.id] = def
		if defs[BridgeCase.QUEST].gates != { "quest_done": SticksCase.QUEST } or defs[BridgeCase.CHOICE_QUEST].gates != { "quest_done": BridgeCase.QUEST }:
			return "Each quest follows the last."
		for id: String in [BridgeCase.QUEST, BridgeCase.CHOICE_QUEST]:
			if QuestEngine.data_problem(defs[id]) != "":
				return QuestEngine.data_problem(defs[id])
		_called(farm, walkers)
		var ticks: Array = []
		var xp: int = farm.lab_xp
		var why: String = ""
		for job: String in TABLE:
			why = _do(farm, walkers, [job]) if why == "" else why
			ticks.append((farm.quest_state[BridgeCase.QUEST].steps_done as Array).size())
		farm.bridge_answer("cause", "temperature")
		ticks.append((farm.quest_state[BridgeCase.QUEST].steps_done as Array).size())
		farm.bridge_answer("span", "", 24002)
		ticks.append((farm.quest_state[BridgeCase.QUEST].steps_done as Array).size())
		if why != "" or ticks != [1, 1, 1, 1, 1, 2, 3, 4]:
			return "The steps tick off in order: %s %s" % [ticks, why]
		if farm.quest_state[BridgeCase.QUEST].done < 0 or farm.lab_xp != xp + 60:
			return "The bridge pays its 60 XP."
		var bad: Dictionary = defs[BridgeCase.CHOICE_QUEST].duplicate(true)
		bad.endings[0].keepsake = "no_such_thing"
		return "" if QuestEngine.data_problem(bad) != "" else "An ending must name a real keepsake."
	)


# --- Saves --------------------------------------------------------------------

func test_every_stage_saves_loads_and_goes_to_a_guest() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for stage: String in ["called", "misfit", "measured", "caused", "bridged", "heard", "chosen"]:
			var why: String = _to(farm, walkers, "heard" if stage == "chosen" else stage)
			if stage == "chosen" and not farm.bridge_choose("cards").ok:
				why = "The choice was refused."
			if why != "":
				return stage + ": " + why
			var held: Dictionary = farm.sticks_state.duplicate(true)
			var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
			if got.has("problem") or got.data.farm.sticks_state != held:
				return "%s: a guest should get the state as it is. %s" % [stage, got.get("problem", "")]
			why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			if why != "" or farm.sticks_state != held or farm.bridge_stage != stage:
				return "%s was lost in a load: %s %s" % [stage, why, farm.sticks_state]
		var last: String = _to(farm, walkers, "caused")
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		old.sticks_state.erase("bridge")
		if last != "" or farm.farm_from_dict(old) != "" or farm.bridge_stage != "called":
			return "A save from before the bridge should load: %s" % farm.bridge_stage
		return ""
	)


func test_bad_states_are_refused() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "heard")
		if why != "" or not farm.bridge_choose("bar").ok:
			return "No state to spoil. " + why
		var good: Dictionary = farm.sticks_state.duplicate(true)
		if SticksCase.problem(good) != "":
			return SticksCase.problem(good)
		for case: Array in [["step", "2"], ["step", 0], ["step", 1.0], ["gaps", 4], ["gaps", -1], ["gaps", 2], ["matched", false], ["temps", 1], ["cause", false], ["cut", 1], ["cut", NAN],
				["bridged", false], ["heard_b", false], ["choice", "both"], ["choice", ""], ["choice", 3], ["by", ""], ["by", "x".repeat(65)], ["day", -1], ["day", -2], ["signed", 0], ["signed", -5], ["extra", 1]]:
			var bad: Dictionary = good.duplicate(true)
			bad.bridge[case[0]] = case[1]
			if SticksCase.problem(bad) == "":
				return "%s = %s should be refused." % case
			var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			save.sticks_state = bad
			if farm.farm_from_dict(save) == "":
				return "A save with %s = %s should not load." % case
			if farm.sticks_state != good:
				return "A refused save changes nothing."
		for bad: Variant in [[], 5, {}, null]:
			var state: Dictionary = good.duplicate(true)
			state.bridge = bad
			if SticksCase.problem(state) == "":
				return "A bridge of %s should be refused." % [bad]
		var early: Dictionary = { "step": 1, "boots": false, "met": false, "read": false, "said": "", "day": -1, "bridge": good.bridge }
		return "" if SticksCase.problem(early) != "" else "No bridge before B Shift has met anybody."
	)


# --- Guests -------------------------------------------------------------------

func test_a_guest_can_do_all_of_it_and_nothing_else() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		var commands: Node = _first._commands
		CoopSession.players.assign([HOST, who])
		_called(farm, walkers, who)
		for action: StringName in [&"bridge_step", &"bridge_answer", &"bridge_choose"]:
			if action not in FarmCommands.ACTIONS or action not in CoopWalkers.ON_FOOT:
				return "%s is a guest's action, on foot." % action
		for bad: Array in [[&"bridge_step", [5, 0]], [&"bridge_step", ["look"]], [&"bridge_answer", ["span", "", 24000.0, 0]], [&"bridge_answer", ["span", "", NAN, 0]],
				[&"bridge_answer", ["span", "", 24000]], [&"bridge_choose", ["bar", "0"]], [&"bridge_choose", ["bar", 0, "player_1"]]]:
			if commands.problem(bad[0], bad[1]) == "":
				return "%s should be refused: %s" % bad
		var step: int = 0
		var all: Array = TABLE.map(func(job: String) -> Array: return [&"bridge_step", [job]])
		all.append_array([[&"bridge_answer", ["cause", "temperature", 0]], [&"bridge_answer", ["span", "", 24000]], [&"bridge_step", ["hear_s"]], [&"bridge_step", ["hear_b"]], [&"bridge_choose", ["cards"]]])
		for one: Array in all:
			_at(farm, walkers, who)
			var args: Array = one[1] + [step]
			if not CoopSession.plain_arguments(args) or commands.problem(one[0], args) != "":
				return "A guest can't ask for %s." % [one]
			if commands.execute(who, one[0], one[1] + [-1]).ok:
				return "A guest can't skip the screen check: %s" % [one]
			var answer: Dictionary = commands.execute(who, one[0], args)
			if not answer.ok or not CoopSession.is_plain([answer]) or answer.step != step + 1:
				return "Bad reply to %s: %s" % [one, answer]
			_at(farm, walkers, who)
			if commands.execute(who, one[0], args).ok or farm.sticks_state.bridge.step != step + 1:
				return "A double send should do nothing twice: %s" % [one]
			step = answer.step
		if farm.sticks_state.bridge.by != who or not farm.bridge_stage == "chosen":
			return "The guest chose."
		FarmCommands.guest = true
		var direct: Array = [farm.bridge_step("sign"), farm.bridge_answer("cause", "stick"), farm.bridge_choose("bar")]
		FarmCommands.guest = false
		return "" if direct.all(func(answer: Dictionary) -> bool: return not answer.ok and answer.line == BridgeCase.line("not_host")) else "A guest's own copy decides nothing: %s" % [direct]
	)


# --- The words ----------------------------------------------------------------

func test_the_people_who_are_up_leave_notes_below() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "called")
		var day: int = GameClock.get_day_index()
		if why != "" or BridgeCase.is_up(farm, "aggie") or SticksCase.page(farm, "aggie", day + 1).said != SticksCase.daily_line("aggie", day + 1):
			return "Before the first look everybody is still below. " + why
		why = _to(farm, walkers, "misfit")
		for who: String in ["aggie", "wendell"]:
			if why == "" and SticksCase.page(farm, who, day).said != BridgeCase.lines("away_" + who):
				why = "%s should leave a note." % who
		if why == "" and SticksCase.page(farm, "juniper", day + 1).said != SticksCase.daily_line("juniper", day + 1):
			why = "Juniper stays below until the form is signed."
		if why == "":
			why = _to(farm, walkers, "heard")
		farm.bridge_choose("bar")
		GameClock.elapsed_days += 1.0
		farm.bridge_step("sign")
		for who: String in SticksCase.PEOPLE:
			var key: String = ("away_" if who == "juniper" else "off_") + who
			if why == "" and (BridgeCase.lines(key) == "" or SticksCase.page(farm, who, day + 1).said != BridgeCase.lines(key)):
				why = "%s is off duty and up." % who
		return why
	)


func test_every_talk_is_there_with_both_voices() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for landed: bool in [false, true]:
			for stage: String in ["called", "bridged", "heard", "chosen"]:
				var why: String = _to(farm, walkers, "heard" if stage == "chosen" else stage)
				if why != "":
					return why
				if stage == "chosen":
					farm.bridge_choose("bar")
				var said: String = BridgeCase.talk(farm, GameClock.get_day_index(), "PLAYER 1")
				if said == "" or said.contains("%s") or said.contains("{"):
					return "%s says '%s'." % [stage, said]
			var day: int = GameClock.get_day_index()
			for later: int in [1, 2]:
				if later == 2:
					GameClock.elapsed_days += 1.0
					farm.bridge_step("sign")
				var said: String = BridgeCase.talk(farm, day + later)
				if said == "" or said.contains("%s") or said.contains("{"):
					return "Day %d says '%s'." % [later, said]
		for choice: String in BridgeCase.CHOICES:
			for day: int in 12:
				var state: Dictionary = { "sticks": 1 }
				farm.sticks_state = GREETED.duplicate()
				farm.sticks_state["bridge"] = { "choice": choice }
				state = farm.sticks_state
				if BridgeCase.after_line(farm, day) == "" or BridgeCase.after_line(farm, day).contains("%"):
					return "Day %d of %s has no line: %s" % [day, choice, state]
			farm.sticks_state = GREETED.duplicate()
		return ""
	)


func test_the_words_keep_the_secrets() -> String:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bridge.json"))
	table.erase("_note")
	var words: String = JSON.stringify(table).to_lower()
	# The raw file: a draft tag would be taken off when the game loads it.
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogue_dispatches.json")).npcs.odalys.quests
	for called: String in ["the_bridge_that_doesnt_fit_offer", "the_bridge_that_doesnt_fit_done", "whose_meter_offer", "whose_meter_done", "whose_meter_done_bar", "whose_meter_done_cards"]:
		var said: String = str(lines.get(called, ""))
		if said.contains("[PLACEHOLDER]") or not said.ends_with(" Warmly, Dispatch."):
			return "Odalys has no finished %s." % called
		words += said.to_lower()
	for secret: String in ["hollis", "colony one", "first crew", "night shift", "silk", "national", "primary standard"]:
		if words.contains(secret):
			return "The words should not say '%s'." % secret
	return ""
