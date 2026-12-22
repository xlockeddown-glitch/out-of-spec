extends "res://tests/test_claim_coop.gd"
## Give or Take, part 2 over a real connection: one seat, and either player may take it.

const Rules: GDScript = preload("res://tests/test_hut_case.gd")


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
	return _both(func() -> bool: return copy.hut_state == farm.hut_state and copy.hut_stage == farm.hut_stage \
			and copy.hut_holder == farm.hut_holder)


func _ready_hut(farm: GameStateScript) -> void:
	Rules.open_hut(farm, _host_end.players)
	farm.quests_changed.emit()


## The boots change hands after every step, so each player does each kind of job.
func test_guest_and_host_take_turns_through_every_step() -> String:
	for first: int in 2:
		var why: String = _play(func(farm: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			_ready_hut(farm)
			if not _synced(guest) or copy.hut_stage != "ready":
				return "The guest should see the hut open."
			var steps: Array = Rules.steps(farm).slice(1)
			for i: int in steps.size():
				var theirs: bool = (i + first) % 2 == 0
				for step: Array in [["hut_start", []], steps[i], ["hut_lever" if i % 3 == 0 else "hut_leave", []]]:
					if copy.hut_stage == "done":
						continue
					var answer: Variant = _ask(guest, StringName(step[0]), step[1]) if theirs else farm.callv(step[0], step[1] + [farm.local_player_id])
					if not answer is Dictionary or not answer.ok or not _synced(guest):
						return "%s failed or did not reach the guest: %s" % [step, answer]
					if not copy.hut_secret.is_empty() or answer.size() != 2:
						return "The guest has more than it should after %s." % [step]
			return "" if copy.hut_stage == "done" and copy.quest_state.three_shifts_as_chet.done >= 0 else "It should end done.")
		if why != "":
			return why
	return ""


func test_one_pair_of_boots() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ready_hut(farm)
		if not (_ask(guest, &"hut_start") as Dictionary).ok:
			return "The guest should get the seat."
		var id: String = guest.commands.state.local_player_id
		if farm.hut_start(farm.local_player_id).ok or farm.hut_scale("look", farm.local_player_id).ok or farm.hut_holder != id:
			return "One at a time."
		farm.hut_leave(farm.local_player_id)
		if farm.hut_holder != id:
			return "Only the one on shift can leave it."
		for bad: Variant in ["", "stand", 3]:
			var said: Variant = _ask(guest, &"hut_scale", [bad])
			if said is Dictionary and said.ok:
				return "Nonsense should be refused: %s" % [bad]
		return "")


## The guest drops in the middle of the first shift: the seat is free, what was done stays, and a
## late guest sees it all but the secret.
func test_a_dropped_guest_frees_the_seat() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ready_hut(farm)
		for step: Array in [[&"hut_start", []], [&"hut_scale", ["look"]], [&"hut_scale", ["zero"]]]:
			_ask(guest, step[0], step[1])
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest should be gone."
		CoopSession.players.assign(_host_end.players)
		if HutCase.holder(farm) != "" or not farm.hut_state.zeroed:
			return "The seat should be free, with the work kept."
		if not farm.hut_start(farm.local_player_id).ok:
			return "The host should take over."
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		var copy: GameStateScript = late.commands.state
		if copy.hut_state != farm.hut_state or copy.hut_holder != farm.local_player_id or not copy.hut_secret.is_empty():
			return "A late guest should see it all but the secret."
		return Rules.play_to(farm, "done"))


func test_a_guest_outside_the_dome_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		Rules.open_hut(farm, [farm.local_player_id])
		var answer: Variant = _ask(guest, &"hut_start")
		if not answer is Dictionary or answer.ok or farm.hut_holder != "":
			return "The radio is in the dome: %s" % [answer]
		_ready_hut(farm)
		return "" if (_ask(guest, &"hut_start") as Dictionary).ok else "In the dome it should answer.")
