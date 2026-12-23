extends "res://tests/test_hullabaloo_run_coop.gd"
## Exercise the real host, connections, snapshots and replies with the town's network fixture.

const Duel := preload("res://tests/test_loud_case.gd")


func _appearance(farm: Node, guest: Node, expected: int) -> String:
	var host := BigLoud.new()
	var late := BigLoud.new()
	var drops: Array[String] = []
	late.panel_fell.connect(func(panel: String) -> void: drops.append(panel))
	var copy: Node = guest.commands.state
	host.pose(farm.loud_stage, BigLoud.shared_seconds())
	late.pose(copy.loud_stage, float(_days[guest]) * GameClock.seconds_per_day)
	var good: bool = late.transform.is_equal_approx(host.transform) and drops.is_empty() and late._sign.visible == (farm.loud_stage == "shrunk")
	good = good and late._panels.filter(func(panel: Node3D) -> bool: return panel.visible).size() == expected
	good = good and is_equal_approx(late._figure.scale.y * LoudCase.num("tall_m"), BigLoud.height_m(farm.loud_stage))
	host.free()
	late.free()
	return "" if good else "Wrong place, panels or height at %s." % farm.loud_stage


func test_guest_does_each_step_and_late_arrivals_see_the_same_duel() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who := copy.local_player_id
		Duel.offer(farm)
		if not _run_same(guest):
			return "The guest never saw the offer."
		var before := GameClock.elapsed_days
		FarmCommands.guest = true
		var local := copy.loud_lend(who)
		FarmCommands.guest = false
		if local == "" or copy.loud_stage != "":
			return "A guest lent itself the meter."
		for step: Array in [[&"loud_lend", [], "lent"], [&"loud_correct", [-2.0], "checked"], [&"loud_level", [100.0], "measured"],
				[&"loud_power", [10000], "powered"], [&"loud_crowd", [81.9], "verdict"], [&"loud_show", [], "shrunk"]]:
			if step[0] in [&"loud_level", &"loud_crowd"]:
				var away: Variant = _ask(guest, step[0], step[1])
				if not away is Dictionary or not away.get("refused", false):
					return "The host allowed a reading away from the mark."
				# A guest's own steps, as the host hears them.
				var mark := HullabalooTown.spot(BigLoud.near_mark() if step[0] == &"loud_level" else BigLoud.far_mark())
				var walkers: Node = farm._walkers()
				walkers.on_moon.erase(who)
				walkers._moon_walked(who, [mark.x, mark.y, mark.z, 0.0, 0.0, walkers.moon_tag(Shuttle.HULLABALOO)], Time.get_ticks_msec())
				if not walkers.on_moon.has(who):
					return "The host did not hear the guest walk to the mark."
			var answer: Variant = _ask(guest, step[0], step[1])
			if farm.loud_stage != step[2] or not _run_same(guest) or GameClock.elapsed_days != before:
				return "Guest step %s: %s" % [step, answer]
			if step[2] in ["measured", "shrunk"]:
				var late := _join()
				if late == null or late.commands.state.loud_stage != step[2]:
					return "A late guest missed %s." % step[2]
				var why := _appearance(farm, late, 2 if step[2] == "measured" else 0)
				if why != "":
					return why
		return "" if QuestEngine.is_done(copy, LoudCase.QUEST_ID) else "The guest missed the reward.")


func _send(end: Node) -> Array:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	return _request(end, &"loud_correct", [-2.0])


func test_only_the_first_answer_counts() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var friend := _join()
		if friend == null:
			return "Second player could not join."
		CoopSession.players.assign(_host_end.players)
		Duel.offer(farm)
		if farm.loud_lend(farm.local_player_id) != "" or not _run_same(guest) or not _run_same(friend):
			return "Both players need the same question."
		var before := GameClock.elapsed_days
		for bad: Array in [[], [2], ["2"], [2.0, farm.local_player_id]]:
			_ask(guest, &"loud_correct", bad)
		if before != GameClock.elapsed_days or farm.loud_stage != "lent":
			return "Malformed requests must be free."
		var wrong: Variant = _ask(friend, &"loud_correct", [2.0])
		if not wrong is Dictionary or wrong.get("mistake") != "sign" or not is_equal_approx(GameClock.elapsed_days - before, 1.0 / 24.0):
			return "The host must judge and charge the friend's slip."
		before = GameClock.elapsed_days
		var a := _send(guest)
		var b := _send(friend)
		if not _both(func() -> bool: return not a.is_empty() and not b.is_empty()):
			return "Two players must get two replies."
		var answers := [a[0], b[0]]
		if not answers.all(func(reply: Variant) -> bool: return reply is Dictionary):
			return "Wrong replies %s." % [answers]
		if answers.filter(func(reply: Dictionary) -> bool: return reply.get("right", false)).size() != 1 or not answers.any(func(reply: Dictionary) -> bool: return reply.get("reason") == LoudCase.line("already")):
			return "Exactly one answer should be politely declined."
		if GameClock.elapsed_days != before or farm.loud_stage != "checked" or not _run_same(guest) or not _run_same(friend):
			return "The same panel should come down for both players, once."
		return "")
