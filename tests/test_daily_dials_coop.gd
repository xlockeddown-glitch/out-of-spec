extends RefCounted

const Farm := preload("res://scripts/autoload/GameState.gd")
const Jobs := preload("res://tests/test_small_daily_jobs_coop.gd")
const Net := preload("res://tests/test_claim_coop.gd")
const ID: String = "camp_glass"
const ACTION: StringName = &"read_dial"
const AT := Vector2(-89.2, -4.1)
var jobs := Jobs.new()
var net: Net = jobs._net

func test_two_readers_then_a_late_joiner_and_the_host() -> String:
	return net._play(func(farm: Farm, one: Node) -> String:
		var two: Node = net._join()
		if two == null:
			return "No second reader."
		CoopSession.players.assign(net._host_end.players)
		farm.groundfall_state = preload("res://tests/test_ring_case.gd").LANDED.duplicate(true)
		farm.groundfall_changed.emit()
		var a: String = one.commands.state.local_player_id
		var b: String = two.commands.state.local_player_id
		var args: Array = [ID, 7, DailyDials.reading(farm.world_seed, DailyDials.row(ID), 7)]
		for who: String in [a, b, farm.local_player_id]:
			net._walk(who, AT)
		var replies: Array = jobs._race(one, two, ACTION, args)
		if replies.size() != 2 or not replies[0].ok or not replies[1].ok:
			return "One friend used up the other's reading. %s" % [replies]
		if farm.skill_xp("uncertainty") != 0 or not farm.read_dial(ID, 7, args[2]).ok:
			return "The host lost a turn."
		for who: String in [a, b, farm.local_player_id]:
			if farm.skill_xp("uncertainty", who) != 15 or farm.dial_days.get(who, {}).get(ID) != 7:
				return "Missing entry for " + who
		net._now += 1000000
		net._host_sync.tick(net._now)
		if not net._both(func() -> bool: return one.commands.state.dial_days == farm.dial_days and two.commands.state.player_skill_xp == farm.player_skill_xp):
			return "A guest missed a reading or XP."
		var late: Node = net._join()
		if late == null or late.commands.state.dial_days != farm.dial_days:
			return "Late reader missed the book."
		CoopSession.players.assign(net._host_end.players)
		net._walk(late.commands.state.local_player_id, AT)
		return "" if net._ask(late, ACTION, args).ok else "The new reader could not write.")

func test_forged_and_misplaced_answers_are_free() -> String:
	return net._play(func(farm: Farm, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var right: int = DailyDials.reading(farm.world_seed, DailyDials.row(ID), 7)
		var args: Array = [ID, 7, right]
		net._walk(who, AT)
		var why: String = jobs._free(farm, guest, ACTION, args)
		farm.groundfall_state = preload("res://tests/test_ring_case.gd").LANDED.duplicate(true)
		for bad: Array in [["unknown", 7, right], [ID, 8, right], [ID, 7, 1000]]:
			why += jobs._free(farm, guest, ACTION, bad)
		if net._ask(guest, ACTION, [ID, 6, right]).line != DailyDials.line("fresh"):
			return "Yesterday needs a kind word."
		if net._host_end.commands.problem(ACTION, args + [farm.local_player_id]) == "" or farm.read_dial(ID, 7, right, "fake").ok:
			return "A player could be forged."
		net._walk(who, AT + Vector2.RIGHT * 5)
		why += jobs._free(farm, guest, ACTION, args)
		jobs._stand(who, QuietHouse.ID, QuietHouse.CELLS.board)
		why += jobs._free(farm, guest, ACTION, args)
		return why if farm.dial_days.is_empty() else "A refused answer wrote a day.")
