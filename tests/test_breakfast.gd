extends RefCounted
## Breakfast at Sunset (472). The star scope fixture already has the farm, a
## walker and the end of Wrong Address. Leave the main story open alongside it.

const Stars := preload("res://tests/test_star_case.gd")
const ID := BreakfastCase.QUEST_ID
var _stars := Stars.new()


static func offer(farm: Node) -> void:
	Stars._part_one_done(farm)
	if QuestEngine.update(farm, farm.players_present(), true, {}, BreakfastCase.QUESTS):
		farm.quests_changed.emit()


func _at_log(farm: Node, walkers: Node) -> void:
	offer(farm)
	_stars._walk(walkers, SecondCase.spot("ondine"))
	farm.breakfast_talk("")
	_stars._walk(walkers, SecondCase.spot("pim"))
	farm.breakfast_read("offered")
	farm.breakfast_read("read_one")


func test_log_and_rate_come_from_the_same_two_counts() -> String:
	if BreakfastCase.readings() != [{"relay_s": 0.0, "spare_s": 0.0}, {"relay_s": 88775.0, "spare_s": 88787.0}]:
		return "The signals should be one sol apart."
	if BreakfastCase.shortfall() != 2375.0 or BreakfastCase.gain() != 12.0:
		return "The setting and the gain should have separate differences."
	for part: String in ["2375 s", "39 minutes 35 seconds", "12 s", "135 parts per million"]:
		if not BreakfastCase.verdict().contains(part):
			return "Missing from the working: " + part
	for day: float in [2370.0, 2375.0, 2380.0]:
		for rate: float in [11.5, 12.0, 12.5]:
			if BreakfastCase.hint(day, rate) != "":
				return "An answer on the boundary must count."
	for pair: Array in [[2369.9, 12.0], [2380.1, 12.0], [2375.0, 11.4], [2375.0, 12.6]]:
		if BreakfastCase.hint(pair[0], pair[1]) == "":
			return "Outside tolerance: %s" % [pair]
	return ""


func test_mistakes_use_the_players_numbers_and_cost_one_hour_per_pair() -> String:
	return _stars._with_farm(func(farm: Node, walkers: Node) -> String:
		_at_log(farm, walkers)
		for row: Array in [[2387.0, 0.0, "mixed", "2387"], [0.0, 2387.0, "mixed", "2387"],
				[12.1, 2376.0, "swapped", ["12.1", "2376"]], [-2375.0, 12.0, "negative", SP811.number(-2375, 0)],
				[2375.0, -12.0, "negative", SP811.number(-12, 0)], [98.0, 35.0, "miss_short", "98"],
				[2375.0, 11.4, "miss_gain", "11.4"]]:
			var before := GameClock.elapsed_days
			var reply: Dictionary = farm.breakfast_answer(row[0], row[1])
			if not reply.ok or reply.line != BreakfastCase.line(row[2]) % row[3] or farm.breakfast_stage != "read_two":
				return "Wrong hint or stage for %s: %s" % [row, reply]
			if not is_equal_approx((GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY, 1.0):
				return "Each pair should cost exactly one hour."
		farm.breakfast_answer(2370.0, 12.5)
		return "" if farm.breakfast_stage == "solved" else "Still stuck after the right pair."
	, false)


func test_refused_commands_cost_nothing() -> String:
	return _stars._with_farm(func(farm: Node, walkers: Node) -> String:
		var before := GameClock.elapsed_days
		_stars._walk(walkers, SecondCase.spot("ondine"))
		if farm.breakfast_talk("") != BreakfastCase.line("not_asked"):
			return "A player started before the quest was offered."
		offer(farm)
		if farm.breakfast_answer(0, 0).ok or farm.breakfast_read("read_one").ok:
			return "The readings must come in order."
		_at_log(farm, walkers)
		for bad: float in [INF, -INF, NAN, 1e20]:
			if farm.breakfast_answer(bad, 12).ok or farm.breakfast_answer(0, bad).ok:
				return "Accepted a bad number."
		for who: String in [farm.MANAGER_ID, "absent"]:
			if farm.breakfast_answer(0, 0, who).ok:
				return "Accepted an answer from " + who
		FarmCommands.guest = true
		var local: Dictionary = farm.breakfast_answer(0, 0)
		FarmCommands.guest = false
		_stars._walk(walkers, SecondCase.spot("ondine"))
		if local.ok or farm.breakfast_answer(0, 0).ok or GameClock.elapsed_days != before:
			return "A local guest, stale press or distant answer cost time."
		_stars._walk(walkers, SecondCase.spot("pim"))
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 5.5)
		before = GameClock.elapsed_days
		if farm.breakfast_answer(1, 2).ok or GameClock.elapsed_days != before or farm.breakfast_stage != "read_two":
			return "A waiting morning should refuse the hour at no cost."
		if not farm.breakfast_answer(2375, 12).ok or GameClock.elapsed_days != before:
			return "A correct answer takes no time."
		return ""
	, false)


func test_host_steps_load_in_order_and_pay_once() -> String:
	return _stars._with_farm(func(farm: Node, walkers: Node) -> String:
		offer(farm)
		var xp: int = farm.lab_xp
		var money: int = farm.credits
		var before := GameClock.elapsed_days
		for stage: String in BreakfastCase.STAGES:
			match stage:
				"offered", "told":
					_stars._walk(walkers, SecondCase.spot("ondine"))
					if farm.breakfast_talk(farm.breakfast_stage) != BreakfastCase.line(stage):
						return "Ondine did not answer at " + stage
				"read_one", "read_two":
					_stars._walk(walkers, SecondCase.spot("pim"))
					if not farm.breakfast_read(farm.breakfast_stage).ok:
						return "Could not read " + stage
				"solved":
					if not farm.breakfast_answer(2375, 12).ok:
						return "Could not solve."
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.breakfast_stage != stage or farm.quest_state[ID].steps_done.size() != BreakfastCase.STAGES.find(stage):
				return "Lost step %s. %s" % [stage, why]
			if QuestEngine.is_done(farm, ID) != (stage == "told"):
				return "Only telling Ondine finishes the quest."
		farm.breakfast_talk("solved")
		if farm.lab_xp != xp + 80 or farm.credits != money or GameClock.elapsed_days != before:
			return "Wrong reward or time cost."
		return ""
	, false)


func test_broken_stage_is_refused_before_applying_the_save() -> String:
	return _stars._with_farm(func(farm: Node, walkers: Node) -> String:
		_at_log(farm, walkers)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		for bad: Variant in [null, 2, {}, "read_three", "told", "x".repeat(512)]:
			saved.breakfast_stage = bad
			if farm.farm_from_dict(saved) == "" or farm.breakfast_stage != "read_two":
				return "Loaded a broken stage: %s" % [bad]
		return ""
	, false)


func test_old_farm_gets_only_breakfast_and_never_blocks_the_main_story() -> String:
	return _stars._with_farm(func(farm: Node, _walkers: Node) -> String:
		Stars._part_one_done(farm)
		QuestEngine.update(farm, farm.players_present(), true, {}, StarCase.QUESTS)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.erase("breakfast_stage")
		saved.quests_known = QuestEngine.all_ids()
		saved.quests_known.erase(ID)
		var why: String = farm.farm_from_dict(saved)
		if why != "" or farm.quest_state.has(ID) or not StarCase.open(farm):
			return "Load itself changed the story. " + why
		var old: Dictionary = farm.quest_state.duplicate(true)
		var room := QuestQueue.has_room(farm, QuestEngine.quests())
		farm.update_quests_on_load()
		var after: Dictionary = farm.quest_state.duplicate(true)
		if not after.erase(ID) or after != old or farm.breakfast_stage != "" or not BreakfastCase.open(farm):
			return "The load should add only breakfast."
		if room != QuestQueue.has_room(farm, QuestEngine.quests()):
			return "Breakfast held up the morning queue."
		# Two new quests fill a morning: beside one other, breakfast must not be the second.
		var fresh := { "accepted": GameClock.get_day_index(), "done": -1 }
		farm.quest_state = { ID: fresh, "wrong_address": fresh }
		if not QuestQueue.has_room(farm, QuestEngine.quests()):
			return "Breakfast took a place in the morning queue."
		return ""
	, false)
