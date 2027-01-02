extends RefCounted
## Slice 1071: on days 2 to 4 the phone rings at most twice at wake-up, with the useful messages first,
## and the rest come one by one over the day.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const MORNING: Array[String] = [
	"DAY 2  [Drop-Pod Dispatch] Your seed order landed 5 m outside the plot.",
	"QUEST DONE: First Calibration. Reward: 50 CR, 50 lab XP.",
	"MASA: Welcome to Pavonis Shelf.",
	"LIN: New quest, The Thirsty Probe. Set its zero for me.",
	"MASA: New quest, The Sticky Catch. Calibrate it.",
	"BRAM: Could you mine me two seams? Today's ask: mine two fissures for Bram.",
]
const RINGS: Array[int] = [3, 4, 2, 1, 5, 0]
## Longer than gather_seconds in data/morning_post.json.
const A_MOMENT: float = 1.4

var _rang: Array[String] = []


func _hear(text: String) -> void:
	_rang.append(text)


## Runs `body` on the real farm state with the clock at 06:00 of `day`.
func _at_dawn(day: int, body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Array = [GameClock.paused, FarmCommands.guest, GameClock.elapsed_days]
	GameClock.paused = true
	FarmCommands.guest = false
	MorningPost.forget()
	GameClock.elapsed_days = float(day - 1)
	_rang.clear()
	GameState.phone_message.connect(_hear)
	var out: Variant = await body.call()
	GameState.phone_message.disconnect(_hear)
	FarmCommands.guest = before[1]
	GameClock.elapsed_days = before[2]
	SaveGame.restore(held)
	GameClock.paused = before[0]
	MorningPost.forget()
	return out if out is String else "The test stopped early."


func _post_morning() -> void:
	for line: String in MORNING:
		GameState.post_phone(line)


func _to(day: int, hour: float) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
	MorningPost.tick(GameState)


func _a_moment() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(A_MOMENT, true, false, true).timeout


func test_two_messages_ring_at_wake_up_and_the_rest_follow() -> String:
	return await _at_dawn(2, func() -> String:
		_post_morning()
		if not _rang.is_empty():
			return "The phone rang before the morning's messages were sorted: %s" % [_rang]
		if GameState.phone_log.slice(-MORNING.size()) != MORNING:
			return "The farm's log should have every line at once, in order."
		_to(2, 6.1)
		if _rang != [MORNING[RINGS[0]], MORNING[RINGS[1]]]:
			return "At wake-up it rang for %s" % [_rang]
		_to(2, 6.9)
		if _rang.size() != 2:
			return "A third message came before an hour was over."
		for i: int in range(2, MORNING.size()):
			_to(2, 6.2 + 1.1 * (i - 1))
			if _rang.size() != i + 1 or _rang[i] != MORNING[RINGS[i]]:
				return "Message %d was wrong: %s" % [i + 1, _rang]
		_to(2, 20.0)
		return "" if _rang.size() == MORNING.size() else "A message rang twice.")


func test_urgent_lines_and_other_times_ring_at_once() -> String:
	var problem: String = await _at_dawn(2, func() -> String:
		GameState.post_phone("STORM WARNING: stay home.")
		if _rang.size() != 1:
			return "A storm warning waited."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 9.0)
		GameState.post_phone(MORNING[3])
		return "" if _rang.size() == 2 else "A message in the middle of the day waited.")
	if problem != "":
		return problem
	return await _at_dawn(8, func() -> String:
		_post_morning()
		return "" if _rang.size() == MORNING.size() else "Day 8 should be as before.")


func test_what_did_not_ring_never_rings_the_next_morning() -> String:
	return await _at_dawn(2, func() -> String:
		GameState.phone_replay_lines(40)
		_post_morning()
		_to(2, 6.1)
		GameClock.elapsed_days = 2.0
		GameState.post_phone("BRAM: New quest, The Pit.")
		_to(3, 6.1)
		for hour: int in range(8, 22):
			_to(3, hour)
		if _rang.slice(2) != ["BRAM: New quest, The Pit."]:
			return "Day 3 rang for %s" % [_rang.slice(2)]
		for line: String in MORNING:
			if not line in GameState.phone_log:
				return "This line left the farm's log: " + line
		# A player who was in the dome all day finds the lines in the phone's log back on the farm.
		return "" if MORNING[1] in GameState.phone_replay_lines(40) else "A line that never rang is in no log.")


## Day 5 is the first audit. Its lines ring at once, and nothing that waited on day 4 comes with them.
func test_the_first_audit_rings_at_once_with_day_four_left_over() -> String:
	return await _at_dawn(1, func() -> String:
		GameClock.elapsed_days = 0.0
		GameState.new_farm()
		GameState.audit_grace_used = true
		GameState.get_sensor(GameState.TIRE_ID).error = 40.0
		MorningPost.forget()
		GameClock.elapsed_days = 3.0
		for title: String in ["One", "Two", "Three", "Four"]:
			GameState.post_phone("BRAM: New quest, %s." % title)
		_to(4, 6.1)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 23.0)
		if not MorningPost.waits(GameState.phone_count):
			return "Nothing was left over, so this shows nothing."
		_rang.clear()
		var before: int = GameState.phone_count
		GameClock.skip_to_next_morning()
		var posted: Array = Array(GameState.phone_log.slice(before - GameState.phone_count))
		if _rang != Array(posted.filter(MorningPost.is_urgent), TYPE_STRING, &"", null):
			return "The audit morning posted %s and rang for %s" % [posted, _rang]
		for start: String in ["AUDIT DAY 5", AuditReport.PHONE_FAILED.get_slice("%", 0), "TOTAL FINE"]:
			if not _rang.any(func(line: String) -> bool: return line.begins_with(start)):
				return "The audit did not say '%s': %s" % [start, _rang]
		return "")


func test_the_first_two_ring_while_the_clock_stands_still() -> String:
	return await _at_dawn(2, func() -> String:
		for line: String in ["LIN: Good morning.", "LIN: The kettle is on.", MORNING[0], MORNING[3]]:
			GameState.post_phone(line)
		await _a_moment()
		if GameClock.get_hour() != 6.0:
			return "The clock moved, so this shows nothing."
		return "" if _rang == [MORNING[3], "LIN: Good morning."] else "With the clock stopped it rang for %s" % [_rang])


func test_a_clock_jump_does_not_ring_for_everything() -> String:
	return await _at_dawn(2, func() -> String:
		_post_morning()
		GameClock.advance(5.0 / 24.0)
		if _rang.size() != 2:
			return "A jump of five hours from 06:00 rang %d times." % _rang.size()
		GameClock.advance(5.0 / 24.0)
		return "" if _rang.size() == 3 else "The next jump rang for %s" % [_rang.slice(2)])


func test_each_urgent_line_rings_at_once_at_wake_up() -> String:
	for line: String in [StormForecast.LINE, "STORM TODAY: dust in the air.", "AUDIT DAY 3: Inspector Vance and AUD-1T have landed.",
			"Sold 4 Sulfur Wheat for 80 CR.", "LIN: Bought 2 wheat seeds for 10 CR.",
			AuditReport.PHONE_FAILED % "Steering (overdue)", "TOTAL FINE 90 CR. Balance 10 CR.", "MANAGER: Caught it before Vance got in: Steering.",
			"AUD-1T: This unit is leaving now.", "ROBOT: Pip has stopped work: Probe out of tolerance.", "LAB: Scale, 90 m since its last calibration. It is OVERDUE from here on.",
			"ROVER: Fuel low. Less than a quarter tank left.", "AUTOPILOT: The way is blocked. Route stopped.", "FUEL: The can is on the rack.", "PUMP: Meter 5 L into rover."]:
		var problem: String = await _at_dawn(3, func() -> String:
			_post_morning()
			GameState.post_phone(line)
			return "" if _rang == [line] else "After '%s' the phone had rung for %s" % [line, _rang])
		if problem != "":
			return problem
	return await _at_dawn(3, func() -> String:
		GameState.post_phone("VANCE: New quest, STORM and AUDIT.")
		return "" if _rang.is_empty() else "An offer counted as urgent because of its words.")


func test_a_scene_change_lists_waiting_messages_once_and_a_load_lets_them_go() -> String:
	return await _at_dawn(2, func() -> String:
		GameState.phone_replay_lines(40)
		_post_morning()
		var listed: PackedStringArray = GameState.phone_replay_lines(40)
		if Array(listed.slice(-MORNING.size())) != Array(MORNING) or not _rang.is_empty():
			return "A scene change should list every waiting message and ring for none: %s %s" % [listed, _rang]
		_to(2, 6.1)
		var bytes: PackedByteArray = SaveGame.to_file_bytes(SaveGame.snapshot())
		var found: Dictionary = SaveGame.from_file_bytes(bytes, "user://quiet_morning_test.save")
		var problem: String = SaveGame.restore(found["data"])
		if problem != "":
			return problem
		for line: String in GameState.phone_replay_lines(40):
			if line in [MORNING[1], MORNING[3], MORNING[4], MORNING[5]]:
				return "A loaded farm listed this line as new: " + line
		await _a_moment()
		_to(2, 12.0)
		return "" if _rang.size() == 2 else "A loaded farm rang for the old morning.")


## A friend's game gets the host's morning through FarmSync, in time and with its clock already past it.
func test_a_guest_gets_two_first_messages_early_or_late() -> String:
	for hour: float in [6.0, 6.4]:
		var problem: String = await _at_dawn(2, func() -> String:
			var host: GameStateScript = GameStateScript.new()
			var out: String = await _guest_morning(host, hour)
			host.free()
			return out)
		if problem != "":
			return "At %s: %s" % [hour, problem]
	return ""


func _guest_morning(host: GameStateScript, hour: float) -> String:
	host.new_farm()
	FarmCommands.guest = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 23.0)
	var problem: String = FarmSync.join(FarmSync.capture(host), GameState)
	_rang.clear()
	for line: String in MORNING:
		host.post_phone(line)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour)
	problem += FarmSync.update(FarmSync.capture(host), GameState)
	GameClock.guest_time_shown.emit()
	if problem != "" or not _rang.is_empty():
		return "The guest's phone rang before the lines were sorted: %s %s" % [problem, _rang]
	await _a_moment()
	if _rang != [MORNING[RINGS[0]], MORNING[RINGS[1]]]:
		return "The guest's phone rang for %s" % [_rang]
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour + 1.5)
	GameClock.guest_time_shown.emit()
	if _rang.size() != 3:
		return "The guest's third message did not come."
	host.post_phone("BRAM: Nice work.")
	problem = FarmSync.update(FarmSync.capture(host), GameState)
	return problem if problem != "" or _rang.back() == "BRAM: Nice work." else "A later message waited on the guest."


func test_a_real_night_on_a_new_farm_rings_twice() -> String:
	return await _at_dawn(1, func() -> String:
		GameClock.elapsed_days = 0.0
		GameState.new_farm()
		MorningPost.forget()
		for day: int in [2, 3, 4]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day - 1, 23.0)
			_rang.clear()
			var before: int = GameState.phone_count
			GameClock.skip_to_next_morning()
			GameClock.advance(0.1 / 24.0)
			var today: PackedStringArray = GameState.phone_log.slice(before - GameState.phone_count) if GameState.phone_count > before else PackedStringArray()
			var dawn: Array[String] = _rang.filter(func(line: String) -> bool: return not MorningPost.is_urgent(line))
			if Array(today).filter(func(line: String) -> bool: return not MorningPost.is_urgent(line)).size() < 2:
				return "Morning %d had too few messages to test with: %s" % [day, today]
			for line: String in dawn:
				if not line in today:
					return "Morning %d rang for a message of the day before: %s" % [day, line]
			if dawn.is_empty() or dawn.size() > 2:
				return "Morning %d rang for %d messages: %s" % [day, dawn.size(), dawn]
		return "")


## On the real farm, phone in hand or put away: the log lists a message at once and without a sound, and
## it is still there only once after it rings.
func test_the_farms_phone_lists_every_message_at_once_and_only_once() -> String:
	return await (preload("res://tests/test_first_hour.gd").new() as RefCounted)._on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		var hud: Control = farm.get(&"_hud")
		var was: bool = hud.put_away
		var problem: String = ""
		for away: bool in [false, true]:
			hud.put_away = away
			problem = _watch_the_log(hud)
			if problem != "":
				problem = "%s: %s" % ["Put away" if away else "In hand", problem]
				break
		hud.put_away = was
		MorningPost.forget()
		return problem)


func _watch_the_log(hud: Control) -> String:
	MorningPost.forget()
	hud._log_lines.clear()
	hud._comms_entries.clear()
	hud.strip._lines.clear()
	GameState.phone_forget_unread()
	GameClock.elapsed_days = 1.0
	_post_morning()
	var shown: Array = Array(hud._log_lines)
	if shown != MORNING.map(_as_shown):
		return "Before anything rang the log shows %s" % [shown]
	if not hud.strip._lines.is_empty():
		return "The watch announced a message that waits: %s" % [hud.strip._lines]
	if not GameState.phone_unread_log or not hud._comms_entries.all(func(entry: Dictionary) -> bool: return entry.unread):
		return "The waiting messages are not marked unread."
	_to(2, 6.1)
	_to(2, 7.2)
	var order: Array = [0, 1, 5, 3, 4, 2].map(func(i: int) -> String: return _as_shown(MORNING[i]))
	if Array(hud._log_lines) != order or hud._comms_entries.map(func(entry: Dictionary) -> String: return entry.raw) != order:
		return "After three rang the log shows %s" % [hud._log_lines]
	if hud.put_away and hud.strip._lines.map(func(line: Dictionary) -> String: return line.text).filter(func(text: String) -> bool: return "Thirsty Probe" in text).is_empty():
		return "The watch did not announce a message that rang: %s" % [hud.strip._lines]
	var again: PackedStringArray = GameState.phone_replay_lines(40)
	for i: int in [1, 3, 4]:
		if MORNING[i] in again:
			return "A scene change would list this line as new: " + MORNING[i]
	return ""


func _as_shown(line: String) -> String:
	return PlayerText.glue(PlayerText.clean(line))
