extends RefCounted
## Full screen, vsync, picture sharpness and the window's size, and the rows both menus show.
## There is no window here, so a stand-in for the screen notes what it is told.

class FakeScreen extends GameSettings.Screen:
	var said: Array[String] = []

	func is_ours() -> bool:
		return true

	func show_full(full: bool) -> void:
		said.append("full" if full else "window")

	func fit_window() -> void:
		said.append("fit")

	func set_vsync(on: bool) -> void:
		said.append("vsync" if on else "no vsync")


## Notes each key that gets past the listener, as a scene that is opened later would.
class Ear extends Node:
	var heard: int = 0

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.is_pressed():
			heard += 1


const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const TitleScene: PackedScene = preload("res://scenes/title_menu.tscn")
const TEMP: String = "user://test_screen_settings.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body` with a settings file, a screen and a listener of its own, and puts all back.
func _apart(body: Callable) -> String:
	var root: Window = _tree().root
	var path: String = GameSettings.path
	var screen: GameSettings.Screen = GameSettings.screen
	var keys: Node = GameSettings._screen_keys
	var size: float = root.content_scale_factor
	var share: float = root.scaling_3d_scale
	var shape: Array = [root.content_scale_size, root.content_scale_aspect]
	var clock: Array = [GameClock.paused, GameClock.seconds_per_day]
	var note: String = CoopScenes._note
	var blocked: bool = RoverController.input_blocked
	if is_instance_valid(keys) and keys.get_parent() != null:
		root.remove_child(keys)
	GameSettings._screen_keys = null
	GameSettings.path = TEMP
	DirAccess.remove_absolute(TEMP)
	GameSettings.reset()
	var fake := FakeScreen.new()
	GameSettings.screen = fake
	var result: Variant = await body.call(fake)
	if is_instance_valid(GameSettings._screen_keys):
		await _frames(1)  # it goes in a moment after it is made
		GameSettings._screen_keys.free()
	GameSettings.screen = screen
	GameSettings._screen_keys = keys if is_instance_valid(keys) else null
	if is_instance_valid(keys):
		root.add_child(keys)
	GameSettings.path = path
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	root.content_scale_factor = size
	root.scaling_3d_scale = share
	root.content_scale_size = shape[0]
	root.content_scale_aspect = shape[1]
	GameClock.paused = clock[0]
	GameClock.seconds_per_day = clock[1]
	CoopScenes._note = note
	RoverController.input_blocked = blocked
	_tree().paused = false
	return result if result is String else "The check did not finish"


func _start_again() -> void:
	if is_instance_valid(GameSettings._screen_keys):
		await _frames(1)
		GameSettings._screen_keys.free()
	GameSettings.reset()


func _keep(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.set_value("screen", key, value)
	file.save(TEMP)
	GameSettings.reset()


func _enter(alt: bool, code: Key = KEY_ENTER) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.alt_pressed = alt
		event.pressed = pressed
		_tree().root.push_input(event)


func _title() -> Control:
	var title := TitleScene.instantiate() as Control
	_tree().root.add_child(title)
	return title


# --- What is kept -----------------------------------------------------------------------------

func test_each_setting_is_done_at_once_and_kept() -> String:
	return await _apart(func(fake: FakeScreen) -> String:
		GameSettings.set_full_screen(false)
		GameSettings.set_vsync(false)
		GameSettings.set_sharpness(0.5)
		if fake.said != (["window", "no vsync"] as Array[String]) or _tree().root.scaling_3d_scale != 0.5:
			return "Not done at once: %s, sharpness %s." % [fake.said, _tree().root.scaling_3d_scale]
		GameSettings.reset()
		if GameSettings.full_screen() or GameSettings.vsync() or GameSettings.sharpness() != 0.5:
			return "Not read back from the file."
		GameSettings.set_full_screen(true)
		GameSettings.set_vsync(true)
		GameSettings.set_sharpness(0.75)
		GameSettings.reset()
		return "" if GameSettings.full_screen() and GameSettings.vsync() and GameSettings.sharpness() == 0.75 else "The second choice was not kept.")


func test_nonsense_in_the_file_counts_as_the_usual() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		for kept: Variant in ["yes", 3.0, 0, -0.5, NAN, INF, Vector2.ONE, [0.5], 0.6]:
			_keep("full", kept)
			if GameSettings.full_screen():
				return "%s for full screen must leave the window." % [kept]
			_keep("vsync", kept)
			if not GameSettings.vsync():
				return "%s for vsync must leave it on." % [kept]
			_keep("sharpness", kept)
			GameSettings.apply_sharpness()
			if GameSettings.sharpness() != 1.0 or _tree().root.scaling_3d_scale != 1.0:
				return "%s for the sharpness must count as full." % [kept]
		return "")


func test_a_new_player_starts_full_and_one_with_settings_keeps_the_window() -> String:
	return await _apart(func(fake: FakeScreen) -> String:
		GameSettings.start_screen()
		if fake.said != (["full", "vsync"] as Array[String]):
			return "A new player's first start did %s." % [fake.said]
		# Another setting is kept, which makes the file: the next start is still full.
		GameSettings.set_vsync(false)
		await _start_again()
		fake.said.clear()
		GameSettings.start_screen()
		if fake.said != (["full", "no vsync"] as Array[String]):
			return "The second start did %s." % [fake.said]
		# Back at the title from a farm: the window is left as the player has it.
		GameSettings.start_screen()
		if fake.said.size() != 2:
			return "Coming back to the title touched the window: %s." % [fake.said]
		await _start_again()
		_keep("text_size", 1.15)
		fake.said.clear()
		GameSettings.start_screen()
		if fake.said != (["fit", "vsync"] as Array[String]):
			return "A player with settings from before got %s." % [fake.said]
		return "" if not GameSettings.full_screen() else "They did not choose full screen.")


func test_the_title_sets_it_up() -> String:
	return await _apart(func(fake: FakeScreen) -> String:
		var title: Control = _title()
		var said: Array[String] = fake.said.duplicate()
		await _frames()
		var there: bool = is_instance_valid(GameSettings._screen_keys) and GameSettings._screen_keys.is_inside_tree()
		title.free()
		return "" if said == (["full", "vsync"] as Array[String]) and there else "Opening the title did %s, listener there: %s." % [said, there])


## The runner lets go of them between two files. Adding them after that put freed memory in the tree.
func test_keys_let_go_before_they_are_in_stay_out() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		GameSettings.start_screen()
		var keys: Node = GameSettings._screen_keys
		GameSettings._screen_keys = null
		await _frames()
		var added: bool = keys.is_inside_tree()
		keys.free()
		return "They were added though nobody holds them." if added else "")


# --- The window -------------------------------------------------------------------------------

func test_the_window_fits_the_screen_in_its_own_shape() -> String:
	for room: Vector2i in [Vector2i(1920, 1032), Vector2i(1366, 728), Vector2i(1280, 800), Vector2i(1080, 1880), Vector2i(3440, 1400), Vector2i(2560, 1392), Vector2i(3840, 2112)]:
		var size: Vector2i = GameSettings.window_size(room)
		if size.x > room.x * 0.9 or size.y > room.y * 0.9 or size.x > 1920 or size.y > 1080:
			return "%s is too large on %s." % [size, room]
		if absf(size.x / float(size.y) - 16.0 / 9.0) > 0.005:
			return "%s is not 16:9." % size
		if room.x >= 2560 and size != Vector2i(1920, 1080):
			return "With room to spare it is as drawn, not %s." % size
	return ""


func test_no_window_is_touched_here() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		var real := GameSettings.Screen.new()
		GameSettings.screen = real
		var root: Window = _tree().root
		var before: Array = [root.mode, root.size, root.position, Engine.max_fps, DisplayServer.window_get_vsync_mode()]
		if real.is_ours():
			return "A run with a script of its own is not the player's."
		GameSettings.start_screen()
		if FileAccess.file_exists(TEMP):
			return "A test or a tool must not write the first choice."
		GameSettings.set_full_screen(true)
		GameSettings.set_full_screen(false)
		GameSettings.set_vsync(false)
		var after: Array = [root.mode, root.size, root.position, Engine.max_fps, DisplayServer.window_get_vsync_mode()]
		return "" if after == before else "It went from %s to %s." % [before, after])


# --- Alt+Enter --------------------------------------------------------------------------------

func test_alt_enter_switches_it_and_presses_nothing() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		GameSettings.set_full_screen(false)
		GameSettings.start_screen()
		await _frames()
		# Scenes come after the listener, and still hear a key after it.
		var ear := Ear.new()
		var layer := CanvasLayer.new()
		var button := Button.new()
		layer.add_child(button)
		_tree().root.add_child(ear)
		_tree().root.add_child(layer)
		await _frames()
		var presses: Array[int] = [0]
		button.pressed.connect(func() -> void: presses[0] += 1)
		button.grab_focus()
		var problem: String = ""
		for paused: bool in [false, true]:
			_tree().paused = paused
			for code: Key in [KEY_ENTER, KEY_KP_ENTER]:
				var before: bool = GameSettings.full_screen()
				_enter(true, code)
				if problem == "" and (GameSettings.full_screen() == before or presses[0] != 0 or ear.heard != 0):
					problem = "Alt+Enter (paused %s): full %s to %s, %d presses, %d heard." % [paused, before, GameSettings.full_screen(), presses[0], ear.heard]
		_tree().paused = false
		var held: bool = GameSettings.full_screen()
		var echo := InputEventKey.new()
		echo.keycode = KEY_ENTER
		echo.alt_pressed = true
		echo.pressed = true
		echo.echo = true
		_tree().root.push_input(echo)
		if problem == "" and (GameSettings.full_screen() != held or presses[0] != 0):
			problem = "Held down, it must switch once."
		_enter(false)
		if problem == "" and (presses[0] != 1 or GameSettings.full_screen() != held):
			problem = "Enter alone must still press the button: %d." % presses[0]
		ear.free()
		layer.free()
		return problem)


func test_alt_enter_is_never_taken_as_a_new_key() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		GameSettings.start_screen()
		var keys := KeyBindingsUI.new()
		_tree().root.add_child(keys)
		await _frames()
		keys._listening = { "kind": KeyBindings.Kind.KEY, "action": &"rover_dig" }
		_enter(false, KEY_ALT)  # a real keyboard sends the Alt press first
		_enter(true)
		var problem: String = "" if not keys._listening.is_empty() and not GameSettings.full_screen() else "The key list took Alt+Enter."
		keys._listening = {}
		keys.free()
		return problem)


func test_an_open_menu_follows_alt_enter() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		GameSettings.set_full_screen(false)
		GameSettings.start_screen()
		var rows := SettingsRows.new()
		_tree().root.add_child(rows)
		await _frames()
		_enter(true)
		var problem: String = "" if rows.full_screen.button_pressed and rows.full_screen.text.contains(": ON") else "The switch still says '%s'." % rows.full_screen.text
		rows.free()
		return problem)


# --- The sharpness ----------------------------------------------------------------------------

## The farm and the zones are drawn in WorldView/WorldViewport. A scene with a view anywhere
## else would stay at full sharpness.
func test_every_view_of_the_world_is_where_it_is_looked_for() -> String:
	var found: int = 0
	for file: String in ResourceLoader.list_directory("res://scenes"):
		if not file.ends_with(".tscn"):
			continue
		var state: SceneState = (load("res://scenes/" + file) as PackedScene).get_state()
		for i: int in state.get_node_count():
			if state.get_node_type(i) == &"SubViewport":
				found += 1
				if not String(state.get_node_path(i)).trim_prefix("./") == "WorldView/WorldViewport":
					return "%s draws in %s." % [file, state.get_node_path(i)]
	return "" if found >= 8 else "Only %d views found." % found


func test_a_scene_gets_the_sharpness_when_it_opens_and_when_it_changes() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		GameSettings.start_screen()
		await _frames()
		GameSettings.set_sharpness(0.5)
		var scene := Node.new()
		var holder := SubViewportContainer.new()
		holder.name = "WorldView"
		var view := SubViewport.new()
		view.name = "WorldViewport"
		holder.add_child(view)
		scene.add_child(holder)
		_tree().root.add_child(scene)
		var opened: float = view.scaling_3d_scale
		GameSettings.set_sharpness(0.75)
		var changed: float = view.scaling_3d_scale
		var photo: SubViewport = PhotoMode._view_like(view)
		var picture: float = photo.scaling_3d_scale
		photo.free()
		scene.free()
		if opened != 0.5 or changed != 0.75 or _tree().root.scaling_3d_scale != 0.75:
			return "It opened at %s and changed to %s, the main window to %s." % [opened, changed, _tree().root.scaling_3d_scale]
		return "" if picture == 1.0 else "A photo must be at full sharpness, not %s." % picture)


# --- The rows ---------------------------------------------------------------------------------

func _shown(rows: SettingsRows) -> Array[String]:
	var out: Array[String] = []
	for node: Node in rows.find_children("*", "Control", true, false):
		if node is Label or node is BaseButton or node is Range:
			out.append("%s %s %s" % [node.get_class(), node.name if not String(node.name).begins_with("@") else &"", node.get(&"text")])
	return out


func test_both_menus_show_the_same_rows() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		var title: Control = _title()
		var pause := PauseUI.new()
		_tree().root.add_child(pause)
		await _frames()
		var on_title: Array[String] = _shown(title.find_children("*", "SettingsRows", true, false)[0])
		var on_pause: Array[String] = _shown(pause.find_children("*", "SettingsRows", true, false)[0])
		pause.free()
		title.free()
		return "" if on_title == on_pause and on_title.size() >= 13 else "Title: %s\nPause: %s" % [on_title, on_pause])


func test_a_pad_goes_in_through_every_row_and_out() -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		var pad: Object = PanelPad.new()
		var title: Control = _title()
		await _frames()
		var problem: String = await _walk(pad, title)
		title.free()
		return problem)


func _walk(pad: Object, title: Control) -> String:
	for i: int in title._main_buttons.get_child_count():
		if pad._focus() != title._settings_button:
			pad._pad(JOY_BUTTON_DPAD_DOWN)
	pad._pad(JOY_BUTTON_A)
	await _frames()
	var rows: SettingsRows = title._settings
	var back := title._settings_box.get_child(1) as Button
	if not rows.is_visible_in_tree() or title._main_buttons.visible or pad._focus() != rows.full_screen:
		return "A on SETTINGS must open the rows, focus on %s." % pad._focus()
	# Down the left column to BACK, up the right one, and across.
	var way: Array = [
		[JOY_BUTTON_DPAD_DOWN, rows.vsync], [JOY_BUTTON_DPAD_DOWN, rows.sharpness_keys[0]], [JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[1]],
		[JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[2]], [JOY_BUTTON_DPAD_DOWN, rows.brochure_keys[0]], [JOY_BUTTON_DPAD_DOWN, back], [JOY_BUTTON_DPAD_UP, rows.reduced_effects],
		[JOY_BUTTON_DPAD_UP, rows.text_size_keys[0]], [JOY_BUTTON_DPAD_RIGHT, rows.text_size_keys[1]],
		[JOY_BUTTON_DPAD_RIGHT, rows.text_size_keys[2]], [JOY_BUTTON_DPAD_UP, rows.music], [JOY_BUTTON_DPAD_UP, rows.volume],
		[JOY_BUTTON_DPAD_DOWN, rows.music], [JOY_BUTTON_DPAD_DOWN, rows.text_size_keys[0]],
		[JOY_BUTTON_DPAD_LEFT, rows.vsync], [JOY_BUTTON_DPAD_UP, rows.full_screen], [JOY_BUTTON_DPAD_RIGHT, rows.volume],
		[JOY_BUTTON_DPAD_DOWN, rows.music],
		[JOY_BUTTON_DPAD_DOWN, rows.text_size_keys[0]], [JOY_BUTTON_DPAD_DOWN, rows.reduced_effects], [JOY_BUTTON_DPAD_LEFT, rows.brochure_keys[-1]], [JOY_BUTTON_DPAD_UP, rows.sharpness_keys[0]],
		[JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[1]], [JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[2]], [JOY_BUTTON_DPAD_RIGHT, rows.reduced_effects],
		[JOY_BUTTON_DPAD_UP, rows.text_size_keys[0]], [JOY_BUTTON_DPAD_LEFT, rows.vsync], [JOY_BUTTON_DPAD_DOWN, rows.sharpness_keys[0]],
		[JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[1]], [JOY_BUTTON_DPAD_RIGHT, rows.sharpness_keys[2]],
	]
	for i: int in way.size():
		pad._pad(way[i][0])
		if pad._focus() != way[i][1]:
			return "Step %d must reach %s, reached %s." % [i, way[i][1], pad._focus()]
	pad._pad(JOY_BUTTON_A)
	if GameSettings.sharpness() != 0.5 or rows.sharpness_label.text != "Picture sharpness: 50 %":
		return "A on 50 %% must pick it, the row says '%s'." % rows.sharpness_label.text
	rows.vsync.grab_focus()
	pad._pad(JOY_BUTTON_A)
	if GameSettings.vsync() or not rows.vsync.text.contains("120"):
		return "A on vsync must switch it off and say the most there is: '%s'." % rows.vsync.text
	rows.volume.value = 40.0
	pad._pad(JOY_BUTTON_B)
	await _frames()
	if not title._main_buttons.visible or rows.is_visible_in_tree() or pad._focus() != title._settings_button:
		return "B must go back to SETTINGS, focus on %s." % pad._focus()
	GameSettings.reset()
	if not is_equal_approx(GameSettings.sound_volume(), 0.4):
		return "The volume must be kept on the way out."
	pad._pad(JOY_BUTTON_A)
	await _frames()
	back.grab_focus()
	pad._pad(JOY_BUTTON_A)
	await _frames()
	return "" if pad._focus() == title._settings_button else "BACK must go back to SETTINGS, focus on %s." % pad._focus()


func test_the_titles_settings_fit_at_every_text_size() -> String:
	return await _settings_fit(false)


## The row for the comic places is hidden for now, but it has to fit when they come.
func test_the_titles_settings_fit_with_the_brochure_row() -> String:
	return await _settings_fit(true)


func _settings_fit(brochure: bool) -> String:
	return await _apart(func(_fake: FakeScreen) -> String:
		var title: Control = _title()
		if brochure:
			var rows := SettingsRows.new(true)
			title._settings_box.add_child(rows)
			title._settings_box.move_child(rows, 0)
			title._settings.free()
			title._settings = rows
			GameSettings.set_comic_look(2)
			GameSettings.set_reduced_effects(true)  # its longest words
		title._show_settings()
		title._settings.vsync.button_pressed = false  # its longer words
		var problem: String = ""
		for size: float in GameSettings.TEXT_SIZES:
			GameSettings.set_text_size(size)
			await _frames()
			var out: String = TextSize.new()._outside(title)
			if problem == "" and out != "":
				problem = "At %s: %s" % [size, out]
			var widths: float = title._settings.get_child(0).size.x + title._settings.get_child(1).size.x
			if problem == "" and widths > 2.0 * SettingsRows.COLUMN_WIDTH + 1.0:
				problem = "At %s some words are wider than their column: %s, %s, %s." % [size, title._settings.get_children().map(func(c: Node) -> Variant: return c.get(&"size")), title._settings.vsync.get_combined_minimum_size()]
		title.free()
		return problem)
