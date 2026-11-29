class_name QuestPin
extends RefCounted
## Which open quest this PC's player has pinned to the field phone HUD.
## Local to this PC only: one ConfigFile in the player's own user folder
## (like QuestSeen), never saved in the farm and never sent.
## At most one quest is pinned per farm seed (keyed by GameState.world_seed).

const SECTION: String = "pin"

## Overridable so a test writes elsewhere.
static var path: String = "user://quests_pin.cfg"

static var _loaded_from: String = ""
static var _file: ConfigFile
static var _listeners: Array[Callable] = []


## The key this farm's pin is stored under.
static func _key() -> String:
	return str(GameState.world_seed)


## Registers a local UI callback invoked when the pin changes or resets.
static func add_listener(callback: Callable) -> void:
	if callback.is_valid() and not callback in _listeners:
		_listeners.append(callback)


## Unregisters a local UI callback previously added with add_listener().
static func remove_listener(callback: Callable) -> void:
	_listeners.erase(callback)


## Forgets the cached file (the path changed, or a test starts clean).
static func reset() -> void:
	_file = null
	_loaded_from = ""
	_notify()


## The pinned quest id for the current farm seed, or "" if none / invalid.
static func pinned() -> String:
	var val: Variant = _config().get_value(SECTION, _key(), "")
	return val if val is String else ""


## Pins `id` for the current farm seed, replacing any earlier pin.
static func pin(id: String) -> void:
	if id == "":
		unpin()
		return
	if pinned() == id:
		return
	_config().set_value(SECTION, _key(), id)
	_config().save(path)
	_notify()


## Clears the pinned quest for the current farm seed.
static func unpin() -> void:
	if not _config().has_section_key(SECTION, _key()):
		return
	_config().erase_section_key(SECTION, _key())
	_config().save(path)
	_notify()


## Toggles `id`: unpins if it is currently pinned, otherwise pins it.
static func toggle(id: String) -> void:
	if id == "" or pinned() == id:
		unpin()
	else:
		pin(id)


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
		if _file.load(path) != OK:
			_file = ConfigFile.new()
		_loaded_from = path
	return _file
