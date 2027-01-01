extends RefCounted
## The Vote (slice 418): the rules, both endings, the day a pick may change on, saves,
## guests, the keepsake and the quest.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const QUEST: String = VoteCase.QUEST
const DAY: int = 7
const RING: Dictionary = { "step": 10, "swapped": true, "sorted": true, "span": true, "days": 35, "doubt": 4, "scrub": 180, "places": 170, "told": 7 }
const LANDED: Dictionary = { "step": 9, "reads": ["shelter", "zero", "span", "here", "card"], "air": 3990, "why": true, "day": 7, "ring": RING }
var _first: First = First.new()


static func at(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)


static func entry(done: int = -1, steps: Array = []) -> Dictionary:
	return { "accepted": DAY, "steps_done": steps, "base": {}, "shown": {}, "players": [], "done": done }


## The ring has its number and the vote is called, with `who` at the camp table on day DAY.
func _called(farm: Node, walkers: Node, who: String = HOST) -> void:
	at(DAY)
	farm.groundfall_state = LANDED.duplicate(true)
	farm.quest_state[QUEST] = entry()
	walkers.stand(who, Vector3(VoteCase.TABLE_AT.x, 0, VoteCase.TABLE_AT.y))


func _heard(farm: Node, walkers: Node) -> void:
	_called(farm, walkers)
	farm.vote_step("quade")
	farm.vote_step("dov")


## All the way: `choice` on day DAY and the shuttle the next morning.
func _settled(farm: Node, walkers: Node, choice: String) -> String:
	_heard(farm, walkers)
	var picked: Dictionary = farm.vote_choose(choice)
	at(DAY + 1)
	var met: Dictionary = farm.vote_step("meet")
	return "" if picked.ok and met.ok and farm.vote_stage == "settled" else "%s never settled: %s %s" % [choice, picked, met]


func test_both_endings_play_through_and_pay_the_same() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var paid: Array = []
		for choice: String in VoteCase.CHOICES:
			_called(farm, walkers)
			var before: Array = [farm.credits, farm.lab_xp]
			if farm.vote_stage != "called" or farm.vote_choose(choice).line != VoteCase.line("hear_first"):
				return "Both have to be heard first."
			var quade: Dictionary = farm.vote_step("quade")
			if not quade.ok or not quade.line.contains("119") or farm.vote_stage != "called" or farm.vote_choose(choice).ok:
				return "One voice isn't both: %s" % quade
			if not farm.vote_step("dov").ok or farm.vote_stage != "heard" or VoteCase.huts(farm) != 0:
				return "Now both are heard."
			if farm.vote_step("meet").line != VoteCase.line("meet_no_pick"):
				return "No pick, no shuttle."
			if not farm.vote_choose(choice).ok or farm.vote_stage != "chosen" or farm.vote_choice != "" or VoteCase.huts(farm) != 0:
				return "The pick is made, and nothing has gone up yet."
			if farm.vote_step("meet").line != VoteCase.line("meet_early"):
				return "The shuttle comes in the morning."
			at(DAY + 1)
			if VoteCase.huts(farm) != (3 if choice == "stay" else 5):
				return "%s should have its huts in the morning, not %d." % [choice, VoteCase.huts(farm)]
			var met: Dictionary = farm.vote_step("meet")
			if not met.ok or not met.line.begins_with("9 ") or farm.vote_stage != "settled" or farm.vote_choice != choice:
				return "Meeting the shuttle settles it: %s" % met
			if farm.quest_state[QUEST].done < 0:
				return "The quest should be done."
			for job: Callable in [farm.vote_step.bind("quade"), farm.vote_step.bind("meet"), farm.vote_choose.bind("stay"), farm.vote_choose.bind("down")]:
				if job.call().line != VoteCase.line("settled_already"):
					return "Nothing moves once it's settled."
			paid.append([farm.credits - before[0], farm.lab_xp - before[1]])
		return "" if paid[0] == paid[1] and paid[0][0] == 0 else "Both endings pay the same, and 0 CR: %s" % [paid]
	)


func test_hearing_again_is_free_and_changes_nothing() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_heard(farm, walkers)
		farm.vote_choose("stay")
		var before: Dictionary = farm.groundfall_state.duplicate(true)
		for who: String in VoteCase.VOICES:
			if not farm.vote_step(who).ok:
				return "%s will say it again." % who
		return "" if farm.groundfall_state == before else "Hearing it twice should change nothing."
	)


func test_a_pick_can_change_until_its_day_ends() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_heard(farm, walkers)
		farm.vote_choose("stay")
		if farm.vote_choose("stay").line != VoteCase.line("same_pick"):
			return "The same pick twice says so."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(DAY, 6.0) + 0.999  # The last minutes before 06:00.
		var told: Array[int] = [0]
		farm.groundfall_changed.connect(func() -> void: told[0] += 1)
		if GameClock.get_day_index() != DAY or not farm.vote_choose("down").ok or farm.groundfall_state.vote.choice != "down":
			return "The pick can change all day and night."
		if told[0] != 1:
			return "Every open screen hears about a changed pick: %d" % told[0]
		at(DAY + 1)
		for choice: String in VoteCase.CHOICES:
			if farm.vote_choose(choice).line != VoteCase.line("final"):
				return "Yesterday's pick stands."
		at(DAY + 40)
		if farm.vote_stage != "chosen" or not farm.vote_step("meet").ok:
			return "The shuttle waits as long as it has to."
		return "" if farm.vote_choice == "down" else "The last pick is the one that counts."
	)


func test_only_a_player_on_foot_at_the_table_can_do_it() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_heard(farm, walkers)
		var before: Dictionary = farm.groundfall_state.duplicate(true)
		walkers.stand(HOST, Vector3(VoteCase.TABLE_AT.x + 8.0, 0, VoteCase.TABLE_AT.y))
		if farm.vote_choose("stay").line != VoteCase.line("too_far") or farm.vote_step("dov").line != VoteCase.line("too_far"):
			return "Eight meters is too far."
		walkers.stand(HOST, Vector3(VoteCase.TABLE_AT.x, 0, VoteCase.TABLE_AT.y))
		if farm.vote_choose("stay", -1, farm.MANAGER_ID).line != VoteCase.line("players_only"):
			return "The farm manager has no vote."
		if farm.vote_choose("stay", 1).line != VoteCase.line("moved_on"):
			return "An old screen can't pick."
		for bad: String in ["", "both", "Stay", "quade"]:
			if farm.vote_choose(bad).ok:
				return "'%s' isn't a choice." % bad
		for bad: String in ["", "stay", "posy"]:
			if farm.vote_step(bad).ok:
				return "'%s' isn't a job." % bad
		if farm.groundfall_state != before:
			return "A refusal changes nothing."
		farm.groundfall_state.erase("vote")
		farm.groundfall_state.ring.told = -1
		return "" if farm.vote_stage == "" and farm.vote_step("quade").line == VoteCase.line("not_yet") else "No number, no vote."
	)


# --- The quest ----------------------------------------------------------------

func test_the_quest_follows_the_ring_and_ticks_in_order() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		farm.quest_state.erase(QUEST)
		farm.quest_state.erase("how_many_can_stay")
		farm.claim_quests()
		if farm.quest_state.has(QUEST) or farm.vote_stage != "":
			return "The vote waits for How Many Can Stay."
		farm.quest_state["how_many_can_stay"] = entry(DAY, ["scrub", "places", "told"])
		farm.claim_quests()
		if not farm.quest_state.has(QUEST) or farm.vote_stage != "called":
			return "Then it is offered."
		var phones: Array = []
		for press: Array in [["vote_step", "quade", 0], ["vote_step", "dov", 1], ["vote_choose", "down", 2], ["vote_step", "meet", 3]]:
			if press[1] == "meet":
				at(DAY + 1)
			var answer: Dictionary = farm.call(press[0], press[1])
			if not answer.ok or farm.quest_state[QUEST].steps_done.size() != press[2]:
				return "After %s: %s, %s" % [press, answer, farm.quest_state[QUEST]]
		phones = farm.phone_log.filter(func(text: String) -> bool: return text.contains("opened two hundred and forty"))
		return "" if phones.size() == 1 and farm.quest_state[QUEST].done == DAY + 1 else "The ending's own message should come once: %d" % phones.size()
	)


func test_the_keepsake_goes_by_the_ending_and_comes_once() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for choice: String in VoteCase.CHOICES:
			_heard(farm, walkers)
			farm.vote_choose(choice)
			at(DAY + 1)
			var mine: Array = VoteCase.KEEPSAKES.values()
			var held: Callable = func(who: String) -> Array: return Array(QuestEngine.keepsakes_of(farm, who)).filter(func(id: Variant) -> bool: return str(id) in mine)
			if held.call(HOST) != []:
				return "No box before the shuttle."
			farm.vote_step("meet")
			farm.vote_step("meet")
			farm.claim_quests()
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			farm.update_quests_on_load()
			for who: String in [HOST, "player_2"]:
				if why != "" or held.call(who) != [VoteCase.KEEPSAKES[choice]]:
					return "%s gives %s one keepsake, once: %s %s" % [choice, who, held.call(who), why]
		var known: Array = DataManager.get_value(&"quests", "keepsakes", []).map(func(row: Dictionary) -> String: return row.id)
		for id: String in VoteCase.KEEPSAKES.values():
			if known.count(id) != 1:
				return "%s needs its words." % id
		return ""
	)


# --- Saves --------------------------------------------------------------------

func test_saves_keep_the_vote_at_every_stage() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		for jobs: int in 5:
			_called(farm, walkers)
			var steps: Array[Callable] = [farm.vote_step.bind("dov"), farm.vote_step.bind("quade"), farm.vote_choose.bind("stay"), farm.vote_step.bind("meet")]
			for i: int in jobs:
				at(DAY + int(i == 3))
				if not steps[i].call().ok:
					return "Step %d was refused." % i
			var held: Dictionary = farm.groundfall_state.duplicate(true)
			var stage: String = farm.vote_stage
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			farm.groundfall_state = {}
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.groundfall_state != held or farm.vote_stage != stage or stage != ["called", "called", "heard", "chosen", "settled"][jobs]:
				return "Stage '%s' should come back after %d steps: %s" % [stage, jobs, why]
		return ""
	)


func test_a_broken_card_is_refused_and_an_odd_one_can_still_finish() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var why: String = _settled(farm, walkers, "stay")
		if why != "":
			return why
		var whole: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var card: Dictionary = farm.groundfall_state.vote.duplicate()
		var short: Dictionary = card.duplicate()
		short.erase("who")
		var none: Dictionary = { "choice": "", "who": "", "day": -1, "met": -1 }
		for bad: Variant in [4, null, {}, short, card.merged({ "extra": 1 }), card.merged({ "step": 0 }, true), card.merged({ "step": 2.0 }, true), card.merged({ "quade": 1 }, true),
				card.merged({ "dov": false }, true), card.merged({ "choice": "both" }, true), card.merged({ "choice": 1 }, true), card.merged({ "choice": "" }, true), card.merged({ "who": "" }, true),
				card.merged({ "who": "x".repeat(65) }, true), card.merged({ "day": -1 }, true), card.merged({ "day": 0 }, true), card.merged({ "day": NAN }, true), card.merged({ "met": DAY }, true),
				card.merged({ "met": 1000001 }, true), card.merged({ "met": -2 }, true), card.merged(none.merged({ "met": 9 }, true), true), card.merged(none, true).merged({ "quade": false, "dov": false }, true)]:
			var data: Dictionary = whole.duplicate(true)
			data.groundfall_state["vote"] = bad
			if farm.farm_from_dict(data) == "":
				return "Loaded a bad card: %s" % [bad]
		var early: Dictionary = whole.duplicate(true)
		early.groundfall_state.ring.told = -1
		if farm.farm_from_dict(early) == "":
			return "No vote before the ring has its number."
		early.groundfall_state.erase("ring")
		if farm.farm_from_dict(early) == "":
			return "No vote without a ring."
		# A pick dated later than today (a clock set back) isn't stuck: it can be made again.
		var ahead: Dictionary = whole.duplicate(true)
		ahead.groundfall_state.vote.merge({ "day": 900, "met": -1 }, true)
		why = farm.farm_from_dict(ahead)
		if why != "" or not farm.vote_choose("stay").ok or farm.groundfall_state.vote.day != DAY + 1:
			return "A pick from the future can be made again today: " + why
		return ""
	)


func test_a_save_from_before_the_vote_loads_and_is_asked_once() -> String:
	return _first._with_farm(func(farm: Node, _walkers: Node) -> String:
		at(DAY)
		farm.groundfall_state = LANDED.duplicate(true)
		farm.quest_state["how_many_can_stay"] = entry(DAY, ["scrub", "places", "told"])
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.quest_state.erase(QUEST)
		saved.quests_known.erase(QUEST)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.groundfall_state != LANDED or farm.vote_stage != "":
			return "A save from slice 417 should load: " + why
		farm.update_quests_on_load()
		farm.claim_quests()
		if farm.vote_stage != "called":
			return "The older farm should be asked."
		var given: Dictionary = farm.quest_state[QUEST].duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.update_quests_on_load()
		return "" if why == "" and farm.quest_state[QUEST] == given else "It should not start over: " + why
	)


# --- Guests -------------------------------------------------------------------

func test_a_guest_can_do_every_step_and_the_snapshot_has_it() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var who: String = "player_2"
		CoopSession.players.assign([HOST, who])
		_called(farm, walkers, who)
		for press: Array in [[&"vote_step", "quade"], [&"vote_step", "dov"], [&"vote_choose", "down"], [&"vote_choose", "stay"], [&"vote_step", "meet"]]:
			if press[1] == "meet":
				at(DAY + 1)
			var step: int = VoteCase.step_of(farm)
			if not CoopSession.plain_arguments([press[1], step]) or _first._commands.problem(press[0], [press[1], step]) != "" or press[0] not in CoopWalkers.ON_FOOT:
				return "A guest can't ask for %s." % [press]
			for bad: Array in [[press[1]], [press[1], "0"], [1, step], [press[1], step, HOST]]:
				if _first._commands.problem(press[0], bad) == "":
					return "%s with %s should be refused." % [press[0], bad]
			if _first._commands.execute(who, press[0], [press[1], -1]).ok:
				return "A guest can't skip the screen check: %s" % [press]
			var answer: Variant = _first._commands.execute(who, press[0], [press[1], step])
			if not answer.ok or not CoopSession.is_plain(answer):
				return "%s was refused: %s" % [press, answer]
		var got: Dictionary = SaveGame.from_bytes(FarmSync.capture(farm), "sync")
		var sent: Dictionary = got.data.farm.groundfall_state.vote
		if sent != farm.groundfall_state.vote or sent.who != who or farm.vote_choice != "stay":
			return "The snapshot should say who picked: %s" % sent
		FarmCommands.guest = true
		var alone: Dictionary = farm.vote_step("quade")
		FarmCommands.guest = false
		return "" if alone.line == VoteCase.line("not_host") else "A guest's own copy moves nothing."
	)


# --- Words --------------------------------------------------------------------

func test_the_camp_talks_about_the_ending() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_called(farm, walkers)
		var before: Array = range(60).map(func(day: int) -> String: return VoteCase.daily_line(farm, "dov", day))
		if not DataManager.get_value(GroundfallCase.TABLE, "daily/dov", []).all(func(line: String) -> bool: return line in before) or VoteCase.radio_line(farm, 3) != RingCase.after_line(3):
			return "Until it's settled they say what they said."
		var all: Dictionary = {}
		for choice: String in VoteCase.CHOICES:
			var why: String = _settled(farm, walkers, choice)
			if why != "":
				return why
			for who: String in GroundfallCase.PEOPLE + ["quade", ""]:
				var heard: Array = range(60).map(func(day: int) -> String: return VoteCase.radio_line(farm, day) if who == "" else VoteCase.daily_line(farm, who, day))
				# The small talk of slice 1080 comes in between, and is the same for both endings.
				for said: String in DataManager.get_value(VoteCase.TABLE, "radio/" + choice if who == "" else "daily/%s/%s" % [choice, who], []):
					if said == "" or all.has(said) or said not in heard:
						return "%s needs three lines of their own for '%s'." % [who, choice]
					all[said] = true
		return "" if all.size() == 36 else "Two endings, six voices, three days: %d" % all.size()
	)


func test_every_line_is_there_and_plain() -> String:
	var want: RegEx = RegEx.create_from_string('line\\("([a-z_]+)"')
	var keys: Array = ["met_stay", "met_down", "picked_stay", "picked_down", "hear_quade", "hear_dov", "verb_called", "verb_heard", "verb_chosen", "verb_meet", "verb_after",
		"ui_chosen_stay", "ui_chosen_down", "ui_pick_stay", "ui_pick_down", "ui_head_stay", "ui_head_down", "ui_again_quade", "ui_again_dov", "ui_hear_quade", "ui_hear_dov", "ui_title", "ui_title_after", "map_label", "radio_pass", "lamp_text"]
	for file: String in ["res://scripts/quest/vote_case.gd", "res://scripts/ui/vote_ui.gd"]:
		for found: RegExMatch in want.search_all(FileAccess.get_file_as_string(file)):
			if not found.get_string(1).ends_with("_"):
				keys.append(found.get_string(1))
	for key: String in keys:
		if VoteCase.line(key) == "":
			return "There is no line '%s'." % key
	var text: String = FileAccess.get_file_as_string("res://data/vote.json")
	if text.contains("'"):
		return "vote.json should use curly apostrophes."
	return ""


func test_the_ring_goes_over_at_night_only() -> String:
	var up: Array[int] = []
	for quarter: int in 96:
		var share: float = VoteCase.pass_share(quarter / 4.0)
		if share >= 1.0 or (share < 0.0 and share != -1.0):
			return "A share of a pass is 0 to 1, not %s." % share
		if share >= 0.0:
			up.append(quarter)
	if up.size() != 18 or VoteCase.pass_share(20.0) != 0.0 or not is_equal_approx(VoteCase.pass_share(23.75), 0.5) or VoteCase.pass_share(0.25) < 0.8:
		return "Three passes of 1.5 h, one of them over midnight: %s" % [up]
	return "" if up.all(func(quarter: int) -> bool: return quarter < 4.5 * 4 or quarter >= 19.5 * 4) else "Only while it's dark: %s" % [up]
