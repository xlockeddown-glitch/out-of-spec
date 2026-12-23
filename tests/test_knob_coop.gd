extends "res://tests/test_hullabaloo_run_coop.gd"
## Real links, including the shared clock on a late arrival. The inherited
## _ask refills each link's tokens before each request.

const Dial := preload("res://tests/test_knob_case.gd")


func test_guest_does_every_step_and_a_late_guest_sees_the_hour_end() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who := copy.local_player_id
		Dial.offer(farm)
		if not _run_same(guest):
			return "Offer did not sync."
		FarmCommands.guest = true
		var local := copy.knob_start(who)
		FarmCommands.guest = false
		if local == "" or copy.knob_stage != "":
			return "Guest started the quest without the host."
		var at := GameClock.elapsed_days
		if _ask(guest, &"knob_start") != "" or not _run_same(guest):
			return "Pru did not agree."
		var away: Variant = _ask(guest, &"knob_read", [1])
		if not away is Dictionary or away.get("reason") != KnobCase.line("near") or at != GameClock.elapsed_days:
			return "Only the window can give a reading."
		Dial.window(farm, who)
		for row: Array in [[&"knob_read", [5], "asked"], [&"knob_read", [2], "asked"], [&"knob_read", [4], "asked"],
				[&"knob_read", [1], "asked"], [&"knob_read", [3], "dial_read"], [&"knob_predict", [32.0], "doubled"],
				[&"knob_label", [64.0], "doubled"], [&"knob_log", [7], "dial_labelled"], [&"knob_turn", [], "honest_hour"]]:
			var reply: Variant = _ask(guest, row[0], row[1])
			if not reply is Dictionary or not reply.get("right", false) or farm.knob_stage != row[2] or not _run_same(guest):
				return "Lost %s: %s" % [row, reply]
		var late := _join()
		if late == null or not KnobCase.honest(late.commands.state.hullabaloo_state, _days[late]):
			return "The late guest missed the Honest Hour."
		var arrival: float = _days[late]
		CoopSession.players.assign(_host_end.players)
		for pick: Array in [["plain", ""], ["festival", "plain"]]:
			var answer: Variant = _ask(guest, &"knob_choose", pick)
			if not answer is Dictionary or not answer.get("right", false) or not _run_same(guest) or not _run_same(late):
				return "Both guests must see the chosen edition: %s" % [answer]
		var stale: Variant = _ask(guest, &"knob_choose", ["plain", ""])
		if not stale is Dictionary or not stale.get("refused", false) or GameClock.elapsed_days != at:
			return "A late confirmation replaced the first."
		GameClock.advance(1.1 / 24.0)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return _days[late] >= farm.hullabaloo_state.knob.until):
			return "The clock did not reach the late guest."
		if KnobCase.honest(late.commands.state.hullabaloo_state, _days[late]) or not QuestEngine.is_done(copy, KnobCase.QUEST_ID):
			return "The guest missed the end or the reward."
		return _late_view(late.commands.state.hullabaloo_state, arrival, _days[late]))


## Drive the same hub refresh as a guest, using only the clock packets the
## late link saw. Its local clock never sent a morning signal.
func _late_view(state: Dictionary, arrival: float, after: float) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var picking := tree.root.physics_object_picking
	var hub := (load(SceneSwitcher.HULLABALOO_SCENE) as PackedScene).instantiate() as HullabalooHub
	tree.root.add_child(hub)
	var setting := GameSettings.comic_look()
	hub._field(state, arrival, true)
	var soft := not hub.look.visible and hub.look._amount == 0.0
	hub._field(state, after)
	if hub.look._ramp != null:
		hub.look._ramp.custom_step(KnobCase.num("fade_seconds") + 0.1)
	var restored := hub.look.visible == (setting != ComicLook.Level.OFF) and GameSettings.comic_look() == setting
	hub.free()
	tree.root.physics_object_picking = picking
	return "" if soft and restored else "The late guest saw the wrong picture."


func _send_dial(end: Node) -> Array:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	return _request(end, &"knob_predict", [32.0])


func test_two_answers_and_one_time_charge_for_a_prior_slip() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var friend := _join()
		if friend == null:
			return "No second player."
		CoopSession.players.assign(_host_end.players)
		Dial.measured(farm, guest.commands.state.local_player_id)
		Dial.window(farm, friend.commands.state.local_player_id)
		if not _run_same(guest) or not _run_same(friend):
			return "The shared question never arrived."
		var before := GameClock.elapsed_days
		for bad: Array in [[], [32], ["32"], [32.0, farm.local_player_id]]:
			_ask(guest, &"knob_predict", bad)
		if GameClock.elapsed_days != before or farm.knob_stage != "dial_read":
			return "A malformed request changed time or the stage."
		var slip: Variant = _ask(guest, &"knob_predict", [24.6])
		if not slip is Dictionary or slip.get("mistake") != "last" or not is_equal_approx(GameClock.elapsed_days - before, KnobCase.num("wrong_minutes") / 1440.0):
			return "The host missed the guest's slip."
		before = GameClock.elapsed_days
		var first := _send_dial(guest)
		var second := _send_dial(friend)
		if not _both(func() -> bool: return not first.is_empty() and not second.is_empty()):
			return "Both players need replies."
		var answers := [first[0], second[0]]
		if answers.filter(func(r: Dictionary) -> bool: return r.get("right", false)).size() != 1 or not answers.any(func(r: Dictionary) -> bool: return r.get("reason") == KnobCase.line("already")):
			return "One answer should be politely declined."
		if GameClock.elapsed_days != before or farm.knob_stage != "doubled" or not _run_same(guest) or not _run_same(friend):
			return "The same step must move both players on, free."
		return "")
