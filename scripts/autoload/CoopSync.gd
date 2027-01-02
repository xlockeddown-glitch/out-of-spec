extends Node
## Keeps each guest's copy of the farm up to date. Autoloaded as `CoopSync`.
##
## The host sends a guest the whole farm when it joins. After each change it asks for
## and then each second it sends a part: the variables that changed since the last one,
## with a number one higher. The clock goes in between. A guest shows what comes, and
## asks for the whole farm again if a part is missing or doesn't fit.

## Guest: the whole farm is here. Its scene must open now.
signal farm_ready
## Guest: the host's farm can't be shown, so the connection was ended. `text` is
## for the player. CoopSession.lost follows.
signal stopped(text: String)
## Host: the farm is too big to send, so guests are told and leave.
signal too_big

## The farm is sent this often, and the clock this often [PLACEHOLDER].
const FARM_MS: int = 1000
const CLOCK_MS: int = 300
## A big farm is sent less often: this many bytes a second to each guest, apart
## from the farm each guest's command brings [PLACEHOLDER].
const BYTES_PER_SECOND: int = 64 * 1024
## Each second's part also brings a few variables that did not change, in turn, this many bytes or one
## bigger one [PLACEHOLDER]. So a copy that went wrong is right again in about half a minute on a young
## farm, and in a minute or two on an old one. A log that grows only has its length checked.
const CHECK_BYTES: int = 8 * 1024

## Guest: why the farm never opened [PLACEHOLDER].
const TOO_BIG: String = "This farm has grown too big to send to you, so you can't play on it. The farm itself is fine."

## Only tests set others.
var session: Node
var farm: Node

## Guest: the whole farm has come.
var _has_farm: bool = false
var _was_too_big: bool = false
var _farm_at: int = 0
var _clock_at: int = 0
## Host: guest -> { number, marks (FarmSync.marks_of() what it was last sent; not there: send the whole farm) }.
var _sent: Dictionary = {}
## Host: how many variables have had their turn to be sent again.
var _checked: int = 0
## Guest: the number of the last farm or part taken.
var _number: int = 0
## Guest: a part is missing, and the whole farm has been asked for.
var _waiting: bool = false
var _ask_again_at: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start(CoopSession, GameState)


func start(with_session: Node, with_farm: Node) -> void:
	session = with_session
	farm = with_farm
	session.player_joined.connect(_on_player_joined)
	session.command_done.connect(send_farm)
	session.player_left.connect(_on_player_left)
	session.player_left.connect(send_farm.unbind(1), CONNECT_DEFERRED)  # a drop may have moved the rover
	session.farm_wanted.connect(_on_farm_wanted)
	session.joined.connect(_on_joined.unbind(1))
	session.state_received.connect(_on_state_received)
	# Deferred: a write may be half made inside the signal (see send_farm).
	if farm.has_signal(&"walk_areas_changed"):
		farm.walk_areas_changed.connect(_on_walk_area_saved, CONNECT_DEFERRED)


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


## Host: sends what is due. Guest: a request for the whole farm may have failed to send.
func tick(now: int) -> void:
	if not session.is_hosting():
		_was_too_big = false
		_sent.clear()
		if _waiting and now >= _ask_again_at and session.is_guest():
			_ask_for_the_farm(now)
		return
	if session.players.size() < 2:
		return
	if now >= _farm_at:
		@warning_ignore("integer_division")
		_farm_at = now + maxi(FARM_MS, send_farm("", true) * 1000 / BYTES_PER_SECOND)
		_clock_at = now + CLOCK_MS
	elif now >= _clock_at:
		_clock_at = now + CLOCK_MS
		session.send_state({ "clock": FarmSync.clock(farm) })


## Host: brings one guest or ("") all up to date: the whole farm if it has none, else what changed since
## it was last sent. `check`: with the next few variables to send again. Returns the most bytes sent to
## a guest, or 0. Not from inside a GameState or GameClock signal (see FarmSync.capture).
func send_farm(player_id: String = "", check: bool = false) -> int:
	if not session.is_hosting():
		return 0
	var taken: Dictionary = FarmSync.snapshot(farm, true)
	var now: Dictionary = FarmSync.marks_of(taken, farm._sync_log_marks)
	var whole: PackedByteArray = []
	var whole_made: bool = false
	var again: Array[String] = []
	if check:
		again = _next_to_check(taken)
	var most: int = 0
	for guest: String in ([player_id] if player_id != "" else session.players.slice(1)):  # the first is the host
		var had: Dictionary = _sent.get(guest, {})
		var number: int = had.get("number", 0) + 1
		var bytes: PackedByteArray
		if had.has("marks"):
			bytes = FarmSync.part(taken, now, had["marks"], again, farm)
		else:
			if not whole_made:
				whole = FarmSync.whole(taken, farm)
				whole_made = true
			bytes = whole
		if bytes.is_empty() or bytes.size() > FarmSync.MAX_BYTES:
			_say_too_big(guest)  # this guest alone: who has the farm can still take parts
			continue
		var message: Dictionary = _packed("part" if had.has("marks") else "farm", bytes, number)
		# The link takes less than MAX_BYTES, so a farm that packs badly must be told as too big too.
		if (message.values()[0] as PackedByteArray).size() > CoopSession.MAX_HOST_BYTES - 1024:
			_say_too_big(guest)
			continue
		# What could not be sent is still owed.
		if session.send_state(message, guest):
			if not had.has("marks"):
				_was_too_big = false  # a whole farm got through
			_sent[guest] = { "number": number, "marks": now }
			most = maxi(most, (message.values()[0] as PackedByteArray).size())
	return most


static func _packed(kind: String, bytes: PackedByteArray, number: int) -> Dictionary:
	return { kind: bytes.compress(FileAccess.COMPRESSION_ZSTD), "size": bytes.size(), "number": number }


func _say_too_big(player_id: String) -> void:
	session.send_state({ "too_big": true }, player_id)
	if not _was_too_big:
		_was_too_big = true
		too_big.emit()


## The variables whose turn it is to be sent though they are the same.
func _next_to_check(taken: Dictionary) -> Array[String]:
	var names: Array = taken.keys()
	var out: Array[String] = []
	var bytes: int = 0
	while bytes < CHECK_BYTES and out.size() < names.size():
		var field: String = names[_checked % names.size()]
		var size: int = 0 if field in FarmSync.GROWS else var_to_bytes(taken[field]).size()
		if not out.is_empty() and bytes + size > CHECK_BYTES:
			break
		out.append(field)
		bytes += size
		_checked += 1
	return out


## Host: one on-foot area's saved state to the guests the moment it changes (slice 343), so a guest
## upstairs sees the breaker thrown without waiting for the next whole farm.
func _on_walk_area_saved(area_id: String) -> void:
	if not session.is_hosting() or session.players.size() < 2 or not farm.walk_areas.get(area_id) is Dictionary:
		return
	session.send_state({ "walk_area": { "id": area_id, "state": (farm.walk_areas[area_id] as Dictionary).duplicate(true) } })


## Guest: takes one area's state from the host. "" or why not; an area this game doesn't have is ignored.
func _take_walk_area(data: Dictionary) -> String:
	var id: Variant = data.get("id")
	var saved: Variant = data.get("state")
	if data.size() != 2 or not id is String or not saved is Dictionary:
		return "The host sent a bad on-foot area."
	if not _has_farm or WalkArea.get_area(id) == null:
		return ""
	if WalkAreaState.saved_problem({ id: saved }) != "":
		return "The host sent a bad on-foot area."
	farm.walk_areas[id] = (saved as Dictionary).duplicate(true)
	farm.walk_areas_changed.emit(id)
	return ""


## Host: someone was told that the farm is too big, and no whole farm has been sent since. It stays true
## after that friend is gone, or the host would see why for only a moment.
func is_too_big() -> bool:
	return _was_too_big


## Emitted on guests too, who send nothing.
func _on_player_joined(player_id: String) -> void:
	_sent.erase(player_id)
	send_farm(player_id)


func _on_player_left(player_id: String) -> void:
	_sent.erase(player_id)


## Host: the whole farm goes with the next send, at most a second away, however often it is asked for.
func _on_farm_wanted(player_id: String) -> void:
	if _sent.has(player_id):
		_sent[player_id].erase("marks")


func _on_joined() -> void:
	_has_farm = false
	_number = 0
	_waiting = false


## Guest: true once the host's whole farm has come. Until then the farm here is
## still the guest's own.
func has_farm() -> bool:
	return _has_farm


func _on_state_received(data: Dictionary) -> void:
	var problem: String = _take(data)
	if problem != "":
		stopped.emit(problem)
		session.hang_up()


func _take(data: Dictionary) -> String:
	if data.size() == 1 and data.get("clock") is Dictionary:
		# Before the farm there is nothing to show the time of.
		return FarmSync.follow_clock(data["clock"], farm) if _has_farm else ""
	if data.size() == 1 and data.get("walk_area") is Dictionary:
		return _take_walk_area(data["walk_area"])
	if data.size() == 1 and data.get("too_big") is bool:
		return TOO_BIG
	var kind: String = "part" if data.has("part") else "farm"
	if data.size() != 3 or not data.get(kind) is PackedByteArray or not data.get("size") is int or not data.get("number") is int:
		return FarmSync.UNREADABLE
	var packed: PackedByteArray = data[kind]
	var size: int = data["size"]
	if size <= 0 or packed.is_empty() or size > FarmSync.MAX_BYTES:
		return "The host's farm has a bad size (%d bytes)." % size
	var number: int = data["number"]
	if number <= _number or (kind == "part" and _waiting):
		return ""  # had already, or it changes a farm this guest doesn't have
	if kind == "part" and number != _number + 1:
		_ask_for_the_farm()
		return ""
	# Never more than `size`, whatever the bytes would unpack to.
	var bytes: PackedByteArray = packed.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if kind == "part":
		return _take_part(bytes, number)
	var problem: String = FarmSync.update(bytes, farm) if _has_farm else FarmSync.join(bytes, farm)
	if problem != "":
		return problem
	_number = number
	_waiting = false
	if not _has_farm:
		_has_farm = true
		farm_ready.emit()
	return ""


func _take_part(bytes: PackedByteArray, number: int) -> String:
	var problem: String = FarmSync.update_part(bytes, farm)
	if problem == FarmSync.LACKS:
		_ask_for_the_farm()
		return ""
	if problem == "":
		_number = number
	return problem


## Guest: until the whole farm comes, parts are left alone.
func _ask_for_the_farm(now: int = Time.get_ticks_msec()) -> void:
	_waiting = true
	_ask_again_at = now + 3 * FARM_MS
	session.want_farm()
