extends RefCounted
## The Vote (slice 418) over a real connection: a guest who picks, one who watches, and the
## night between, which a guest only hears about through FarmSync.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const Rules: GDScript = preload("res://tests/test_vote_case.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

var _net: Net = Net.new()


func _call(farm: GameStateScript) -> void:
	Rules.at(Rules.DAY)
	farm.groundfall_state = Rules.LANDED.duplicate(true)
	farm.quest_state[VoteCase.QUEST] = Rules.entry()
	farm.groundfall_changed.emit()
	farm.quests_changed.emit()


func _same(guest: Node) -> bool:
	var farm: GameStateScript = _net._host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_net._now += 1000000
	_net._host_sync.tick(_net._now)
	return _net._both(func() -> bool: return copy.groundfall_state == farm.groundfall_state and copy.vote_stage == farm.vote_stage \
		and floori(_net._days.get(guest, -1.0)) == floori(GameClock.elapsed_days))


## `ask` answered on `guest`'s own clock, as it is on their screen.
func _there(guest: Node, ask: Callable) -> Variant:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = _net._days[guest]
	var got: Variant = ask.call()
	GameClock.elapsed_days = held
	return got


func test_one_guest_picks_another_watches_and_the_night_reaches_both() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		if not _same(one) or not _same(two):
			return "Both should be asked."
		var mine: GameStateScript = one.commands.state
		var watching: GameStateScript = two.commands.state
		_net._walk(mine.local_player_id, VoteCase.TABLE_AT + Vector2(20, 0))
		if _net._ask(one, &"vote_step", ["quade", 0]).line != VoteCase.line("too_far"):
			return "The guest is nowhere near the table."
		_net._walk(mine.local_player_id, VoteCase.TABLE_AT)
		for press: Array in [[&"vote_step", "quade"], [&"vote_step", "dov"], [&"vote_choose", "stay"], [&"vote_choose", "down"]]:
			var answer: Variant = _net._ask(one, press[0], [press[1], VoteCase.step_of(mine)])
			if not answer is Dictionary or not answer.ok or not _same(one) or not _same(two):
				return "%s should reach everyone: %s" % [press, answer]
		var seen: Dictionary = VoteCase.state_of(watching)
		if seen.choice != "down" or seen.who != mine.local_player_id or _there(two, VoteCase.huts.bind(watching)) != 0:
			return "The other guest sees the pick and who made it: %s" % seen
		# The night. Nothing in the state moves, so only the day's own signal can tell a guest.
		var told: Array[int] = [0]
		watching.groundfall_changed.connect(func() -> void: told[0] += 1)
		var before: Dictionary = farm.groundfall_state.duplicate(true)
		Rules.at(Rules.DAY + 1)
		if not _same(two) or not _same(one) or farm.groundfall_state != before:
			return "The new day should reach them, with the same card."
		if told[0] < 1 or _there(two, VoteCase.huts.bind(watching)) != 5:
			return "The watching guest should be told and see five huts: %d, %d" % [told[0], _there(two, VoteCase.huts.bind(watching))]
		if _net._ask(one, &"vote_choose", ["stay", VoteCase.step_of(mine)]).line != VoteCase.line("final"):
			return "Yesterday's pick is final for a guest too."
		_net._walk(watching.local_player_id, VoteCase.TABLE_AT)
		var met: Variant = _net._ask(two, &"vote_step", ["meet", VoteCase.step_of(watching)])
		if not met is Dictionary or not met.ok or not _same(one) or not _same(two):
			return "Anyone can meet the shuttle: %s" % [met]
		return "" if mine.vote_choice == "down" and VoteCase.keepsake(watching) == "ring_door_number" else "Both should see how it ended."
	)


func test_two_picks_at_once_leave_one() -> String:
	return _net._play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _net._join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_net._host_end.players)
		_call(farm)
		for end: Node in [one, two]:
			_net._walk((end.commands.state as GameStateScript).local_player_id, VoteCase.TABLE_AT)
		for job: String in VoteCase.VOICES:
			_net._race(one, two, &"vote_step", [job, VoteCase.step_of(farm)])
		var step: int = VoteCase.step_of(farm)
		var answers: Array = _net._race(one, two, &"vote_choose", ["stay", step])
		var late: Array = answers.filter(func(answer: Dictionary) -> bool: return answer.line == VoteCase.line("moved_on"))
		return "" if step == 2 and late.size() == 1 and VoteCase.step_of(farm) == 3 and _same(one) and _same(two) else "One pick counts, the other is told: %s" % [answers]
	)


func test_a_guest_who_joins_after_the_night_sees_the_huts() -> String:
	return _net._play(func(farm: GameStateScript, _guest: Node) -> String:
		_call(farm)
		_net._walk(farm.local_player_id, VoteCase.TABLE_AT)
		farm.vote_step("quade")
		farm.vote_step("dov")
		farm.vote_choose("stay")
		Rules.at(Rules.DAY + 1)
		var late: Node = _net._join()
		if late == null:
			return "The late guest got no farm."
		var copy: GameStateScript = late.commands.state
		return "" if copy.vote_stage == "chosen" and _there(late, VoteCase.huts.bind(copy)) == 3 else "The late guest should find three huts."
	)
