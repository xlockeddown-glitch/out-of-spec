class_name QuestPin
extends RefCounted
## Which open quest this PC's player has pinned to the field phone HUD.
## Local to this PC only: one ConfigFile in the player's own user folder
## (like QuestSeen), never saved in the farm and never sent.
## At most one quest is pinned per farm seed (keyed by GameState.world_seed).

const SECTION: String = "pin"
## The quests a player has unpinned or declined on a farm: the guide does not bring those up by itself.
const UNPINNED: String = "unpinned"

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
	if declined(id):
		_set_unpinned(_unpinned().filter(func(other: Variant) -> bool: return not (other is String and other == id)))
	_config().save(path)
	_notify()


## Clears the pinned quest for the current farm seed, and remembers that the player did.
static func unpin() -> void:
	if not _config().has_section_key(SECTION, _key()):
		return
	var id: String = pinned()
	if id != "" and not declined(id):
		_set_unpinned(_unpinned() + [id])
	_config().erase_section_key(SECTION, _key())
	_config().save(path)
	_notify()


## "Not now" to a quest the guide brought up by itself: remembered as an unpinned one is, until the
## player pins it. A pin stays as it is.
static func decline(id: String) -> void:
	if id == "" or id == pinned() or declined(id):
		return
	_set_unpinned(_unpinned() + [id])
	_config().save(path)
	_notify()


## True for a quest the player has unpinned or declined on this farm and not pinned since.
static func declined(id: String) -> bool:
	return _unpinned().any(func(other: Variant) -> bool: return other is String and other == id)


static func _unpinned() -> Array:
	var kept: Variant = _config().get_value(UNPINNED, _key(), [])
	return kept if kept is Array else []


static func _set_unpinned(ids: Array) -> void:
	if ids.is_empty():
		if _config().has_section_key(UNPINNED, _key()):
			_config().erase_section_key(UNPINNED, _key())
	else:
		_config().set_value(UNPINNED, _key(), ids)


## Toggles `id`: unpins if it is currently pinned, otherwise pins it.
static func toggle(id: String) -> void:
	if id == "" or pinned() == id:
		unpin()
	else:
		pin(id)


## Has every listener look again: something else that decides what is guided has changed.
static func refresh() -> void:
	_notify()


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
