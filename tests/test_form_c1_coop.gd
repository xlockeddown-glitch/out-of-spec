extends "res://tests/test_claim_coop.gd"
## Form C-1 over a real connection: both players sign, a guest measures and states U, and no guest
## ever gets the capsule's value before OIRM gives it.

const ROBOT: String = "TR-4"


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


## Four robots at work, and the form is up.
func _open(farm: GameStateScript) -> void:
	for i: int in 4:
		farm.robots["TR-%d" % (i + 1)] = { "frame": "trellis", "name": "Robot", "state": "released", "done_day": 1, "ordered_by": farm.local_player_id }
	farm._sync_robot_sensors(farm.robots)
	for id: String in farm.robot_sensor_ids(ROBOT) + ["torque_standard"]:
		farm.get_sensor(id).error = 0.0
	farm.get_sensor("torque_standard").cal_due_day = 1000
	farm.certificates["torque_standard"] = { "id": "TEST" }
	FormC1.dawn(farm, GameClock.get_day_index())
	farm.credential_state["stage"] = FormC1.POSTED
	farm.credential_changed.emit()
	farm.update_quests()


func _in_dome(farm: GameStateScript) -> void:
	for id: String in _host_end.players:
		farm.player_places[id] = [ZonePresence.DOME, 0]


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.credential_state == farm.credential_state and copy.credential_stage == farm.credential_stage)


func _blind(guest: Node) -> bool:
	return (guest.commands.state as GameStateScript).credential_secret.is_empty()


func test_a_guest_takes_the_exam_and_never_sees_the_value() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_open(farm)
		if FormC1.robot_of(farm) != ROBOT:
			return "The fourth robot is Sora-7: %s" % farm.credential_state
		if not _synced(guest) or copy.credential_stage != FormC1.POSTED or not copy.quest_state.has("form_c1"):
			return "The guest should see the form and its quest: %s %s" % [copy.credential_state, copy.quest_state.keys()]
		if (_ask(guest, &"credential_sponsor") as Dictionary).ok or not farm.credential_state.signed.is_empty():
			return "The form is in the dome."
		_in_dome(farm)
		if not (_ask(guest, &"credential_sponsor") as Dictionary).ok or farm.credential_stage != FormC1.POSTED or farm.credential_state.signed != [copy.local_player_id]:
			return "One of two names: %s" % farm.credential_state
		if (_ask(guest, &"credential_measure", [90]) as Dictionary).ok:
			return "Nothing to measure yet."
		if not farm.credential_sponsor(farm.local_player_id).ok or not _synced(guest) or copy.credential_stage != FormC1.EXAM:
			return "With both names it goes in."
		farm.credential_state["arrive_day"] = GameClock.get_day_index()
		FormC1.dawn(farm, GameClock.get_day_index())
		if farm.credential_secret.is_empty() or not _synced(guest) or not _blind(guest):
			return "The host draws the capsule, and only the host has it."
		var read: Variant = _ask(guest, &"credential_measure", [90])
		if not read.ok or not _synced(guest) or not _blind(guest) or copy.credential_state.reading.by != copy.local_player_id:
			return "The guest measures: %s" % [read]
		if (_ask(guest, &"credential_submit", ["guess"]) as Dictionary).ok or (_ask(guest, &"credential_submit", [7]) as Dictionary).ok:
			return "A U over the limit, or no choice at all, is refused."
		var sent: Variant = _ask(guest, &"credential_submit", ["whole"])
		if not sent.ok or not _synced(guest) or copy.credential_stage != FormC1.SPONSORED or not _blind(guest):
			return "An honest U and a sound robot pass: %s" % [sent]
		var late: Node = _join()
		if late == null or (late.commands.state as GameStateScript).credential_state != farm.credential_state:
			return "A late guest sees it as it is."
		return "" if _blind(late) else "A late guest got the secret.")


func test_a_late_guest_during_the_exam_gets_no_secret() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_open(farm)
		_in_dome(farm)
		if not (_ask(guest, &"credential_sponsor") as Dictionary).ok or not farm.credential_sponsor(farm.local_player_id).ok:
			return "Both sign."
		farm.credential_state["arrive_day"] = GameClock.get_day_index()
		FormC1.dawn(farm, GameClock.get_day_index())
		var late: Node = _join()
		if late == null or farm.credential_secret.is_empty():
			return "The capsule is here, and so is a third player."
		return "" if _blind(late) and _blind(guest) and (late.commands.state as GameStateScript).credential_stage == FormC1.EXAM else "The value went out.")


func test_either_keeps_the_lock_and_sponsors_later() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_open(farm)
		_in_dome(farm)
		if not farm.credential_sponsor(farm.local_player_id).ok or not (_ask(guest, &"credential_lock") as Dictionary).ok:
			return "The guest keeps the lock."
		if not _synced(guest) or farm.credential_stage != FormC1.LOCKED or not farm.credential_state.signed.is_empty():
			return "The lock takes the names off: %s" % farm.credential_state
		if not (_ask(guest, &"credential_sponsor") as Dictionary).ok or not farm.credential_sponsor(farm.local_player_id).ok:
			return "The lock can become sponsoring."
		return "" if _synced(guest) and farm.credential_stage == FormC1.EXAM else "It goes in after all.")


func test_no_synced_field_list_names_the_capsule() -> String:
	for changed: Variant in FarmSync.SHOWN_BY:
		if (FarmSync.SHOWN_BY[changed] as Array).has("credential_secret"):
			return "%s sends the capsule's value." % changed
	return ""
