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
	for part: String in ["39 minutes 35 seconds", "12 seconds"]:
		if not BreakfastCase.verdict().contains(part):
			return "Missing from the verdict: " + part
	# Each screw counts as right just where the spare's count meets the relay's.
	for row: Array in [["day", 2375.0], ["rate", 12.0]]:
		var job := BreakfastCase.job(row[0])
		if (job.from + job.to) / 2.0 != row[1] or job.from <= 0.0 or job.to >= job.top:
			return "The %s stops in the wrong place: %s" % [row[0], job]
	return ""


func test_the_small_fault_costs_an_hour_and_other_numbers_cost_nothing() -> String:
	return _stars._with_farm(func(farm: Node, walkers: Node) -> String:
		_at_log(farm, walkers)
		var before := GameClock.elapsed_days
		for odd: Array in [[2387.0, 0.0], [-2375.0, 12.0], [2375.0, 11.4], [98.0, 35.0]]:
			if farm.breakfast_answer(odd[0], odd[1]) != {"ok": false, "line": BreakfastCase.line("invalid")}:
				return "Only the page's two answers count: %s" % [odd]
		if GameClock.elapsed_days != before:
			return "A refused answer took time."
		var reply: Dictionary = farm.callv("breakfast_answer", BreakfastCase.pair("rate"))
		if not reply.ok or reply.line != BreakfastCase.line("wrong") % ["12", "6"] or farm.breakfast_stage != "read_two":
			return "Wrong reply to the small fault: %s" % [reply]
		if not is_equal_approx((GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY, 1.0):
			return "A wrong answer takes one hour."
		farm.callv("breakfast_answer", BreakfastCase.pair("day"))
		return "" if farm.breakfast_stage == "solved" else "Still stuck after the right answer."
	, false)


## The table is out from the next morning on, for everybody, and nobody is shut in by it.
func test_the_crew_eats_outside_in_the_morning() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var farm := GameState
		offer(farm)
		farm.second_state.done = true
		var ship := QuillShip.build()
		(Engine.get_main_loop() as SceneTree).root.add_child(ship)
		var body := ship._table.get_node("Solid") as StaticBody3D
		var why := ""
		for row: Array in [[-1, 8, 7.0, false], [7, 7, 7.0, false], [7, 8, 6.0, true], [7, 8, 9.9, true], [7, 8, 10.0, false], [7, 30, 7.0, true]]:
			farm.quest_state[ID].done = row[0]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(row[1], row[2])
			ship._process(0.0)
			if BreakfastCase.served(farm) != row[3] or ship._table.visible != row[3] or (body in ship._waiting) != row[3]:
				why += "Wrong table at %s." % [row]
		ship.free()
		return why)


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
		if farm.breakfast_answer(12, 2375).ok or GameClock.elapsed_days != before or farm.breakfast_stage != "read_two":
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
