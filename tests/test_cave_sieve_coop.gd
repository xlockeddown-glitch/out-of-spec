extends "res://tests/coop_farm.gd"
## Co-op tests for CaveSieve: the host judges, holds, frees and pays every pile.

const Eggs := preload("res://tests/test_egg_runs.gd")
const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const CAVES := AquiferCrawl.ID


func _new_session() -> Node:
	return Eggs.Lossy.new()


func _stand(farm: Node, who: String, at: Vector3, area: String = CAVES) -> void:
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func _pile(farm: Node, slot: int = 0) -> Vector3:
	return CaveSieve.center(CaveSieve.place(farm, slot, GameClock.get_day_index()))


func _refused(answer: Variant, reason: String) -> bool:
	return answer is Dictionary and not answer.ok and answer.reason == reason


func test_guest_and_late_join() -> String:
	return _play(_friends)


func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	var at := _pile(farm)
	var args := [0, day, Mode.STANDARD, -31]
	_stand(farm, who, at + Vector3.RIGHT * 6.0)
	if not _refused(_ask(guest, &"cave_sieve_start", args), CaveSieve.AWAY):
		return "Played from too far away."
	_stand(farm, who, at, SingingCave.ID)
	if not _refused(_ask(guest, &"cave_sieve_start", args), CaveSieve.AWAY):
		return "Played from another area."
	# In reach, but inside the rock behind the pile.
	var cell := CaveSieve.place(farm, 0, day)
	_stand(farm, who, WalkArea.get_area(CAVES).cell_to_world(cell) + Vector3.LEFT * WalkArea.CELL_M)
	if not _refused(_ask(guest, &"cave_sieve_start", args), CaveSieve.BLOCKED):
		return "Played through rock."
	_stand(farm, who, at)
	farm._pole_steps[who] = {"t": Time.get_ticks_msec()}
	var busy: Variant = _ask(guest, &"cave_sieve_start", args)
	farm._pole_steps.erase(who)
	if not _refused(busy, "Finish what you're doing first."):
		return "Busy hands: %s" % busy
	_stand(farm, ME, at)
	var turn: Dictionary = _ask(guest, &"cave_sieve_start", args)
	if not turn.ok or not farm.holding_turn(who) or _ask(guest, &"cave_sieve_start", args) != turn:
		return "Guest could not start, or lost the turn on asking again: %s" % turn
	if not _refused(farm.cave_sieve_start(0, day, Mode.OFF, ME, -32), CaveSieve.BUSY):
		return "Two players took the same pile."
	var late := _join()
	if late == null:
		return "Could not join during the turn."
	var walkers: Node = late.commands.walkers
	if not _both(func() -> bool: return walkers.cave_job_poses.has(who)):
		return "Late joiner did not see the friend sifting."
	walkers.tick(Time.get_ticks_msec())
	if not walkers.cave_job_poses.has(who):
		return "Late joiner lost the pose before the first walk."
	var picks := SieveRound.answer(SieveRound.deal(farm.world_seed, day, 0, turn.level, turn.mode, CaveSieve.DEAL))
	farm._cave_sieve_turns[who].from = Time.get_ticks_msec() + 5000
	if not _refused(_ask(guest, &"cave_sieve_finish", [turn.ticket, picks]), CaveSieve.HURRY):
		return "Paid too soon."
	farm._cave_sieve_turns[who].from = 0
	if not _refused(_ask(guest, &"cave_sieve_finish", [turn.ticket, picks ^ 1]), CaveSieve.WRONG) or farm.skill_xp("earthworks", who) > 0:
		return "Paid for a wrong pull."
	# The finish counts but its reply is lost. Asking again gives the same answer and pays once.
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"cave_sieve_finish", [turn.ticket, picks]).ok or farm.holding_turn(who):
		return "Expected a lost reply to a paid turn."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("earthworks", who)
	var supplies := [farm.stone, farm.crystal_ore]
	var replay: Dictionary = _ask(guest, &"cave_sieve_finish", [turn.ticket, picks])
	if not replay.ok or xp <= 0 or replay.xp != xp or farm.skill_xp("earthworks", who) != xp or supplies != [farm.stone, farm.crystal_ore]:
		return "Lost the answer or paid twice: %s" % replay
	if not _refused(_ask(guest, &"cave_sieve_finish", [turn.ticket, picks ^ 1]), CaveSieve.WRONG):
		return "A replay accepted a wrong answer."
	if not _refused(farm.cave_sieve_start(0, day, Mode.OFF, ME, -34), CaveSieve.TAKEN):
		return "A sifted pile must be done for the whole farm."
	if not farm.grit_sieve.is_empty():
		return "The farm's grit book changed."
	_host_sync.send_farm()
	if not _both(func() -> bool: return walkers.cave_job_poses.is_empty() and guest.commands.state.cave_sieve == farm.cave_sieve):
		return "The pose stayed or the book did not arrive."
	return ""


func test_busy_hands_on_asking_again_frees_the_pile() -> String:
	return _play(_busy_again)


func _busy_again(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	var args := [0, day, Mode.STANDARD, -36]
	_stand(farm, who, _pile(farm))
	_stand(farm, ME, _pile(farm))
	var turn: Variant = _ask(guest, &"cave_sieve_start", args)
	if not turn.ok or not farm._walkers().cave_job_poses.has(who):
		return "Guest could not start: %s" % turn
	farm._pole_steps[who] = {"t": Time.get_ticks_msec()}
	var again: Variant = _ask(guest, &"cave_sieve_start", args)
	farm._pole_steps.erase(who)
	if not _refused(again, CaveTurns.HANDS):
		return "Busy hands on asking again: %s" % again
	if farm.holding_turn(who) or farm._walkers().cave_job_poses.has(who):
		return "Busy hands kept the turn or the pose."
	return "" if farm.cave_sieve_start(0, day, Mode.OFF, ME, -37).ok else "The pile stayed held."


func test_leave_walk_cancel_and_day_roll() -> String:
	return _play(_interruptions)


func _interruptions(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var walkers: Node = farm._walkers()
	var area := WalkArea.get_area(CAVES)
	for why: String in ["leave", "walk", "blocked", "busy", "day"]:
		_stand(farm, who, _pile(farm))
		var start: Variant = _ask(guest, &"cave_sieve_start", [0, GameClock.get_day_index(), Mode.OFF, -41])
		if not start.ok:
			return "Before %s: %s" % [why, start]
		match why:
			"leave":
				walkers.leave_area(who)
			"walk":
				_stand(farm, who, area.cell_to_world(Vector2i(5, 5)))
				walkers.tick(Time.get_ticks_msec())
			"blocked":
				var cell := CaveSieve.place(farm, 0, GameClock.get_day_index())
				_stand(farm, who, area.cell_to_world(cell) + Vector3.LEFT * WalkArea.CELL_M)
			"busy":
				farm._pole_steps[who] = {"t": Time.get_ticks_msec()}
			"day":
				GameClock.elapsed_days += 1.0
				walkers.tick(Time.get_ticks_msec())
		if why not in ["blocked", "busy"]:
			if farm.holding_turn(who):
				return "Kept the turn after " + why
			_stand(farm, who, _pile(farm))
		var finish: Dictionary = _ask(guest, &"cave_sieve_finish", [start.ticket, 0])
		farm._pole_steps.erase(who)
		if finish.ok or farm.skill_xp("earthworks", who) > 0 or farm.holding_turn(who):
			return "Kept or paid the turn after " + why
	return ""


func test_guest_disconnects_mid_turn() -> String:
	return _play(_drops_out)


func _drops_out(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	_stand(farm, who, _pile(farm))
	var start: Variant = _ask(guest, &"cave_sieve_start", [0, day, Mode.STANDARD, -61])
	if not start.ok:
		return "Guest could not start: %s" % start
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players):
		return "Guest did not leave."
	if farm.holding_turn(who) or farm._walkers().cave_job_poses.has(who):
		return "Leaving kept the turn or the pose."
	_stand(farm, ME, _pile(farm))
	return "" if farm.cave_sieve_start(0, day, Mode.OFF, ME, -62).ok else "The pile stayed held."


func test_a_held_pile_runs_out() -> String:
	return _play(_runs_out)


func _runs_out(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	_stand(farm, who, _pile(farm))
	_stand(farm, ME, _pile(farm))
	for how: String in ["other", "finish", "tick"]:
		var turn: Variant = _ask(guest, &"cave_sieve_start", [0, day, Mode.OFF, -71])
		if not turn.ok:
			return "Could not start before %s: %s" % [how, turn]
		farm._cave_sieve_turns[who].until = 0 # the guest stays connected and close, but goes quiet
		if how == "other" and not farm.cave_sieve_start(0, day, Mode.OFF, ME, -72).ok:
			return "The quiet guest kept the pile."
		if how == "tick":
			farm._walkers().tick(Time.get_ticks_msec())
			if farm.holding_turn(who):
				return "The tick kept a turn that ran out."
		var paid: Variant = _ask(guest, &"cave_sieve_finish", [turn.ticket, 0])
		if not _refused(paid, CaveSieve.LAPSED) or farm.holding_turn(who) or farm.skill_xp("earthworks", who) > 0:
			return "Late finish after %s: %s" % [how, paid]
		farm.cancel_turn(ME)
	return ""
