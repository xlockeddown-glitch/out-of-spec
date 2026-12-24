class_name QuestSeen
extends RefCounted
## Which quests this PC's player has already looked at on the board, so a new one
## can wear a NEW tag. Local to this PC only: one ConfigFile in the player's own
## user folder (like MinigameSettings), never in the farm save and never sent.
## A quest is keyed by the farm's seed, its id, and for a daily quest today's day.

const SECTION: String = "seen"
const CHAPTER_SECTION: String = "chapters"

## Overridable so a test writes elsewhere.
static var path: String = "user://quests_seen.cfg"

static var _loaded_from: String = ""
static var _file: ConfigFile
static var _listeners: Array[Callable] = []


## The key a quest row is remembered by.
static func key_of(row: Dictionary) -> String:
	var key: String = "%s|%s" % [GameState.world_seed, str(row.get("id", ""))]
	if str(row.get("kind", "")) == QuestEngine.KIND_DAILY:
		# An open row's own "day" is -1 (it is the day done), so a daily ask is keyed
		# by today's date: it is new again each day it is asked. Not saved anywhere else.
		key += "|%s" % GameClock.get_day_index()
	return key


## Registers a local UI callback invoked when seen state changes or resets.
static func add_listener(callback: Callable) -> void:
	if callback.is_valid() and not callback in _listeners:
		_listeners.append(callback)


## Unregisters a local UI callback previously added with add_listener().
static func remove_listener(callback: Callable) -> void:
	_listeners.erase(callback)


## Forgets the cached file (the path changed, or a test starts clean).
static func reset() -> void:
	forget()
	_notify()


## The same without a word to the quest board, for a farm that is only half loaded.
static func forget() -> void:
	_file = null
	_loaded_from = ""


static func is_new(row: Dictionary) -> bool:
	return not _config().has_section_key(SECTION, key_of(row))


## True if any row of `rows` has not been seen yet.
static func has_unseen(rows: Array) -> bool:
	for row: Dictionary in rows:
		if is_new(row):
			return true
	return false


## Marks every row of `rows` seen and keeps the file (only when something changed).
static func mark_seen(rows: Array) -> void:
	var changed: bool = false
	for row: Dictionary in rows:
		if is_new(row):
			_config().set_value(SECTION, key_of(row), true)
			changed = true
	if changed:
		_config().save(path)
		_notify()


## Key a chapter is remembered by for this farm seed and local player.
static func chapter_key(id: String) -> String:
	return "%s|%s|%s" % [GameState.world_seed, GameState.local_player_id, id]


static func chapter_seen(id: String) -> bool:
	return _config().has_section_key(CHAPTER_SECTION, chapter_key(id))


## Marks every chapter id in `ids` seen and saves once if anything changed.
## Does not notify quest-board listeners.
static func mark_chapters(ids: Array) -> void:
	var changed: bool = false
	for item: Variant in ids:
		var chapter_id: String = str(item)
		if chapter_id == "" or chapter_seen(chapter_id):
			continue
		_config().set_value(CHAPTER_SECTION, chapter_key(chapter_id), true)
		changed = true
	if changed:
		_config().save(path)


static func _notify() -> void:
	var kept: Array[Callable] = []
	for cb: Callable in _listeners:
		if cb.is_valid():
			kept.append(cb)
	_listeners = kept
	for cb: Callable in _listeners.duplicate():
		if cb.is_valid():
			cb.call()


static func _config() -> ConfigFile:
	if _file == null or _loaded_from != path:
		_file = ConfigFile.new()
		_file.load(path)
		_loaded_from = path
	return _file
