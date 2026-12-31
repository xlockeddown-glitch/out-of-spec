extends "res://tests/coop_farm.gd"
## Co-op tests for CaveFrost: the host judges, holds, frees and pays every strip.

const Eggs := preload("res://tests/test_egg_runs.gd")
const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const CAVES := IceCrawl.ID


func _new_session() -> Node:
	return Eggs.Lossy.new()


func _stand(farm: Node, who: String, at: Vector3, area: String = CAVES) -> void:
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func _strip(farm: Node, slot: int = 0) -> Vector3:
	return CaveFrost.center(CaveFrost.place(farm, slot, GameClock.get_day_index()))


func _refused(answer: Variant, reason: String) -> bool:
	return answer is Dictionary and not answer.ok and answer.reason == reason


func test_guest_and_late_join() -> String:
	return _play(_friends)


func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	var at := _strip(farm)
	var args := [0, day, Mode.STANDARD, -31]
	for action: StringName in [&"cave_frost_start", &"cave_frost_finish", &"cave_frost_cancel"]:
		var answer: Variant = _ask(guest, action, [])
		var said: Variant = answer.reason if answer is Dictionary and not answer.ok else answer
		if (action == &"cave_frost_cancel") != (answer is String) or not said is String or said != "That didn't work. Try again.":
			return "Did not refuse an empty request: %s %s" % [action, answer]
	_stand(farm, who, at + Vector3.RIGHT * 6.0)
	if not _refused(_ask(guest, &"cave_frost_start", args), CaveFrost.AWAY):
		return "Played from too far away."
	_stand(farm, who, at, SingingCave.ID)
	if not _refused(_ask(guest, &"cave_frost_start", args), CaveFrost.AWAY):
		return "Played from another area."
	# In reach, but inside the rock behind the strip.
	var cell := CaveFrost.place(farm, 0, day)
	_stand(farm, who, WalkArea.get_area(CAVES).cell_to_world(cell) + CaveFrost.wall(cell) * WalkArea.CELL_M)
	if not _refused(_ask(guest, &"cave_frost_start", args), CaveFrost.BLOCKED):
		return "Played through rock."
	_stand(farm, who, at)
	farm._pole_steps[who] = {"t": Time.get_ticks_msec()}
	var busy: Variant = _ask(guest, &"cave_frost_start", args)
	farm._pole_steps.erase(who)
	if not _refused(busy, "Finish what you're doing first."):
		return "Busy hands: %s" % busy
	farm.walk_heaters[who] = CAVES
	if not _refused(_ask(guest, &"cave_frost_start", args), CaveTurns.HEATER):
		return "Peeled while carrying the heater."
	farm.walk_heaters.erase(who)
	_stand(farm, ME, at)
	var turn: Dictionary = _ask(guest, &"cave_frost_start", args)
	if not turn.ok or not farm.holding_turn(who) or _ask(guest, &"cave_frost_start", args) != turn:
		return "Guest could not start, or lost the turn on asking again: %s" % turn
	if not _refused(farm.cave_frost_start(0, day, Mode.OFF, ME, -32), CaveFrost.BUSY):
		return "Two players took the same strip."
	_stand(farm, who, _strip(farm, 1))
	if not _refused(_ask(guest, &"cave_frost_start", [1, day, Mode.OFF, -33]), CaveFrost.OTHER):
		return "One player held two strips."
	_stand(farm, who, at)
	var late := _join()
	if late == null:
		return "Could not join during the turn."
	var walkers: Node = late.commands.walkers
	if not _both(func() -> bool: return walkers.cave_job_poses.has(who)):
		return "Late joiner did not see the friend peeling."
	walkers.tick(Time.get_ticks_msec())
	if not walkers.cave_job_poses.has(who):
		return "Late joiner lost the pose before the first walk."
	var picks := FrostPeel.picks(FrostPeel.forks(farm.world_seed, day, 0, turn.level, turn.mode, CaveFrost.DEAL))
	farm._cave_frost_turns[who].from = Time.get_ticks_msec() + 5000
	if not _refused(_ask(guest, &"cave_frost_finish", [turn.ticket, picks]), CaveFrost.HURRY):
		return "Paid too soon."
	farm._cave_frost_turns[who].from = 0
	if not _refused(_ask(guest, &"cave_frost_finish", [turn.ticket, picks ^ 1]), CaveFrost.WRONG) or farm.skill_xp("scavenging", who) > 0:
		return "Paid for a wrong pull."
	# The finish counts but its reply is lost. Asking again gives the same answer and pays once.
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"cave_frost_finish", [turn.ticket, picks]).ok or farm.holding_turn(who):
		return "Expected a lost reply to a paid turn."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("scavenging", who)
	var replay: Dictionary = _ask(guest, &"cave_frost_finish", [turn.ticket, picks])
	if not replay.ok or xp <= 0 or replay.xp != xp or farm.skill_xp("scavenging", who) != xp:
		return "Lost the answer or paid twice: %s" % replay
	if not _refused(farm.cave_frost_start(0, day, Mode.OFF, ME, -34), CaveFrost.TAKEN):
		return "A peeled strip must be done for the whole farm."
	if not farm.frost_zippers.is_empty():
		return "The farm's frost book changed."
	_host_sync.send_farm()
	if not _both(func() -> bool: return walkers.cave_job_poses.is_empty() and guest.commands.state.cave_frost == farm.cave_frost):
		return "The pose stayed or the book did not arrive."
	return ""


func test_leave_walk_cancel_and_day_roll() -> String:
	return _play(_interruptions)


func _interruptions(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var walkers: Node = farm._walkers()
	var area := WalkArea.get_area(CAVES)
	for why: String in ["cancel", "leave", "walk", "roll", "blocked", "day"]:
		_stand(farm, who, _strip(farm))
		var start: Variant = _ask(guest, &"cave_frost_start", [0, GameClock.get_day_index(), Mode.OFF, -41])
		if not start.ok:
			return "Before %s: %s" % [why, start]
		match why:
			"cancel":
				_ask(guest, &"cave_frost_cancel", [-41])
			"leave":
				walkers.leave_area(who)
			"walk":
				_stand(farm, who, area.cell_to_world(Vector2i(1, 9)))
				walkers.tick(Time.get_ticks_msec())
			"roll":
				farm._on_day_started(GameClock.get_day_index())
			"blocked":
				var cell := CaveFrost.place(farm, 0, GameClock.get_day_index())
				_stand(farm, who, area.cell_to_world(cell) + CaveFrost.wall(cell) * WalkArea.CELL_M)
			"day":
				GameClock.elapsed_days += 1.0
				walkers.tick(Time.get_ticks_msec())
		if why != "blocked":
			if farm.holding_turn(who):
				return "Kept the turn after " + why
			_stand(farm, who, _strip(farm))
		if _ask(guest, &"cave_frost_finish", [start.ticket, 0]).ok or farm.skill_xp("scavenging", who) > 0 or farm.holding_turn(who):
			return "Kept or paid the turn after " + why
	return ""


func test_guest_disconnects_mid_turn() -> String:
	return _play(_drops_out)


func _drops_out(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	_stand(farm, who, _strip(farm))
	var start: Variant = _ask(guest, &"cave_frost_start", [0, day, Mode.STANDARD, -61])
	if not start.ok:
		return "Guest could not start: %s" % start
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players):
		return "Guest did not leave."
	if farm.holding_turn(who) or farm._walkers().cave_job_poses.has(who):
		return "Leaving kept the turn or the pose."
	_stand(farm, ME, _strip(farm))
	return "" if farm.cave_frost_start(0, day, Mode.OFF, ME, -62).ok else "The strip stayed held."


func test_a_held_strip_runs_out() -> String:
	return _play(_runs_out)


func _runs_out(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	_stand(farm, who, _strip(farm))
	_stand(farm, ME, _strip(farm))
	for how: String in ["other", "finish", "tick"]:
		var turn: Variant = _ask(guest, &"cave_frost_start", [0, day, Mode.OFF, -71])
		if not turn.ok:
			return "Could not start before %s: %s" % [how, turn]
		farm._cave_frost_turns[who].until = 0 # the guest stays connected and close, but goes quiet
		if how == "other" and not farm.cave_frost_start(0, day, Mode.OFF, ME, -72).ok:
			return "The quiet guest kept the strip."
		if how == "tick":
			farm._walkers().tick(Time.get_ticks_msec())
			if farm.holding_turn(who):
				return "The tick kept a turn that ran out."
		var paid: Variant = _ask(guest, &"cave_frost_finish", [turn.ticket, 0])
		if not _refused(paid, CaveFrost.LAPSED) or farm.holding_turn(who) or farm.skill_xp("scavenging", who) > 0:
			return "Late finish after %s: %s" % [how, paid]
		farm.cancel_turn(ME)
	return ""


func test_doors_and_a_spent_heater() -> String:
	return _play(_behind_the_doors)


func _behind_the_doors(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var old_day := GameClock.elapsed_days
	var shut := farm.walk_area_state(CAVES)
	var open := farm.walk_area_state(CAVES)
	open.solved.append_array(["d_frost", "recv", "d_beam"] as Array[String])
	farm.save_walk_area(CAVES, open)
	for i: int in 60:
		if CaveFrost.place(farm, 2, GameClock.get_day_index()) != CaveFrost.NONE:
			break
		GameClock.elapsed_days += 1.0
	var day := GameClock.get_day_index()
	var problem := "No third strip in 60 days."
	if CaveFrost.place(farm, 2, day) != CaveFrost.NONE:
		_stand(farm, who, _strip(farm, 2))
		farm.save_walk_area(CAVES, shut)
		var early: Variant = _ask(guest, &"cave_frost_start", [2, day, Mode.OFF, -51])
		farm.save_walk_area(CAVES, open)
		farm.walk_heaters[who] = CAVES # a second heater, still held after a friend thawed the door
		var late: Variant = _ask(guest, &"cave_frost_start", [2, day, Mode.OFF, -52])
		farm.walk_heaters.erase(who)
		problem = "" if _refused(early, CaveFrost.MOVED) and late.ok else "Shut %s, open %s" % [early, late]
	GameClock.elapsed_days = old_day
	return problem
