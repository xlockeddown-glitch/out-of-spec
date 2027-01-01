extends "res://tests/coop_farm.gd"
## Slice 1140: a new farm's first certificates run out one at a time, the phone says so on the last pod
## morning that is in time, and WHAT NOW? has a row for it until the standard is on its way.

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const ROTARY: String = "rotary_table"
const KIT: String = "gravimetric_kit"
const CHAMBER: String = "humidity_generator"
const OURS: Array[String] = [ROTARY, KIT, CHAMBER]


func _notes(farm: Node, from: int) -> Array[String]:
	var out: Array[String] = []
	for line: String in farm.phone_log.slice(maxi(farm.phone_log.size() - (farm.phone_count - from), 0)):
		if line.begins_with("OIRM: The certificate for") or line.begins_with("OIRM: These certificates"):
			out.append(line)
	return out


## A bare farm with the clock at 06:00 of `day`, its pod in and its morning run.
func _dawn(farm: Node, day: int) -> Array[String]:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
	var from: int = farm.phone_count
	farm.drop_pod_present = false
	farm._on_day_started(day)
	return _notes(farm, from)


func _bare() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.credits = 5000
	return farm


## What a farm from before this slice has: all three on day 30.
func _old_days(farm: Node) -> void:
	for id: String in OURS:
		farm.get_sensor(id).cal_due_day = 30
		farm.certificates[id]["due_day"] = 30


func _clock(body: Callable) -> String:
	var was: float = GameClock.elapsed_days
	var out: String = body.call()
	GameClock.elapsed_days = was
	return out


func test_first_certificates_run_out_on_three_pod_days() -> String:
	var farm: GameStateScript = _bare()
	var days: Dictionary = {}
	var problem: String = ""
	for id: String in OURS:
		var sensor: DriftingSensor = farm.get_sensor(id)
		var due: int = sensor.cal_due_day
		if days.has(due) or due != farm.next_audit_day(due - 1) or due > sensor.cal_interval_days or farm.certificates[id]["due_day"] != due:
			problem = "%s runs out on day %d and its certificate says %s." % [id, due, farm.certificates[id]["due_day"]]
		days[due] = id
		farm.oirm_calibrate(id, due + 5)
		if sensor.cal_due_day != due + 5 + 30:
			problem = "The second certificate of %s should last the usual 30 days, not until day %d." % [id, sensor.cal_due_day]
	farm.free()
	return problem


func test_one_note_on_each_pod_morning_and_none_between() -> String:
	return _clock(func() -> String:
		var farm: GameStateScript = _bare()
		var problem: String = ""
		for day: int in range(16, 36):
			var said: Array[String] = _dawn(farm, day)
			var due: Array = OURS.filter(func(id: String) -> bool: return farm.get_sensor(id).cal_due_day == day)
			if said.size() != due.size() or (not due.is_empty() and not (said[0].contains(farm.instrument_name(due[0]).substr(1)) \
					and said[0].contains("runs out today") and said[0].contains("150 CR") and said[0].contains("18:00") and said[0].contains("back on day %d." % (day + 5)))):
				problem = "Day %d: %s" % [day, said]
				break
			for id: String in due:
				var sent: Dictionary = farm.send_to_oirm(id)
				if not sent.ok:
					problem = "Day %d: not sent: %s" % [day, sent]
		if problem == "" and not OURS.all(func(id: String) -> bool: return farm.get_sensor(id).cal_due_day >= 55):
			problem = "A standard sent on the day of its note was not renewed."
		farm.free()
		return problem)


func test_an_old_save_keeps_its_days_and_gets_one_note_for_all() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		_old_days(GameState)
		var old: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
		GameState.new_farm()
		var problem: String = SaveGame.restore(old)
		if problem == "":
			problem = _old_farm(GameState)
		SaveGame.restore(saved)
		return problem)


func _old_farm(farm: Node) -> String:
	farm.credits = 5000
	for id: String in OURS:
		if farm.get_sensor(id).cal_due_day != 30 or farm.certificates[id]["due_day"] != 30:
			return "The old save's %s moved to day %d." % [id, farm.get_sensor(id).cal_due_day]
	for day: int in [20, 25]:
		if not _dawn(farm, day).is_empty():
			return "A note came on day %d, too early for day 30." % day
	var said: Array[String] = _dawn(farm, 30)
	if said.size() != 1 or not OURS.all(func(id: String) -> bool: return said[0].contains(farm.instrument_name(id).substr(1) + " (day 30)")):
		return "Expected one note for all three: %s" % [said]
	var row: Dictionary = WhatNow._farm(farm, farm.local_player_id, [])
	if not str(row.get("id")).begins_with("send/") or not row.why.contains("runs out today"):
		return "The old save has no row: %s" % [row]
	# Nobody sent them, so the next pod morning says what is so now.
	said = _dawn(farm, 35)
	return "" if said.size() == 1 and said[0].contains("have run out:") else "Expected the late note: %s" % [said]


func test_one_that_cannot_go_is_left_out() -> String:
	return _clock(func() -> String:
		var farm: GameStateScript = _bare()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9.0)
		farm.drop_pod_present = true
		var problem: String = ""
		if StandardsDue.to_send(farm, 20) != [ROTARY]:
			problem = "Expected the rotary table: %s" % [StandardsDue.to_send(farm, 20)]
		farm.tagged_instruments.append(ROTARY)
		if not StandardsDue.to_send(farm, 20).is_empty():
			problem = "A tagged standard was listed."
		farm.tagged_instruments.clear()
		# A bought one needs the OIRM account.
		farm.owned_standards["field_meter_dc"] = 1
		farm.get_sensor("field_meter_dc").cal_due_day = 21
		if farm.send_to_oirm("field_meter_dc").ok or StandardsDue.to_send(farm, 20) != [ROTARY]:
			problem = "A standard that OIRM would refuse was listed."
		farm.free()
		return problem)


func _row(who: String) -> Dictionary:
	for row: Dictionary in WhatNow.ideas(GameState, who):
		if row.id.begins_with("send/"):
			return row
	return {}


func test_the_row_comes_with_the_pod_and_leaves_when_it_is_sent() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		var result: String = _rows()
		SaveGame.restore(saved)
		return result)


func _rows() -> String:
	var who: String = GameState.local_player_id
	GameState.credits = 1000
	GameClock.elapsed_days = GameClock.elapsed_at_hour(16, 9.0)
	GameState.drop_pod_present = false
	if not _row(who).is_empty():
		return "The row came before the pod that is in time."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9.0)
	GameState.drop_pod_present = true
	var row: Dictionary = _row(who)
	if row.get("id") != "send/" + ROTARY or row.kind != "Farm" or row.place != "cal_lab" or not row.text.contains("PX-1 rotary table") \
			or not row.why.contains("runs out today") or not row.why.contains("18:00"):
		return "Day 20: %s" % [row]
	GameState.credits = 10
	if not _row(who).is_empty():
		return "The row came without the credits for the trip."
	GameState.credits = 1000
	GameState.drop_pod_present = false
	GameClock.elapsed_days = GameClock.elapsed_at_hour(22, 9.0)
	for id: String in GameState.unit_ids():
		GameState.get_sensor(id).cal_due_day = 40
	GameState.cistern_liters = 100.0
	row = _row(who)
	if not str(row.get("why")).contains("ran out on day 20") or not row.why.contains("300 CR") or not row.why.contains("day 25"):
		return "Day 22: %s" % [row]
	if WhatNow._done(GameState, who, row):
		return "A chosen row was done before the standard was sent."
	if not GameState.send_to_oirm(ROTARY).ok or not _row(who).is_empty() or not WhatNow._done(GameState, who, row):
		return "The row stayed after the standard was sent."
	# The pod's row comes before a crop, which can wait.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(25, 9.0)
	GameState.drop_pod_present = true
	GameState.till(Vector3i.ZERO, who)
	if GameState.plant_crop(Vector3i.ZERO, "", 0, who) != "":
		return "Could not plant."
	GameState.plantings[Vector3i.ZERO].days_grown = 100
	if _row(who).get("id") != "send/" + KIT:
		return "The ripe crop hid the pod's row: %s" % [WhatNow.ideas(GameState, who)]
	return ""


func test_a_guest_reads_the_note_sees_the_row_and_sends_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		farm.credits = 1000
		farm.credits_changed.emit(farm.credits)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 9.0)
		farm.drop_pod_present = true
		farm.drop_pod_changed.emit(true)
		farm.post_phone(StandardsDue.pod_note(farm, 20))
		_host_sync.send_farm()
		if not _both(func() -> bool: return copy.drop_pod_present and copy.credits == farm.credits and not _notes(copy, 0).is_empty()):
			return "The guest never heard of the pod and the note: %s, %s CR, %s, sent %s" % [copy.drop_pod_present, copy.credits, copy.phone_log, farm.phone_log]
		var wanted: Array[String] = ["send/" + ROTARY]
		var row: Dictionary = WhatNow._farm(copy, who, wanted)
		if row.get("id") != "send/" + ROTARY or row.why != StandardsDue.row_why(farm, ROTARY, 20):
			return "The guest's row: %s" % [row]
		var sent: Variant = _ask(guest, &"send_to_oirm", [ROTARY])
		if not sent is Dictionary or not sent.get("ok", false):
			return "The guest could not send it: %s" % [sent]
		if not _both(func() -> bool: return copy.at_oirm.has(ROTARY)):
			return "The guest never heard that it went."
		if not WhatNow._done(copy, who, row) or WhatNow._farm(copy, who, wanted).get("id") == "send/" + ROTARY:
			return "The guest's row stayed after the standard was sent."
		return "")
