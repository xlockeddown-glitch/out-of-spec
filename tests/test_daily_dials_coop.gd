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

func test_a_guest_reads_the_three_rooms() -> String:
	return net._play(func(farm: Farm, guest: Node) -> String:
		var dials := preload("res://tests/test_daily_dials.gd").new()
		dials._open(farm)
		farm.hut_state = _hut_done()
		if HutCase.problem(farm.hut_state) != "":
			return "Not a hut a guest can load."
		var who: String = guest.commands.state.local_player_id
		var paid: int = 0
		for id: String in dials.STAND:
			var row: Dictionary = DailyDials.row(id)
			var at: Vector3 = dials.STAND[id]
			var args: Array = [id, 7, DailyDials.reading(farm.world_seed, row, 7)]
			net._host_end.commands.walkers.enter_area(who, row.place, [at.x + 6.0, at.y, at.z, 0.0, 0.0])
			if net._ask(guest, ACTION, args).ok:
				return "Read from across the room: " + id
			net._host_end.commands.walkers.enter_area(who, row.place, [at.x, at.y, at.z, 0.0, 0.0])
			var reply: Dictionary = net._ask(guest, ACTION, args)
			paid += 15
			if not reply.ok or farm.dial_days.get(who, {}).get(id) != 7 or farm.skill_xp("uncertainty", who) != paid:
				return "The guest was refused in %s. %s" % [id, reply]
		return "")


## A finished snow hut that a guest's copy takes.
func _hut_done() -> Dictionary:
	var soup: float = HutCase.num("TIN_MIN") + HutCase.num("SOUP_MIN") + 0.001
	var tins: Array = [HutCase.num("TIN_MIN") + HutCase.num("TEA_MIN"), HutCase.num("TIN_MIN") + HutCase.num("SCREWS_MIN")]
	while tins.size() < HutCase.TINS:
		tins.append(soup)
	var full: float = HutCase.num("BAG_L") * HutCase.num("BAGS")
	var step: int = int(HutCase.num("SIGNAL_STEP"))
	var level: int = ceili(HutCase.num("SIGNAL_LOW") / step) * step
	var state: Dictionary = HutCase.clean()
	state.merge({"begun": true, "scale": HutCase.num("ZERO_MIN"), "looked": true, "zeroed": true,
		"tin": HutCase.num("TIN_MIN"), "tins": tins, "odd": [0, 1], "soup": true, "duct": true, "air": true,
		"times": {"five": full / HutCase.num("BLOCKED_MAX"), "five_clear": full / HutCase.num("CLEAR_MAX")},
		"dish": 10, "signal": level, "marks": [[0, level], [10, level]], "locked": true, "done": 1, "by": "player_1"}, true)
	return state
