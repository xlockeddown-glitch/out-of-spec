extends RefCounted
## Slice 1071: on days 2 to 4 the phone rings at most twice at wake-up, with the useful messages first,
## and the rest come one by one over the day.

const MORNING: Array[String] = [
	"DAY 2  [Drop-Pod Dispatch] Your seed order landed 5 m outside the plot.",
	"QUEST DONE: First Calibration. Reward: 50 CR, 50 lab XP.",
	"MASA: Welcome to Pavonis Shelf.",
	"LIN: New quest, The Thirsty Probe. Set its zero for me.",
	"MASA: New quest, The Sticky Catch. Calibrate it.",
	"BRAM: Could you mine me two seams? Today's ask: mine two fissures for Bram.",
]
const RINGS: Array[int] = [3, 2, 4, 1, 5, 0]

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
	var out: Variant = body.call()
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


func test_two_messages_ring_at_wake_up_and_the_rest_follow() -> String:
	return _at_dawn(2, func() -> String:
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
	var problem: String = _at_dawn(2, func() -> String:
		GameState.post_phone("STORM WARNING: stay home.")
		if _rang.size() != 1:
			return "A storm warning waited."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 9.0)
		GameState.post_phone(MORNING[3])
		return "" if _rang.size() == 2 else "A message in the middle of the day waited.")
	if problem != "":
		return problem
	return _at_dawn(5, func() -> String:
		_post_morning()
		return "" if _rang.size() == MORNING.size() else "Day 5 should be as before.")


func test_what_is_left_at_night_does_not_pile_up() -> String:
	return _at_dawn(2, func() -> String:
		_post_morning()
		_to(2, 6.1)
		GameClock.elapsed_days = 2.0
		GameState.post_phone("ODALYS: New quest, The Audit on File.")
		_to(3, 6.1)
		if _rang.size() != 4 or not _rang[2].begins_with("MASA: New quest") or not _rang[3].begins_with("ODALYS"):
			return "Morning 3 rang for %s" % [_rang.slice(2)]
		for hour: int in range(8, 22):
			_to(3, hour)
		if MORNING[0] in _rang or MORNING[5] in _rang:
			return "Yesterday's ask still rang today."
		if not MORNING[1] in _rang:
			return "A message from yesterday was lost."
		return "" if MORNING[5] in GameState.phone_log else "The old ask left the log.")


func test_a_waiting_message_is_not_replayed_and_a_load_lets_it_go() -> String:
	return _at_dawn(2, func() -> String:
		GameState.phone_replay_lines(40)
		_post_morning()
		for line: String in GameState.phone_replay_lines(40):
			if line in MORNING:
				return "A scene change rang for a waiting message: " + line
		_to(2, 6.1)
		var saved: Dictionary = SaveGame.snapshot()
		SaveGame.restore(saved)
		_to(2, 12.0)
		return "" if _rang.size() == 2 else "A loaded farm rang for the old morning.")


func test_a_guests_phone_is_paced_by_the_guests_clock() -> String:
	return _at_dawn(3, func() -> String:
		FarmCommands.guest = true
		for i: int in MORNING.size():
			GameState.phone_deliver(MORNING[i], 1000 + i)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.1)
		GameClock.guest_time_shown.emit()
		if _rang.size() != 2:
			return "The guest's phone rang %d times." % _rang.size()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.2)
		GameClock.guest_time_shown.emit()
		return "" if _rang.size() == 3 else "The guest's third message did not come.")


func test_a_real_night_on_a_new_farm_rings_twice() -> String:
	return _at_dawn(1, func() -> String:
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
		if not "The Thirsty Probe" in shown or not "Welcome to Pavonis" in shown:
			return "The phone does not show the two first messages: " + shown
		if "The Sticky Catch" in shown:
			return "The phone shows a message that has not rung."
		for line: String in again:
			if line in [MORNING[3], MORNING[4]]:
				return "A scene change would list this line wrongly: " + line
		return "" if "The Sticky Catch" in later else "The third message never reached the phone.")
