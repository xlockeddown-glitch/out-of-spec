extends "res://tests/test_collapse_coop.gd"
## Chet Delivers over a real connection: a guest can send with him and reads the same log.

const Case: GDScript = preload("res://tests/test_chet_errands.gd")


# The collapse's own runs in their own file.
func test_a_guest_sees_the_recall_and_takes_a_walk_in() -> String:
	return ""


func test_a_late_guest_sees_the_same_colony() -> String:
	return ""


func test_a_guest_sends_with_him_and_reads_the_log() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		if (_ask(guest, &"send_with_chet", ["rotary_table"]) as Dictionary).ok:
			return "Not before he calls."
		Case.open(farm)
		if not _synced(guest) or copy.errands_stage != "open":
			return "The guest should know he called: %s" % copy.certainty_state
		for bad: Array in [[], ["rotary_table", _guest_id()], [3], [["rotary_table"]], [null]]:
			var turned: Variant = _ask(guest, &"send_with_chet", bad)
			if turned is Dictionary and turned.get("ok", false) or farm.at_oirm.has("rotary_table"):
				return "%s is no command." % [bad]
		var answer: Variant = _ask(guest, &"send_with_chet", ["rotary_table"])
		if not answer is Dictionary or not answer.ok or not _synced(guest) or not copy.at_oirm.has("rotary_table"):
			return "A guest sends: %s" % answer
		if ChetErrands.back_day(copy) != ChetErrands.back_day(farm) or ChetErrands.back_day(copy) <= 0:
			return "The same day for both."
		# The second of two: one crate goes.
		if farm.send_with_chet("torque_standard", GameState.HOST_PLAYER_ID).ok or (_ask(guest, &"send_with_chet", ["torque_standard"]) as Dictionary).ok or farm.at_oirm.has("torque_standard"):
			return "One crate at a time for the whole farm."
		var day: int = ChetErrands.back_day(farm)
		Case.Base.set_day(day)
		farm._receive_oirm_returns(day)
		if not _synced(guest) or copy.certainty_state != farm.certainty_state or ChetErrands.state_of(copy).log.size() != 1:
			return "The same log: %s" % copy.certainty_state
		if ChetErrands.log_line(ChetErrands.state_of(copy).log[0]) != ChetErrands.log_line(ChetErrands.crate(farm.world_seed, 1, "rotary_table").merged({ "day": day })):
			return "The same words."
		return "")


func test_a_late_guest_sees_the_log() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		Case.open(farm)
		Case.carry(farm)
		var late: Node = _join()
		if late == null:
			return "No late guest."
		return "" if late.commands.state.certainty_state == farm.certainty_state and late.commands.state.errands_stage == "running" else "A late guest: %s" % late.commands.state.certainty_state)
