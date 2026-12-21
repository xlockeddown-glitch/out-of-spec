class_name GameSettings
extends RefCounted
## Local-only player preferences (accessibility, effects). Stored in a ConfigFile
## on this PC; never written to farm saves and never synced over co-op.

const SECTION: String = "accessibility"
const KEY_REDUCED_EFFECTS: String = "reduced_effects"

## Overridable in tests so user://settings.cfg is never touched.
static var path: String = "user://settings.cfg"

static var _loaded_from: String = ""
static var _file: ConfigFile
static var _bus: _Bus


class _Bus extends RefCounted:
	signal reduced_effects_changed(enabled: bool)


## Shared signal bus for live setting changes.
static func bus() -> _Bus:
	if _bus == null:
		_bus = _Bus.new()
	return _bus


## Drops the cached ConfigFile (e.g. after changing `path` in tests).
static func reset() -> void:
	_file = null
	_loaded_from = ""


static func reduced_effects() -> bool:
	return bool(_config().get_value(SECTION, KEY_REDUCED_EFFECTS, false))


static func set_reduced_effects(enabled: bool) -> void:
	var prev: bool = reduced_effects()
	_config().set_value(SECTION, KEY_REDUCED_EFFECTS, enabled)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])
	if enabled != prev:
		bus().reduced_effects_changed.emit(enabled)


static func _config() -> ConfigFile:
	if _file == null or _loaded_from != path:
		_file = ConfigFile.new()
		var err: Error = _file.load(path)
		if err != OK and err != ERR_FILE_NOT_FOUND:
			push_warning("GameSettings: could not read %s (error %d); using defaults" % [path, err])
		_loaded_from = path
	return _file


## The rounded look, on unless this player picked the classic one. Local to this PC.
## Ask CuteLook.enabled() what to draw: a change made in the menu waits for the next start.
static func cute_look() -> bool:
	return bool(_config().get_value("look", "cute", true))


static func set_cute_look(enabled: bool) -> void:
	_config().set_value("look", "cute", enabled)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])
