extends "res://tests/test_claim_coop.gd"
## The Long Recal over a real connection: a guest takes it on, sends the standards, calibrates
## and asks for the audit; the host decides.

const Recal: GDScript = preload("res://tests/test_long_recal.gd")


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
	return _both(func() -> bool: return copy.recal_state == farm.recal_state and copy.recal_stage == farm.recal_stage \
		and copy.cal_log.size() == farm.cal_log.size() and copy.at_oirm == farm.at_oirm)


func test_a_guest_does_the_whole_thing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		Recal.let_slide(farm)
		if not _synced(guest) or copy.recal_stage != "offered":
			return "The guest should see the offer."
		if (_ask(guest, &"recal_start", [[]]) as Dictionary).ok:
			return "It is taken on at the bench in the dome."
		_in_dome(farm)
		var told: Array[int] = [0]
		copy.recal_changed.connect(func() -> void: told[0] += 1)
		if not (_ask(guest, &"recal_start", [[Recal.PROBE]]) as Dictionary).ok or not _synced(guest) or copy.recal_stage != "running" or told[0] == 0:
			return "The guest takes it on, and sees it."
		if farm.is_tagged(Recal.PROBE) or copy.tagged_instruments != farm.tagged_instruments:
			return "What the guest left in use stays in use, on both."
		var refused: Variant = _ask(guest, &"calibrate_at_bench", [Recal.HYGRO])
		if not refused.get("refused", false) or not str(refused.reason).contains("Calibrate that one first."):
			return "The guest's bench has the same order: %s" % [refused]
		if RecoveryChain.phone_text(copy) != RecoveryChain.phone_text(farm) or RecoveryChain.refusal(copy, Recal.HYGRO) != str(refused.reason):
			return "Both phones and both benches say the same."
		if not (_ask(guest, &"recal_send") as Dictionary).ok or not _synced(guest) or copy.at_oirm.is_empty():
			return "The guest sends the standards up."
		farm._receive_oirm_returns(Recal.today() + 1)
		GameClock.elapsed_days += 1.0
		_in_dome(farm)
		if (_ask(guest, &"recal_ask") as Dictionary).ok:
			return "Not yet."
		if (_ask(guest, &"calibrate_at_bench", [Recal.HYGRO]) as Dictionary).get("refused", false):
			return "Its standard is back."
		var why: String = Recal.calibrate_all(farm)
		if why != "":
			return why
		if not _synced(guest) or copy.recal_stage != "clean" or not (_ask(guest, &"recal_ask") as Dictionary).ok or not _synced(guest) or copy.recal_stage != "asked":
			return "The guest asks for the audit: '%s'." % copy.recal_stage
		GameClock.elapsed_days += float(int(farm.recal_state.audit) - Recal.today())
		RecoveryChain.dawn(farm, Recal.today())
		return "" if _synced(guest) and copy.recal_stage == "stamped" and copy.recal_state.stamps == farm.recal_state.stamps else "Both have the stamp: %s" % copy.recal_state)


func test_a_guest_can_not_send_rubbish() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		Recal.let_slide(farm)
		_in_dome(farm)
		for job: Array in [[&"recal_send", []], [&"recal_ask", []], [&"recal_stop", []]]:
			if (_ask(guest, job[0], job[1]) as Dictionary).ok:
				return "%s came too early." % [job]
		if (_ask(guest, &"recal_start", ["hygrometer"]) as Dictionary).ok:
			return "A word is no list."
		# An unknown name tags nothing more and nothing less.
		return "" if (_ask(guest, &"recal_start", [["no_such_thing"]]) as Dictionary).ok and farm.is_tagged(Recal.HYGRO) \
			and RecoveryChain.problem(farm.recal_state) == "" else "An unknown name is left aside.")


func test_a_late_guest_sees_how_far_it_is() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		var why: String = Recal.begin(farm)
		if why != "":
			return why
		farm.recal_send()
		var late: Node = _join()
		return "" if late != null and late.commands.state.recal_state == farm.recal_state \
			and RecoveryChain.phone_text(late.commands.state) == RecoveryChain.phone_text(farm) else "A late guest should see it.")


## The guest zeroes the gauge against an overdue controller, then against a good one. Both see
## what that costs, and the guest's bench has the papers its warning goes by.
func test_a_guest_loses_a_standards_evidence() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gauge: String = "reference_gauge"
		var above: String = "pressure_controller"
		var tire: String = "rover_tire_pressure"
		GameClock.elapsed_days = GameClock.elapsed_at_hour(Recal.DAY, 8.0)
		for id: String in [gauge, above]:
			farm.owned_standards[id] = Recal.today()
		Recal.in_order(farm)
		_in_dome(farm)
		farm.get_sensor(above).cal_due_day = Recal.today() - 1
		if not _synced(guest) or copy.standard_problem(above) != "overdue" or copy._untraceable_since_cal.has(gauge) \
				or copy.certificates.get(gauge, {}).get("day") != Recal.today():
			return "The guest should see the papers: '%s'" % copy.standard_problem(above)
		var first: Variant = _ask(guest, &"calibrate_at_bench", [gauge])
		if first.get("refused", false) or first.traceable or not _synced(guest) or not copy._untraceable_since_cal.has(gauge):
			return "It is adjusted, and the guest knows: %s" % [first]
		farm.oirm_calibrate(above, Recal.today())
		if not _synced(guest) or not (_ask(guest, &"calibrate_at_bench", [gauge]) as Dictionary).get("traceable", false) or not _synced(guest):
			return "Against a good controller it is a calibration."
		if not farm.suspect_units.has(tire) or not _both(func() -> bool: return copy.suspect_units == farm.suspect_units):
			return "Both see the suspects: %s, %s" % [farm.suspect_units, copy.suspect_units]
		if not copy._last_traceable_record(tire).get("suspect", false):
			return "And the record says so on the guest's screen."
		return "" if copy.phone_log.any(func(said: Variant) -> bool: return str(said).contains("nobody can tell how far off")) else "And the phone.")
