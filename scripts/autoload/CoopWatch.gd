extends Node
## Who is at a mini-game and how it goes, so others nearby can watch. The host
## keeps everyone's entry and tells everyone; a guest tells the host its own.
## Display only: nothing here changes a score, XP or anything saved, and nothing
## is saved. Alone, nothing is sent. Autoloaded as `CoopWatch`. The labels are
## WatchBoard's.
##
## An entry is [game id, place, meter 0..1, grade text or "", practice]. An entry
## whose game id is "" says the player stopped (a clear): it is never kept.

## The seven games (MinigameScore's ids).
const GAMES: Array[String] = ["set_the_zero", "hold_the_reading", "fixed_points", "pump_to_points", "thread_the_spool", "torque_to_spec", "wring_the_blocks"]
## Where each is played: the dome's bench, the relay's spool bay, the rover's
## wring and the Bram bay's torque. A viewer shows nothing for a place with no
## node on its screen.
const BENCH: String = "cal_bench"
const RELAY: String = "relay"
const ROVER: String = "rover"
const BRAM_BAY: String = "bram_bay"
const PLACES: Array[String] = [BENCH, RELAY, ROVER, BRAM_BAY]
const SKIPPED_TEXT: String = "skipped"
const BAR_CELLS: int = 8
## The meter moves in steps this fine, so a still game sends nothing new.
const STEPS: int = 16
## A meter that changed is sent this often, and one that did not this often
## [PLACEHOLDER].
const MOVING_MS: int = 100
const STILL_MS: int = 1000
## A grade stays this long, then goes [PLACEHOLDER].
const CLEAR_MS: int = 4000
## The host drops an entry it has not heard of this long, a game left open or a
## guest that went quiet [PLACEHOLDER].
const SILENT_MS: int = 5000

## Player -> entry: everyone's on the host; on a guest the host's word and the
## own entry.
var entries: Dictionary = {}
## Only tests set others.
var session: Node
var farm: Node

var _game: Node
var _game_id: String = ""
var _own_clear_at: int = 0
var _sent_at: int = -STILL_MS
var _sent_hash: int = 0
## True once something but a clear was sent, until a clear is.
var _sent_any: bool = false
var _was_guest: bool = false
## Host: player -> when last heard from, and when a grade clears.
var _heard_at: Dictionary = {}
var _clear_at: Dictionary = {}
## True when the next send must go reliably and at once: a grade or a clear changed.
var _urgent: bool = false
## True once this screen's grade went reliably: it is not said again, so a late
## copy cannot come after the clear.
var _grade_sent: bool = false
## Host: player -> [game, grade, when] of a grade just cleared, so a late copy is
## not taken again.
var _cleared: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start(CoopSession, GameState)


func start(with_session: Node, with_farm: Node) -> void:
	session = with_session
	farm = with_farm
	session.watched.connect(_on_watched)
	session.watchers_told.connect(_on_told)
	session.player_left.connect(drop)
	session.joined.connect(forget.unbind(1))
	farm.farm_loaded.connect(forget)


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


## The place a game is played at.
static func place_for(game_id: String) -> String:
	match game_id:
		"thread_the_spool":
			return RELAY
		"wring_the_blocks":
			return ROVER
		"torque_to_spec":
			return BRAM_BAY
	return BENCH


## What the sender must get right, or be dropped: the types, nothing more.
static func is_shape(entry: Variant) -> bool:
	if not entry is Array or entry.size() != 5:
		return false
	return typeof(entry[0]) == TYPE_STRING and typeof(entry[1]) == TYPE_STRING and typeof(entry[2]) == TYPE_FLOAT and typeof(entry[3]) == TYPE_STRING and typeof(entry[4]) == TYPE_BOOL


## The one entry that says a player stopped.
static func clear_entry() -> Array:
	return ["", "", 0.0, "", false]


## Every grade text a game can show, and "skipped".
static func grade_texts() -> Array[String]:
	var texts: Array[String] = [SKIPPED_TEXT, MinigameScore.STANDARD_GRADE.to_upper()]
	for name: String in MinigameScore.grade_names():
		texts.append(name.to_upper())
	return texts


## An entry the host may keep: a clear exactly, or a known game at its own place, a
## real number and no grade but a real one (and none on a practice round). Not the
## meter's range: it is clamped.
static func is_sane(entry: Variant) -> bool:
	if not is_shape(entry):
		return false
	if entry[0] == "":
		return entry == clear_entry()
	var setup: bool = entry[0] == MinigameScore.SET_THE_ZERO and entry[1] == ROVER
	if not entry[0] in GAMES or (not setup and entry[1] != place_for(entry[0])) or not is_finite(entry[2]):
		return false
	if entry[3] != "" and (entry[4] or not entry[3] in grade_texts()):
		return false
	return true


## An entry in what the host tells: sane, in range, and never a clear.
static func is_told(entry: Variant) -> bool:
	return is_sane(entry) and entry[0] != "" and entry[2] >= 0.0 and entry[2] <= 1.0


## The entry with its meter in 0..1.
static func clamped(entry: Array) -> Array:
	return [entry[0], entry[1], clampf(entry[2], 0.0, 1.0), entry[3], entry[4]]


## What the grade shows for a score: the result line's grade, or "skipped".
static func grade_text(score: int) -> String:
	if score == MinigameScore.SKIPPED:
		return SKIPPED_TEXT
	return MinigameScore.grade_name(score).to_upper()


## "SAM  [####----]" while playing (and " practice" after it for a practice round),
## "SAM  FINE" when the grade lands.
static func label_text(player_name: String, entry: Array) -> String:
	if entry[3] != "":
		return "%s  %s" % [player_name, entry[3]]
	var cells: int = clampi(roundi(float(entry[2]) * BAR_CELLS), 0, BAR_CELLS)
	var text: String = "%s  [%s%s]" % [player_name, "#".repeat(cells), "-".repeat(BAR_CELLS - cells)]
	if entry[4]:
		text += " practice"
	return text


## This screen's game opens. `game` has `finished(score)`, `practice` and
## `watch_meter()`. A practice round is shown, marked as one, but gets no grade.
func begin(game: Node, game_id: String, place: String = "") -> void:
	if not game_id in GAMES:
		return
	end()
	_game = game
	_game_id = game_id
	game.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	_set_own([game_id, place if place != "" else place_for(game_id), 0.0, "", bool(game.get("practice"))], false)


## This screen stops following its game.
func end() -> void:
	if _game != null and is_instance_valid(_game) and _game.finished.is_connected(_on_finished):
		_game.finished.disconnect(_on_finished)
	_game = null
	_game_id = ""


## The game is over: the entry is the grade. A practice round has no grade, so it
## just goes.
func _on_finished(score: int) -> void:
	var entry: Array = entries.get(_own_id(), [])
	var practice: bool = _game != null and is_instance_valid(_game) and bool(_game.get("practice"))
	end()
	if entry.is_empty():
		return
	if practice:
		_set_own([], true)
		return
	_own_clear_at = Time.get_ticks_msec() + CLEAR_MS
	_set_own([entry[0], entry[1], 1.0, grade_text(score), false], true)


func tick(now: int) -> void:
	var guest: bool = _is_guest()
	if _was_guest and not guest:
		forget()  # left the host's farm
	_was_guest = guest
	var own: String = _own_id()
	_follow_game(own, now)
	if guest:
		var mine: Array = entries.get(own, [])
		if mine.is_empty() or mine[3] == "":
			_grade_sent = false
		if _grade_sent and not _urgent:
			return
		if _is_due(mine, now):
			_grade_sent = not mine.is_empty() and mine[3] != ""
			session.watch(mine if not mine.is_empty() else clear_entry(), _urgent or mine.is_empty())
			_urgent = false
		return
	for player_id: String in entries.keys():
		if player_id == own:
			continue
		if not player_id in session.players or now - _heard_at.get(player_id, now) > SILENT_MS or now >= _clear_at.get(player_id, now + 1):
			var graded: Array = entries[player_id]
			drop(player_id)
			if graded[3] != "":
				_cleared[player_id] = [graded[0], graded[3], now]
	if session.is_hosting() and session.players.size() > 1 and _is_due(entries, now):
		session.tell_watchers(entries, _urgent or entries.is_empty())
		_urgent = false


## This screen's own game: the meter, and the grade's time up.
func _follow_game(own: String, now: int) -> void:
	if _game_id != "":  # a freed game compares equal to null, so the id says one was open
		if not is_instance_valid(_game):
			end()
			_set_own([], true)
		elif entries.has(own):
			var entry: Array = entries[own]
			var meter: float = roundf(clampf(_game.watch_meter(), 0.0, 1.0) * STEPS) / STEPS
			if meter != entry[2]:
				entries[own] = [entry[0], entry[1], meter, entry[3], entry[4]]
	elif entries.has(own) and now >= _own_clear_at and entries[own][3] != "":
		_set_own([], true)


## True if `what` changed and MOVING_MS went by, or STILL_MS did, or a grade or a
## clear is waiting. A clear goes once, and nothing to say after it goes never.
func _is_due(what: Variant, now: int) -> bool:
	if what.is_empty():
		if not _sent_any:
			return false
		_sent_any = false
		_sent_hash = 0
		_sent_at = now
		return true
	if not _urgent and now - _sent_at < (STILL_MS if hash(what) == _sent_hash else MOVING_MS):
		return false
	_sent_any = true
	_sent_at = now
	_sent_hash = hash(what)
	return true


## Sets or, with an empty `entry`, clears this screen's own entry.
func _set_own(entry: Array, urgent: bool) -> void:
	var own: String = _own_id()
	if entry.is_empty():
		entries.erase(own)
		_own_clear_at = 0
	else:
		entries[own] = entry
	_urgent = _urgent or urgent


## Host: a guest says how its game goes. The guest's id is the link's, never in the
## message, so a guest can only speak for itself: one the host does not know is
## refused.
func _on_watched(player_id: String, entry: Array, now: int = Time.get_ticks_msec()) -> void:
	if _is_guest():
		return
	if not player_id in session.players or player_id == _own_id() or not is_sane(entry):
		session.note_refusal(player_id, "refused a watch entry %s" % [entry], now)
		return
	_heard_at[player_id] = now
	if entry[0] == "":
		var old: Array = entries.get(player_id, [])
		if not old.is_empty() and old[3] != "":
			_cleared[player_id] = [old[0], old[3], now]
		if entries.erase(player_id):
			_urgent = true
		_clear_at.erase(player_id)
		return
	var kept: Array = clamped(entry)
	var gone: Array = _cleared.get(player_id, [])
	if kept[3] != "" and not gone.is_empty() and gone[0] == kept[0] and gone[1] == kept[3] and now - gone[2] < 2 * CLEAR_MS:
		return  # a late copy of a grade that is already cleared
	if kept[3] == "":
		_cleared.erase(player_id)
	var before: String = entries[player_id][3] if entries.has(player_id) else ""
	if kept[3] != "":
		if before != kept[3]:
			_urgent = true
			_clear_at[player_id] = now + CLEAR_MS
	else:
		_clear_at.erase(player_id)
	entries[player_id] = kept


## Guest: the host says who is playing what. This screen's own entry stays its own.
func _on_told(told: Dictionary) -> void:
	if not _is_guest():
		return
	var own: String = _own_id()
	var mine: Array = entries.get(own, [])
	entries = told.duplicate()
	entries.erase(own)
	if not mine.is_empty():
		entries[own] = mine


## A player left, or went quiet.
func drop(player_id: String) -> void:
	entries.erase(player_id)
	_heard_at.erase(player_id)
	_clear_at.erase(player_id)
	_cleared.erase(player_id)


func forget() -> void:
	end()
	entries.clear()
	_heard_at.clear()
	_clear_at.clear()
	_cleared.clear()
	_grade_sent = false
	_urgent = false
	_sent_any = false
	_sent_hash = 0
	_sent_at = -STILL_MS
	_own_clear_at = 0


func _own_id() -> String:
	return farm.local_player_id


func _is_guest() -> bool:
	return session._farm_commands().guest
