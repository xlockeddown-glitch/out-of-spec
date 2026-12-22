extends RefCounted
## Something Knocks Back (slice 420) over a real connection, on the claim test's net: down the
## ladder and out again, two at once, a late joiner, and a load with somebody below.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HATCH: Vector2 = SticksCase.HATCH_AT

var _net: Net = Net.new()


func _call(farm: GameStateScript) -> void:
	farm.quest_state[SticksCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.quests_changed.emit()


func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


func _host_walkers() -> Node:
	return _net._host_end.commands.walkers


func _pose(cell: Vector2i) -> Array:
	var at: Vector3 = WalkArea.get_area(BShift.ID).cell_to_world(cell)
	return [at.x, at.y, at.z, 0.0, 0.0, BShift.ID]


## `end` asks at the hatch, and its first word from the room follows.
func _climb_down(end: Node, cell: Vector2i = WalkArea.get_area(BShift.ID).spawn_cell) -> String:
	_net._walk(_id(end), HATCH)
	var answer: Variant = _net._ask(end, &"sticks_step", ["enter", 0])
	if not answer is Dictionary or not answer.ok:
		return "The hatch said no: %s" % [answer]
	_say(end, cell)
	return "" if _host_walkers().is_in_area(_id(end), BShift.ID) and not _host_walkers().is_out(_id(end)) else "The host should have the guest below."


## What the host makes of a pose sent from the room.
func _say(end: Node, cell: Vector2i) -> void:
	_host_walkers().area_walked(_id(end), _pose(cell), Time.get_ticks_msec())


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.sticks_state == farm.sticks_state and copy.sticks_stage == farm.sticks_stage)


func _open(farm: GameStateScript, who: String) -> String:
	_call(farm)
	_net._walk(who, HATCH)
	var answer: Dictionary = farm.sticks_step("knock", 0, who)
	return "" if answer.ok else str(answer.line)


func test_two_guests_below_at_once_count_once() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			_net._walk(_id(end), HATCH)
		for job: String in ["knock", "wipe", "meet", "read", "say"]:
			var step: int = int(farm.sticks_state.get("step", 0))
			var first: String = "say_who" if job == "say" else job
			var answers: Array = _net._race(one, two, &"sticks_step", [first, step])
			var won: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.ok)
			var lost: Array = answers.filter(func(answer: Dictionary) -> bool: return not answer.ok)
			if answers.size() != 2 or won.size() != 1 or lost[0].line != SticksCase.line("moved_on") or farm.sticks_state.step != step + 1:
				return "%s at once should count once: %s" % [job, answers]
			if job == "knock":
				for end: Node in [one, two]:
					var why: String = _climb_down(end)
					if why != "":
						return why
				if not _host_walkers().is_in_area(_id(one), BShift.ID):
					return "Two players can be below at once."
		return "" if farm.sticks_stage == "greeted" and _same(one) and _same(two) else "Everyone should see the same tunnel."
	)


func test_a_guest_goes_in_and_out_on_foot() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		var walkers: Node = _host_walkers()
		_call(farm)
		_net._walk(who, HATCH)
		if _net._ask(guest, &"sticks_step", ["enter", 0]).ok:
			return "The hatch is shut until somebody knocks."
		_say(guest, Vector2i(2, 4))
		if walkers.is_in_area(who):
			return "A shut hatch let a guest in."
		if not _net._ask(guest, &"sticks_step", ["knock", 0]).ok:
			return "The guest should be able to knock."
		_say(guest, Vector2i(2, 4))
		if walkers.is_in_area(who):
			return "The guest has to ask at the hatch first."
		_net._walk(who, HATCH + Vector2(30, 0))
		if _net._ask(guest, &"sticks_step", ["enter", 1]).ok:
			return "The hatch is out of reach."
		if farm.sticks_stage != "knocked" or not _same(guest):
			return "The guest should see the open hatch."
		var why: String = _climb_down(guest)
		if why != "":
			return why
		_host_walkers()._hatch_pass.clear()
		_say(guest, Vector2i(2, 3))
		if not walkers.is_in_area(who):
			return "Walking about below needs no second pass."
		walkers.open_hatch(who)
		# Out again: the room's scene says it is gone, and the guest stands by the hatch.
		walkers.area_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, ""], Time.get_ticks_msec())
		if walkers.is_in_area(who) or not walkers.is_out_on_farm(who):
			return "The guest should stand by the hatch."
		var at: Vector2 = ClaimCase.foot_of(farm, who)
		if at.distance_to(SticksCase.DOOR_AT) > 0.1 or SticksCase.reach_problem(farm, who) != "":
			return "The guest came out at %s." % at
		_say(guest, Vector2i(2, 4))
		return "" if not walkers.is_in_area(who) else "The next climb needs a new word at the hatch."
	)


## The host drops a guest who goes silent. They are still in the room and must get back in.
func test_a_guest_who_goes_silent_below_comes_back_where_they_stood() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		var why: String = _open(farm, who)
		if why == "":
			why = _climb_down(guest)
		if why != "":
			return why
		_host_walkers().tick(Time.get_ticks_msec() + CoopWalkers.SILENT_MS + 1000)
		if _host_walkers().is_in_area(who):
			return "This test needs the host to lose the guest."
		_say(guest, BShift.CELLS["locker"])
		return "" if _host_walkers().is_in_area(who, BShift.ID) else "The guest should be back by the lockers."
	)


func test_a_late_guest_joins_with_somebody_below_and_a_load_keeps_them() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _open(farm, _id(guest))
		if why == "":
			why = _climb_down(guest)
		if why != "":
			return why
		if not farm.sticks_step("wipe", 1, _id(guest)).ok:
			return "The guest should wipe their boots."
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.sticks_state != farm.sticks_state or copy.sticks_stage != "knocked":
			return "The late guest should see the open hatch and the clean boots."
		why = _climb_down(late)
		if why != "" or not _net._ask(late, &"sticks_step", ["meet", 2]).ok:
			return "The late guest should go on from there. " + why
		# The host saves and loads with both below.
		var held: Dictionary = farm.sticks_state.duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		_host_walkers().forget()
		if why != "" or farm.sticks_state != held:
			return "The load lost the tunnel: " + why
		for end: Node in [guest, late]:
			_say(end, Vector2i(5, 3))
			if not _host_walkers().is_in_area(_id(end), BShift.ID):
				return "After a load the players below are still below."
		if not _net._ask(guest, &"sticks_step", ["read", 3]).ok or not _same(guest) or not _same(late):
			return "After a load the guest should go on."
		# One leaves the game from below. The host finishes alone.
		late.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "The late guest didn't leave."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		_host_walkers().enter_area(farm.local_player_id, BShift.ID)
		return "" if farm.sticks_step("say_lunch").ok and farm.sticks_stage == "greeted" else "The host should finish alone."
	)
