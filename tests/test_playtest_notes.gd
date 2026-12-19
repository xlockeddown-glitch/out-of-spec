extends RefCounted

const Notes: GDScript = preload("res://scripts/autoload/PlaytestNotes.gd")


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
		var closed: bool = not notes.blocks_game_input()
		notes._input(toggle)
		notes._input(toggle)
		if not blocked or not closed or notes.blocks_game_input():
			problem = "F11 toggle, Esc or F9 guard failed"
	if notes.blocks_game_input():
		notes._input(_key(KEY_ESCAPE))
	if problem != "":
		return problem
	return "" if CoopSession.PROTOCOL == 129 else "Unexpected protocol"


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
	var closed: bool = not notes.is_typing()
	viewport.free()
	return "" if typed and closed else "Focused field did not receive the movement key or Esc"
