extends RefCounted
## Play Together on this PC (slice 700). No window is opened and no second copy is started:
## the start of a process, the monitors and the controllers are stand-ins. The line between the
## copies is a real one on this PC, with the test at its other end.

const TwoScreensScript: GDScript = preload("res://scripts/autoload/TwoScreens.gd")
const TitleScene: PackedScene = preload("res://scenes/title_menu.tscn")
const HousePad: GDScript = preload("res://tests/test_house_pad.gd")
const A: int = JOY_BUTTON_A
const B: int = JOY_BUTTON_B
const PID: int = 4242


class FakeSession extends Node:
	signal player_joined(player_id: String)
	signal refused(reason: String)
	var join_timeout_ms: int = 10000
	var hosting: bool = false
	var said: Array = []
	var problem: String = ""

	func host(listen_port: int, bind_ip: String) -> String:
		said.append(["host", listen_port, bind_ip])
		hosting = problem == ""
		return problem

	func join(address: String, port_number: int) -> String:
		said.append(["join", address, port_number])
		return problem

	func leave() -> void:
		said.append(["leave"])
		hosting = false

	func is_hosting() -> bool:
		return hosting

	func port() -> int:
		return 45001


class FakeScreen extends GameSettings.Screen:
	var said: Array[String] = []

	func is_ours() -> bool:
		return false

	func show_full(full: bool) -> void:
		said.append("full" if full else "window")


## Notes what gets as far as the game.
class Ear extends Node:
	var heard: Array[InputEvent] = []

	func _input(event: InputEvent) -> void:
		heard.append(event)


## A line that is still being dialed.
class Dialing extends "res://scripts/autoload/TwoScreens.gd".Line:
	func _init() -> void:
		super(StreamPeerTCP.new())

	func is_open() -> bool:
		return true

	func is_through() -> bool:
		return false


## One copy with stand-ins, and what they were told.
class Bench:
	var copy: Node
	var session := FakeSession.new()
	var pads: Array[int] = [0, 1]
	var now: float = 1000.0
	var ms: int = 5000
	var running: bool = true
	var started: Array = []
	var start_gives: int = PID
	var stop_gives: int = OK
	var stopped: Array[int] = []
	var quits: Array[int] = [0]
	var line: StreamPeerTCP
	var server: TCPServer


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## Runs `body` with a first copy (or a second), and puts everything back.
func _with(body: Callable, second: bool = false) -> String:
	var bench := Bench.new()
	var old_list: Callable = Pads.list
	var old_clock: Callable = Pads.clock
	var old_screen: GameSettings.Screen = GameSettings.screen
	var old_device: Controls.Device = Controls.last_device
	var ignores: bool = Input.ignore_joypad_on_unfocused_application
	var actions: Dictionary = {}
	for action: StringName in InputMap.get_actions():
		actions[action] = InputMap.action_get_events(action)
	Pads.list = func() -> Array[int]: return bench.pads
	Pads.clock = func() -> float: return bench.now
	GameSettings.screen = FakeScreen.new()
	var copy: Node = TwoScreensScript.new()
	bench.copy = copy
	copy.set_process(false)
	copy.session = bench.session
	copy.screen_count = func() -> int: return 2
	copy.this_screen = func() -> int: return 0
	copy.ticks = func() -> int: return bench.ms
	copy.farm_is_open = func() -> bool: return true
	copy.is_running = func(_pid: int) -> bool: return bench.running
	copy.stop_process = func(pid: int) -> int:
		bench.stopped.append(pid)
		return bench.stop_gives
	copy.quit = func() -> void: bench.quits[0] += 1
	copy.start_process = func(path: String, args: PackedStringArray) -> int:
		bench.started.append({ "path": path, "args": args, "APPDATA": OS.get_environment("APPDATA"), "LOCALAPPDATA": OS.get_environment("LOCALAPPDATA") })
		return bench.start_gives
	if second:
		bench.server = TCPServer.new()
		bench.server.listen(0, "127.0.0.1")
		copy.second = true
		copy._line_port = bench.server.get_local_port()
		copy._farm_port = 45001
		copy._word = "word"
	_tree().root.add_child(copy)
	copy.set_process(false)
	var result: String = await body.call(bench)
	Pads.turn_off()
	if copy._line != null:
		copy._line.close()
	copy.free()
	bench.session.free()
	if bench.line != null:
		bench.line.disconnect_from_host()
	if bench.server != null:
		bench.server.stop()
	var silent: int = AudioServer.get_bus_index(TwoScreensScript.SILENT_BUS)
	if silent > 0:
		AudioServer.remove_bus(silent)
	for action: StringName in actions:
		InputMap.action_erase_events(action)
		for event: InputEvent in actions[action]:
			InputMap.action_add_event(action, event)
	Pads.list = old_list
	Pads.clock = old_clock
	GameSettings.screen = old_screen
	Controls.last_device = old_device
	Input.ignore_joypad_on_unfocused_application = ignores
	return result


func _button(device: int, button: int = A, pressed: bool = true) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button as JoyButton
	event.pressed = pressed
	return event


func _stick(device: int, value: float = 1.0) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	return event


func _key(key: Key = KEY_ENTER, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	return event


func _tell(bench: Bench, message: Dictionary) -> void:
	bench.line.put_data((JSON.stringify(message) + "\n").to_utf8_buffer())


## Lets the line carry what was said, with the copy looking at it. What the copy said, in words.
func _turn(bench: Bench) -> Array:
	var said: Array = []
	for i: int in 6:
		OS.delay_msec(2)
		bench.copy._process(0.0)
		if bench.line != null:
			bench.line.poll()
			if bench.line.get_status() == StreamPeerTCP.STATUS_CONNECTED and bench.line.get_available_bytes() > 0:
				for words: String in bench.line.get_utf8_string(bench.line.get_available_bytes()).split("\n", false):
					said.append(JSON.parse_string(words))
	return said


func _says(messages: Array) -> Array:
	return messages.map(func(message: Dictionary) -> String: return message["say"])


## Player 1 has chosen (a controller, or the keyboard) and the second copy is on the line.
func _together(bench: Bench, own: int = Pads.NOBODY) -> String:
	bench.copy.choose()
	if own == Pads.NOBODY:
		bench.copy.keep_keys()
	else:
		Pads.hear(_button(own))
		Pads.hear(_button(own, A, false))
	bench.now += 10.0
	bench.copy._process(0.0)
	if bench.started.size() != 1:
		return "The second copy must be started once, was %d times." % bench.started.size()
	var args: PackedStringArray = bench.started[0]["args"]
	bench.line = StreamPeerTCP.new()
	bench.line.connect_to_host("127.0.0.1", int(TwoScreensScript.value_of(args, "--line-port=")))
	for i: int in 50:
		bench.line.poll()
		if bench.line.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			break
		OS.delay_msec(2)
	bench.line.set_no_delay(true)
	_tell(bench, { "say": "hello", "word": TwoScreensScript.value_of(args, "--line-word=") })
	bench.session.player_joined.emit("player_2")
	_turn(bench)
	return "" if bench.copy.step == TwoScreensScript.Step.TOGETHER else "The two must be together, step is %d." % bench.copy.step


## Player 2 presses a button. This copy hears it as `device`. Its answers.
func _claims(bench: Bench, device: int, button: int = B) -> Array:
	Pads.hear(_button(device, button))
	Pads.hear(_button(device, button, false))
	_tell(bench, { "say": "press", "button": button, "at": bench.now + 0.02 })
	var early: Array = _turn(bench)
	bench.now += 0.5
	return early + _turn(bench)


## The second copy, on the line with the test. "" or a problem.
func _on_line(bench: Bench) -> String:
	for i: int in 50:
		bench.copy._process(0.0)
		if bench.line == null and bench.server.is_connection_available():
			bench.line = bench.server.take_connection()
			bench.line.set_no_delay(true)
			break
		OS.delay_msec(2)
	if bench.line == null:
		return "The second copy did not call."
	var said: Array = _turn(bench)
	return "" if said == [{ "say": "hello", "word": "word" }] else "The second copy must say hello with its word, said %s." % [said]


# --- When it can be used -----------------------------------------------------------------------

func test_it_needs_two_monitors_and_a_controller() -> String:
	return await _with(func(bench: Bench) -> String:
		for case: Array in [[2, [0], ""], [3, [0, 1], ""], [1, [0, 1], TwoScreensScript.NEED_SCREEN],
				[2, [], TwoScreensScript.NEED_PAD], [1, [], TwoScreensScript.NEED_BOTH], [0, [], TwoScreensScript.NEED_BOTH]]:
			bench.copy.screen_count = func() -> int: return case[0]
			bench.pads.assign(case[1])
			if bench.copy.refusal() != case[2]:
				return "%d monitors and %s: \"%s\"" % [case[0], case[1], bench.copy.refusal()]
		return "")


class CountingShelf extends FarmShelf:
	var reads: int = 0

	func last_path() -> String:
		reads += 1
		return "user://test_two_screens_missing.save"


func test_the_title_does_not_poll_the_shelf() -> String:
	var held: FarmShelf = SaveGame.shelf
	var path: String = SaveGame.open_path
	var args: PackedStringArray = SaveGame.user_args
	var count: Callable = TwoScreens.screen_count
	var list: Callable = Pads.list
	var paused: bool = GameClock.paused
	var shelf := CountingShelf.new()
	SaveGame.shelf = shelf
	SaveGame.open_path = ""
	SaveGame.user_args = PackedStringArray()
	TwoScreens.screen_count = func() -> int: return 2
	Pads.list = func() -> Array: return [0]
	var title := TitleScene.instantiate() as Control
	_tree().root.add_child(title)
	var before: int = shelf.reads
	for i: int in 4:
		title._process(0.0)
	var problem: String = ""
	if before == 0 or shelf.reads != before or title._together_button.disabled:
		problem = "With two screens and a pad the empty shelf was checked %d more times." % (shelf.reads - before)
	title.free()
	TwoScreens.screen_count = count
	Pads.list = list
	SaveGame.shelf = held
	SaveGame.open_path = path
	SaveGame.user_args = args
	GameClock.paused = paused
	return problem


func test_the_title_screen_says_why_not() -> String:
	var title := TitleScene.instantiate() as Control
	_tree().root.add_child(title)
	var problem: String = ""
	var count: Callable = TwoScreens.screen_count
	var list: Callable = Pads.list
	var exists: bool = SaveGame.exists() and not title._save.has("day")
	for case: Array in [[1, [0], TwoScreensScript.NEED_SCREEN], [2, [], TwoScreensScript.NEED_PAD], [2, [0], ""]]:
		TwoScreens.screen_count = func() -> int: return case[0]
		Pads.list = func() -> Array: return case[1]
		title._process(0.0)
		var button: Button = title._together_button
		if button.text != "PLAY TOGETHER ON THIS PC" or not button.visible or button.disabled != (case[2] != "") or title._together_why.text != case[2]:
			problem = "Case %s: %s, \"%s\", save broken: %s" % [case, button.disabled, title._together_why.text, exists]
			break
	if problem == "":
		title._show_together()
		var boxes: VBoxContainer = title._together_buttons
		if not boxes.visible or title._main_buttons.visible or title.get_viewport().gui_get_focus_owner() != boxes.get_child(1) or not Pads.active:
			problem = "The choice must open with the focus on BACK."
		title._on_together_back()
		if problem == "" and (Pads.active or TwoScreens.step != 0 or not title._main_buttons.visible):
			problem = "BACK must leave everything as it was."
	TwoScreens.cancel()
	TwoScreens.screen_count = count
	Pads.list = list
	title.free()
	return problem


# --- Starting the second copy ------------------------------------------------------------------

func test_it_hosts_for_this_pc_alone_and_starts_one_copy() -> String:
	return await _with(func(bench: Bench) -> String:
		var before: Array[String] = [OS.get_environment("APPDATA"), OS.get_environment("LOCALAPPDATA")]
		bench.copy.choose()
		bench.copy.keep_keys()
		for i: int in 3:
			bench.copy._process(0.0)
		if bench.session.said != [["host", 0, "127.0.0.1"]]:
			return "It must host once, for this PC alone: %s" % [bench.session.said]
		if bench.started.size() != 1:
			return "One copy must be started, not %d." % bench.started.size()
		var start: Dictionary = bench.started[0]
		var folder: String = ProjectSettings.globalize_path("user://second_player")
		var expected: PackedStringArray = []
		if OS.has_feature("editor"):
			expected.append_array(["--path", ProjectSettings.globalize_path("res://")])
		expected.append_array(["--screen", "1", "--fullscreen", "--log-file", folder + "/logs/second_player.log", "--",
			"--second-player=" + folder, "--farm-port=45001", "--line-port=%d" % bench.copy._server.get_local_port(), "--line-word=" + bench.copy._word])
		if start["path"] != OS.get_executable_path() or start["args"] != expected:
			return "Started with %s, not %s." % [start["args"], expected]
		if bench.copy._word.length() < 32:
			return "The word must be hard to guess."
		for name: String in ["APPDATA", "LOCALAPPDATA"]:
			if str(start[name]).replace("\\", "/") != folder:
				return "%s was %s for the second copy." % [name, start[name]]
		if [OS.get_environment("APPDATA"), OS.get_environment("LOCALAPPDATA")] != before:
			return "This copy's own folders must come back."
		if not DirAccess.dir_exists_absolute(folder):
			return "The folder must be there first."
		return "" if bench.copy.refusal() == TwoScreensScript.STILL_CLOSING else "There must never be a third copy.")


func test_the_second_copy_goes_to_the_other_monitor() -> String:
	return await _with(func(bench: Bench) -> String:
		bench.copy._server = TCPServer.new()
		for case: Array in [[0, "1"], [1, "0"], [2, "0"]]:
			bench.copy.this_screen = func() -> int: return case[0]
			var args: PackedStringArray = bench.copy.second_args("C:/x")
			if args[args.find("--screen") + 1] != case[1]:
				return "From monitor %d it went to %s." % [case[0], args[args.find("--screen") + 1]]
		return "")


func test_the_folders_come_back_when_the_start_fails() -> String:
	return await _with(func(bench: Bench) -> String:
		var kept: Array[String] = [OS.get_environment("APPDATA"), OS.get_environment("LOCALAPPDATA")]
		OS.unset_environment("LOCALAPPDATA")
		bench.start_gives = -1
		bench.copy.choose()
		bench.copy.keep_keys()
		bench.copy._process(0.0)
		var problem: String = ""
		if bench.started.size() != 1 or OS.get_environment("APPDATA") != kept[0] or OS.has_environment("LOCALAPPDATA"):
			problem = "The folders must be as before, also one that was not set."
		elif bench.copy.step != 0 or bench.copy.pid != -1 or bench.session.hosting or Pads.active or bench.copy._ui.shown() != TwoScreensScript.NOT_STARTED_LINE:
			problem = "Player 1 must be told, and go on alone."
		OS.set_environment("LOCALAPPDATA", kept[1])
		return problem)


func test_a_copy_without_its_own_folder_ends_at_once() -> String:
	var own: String = "C:/Users/x/AppData/Roaming/Godot/app_userdata/Out of Spec"
	var given: String = own + "/second_player"
	for case: Array in [
		[given, given + "/Godot/app_userdata/Out of Spec", true],
		[given.replace("/", "\\"), given.to_upper() + "/Godot/app_userdata/Out of Spec", true],
		[given, own, false], [given, given, false], [given, given + "_2/Godot", false], ["", own, false],
		[own, own + "/x", false], ["second_player", "second_player/Godot", false], [given + "/..", own + "/x", false],
		[given, given + "/../Godot", false],
	]:
		if TwoScreensScript.has_own_folder(case[0], case[1]) != case[2]:
			return "Folder %s, files in %s must be %s." % case
	var copy: Node = TwoScreensScript.new()
	var why: Array[String] = []
	copy.refuse = func(words: String) -> void: why.append(words)
	copy._begin(PackedStringArray(["--second-player=" + given, "--farm-port=7"]), own)
	var problem: String = ""
	if why != [TwoScreensScript.WRONG_FOLDER_LINE] or copy._farm_port != 0:
		problem = "It must say why and end: %s" % [why]
	copy._begin(PackedStringArray(["--second-player=" + given, "--farm-port=7", "--line-port=8", "--line-word=w"]), given + "/Godot/app_userdata/Out of Spec")
	if problem == "" and (why.size() != 1 or not copy.second or copy._farm_port != 7 or copy._line_port != 8 or copy._word != "w"):
		problem = "With its own folder it must go on."
	copy.free()
	copy = TwoScreensScript.new()
	if problem == "" and copy.second:
		problem = "Without the argument it is no second copy."
	copy.free()
	return problem


## Nothing in the game may run before the second copy knows that its files are its own.
func test_it_is_the_first_autoload() -> String:
	var section: String = FileAccess.get_file_as_string("res://project.godot").get_slice("[autoload]", 1)
	return "" if section.strip_edges().begins_with("TwoScreens=\"*res://scripts/autoload/TwoScreens.gd\"") else "TwoScreens must come first."


# --- What each copy hears ----------------------------------------------------------------------

func test_two_controllers_each_copy_hears_its_own() -> String:
	return await _with(func(_bench: Bench) -> String:
		var ear := Ear.new()
		_tree().root.add_child(ear)
		var problem: String = ""
		# [with keys, claimed, the other]: the first copy, then the second.
		for case: Array in [[true, 0, 1], [false, 1, 0], [true, Pads.NOBODY, 0], [true, Pads.NOBODY, 1], [false, Pads.NOBODY, 0]]:
			Pads.turn_on(case[0])
			Pads.claim(case[1])
			ear.heard.clear()
			for event: InputEvent in [_button(case[2]), _button(case[2], A, false), _stick(case[2]), _stick(case[2], 0.0)]:
				Pads.hear(event)
			if not ear.heard.is_empty() or Pads.passes(_button(case[2])) or Pads.passes(_stick(case[2])):
				problem = "Case %s hears the other controller." % [case]
			if case[1] != Pads.NOBODY:
				Pads.hear(_button(case[1]))
				Pads.hear(_button(case[1], A, false))
				if ear.heard.size() != 2:
					problem = "Case %s must hear its own controller once, heard %d." % [case, ear.heard.size()]
			if Pads.passes(_key()) != case[0] or Pads.passes(InputEventMouseMotion.new()) != case[0] or Pads.passes(InputEventMouseButton.new()) != case[0]:
				problem = "Case %s: keyboard and mouse are wrong." % [case]
		ear.free()
		return problem)


func test_actions_and_menus_answer_to_the_own_controller_only() -> String:
	return await _with(func(_bench: Bench) -> String:
		var pads_actions: Array[StringName] = []
		for action: StringName in InputMap.get_actions():
			for event: InputEvent in InputMap.action_get_events(action):
				if event is InputEventJoypadButton and not action in pads_actions:
					pads_actions.append(action)
		if not &"ui_accept" in pads_actions or pads_actions.size() < 5:
			return "The actions with a controller button were not found: %s" % [pads_actions]
		for case: Array in [[true, 0, 1], [false, 1, 0]]:
			Pads.turn_on(case[0])
			Pads.claim(case[1])
			for action: StringName in pads_actions:
				for event: InputEvent in InputMap.action_get_events(action):
					var button := event as InputEventJoypadButton
					if button == null:
						continue
					if _button(case[2], button.button_index).is_action(action) or not _button(case[1], button.button_index).is_action(action):
						return "%s, case %s." % [action, case]
			if _key().is_action(&"ui_accept") != case[0]:
				return "Enter in case %s." % [case]
			Input.parse_input_event(_button(case[2]))
			Input.flush_buffered_events()
			var other_held: bool = Input.is_action_pressed(&"ui_accept")
			Input.parse_input_event(_button(case[2], A, false))
			Input.parse_input_event(_button(case[1]))
			Input.flush_buffered_events()
			var own_held: bool = Input.is_action_pressed(&"ui_accept")
			Input.parse_input_event(_button(case[1], A, false))
			Input.flush_buffered_events()
			if other_held or not own_held:
				return "Held in case %s: other %s, own %s." % [case, other_held, own_held]
		Pads.turn_off()
		return "" if _button(0).is_action(&"ui_accept") and _button(1).is_action(&"ui_accept") and _key().is_action(&"ui_accept") else "Off, every controller counts again.")


func test_direct_questions_answer_for_the_own_controller_only() -> String:
	return await _with(func(_bench: Bench) -> String:
		if Pads.connected() != [0, 1]:
			return "Off, all controllers count."
		var problem: String = ""
		for case: Array in [[true, 0, 1], [false, 1, 0]]:
			Pads.turn_on(case[0])
			if Pads.connected() != [] or Pads.outlasts_focus():
				problem = "Without a claim there is no controller."
			Pads.claim(case[1])
			if Pads.connected() != [case[1]] or not Pads.outlasts_focus():
				problem = "Case %s: %s." % [case, Pads.connected()]
			for event: InputEvent in [_button(case[2]), _key(KEY_K)]:
				Input.parse_input_event(event)
			Input.flush_buffered_events()
			Pads.hear(_key(KEY_K))
			if Pads.is_key_down(KEY_K) != case[0] or Pads.is_physical_key_down(KEY_K) != case[0] or Pads.is_anything_down() != case[0]:
				problem = "Case %s: a key is held, and the other's button." % [case]
			for event: InputEvent in [_button(case[2], A, false), _key(KEY_K, false), _button(case[1])]:
				Input.parse_input_event(event)
			Input.flush_buffered_events()
			if not Pads.is_anything_down():
				problem = "Case %s: its own button is held." % [case]
			Input.parse_input_event(_button(case[1], A, false))
			Input.flush_buffered_events()
			if Pads.is_anything_down():
				problem = "Case %s: nothing is held." % [case]
		return problem)


## A script that asks Input itself would hear both controllers.
func test_no_other_script_asks_for_keys_or_controllers_itself() -> String:
	var raw := RegEx.create_from_string("Input\\.(get_connected_joypads|is_key_pressed|is_physical_key_pressed|is_mouse_button_pressed|is_anything_pressed|is_joy_button_pressed|get_joy_axis|start_joy_vibration|get_joy_name|get_joy_guid)")
	# The device these ask about comes from Pads, or from an event that got through.
	var known: Dictionary = { "actions_menu_ui.gd": 1, "conversation_ui.gd": 1, "crockery_ui.gd": 1, "hut_ui.gd": 2, "lamp_repair.gd": 1, "phone_cards.gd": 1 }
	# The mouse's place and its buttons, and events that a script makes up.
	var around := RegEx.create_from_string("\\b(get_mouse_position|get_local_mouse_position|get_global_mouse_position|mouse_get_position|mouse_get_button_state|get_mouse_button_mask|get_last_mouse_velocity|get_last_mouse_screen_velocity|parse_input_event)\\b")
	# All that is allowed: the actions menu presses an action for the player who picked it, and the
	# close key on a small screen presses Esc for the player who tapped it. A copy that only listens
	# to a controller hears no taps, so it never sends that one.
	var allowed: Dictionary = { "actions_menu_ui.gd": ["parse_input_event"], "phone_zoom.gd": ["parse_input_event"] }
	var folders: Array[String] = ["res://scripts"]
	var looked: int = 0
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd") or file == "pads.gd":
				continue
			looked += 1
			var found: Array[RegExMatch] = raw.search_all(FileAccess.get_file_as_string(folder.path_join(file)))
			if found.size() > int(known.get(file, 0)) or (not found.is_empty() and not found[0].get_string(1) in ["is_joy_button_pressed", "get_joy_axis"]):
				return "%s asks Input.%s; ask Pads." % [file, found[0].get_string(1)]
			var uses: Array = around.search_all(FileAccess.get_file_as_string(folder.path_join(file))).map(func(use: RegExMatch) -> String: return use.get_string(1))
			if uses != allowed.get(file, []):
				return "%s goes round Pads with %s." % [file, uses]
	return "" if looked > 100 else "Only %d scripts were read." % looked


func test_the_window_hands_its_events_to_the_filter() -> String:
	return await _with(func(_bench: Bench) -> String:
		var ear := Ear.new()
		_tree().root.add_child(ear)
		Pads.turn_on(true)
		Pads.claim(0)
		for event: InputEvent in [_button(1), _button(1, A, false), _button(0), _button(0, A, false)]:
			Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _tree().process_frame
		var devices: Array = ear.heard.map(func(event: InputEvent) -> int: return event.device)
		ear.free()
		return "" if devices == [0, 0] and not Input.ignore_joypad_on_unfocused_application else "The game heard controllers %s." % [devices])


## Player 2 has no keyboard, but what the game sends to itself must arrive.
func test_the_actions_menu_works_in_both_copies() -> String:
	return await _with(func(_bench: Bench) -> String:
		for with_keys: bool in [true, false]:
			var ear := Ear.new()
			_tree().root.add_child(ear)
			Pads.turn_on(with_keys)
			Pads.claim(1)
			var menu := ActionsMenuUI.new()
			menu._send(&"ui_page_down")
			await _tree().process_frame
			Input.flush_buffered_events()
			await _tree().process_frame
			Pads.hear(_key())
			var heard: Array = ear.heard.filter(func(event: InputEvent) -> bool: return event is InputEventAction).map(func(event: InputEventAction) -> Array: return [event.action, event.pressed])
			var typed: int = ear.heard.filter(func(event: InputEvent) -> bool: return event is InputEventKey).size()
			menu.free()
			ear.free()
			if heard != [[&"ui_page_down", true], [&"ui_page_down", false]]:
				return "With the keyboard %s: the game heard %s." % [with_keys, heard]
			if typed != (1 if with_keys else 0):
				return "With the keyboard %s: %d keys were heard." % [with_keys, typed]
		return "")


## Both windows can say where the mouse is. Only player 1's furniture follows it.
func test_the_mouse_moves_only_player_ones_furniture() -> String:
	return await _with(func(_bench: Bench) -> String:
		var home: RefCounted = HousePad.new()
		return await home._in_the_dome(func(_dome: Node, _house: HouseUI, wing: HouseWing) -> String:
			for mine: bool in [false, true]:
				Pads.turn_on(mine)
				Pads.claim(0)
				# Both start as if the mouse had been used last.
				Controls.last_device = Controls.Device.KEY
				wing.start_placement(HousePad.CHAIR, 0)
				await home._frames()
				if wing._by_buttons == mine:
					return "Mouse %s: the ghost starts with the wrong one." % mine
				var from: Vector2i = wing._cell
				if not _point(wing, Vector2(1.5, 2.5)):
					return "Mouse %s: the pointer did not move." % mine
				await home._frames()
				if wing._by_buttons == mine or wing._cell != (Vector2i(1, 2) if mine else from):
					return "Mouse %s: it went from %s to %s." % [mine, from, wing._cell]
				from = wing._cell
				Pads.hear(_button(0, JOY_BUTTON_DPAD_RIGHT))
				Pads.hear(_button(0, JOY_BUTTON_DPAD_RIGHT, false))
				if not _point(wing, Vector2(2.5, 1.5)):
					return "Mouse %s: the pointer did not move." % mine
				await home._frames()
				if wing._by_buttons == mine or wing._cell != (Vector2i(2, 1) if mine else from + Vector2i.RIGHT):
					return "Mouse %s: after a step from %s it is at %s." % [mine, from, wing._cell]
				if not mine:
					Pads.hear(_button(0, A))
					Pads.hear(_button(0, A, false))
					await home._frames()
					if home._placed().size() != 1:
						return "Player 2's button must place it."
				wing.cancel_placement()
				# The name over a piece that the mouse is on.
				wing.view_floor(0)
				if not _point(wing, Vector2(home._placed()[0]["cell"]) + Vector2(0.5, 0.5)):
					return "Mouse %s: the pointer did not move." % mine
				if not mine:
					# Not even where it was before the two were linked.
					wing._pointer = _tree().root.get_mouse_position()
					wing._by_list = false
				await home._frames()
				if wing._tag.visible != mine:
					return "Mouse %s: the name over the piece is %s." % [mine, wing._tag.visible]
				wing.restore_camera()
			return ""))


## Moves the mouse over this copy's window, whoever it belongs to. Whether the window now says
## that it is there, and was not before.
func _point(wing: HouseWing, cell: Vector2) -> bool:
	var before: Vector2 = _tree().root.get_mouse_position()
	var there: Vector2 = wing._camera.unproject_position(wing.to_global(Vector3(cell.x, 0.0, cell.y) * HouseWing.CELL_M))
	var move := InputEventMouseMotion.new()
	move.position = _tree().root.get_final_transform() * there
	move.global_position = move.position
	Input.parse_input_event(move)
	Input.flush_buffered_events()
	return before.distance_to(there) > 5.0 and _tree().root.get_mouse_position().distance_to(there) < 1.0


# --- Who has which controller ------------------------------------------------------------------

func test_a_press_belongs_to_one_controller_or_to_none() -> String:
	var press: Callable = func(device: int, button: int, at: float) -> Dictionary: return { "device": device, "button": button, "at": at }
	for case: Array in [
		[[press.call(1, A, 10.0)], 0, 1],
		[[press.call(1, A, 10.0), press.call(1, A, 10.2)], 0, 1],
		[[press.call(0, A, 10.0)], 0, Pads.NOBODY],
		[[press.call(0, A, 10.1), press.call(1, A, 10.0)], 0, Pads.NOBODY],
		[[press.call(1, A, 10.0), press.call(2, A, 10.1)], 0, Pads.NOBODY],
		[[press.call(1, B, 10.0)], 0, Pads.NOBODY],
		[[press.call(1, A, 9.0)], 0, Pads.NOBODY],
		[[press.call(0, B, 10.0), press.call(1, A, 10.0)], 0, 1],
		[[press.call(0, A, 10.0)], Pads.NOBODY, 0],
		[[], 0, Pads.NOBODY],
	]:
		var seen: Array[Dictionary] = []
		seen.assign(case[0])
		if TwoScreensScript.whose(seen, case[1], A, 10.0) != case[2]:
			return "%s with own %d gave %d." % [case[0], case[1], TwoScreensScript.whose(seen, case[1], A, 10.0)]
	return ""


## Two of a kind: nothing but the press itself tells them apart.
func test_one_controller_never_drives_both() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "":
			return problem
		if Pads.claimed != 0:
			return "Player 1 pressed on 0 and has %d." % Pads.claimed
		if _says(_claims(bench, 0)) != ["no"] or bench.copy._other != Pads.NOBODY:
			return "Player 1's controller must be refused to player 2."
		if _says(_claims(bench, 1)) != ["yours"] or bench.copy._other != 1 or Pads.claimed != 0:
			return "Player 2 must get the other one."
		# Player 1's is unplugged; the press they answer with is on player 2's.
		bench.pads = [1]
		bench.copy._on_pad_changed(0, false)
		if Pads.claimed != Pads.NOBODY or not bench.copy.asking:
			return "Player 1 must be asked for a press."
		Pads.hear(_button(1))
		return "" if Pads.claimed == Pads.NOBODY and bench.copy.asking else "Player 1 took player 2's controller.")


func test_one_controller_is_player_twos_and_player_one_has_the_keyboard() -> String:
	return await _with(func(bench: Bench) -> String:
		bench.pads = [3]
		bench.copy.choose()
		if bench.copy.asking:
			return "There is nothing to pick with one controller."
		Pads.hear(_button(3))
		if Pads.claimed != Pads.NOBODY or bench.copy.step != TwoScreensScript.Step.CHOOSING:
			return "The only controller is player 2's."
		bench.copy.cancel()
		var problem: String = _together(bench)
		if problem != "":
			return problem
		if _says(_claims(bench, 3)) != ["yours"] or Pads.passes(_button(3)) or not Pads.passes(_key()):
			return "Player 2 has the controller, player 1 the keyboard."
		return "" if bench.copy.swap() == TwoScreensScript.ONE_PAD_LINE else "With one controller there is nothing to swap.")


func test_player_two_waits_while_player_one_has_to_press() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "":
			return problem
		bench.pads = [1]
		bench.copy._on_pad_changed(0, false)
		if _turn(bench) != [{ "say": "wait", "on": true }]:
			return "The second copy must be told to wait."
		# A press that was already on its way, not heard here as player 1's.
		Pads.presses.append({ "device": 1, "button": B, "at": bench.now })
		_tell(bench, { "say": "press", "button": B, "at": bench.now })
		_turn(bench)
		bench.now += 0.5
		if _says(_turn(bench)) != ["no"]:
			return "A press could be player 1's, so it must not count for player 2."
		bench.copy._input(_key(KEY_K))
		if not bench.copy.asking:
			return "Only Enter chooses the keyboard."
		bench.copy._input(_key())
		return "" if not bench.copy.asking and _turn(bench) == [{ "say": "wait", "on": false }] and _says(_claims(bench, 1)) == ["yours"] else "With player 1 on the keyboard, player 2 gets it.")


func test_swapping_lets_go_before_it_takes() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "" or _says(_claims(bench, 1)) != ["yours"]:
			return "Not together: %s" % problem
		if bench.copy.swap() != "" or Pads.claimed != Pads.NOBODY:
			return "This copy must let go first."
		if _says(_turn(bench)) != ["swap"] or Pads.claimed != Pads.NOBODY:
			return "It must wait for the second copy."
		_tell(bench, { "say": "swapped" })
		_turn(bench)
		if Pads.claimed != 1 or bench.copy._other != 0:
			return "Swapped, player 1 has %d and player 2 %d." % [Pads.claimed, bench.copy._other]
		# Player 2 asks for it, and has unplugged theirs before the answer.
		_tell(bench, { "say": "swap" })
		_turn(bench)
		_tell(bench, { "say": "lost" })
		_turn(bench)
		if Pads.claimed != Pads.NOBODY or bench.copy._other != Pads.NOBODY or not bench.copy.asking:
			return "A broken swap must ask again."
		Pads.hear(_button(0))
		if Pads.claimed != 0:
			return "Player 1 must be able to press again."
		# With three, nobody can say which is meant.
		bench.pads = [0, 1, 2]
		_claims(bench, 1)
		bench.copy.swap()
		return "" if "drop" in _says(_turn(bench)) and bench.copy.asking and Pads.claimed == Pads.NOBODY else "With three controllers both must press again.")


func test_a_second_swap_waits_for_the_first() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "" or _says(_claims(bench, 1)) != ["yours"]:
			return "Not together: %s" % problem
		bench.copy.swap()
		if bench.copy.swap() != "" or bench.copy.asking:
			return "The second press must do nothing."
		# Player 2's press on the same button comes through the line.
		_tell(bench, { "say": "swap" })
		if _says(_turn(bench)) != ["swap"]:
			return "The second copy must be asked once."
		_tell(bench, { "say": "swapped" })
		_turn(bench)
		if Pads.claimed != 1 or bench.copy._other != 0 or bench.copy.asking:
			return "Swapped, player 1 has %d and player 2 %d." % [Pads.claimed, bench.copy._other]
		bench.copy.swap()
		_tell(bench, { "say": "swapped" })
		_turn(bench)
		return "" if Pads.claimed == 0 and bench.copy._other == 1 else "Answered, it must swap again.")


## Player 1 has 0 and player 2 has 1, and player 1 has asked for a swap.
func _swapping(bench: Bench) -> String:
	var problem: String = _together(bench, 0)
	if problem != "" or _says(_claims(bench, 1)) != ["yours"]:
		return "Not together: %s" % problem
	bench.copy.swap()
	return "" if _says(_turn(bench)) == ["swap"] else "The second copy must be asked."


## It hangs, but its line stays: for 20 s it may only be slow, and may still hear its controller.
func test_a_second_copy_that_never_answers_is_given_up() -> String:
	for how: String in ["swap", "drop", "unplugged"]:
		var problem: String = await _with(func(bench: Bench) -> String:
			var before: String = _together(bench, 0)
			if before != "" or _says(_claims(bench, 1)) != ["yours"]:
				return "Not together: %s" % before
			if how == "drop":
				bench.pads = [0, 1, 2]
			if how == "unplugged":
				bench.pads = [0]
				bench.copy._on_pad_changed(1, false)
				bench.pads = [0, 1]
			else:
				bench.copy.swap()
			if _says(_turn(bench)).filter(func(word: String) -> bool: return word != "wait") != ["swap" if how == "swap" else "drop"]:
				return "The second copy must be asked."
			var own: int = 0 if how == "unplugged" else Pads.NOBODY
			if how == "drop":
				Pads.hear(_button(1))
				if Pads.claimed != Pads.NOBODY or not bench.copy.asking or not Pads.passes(_key()):
					return "Player 1 may not take it, and has the keyboard."
				bench.copy._input(_key())
				if bench.copy.asking:
					return "Player 1 must be able to go on with the keyboard."
				_turn(bench)
			bench.ms += 19900
			if _says(_claims(bench, 1)) != ["no"] or bench.copy.swap() != "" or not _turn(bench).is_empty():
				return "Nothing may change hands before the answer."
			if bench.copy.step != TwoScreensScript.Step.TOGETHER or not bench.stopped.is_empty() or Pads.claimed != own or not Pads.passes(_key()):
				return "It may be slow, and player 1 has the keyboard meanwhile."
			bench.ms += 100
			bench.copy._process(0.0)
			# From here on this copy hears every controller, so the other may not be there any more.
			if Pads.active or str(bench.stopped) != str([PID]):
				return "Free, with the second copy stopped: %s, stopped %s." % [not Pads.active, bench.stopped]
			if bench.copy.step != TwoScreensScript.Step.OFF or bench.session.hosting or bench.copy.asking or bench.copy.refusal() != "":
				return "Player 1 must be alone and able to start again."
			var shown: String = bench.copy._ui.shown()
			return "" if shown == "Player 2's game stopped answering and was closed. You can go on playing." else "It says \"%s\"." % shown)
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_an_answer_in_time_counts() -> String:
	for read_late: bool in [false, true]:
		var problem: String = await _with(func(bench: Bench) -> String:
			var before: String = _swapping(bench)
			if before != "":
				return before
			bench.ms += 19900
			_tell(bench, { "say": "swapped" })
			if read_late:
				# This copy was the slow one: the answer has been there for a while.
				var tries: int = 0
				while bench.copy._line.is_through() and bench.copy._line.peer.get_available_bytes() == 0 and tries < 1000:
					tries += 1
					OS.delay_msec(5)
				bench.ms += 30000
			_turn(bench)
			if Pads.claimed != 1 or bench.copy._other != 0:
				return "Swapped, player 1 has %d and player 2 %d." % [Pads.claimed, bench.copy._other]
			bench.ms += 60000
			_turn(bench)
			if bench.copy.step != TwoScreensScript.Step.TOGETHER or not bench.stopped.is_empty():
				return "Answered, there is nothing to wait for."
			bench.copy.swap()
			return "" if _says(_turn(bench)) == ["swap"] else "It must swap again.")
		if problem != "":
			return "Read late %s: %s" % [read_late, problem]
	return ""


func test_an_answer_belongs_to_its_own_question() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _swapping(bench)
		if problem != "":
			return problem
		# Player 2's is unplugged and back 15 s later: the second copy is told to let go as well.
		bench.ms += 15000
		bench.pads = [0]
		bench.copy._on_pad_changed(1, false)
		bench.pads = [0, 1]
		bench.copy._input(_key())
		if not "drop" in _says(_turn(bench)):
			return "It must be told to let go."
		bench.ms += 4000
		_tell(bench, { "say": "swapped" })
		_turn(bench)
		if Pads.claimed != Pads.NOBODY or _says(_claims(bench, 1)) != ["no"]:
			return "That answered the swap only."
		bench.ms += 15900
		_turn(bench)
		if bench.copy.step != TwoScreensScript.Step.TOGETHER:
			return "The second question has 20 s of its own."
		# Player 2 unplugs theirs before it has read the question: that is no answer either.
		_tell(bench, { "say": "lost", "unasked": true })
		_turn(bench)
		if _says(_claims(bench, 1)) != ["no"]:
			return "It has not read the question yet."
		_tell(bench, { "say": "lost", "unasked": false })
		_turn(bench)
		return "" if _says(_claims(bench, 1)) == ["yours"] else "Both answered, player 2 may press.")


func test_an_answer_after_the_end_is_not_heard() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _swapping(bench)
		if problem != "":
			return problem
		bench.ms += 20000
		bench.copy._process(0.0)
		var old: StreamPeerTCP = bench.line
		old.put_data("{\"say\":\"swapped\"}\n".to_utf8_buffer())
		bench.copy._process(0.0)
		if bench.copy.step != TwoScreensScript.Step.OFF or Pads.active:
			return "It is over."
		# Player 1 starts it again, and swaps again.
		bench.started.clear()
		problem = _swapping(bench)
		if problem != "":
			return "Again: %s" % problem
		old.put_data("{\"say\":\"swapped\"}\n".to_utf8_buffer())
		_turn(bench)
		old.disconnect_from_host()
		if Pads.claimed != Pads.NOBODY or _says(_claims(bench, 1)) != ["no"]:
			return "The old copy's answer must not count for the new one."
		_tell(bench, { "say": "swapped" })
		_turn(bench)
		return "" if Pads.claimed == 1 and bench.copy._other == 0 else "The new one's answer must count.")


func test_a_second_copy_that_cannot_be_stopped_is_not_forgotten() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "" or _says(_claims(bench, 1)) != ["yours"]:
			return "Not together: %s" % problem
		bench.stop_gives = FAILED
		bench.copy.swap()
		bench.ms += 20000
		bench.copy._process(0.0)
		if bench.copy.step != TwoScreensScript.Step.OFF or str(bench.stopped) != str([PID]):
			return "It must be stopped once: %s" % str(bench.stopped)
		if bench.copy._ui.shown() != TwoScreensScript.STUCK_LINE or bench.copy.refusal() != TwoScreensScript.STILL_CLOSING:
			return "It still runs, so player 1 must hear that and start no third: \"%s\"." % bench.copy._ui.shown()
		bench.copy._process(0.0)
		if bench.stopped.size() != 1:
			return "Not again in every frame."
		bench.ms += 1001
		bench.stop_gives = OK
		bench.copy._process(0.0)
		return "" if str(bench.stopped) == str([PID, PID]) and bench.copy.refusal() == "" else "It must be tried again: %s" % str(bench.stopped))


## A short stop in reading: what did not fit goes out later, whole and in order.
func test_a_line_that_is_full_for_a_moment_loses_nothing() -> String:
	var server := TCPServer.new()
	server.listen(0, "127.0.0.1")
	var peer := StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1", server.get_local_port())
	var near: RefCounted = TwoScreensScript.Line.new(peer)
	var until: int = Time.get_ticks_msec() + 5000
	while not (near.is_through() and server.is_connection_available()) and Time.get_ticks_msec() < until:
		OS.delay_msec(5)
	if not near.is_through() or not server.is_connection_available():
		return "No connection."
	var far: RefCounted = TwoScreensScript.Line.new(server.take_connection())
	var told: int = 0
	while near._unsent.is_empty() and told < 40000:
		near.tell({ "n": told, "text": "x".repeat(2000) })
		told += 1
	for i: int in 5:
		near.tell({ "n": told, "text": "after" })
		told += 1
	if near._unsent.is_empty() or not near.is_open():
		return "It must be full and still open (%d told, %d left)." % [told, near._unsent.size()]
	var heard: int = 0
	until = Time.get_ticks_msec() + 20000
	while heard < told and Time.get_ticks_msec() < until:
		if not near.is_open():
			return "It closed after %d of %d." % [heard, told]
		for message: Dictionary in far.told():
			if int(message["n"]) != heard:
				return "Number %d came instead of %d." % [int(message["n"]), heard]
			heard += 1
	near.close()
	far.close()
	server.stop()
	return "" if heard == told else "Only %d of %d came." % [heard, told]


## It has stopped reading, and nothing more fits into the line.
func test_a_line_that_cannot_be_written_to_is_not_open() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "":
			return problem
		if not bench.copy._line.is_open():
			return "It must be open first."
		var much: String = "x".repeat(1 << 20)
		for i: int in 64:
			bench.copy._line.tell({ "say": "note", "text": much })
			if not bench.copy._line.is_open():
				break
		if bench.copy._line.is_open():
			return "Nobody read 64 MiB, so it cannot all have been written."
		bench.copy._process(0.0)
		return "" if bench.copy.step == TwoScreensScript.Step.OFF and not Pads.active and bench.copy._ui.shown() == TwoScreensScript.LEFT_LINE else "Player 1 must go on alone: %s" % bench.copy._ui.shown())


func test_an_unplugged_controller_is_asked_for_again() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "" or _says(_claims(bench, 1)) != ["yours"]:
			return "Not together: %s" % problem
		bench.pads = [0]
		bench.copy._on_pad_changed(1, false)
		if bench.copy._other != Pads.NOBODY or Pads.claimed != 0 or bench.copy.asking:
			return "Player 1 must not be troubled by it."
		if _says(_turn(bench)) != ["drop"]:
			return "The second copy must be told to let go."
		bench.pads = [0, 1]
		if _says(_claims(bench, 1)) != ["no"]:
			return "Nothing may be given before the second copy has let go."
		_tell(bench, { "say": "lost" })
		_turn(bench)
		if _says(_claims(bench, 1)) != ["yours"]:
			return "Back again, a press must return it."
		# Player 1's comes back under another number.
		bench.pads = [1]
		bench.copy._on_pad_changed(0, false)
		bench.pads = [1, 2]
		bench.copy._on_pad_changed(2, true)
		if Pads.claimed != Pads.NOBODY or not bench.copy._ui.shown().contains(TwoScreensScript.ASK_FIRST):
			return "It must not be taken without a press."
		Pads.hear(_button(2))
		return "" if Pads.claimed == 2 and bench.copy._ui.shown().find(TwoScreensScript.ASK_FIRST) < 0 else "Player 1's press must return it.")


func test_the_press_that_picks_does_nothing_else() -> String:
	return await _with(func(bench: Bench) -> String:
		var ear := Ear.new()
		_tree().root.add_child(ear)
		bench.copy.choose()
		Pads.hear(_button(0))
		var heard: int = ear.heard.size()
		ear.free()
		return "" if Pads.claimed == 0 and heard == 0 else "The game heard the press.")


# --- The second copy ----------------------------------------------------------------------------

func test_player_two_gets_a_controller_only_from_the_first_copy() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _on_line(bench)
		if problem != "":
			return problem
		if Pads.keys or Pads.claimed != Pads.NOBODY or not bench.copy.asking or not Pads.active:
			return "The second copy must start with nothing, and ask."
		Pads.hear(_button(1, B))
		var said: Array = _turn(bench)
		if said.size() != 1 or said[0]["say"] != "press" or int(said[0]["button"]) != B or said[0]["at"] != bench.now or Pads.claimed != Pads.NOBODY:
			return "It must ask and wait, said %s." % [said]
		_tell(bench, { "say": "no" })
		_turn(bench)
		if Pads.claimed != Pads.NOBODY or not bench.copy.asking:
			return "No means no."
		Pads.hear(_button(1, B))
		_turn(bench)
		_tell(bench, { "say": "yours" })
		_turn(bench)
		if Pads.claimed != 1 or bench.copy.asking:
			return "Then it is player 2's."
		_tell(bench, { "say": "swap" })
		if _says(_turn(bench)) != ["swapped"] or Pads.claimed != 0:
			return "Told to swap, it takes the other one."
		bench.pads = [1]
		bench.copy._on_pad_changed(0, false)
		if _says(_turn(bench)) != ["lost"] or Pads.claimed != Pads.NOBODY or not bench.copy.asking:
			return "Unplugged, it must let go and ask."
		_tell(bench, { "say": "yours" })
		_turn(bench)
		if Pads.claimed != Pads.NOBODY:
			return "A late answer must give it nothing."
		_tell(bench, { "say": "drop" })
		if _says(_turn(bench)) != ["lost"]:
			return "It must say that it let go."
		_tell(bench, { "say": "wait", "on": true })
		_turn(bench)
		Pads.hear(_button(1, B))
		if not _turn(bench).is_empty() or bench.copy._ui.shown().find(TwoScreensScript.WAIT_SECOND) < 0:
			return "It must wait while player 1 has to press."
		_tell(bench, { "say": "wait", "on": false })
		_turn(bench)
		bench.copy.swap()
		return "" if _says(_turn(bench)) == ["swap"] and bench.copy._ui.shown().contains(TwoScreensScript.ASK_SECOND) else "Player 2's swap goes through the first copy.", true)


func test_the_second_copy_says_whether_it_was_told_to_let_go() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _on_line(bench)
		if problem != "":
			return problem
		Pads.hear(_button(1, B))
		_turn(bench)
		_tell(bench, { "say": "yours" })
		_turn(bench)
		bench.copy._on_pad_changed(1, false)
		if _turn(bench) != [{ "say": "lost", "unasked": true }]:
			return "Unplugged, nobody had told it to."
		# An answer that comes too late to be of use.
		_tell(bench, { "say": "yours" })
		if _turn(bench) != [{ "say": "lost", "unasked": true }]:
			return "It has no use for that one, and was not told to let go."
		for how: String in ["drop", "swap"]:
			_tell(bench, { "say": how })
			if _turn(bench) != [{ "say": "lost", "unasked": false }]:
				return "Told to %s without one, it must answer." % how
		return "", true)


## A cold start or a slow disk: its first frame comes a minute late.
func test_a_slow_second_copy_that_is_on_the_line_stays() -> String:
	var problem: String = await _with(func(bench: Bench) -> String:
		var tries: int = 0
		while not bench.copy._line.is_through():
			tries += 1
			if tries > 1000:
				return "No line on this PC within five seconds."
			OS.delay_msec(5)
		bench.ms += 60000
		var late: String = _on_line(bench)
		return late if late != "" else "" if bench.quits[0] == 0 else "It is on the line and must stay.", true)
	if problem != "":
		return problem
	return await _with(func(bench: Bench) -> String:
		bench.copy._line.close()
		bench.copy._line = Dialing.new()
		bench.ms += 5900
		bench.copy._process(0.0)
		if bench.quits[0] != 0:
			return "It has six seconds to get through."
		bench.ms += 200
		bench.copy._process(0.0)
		return "" if bench.quits[0] == 1 else "Not through after six seconds, it must close.", true)


func test_the_second_copy_closes_with_the_farm() -> String:
	for how: String in ["bye", "cut", "refused", "title"]:
		var problem: String = await _with(func(bench: Bench) -> String:
			var before: String = _on_line(bench)
			if before != "":
				return before
			if not bench.copy.at_title() or bench.session.said != [["join", "127.0.0.1", 45001]]:
				return "It must join the first copy: %s" % [bench.session.said]
			if (GameSettings.screen as FakeScreen).said != ["full"]:
				return "It must fill its monitor."
			_turn(bench)
			if bench.quits[0] != 0:
				return "It closed too early."
			match how:
				"bye":
					_tell(bench, { "say": "bye" })
				"cut":
					bench.line.disconnect_from_host()
				"refused":
					bench.session.refused.emit("The farm is full.")
				"title":
					bench.copy.at_title()
			_turn(bench)
			return "" if bench.quits[0] == 1 and bench.session.said[-1] == ["leave"] else "Quit %d times." % bench.quits[0], true)
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_only_the_second_copy_is_without_music() -> String:
	var looped: Array[String] = []
	var loops := RegEx.create_from_string("edit/loop_mode=([0-9]+)")
	for file: String in DirAccess.get_files_at("res://assets/sounds"):
		if file.ends_with(".wav.import"):
			var found: RegExMatch = loops.search(FileAccess.get_file_as_string("res://assets/sounds/" + file))
			if found != null and int(found.get_string(1)) >= 2:
				looped.append(file.get_slice(".", 0))
	if looped.size() < 20:
		return "The looping sounds were not found."
	for sound: String in looped:
		if (sound in TwoScreensScript.BACKGROUND) == (sound in TwoScreensScript.LASTING_EFFECTS):
			return "%s goes on and on: list it as background or as an effect." % sound
	var volume: float = AudioServer.get_bus_volume_db(0)
	var play: Callable = func(sound: String) -> StringName:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/sounds/%s.wav" % sound)
		_tree().root.add_child(player)
		var bus: StringName = player.bus
		player.free()
		return bus
	var first: String = await _with(func(_bench: Bench) -> String:
		return "" if play.call("house_music") == &"Master" else "The first copy plays the music.")
	if first != "":
		return first
	return await _with(func(_bench: Bench) -> String:
		var bus: int = AudioServer.get_bus_index(TwoScreensScript.SILENT_BUS)
		if bus < 0 or not AudioServer.is_bus_mute(bus) or play.call("house_music") != TwoScreensScript.SILENT_BUS or play.call("place_wind") != TwoScreensScript.SILENT_BUS:
			return "Music and background must be silent in the second copy."
		if play.call("door_hiss") != &"Master" or AudioServer.is_bus_mute(0) or AudioServer.get_bus_volume_db(0) != volume:
			return "Effects and the player's own volume must stay."
		return "", true)


# --- Leaving -------------------------------------------------------------------------------------

func test_player_one_goes_on_when_player_two_leaves() -> String:
	return await _with(func(bench: Bench) -> String:
		var problem: String = _together(bench, 0)
		if problem != "":
			return problem
		bench.line.disconnect_from_host()
		_turn(bench)
		if bench.copy.step != 0 or bench.session.hosting or Pads.active or bench.copy._ui.shown() != TwoScreensScript.LEFT_LINE:
			return "Player 1 must be told and go on alone: %s" % bench.copy._ui.shown()
		if not bench.stopped.is_empty() or bench.copy.refusal() != TwoScreensScript.STILL_CLOSING:
			return "It gets time to close by itself."
		bench.running = false
		bench.copy._process(0.0)
		return "" if bench.copy.pid == -1 and bench.stopped.is_empty() and bench.copy.refusal() == "" else "Closed, it can be started again.")


func test_the_second_copy_is_told_when_hosting_stops() -> String:
	for how: String in ["stop", "title"]:
		var problem: String = await _with(func(bench: Bench) -> String:
			var before: String = _together(bench, 0)
			if before != "":
				return before
			if how == "stop":
				bench.session.hosting = false
			else:
				bench.copy.at_title()
			var said: Array = _turn(bench)
			bench.line.poll()
			if _says(said) != ["bye"] or bench.line.get_status() == StreamPeerTCP.STATUS_CONNECTED or bench.copy.step != 0:
				return "It said %s." % [_says(said)]
			# It hangs: only the process this copy started is stopped, once.
			bench.ms += TwoScreensScript.CLOSE_WAIT_MS + 1
			bench.copy._process(0.0)
			bench.copy._process(0.0)
			return "" if str(bench.stopped) == str([PID]) else "Stopped %s." % [bench.stopped])
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_player_one_is_told_when_it_does_not_come() -> String:
	for how: String in ["gone", "silent", "no host", "refused", "not joined"]:
		var problem: String = await _with(func(bench: Bench) -> String:
			var expected: String = TwoScreensScript.NOT_STARTED_LINE
			if how == "no host":
				bench.session.problem = "The port is taken."
				expected = TwoScreensScript.NO_HOSTING_LINE % "The port is taken."
			if how in ["refused", "not joined"]:
				var before: String = _together(bench)
				if before != "":
					return before
				bench.copy.step = TwoScreensScript.Step.STARTING
			else:
				bench.copy.choose()
				bench.copy.keep_keys()
				bench.copy._process(0.0)
			match how:
				"gone":
					bench.running = false
				"silent":
					bench.ms += TwoScreensScript.START_WAIT_MS + 1
				"refused":
					_tell(bench, { "say": "failed", "text": "The farm is full." })
					expected = TwoScreensScript.REFUSED_LINE % "The farm is full."
				"not joined":
					bench.ms += bench.session.join_timeout_ms + 1
					expected = TwoScreensScript.NOT_JOINED_LINE
			_turn(bench)
			return "" if bench.copy.step == 0 and not bench.session.hosting and not Pads.active and bench.copy._ui.shown() == expected else "Step %d, \"%s\"." % [bench.copy.step, bench.copy._ui.shown()])
		if problem != "":
			return "%s: %s" % [how, problem]
	return ""


func test_a_stranger_on_the_line_is_not_heard() -> String:
	return await _with(func(bench: Bench) -> String:
		bench.copy.choose()
		bench.copy.keep_keys()
		bench.copy._process(0.0)
		bench.line = StreamPeerTCP.new()
		bench.line.connect_to_host("127.0.0.1", bench.copy._server.get_local_port())
		_turn(bench)
		_tell(bench, { "say": "hello", "word": "guess" })
		_turn(bench)
		return "" if bench.copy._line == null and bench.copy.step == TwoScreensScript.Step.STARTING else "The word was wrong.")


# --- Hosting and joining -------------------------------------------------------------------------

## The real thing: a farm hosted for this PC does not answer on the PC's network address.
func test_the_farm_answers_this_pc_only() -> String:
	var made: Variant = CoopSession._make_host_peer(0, "127.0.0.1")
	if made is String:
		return made
	var host: ENetMultiplayerPeer = made
	var addresses: PackedStringArray = CoopUI.local_addresses()
	var problem: String = "" if _answers(host, "127.0.0.1") else "It must answer on this PC."
	if problem == "" and not addresses.is_empty() and _answers(host, addresses[0]):
		problem = "It answered on the network."
	host.close()
	return problem


func _answers(host: ENetMultiplayerPeer, address: String) -> bool:
	var guest := ENetMultiplayerPeer.new()
	if guest.create_client(address, host.host.get_local_port()) != OK:
		return false
	for i: int in 100:
		host.poll()
		guest.poll()
		if guest.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTING:
			break
		OS.delay_msec(5)
	var answered: bool = guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	guest.close()
	return answered


func test_ordinary_hosting_and_joining_are_left_alone() -> String:
	if TwoScreens.is_on() or TwoScreens.second or Pads.active or TwoScreens.at_title():
		return "It must be off unless it is asked for."
	if not Pads.passes(_button(7)) or not Pads.passes(_key()):
		return "Off, nothing is held back."
	var panel := CoopUI.new()
	_tree().root.add_child(panel)
	panel._refresh()
	var problem: String = "" if not panel._swap.visible and panel._about.text.contains(CoopUI.JOIN_BUTTON) else "The co-op panel must be as it was."
	TwoScreens.step = TwoScreensScript.Step.TOGETHER
	panel._refresh()
	if problem == "" and (not panel._swap.visible or panel._about.text != TwoScreensScript.ABOUT_FIRST):
		problem = "Together, it must offer the swap and show no address."
	TwoScreens.step = TwoScreensScript.Step.OFF
	panel.free()
	return problem


func test_the_players_words_are_finished() -> String:
	for words: Variant in TwoScreensScript.get_script_constant_map().values():
		if words is String and ("PLACEHOLDER" in words or "—" in words):
			return words
	return ""
