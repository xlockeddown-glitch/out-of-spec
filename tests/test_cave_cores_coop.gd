extends "res://tests/coop_farm.gd"
## Co-op tests for CaveCores and the CaveJobs seam.

const Eggs := preload("res://tests/test_egg_runs.gd")
const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const MINE := MineCrawl.ID


func _new_session() -> Node:
	return Eggs.Lossy.new()


func _stand(farm: Node, who: String, at: Vector3, area: String = MINE) -> void:
	farm._walkers().in_area[who] = {"area": area, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func _solve_picks(row: Dictionary) -> int:
	var picks := 0
	var steps: int = row.bands.size()
	for start: int in row.starts:
		picks = picks * 10 + posmod(-start, steps)
	return picks


func test_guest_and_late_join() -> String:
	return _play(_friends)


func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day := GameClock.get_day_index()
	var cell := CaveCores.place(farm, 0, day)
	var at := CaveCores.center(cell)
	var args := [0, day, Mode.STANDARD, -31]
	# Outside area
	if _ask(guest, &"cave_core_start", args).ok:
		return "Played outside the mine."
	# Too far away
	_stand(farm, who, at + Vector3.RIGHT * 6.0)
	if _ask(guest, &"cave_core_start", args).ok:
		return "Played too far away."
	# Blocked / wrong room
	_stand(farm, who, at, SingingCave.ID)
	if _ask(guest, &"cave_core_start", args).ok:
		return "Played in the wrong area."
	# A request with nothing in it is refused, not read.
	for action: StringName in [&"cave_core_start", &"cave_core_finish", &"cave_core_cancel"]:
		if _ask(guest, action, []) is Dictionary and _ask(guest, action, []).get("ok", false):
			return "Accepted an empty request."
	# Both players stand at the same core: only one may hold it at a time.
	for id: String in [ME, who]:
		_stand(farm, id, at)
	var guest_turn: Dictionary = _ask(guest, &"cave_core_start", args)
	if not guest_turn.ok or not farm.holding_turn(who):
		return "Guest could not start cave core: %s" % guest_turn
	if _ask(guest, &"cave_core_start", args) != guest_turn:
		return "Lost the cached start ticket."
	var host_blocked := farm.cave_core_start(0, day, Mode.OFF, ME, -32)
	if host_blocked.ok or host_blocked.reason != CaveCores.BUSY:
		return "Two players must not take the same core at once."
	# Late joiner receives the active turn pose via PICK_TOLD.
	var late := _join()
	if late == null:
		return "Could not join during cave core turn."
	var walkers: Node = late.commands.walkers
	if not _both(func() -> bool: return walkers.cave_job_poses.has(who)):
		return "Late joiner did not receive cave core pose."
	walkers.tick(Time.get_ticks_msec())
	if not walkers.cave_job_poses.has(who):
		return "Late joiner lost cave core pose before first walk."
	# Host validates alignment and timing.
	var row := CoreRoll.deal(farm.world_seed, day, 0, guest_turn.level, guest_turn.mode)
	var finish := [guest_turn.ticket, _solve_picks(row)]
	var held: Dictionary = farm._cave_core_turns[who]
	held.from = Time.get_ticks_msec() + 5000
	if _ask(guest, &"cave_core_finish", finish).ok:
		return "Paid too soon."
	held.from = 0
	if _ask(guest, &"cave_core_finish", [finish[0], finish[1] + 1]).ok or farm.skill_xp("earthworks", who) > 0:
		return "Paid for misaligned core."
	# Drop the finish reply and replay it: no double XP.
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"cave_core_finish", finish).ok or farm.holding_turn(who):
		return "Expected a lost reply to a paid turn."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("earthworks", who)
	var source := DataManager.get_record(&"skills", "core_" + row.rarity, "xp_sources")
	var expected_xp := roundi(float(source.xp) * SkillPaths.xp(farm, source, who))
	var replay: Dictionary = _ask(guest, &"cave_core_finish", finish)
	if not replay.ok or xp != expected_xp or farm.skill_xp("earthworks", who) != xp:
		return "Lost cached finish answer or paid twice."
	# Farm-wide once per day: host cannot also take the same slot.
	var host_after := farm.cave_core_start(0, day, Mode.OFF, ME, -33)
	if host_after.ok or host_after.reason != CaveCores.TAKEN:
		return "Completed core must be taken for the whole farm."
	if not farm.core_halves.is_empty():
		return "Farm core_halves must remain untouched."
	_host_sync.send_farm()
	if not _both(func() -> bool: return walkers.cave_job_poses.is_empty() and guest.commands.state.cave_cores == farm.cave_cores):
		return "Pose stayed or cave_cores failed to sync."
	# Next day resets the core.
	GameClock.elapsed_days += 1.0
	_stand(farm, ME, CaveCores.center(CaveCores.place(farm, 0, day + 1)))
	return "" if farm.cave_core_start(0, day + 1, Mode.OFF, ME, -34).ok else "Core did not reopen next day."


func test_leave_walk_cancel_and_day_roll() -> String:
	return _play(_interruptions)


func _interruptions(farm: GameStateScript, _guest_end: Node) -> String:
	var day := GameClock.get_day_index()
	var walkers: Node = farm._walkers()
	var area := WalkArea.get_area(MINE)
	for why: String in ["cancel", "leave", "walk", "gone", "day", "roll"]:
		var cell := CaveCores.place(farm, 0, day)
		_stand(farm, ME, CaveCores.center(cell))
		var start := farm.cave_core_start(0, day, Mode.OFF, ME, -41)
		if not start.ok:
			return start.reason
		match why:
			"cancel":
				farm.cave_core_cancel(-41, ME)
				var next := farm.cave_core_start(0, day, Mode.OFF, ME, -42)
				farm.cave_core_cancel(-41, ME)
				if not next.ok or not farm.holding_turn(ME) or farm.cave_core_finish(start.ticket, 0, ME).ok:
					return "Old page cancel affected the new turn."
				farm.cancel_turn(ME)
			"leave":
				walkers.leave_area(ME)
				_stand(farm, ME, CaveCores.center(cell))
			"walk":
				_stand(farm, ME, area.cell_to_world(area.spawn_cell))
				walkers.tick(Time.get_ticks_msec())
				_stand(farm, ME, CaveCores.center(cell))
			"gone":
				walkers._on_player_left(ME)
				_stand(farm, ME, CaveCores.center(cell))
			"roll":
				farm._on_day_started(day)
			"day":
				GameClock.elapsed_days += 1.0
				day += 1
				walkers.tick(Time.get_ticks_msec())
		if farm.cave_core_finish(start.ticket, 0, ME).ok or farm.skill_xp("earthworks", ME) > 0 or farm.holding_turn(ME):
			return "Kept or paid turn after " + why
	return ""
