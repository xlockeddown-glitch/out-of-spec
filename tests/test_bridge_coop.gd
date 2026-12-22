extends RefCounted
## The bridge (slice 421) over a real connection, on the claim test's net: two at once, a guest
## who only watches, a late joiner, and the night, which a guest hears of in its own way.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Rules: GDScript = preload("res://tests/test_bridge.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

var _net: Net = Net.new()


func _call(farm: GameStateScript) -> void:
	farm.sticks_state = Rules.GREETED.duplicate()
	for id: String in [BridgeCase.QUEST, BridgeCase.CHOICE_QUEST]:
		farm.quest_state[id] = { "accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	farm.sticks_changed.emit()
	farm.quests_changed.emit()


func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.sticks_state == farm.sticks_state and copy.bridge_stage == farm.bridge_stage and copy.bridge_choice == farm.bridge_choice)


func _asks(farm: GameStateScript, end: Node, action: StringName, args: Array) -> String:
	_net._walk(_id(end), BridgeCase.spot(farm))
	var answer: Variant = _net._ask(end, action, args + [BridgeCase.step_of(farm)])
	return "" if answer is Dictionary and answer.ok else "%s %s: %s" % [action, args, answer]


func test_two_guests_at_once_count_once_and_a_watcher_sees_it_all() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		var watcher: Node = _net._join()
		if two == null or watcher == null:
			return "A guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for todo: Array in [[&"bridge_step", ["look"]], [&"bridge_step", ["gap"]], [&"bridge_step", ["gap"]], [&"bridge_step", ["temps"]], [&"bridge_step", ["match"]], [&"bridge_step", ["gap"]],
				[&"bridge_answer", ["cause", "temperature", 0]], [&"bridge_answer", ["span", "", 24033]], [&"bridge_answer", ["span", "", 24000]],
				[&"bridge_step", ["hear_b"]], [&"bridge_step", ["hear_s"]], [&"bridge_choose", ["cards"]]]:
			var step: int = BridgeCase.step_of(farm)
			for end: Node in [one, two]:
				_net._walk(_id(end), BridgeCase.spot(farm))
			var hours: float = GameClock.elapsed_days
			var answers: Array = _net._race(one, two, todo[0], todo[1] + [step])
			var won: int = answers.filter(func(answer: Dictionary) -> bool: return answer.ok).size()
			var wrong: bool = todo[1].size() > 2 and todo[1][2] == 24033
			if answers.size() != 2 or won != (0 if wrong else 1) or farm.sticks_state.bridge.step != step + 1:
				return "%s at once should count once: %s" % [todo, answers]
			if wrong and (GameClock.elapsed_days - hours) * GameClock.HOURS_PER_DAY > 1.5:
				return "Two wrong cuts at once cost one hour, not two."
			if not _same(watcher) or not _same(one):
				return "Everyone should see %s." % [todo]
		var seen: GameStateScript = watcher.commands.state
		return "" if seen.bridge_choice == "cards" and BridgeCase.state_of(seen).by in [_id(one), _id(two)] and BridgeCase.is_built(seen) else "The watcher should see the pick and who made it."
	)


func test_a_guest_changes_the_choice_and_the_next_day_signs() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		_call(farm)
		for todo: Array in [[&"bridge_step", ["look"]], [&"bridge_step", ["match"]], [&"bridge_step", ["temps"]], [&"bridge_step", ["gap"]], [&"bridge_step", ["gap"]], [&"bridge_step", ["gap"]],
				[&"bridge_answer", ["cause", "temperature", 0]], [&"bridge_answer", ["span", "", 23998]], [&"bridge_step", ["hear_b"]], [&"bridge_step", ["hear_s"]], [&"bridge_choose", ["bar"]], [&"bridge_choose", ["cards"]]]:
			var why: String = _asks(farm, guest, todo[0], todo[1])
			if why != "":
				return why
		if not _same(guest) or _asks(farm, guest, &"bridge_step", ["sign"]) == "":
			return "The form waits for the next day."
		var late: Node = _net._join()
		if late == null or (late.commands.state as GameStateScript).sticks_state != farm.sticks_state:
			return "A late guest should see the bridge and the choice."
		CoopSession.players.assign(_net._host_end.players)
		GameClock.elapsed_days += 1.0
		if _asks(farm, guest, &"bridge_choose", ["bar"]) == "" or farm.bridge_choice != "cards":
			return "The next day the choice is final."
		var why: String = _asks(farm, late, &"bridge_step", ["sign"])
		if why != "":
			return why
		return "" if farm.bridge_stage == "relieved" and _same(guest) and _same(late) else "Everyone should see the signed form."
	)
