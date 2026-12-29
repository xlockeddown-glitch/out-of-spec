extends "res://tests/test_curio_coop.gd"
## Shared Hullabaloo Run commands through the same real connection and sync as the bench.


func _run_same(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.hullabaloo_state == farm.hullabaloo_state and copy.quest_state == farm.quest_state)


func _land_run(farm: GameStateScript, ids: Array[String]) -> void:
	farm.shuttle_licensed = true
	farm._count_quest_action(ids[0], farm.REACHED_PREFIX + Shuttle.PHOBOS)
	farm._deliver_leaflet()
	farm._count_quest_action(ids[0], farm.REACHED_PREFIX + Shuttle.HULLABALOO)
	for id: String in ids:
		farm.player_places[id] = [Shuttle.HULLABALOO, 0]
	HullabalooCase.notice(farm)


func test_guest_can_do_the_whole_run() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		var at: float = GameClock.elapsed_days
		var credits: int = farm.credits
		var heard: Array[int] = [0]
		copy.hullabaloo_changed.connect(func() -> void: heard[0] += 1)
		var early: Variant = _ask(guest, &"hullabaloo_test", ["gray", "two_baths", 20.0])
		if not early is Dictionary or not early.get("refused", false) or GameClock.elapsed_days != at:
			return "A guest at home cannot use the bench."
		_land_run(farm, [gid, hid])
		if not _run_same(guest):
			return "The landing must sync."
		for action: Array in [[&"hullabaloo_talk", ["bunting"], "met_bunting"], [&"hullabaloo_talk", ["otto"], "met_otto"], [&"hullabaloo_talk", ["fizz"], "sampled"], [&"hullabaloo_take", ["whisperer"], "read_two"], [&"hullabaloo_test", ["whisperer", "two_baths", 20.0], "solved"], [&"hullabaloo_talk", ["fizz"], "told_fizz"], [&"hullabaloo_talk", ["otto"], "three_boxes"], [&"hullabaloo_test", ["clock", "two_runs", 259.0], "three_boxes"], [&"hullabaloo_test", ["scale", "five_weighings", 0.412], "clock_done"], [&"hullabaloo_test", ["gray", "two_baths", 20.0], "gray_done"], [&"hullabaloo_take", ["shelf"], "shelved"]]:
			var said: Variant = _ask(guest, action[0], action[1])
			if farm.hullabaloo_stage != action[2] or not _run_same(guest):
				return "%s: %s, stage %s" % [action, said, farm.hullabaloo_stage]
			if said is Dictionary and not said.get("right", false):
				return "%s was refused: %s" % [action, said]
		if heard[0] < 1 or copy.credits != credits or not HullabalooCase.shelf(copy.hullabaloo_state).get("lives_up", false):
			return "The guest sees changes, the stamp and the same wallet."
		return "")


func test_two_players_answer_the_same_gadget_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var second: Node = _join()
		if second == null:
			return "Second guest did not join."
		CoopSession.players.assign(_host_end.players)
		var one: String = guest.commands.state.local_player_id
		var two: String = second.commands.state.local_player_id
		_land_run(farm, [one, two])
		farm.hullabaloo_state = { "stage": "read_two", "clock_done": false }
		if not _run_same(guest) or not _run_same(second):
			return "The shared stage did not reach both guests."
		var at: float = GameClock.elapsed_days
		var wrong: Variant = _ask(guest, &"hullabaloo_test", ["whisperer", "two_baths", 20.10])
		if not wrong is Dictionary or wrong.get("right", true) or wrong.get("mistake") != "offset_only" or not is_equal_approx(GameClock.elapsed_days - at, 1.0 / 24.0):
			return "The guest's wrong answer costs exactly one hour."
		at = GameClock.elapsed_days
		for link: Dictionary in _host_end._links.values():
			link["tokens"] = float(SessionScript.BURST)
		var first: Array = _request(guest, &"hullabaloo_test", ["whisperer", "two_baths", 20.0])
		for link: Dictionary in _host_end._links.values():
			link["tokens"] = float(SessionScript.BURST)
		var other: Array = _request(second, &"hullabaloo_test", ["whisperer", "two_baths", 20.0])
		if not _both(func() -> bool: return not first.is_empty() and not other.is_empty()):
			return "Both requests need an answer."
		if not first[0] is Dictionary or not other[0] is Dictionary or first[0].get("right", false) == other[0].get("right", false):
			return "Exactly one player solves the shared gadget: %s %s" % [first, other]
		if GameClock.elapsed_days != at or farm.hullabaloo_stage != "solved" or not _run_same(guest) or not _run_same(second):
			return "Both see the same solved stage, with no second charge."
		return "")


func test_a_guests_normal_talk_with_bunting_syncs() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = guest.commands.state.local_player_id
		_land_run(farm, [gid])
		if not _run_same(guest):
			return "The landing must sync."
		var said: Variant = _ask(guest, &"talk_to_npc", [Hullabaloo.BUNTING])
		if said != "" or not farm.talked_today(Hullabaloo.BUNTING, gid) or farm.hullabaloo_stage != "landed" or not _run_same(guest):
			return "The guest's daily hello should leave the welcome: %s" % said
		said = _ask(guest, &"hullabaloo_talk", [Hullabaloo.BUNTING])
		if said != HullabalooCase.line("bunting_landed") or farm.hullabaloo_stage != "met_bunting" or not _run_same(guest):
			return "The welcome did not reach the guest: %s" % said
		return "")


func test_buntings_welcome_counts_only_the_guests_hello_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		var hid: String = farm.local_player_id
		_land_run(farm, [gid, hid])
		if not _run_same(guest) or farm.talked_today(Hullabaloo.BUNTING, gid):
			return "The guest should land without a hello."
		for action: StringName in [&"hullabaloo_talk", &"talk_to_npc"]:
			var said: Variant = _ask(guest, action, [Hullabaloo.BUNTING])
			var expected: String = HullabalooCase.line("bunting_landed") if action == &"hullabaloo_talk" else ""
			if said != expected or farm.hullabaloo_stage != "met_bunting" or not _run_same(guest):
				return "Unexpected answer or stage after %s: %s" % [action, said]
			for side: GameStateScript in [farm, copy]:
				if not side.talked_today(Hullabaloo.BUNTING, gid) or side.action_count("talk_npc", gid) != 1:
					return "The guest should have one daily hello after %s." % action
				if side.talked_today(Hullabaloo.BUNTING, hid) or side.action_count("talk_npc", hid) != 0:
					return "The guest's hello counted for the host."
				if side.bunting_caller != gid:
					return "Both farms should remember who got the welcome."
		return "")
