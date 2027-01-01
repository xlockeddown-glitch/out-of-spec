extends RefCounted
## Use the scope's loopback host, guests, walkers and sync tick at the same ship.

const Net := preload("res://tests/test_star_coop.gd")
const Case := preload("res://tests/test_breakfast.gd")
var _net := Net.new()


func _same(guest: Node, stage: String) -> bool:
	return _net._same(guest) and guest.commands.state.breakfast_stage == stage and _net._host_end.commands.state.breakfast_stage == stage


func test_guest_takes_every_step_and_the_host_checks_and_charges() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		var stages: Array[String] = []
		copy.breakfast_changed.connect(func() -> void: stages.append(copy.breakfast_stage))
		Case.offer(farm)
		if not _same(guest, "") or not BreakfastCase.open(copy):
			return "The guest did not receive the offer."
		_net._walk(who, SecondCase.spot("ondine"))
		if _net._ask(guest, &"breakfast_talk", [""]) != BreakfastCase.line("offered") or not _same(guest, "offered"):
			return "The captain did not hand over the log."
		if _net._does(guest, &"breakfast_read", ["offered"]) == "":
			return "The guest could read from across the ship."
		_net._walk(who, SecondCase.spot("pim"))
		for step: Array in [["offered", "read_one"], ["read_one", "read_two"]]:
			if _net._does(guest, &"breakfast_read", [step[0]]) != "" or not _same(guest, step[1]):
				return "A guest reading was lost: %s" % [step]
		var before := GameClock.elapsed_days
		var wrong: Dictionary = _net._ask(guest, &"breakfast_answer", BreakfastCase.pair("rate"))
		if not wrong.ok or wrong.line != BreakfastCase.line("wrong") % ["12", "6"] or not _same(guest, "read_two"):
			return "The guest didn't get the host's answer."
		if not is_equal_approx((GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY, 1.0):
			return "The host should take one hour once."
		if _net._does(guest, &"breakfast_answer", [2375.0, 12.0]) != "" or not _same(guest, "solved"):
			return "The guest's solution didn't reach the farm."
		_net._walk(who, SecondCase.spot("ondine"))
		if _net._ask(guest, &"breakfast_talk", ["solved"]) != BreakfastCase.line("told") or not _same(guest, "told"):
			return "The guest couldn't finish."
		if not QuestEngine.is_done(copy, BreakfastCase.QUEST_ID) or stages != BreakfastCase.STAGES.slice(1):
			return "Expected one signal per step, got %s." % [stages]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 7)
		if not BreakfastCase.served(farm) or not BreakfastCase.served(copy):
			return "Both should find the table set the next morning."
		return "")


func test_late_join_shared_steps_and_simultaneous_presses() -> String:
	return _net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm)
		_net._walk(farm.local_player_id, SecondCase.spot("ondine"))
		farm.breakfast_talk("")
		_net._walk(farm.local_player_id, SecondCase.spot("pim"))
		farm.breakfast_read("offered")
		var late: Node = _net._join()
		if late == null or late.commands.state.breakfast_stage != "read_one":
			return "The late guest should join at the second signal."
		CoopSession.players.assign(_net._host_end.players)
		for end: Node in [guest, late]:
			_net._walk(end.commands.state.local_player_id, SecondCase.spot("pim"))
		var replies := _net._race(guest, late, &"breakfast_read", ["read_one"])
		if replies.size() != 2 or replies[0].ok == replies[1].ok or not _same(guest, "read_two") or not _same(late, "read_two"):
			return "The host should take only one reading: %s" % [replies]
		if _net._does(late, &"breakfast_answer", [2375.0, 12.0]) != "" or not _same(guest, "solved"):
			return "The late guest could not solve for everybody."
		var before := GameClock.elapsed_days
		if _net._does(guest, &"breakfast_answer", BreakfastCase.pair("rate")) == "" or GameClock.elapsed_days != before:
			return "A stale answer cost time."
		_net._walk(farm.local_player_id, SecondCase.spot("ondine"))
		farm.breakfast_talk("solved")
		return "" if _same(late, "told") and _same(guest, "told") else "Everyone should get breakfast.")
