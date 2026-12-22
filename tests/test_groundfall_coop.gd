extends RefCounted
## Bad Air, Good Ground (slice 416) over a real connection, on the claim test's net.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HATCH: Vector2 = GroundfallCase.HATCH_AT

var _net: Net = Net.new()


func test_two_guests_at_once_count_once() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			_net._walk((end.commands.state as GameStateScript).local_player_id, HATCH)
		for job: Array in [["meet"], ["shelter"], ["zero"], ["span"], ["fit", "gain", 3990], ["here"], ["card"], ["why", "pressure", 0], ["sign"]]:
			var step: int = int(farm.groundfall_state.get("step", 0))
			var answers: Array = _net._race(one, two, _action(job), job + [step])
			if answers.size() != 2:
				return "An answer to %s was lost." % [job]
			var won: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.ok)
			var lost: Array = answers.filter(func(answer: Dictionary) -> bool: return not answer.ok)
			if won.size() != 1 or lost[0].line != GroundfallCase.line("moved_on") or farm.groundfall_state.step != step + 1:
				return "%s at once should count once: %s" % [job, answers]
		if farm.groundfall_stage != "landed" or not _same(one) or not _same(two):
			return "Both guests should see the same camp."
		return ""
	)


func test_the_same_wrong_answer_twice_costs_one_hour() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			_net._walk((end.commands.state as GameStateScript).local_player_id, HATCH)
		for job: Array in [["meet"], ["shelter"], ["zero"], ["span"], ["fit", "offset", 4850], ["fit", "gain", 3990], ["here"], ["card"], ["why", "battery", 0]]:
			var step: int = int(farm.groundfall_state.get("step", 0))
			var before: float = GameClock.elapsed_days
			var answers: Array = _net._race(one, two, _action(job), job + [step])
			var spent_h: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			var wrong: bool = "offset" in job or "battery" in job
			var late: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.line == GroundfallCase.line("moved_on"))
			if answers.size() != 2 or late.size() != 1 or absf(spent_h - (1.0 if wrong else 0.0)) > 1e-4:
				return "%s from both cost %s h: %s" % [job, spent_h, answers]
		return "" if _same(one) and _same(two) else "Both guests should see the same card."
	)


func _call(farm: GameStateScript) -> void:
	farm.quest_state[GroundfallCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.quests_changed.emit()


func _action(job: Array) -> StringName:
	return &"groundfall_step" if job.size() == 1 else &"groundfall_answer"


func _call_farm(farm: GameStateScript, job: Array) -> Dictionary:
	if job.size() == 1:
		return farm.groundfall_step(job[0])
	return farm.groundfall_answer(job[0], job[1], job[2] if job.size() > 2 else 0)


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.groundfall_state == farm.groundfall_state and copy.groundfall_stage == farm.groundfall_stage)


func test_a_guest_plays_from_the_call_to_the_camp() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		if copy.groundfall_stage != "":
			return "Nobody has called yet."
		_call(farm)
		if not _same(guest) or copy.groundfall_stage != "called":
			return "The guest should see the pod after the call."
		_net._walk(copy.local_player_id, HATCH + Vector2(30, 0))
		if _net._ask(guest, &"groundfall_step", ["meet", 0]).line != GroundfallCase.line("too_far"):
			return "The guest is nowhere near the hatch."
		_net._walk(copy.local_player_id, HATCH)
		var credits: int = farm.credits
		for job: Array in [["meet"], ["zero"], ["span"], ["shelter"], ["card"], ["fit", "gain", 4000], ["here"], ["why", "pressure", 0], ["sign"]]:
			var answer: Variant = _net._ask(guest, _action(job), job + [int(copy.groundfall_state.get("step", 0))])
			if not answer is Dictionary or not answer.ok:
				return "%s answered %s." % [job, answer]
			if not _same(guest):
				return "After %s the guest should have the host's card." % [job]
		if copy.groundfall_stage != "landed" or int(copy.quest_state[GroundfallCase.QUEST].done) < 0:
			return "The guest should see the camp and the quest done."
		return "" if farm.credits == credits else "The quest pays 0 CR."
	)


func test_a_late_guest_can_go_on_and_the_host_finishes_when_they_leave() -> String:
	return _net._play(func(farm: GameStateScript, _guest: Node) -> String:
		_call(farm)
		_net._walk(farm.local_player_id, HATCH)
		for job: String in ["meet", "span", "shelter"]:
			var answer: Dictionary = farm.groundfall_step(job)
			if not answer.ok:
				return answer.line
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.groundfall_state != farm.groundfall_state or copy.groundfall_stage != "read":
			return "The late guest should see the card half filled in."
		_net._walk(copy.local_player_id, HATCH)
		var answer: Variant = _net._ask(late, &"groundfall_step", ["zero", int(copy.groundfall_state.step)])
		if not answer is Dictionary or not answer.ok or not _same(late) or copy.groundfall_stage != "spanned":
			return "The late guest's reading didn't reach everyone: %s" % [answer]
		late.leave()
		if not _net._both(func() -> bool: return _net._host_end.players.size() == 2):
			return "The late guest didn't leave."
		_net._stopped.clear()
		CoopSession.players.assign(_net._host_end.players)
		for job: Array in [["fit", "gain", 3990], ["here"], ["card"], ["why", "pressure"], ["sign"]]:
			var mine: Dictionary = _call_farm(farm, job)
			if not mine.ok:
				return "The host couldn't go on with %s: %s" % [job, mine.line]
		return "" if farm.groundfall_stage == "landed" else "The host should finish alone."
	)
