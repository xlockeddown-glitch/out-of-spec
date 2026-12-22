extends "res://tests/test_claim_coop.gd"
## Form T-4 over a real connection: both players sign, either does the rest, and the host decides.

const Rules: GDScript = preload("res://tests/test_form_t4.gd")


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


func _open(farm: GameStateScript) -> void:
	Rules.exported(farm, 5)
	farm.audit_log.append({ "day": 6 })
	TransferCase.dawn(farm, 7)
	farm.update_quests()


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.transfer_state == farm.transfer_state and copy.transfer_stage == farm.transfer_stage)


func test_both_sign_and_a_guest_does_the_rest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_open(farm)
		if not _synced(guest) or copy.transfer_stage != "draft" or not copy.quest_state.has("form_t4"):
			return "The guest should see the form and its quest."
		var refused: Variant = _ask(guest, &"transfer_sign")
		if refused.ok or not farm.transfer_state.signed.is_empty():
			return "The form is in the dome: %s" % [refused]
		_in_dome(farm)
		if not (_ask(guest, &"transfer_sign") as Dictionary).ok or farm.transfer_stage != "draft" or farm.transfer_state.signed != [copy.local_player_id]:
			return "The guest's name, under who the connection says they are: %s" % farm.transfer_state
		if not farm.transfer_sign(farm.local_player_id).ok or not _synced(guest) or copy.transfer_stage != "signed":
			return "With both names it goes in."
		TransferCase.dawn(farm, 8)
		for job: Array in [[&"transfer_read", ["ice"]], [&"transfer_read", ["gallium"]], [&"transfer_call", ["in"]]]:
			if not (_ask(guest, job[0], job[1]) as Dictionary).ok or not _synced(guest):
				return "%s failed or did not reach the guest." % [job]
		if copy.transfer_stage != "certified" or (_ask(guest, &"transfer_kettle") as Dictionary).ok:
			return "She isn't here yet, whatever the guest asks."
		GameClock.elapsed_days = TransferCase.arrives_at(farm.transfer_state)
		TransferCase.tick(farm)
		_in_dome(farm)
		if not _synced(guest) or not (_ask(guest, &"transfer_kettle") as Dictionary).ok or not _synced(guest):
			return "The guest puts the kettle on."
		if copy.transfer_stage != "resident" or int(copy.quest_state.form_t4.done) < 0:
			return "Both farms should have her."
		for id: String in farm.standard_ids() + farm.unit_ids():
			farm.get_sensor(id).cal_due_day = GameClock.get_day_index() + 40
		farm.get_sensor(farm.HYGROMETER_ID).cal_due_day = GameClock.get_day_index() - 1
		var left: Variant = _ask(guest, &"transfer_leave_out", [farm.HYGROMETER_ID])
		return "" if left.ok and farm.transfer_state.tonight == farm.HYGROMETER_ID and _synced(guest) else "The guest may use the night bench: %s" % [left])


func test_a_guest_can_not_skip_the_band_or_the_order() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_open(farm)
		_in_dome(farm)
		farm.credibility = 0
		guest.commands.state.credibility = 100
		if (_ask(guest, &"transfer_sign") as Dictionary).ok:
			return "The host's band counts, not the guest's copy."
		for job: Array in [[&"transfer_read", ["ice"]], [&"transfer_call", ["in"]], [&"transfer_kettle", []], [&"transfer_leave_out", ["hygrometer"]]]:
			var answer: Variant = _ask(guest, job[0], job[1])
			if not answer is Dictionary or answer.ok:
				return "%s came too early: %s" % [job, answer]
		return "" if farm.transfer_stage == "draft" and farm.transfer_state.reads.is_empty() else "Nothing should have moved.")


func test_a_guest_who_leaves_unsigned_holds_nothing_up() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_open(farm)
		_in_dome(farm)
		farm.transfer_sign(farm.local_player_id)
		if farm.transfer_stage != "draft":
			return "It waits for the guest."
		guest.leave()
		if not _both(func() -> bool: return _host_end.players.size() == 1):
			return "The guest should be gone."
		CoopSession.players.assign(_host_end.players)
		farm._on_time_advanced(0.001)
		return "" if farm.transfer_stage == "signed" else "The host's name is enough now.")


func test_a_late_guest_sees_the_reading() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_open(farm)
		farm.transfer_state.signed = ["player_1"]
		farm.transfer_state.signed_day = 7
		farm.transfer_state.stage = "case"
		farm.transfer_read("ice", farm.local_player_id)
		var late: Node = _join()
		return "" if late != null and late.commands.state.transfer_state == farm.transfer_state else "A late guest should see it.")
