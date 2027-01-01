extends "res://tests/test_claim_coop.gd"
## Give or Take, part 1 over a real connection: a guest and the host can each do every step.

const Rules: GDScript = preload("res://tests/test_chet_case.gd")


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


func _in_dome(farm: GameStateScript, players: Array) -> void:
	for id: String in players:
		farm.player_places[id] = [ZonePresence.DOME, 0]


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.chet_state == farm.chet_state and copy.chet_stage == farm.chet_stage)


## Alternate every step, then swap who starts, so each player does each step. The lever is
## pulled by one and answered by the other half way.
func test_guest_and_host_each_do_every_step() -> String:
	var steps: Array = Rules.STEPS.duplicate()
	steps.insert(5, ["chet_lever", []])
	steps.insert(6, ["chet_hear", []])
	for first: int in 2:
		var why: String = _play(func(farm: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			Rules.open_call(farm)
			_in_dome(farm, _host_end.players)
			farm.quests_changed.emit()
			if not _synced(guest) or copy.chet_stage != "ready":
				return "The guest should see the call open."
			for i: int in steps.size():
				var answer: Variant = _ask(guest, StringName(steps[i][0]), steps[i][1]) if (i + first) % 2 == 0 \
						else farm.callv(steps[i][0], steps[i][1] + [farm.local_player_id])
				if not answer is Dictionary or not answer.ok or not _synced(guest):
					return "%s failed or did not reach the guest: %s" % [steps[i], answer]
				if not copy.chet_secret.is_empty() or answer.size() != 2:
					return "The guest has more than it should after %s." % [steps[i]]
			var by: String = copy.local_player_id if (steps.size() - 1 + first) % 2 == 0 else farm.local_player_id
			return "" if copy.chet_stage == "done" and copy.chet_state.by == by and copy.quest_state.calibrating_chet.done >= 0 \
				else "It should end done, by who said yes.")
		if why != "":
			return why
	return ""


func test_a_guests_wrong_answer_is_checked_by_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.open_call(farm)
		_in_dome(farm, _host_end.players)
		Rules.play(farm, 6)
		var answer: Dictionary = _ask(guest, &"chet_judge", ["probably"])
		if answer.ok or farm.chet_state.judged:
			return "The host should refuse it: %s" % answer
		for bad: Variant in ["", "maybe", 3]:
			var said: Variant = _ask(guest, &"chet_judge", [bad])
			if said is Dictionary and said.ok or farm.chet_state.judged:
				return "Nonsense should be refused: %s" % [bad]
		return "" if (_ask(guest, &"chet_judge", ["unsure"]) as Dictionary).ok and farm.chet_state.judged else "The right one should do.")


## Two players press the same button at once: one guess, one time cost. Then a late guest.
func test_two_at_once_and_a_late_guest() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		Rules.open_call(farm)
		_in_dome(farm, _host_end.players)
		farm.chet_hear()
		for step: Array in [[&"chet_guess", ["can"], "guess"], [&"chet_measure", [], "measure"], [&"chet_judge", ["yes"], ""]]:
			if step[2] == "measure":
				Rules.play(farm, 7)
			elif step[2] == "":
				farm.chet_notch()
			_host_sync.send_farm()
			if not _both(func() -> bool: return [one, two].all(func(end: Node) -> bool: return end.commands.state.chet_state == farm.chet_state)):
				return "A guest fell behind before %s." % [step]
			var before: float = GameClock.elapsed_days
			var a: Array = _request(one, step[0], step[1])
			var b: Array = _request(two, step[0], step[1])
			if not _both(func() -> bool: return not a.is_empty() and not b.is_empty()):
				return "%s got no answer." % [step]
			var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			var cost: float = 0.0 if step[2] == "" else ChetCase.hours_for(step[2])
			if not a[0].ok or not b[0].ok or absf(spent - cost) > 0.01:
				return "%s twice at once is done once: %s %s, %s h" % [step, a, b, spent]
		var late: Node = _join()
		return "" if late != null and late.commands.state.chet_state == farm.chet_state and late.commands.state.chet_secret.is_empty() \
			else "A late guest should see it all but the secret.")


func test_the_host_goes_on_after_a_guest_leaves_midway() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.open_call(farm)
		_in_dome(farm, _host_end.players)
		_ask(guest, &"chet_hear")
		_ask(guest, &"chet_guess", ["can"])
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest should be gone."
		CoopSession.players.assign(_host_end.players)
		var why: String = Rules.play(farm, Rules.STEPS.size())
		return why if why != "" else "" if farm.chet_stage == "done" else "The host should finish alone.")


func test_a_guest_outside_the_dome_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.open_call(farm)
		var answer: Variant = _ask(guest, &"chet_hear")
		if not answer is Dictionary or answer.ok or farm.chet_state != ChetCase.clean():
			return "The radio is in the dome: %s" % [answer]
		_in_dome(farm, _host_end.players)
		return "" if (_ask(guest, &"chet_hear") as Dictionary).ok else "In the dome it should answer.")
