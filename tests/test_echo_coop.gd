extends "res://tests/coop_net.gd"
## The Singing Cave over a real connection (slice 462). A guest goes in, listens, marks,
## unlaces and has tea through the host, and never holds which curtain or which stone.

const NetTest: GDScript = preload("res://tests/test_nana_coop.gd")
const NanaTest: GDScript = preload("res://tests/test_nana_case.gd")
const EchoTest: GDScript = preload("res://tests/test_echo_case.gd")

var _net: RefCounted = NetTest.new()


func _host_walkers() -> Node:
	return _net._host_end.commands.walkers


static func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


static func _book(farm: Node) -> Dictionary:
	return EchoCase.of(farm.second_state)


## `who`'s screen says where they are in the cave, as it does over the wire.
func _say(who: String, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(SingingCave.ID).cell_to_world(cell)
	_host_walkers().area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, SingingCave.ID], Time.get_ticks_msec())


func _inside(end: Node) -> bool:
	return _host_walkers().is_in_area(_id(end), SingingCave.ID)


func _go_in(end: Node) -> String:
	var who: String = _id(end)
	_net._walk(who, EchoCase.mouth(_net._host_end.commands.state.second_state))
	var why: String = _net._does(end, &"echo_enter")
	if why != "":
		return why
	_say(who, SingingCave.SPAWN)
	return "" if _inside(end) else "Asked at the mouth, they should be inside."


## Puts `end`'s player at `cell`: they have walked there.
func _stand(end: Node, cell: Vector2i) -> void:
	EchoTest._at(_host_walkers(), cell, _id(end))


## Nana at Large is done and the cave asked for, on every copy.
func _found(farm: GameStateScript, guest: Node) -> String:
	var nana: RefCounted = NanaTest.new()
	nana._ask_for_it(farm)
	var why: String = nana._play(farm, _host_walkers(), "park")
	if why != "":
		return why
	if QuestEngine.update(farm, farm.players_present(), true, {}, EchoCase.QUESTS):
		farm.quests_changed.emit()
	if not _net._same(guest) or not EchoCase.open(guest.commands.state):
		return "The guest should see that somebody has to go in."
	return ""


## The guest holds no secret, and the host sends the same farm, whole or in part, wherever she is.
func _secret_hidden(farm: GameStateScript, guest: Node) -> String:
	if not (guest.commands.state as GameStateScript).second_secret.is_empty():
		return "The guest's copy holds the secret."
	if not farm.second_secret.has(EchoCase.KEY):
		return ""
	var real: Dictionary = farm.second_secret
	var whole: String = _net._sent(farm)
	var taken: Dictionary = FarmSync.snapshot(farm)
	var marks: Dictionary = FarmSync.marks_of(taken)
	if whole.contains("second_secret") or taken.has("second_secret") or whole.contains("\"salt\""):
		return "The sync sends the secret."
	for home: int in EchoCase.NOOKS:
		farm.second_secret = real.merged({ EchoCase.KEY: { "home": home, "salt": int(real[EchoCase.KEY].salt) + home + 1 } }, true)
		var other: String = _net._sent(farm)
		var now: Dictionary = FarmSync.marks_of(FarmSync.snapshot(farm))
		farm.second_secret = real
		if other != whole or now != marks:
			return "What the host sends should be the same wherever she is."
	var seen: Dictionary = _book(guest.commands.state)
	if int(seen.found) < 0 and int(seen.round) != -1:
		return "Which stone was shut is told only once she is found."
	return ""


## One right step by `end`, from its own copy. The test knows the answer; the copy must not.
func _step(end: Node, farm: GameStateScript) -> String:
	var seen: Dictionary = _book(end.commands.state)
	match EchoCase.step(seen):
		"door":
			return _go_in(end)
		"stones":
			for stone: int in EchoCase.STONES:
				_stand(end, SingingCave.STONES[stone])
				if (seen.heard[stone] as Array).is_empty():
					return _net._does(end, &"echo_listen", [stone])
				if int(seen.marks[stone]) == EchoCase.UNMARKED:
					return _net._does(end, &"echo_mark", [stone, 0])
		"curtains":
			# As a player does: the curtain two first pings agree on.
			for nook: int in EchoCase.NOOKS:
				if EchoCase.fits(seen, nook).size() >= 2:
					_stand(end, SingingCave.front(nook))
					return _net._does(end, &"echo_look", [nook])
		"tea":
			_stand(end, SingingCave.front(int(seen.found)))
			return _net._does(end, &"echo_tea")
		"home":
			_host_walkers().leave_area(_id(end))
			_net._walk(_id(end), EchoCase.NANA_AT)
			return _net._does(end, &"echo_home")
	return "Nothing to do at '%s': %s" % [EchoCase.step(seen), seen]


func _through(farm: GameStateScript, guest: Node, ends: Array) -> String:
	var why: String = _found(farm, guest)
	if why != "":
		return why
	for end: Node in ends:
		why = _go_in(end)
		if why != "":
			return why
	if not _net._same(guest):
		return "The guest fell behind at the door."
	var turn: int = 0
	var day: float = GameClock.elapsed_days
	while farm.echo_stage != "done":
		var now: String = farm.echo_stage
		why = _step(ends[turn % ends.size()], farm)
		turn += 1
		if why != "" or turn > 20:
			return "Turn %d at '%s': %s" % [turn, now, why]
		if not _net._same(guest):
			return "The guest fell behind at '%s'." % now
		why = _secret_hidden(farm, guest)
		if why != "":
			return "After '%s': %s" % [now, why]
	var copy: GameStateScript = guest.commands.state
	if GameClock.elapsed_days != day or not (_book(farm).looked as Array).is_empty():
		return "Trusting the first pings should find her at once."
	if copy.echo_stage != "done" or int(copy.quest_state[EchoCase.QUEST_ID].done) < 0 or not EchoCase.by_ship(copy.second_state):
		return "The guest should see her home."
	return "" if EchoCase.tea_pages(_book(copy)) == EchoCase.tea_pages(_book(farm)) else "Both should hear the same over tea."


func test_guest_plays_it_all() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest]))


func test_half_each_host_first() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [_net._host_end, guest]))


func test_half_each_guest_first() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String: return _through(farm, guest, [guest, _net._host_end]))


func test_the_host_checks_a_guest_too() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		var why: String = _found(farm, guest)
		if why != "":
			return why
		_net._walk(who, EchoCase.mouth(farm.second_state) + Vector2(EchoCase.MOUTH_REACH_M + 3.0, 0.0))
		if _net._does(guest, &"echo_enter") == "":
			return "A guest far from the mouth stays out."
		_say(who, SingingCave.SPAWN)
		if _inside(guest):
			return "Nobody is inside who never asked at the mouth."
		_net._walk(who, EchoCase.mouth(farm.second_state))
		if _net._does(guest, &"echo_listen", [0]) == "":
			return "Nobody listens from outside."
		why = _go_in(guest)
		if why != "":
			return why
		_stand(guest, SingingCave.STONES[0])
		for bad: Array in [[&"echo_listen", []], [&"echo_listen", ["a"]], [&"echo_listen", [0.5]], [&"echo_listen", [3]], [&"echo_listen", [1]], [&"echo_listen", [0, 0]], [&"echo_mark", [0, 0]],
				[&"echo_look", [0]], [&"echo_tea", []], [&"echo_home", []], [&"echo_enter", [1]]]:
			if _net._does(guest, bad[0], bad[1]) == "" or EchoCase.marked(_book(farm)) != 0 or not (_book(farm).heard[0] as Array).is_empty():
				return "This should be refused: %s" % [bad]
		if _net._does(guest, &"echo_listen", [0]) != "":
			return "By the stone, a guest can listen."
		for bad: Array in [[0, -2], [0, 50], [0, "x"], [0, 0.5], [0, null], [0]]:
			if _net._does(guest, &"echo_mark", bad) == "" or EchoCase.marked(_book(farm)) != 0:
				return "There is no such ping: %s" % [bad]
		return _secret_hidden(farm, guest) if _net._does(guest, &"echo_mark", [0, EchoCase.TOO_FAR]) == "" else "A guest may trust none of them."
	)


func test_a_guest_goes_out_goes_silent_and_comes_back() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = _id(guest)
		var why: String = _found(farm, guest)
		if why == "":
			why = _go_in(guest)
		if why != "":
			return why
		_host_walkers().tick(Time.get_ticks_msec() + CoopWalkers.SILENT_MS + 1000)
		if _inside(guest):
			return "This test needs the host to lose the guest."
		_say(who, SingingCave.STONES[1])
		if not _inside(guest):
			return "A guest who went quiet should be back where they stood."
		_host_walkers().area_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, ""], Time.get_ticks_msec())
		if not _host_walkers().is_out_on_farm(who):
			return "The guest should stand at the mouth."
		var out: float = ClaimCase.foot_of(farm, who).distance_to(EchoCase.mouth(farm.second_state))
		if out > EchoCase.MOUTH_REACH_M:
			return "The guest came out %s m from the mouth." % out
		_say(who, SingingCave.SPAWN)
		if _inside(guest):
			return "Back in is by asking at the mouth."
		return _go_in(guest)
	)


func test_a_late_guest_and_a_load_with_somebody_inside() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var why: String = _found(farm, guest)
		if why == "":
			why = _go_in(guest)
		if why != "" or not _net._same(guest):
			return "The guest should be in: " + why
		for turn: int in 3:
			why = _step(guest, farm)
			if why != "" or not _net._same(guest):
				return "The guest should get as far as the second stone: " + why
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		if _book(late.commands.state) != _book(farm):
			return "The late guest should see what has been heard."
		why = _go_in(late)
		if why != "":
			return why
		var held: Dictionary = farm.second_state.duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		_host_walkers().forget()
		if why != "" or farm.second_state != held:
			return "The load lost the cave: " + why
		for end: Node in [guest, late]:
			_say(_id(end), SingingCave.STONES[1])
			if not _inside(end):
				return "After a load the players inside are still inside."
		if not _net._same(guest) or not _net._same(late):
			return "A guest fell behind."
		while farm.echo_stage != "tea":
			why = _step(late, farm)
			if why != "" or not _net._same(late):
				return "The late guest should go on: " + why
		return _secret_hidden(farm, late)
	)


func test_two_at_once_find_her_once() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var why: String = _found(farm, one)
		var two: Node = _net._join()
		if why != "" or two == null:
			return "The second guest got no farm. " + why
		CoopSession.players.assign(_net._host_end.players)
		for end: Node in [one, two]:
			why = _go_in(end)
			if why != "":
				return why
		var won: Callable = func(said: Dictionary) -> bool: return said.ok
		for end: Node in [one, two]:
			_stand(end, SingingCave.STONES[0])
		if _net._race(one, two, &"echo_listen", [0], [0]).filter(won).size() != 2 or _net._race(one, two, &"echo_mark", [0, 0], [0, 1]).filter(won).size() != 2 or int(_book(farm).marks[0]) != 1:
			return "Both may listen and mark, and the last mark stands."
		_net._does(one, &"echo_mark", [0, 0])
		while farm.echo_stage != "curtains":
			if not _net._same(one) or _step(one, farm) != "":
				return "The first guest should get to the curtains."
		if not _net._same(one) or not _net._same(two):
			return "A guest fell behind."
		var home: int = int(farm.second_secret[EchoCase.KEY].home)
		for end: Node in [one, two]:
			_stand(end, SingingCave.front(home))
		if _net._race(one, two, &"echo_look", [home], [home]).filter(won).size() != 1 or int(_book(farm).found) != home:
			return "Two at one curtain find her once."
		if _net._race(one, two, &"echo_tea").filter(won).size() != 1 or farm.echo_stage != "home":
			return "Tea is drunk once."
		return ""
	)


func test_the_new_commands_are_listed() -> String:
	for action: StringName in [&"echo_enter", &"echo_listen", &"echo_mark", &"echo_look", &"echo_tea", &"echo_home"]:
		if action not in FarmCommands.ACTIONS:
			return "%s should be a command." % action
	return "" if &"echo_enter" in CoopWalkers.ON_FOOT and &"echo_home" in CoopWalkers.ON_FOOT else "Going in and coming home are done on foot."
