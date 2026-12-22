extends RefCounted
## The ring's two quests (slice 417) over a real connection, on the claim test's net.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Rules: GDScript = preload("res://tests/test_ring_case.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const RADIO: Vector2 = RingCase.RADIO_AT

var _net: Net = Net.new()


func _call(farm: GameStateScript) -> void:
	farm.groundfall_state = Rules.LANDED.duplicate(true)
	farm.quest_state[RingCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.groundfall_changed.emit()
	farm.quests_changed.emit()


func _action(job: Array) -> StringName:
	return &"ring_step" if job.size() == 1 else &"ring_answer"


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.groundfall_state == farm.groundfall_state and copy.ring_stage == farm.ring_stage)


func test_two_guests_at_once_count_once_and_a_wrong_answer_costs_one_hour() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			_net._walk((end.commands.state as GameStateScript).local_player_id, RADIO)
		var jobs: Array = Rules.PLAY.map(func(press: Array) -> Array: return press[0])
		jobs.insert(2, ["sort", "room_room", 0, 0])
		jobs.insert(5, ["days", "", 60, 1])
		for i: int in jobs.size():
			var step: int = RingCase.step_of(farm)
			var before: float = GameClock.elapsed_days
			var answers: Array = _net._race(one, two, _action(jobs[i]), jobs[i] + [step])
			var spent_h: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			var late: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.line == RingCase.line("moved_on"))
			if answers.size() != 2 or late.size() != 1 or RingCase.step_of(farm) != step + 1 or absf(spent_h - (1.0 if i in [2, 5] else 0.0)) > 1e-4:
				return "%s from both cost %s h: %s" % [jobs[i], spent_h, answers]
		return "" if farm.ring_stage == "told" and _same(one) and _same(two) else "Both guests should hear the same ending."
	)


func test_a_guest_plays_from_the_call_to_the_number() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_call(farm)
		if not _same(guest) or copy.ring_stage != "called":
			return "The guest should hear the radio: '%s'." % copy.ring_stage
		_net._walk(copy.local_player_id, RADIO + Vector2(30, 0))
		if _net._ask(guest, &"ring_step", ["answer", 0]).line != RingCase.line("too_far"):
			return "The guest is nowhere near the radio."
		_net._walk(copy.local_player_id, RADIO)
		var credits: int = farm.credits
		for press: Array in Rules.PLAY:
			var answer: Variant = _net._ask(guest, _action(press[0]), press[0] + [RingCase.step_of(copy)])
			if not answer is Dictionary or not answer.ok:
				return "%s answered %s." % [press[0], answer]
			if not _same(guest) or copy.ring_stage != press[1]:
				return "After %s the guest should have the host's card." % [press[0]]
		for id: String in [RingCase.QUEST, RingCase.STAY_QUEST]:
			if int(copy.quest_state.get(id, { "done": -1 }).done) < 0:
				return "The guest should see %s done." % id
		return "" if farm.credits == credits else "The quests pay 0 CR."
	)


func test_a_late_guest_can_go_on() -> String:
	return _net._play(func(farm: GameStateScript, _guest: Node) -> String:
		_call(farm)
		_net._walk(farm.local_player_id, RADIO)
		for job: String in ["answer", "swap"]:
			var answer: Dictionary = farm.ring_step(job)
			if not answer.ok:
				return answer.line
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.groundfall_state != farm.groundfall_state or copy.ring_stage != "swapped":
			return "The late guest should see the card half filled in."
		_net._walk(copy.local_player_id, RADIO)
		var answer: Variant = _net._ask(late, &"ring_answer", ["sort", "room_unit", 0, 0, RingCase.step_of(copy)])
		return "" if answer is Dictionary and answer.ok and _same(late) and farm.ring_stage == "sorted" else "The late guest's answer didn't reach everyone: %s" % [answer]
	)
