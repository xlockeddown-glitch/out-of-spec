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


## Whether a pinned quest shows its arrow (QuestGuide). On unless this player turned it off
## on the quests view. Local to this PC.
static func show_the_way() -> bool:
	return bool(_config().get_value("quests", "show_the_way", true))


static func set_show_the_way(enabled: bool) -> void:
	_config().set_value("quests", "show_the_way", enabled)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])


## [PLACEHOLDER] How large the texts and panels can be, as a multiple of the drawn size. The
## panels have to fit 1920 x 1080 divided by it, so nothing above 1.25 without new layouts.
const TEXT_SIZES: Array[float] = [1.0, 1.15, 1.25]


## How large this player wants the texts, one of TEXT_SIZES. Anything else in the file counts as 1.
static func text_size() -> float:
	var kept: Variant = _config().get_value("screen", "text_size", 1.0)
	if kept is float or kept is int:
		for size: float in TEXT_SIZES:
			if is_equal_approx(size, kept):
				return size
	return 1.0


## Seen at once and kept on this PC.
static func set_text_size(size: float) -> void:
	_config().set_value("screen", "text_size", size)
	apply_text_size()
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])


## Everything flat on the main window grows by it. The 3D pictures do not.
static func apply_text_size() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not is_equal_approx(tree.root.content_scale_factor, text_size()):
		tree.root.content_scale_factor = text_size()
