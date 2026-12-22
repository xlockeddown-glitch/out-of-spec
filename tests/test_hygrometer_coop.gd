extends "res://tests/test_claim_coop.gd"
## What the Hygrometer Said over a real connection: a guest and the host can each do every step.

const Rules: GDScript = preload("res://tests/test_hygrometer_case.gd")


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


func _ready_farm(farm: GameStateScript) -> void:
	Rules.moved_in(farm)
	_in_dome(farm, _host_end.players)


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.hygro_state == farm.hygro_state and copy.hygro_stage == farm.hygro_stage)


## Alternate every job, then swap who starts, so each player does each step.
func test_guest_and_host_each_do_every_step() -> String:
	for first: int in 2:
		var why: String = _play(func(farm: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			_ready_farm(farm)
			farm.hygro_quests()
			if not _synced(guest) or copy.hygro_stage != "ready":
				return "The guest should see the loose panel."
			for i: int in Rules.STEPS.size():
				var step: Array = Rules.STEPS[i]
				if copy.hygro_state.cause != "" and step[0] != "hygro_catch":
					return "The guest has the cause before %s." % [step]
				var answer: Variant = _ask(guest, StringName(step[0]), step[1]) if (i + first) % 2 == 0 \
						else farm.callv(step[0], step[1] + [farm.local_player_id])
				if not answer is Dictionary or not answer.ok or not _synced(guest):
					return "%s failed or did not reach the guest: %s" % [step, answer]
				if not copy.hygro_secret.is_empty():
					return "The guest has the secret after %s." % [step]
			var signed_by: String = copy.local_player_id if (Rules.STEPS.size() - 1 + first) % 2 == 0 else farm.local_player_id
			return "" if copy.hygro_stage == "done" and copy.hygro_state.by == signed_by and copy.quest_state.what_the_hygrometer_said.done >= 0 \
				else "It should end signed, by who signed it.")
		if why != "":
			return why
	return ""


func test_a_guests_wrong_answers_are_checked_by_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ready_farm(farm)
		if Rules.play(farm, 6) != "":
			return "The clues should come."
		for row: Array in [["hygro_tie", "date", "door"], ["hygro_fix", "add", "off"], ["hygro_cause", "spiders", "high"], ["hygro_catch", "wet", "dry"]]:
			var before: Dictionary = farm.hygro_state.duplicate(true)
			var answer: Dictionary = _ask(guest, StringName(row[0]), [row[1]])
			if answer.ok or farm.hygro_state != before or answer.keys().size() != 2:
				return "The host should refuse %s with only a line: %s" % [row, answer]
			answer = _ask(guest, StringName(row[0]), [row[2]])
			if not answer.ok:
				return "The right one should do: %s %s" % [row, answer]
		return "" if farm.hygro_stage == "done" else "A guest should settle it.")


## Two players press at once: the same check is one check, and the first right answer is the one kept.
func test_two_players_at_once_and_a_late_guest() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_ready_farm(farm)
		farm.hygro_open()
		var before: float = GameClock.elapsed_days
		var a: Array = _request(one, &"hygro_check", ["30"])
		var b: Array = _request(two, &"hygro_check", ["30"])
		if not _both(func() -> bool: return not a.is_empty() and not b.is_empty()):
			return "A check got no answer."
		var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
		if not a[0].ok or a[0].line != b[0].line or absf(spent - HygrometerCase.hours_for("point")) > 0.01:
			return "The same check twice at once is one check: %s %s, %s h" % [a, b, spent]
		Rules.play(farm, 8)
		a = _request(one, &"hygro_cause", ["high"])
		b = _request(two, &"hygro_cause", ["spiders"])
		if not _both(func() -> bool: return not a.is_empty() and not b.is_empty()) or a[0].ok == b[0].ok or farm.hygro_state.cause != "high":
			return "One right and one late answer: %s %s" % [a, b]
		var late: Node = _join()
		return "" if late != null and late.commands.state.hygro_state == farm.hygro_state and late.commands.state.hygro_secret.is_empty() \
			else "A late guest should see the case so far and no secret.")


func test_the_host_goes_on_after_a_guest_leaves_midway() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ready_farm(farm)
		_ask(guest, &"hygro_open")
		_ask(guest, &"hygro_check", ["75"])
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest should be gone."
		CoopSession.players.assign(_host_end.players)
		return Rules.play(farm))


func test_a_guest_outside_the_dome_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.moved_in(farm)
		var answer: Variant = _ask(guest, &"hygro_open")
		if not answer is Dictionary or answer.ok or farm.hygro_state != HygrometerCase.clean():
			return "The panel is in the dome: %s" % [answer]
		_in_dome(farm, _host_end.players)
		return "" if (_ask(guest, &"hygro_open") as Dictionary).ok else "In the dome it should answer.")
