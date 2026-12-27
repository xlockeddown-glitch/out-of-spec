extends Node
## Local only. Keep the simulation running even while editing a note.

const TOAST_AT := Vector2(24, 18)
const TOAST_GAP: float = 16.0

var base_dir: String = "user://playtest_notes"
var _box: PanelContainer
var _field: LineEdit
var _toast: Label
var _fade: Tween
var _mouse_mode: Input.MouseMode
var _previous_focus: Control
var _shot: Image
var _printed: bool = false
## Untyped: a piece may be freed while the message shows.
var _pieces: Array = []
var _pieces_of: int = -1
## Set when the box closes; cleared by this autoload's own _process, which runs after
## every other node's (high process_priority), so the closing Esc or Enter stays blocked
## through that whole iteration: input flush, physics steps and every _process.
var _closing: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000


func _process(_delta: float) -> void:
	_closing = false
	if _toast.visible:
		# Scenes place their prompts after the camera moves.
		_place_toast.call_deferred()


## The saved message starts at the top left and drops below whatever the scene shows there.
func _place_toast() -> void:
	_toast.reset_size()
	var at: Vector2 = TOAST_AT
	var floor_y: float = get_viewport().get_visible_rect().end.y - TOAST_GAP
	var boxes: Array[Rect2] = []
	for piece: Variant in _hud_pieces():
		if is_instance_valid(piece) and (piece as Control).is_visible_in_tree() and not (piece is Label and piece.text == ""):
			boxes.append((piece as Control).get_global_rect().grow(TOAST_GAP))
	boxes.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	for box: Rect2 in boxes:
		# A piece with no room below it, such as an open screen, cannot be cleared.
		if box.intersects(Rect2(at, _toast.size)) and box.end.y + _toast.size.y <= floor_y:
			at.y = box.end.y
	_toast.position = at


## What the scene draws on its own HUD layers. Listed once for each message, or when the scene changes under it.
func _hud_pieces() -> Array:
	var scene: Node = get_tree().current_scene
	var id: int = scene.get_instance_id() if scene != null else 0
	if id != _pieces_of:
		_pieces_of = id
		_pieces.clear()
		if scene != null:
			for layer: Node in scene.get_children():
				if layer is CanvasLayer:
					_list_pieces(layer)
	return _pieces


## A control as big as the screen only holds others, so its children count instead.
func _list_pieces(holder: Node) -> void:
	var view: Rect2 = get_viewport().get_visible_rect()
	for child: Node in holder.get_children():
		var control := child as Control
		if control == null:
			continue
		if control.get_global_rect().encloses(view):
			_list_pieces(control)
		else:
			_pieces.append(control)


func _ready() -> void:
	set_process_shortcut_input(true)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_box = PanelContainer.new()
	_box.theme = ScopeTheme.theme()
	_box.theme_type_variation = ScopeTheme.SHELL
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(_box)
	_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_left = -380.0
	_box.offset_right = 380.0
	_box.offset_top = -176.0
	_box.offset_bottom = -20.0
	_box.hide()
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_box.add_child(column)
	column.add_child(ScopeTheme.label("Playtest note - Enter saves, Esc cancels", ScopeTheme.CARD_INK, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	column.add_child(row)
	_field = LineEdit.new()
	_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field.custom_minimum_size = Vector2(0, 40)
	row.add_child(_field)
	var folder: Button = ScopeTheme.button("Open folder", 16)
	folder.focus_mode = Control.FOCUS_NONE
	folder.pressed.connect(open_notes_folder)
	row.add_child(folder)
	var field_path: NodePath = _field.get_path()
	_field.focus_next = field_path
	_field.focus_previous = field_path
	_field.focus_neighbor_left = field_path
	_field.focus_neighbor_right = field_path
	_field.focus_neighbor_top = field_path
	_field.focus_neighbor_bottom = field_path
	_toast = Label.new()
	layer.add_child(_toast)
	_toast.position = TOAST_AT
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_color_override(&"font_color", ScopeTheme.INK)
	_toast.add_theme_color_override(&"font_outline_color", ScopeTheme.SHADOW)
	_toast.add_theme_constant_override(&"outline_size", 6)
	_toast.add_theme_font_size_override(&"font_size", 18)
	_toast.hide()


## True while the box is open and through the end of the iteration it closed in, so a
## polled is_action_just_pressed for the closing Esc or Enter does not reach the game.
func is_typing() -> bool:
	return is_open() or _closing


func is_open() -> bool:
	return _box != null and _box.visible


func blocks_game_input() -> bool:
	return is_typing()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null:
		# Pad buttons, sticks and synthetic actions never reach the game while typing.
		if is_typing() and (event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
			get_viewport().set_input_as_handled()
		return
	var toggle: bool = key.physical_keycode == KEY_F11
	if not is_open():
		if toggle and key.pressed and not key.echo:
			get_viewport().set_input_as_handled()
			_open()
		return
	var code: Key = key.physical_keycode if key.physical_keycode else key.keycode
	var submit: bool = code == KEY_ENTER or code == KEY_KP_ENTER
	if toggle or submit or code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if key.pressed and not key.echo:
			_close(submit)
	elif not _field.has_focus() or not _field.is_editing():
		_field.grab_focus()
		_field.edit()


# Let the focused editor process text first, then swallow leftover game keys.
func _shortcut_input(event: InputEvent) -> void:
	if is_typing() and event is InputEventKey:
		get_viewport().set_input_as_handled()


func _open() -> void:
	if DisplayServer.get_name() != "headless":
		var texture: ViewportTexture = get_viewport().get_texture()
		if texture != null:
			_shot = texture.get_image()
	_previous_focus = get_viewport().gui_get_focus_owner()
	_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_toast.hide()
	_box.show()
	_field.grab_focus()
	_field.edit()


## For a screen that ends under the open note: where focus goes when the note closes.
func return_focus_to(control: Control) -> void:
	_previous_focus = control


func _close(submit: bool) -> void:
	_box.hide()
	_closing = true
	Input.mouse_mode = _mouse_mode
	if is_instance_valid(_previous_focus) and _previous_focus.is_inside_tree() and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
	_previous_focus = null
	if submit and not _field.text.strip_edges().is_empty():
		var path: String = save_note(_field.text)
		_toast.text = "Note NOT saved" if path.is_empty() else "Note saved - " + path.get_file()
		if _fade != null:
			_fade.kill()
		_toast.modulate = Color.WHITE
		_toast.show()
		_pieces_of = -1
		_place_toast()
		_fade = create_tween()
		_fade.tween_interval(2.1)
		_fade.tween_property(_toast, "modulate:a", 0.0, 0.4)
		_fade.tween_callback(_toast.hide)
	_field.clear()
	_shot = null


func open_notes_folder() -> void:
	if _ensure_dir(base_dir):
		OS.shell_open(ProjectSettings.globalize_path(base_dir))


static func _ensure_dir(path: String) -> bool:
	if DirAccess.dir_exists_absolute(path):
		return true
	return DirAccess.make_dir_recursive_absolute(path) == OK


static func _date_string(date: Dictionary) -> String:
	return "%04d-%02d-%02d" % [date.year, date.month, date.day]


static func notes_path_for(date: Dictionary, folder: String = "user://playtest_notes") -> String:
	return folder.path_join("notes_%s.md" % _date_string(date))


static func format_note(info: Dictionary, text: String) -> String:
	var block: String = "## %s - %s\n- Where: %s\n- Look: %s\n- Build: %s\n" % [
		info.time, info.clock, info.where, info.look, info.build]
	if not str(info.get("shot", "")).is_empty():
		block += "- Screenshot: %s\n" % info.shot
	var lines: String = text.replace("\r\n", "\n").replace("\r", "\n")
	return block + "> " + lines.replace("\n", "\n> ") + "\n\n"


func save_note(text: String) -> String:
	var body: String = text.strip_edges()
	if body.is_empty() or not _ensure_dir(base_dir):
		return ""
	var info: Dictionary = gather_context()
	var path: String = notes_path_for(info.date, base_dir)
	var mode: FileAccess.ModeFlags = FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	var file: FileAccess = FileAccess.open(path, mode)
	if file == null:
		return ""
	file.seek_end()
	var header: String = ""
	if file.get_position() == 0:
		header = "# Out of Spec playtest notes - %s\n\n" % _date_string(info.date)
	if _shot != null and not _shot.is_empty():
		info.shot = _save_shot(info.date)
	file.store_string(header + format_note(info, body))
	if file.get_error() != OK:
		return ""
	file.flush()
	if file.get_error() != OK:
		return ""
	if not _printed:
		print("Playtest notes: ", ProjectSettings.globalize_path(base_dir))
		_printed = true
	return path


func _save_shot(date: Dictionary) -> String:
	if not _ensure_dir(base_dir.path_join("shots")):
		return ""
	var stem: String = "shots/note_%04d%02d%02d_%02d%02d%02d" % [
		date.year, date.month, date.day, date.hour, date.minute, date.second]
	var relative: String = stem + ".png"
	var index: int = 1
	while FileAccess.file_exists(base_dir.path_join(relative)):
		relative = "%s_%d.png" % [stem, index]
		index += 1
	return relative if _shot.save_png(base_dir.path_join(relative)) == OK else ""


func gather_context() -> Dictionary:
	var date: Dictionary = Time.get_datetime_dict_from_system()
	var clock: Node = get_node_or_null("/root/GameClock") if is_inside_tree() else null
	var game_time: String = "unknown"
	if clock != null and clock.has_method("format_now"):
		game_time = str(clock.call("format_now")).replace("DAY ", "Day ").replace("  ", ", ")
	return {
		"date": date, "time": "%02d:%02d:%02d" % [date.hour, date.minute, date.second],
		"clock": game_time, "where": _location(), "look": "cute", "build": _build(),
	}


func _location() -> String:
	if not is_inside_tree():
		return "unknown"
	var scene: Node = get_tree().current_scene
	var place: String = "unknown"
	var body: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	if scene != null:
		place = scene.scene_file_path.get_file().get_basename()
		if place.is_empty():
			place = scene.name
		if body == null:
			body = scene.find_child("Walker", true, false) as Node3D
		var state: Node = get_node_or_null("/root/GameState")
		if state != null:
			var zone: String = str(state.get("rover_zone"))
			if SceneSwitcher.is_zone_scene(scene.scene_file_path) and not zone.is_empty() and zone != place:
				place += " / " + zone
			if body == null and scene.has_method("rover_node_for"):
				body = scene.call("rover_node_for", state.get("local_player_id")) as Node3D
	if body == null:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera is IsoCamera and is_instance_valid(camera.target):
			body = camera.target
		else:
			body = camera
	if body != null and body.is_inside_tree():
		var pos: Vector3 = body.global_position
		place += " (%s %.1f, %s %.1f, %s %.1f)" % ["x", pos.x, "y", pos.y, "z", pos.z]
	return place


static func _build() -> String:
	const STAMP: String = "res://build_commit.txt"
	if FileAccess.file_exists(STAMP):
		var file: FileAccess = FileAccess.open(STAMP, FileAccess.READ)
		if file != null:
			var stamped: String = file.get_line().strip_edges()
			if not stamped.is_empty():
				return stamped
	# F5 and `godot --path` runs lack the "editor" feature; only exports have "template".
	if _asks_git(OS.has_feature("template")):
		var output: Array = []
		var args: PackedStringArray = ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short", "HEAD"]
		if OS.execute("git", args, output) == 0 and not output.is_empty():
			var commit: String = str(output[0]).strip_edges()
			if not commit.is_empty():
				return commit
	return "unknown"


## Ask git for the commit only from a source run, never from an exported template.
static func _asks_git(exported: bool) -> bool:
	return not exported
