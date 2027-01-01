extends RefCounted
## The Quiet House (slice 422) over a real connection, on the claim test's net: in at the door
## and out again, two at once, a late joiner, and a load with somebody inside.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const DOOR: Vector2 = QuietCase.HATCH_AT

var _net: Net = Net.new()


func _invite(farm: GameStateScript) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
	for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
		farm.quest_state[quest] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.quests_changed.emit()


func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


func _host_walkers() -> Node:
	return _net._host_end.commands.walkers


## What the host makes of a pose sent from the room.
func _say(end: Node, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(QuietHouse.ID).cell_to_world(cell)
	_host_walkers().area_walked(_id(end), [at.x, at.y, at.z, 0.0, 0.0, QuietHouse.ID], Time.get_ticks_msec())


func _inside(end: Node) -> bool:
	return _host_walkers().is_in_area(_id(end), QuietHouse.ID)


## `end` asks at the door, and its first word from the room follows.
func _go_in(end: Node) -> String:
	_net._walk(_id(end), DOOR)
	var answer: Variant = _net._ask(end, &"quiet_step", ["enter", 0])
	if not answer is Dictionary or not answer.ok:
		return "The door said no: %s" % [answer]
	_say(end, WalkArea.get_area(QuietHouse.ID).spawn_cell)
	return "" if _inside(end) and not _host_walkers().is_out(_id(end)) else "The host should have the guest inside."


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.quiet_state == farm.quiet_state and copy.quiet_stage == farm.quiet_stage)


func test_two_guests_inside_at_once_count_once() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_invite(farm)
		for end: Node in [one, two]:
			var why: String = _go_in(end)
			if why != "":
				return why
		# The same press from both at once, then a wrong answer from both, then the right ones.
		for args: Array in [["look"], ["meet"], ["eat"], ["count"], ["ask"], ["ask"], ["watch"], ["m4"], ["m2"], ["m1"], ["dead", 100], ["dead", 200], ["most", 5000], ["alarm", 4000]]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 8.0)
			var from: float = GameClock.elapsed_days
			var step: int = int(farm.quiet_state.get("step", 0))
			var action: StringName = &"quiet_answer" if args.size() == 2 else &"quiet_step"
			var answers: Array = _net._race(one, two, action, args + [step])
			var counted: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.has("sound"))
			var late: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.line == QuietCase.line("moved_on"))
			if answers.size() != 2 or counted.size() != 1 or late.size() != 1 or farm.quiet_state.step != step + 1:
				return "%s at once should count once: %s" % [args, answers]
			var hours: float = (GameClock.elapsed_days - from) * GameClock.HOURS_PER_DAY
			if absf(hours - (1.0 if args == ["dead", 100] else 0.0)) > 0.01:
				return "%s at once took %s h." % [args, hours]
		return "" if farm.quiet_stage == "alarm_set" and _same(one) and _same(two) else "Everyone should see the same house."
	)


func test_a_guest_goes_in_and_out_on_foot() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		var walkers: Node = _host_walkers()
		_net._walk(who, DOOR)
		if _net._ask(guest, &"quiet_step", ["enter", 0]).ok:
			return "There is no door before the invitation."
		_invite(farm)
		_say(guest, Vector2i(2, 4))
		if _inside(guest):
			return "The guest has to ask at the door first."
		_net._walk(who, DOOR + Vector2(30, 0))
		if _net._ask(guest, &"quiet_step", ["enter", 0]).ok:
			return "The door is out of reach."
		if _net._ask(guest, &"quiet_step", ["look", 0]).ok:
			return "Nobody reads the wall from outside."
		var why: String = _go_in(guest)
		if why != "":
			return why
		if not _net._ask(guest, &"quiet_step", ["look", 0]).ok or not _same(guest) or guest.commands.state.quiet_stage != "arrived":
			return "The guest should read the wall and see that it counted."
		_say(guest, Vector2i(4, 3))
		if not _inside(guest):
			return "Walking about inside needs no second pass."
		var made := MoonMeetings.plan(farm.world_seed, "slipper_hedgehog", GameClock.get_day_index(), 0)
		var said: Variant = _net._ask(guest, &"meet_moon_animal", ["slipper_hedgehog", GameClock.get_day_index(), 0, made.answer])
		if not str(said).begins_with(made.line) or not farm.met_today("slipper_hedgehog", who):
			return "The hedgehog does not know the guest: %s" % [said]
		# Out again: the room's scene says it is gone, and the guest stands by the door.
		walkers.area_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, ""], Time.get_ticks_msec())
		if walkers.is_in_area(who) or not walkers.is_out_on_farm(who):
			return "The guest should stand by the door."
		var at: Vector2 = ClaimCase.foot_of(farm, who)
		if at.distance_to(QuietCase.DOOR_AT) > 0.1 or QuietCase.reach_problem(farm, who) != "":
			return "The guest came out at %s." % at
		return _go_in(guest)
	)


## The host drops a guest who goes silent. They are still in the room and must get back in.
func test_a_guest_who_goes_silent_inside_comes_back_where_they_stood() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_invite(farm)
		var why: String = _go_in(guest)
		if why != "":
			return why
		_host_walkers().tick(Time.get_ticks_msec() + CoopWalkers.SILENT_MS + 1000)
		if _inside(guest):
			return "This test needs the host to lose the guest."
		_say(guest, QuietHouse.CELLS["meter"])
		return "" if _inside(guest) else "The guest should be back by the meter."
	)


func test_a_late_guest_joins_with_somebody_inside_and_a_load_keeps_them() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_invite(farm)
		var why: String = _go_in(guest)
		if why != "":
			return why
		for step: int in 7:
			if not farm.quiet_step(["look", "meet", "eat", "count", "ask", "ask", "watch"][step], step, _id(guest)).ok:
				return "The guest should get as far as the meter."
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.quiet_state != farm.quiet_state or copy.quiet_stage != "watch":
			return "The late guest should see how far the others got."
		why = _go_in(late)
		if why != "" or not _net._ask(late, &"quiet_step", ["m2", 7]).ok:
			return "The late guest should go on from there. " + why
		# The host saves and loads with both inside.
		var held: Dictionary = farm.quiet_state.duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		_host_walkers().forget()
		if why != "" or farm.quiet_state != held:
			return "The load lost the house: " + why
		for end: Node in [guest, late]:
			_say(end, Vector2i(5, 3))
			if not _inside(end):
				return "After a load the players inside are still inside."
		if not _net._ask(guest, &"quiet_step", ["m4", 8]).ok or not _same(guest) or not _same(late):
			return "After a load the guest should go on."
		# One leaves the game from inside. The host finishes alone.
		late.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "The late guest didn't leave."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		_host_walkers().enter_area(farm.local_player_id, QuietHouse.ID)
		var all: bool = farm.quiet_step("m1").ok and farm.quiet_answer("dead", 200).ok and farm.quiet_answer("most", 5000).ok and farm.quiet_answer("alarm", 4000).ok
		return "" if all and farm.quiet_stage == "alarm_set" else "The host should finish alone."
	)
