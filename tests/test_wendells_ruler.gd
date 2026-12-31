extends RefCounted

const ID := RulerQuest.ID
const HOST := GameState.HOST_PLAYER_ID
const Offers := preload("res://tests/test_load_offers.gd")
const Clock := preload("res://tests/test_frostline_clock.gd")
var keys := Clock.new()
var net := preload("res://tests/test_burrow_coop.gd").new()

func test_measures() -> String:
	var d := RulerQuest.tune()
	var times := 1 + int(d.whole)
	var short_cm: float = d.length_cm - d.worn_mm / 10.0
	var shown: float = d.whole * d.length_cm + d.last_cm
	var height: float = short_cm * d.whole + d.last_cm - d.worn_mm / 10.0
	if d.worn_mm != 3 or times != 6 or short_cm != 29.7 or shown != 165 or d.last_cm != 15 or d.tape_cm != 163.2 \
			or not is_equal_approx(height, d.tape_cm) or RulerQuest.count() != times or RulerQuest.shown_cm() != shown \
			or RulerQuest.excess_mm() != d.worn_mm * times or RulerQuest.height_cm() != d.tape_cm:
		return "The ruler and tape disagree."
	return "" if "165.0 cm" in RulerQuest.line("asked") and "163.2 cm" in RulerQuest.line("height") else "Check the readings."

func test_only_birthday_and_hatch_needed() -> String:
	return keys._solo(func(farm: Node) -> String:
		farm.quest_state.erase(ID)
		farm.quest_state.erase(FrostlineClockQuest.ID)
		farm.lab_gates_kept.erase("expedition_permit")
		var sticks: Dictionary = farm.sticks_state
		farm.sticks_state = {}
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the hatch opened."
		farm.sticks_state = sticks
		farm.quest_state.erase(BirthdayQuest.ID)
		farm.side_state[BirthdayQuest.ID] = SideCase.EMPTY.duplicate()
		farm.side_quests()
		if farm.quest_state.has(ID):
			return "Offered before the birthday."
		Offers._before_ruler(farm)
		farm.side_quests()
		keys._home(farm, HOST)
		return "" if not farm.quest_state.has(FrostlineClockQuest.ID) and farm.side_step(ID, "talk").ok else "Needed the clock.")

func _compare(farm: Node) -> bool:
	keys._home(farm, HOST)
	return farm.side_step(ID, "talk").ok and farm.side_step(ID, "open").ok and farm.side_state[ID].stage == "looked"

func test_endings_and_limits() -> String:
	for i: int in 3:
		var why := keys._solo(func(farm: Node) -> String:
			var pick: String = ["ten", "hang", "give"][i]
			var before := [farm.lab_xp, farm.credits, farm.quest_point_total(HOST), GameClock.elapsed_days]
			if not _compare(farm) or not farm.side_answer(ID, 6.0).ok or not farm.side_answer(ID, 17.5 + i * 0.5).ok \
					or not farm.side_answer(ID, [163.1, 163.2, 163.3][i]).ok:
				return "Stopped before " + pick
			var reply: Dictionary = farm.side_choose(ID, pick)
			var row: Dictionary = farm.side_state[ID]
			if not reply.ok or row.stage != "kept" or row.pick != pick or reply.line != RulerQuest.line("end_" + pick) \
					or RulerQuest.card(row).lines != [reply.line] or not QuestEngine.is_done(farm, ID) or farm.side_choose(ID, pick).ok:
				return "Wrong ending for " + pick
			return "" if [farm.lab_xp - 80, farm.credits, farm.quest_point_total(HOST) - 1, GameClock.elapsed_days] == before else "Wrong pay.")
		if why != "":
			return why
	return ""

func test_mistakes_and_retries() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm):
			return "No comparison."
		for question: Array in [[6.0, {5.0: "five", 6.01: "pieces"}], [18.0, {3.0: "once", 17.49: "multiply", 18.51: "multiply"}],
				[163.2, {166.8: "added", 163.09: "convert", 163.31: "convert"}]]:
			for value: float in question[1]:
				var time := GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, value)
				var hint := RulerQuest.line(question[1][value])
				if reply.ok or reply.line != hint or hint not in RulerQuest.card(farm.side_state[ID]).lines \
						or farm.side_answer(ID, value).ok or not is_equal_approx(GameClock.elapsed_days - time, SideCase.WRONG_DAYS):
					return "Wrong hint or cost for " + str(value)
			if not farm.side_answer(ID, question[0]).ok or farm.side_state[ID].found:
				return "The correction failed."
		return "")

func test_save_and_old_book() -> String:
	return keys._solo(func(farm: Node) -> String:
		if not _compare(farm) or not farm.side_answer(ID, 6.0).ok or farm.side_answer(ID, 3.0).ok:
			return "No mistake to save."
		var save := Offers.new()._saved(farm)
		var row: Dictionary = farm.side_state[ID]
		var why: String = farm.farm_from_dict(save.duplicate(true))
		keys._home(farm, HOST)
		if why != "" or farm.side_state[ID] != row or not farm.side_answer(ID, 18.0).ok:
			return "Lost the count on load. " + why
		save.side_state.erase(ID)
		save.quest_state.erase(ID)
		save.quests_known.erase(ID)
		why = farm.farm_from_dict(save)
		return "" if why == "" and farm.side_state[ID] == SideCase.EMPTY else "Old save failed. " + why)

func test_guest_at_each_step() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Offers._before_ruler(farm)
		farm.side_quests()
		var who: String = net._id(guest)
		keys._home(farm, who)
		if farm.side_answer(ID, 6.0, who).ok or farm.side_choose(ID, "give", who).ok:
			return "Skipped ahead."
		for cmd: Array in [[&"side_step", "talk", "asked"], [&"side_step", "open", "looked"], [&"side_answer", 6.0, "counted"],
				[&"side_answer", 18.0, "sum"], [&"side_answer", 163.2, "height"], [&"side_choose", "give", "kept"]]:
			var before: Dictionary = farm.side_state[ID].duplicate()
			farm._walkers().in_area.erase(who)
			var reply: Variant = net._ask(guest, cmd[0], [ID, cmd[1]])
			if not reply is Dictionary or reply.ok:
				return "Answered from home at " + cmd[2]
			keys._home(farm, who)
			farm._walkers().in_area[who].pose[0] += 6
			if farm.call(cmd[0], ID, cmd[1], who).ok:
				return "Answered across the room."
			keys._home(farm, who)
			farm._in_transit[who] = 1
			var traveling: Dictionary = farm.call(cmd[0], ID, cmd[1], who)
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			var camping: Dictionary = farm.call(cmd[0], ID, cmd[1], who)
			farm._beds().in_bed.erase(who)
			farm._campers.erase(who)
			if traveling.ok or camping.ok or farm.side_state[ID] != before:
				return "Worked while traveling or camping."
			reply = net._ask(guest, cmd[0], [ID, cmd[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != cmd[2] or farm.side_state[ID].by != who:
				return "Guest failed at %s with %s" % [cmd[2], reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID]):
				return "Guest lost the new stage."
		return "" if QuestEngine.is_done(guest.commands.state, ID) else "Guest missed the ending.")
