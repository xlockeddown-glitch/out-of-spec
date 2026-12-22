extends RefCounted
## Forty-Eight Beds (slice 423) over a real connection: two at once, a player outside or gone
## during the night, a late joiner, and a load in the middle of it.

const Quiet: GDScript = preload("res://tests/test_quiet_coop.gd")
const Case: GDScript = preload("res://tests/test_beds_case.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
var _quiet: RefCounted = Quiet.new()
var _case: RefCounted = Case.new()


func _call(farm: GameStateScript) -> void:
	_quiet._invite(farm)
	farm.quiet_state = { "step": 13, "met": true, "fed": true, "letters": true, "asks": 2, "watch": true, "m4": true, "m2": true, "m1": true, "dead": 200, "most": 5000, "alarm": 4000 }
	farm.quest_state[BedsCase.QUEST] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.quests_changed.emit()


## `end` does `jobs` one by one, each with the step the host is at.
func _do(farm: GameStateScript, end: Node, jobs: Array) -> String:
	for job: String in jobs:
		var step: int = farm.quiet_state.step
		var answer: Variant = _quiet._net._ask(end, &"quiet_answer", ["places", 34, step]) if job == "places" else _quiet._net._ask(end, &"quiet_step", [job, step])
		if not answer is Dictionary or not answer.ok:
			return "%s was refused: %s" % [job, answer]
	return ""


func test_two_at_once_make_one_choice() -> String:
	return _quiet._net._play(func(farm: GameStateScript, one: Node) -> String:
		var net: RefCounted = _quiet._net
		var two: Node = net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			var why: String = _quiet._go_in(end)
			if why != "":
				return why
		var why: String = _do(farm, one, ["beds", "places", "hear_philippa", "hear_bertram", "hear_hush"])
		if why != "":
			return why
		# One presses the first plan and the other the second, in the same moment.
		var step: int = farm.quiet_state.step
		var first: Array = net._request(one, &"quiet_step", ["plan_two", step])
		var second: Array = net._request(two, &"quiet_step", ["plan_one", step])
		if not net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
			return "Both should get an answer."
		var answers: Array = [first[0], second[0]]
		var won: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.ok)
		if won.size() != 1 or farm.beds_plan != ("two" if answers[0].ok else "one") or farm.quiet_state.step != step + 1:
			return "Two plans at once should end in one: %s" % [answers]
		if answers.filter(func(answer: Dictionary) -> bool: return answer.line == QuietCase.line("moved_on")).size() != 1:
			return "The other should hear that it moved on: %s" % [answers]
		var plan: String = farm.beds_plan
		for job: String in ["ready", "next", "next", "next", "next", "next", "hand_out"]:
			step = farm.quiet_state.step
			answers = net._race(one, two, &"quiet_step", [job, step])
			if answers.filter(func(answer: Dictionary) -> bool: return answer.ok).size() != 1 or farm.quiet_state.step != step + 1:
				return "%s at once should count once: %s" % [job, answers]
		return "" if farm.beds_stage == "settled" and farm.beds_plan == plan and _quiet._same(one) and _quiet._same(two) else "Everyone should see the same ending."
	)


## A guest outside when somebody says "ready" loses nothing by it, and the night is
## open to them. One who leaves the game in the middle of it stops nobody.
func test_a_player_outside_or_gone_is_neither_harmed_nor_stuck() -> String:
	return _quiet._net._play(func(farm: GameStateScript, guest: Node) -> String:
		var net: RefCounted = _quiet._net
		_call(farm)
		var host: String = farm.local_player_id
		var who: String = _quiet._id(guest)
		_quiet._host_walkers().enter_area(host, QuietHouse.ID)
		net._walk(who, QuietCase.HATCH_AT + Vector2(60, 0))
		var why: String = _case._do(farm, _case._all("one").slice(0, 6))
		var before: Dictionary = _rest(farm)
		if why == "":
			why = _case._do(farm, ["ready", "next"])
		if why != "" or not BedsCase.is_night(farm.quiet_state) or _rest(farm) != before:
			return "The storm changes nothing but the house: %s %s" % [why, before.keys().filter(func(key: Variant) -> bool: return _rest(farm).get(key) != before[key])]
		if not _quiet._host_walkers().is_out(who) or not _quiet._same(guest):
			return "The guest stays where they were and sees the same state."
		why = _quiet._go_in(guest)
		if why == "":
			why = _do(farm, guest, ["next"])
		if why != "":
			return "The guest may join the night: " + why
		# A late guest arrives in the middle, and the host loads the farm.
		var late: Node = net._join()
		if late == null or late.commands.state.quiet_state != farm.quiet_state or late.commands.state.beds_stage != "night":
			return "A late guest should see the night."
		var held: Dictionary = farm.quiet_state.duplicate(true)
		why = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		if why != "" or farm.quiet_state != held:
			return "A load should keep the night: " + why
		late.leave()
		guest.leave()
		if not net._both(func() -> bool: return net._host_end.players.size() == 1):
			return "The guests didn't leave."
		net._stopped.clear()
		CoopSession.players.assign(net._host_end.players)
		_quiet._host_walkers().forget()
		_quiet._host_walkers().enter_area(host, QuietHouse.ID)
		while why == "" and farm.beds_stage == "night":
			why = _case._do(farm, ["next"])
		if why == "":
			why = _case._do(farm, ["hand_out"])
		return "" if why == "" and farm.beds_stage == "settled" else "The host should finish alone: " + why
	)


## Everything a save knows but the house and the quests, so a dose, a cost or a lost item would show.
func _rest(farm: GameStateScript) -> Dictionary:
	var all: Dictionary = farm.farm_to_dict().duplicate(true)
	for key: String in ["quiet_state", "quest_state"]:
		all.erase(key)
	return all
