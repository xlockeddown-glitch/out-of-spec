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
	return await _at_dawn(5, func() -> String:
		_post_morning()
		return "" if _rang.size() == MORNING.size() else "Day 5 should be as before.")


func test_only_a_new_quest_still_rings_the_next_morning() -> String:
	return await _at_dawn(2, func() -> String:
		GameState.post_phone("LIN: New quest, One.")
		GameState.post_phone("LIN: New quest, Two.")
		_post_morning()
		_to(2, 6.1)
		GameClock.elapsed_days = 2.0
		GameState.post_phone("ODALYS: New quest, The Audit on File.")
		_to(3, 6.1)
		if _rang.slice(2) != [MORNING[3], MORNING[4]]:
			return "Morning 3 rang for %s" % [_rang.slice(2)]
		for hour: int in range(8, 22):
			_to(3, hour)
		if _rang.slice(4) != ["ODALYS: New quest, The Audit on File."]:
			return "Day 3 also rang for %s" % [_rang.slice(4)]
		for line: String in MORNING:
			if not line in GameState.phone_log:
				return "This line left the log: " + line
		for line: String in GameState.phone_replay_lines(40):
			if line == MORNING[1]:
				return "A scene change brought yesterday's line back."
		return "")


func test_day_five_is_no_pile_when_a_quest_is_left_over() -> String:
	return await _at_dawn(4, func() -> String:
		for title: String in ["One", "Two", "Three", "Four", "Five"]:
			GameState.post_phone("BRAM: New quest, %s." % title)
		GameState.post_phone("QUEST DONE: Old.")
		_to(4, 6.1)
		GameClock.elapsed_days = 4.0
		_post_morning()
		if _rang.size() != 2:
			return "Day 5 rang for its own lines on top: %s" % [_rang.slice(2)]
		_to(5, 6.1)
		if _rang.slice(2) != [MORNING[3], "BRAM: New quest, Three."]:
			return "Morning 5 rang for %s" % [_rang.slice(2)]
		_to(5, 7.2)
		if _rang.size() != 5:
			return "The fifth message did not come an hour later."
		for hour: int in range(9, 22):
			_to(5, hour)
		if "QUEST DONE: Old." in _rang:
			return "A line from day 4 rang on day 5."
		return "" if _rang.size() == 2 + 3 + MORNING.size() else "Day 5 rang for %s" % [_rang.slice(2)])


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
			"Sold 4 Sulfur Wheat for 80 CR.", "LIN: Bought 2 wheat seeds for 10 CR.", "NOT ACCEPTED: the probe is out of tolerance."]:
		var problem: String = await _at_dawn(3, func() -> String:
			_post_morning()
			GameState.post_phone(line)
			return "" if _rang == [line] else "After '%s' the phone had rung for %s" % [line, _rang])
		if problem != "":
			return problem
	return ""


func test_a_waiting_message_is_not_replayed_and_a_load_lets_it_go() -> String:
	return await _at_dawn(2, func() -> String:
		GameState.phone_replay_lines(40)
		_post_morning()
		for line: String in GameState.phone_replay_lines(40):
			if line in MORNING:
				return "A scene change rang for a waiting message: " + line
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
			var dawn: Array[String] = _rang.filter(func(line: String) -> bool: return not MorningPost._holds_any(line, DataManager.get_raw(MorningPost.TABLE).at_once))
			if GameState.phone_count <= before:
				return "Morning %d had no message to test with." % day
			if dawn.is_empty() or dawn.size() > 2:
				return "Morning %d rang for %d messages: %s" % [day, dawn.size(), dawn]
		return "")


## On the real farm: the phone's log shows what rang, and coming back to the farm rings for nothing twice.
func test_the_farms_phone_shows_what_rang_and_keeps_the_rest_back() -> String:
	return await (preload("res://tests/test_first_hour.gd").new() as RefCounted)._on_farm(func(farm: Node, _guide: QuestGuide) -> String:
		MorningPost.forget()
		GameClock.elapsed_days = 1.0
		_post_morning()
		_to(2, 6.1)
		var shown: String = "\n".join(farm.get(&"_hud")._log_lines)
		var again: PackedStringArray = GameState.phone_replay_lines(40)
		_to(2, 7.2)
		var later: String = "\n".join(farm.get(&"_hud")._log_lines)
		MorningPost.forget()
		if not "The Thirsty Probe" in shown or not "The Sticky Catch" in shown:
			return "The phone does not show the two first messages: " + shown
		if "Welcome to Pavonis" in shown:
			return "The phone shows a message that has not rung."
		for line: String in again:
			if line in [MORNING[3], MORNING[4], MORNING[1]]:
				return "A scene change would list this line wrongly: " + line
		return "" if "Welcome to Pavonis" in later else "The third message never reached the phone.")
