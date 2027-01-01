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
	signal music_changed
	signal cards_changed
	signal keys_changed
	signal phone_changed
	var offer_phone: Node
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


const PHONE_CARDS: Dictionary[String, String] = {
	"clock":"Clock and credits", "step":"Next step", "power":"Battery and fuel", "weather":"Weather",
	"tractor":"Tractor readings", "jobs":"Job offers", "messages":"What people wrote", "map":"Map", "log":"Log",
}


static func phone_card(id: String) -> bool:
	if id == "clock" or not PHONE_CARDS.has(id): return true
	var kept: Variant = _config().get_value("phone", id, true)
	return kept if kept is bool else true


static func set_phone_card(id: String, on: bool) -> void:
	if id == "clock" or not PHONE_CARDS.has(id): return
	_config().set_value("phone", id, on)
	_save_cards()


static func reset_phone_cards() -> void:
	for id: String in PHONE_CARDS:
		_config().set_value("phone", id, true)
	_save_cards()


static func _save_cards() -> void:
	if _config().save(path) != OK: push_warning("Could not save phone cards.")
	bus().cards_changed.emit()


static func put_away() -> bool:
	if is_instance_valid(bus().offer_phone):
		return false
	var kept: Variant = _config().get_value("phone", _put_away_key(), true)
	# A missing or broken setting means the same thing: the phone stays in the pocket.
	return kept if kept is bool else true


## On a small window the open phone covers half of the view, so one left open on a large window
## does not open there too. Each size keeps its own choice.
static func _put_away_key() -> String:
	return "put_away_small" if PhoneZoom.is_small() else "put_away"


static func toggle_phone() -> void:
	# A press acts on what is visible, even during a temporary offer.
	_config().set_value("phone", _put_away_key(), not put_away())
	bus().offer_phone = null
	_keep_local("phone")
	bus().phone_changed.emit()


## Like the slam cards, this stays on the player's own screen through farm loads.
static func first_dome_visit(player_id: String) -> bool:
	var seen: Variant = _config().get_value("dome_walk", player_id, false)
	if player_id.is_empty() or (seen is bool and seen):
		return false
	_config().set_value("dome_walk", player_id, true)
	_keep_local("dome")
	return true


static func _keep_local(section: String) -> void:
	var temp: String = path + ".tmp"
	var step: String = "restore"
	var err: Error = _restore_copy(temp)
	if err == OK:
		step = "write"
		err = _config().save(temp)
	if err == OK:
		step = "rename"
		err = DirAccess.rename_absolute(temp, path)
	if err != OK:
		_drop_temp(temp, step == "write")
		push_warning("GameSettings: could not save %s settings (%s step, error %d)" % [section, step, err])


## The only copy goes back in its place before a new one is written over it.
static func _restore_copy(temp: String) -> Error:
	if FileAccess.file_exists(temp) and not FileAccess.file_exists(path):
		return DirAccess.rename_absolute(temp, path)
	return OK


## A spare copy must not sit beside the real file. A failed rename on Windows may have taken the real
## file away first: then the whole copy is all that is left, and it stays.
static func _drop_temp(temp: String, half_written: bool) -> void:
	if FileAccess.file_exists(temp) and (half_written or FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path)):
		DirAccess.remove_absolute(temp)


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
		var temp: String = path + ".tmp"
		var err: Error = _file.load(temp if FileAccess.file_exists(temp) and not FileAccess.file_exists(path) else path)
		if err != OK and err != ERR_FILE_NOT_FOUND:
			push_warning("GameSettings: could not read %s (error %d); using defaults" % [path, err])
		_loaded_from = path
	return _file


## Light, for a new player and for a settings file that has no pick yet.
const COMIC_LOOK_FIRST: int = 1


## "Brochure Style": how much of the inked look the comic places get. 0 off, 1 light, 2 full.
## This is what the player picked; ComicLook.level() is what to draw.
static func comic_look() -> int:
	var kept: Variant = _config().get_value("look", "comic", COMIC_LOOK_FIRST)
	return clampi(kept, 0, 2) if kept is int else COMIC_LOOK_FIRST


static func set_comic_look(level: int) -> void:
	var before: int = comic_look()
	level = clampi(level, 0, 2)
	# A pick of what it starts on is written down too: it is the player's own from then on.
	if level == before and _config().has_section_key("look", "comic"):
		return
	_config().set_value("look", "comic", level)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])
	if level != before:
		bus().comic_look_changed.emit(level)


## Everyone a first-meeting card can be about: people, and the walking billboard.
static func can_have_slam_card(id: String) -> bool:
	return NpcFigure.NAMES.has(id) or id == BigLoud.CARD_ID


## First meetings follow this player on this PC, across farms. Ignore bad entries individually.
static func seen_slam_cards(player_id: String) -> Array[String]:
	var kept: Variant = _config().get_value("slam_cards", player_id, [])
	var seen: Array[String] = []
	if kept is Array:
		for id: Variant in kept:
			if id is String and can_have_slam_card(id) and not seen.has(id):
				seen.append(id)
	return seen


static func mark_slam_card_seen(player_id: String, npc_id: String) -> void:
	var seen: Array[String] = seen_slam_cards(player_id)
	if player_id.is_empty() or not can_have_slam_card(npc_id) or seen.has(npc_id):
		return
	seen.append(npc_id)
	_config().set_value("slam_cards", player_id, seen)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])


## True the first time this player on this PC talks with `person`, across farms. For people without a slam card.
static func meet(player_id: String, person: String) -> bool:
	var kept: Variant = _config().get_value("met", player_id, [])
	var met: Array = kept if kept is Array else []
	if person in met:
		return false
	_config().set_value("met", player_id, met + [person])
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])
	return true


## How loud the game is, 0 (silent) to 1 (full). Anything unusable in the file counts as full.
static func sound_volume() -> float:
	var kept: Variant = _config().get_value("sound", "volume", 1.0)
	if not (kept is float or kept is int) or not is_finite(kept):
		return 1.0
	return clampf(kept, 0.0, 1.0)


## Heard at once, but only written by save_sound_volume(): a slider being dragged calls this many times.
static func set_sound_volume(volume: float) -> void:
	_config().set_value("sound", "volume", clampf(volume, 0.0, 1.0) if is_finite(volume) else 1.0)
	apply_sound_volume()


## [PLACEHOLDER] The music slider shares the sound slider's save on close.
static func music_volume() -> float:
	var kept: Variant = _config().get_value("sound", "music", 0.6)
	if not (kept is float or kept is int) or not is_finite(kept):
		return 0.6
	return clampf(kept, 0.0, 1.0)


static func set_music_volume(volume: float) -> void:
	_config().set_value("sound", "music", clampf(volume, 0.0, 1.0) if is_finite(volume) else 0.6)
	bus().emit_signal(&"music_changed")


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


# --- The screen: full screen, vsync and how sharp the 3D picture is ---------------------------

## [PLACEHOLDER] How much of the full picture the world is drawn at. Panels and the phone stay
## sharp; the signs that stand in the world do not.
const SHARPNESSES: Array[float] = [1.0, 0.75, 0.5]
## [PLACEHOLDER] Frames a second with vsync off, so that a menu does not heat the PC.
const FREE_FPS: int = 120
## A window takes at most this much of the screen, so its title bar stays in sight.
const WINDOW_SHARE: float = 0.9

## The real screen. Tests put a stand-in here.
static var screen: Screen = Screen.new()
static var _screen_keys: ScreenKeys


## The game's own window, and what the settings do to it.
class Screen extends RefCounted:
	## Full screen was switched, in a menu or with Alt+Enter.
	signal switched

	## Whether the settings may touch the window. Tests, captures and other tools run the game
	## with a script of their own and keep the window they asked for; so does the editor's Game tab.
	func is_ours() -> bool:
		return DisplayServer.get_name() != "headless" and _root() != null \
			and Engine.get_main_loop().get_script() == null and not Engine.is_embedded_in_editor()

	func show_full(full: bool) -> void:
		if not is_ours():
			return
		var root: Window = _root()
		if full:
			root.mode = Window.MODE_FULLSCREEN
			return
		if root.mode == Window.MODE_FULLSCREEN or root.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			root.mode = Window.MODE_WINDOWED
			_fit(root)

	## A window too large for the screen is made to fit. One that fits stays as it is.
	func fit_window() -> void:
		if not is_ours():
			return
		var root: Window = _root()
		var most: Vector2i = GameSettings.window_size(DisplayServer.screen_get_usable_rect(root.current_screen).size)
		if root.mode == Window.MODE_WINDOWED and (root.size.x > most.x or root.size.y > most.y):
			_fit(root)

	## The picture fills the window, whatever its shape (GameSettings.fill).
	func fit_shape() -> void:
		if is_ours():
			GameSettings.fill(_root())

	func set_vsync(on: bool) -> void:
		if not is_ours():
			return
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0 if on else FREE_FPS

	func _root() -> Window:
		var tree := Engine.get_main_loop() as SceneTree
		return tree.root if tree != null else null

	## In the middle of the usable screen, title bar and all.
	func _fit(root: Window) -> void:
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(root.current_screen)
		root.size = GameSettings.window_size(usable.size)
		var bar: Vector2i = root.position - root.get_position_with_decorations()
		var edges: Vector2i = root.get_size_with_decorations() - root.size
		root.position = usable.position + (usable.size - root.size - edges) / 2 + bar


## Lives as long as the game runs, beside the scenes. It hears Alt+Enter before any screen
## does, and gives each scene's view of the world the sharpness picked.
class ScreenKeys extends Node:
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_parent().child_entered_tree.connect(_on_root_child)
		get_tree().node_added.connect(_on_node_added)
		_hear_windows_under(get_parent())
		(get_parent() as Window).size_changed.connect(_on_resized)
		_on_resized()  # the window may have changed since start_screen()
		add_child(PhoneZoom.new())

	func _on_resized() -> void:
		GameSettings.screen.fit_shape()

	func _input(event: InputEvent) -> void:
		_switch_on(event, get_viewport())

	func _switch_on(event: InputEvent, heard_in: Viewport) -> void:
		var key := event as InputEventKey
		if key == null or not key.alt_pressed or not (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
			return
		# Never on to the button that is picked, a talk or a key being chosen.
		heard_in.set_input_as_handled()
		if key.pressed and not key.echo:
			GameSettings.set_full_screen(not GameSettings.full_screen())

	## An open dropdown is a window of its own: it takes every key, and _input hears none of them.
	func _on_node_added(node: Node) -> void:
		if node is Window and not node.window_input.is_connected(_on_window_key):
			node.window_input.connect(_on_window_key.bind(node))

	func _on_window_key(event: InputEvent, window: Window) -> void:
		if is_inside_tree():
			_switch_on(event, window)

	## The ones that were there first. A dropdown's list is an internal child.
	func _hear_windows_under(parent: Node) -> void:
		for node: Node in parent.get_children(true):
			_on_node_added(node)
			_hear_windows_under(node)

	func _on_root_child(node: Node) -> void:
		GameSettings.sharpen(node)
		if node != self:
			keep_last.call_deferred()

	## The last child hears a key first. Only the Controls observer, which never takes one, comes after.
	func keep_last() -> void:
		var root: Node = get_parent()
		if root == null:
			return
		var watcher: Node = root.get_node_or_null(^"ControlsObserver")
		root.move_child(self, -1)
		if watcher != null:
			root.move_child(watcher, -1)


## Called when the title opens, before it is seen. The first time it sets the window up.
static func start_screen() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or is_instance_valid(_screen_keys):
		return
	_screen_keys = ScreenKeys.new()
	_screen_keys.name = "ScreenKeys"
	_add_screen_keys.call_deferred()
	if screen.is_ours() and not FileAccess.file_exists(path):
		# A new player starts full screen. Written down, or the first other setting kept would undo it.
		_keep_screen("full", true)
	if full_screen():
		screen.show_full(true)
	else:
		screen.fit_window()
	screen.fit_shape()
	screen.set_vsync(vsync())
	apply_sharpness()


## Looks again when its turn comes, as the keys may be gone by then. A deferred add_child(keys) does
## not look: it adds freed memory to the tree, and the engine crashes some time later.
static func _add_screen_keys() -> void:
	if is_instance_valid(_screen_keys) and _screen_keys.get_parent() == null:
		(Engine.get_main_loop() as SceneTree).root.add_child(_screen_keys)


## [PLACEHOLDER] On for somebody with no settings file. A player who has one keeps the window
## until they choose.
static func full_screen() -> bool:
	var kept: Variant = _config().get_value("screen", "full", "")
	return kept if kept is bool else not FileAccess.file_exists(path)


## Seen at once and kept on this PC, like the two below.
static func set_full_screen(full: bool) -> void:
	_keep_screen("full", full)
	screen.show_full(full)
	screen.switched.emit()


static func vsync() -> bool:
	var kept: Variant = _config().get_value("screen", "vsync", true)
	return kept if kept is bool else true


static func set_vsync(on: bool) -> void:
	_keep_screen("vsync", on)
	screen.set_vsync(on)


## One of SHARPNESSES. Anything else in the file counts as full.
static func sharpness() -> float:
	var kept: Variant = _config().get_value("screen", "sharpness", 1.0)
	if kept is float or kept is int:
		for share: float in SHARPNESSES:
			if is_equal_approx(share, kept):
				return share
	return 1.0


static func set_sharpness(share: float) -> void:
	_keep_screen("sharpness", share)
	apply_sharpness()


## On every view that shows the world now: the dome, the moons and the areas on foot draw it in
## the main window, the farm and the rover zones in a view of their own.
static func apply_sharpness() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.root.scaling_3d_scale = sharpness()
	for scene: Node in tree.root.get_children():
		sharpen(scene)


## The same for the view of its own that `scene` may have.
static func sharpen(scene: Node) -> void:
	var view := scene.get_node_or_null(^"WorldView/WorldViewport") as SubViewport
	if view != null:
		view.scaling_3d_scale = sharpness()


## The window's size on a screen with this much room: as drawn, or smaller in the same shape.
static func window_size(room: Vector2i) -> Vector2i:
	var drawn := Vector2(drawn_size())
	var most: Vector2 = Vector2(room) * WINDOW_SHARE / drawn
	return Vector2i((drawn * minf(1.0, minf(most.x, most.y))).floor())


static func _keep_screen(key: String, value: Variant) -> void:
	_config().set_value("screen", key, value)
	var err: Error = _config().save(path)
	if err != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [path, err])


# --- The shape of the screen --------------------------------------------------------------------

## [PLACEHOLDER] The picture fills a screen between these shapes, width over height: 16:10, and
## 21:9 as it is sold (3840 x 1600). A narrower or wider one shows the nearest of the two, with
## bars for the rest: the panels need the width, and past 21:9 the edge of a scene would show.
const NARROWEST: float = 1.6
const WIDEST: float = 2.4


static var _drawn := Vector2i.ZERO


## The game is drawn for this many units.
static func drawn_size() -> Vector2i:
	if _drawn == Vector2i.ZERO:
		_drawn = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))
	return _drawn


## The units a window of `size` pixels shows at normal text size: never fewer than drawn_size()
## either way, and more the way that it has room.
static func units_for(size: Vector2i) -> Vector2i:
	var drawn: Vector2i = drawn_size()
	if size.x <= 0 or size.y <= 0:
		return drawn
	var shape: float = clampf(size.x / float(size.y), NARROWEST, WIDEST)
	if shape >= drawn.x / float(drawn.y):
		return Vector2i(roundi(drawn.y * shape), drawn.y)
	return Vector2i(drawn.x, roundi(drawn.x / shape))


## Lets `root` show them. Within the limits Godot widens the picture to the last pixel; outside
## it keeps the nearest shape and paints the bars.
static func fill(root: Window) -> void:
	var shape: float = root.size.x / maxf(1.0, root.size.y)
	var within: bool = shape >= NARROWEST and shape <= WIDEST
	var aspect: Window.ContentScaleAspect = Window.CONTENT_SCALE_ASPECT_EXPAND if within else Window.CONTENT_SCALE_ASPECT_KEEP
	var units: Vector2i = drawn_size() if within else units_for(root.size)
	# Each of these tells everybody of a new size, and this is called then.
	if root.content_scale_size != units:
		root.content_scale_size = units
	if root.content_scale_aspect != aspect:
		root.content_scale_aspect = aspect


## How much taller than drawn the picture is, 1 on 16:9 and wider. A camera keeps its height when
## the shape changes, so on a taller screen it has to see this much more of it, or both sides of
## the world would be cut off.
static func taller() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 1.0
	var seen: Vector2 = tree.root.get_visible_rect().size
	var drawn: Vector2 = drawn_size()
	var by: float = seen.y * drawn.x / maxf(1.0, seen.x * drawn.y)
	return by if by > 1.005 else 1.0  # a rounded pixel is no other shape


## `fov` (degrees, up and down) for a camera placed for 16:9, so that a taller screen shows as much
## to the sides.
static func fov_for(fov: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * taller()))
