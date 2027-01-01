class_name MorningPost
extends RefCounted
## On a new farm's early days the phone does not ring ten times at 06:00 (slice 1071). The messages that
## arrive with the morning wait here: new quests and the other useful ones ring first, and the rest follow
## one by one over the day. Each machine does this for its own player. Nothing is hidden while it waits:
## the phone's log lists a waiting line without a sound as soon as it arrives (GameState.phone_line_waits).
## A line that has not rung when the next day starts never rings. Nothing here is saved.

const TABLE: StringName = &"morning_post"
const MORNING_HOUR: float = 6.0
const NEW_QUEST: String = "New quest,"

## The waiting lines in the order they were posted: { "text", "serial" }.
static var _waiting: Array[Dictionary] = []
## The day the lines below are about, and whether its messages are handed out slowly.
static var _day: int = -1
static var _slow: bool = false
## How many may still ring as this morning's first ones, and whether one of them has rung.
static var _first_left: int = 0
static var _first_rang: bool = false
## When the next one rings, in GameClock.elapsed_days.
static var _next_at: float = 0.0
## True while a line that waited rings, so a log that lists it already does not list it twice.
static var ringing: bool = false
## The real-time wait for the rest of the morning's lines. A new number cancels the one that runs.
static var _wait: int = 0
static var _wait_runs: bool = false


static func forget() -> void:
	_waiting.clear()
	_day = -1
	_first_left = 0
	_next_at = 0.0
	_wait += 1
	_wait_runs = false


static func waits(serial: int) -> bool:
	return _waiting.any(func(line: Dictionary) -> bool: return line.serial == serial)


## True if `text` was kept for later, so the phone must not ring for it now.
static func keep(farm: Node, text: String, serial: int) -> bool:
	if ringing:
		return false
	if not is_quiet(text):
		return false
	if not waits(serial):
		_waiting.append({"text": text, "serial": serial})
	_ring_first_soon(farm, DataManager.get_raw(TABLE))
	return true


## True while a line that arrives now is listed without a sound and rings later.
static func is_quiet(text: String) -> bool:
	var table: Dictionary = DataManager.get_raw(TABLE)
	_turn_to_today(table)
	return _slow and _with_the_morning(table) and not is_urgent(text)


## Rings what is due. Called whenever the clock moves, on a guest too.
static func tick(farm: Node) -> void:
	if _waiting.is_empty():
		return
	var table: Dictionary = DataManager.get_raw(TABLE)
	_turn_to_today(table)
	# A late guest's lines can come in more than one packet, so its first ones wait for the others.
	if _before(float(table.wake_minutes)) or (FarmCommands.guest and _wait_runs):
		return
	if _first_left > 0:
		_ring_first(farm)
	elif GameClock.elapsed_days >= _next_at:
		_ring(farm, 1)


## A new day lets go of the lines that still wait. They are in the phone's log already, and carrying them
## over would make the next morning slow too, which on day 5 would hold back the first audit.
static func _turn_to_today(table: Dictionary) -> void:
	var day: int = GameClock.get_day_index()
	if day == _day:
		return
	_day = day
	_first_left = int(table.at_wake)
	_first_rang = false
	_wait += 1
	_wait_runs = false
	_waiting.clear()
	_slow = day >= int(table.first_day) and day <= int(table.last_day)
	# A guest who is new to an older farm gets quiet mornings too, from the one after they came.
	var me: String = GameState.local_player_id
	if FirstDays.is_newcomer(GameState, me) and day > GameState.action_count(FirstDays.JOINED, me):
		_slow = true


## A guest can get the morning's lines late, with its clock already past the wake-up minutes. They still
## belong to the morning if none has rung yet.
static func _with_the_morning(table: Dictionary) -> bool:
	if _before(float(table.wake_minutes)):
		return true
	return FarmCommands.guest and not _first_rang and _before(float(table.guest_late_minutes))


static func _before(minutes: float) -> bool:
	var hours: float = GameClock.get_hour() - MORNING_HOUR
	return hours >= 0.0 and hours < minutes / 60.0


## The first messages ring a moment after they arrive, in real time: the opening pages can stop the clock.
static func _ring_first_soon(farm: Node, table: Dictionary) -> void:
	if _wait_runs or _first_left <= 0 or _waiting.is_empty():
		return
	_wait_runs = true
	_wait += 1
	var mine: int = _wait
	farm.get_tree().create_timer(float(table.gather_seconds), true, false, true).timeout.connect(func() -> void:
		if mine == _wait:
			_ring_first(farm))


static func _ring_first(farm: Node) -> void:
	_wait += 1
	_wait_runs = false
	var count: int = mini(_first_left, _waiting.size())
	_first_left -= count
	_first_rang = true
	_ring(farm, count)


static func _ring(farm: Node, count: int) -> void:
	var table: Dictionary = DataManager.get_raw(TABLE)
	_next_at = GameClock.elapsed_days + float(table.gap_hours) / 24.0
	for i: int in mini(count, _waiting.size()):
		var line: Dictionary = _next(table.order)
		_waiting.erase(line)
		ringing = true
		farm.phone_deliver(line.text, line.serial)
		ringing = false


static func _next(order: Array) -> Dictionary:
	var best: Dictionary = _waiting[0]
	for line: Dictionary in _waiting:
		if _rank(line.text, order) < _rank(best.text, order):
			best = line
	return best


static func _rank(text: String, order: Array) -> int:
	for i: int in order.size():
		if order[i] != "" and text.contains(order[i]):
			return i
	return order.find("")


## A line that must not wait. An offer can, whoever makes it and whatever its title says.
static func is_urgent(text: String) -> bool:
	return not text.contains(NEW_QUEST) and DataManager.get_raw(TABLE).at_once.any(func(word: String) -> bool: return text.contains(word))


## "" if the table can be used.
static func problem(table: Variant) -> String:
	if not table is Dictionary:
		return "is not an object"
	for key: String in ["first_day", "last_day", "wake_minutes", "guest_late_minutes", "gather_seconds", "at_wake", "gap_hours"]:
		if not table.get(key) is float or table[key] <= 0.0:
			return "%s is not a number above 0" % key
	for key: String in ["at_once", "order"]:
		if not table.get(key) is Array or not table[key].all(func(word: Variant) -> bool: return word is String):
			return "%s is not a list of words" % key
	return "" if "" in table.order else "order has no place for the other lines"
