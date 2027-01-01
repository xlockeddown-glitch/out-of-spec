class_name MorningPost
extends RefCounted
## On a new farm's early days the phone does not ring ten times at 06:00 (slice 1071). The messages that
## arrive with the morning wait here: the most useful ones ring first, and the rest follow one by one
## over the day. Each machine does this for its own player. The farm's own log (GameState.phone_log) and
## the Messages page have every line at once, so nothing is hidden and nothing here is saved.

const TABLE: StringName = &"morning_post"
const MORNING_HOUR: float = 6.0

## The waiting lines in the order they were posted: { "text", "serial", "day" }.
static var _waiting: Array[Dictionary] = []
## The day whose first messages have rung.
static var _rung_day: int = -1
## When the next one rings, in GameClock.elapsed_days.
static var _next_at: float = 0.0
static var _ringing: bool = false


static func forget() -> void:
	_waiting.clear()
	_rung_day = -1
	_next_at = 0.0


static func waits(serial: int) -> bool:
	return _waiting.any(func(line: Dictionary) -> bool: return line.serial == serial)


## True if `text` was kept for later, so the phone must not ring for it now.
static func keep(text: String, serial: int) -> bool:
	if _ringing:
		return false
	var table: Dictionary = DataManager.get_raw(TABLE)
	var day: int = GameClock.get_day_index()
	if day < int(table.first_day) or day > int(table.last_day) or not _waking(table):
		return false
	if _holds_any(text, table.at_once):
		return false
	if not waits(serial):
		_waiting.append({"text": text, "serial": serial, "day": day})
	return true


## Rings what is due. Called whenever the clock moves, on a guest too.
static func tick(farm: Node) -> void:
	if _waiting.is_empty():
		return
	var table: Dictionary = DataManager.get_raw(TABLE)
	var day: int = GameClock.get_day_index()
	for line: Dictionary in _waiting.duplicate():
		if line.day < day and _holds_any(line.text, table.today_only):
			_waiting.erase(line)
			farm.phone_mark_shown(line.serial)
	if day <= int(table.last_day) and _waking(table):
		return
	var count: int = 0
	if _rung_day != day:
		_rung_day = day
		count = int(table.at_wake)
	elif GameClock.elapsed_days >= _next_at:
		count = 1
	if count == 0:
		return
	_next_at = GameClock.elapsed_days + float(table.gap_hours) / 24.0
	for i: int in mini(count, _waiting.size()):
		var line: Dictionary = _next(table.order)
		_waiting.erase(line)
		_ringing = true
		farm.phone_deliver(line.text, line.serial)
		_ringing = false


static func _waking(table: Dictionary) -> bool:
	var hours: float = GameClock.get_hour() - MORNING_HOUR
	return hours >= 0.0 and hours < float(table.wake_minutes) / 60.0


static func _next(order: Array) -> Dictionary:
	var best: Dictionary = _waiting[0]
	for line: Dictionary in _waiting:
		if _rank(line.text, order) < _rank(best.text, order):
			best = line
	for line: Dictionary in _waiting:
		if _sender(line.text) == _sender(best.text):
			return line
	return best


static func _rank(text: String, order: Array) -> int:
	for i: int in order.size():
		if order[i] != "" and text.contains(order[i]):
			return i
	return order.find("")


static func _sender(text: String) -> String:
	return text.get_slice(":", 0)


static func _holds_any(text: String, words: Array) -> bool:
	return words.any(func(word: String) -> bool: return text.contains(word))


## "" if the table can be used.
static func problem(table: Variant) -> String:
	if not table is Dictionary:
		return "is not an object"
	for key: String in ["first_day", "last_day", "wake_minutes", "at_wake", "gap_hours"]:
		if not table.get(key) is float or table[key] <= 0.0:
			return "%s is not a number above 0" % key
	for key: String in ["at_once", "order", "today_only"]:
		if not table.get(key) is Array or not table[key].all(func(word: Variant) -> bool: return word is String):
			return "%s is not a list of words" % key
	return "" if "" in table.order else "order has no place for the other lines"
