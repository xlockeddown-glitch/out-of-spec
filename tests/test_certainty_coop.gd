extends "res://tests/test_claim_coop.gd"
## Certainty Plus over a real connection: a guest may do every step, the host decides, and both see
## the same stickers, offers and folder.

const Rules: GDScript = preload("res://tests/test_certainty.gd")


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


func _in_dome(farm: GameStateScript) -> void:
	for id: String in _host_end.players:
		farm.player_places[id] = [ZonePresence.DOME, 0]


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool:
		return copy.certainty_state == farm.certainty_state and copy.certainty_log == farm.certainty_log and copy.job_board == farm.job_board)


func test_a_guest_subscribes_calibrates_and_cancels() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.credits = 500
		Rules.reach(farm, "called")
		if (_ask(guest, &"certainty_step", ["hear"]) as Dictionary).get("ok", false):
			return "The radio is in the dome."
		_in_dome(farm)
		var told: Array[int] = [0]
		copy.certainty_changed.connect(func() -> void: told[0] += 1)
		for job: String in ["hear", "subscribe"]:
			var answer: Variant = _ask(guest, &"certainty_step", [job])
			if not answer.get("ok", false) or not _synced(guest):
				return "%s: %s" % [job, answer]
		Rules.let_go(farm, Rules.HYGRO)
		CertaintyCase.dawn(farm, GameClock.get_day_index())
		if not _synced(guest) or told[0] < 3 or not CertaintyCase.is_stickered(copy, Rules.HYGRO) or copy.credits != 500 - CertaintyCase.price():
			return "The guest should see the sticker and the charge: %s, %d CR." % [copy.certainty_state, copy.credits]
		var day: int = GameClock.get_day_index()
		if TagOut.sticker(copy, Rules.HYGRO, day) != TagOut.sticker(farm, Rules.HYGRO, day) or copy.exposure_text() != farm.exposure_text():
			return "Both read the same panel and the same phone."
		var row: Variant = _ask(guest, &"calibrate_at_bench", [Rules.HYGRO])
		if not _synced(guest) or CertaintyCase.is_stickered(copy, Rules.HYGRO) or CertaintyCase.records(farm).size() != 1:
			return "The guest's calibration goes in the folder once: %s" % [row]
		if CertaintyCase.record_text(copy, copy.certainty_log[0]) != CertaintyCase.record_text(farm, farm.certainty_log[0]):
			return "Both read the same record."
		if not (_ask(guest, &"certainty_step", ["cancel"]) as Dictionary).ok or not _synced(guest) or copy.certainty_stage != "heard":
			return "A guest may stop it."
		return "" if copy.quest_state.has("presumed_innocent") else "The guest should have the quest.")


func test_a_guest_sees_a_stickered_offer_and_not_its_as_found() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.credibility = 40
		farm.lab_xp = 1000000
		Rules._in_date(farm)
		Rules.reach(farm, "heard")
		farm.refresh_job_board(GameClock.get_day_index())
		_in_dome(farm)
		if not _synced(guest):
			return "The board should reach the guest."
		for i: int in copy.job_board.size():
			var offer: Dictionary = copy.job_board[i]
			if offer.has("sticker"):
				if offer.has("as_found") or offer.has("as_found_result"):
					return "The offer gives it away."
				if _ask(guest, &"accept_job", [i, str(offer.id)]) != "":
					return "The guest may take it."
				if copy.active_jobs.any(func(job: Dictionary) -> bool: return job.has("as_found")):
					return "The job gives it away."
				var result: Variant = _ask(guest, &"complete_job", [farm.active_jobs[-1].job_id])
				return "" if result is Dictionary and result.ok and _synced(guest) and copy.certainty_log.size() == 1 else "Done: %s" % [result]
		return "No stickered offer.")


func test_a_late_guest_sees_the_stickers() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.credits = 500
		Rules.reach(farm, "subscribed")
		Rules.let_go(farm, Rules.HYGRO)
		CertaintyCase._put_on(farm, GameClock.get_day_index())
		var late: Node = _join()
		return "" if late != null and late.commands.state.certainty_state == farm.certainty_state else "A late guest should see them.")
