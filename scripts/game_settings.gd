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
	signal comic_look_changed(level: int)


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


## "Brochure Style": how much of the inked look the comic places get. 0 off, 1 light, 2 full.
## This is what the player picked; ComicLook.level() is what to draw.
static func comic_look() -> int:
	var kept: Variant = _config().get_value("look", "comic", 2)
	return clampi(kept, 0, 2) if kept is int else 2


static func set_comic_look(level: int) -> void:
	var before: int = comic_look()
	level = clampi(level, 0, 2)
	if level == before:
		return
	_config().set_value("look", "comic", level)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])
	bus().comic_look_changed.emit(level)


## How loud the game is, 0 (silent) to 1 (full). Anything unusable in the file counts as full.
static func sound_volume() -> float:
	var kept: Variant = _config().get_value("sound", "volume", 1.0)
	if not (kept is float or kept is int) or not is_finite(kept):
		return 1.0
	return clampf(kept, 0.0, 1.0)


## Heard at once, but only written by save_sound_volume(): a slider being dragged calls this many times.
static func set_sound_volume(volume: float) -> void:
	_config().set_value("sound", "volume", clampf(volume, 0.0, 1.0))
	apply_sound_volume()


static func save_sound_volume() -> void:
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])


## Sets the Master bus, which every sound plays through.
static func apply_sound_volume() -> void:
	var volume: float = sound_volume()
	AudioServer.set_bus_mute(0, volume <= 0.0)
	if volume > 0.0:
		AudioServer.set_bus_volume_linear(0, volume)
