extends RefCounted

const Notes: GDScript = preload("res://scripts/autoload/PlaytestNotes.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")


func test_format_note() -> String:
	var info: Dictionary = {
		"time": "14:03:27", "clock": "Day 3, 09:40", "where": "farm (x 12.3, y 0.0, z -4.5)",
		"look": "cute", "build": "abc123",
	}
	var expected: String = "## 14:03:27 - Day 3, 09:40\n- Where: farm (x 12.3, y 0.0, z -4.5)\n- Look: cute\n- Build: abc123\n"
	if Notes.format_note(info, "first\r\nsecond") != expected + "> first\n> second\n\n":
		return "Incorrect context, quoting or unexpected screenshot"
	info.shot = "shots/note.png"
	if Notes.format_note(info, "test") != expected + "- Screenshot: shots/note.png\n> test\n\n":
		return "Missing screenshot"
	return ""


func test_notes_path() -> String:
	var date: Dictionary = {"year": 2026, "month": 2, "day": 9}
	return "" if Notes.notes_path_for(date) == "user://playtest_notes/notes_2026-02-09.md" else "Wrong daily path"


func test_append() -> String:
	var notes: Notes = Notes.new()
	var folder: String = "user://playtest_notes_test_%d" % Time.get_ticks_usec()
	notes.base_dir = folder
	var empty: bool = notes.save_note("") == "" and notes.save_note(" \t\n") == "" and not DirAccess.dir_exists_absolute(folder)
	var first: String = notes.save_note("one")
	var second: String = notes.save_note("two")
	notes.free()
	var content: String = FileAccess.get_file_as_string(first) if first != "" else ""
	for path: String in [first, second]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	if not empty or first.is_empty() or second != first:
		return "Empty note saved or append failed"
	var header: String = "# Out of Spec playtest notes - " + first.get_file().get_basename().trim_prefix("notes_") + "\n\n"
	if not content.begins_with(header) or content.count(header) != 1 or content.count("## ") != 2:
		return "Expected one daily header and two notes"
	return "" if content.contains("> one\n\n## ") and content.ends_with("> two\n\n") else "Wrong note order"


## The look is written as it always was, in its place between the spot and the build.
func test_a_saved_note_names_the_look() -> String:
	var notes: Notes = Notes.new()
	var folder: String = "user://playtest_notes_look_%d" % Time.get_ticks_usec()
	notes.base_dir = folder
	var look: Variant = notes.gather_context().get("look")
	var path: String = notes.save_note("one")
	notes.free()
	var facts: Array[String] = []
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("- "):
			facts.append(line)
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	if look != "cute":
		return "The note's look is %s" % look
	if facts.size() != 3 or not facts[0].begins_with("- Where: ") or facts[1] != "- Look: cute" or not facts[2].begins_with("- Build: "):
		return "The saved note says %s" % [facts]
	return ""


func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.pressed = true
	return key


func test_typing_blocks_debug_keys() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var notes := tree.root.get_node("PlaytestNotes") as Notes
	var clock: Node = tree.root.get_node("GameClock")
	var before: String = clock.call("format_now")
	var toggle: InputEventKey = _key(KEY_F11)
	var problem: String = ""
	if not toggle.is_action_pressed("playtest_note"):
		problem = "F11 action missing"
	else:
		notes._input(toggle)
		var skip: InputEventKey = _key(KEY_F9)
		notes._input(skip)
		tree.root.get_node("GameState").call("_unhandled_input", skip)
		var blocked: bool = notes.blocks_game_input() and clock.call("format_now") == before
		notes._input(_key(KEY_ESCAPE))
		var closed: bool = not notes.is_open()
		notes._input(toggle)
		notes._input(toggle)
		if not blocked or not closed or notes.is_open():
			problem = "F11 toggle, Esc or F9 guard failed"
	if notes.is_open():
		notes._input(_key(KEY_ESCAPE))
	# The autoload stays blocked through its closing frame; free the suites that follow.
	notes._closing = false
	if problem != "":
		return problem
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Unexpected protocol"


func test_focused_field_receives_text() -> String:
	# Keep GUI focus and input routing independent of other suites' root controls.
	var tree := Engine.get_main_loop() as SceneTree
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	tree.root.add_child(viewport)
	var notes: Notes = Notes.new()
	viewport.add_child(notes)
	viewport.push_input(_key(KEY_F11))
	var letter: InputEventKey = _key(KEY_W)
	letter.keycode = KEY_W
	letter.unicode = 119
	viewport.push_input(letter)
	var typed: bool = notes.is_typing() and notes._field.text == "w"
	viewport.push_input(_key(KEY_ESCAPE))
	var closed: bool = not notes.is_open()
	viewport.free()
	return "" if typed and closed else "Focused field did not receive the movement key or Esc"


## Counts the events that reach _unhandled_input, where the game's handlers live.
class Probe extends Node:
	var seen: int = 0

	func _unhandled_input(_event: InputEvent) -> void:
		seen += 1


func _open_in_viewport() -> Array:
	var tree := Engine.get_main_loop() as SceneTree
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	tree.root.add_child(viewport)
	var probe := Probe.new()
	viewport.add_child(probe)
	var notes: Notes = Notes.new()
	viewport.add_child(notes)
	return [viewport, notes, probe]


func test_f11_reaches_notes_over_input_panels() -> String:
	var keyboard := PadKeyboard.new()
	var kite := preload("res://scripts/ui/kite_ui.gd").new()
	var view := preload("res://scripts/world/kite_view.gd").new()
	kite.view = view
	var dial := DailyDialUI.new()
	dial.dial = DailyDials.row("camp_glass")
	var lamp := preload("res://scripts/ui/lamp_repair.gd").new()
	var missed: PackedStringArray = []
	var cards := preload("res://scripts/ui/phone_cards.gd").new()
	for panel: Node in [keyboard, kite, PingUI.new(), BarrelUI.new(), dial, lamp, DialUI.new(), DuelUI.new(),
			cards, MessagesUI.new(), KeyBindingsUI.new()]:
		var opened: Array = _open_in_viewport()
		var viewport := opened[0] as SubViewport
		var notes := opened[1] as Notes
		# The barrel panel closes on entry without a finished well.
		var well: Dictionary = GameState.well_state
		if panel is BarrelUI:
			GameState.well_state = {"stage": "done"}
		viewport.add_child(panel)
		GameState.well_state = well
		if panel is PadKeyboard:
			keyboard.open("Ada")
		elif panel is KeyBindingsUI:
			panel._first_button().pressed.emit()
		viewport.push_input(_key(KEY_F11))
		if not notes.is_open():
			missed.append(panel.get_script().resource_path)
		else:
			notes._close(false)
		viewport.free()
	view.rack.free()
	view.ribbon.free()
	view.free()
	return "" if missed.is_empty() else "F11 was taken by " + ", ".join(missed)


func test_arrows_in_notes_do_not_scroll_reports() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var missed: PackedStringArray = []
	for page: Node in [AuditReportUI.new(), ReliabilityUI.new()]:
		root.add_child(page)
		root.push_input(_key(KEY_F11))
		Input.action_press(&"ui_down")
		page._process(1.0)
		Input.action_release(&"ui_down")
		if not PlaytestNotes.is_open() or page._held_s != 0.0:
			missed.append(page.get_script().resource_path)
		if PlaytestNotes.is_open():
			PlaytestNotes._close(false)
			PlaytestNotes._closing = false
		page.free()
	return "" if missed.is_empty() else "F11 or a note arrow went to " + ", ".join(missed)


func test_shortcut_swallows_game_key() -> String:
	var parts: Array = _open_in_viewport()
	var viewport := parts[0] as SubViewport
	var notes := parts[1] as Notes
	var probe := parts[2] as Probe
	notes._open()
	var fresh: bool = not viewport.is_input_handled()
	notes._shortcut_input(_key(KEY_F9))
	var swallowed: bool = viewport.is_input_handled()
	viewport.push_input(_key(KEY_F9))
	var unseen: bool = probe.seen == 0
	notes._close(false)
	notes._closing = false  # As on the next frame.
	viewport.push_input(_key(KEY_F9))
	var passes_when_closed: bool = probe.seen == 1
	viewport.free()
	return "" if fresh and swallowed and unseen and passes_when_closed else "Game key reached _unhandled_input while typing"


func test_joypad_swallowed_while_typing() -> String:
	var parts: Array = _open_in_viewport()
	var viewport := parts[0] as SubViewport
	var notes := parts[1] as Notes
	var probe := parts[2] as Probe
	viewport.push_input(_key(KEY_F11))
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_START
	button.pressed = true
	viewport.push_input(button)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_Y
	stick.axis_value = 1.0
	viewport.push_input(stick)
	var unseen: bool = notes.is_open() and probe.seen == 0
	viewport.push_input(_key(KEY_ESCAPE))
	viewport.free()
	return "" if unseen else "Joypad event reached the game while typing"


func test_typing_holds_through_closing_frame() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var parts: Array = _open_in_viewport()
	var viewport := parts[0] as SubViewport
	var notes := parts[1] as Notes
	viewport.push_input(_key(KEY_F11))
	viewport.push_input(_key(KEY_ESCAPE))
	var held: bool = not notes.is_open() and notes.is_typing() and notes.blocks_game_input()
	# The block is cleared by the notes' own _process, which must run after game nodes'.
	var still_held: bool = notes.is_typing() and notes.process_priority >= 1000
	await tree.process_frame
	await tree.process_frame
	var released: bool = not notes.is_typing()
	viewport.free()
	if not held:
		return "Closing Esc frame was not blocked"
	if not still_held:
		return "Notes _process does not run after game nodes"
	return "" if released else "Still blocked a frame after closing"


func test_focus_restored_after_close() -> String:
	var parts: Array = _open_in_viewport()
	var viewport := parts[0] as SubViewport
	var notes := parts[1] as Notes
	var button := Button.new()
	viewport.add_child(button)
	button.grab_focus()
	var mode: Input.MouseMode = Input.mouse_mode
	viewport.push_input(_key(KEY_F11))
	var moved: bool = notes._field.has_focus()
	viewport.push_input(_key(KEY_ESCAPE))
	var restored: bool = button.has_focus() and Input.mouse_mode == mode
	viewport.free()
	return "" if moved and restored else "Focus or mouse mode not restored after close"


func test_build_git_only_off_template() -> String:
	return "" if Notes._asks_git(false) and not Notes._asks_git(true) else "Git fallback must run only off an exported template"
