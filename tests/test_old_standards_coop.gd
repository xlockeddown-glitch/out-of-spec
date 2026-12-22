extends "res://tests/test_claim_coop.gd"
## R-1 Reads Light over a real connection: a guest and the host can each do every step.

const Rules: GDScript = preload("res://tests/test_old_standards.gd")


# The claim's own tests run in their own file.
func test_guest_plays_the_claim_through_the_host() -> String:
	return ""


func test_late_guest_sees_the_claim_and_never_the_secret() -> String:
	return ""


func test_two_players_at_once() -> String:
	return ""


func test_the_host_finishes_after_a_guest_leaves() -> String:
	return ""


func test_no_synced_field_list_names_the_secret() -> String:
	return ""


func _jobs(farm: GameStateScript) -> Array:
	OldStandards.ensure_secret(farm)
	var jobs: Array = [[&"old_std_hear", []]]
	for item: String in OldStandards.ITEMS:
		jobs.append_array([[&"old_std_run", [item, "a"]], [&"old_std_run", [item, "b"]], [&"old_std_call", [item, Rules.truth(farm, item)]]])
	return jobs + [[&"old_std_effect", ["heavy"]], [&"old_std_file", []]]


func _in_dome(farm: GameStateScript, players: Array) -> void:
	for id: String in players:
		farm.player_places[id] = [ZonePresence.DOME, 0]


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.old_std_state == farm.old_std_state and copy.old_std_stage == farm.old_std_stage)


## Alternate every job, then swap who starts, so each player does each step.
func test_guest_and_host_each_do_every_step() -> String:
	for first: int in 2:
		var why: String = _play(func(farm: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			Rules.found(farm)
			_in_dome(farm, _host_end.players)
			farm.old_std_quests()
			if not _synced(guest) or copy.old_std_stage != "ready":
				return "The guest should see the tray open."
			var jobs: Array = _jobs(farm)
			for i: int in jobs.size():
				var answer: Variant = _ask(guest, jobs[i][0], jobs[i][1]) if (i + first) % 2 == 0 \
						else farm.callv(jobs[i][0], jobs[i][1] + [farm.local_player_id])
				if not answer is Dictionary or not answer.ok or not _synced(guest):
					return "%s failed or did not reach the guest: %s" % [jobs[i], answer]
				if not copy.old_std_secret.is_empty():
					return "The guest has the secret after %s." % [jobs[i]]
			var filed_by: String = copy.local_player_id if (jobs.size() - 1 + first) % 2 == 0 else farm.local_player_id
			return "" if copy.old_std_stage == "done" and copy.old_std_state.by == filed_by and copy.quest_state.r1_reads_light.done >= 0 \
				else "It should end filed, by who filed it.")
		if why != "":
			return why
	return ""


func test_a_guests_wrong_call_is_checked_by_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.found(farm)
		_in_dome(farm, _host_end.players)
		farm.old_std_hear()
		farm.old_std_run("block", "a")
		farm.old_std_run("block", "b")
		var right: String = Rules.truth(farm, "block")
		var answer: Dictionary = _ask(guest, &"old_std_call", ["block", Rules.OTHER[right]])
		if answer.ok or not farm.old_std_state.calls.is_empty():
			return "The host should refuse a wrong call: %s" % answer
		if answer.keys().size() != 2:
			return "The answer holds only ok and a line: %s" % answer
		answer = _ask(guest, &"old_std_call", ["block", right])
		return "" if answer.ok and farm.old_std_state.calls.block == right else "The right one should do.")


## Two players press the same button at once: one pass, one time cost, one reading.
func test_two_players_at_once_and_a_late_guest() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		Rules.found(farm)
		_in_dome(farm, _host_end.players)
		farm.old_std_hear()
		var before: float = GameClock.elapsed_days
		var a: Array = _request(one, &"old_std_run", ["mass", "a"])
		var b: Array = _request(two, &"old_std_run", ["mass", "a"])
		if not _both(func() -> bool: return not a.is_empty() and not b.is_empty()):
			return "A pass got no answer."
		var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
		if not a[0].ok or a[0].line != b[0].line or absf(spent - OldStandards.hours_for("run")) > 0.01:
			return "The same pass twice at once is one pass: %s %s, %s h" % [a, b, spent]
		var late: Node = _join()
		return "" if late != null and late.commands.state.old_std_state == farm.old_std_state and late.commands.state.old_std_secret.is_empty() \
			else "A late guest should see the pass and no secret.")


func test_the_host_goes_on_after_a_guest_leaves_midway() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.found(farm)
		_in_dome(farm, _host_end.players)
		_ask(guest, &"old_std_hear")
		_ask(guest, &"old_std_run", ["mass", "a"])
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest should be gone."
		CoopSession.players.assign(_host_end.players)
		for item: String in OldStandards.ITEMS:
			var why: String = Rules.settle(farm, item)
			if why != "":
				return why
		return "" if farm.old_std_effect("heavy").ok and farm.old_std_file().ok else "The host should finish alone.")


func test_a_guest_outside_the_dome_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.found(farm)
		var answer: Variant = _ask(guest, &"old_std_hear")
		if not answer is Dictionary or answer.ok or farm.old_std_state != OldStandards.clean():
			return "The tray is in the dome: %s" % [answer]
		_in_dome(farm, _host_end.players)
		return "" if (_ask(guest, &"old_std_hear") as Dictionary).ok else "In the dome it should answer.")
