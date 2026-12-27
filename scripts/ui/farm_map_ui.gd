class_name FarmMapUI
extends CanvasLayer
## Slice 822: farm map opened from the field phone or actions menu.
## Draws the 240 m farm once from BiomeData and Terrain water (120 x 120, north up),
## then overlays you, your tractor, friends on the farm, and the places from data/farm_map.json.

const GROUP: StringName = &"farm_map_screen"
const DATA_PATH: String = "res://data/farm_map.json"
const TITLE: String = "FARM MAP"
const WIDTH: float = 920.0
const MAP_PX: int = 120
const PICK_RADIUS_PX: float = 18.0
const NOT_HERE: String = "not here now"
const AWAY_NOTE: String = "You are not on the farm."
const WAY_OFF_WHY: String = "Lead me there (Show the way is off in Settings)"
const LEAD_TEXT: String = "Lead me there"
const STOP_TEXT: String = "Stop leading me"
const HINT: String = "%s / %s  Pick    %s / %s  Keys    %s  Close"

const KINDS: Array[String] = ["home", "work", "travel", "water", "people"]
const KIND_LABELS: Dictionary = {
	"home": "Home",
	"work": "Work",
	"travel": "Travel",
	"water": "Water",
	"people": "People",
}

static var _ground_tex: ImageTexture
static var ground_builds: int = 0
static var _map_rows_cache: Array[Dictionary] = []
static var _map_rows_loaded: bool = false

var selected_id: String = ""
var _shell: FieldPanel
var _root: Control
var _canvas: _MapCanvas
var _status_label: Label
var _scroll: ScrollContainer
var _list_box: VBoxContainer
var _lead_button: Button
var _stop_button: Button
var _close_button: Button
var _rows: Array[Dictionary] = []
var _row_buttons: Array[Button] = []
var _blocked_before: bool = false
var _focus_before: Control
var _closing: bool = false
var _stick_held: bool = false
var _stick_h_held: bool = false
var _refresh_wait: float = 0.0


## Opens the map once from `from` (phone or actions menu).
static func open_for(from: Node) -> FarmMapUI:
	var tree: SceneTree = from.get_tree() if from != null else null
	if tree == null or QuestsUI.other_panel_open(tree):
		return null
	var existing: Node = tree.get_first_node_in_group(GROUP)
	if existing is FarmMapUI:
		return existing as FarmMapUI
	var ui := FarmMapUI.new()
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	host.add_child(ui)
	return ui


## Reads data/farm_map.json once.
static func map_entries() -> Array[Dictionary]:
	if not _map_rows_loaded:
		_map_rows_loaded = true
		_map_rows_cache = []
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if raw is Dictionary:
			for row: Variant in (raw as Dictionary).get("places", []):
				if row is Dictionary:
					_map_rows_cache.append(row as Dictionary)
	return _map_rows_cache


## World (x, z) -> pixel point inside `rect`. North (-z) is up, east (+x) is right.
static func world_to_map(at: Vector2, rect: Rect2) -> Vector2:
	var u: float = (at.x + float(Terrain.HALF_M)) / float(Terrain.SIZE_M)
	var v: float = (at.y + float(Terrain.HALF_M)) / float(Terrain.SIZE_M)
	return rect.position + Vector2(u * rect.size.x, v * rect.size.y)


## Pixel point inside `rect` -> world (x, z). Exact inverse of world_to_map.
static func map_to_world(px: Vector2, rect: Rect2) -> Vector2:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Vector2.ZERO
	var u: float = (px.x - rect.position.x) / rect.size.x
	var v: float = (px.y - rect.position.y) / rect.size.y
	return Vector2(u * float(Terrain.SIZE_M) - float(Terrain.HALF_M), v * float(Terrain.SIZE_M) - float(Terrain.HALF_M))


## Builds and caches the 120 x 120 coloured biome + water ground image once.
static func ground_texture() -> ImageTexture:
	if _ground_tex != null:
		return _ground_tex
	ground_builds += 1
	var img := Image.create(MAP_PX, MAP_PX, false, Image.FORMAT_RGBA8)
	var step: float = float(Terrain.SIZE_M) / float(MAP_PX)
	var water_base: Color = ScopeTheme.SKILL_GROUPS["Lab"]
	for y: int in MAP_PX:
		var wz: float = (float(y) + 0.5) * step - float(Terrain.HALF_M)
		for x: int in MAP_PX:
			var wx: float = (float(x) + 0.5) * step - float(Terrain.HALF_M)
			var at := Vector2(wx, wz)
			var depth: float = Terrain.water_depth_m(at, true)
			var pixel: Color
			if depth > 0.0:
				pixel = water_base.darkened(clampf(0.12 + depth * 0.14, 0.12, 0.48))
			else:
				var biome: StringName = BiomeData.biome_at(at)
				pixel = BiomeData.ground_tint(biome).lerp(BiomeData.tint(biome), 0.35)
			img.set_pixel(x, y, pixel)
	_ground_tex = ImageTexture.create_from_image(img)
	return _ground_tex


## True when this player is on the farm (not in tunnels, moons, or dome).
static func is_on_farm() -> bool:
	return GameState.place_of(GameState.local_player_id) == ZonePresence.FARM


## This player's position and map facing unit vector when on the farm, or {} when away.
static func local_player_pose() -> Dictionary:
	if not is_on_farm():
		return {}
	var own: String = GameState.local_player_id
	if CoopWalkers.is_riding(own):
		var rid: String = CoopWalkers.riding_rover(own)
		if rid != "" and not GameState.rover_is_away(rid):
			var xf: Variant = GameState._rover_transform_now(rid)
			if xf is Transform3D:
				return _pose_from_transform(xf as Transform3D)
	if CoopWalkers.is_out_on_farm(own):
		var pose: Array = CoopWalkers.pose_of(own)
		if pose.size() >= 4:
			var yaw: float = float(pose[3])
			return {"at": Vector2(float(pose[0]), float(pose[2])), "facing": Vector2(-sin(yaw), -cos(yaw)).normalized()}
	var own_rid: String = GameState.rover_for(own)
	if own_rid != "" and not GameState.rover_is_away(own_rid):
		var xf: Variant = GameState._rover_transform_now(own_rid)
		if xf is Transform3D:
			return _pose_from_transform(xf as Transform3D)
	return {}


static func _pose_from_transform(xf: Transform3D) -> Dictionary:
	var fwd: Vector3 = -xf.basis.z
	var flat := Vector2(fwd.x, fwd.z)
	return {"at": Vector2(xf.origin.x, xf.origin.z), "facing": flat.normalized() if not flat.is_zero_approx() else Vector2.UP}


## This player's tractor/rover spot on the farm, or Vector2.INF when away.
static func own_tractor_at() -> Vector2:
	var rid: String = GameState.rover_for(GameState.local_player_id)
	if rid == "" or GameState.rover_is_away(rid):
		return Vector2.INF
	var spot: Variant = GameState._rover_pose_now(rid)
	if spot is Vector3:
		return Vector2((spot as Vector3).x, (spot as Vector3).z)
	return Vector2.INF


## Friends currently on the farm (on foot, driving, or riding) with their display names.
## Never includes anyone away from the farm (tunnels, moons, dome).
static func friends_on_farm() -> Array[Dictionary]:
	var ids: Array[String] = []
	for pid: String in CoopSession.players:
		if pid != GameState.local_player_id and not ids.has(pid):
			ids.append(pid)
	for pid: Variant in CoopWalkers.out.keys():
		var text: String = str(pid)
		if text != GameState.local_player_id and not ids.has(text):
			ids.append(text)
	var out: Array[Dictionary] = []
	for pid: String in ids:
		if GameState.place_of(pid) != ZonePresence.FARM:
			continue
		var at: Vector2 = _friend_at(pid)
		if at.is_finite():
			out.append({"id": pid, "name": CoopUI.player_name(pid, GameState), "at": at})
	return out


static func _friend_at(pid: String) -> Vector2:
	if CoopWalkers.is_riding(pid):
		var rid: String = CoopWalkers.riding_rover(pid)
		if rid != "" and not GameState.rover_is_away(rid):
			var spot: Variant = GameState._rover_pose_now(rid)
			if spot is Vector3:
				return Vector2((spot as Vector3).x, (spot as Vector3).z)
	if CoopWalkers.is_out_on_farm(pid):
		var pose: Array = CoopWalkers.pose_of(pid)
		if pose.size() >= 3:
			return Vector2(float(pose[0]), float(pose[2]))
	var own_rid: String = GameState.rover_for(pid)
	if own_rid != "" and not GameState.rover_is_away(own_rid):
		var spot: Variant = GameState._rover_pose_now(own_rid)
		if spot is Vector3:
			return Vector2((spot as Vector3).x, (spot as Vector3).z)
	return Vector2.INF


## Resolved map rows from data/farm_map.json. Absent non-people are hidden; absent people stay listed as unpickable.
static func resolved_places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in map_entries():
		var id: String = str(entry.get("id", ""))
		var kind: String = str(entry.get("kind", "work"))
		var where: Dictionary = QuestGuide.where_is(id)
		if where.is_empty():
			continue
		var present: bool = where.has("at") and (where["at"] as Vector2).is_finite()
		if not present and kind != "people":
			continue
		out.append({
			"id": id,
			"kind": kind,
			"name": str(where.get("name", id)),
			"at": where["at"] if present else Vector2.INF,
			"within_m": float(where.get("within_m", QuestGuide.WITHIN_M)),
			"present": present,
		})
	return out


static func kind_color(kind: String) -> Color:
	match kind:
		"home":
			return ScopeTheme.TEAL
		"work":
			return ScopeTheme.AMBER
		"travel":
			return ScopeTheme.SKILL_GROUPS["Craft"]
		"water":
			return ScopeTheme.SKILL_GROUPS["Lab"]
		"people":
			return ScopeTheme.SKILL_GROUPS["Social"]
	return ScopeTheme.INK


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(GROUP)
	_blocked_before = RoverController.input_blocked
	_focus_before = get_viewport().gui_get_focus_owner()
	RoverController.input_blocked = true
	for pad: int in Pads.connected():
		if absf(Pads.axis_value(pad, JOY_AXIS_LEFT_Y)) > DialUI.STICK_REST:
			_stick_held = true
		if absf(Pads.axis_value(pad, JOY_AXIS_LEFT_X)) > DialUI.STICK_REST:
			_stick_h_held = true
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_root)
	_shell = FieldPanel.build(_root, TITLE, WIDTH, true)
	var columns: HBoxContainer = FieldPanel.side_by_side(_shell.body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 6)
	columns.add_child(left)
	_canvas = _MapCanvas.new(self)
	left.add_child(_canvas)
	left.add_child(_make_legend())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 6)
	columns.add_child(right)
	_status_label = ScopeTheme.label("", ScopeTheme.TEAL, FieldPanel.SMALL)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status_label)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_scroll)
	var room: MarginContainer = FieldPanel.ring_room(_scroll)
	_list_box = FieldPanel.stack(room, 4)
	_lead_button = _shell.key(LEAD_TEXT, _on_lead_pressed)
	FieldPanel.says_why(_lead_button)
	_stop_button = _shell.key(STOP_TEXT, _on_stop_pressed)
	_close_button = _shell.close_key("CLOSE", close)
	_fit()
	_refresh()
	_focus_first()
	GameState.farm_loaded.connect(_on_farm_loaded)
	get_viewport().size_changed.connect(_fit)


func _exit_tree() -> void:
	var pause: Node = get_tree().get_first_node_in_group(&"pause_menu") if is_inside_tree() else null
	if pause != null and pause.visible:
		RoverController.input_blocked = CoopSession.players.size() <= 1
	elif not _closing:
		RoverController.input_blocked = _blocked_before
	else:
		RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func _on_farm_loaded() -> void:
	selected_id = ""
	_refresh()


func _make_legend() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 10)
	for kind: String in KINDS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override(&"separation", 4)
		var icon := _LegendIcon.new(kind)
		item.add_child(icon)
		item.add_child(ScopeTheme.label(str(KIND_LABELS[kind]), ScopeTheme.INK_MUTED, 15))
		bar.add_child(item)
	return bar


func _fit() -> void:
	if not is_inside_tree() or _shell == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var panel_w: float = minf(WIDTH, vp.x - 40.0)
	_shell.panel.custom_minimum_size.x = panel_w
	var scale_f: float = GameSettings.text_size()
	var map_side: float = clampf(vp.y - 250.0 * scale_f, 260.0, 420.0)
	_canvas.custom_minimum_size = Vector2(map_side, map_side)
	_scroll.custom_minimum_size = Vector2(280.0, map_side - 36.0)


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_rows = resolved_places()
	var valid_ids: Array[String] = []
	for row: Dictionary in _rows:
		if row["present"]:
			valid_ids.append(str(row["id"]))
	if selected_id != "" and not valid_ids.has(selected_id):
		selected_id = ""
	if selected_id == "" and not valid_ids.is_empty():
		selected_id = valid_ids[0]
	_rebuild_list()
	_refresh_controls()
	_canvas.queue_redraw()


func _rebuild_list() -> void:
	var focused_id: String = ""
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	if focus_owner is Button and focus_owner.has_meta(&"place_id"):
		focused_id = str(focus_owner.get_meta(&"place_id"))
	for child: Node in _list_box.get_children():
		_list_box.remove_child(child)
		child.queue_free()
	_row_buttons.clear()
	for row: Dictionary in _rows:
		var id: String = str(row["id"])
		var present: bool = bool(row["present"])
		var label_text: String = str(row["name"]) if present else "%s - %s" % [str(row["name"]), NOT_HERE]
		var btn: Button = FieldPanel.row_key(label_text, 34.0)
		btn.set_meta(&"place_id", id)
		btn.disabled = not present
		if not present:
			FieldPanel.says_why(btn)
			btn.focus_mode = Control.FOCUS_NONE
		else:
			btn.pressed.connect(_on_row_pressed.bind(id))
			btn.focus_entered.connect(_on_row_focused.bind(id))
		_list_box.add_child(btn)
		_row_buttons.append(btn)
		if focused_id != "" and focused_id == id and not btn.disabled:
			btn.grab_focus()


func _focus_first() -> void:
	for btn: Button in _row_buttons:
		if not btn.disabled:
			btn.grab_focus()
			return
	_close_button.grab_focus()


func _on_row_focused(id: String) -> void:
	if selected_id != id:
		selected_id = id
		_refresh_controls()
		_canvas.queue_redraw()


func _on_row_pressed(id: String) -> void:
	selected_id = id
	_refresh_controls()
	_canvas.queue_redraw()
	if not _lead_button.disabled:
		_lead_button.grab_focus()


func select_place(id: String) -> void:
	for i: int in _rows.size():
		if str(_rows[i]["id"]) == id and bool(_rows[i]["present"]):
			selected_id = id
			_refresh_controls()
			_canvas.queue_redraw()
			if i < _row_buttons.size() and not _row_buttons[i].disabled:
				_scroll.ensure_control_visible(_row_buttons[i])
			return


func _selected_row() -> Dictionary:
	for row: Dictionary in _rows:
		if str(row["id"]) == selected_id:
			return row
	return {}


func _refresh_controls() -> void:
	var on_farm: bool = is_on_farm()
	var picked: Dictionary = _selected_row()
	var can_pick: bool = not picked.is_empty() and bool(picked.get("present", false))
	var show_way: bool = GameSettings.show_the_way()
	for btn: Button in _row_buttons:
		var is_sel: bool = str(btn.get_meta(&"place_id")) == selected_id
		FieldPanel.set_primary(btn, is_sel and not btn.disabled)
	if not on_farm:
		_status_label.text = AWAY_NOTE
		_status_label.add_theme_color_override(&"font_color", ScopeTheme.AMBER)
		_lead_button.text = LEAD_TEXT
		_lead_button.disabled = true
	elif not show_way:
		_status_label.text = str(picked.get("name", "")) if can_pick else ""
		_status_label.add_theme_color_override(&"font_color", ScopeTheme.INK)
		_lead_button.text = WAY_OFF_WHY
		_lead_button.disabled = true
	else:
		var pose: Dictionary = local_player_pose()
		if can_pick and pose.has("at"):
			_status_label.text = PlaceBearing.line(str(picked["name"]), pose["at"], picked["at"])
		else:
			_status_label.text = str(picked.get("name", ""))
		_status_label.add_theme_color_override(&"font_color", ScopeTheme.TEAL)
		_lead_button.text = LEAD_TEXT
		_lead_button.disabled = not can_pick
	FieldPanel.set_primary(_lead_button, not _lead_button.disabled)
	var leading: String = QuestGuide.map_target()
	_stop_button.visible = leading != ""
	_stop_button.disabled = leading == ""


func _on_lead_pressed() -> void:
	var picked: Dictionary = _selected_row()
	if not is_on_farm() or not GameSettings.show_the_way() or picked.is_empty() or not bool(picked.get("present", false)):
		return
	QuestGuide.lead_to(str(picked["id"]))
	close()


func _on_stop_pressed() -> void:
	QuestGuide.stop_leading()
	_refresh_controls()
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	if _closing:
		return
	var text: String = HINT % [Controls.prompt(&"ui_up"), Controls.prompt(&"ui_down"),
		Controls.prompt(&"ui_left"), Controls.prompt(&"ui_right"), Controls.prompt(&"ui_cancel")]
	if _shell.note.text != text:
		_shell.note.text = text
	_refresh_wait -= delta
	if _refresh_wait <= 0.0:
		_refresh_wait = 0.25
		_refresh_controls()
		_canvas.queue_redraw()


func _enabled_rows() -> Array[Button]:
	var out: Array[Button] = []
	for btn: Button in _row_buttons:
		if not btn.disabled:
			out.append(btn)
	return out


func _footer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for btn: Button in [_lead_button, _stop_button, _close_button]:
		if btn.visible and not btn.disabled:
			out.append(btn)
	return out


func _step_rows(by: int) -> void:
	var enabled: Array[Button] = _enabled_rows()
	if enabled.is_empty():
		_close_button.grab_focus()
		return
	var owner: Control = get_viewport().gui_get_focus_owner()
	var at: int = enabled.find(owner as Button)
	var next_i: int = 0 if at < 0 else clampi(at + by, 0, enabled.size() - 1)
	enabled[next_i].grab_focus()
	_scroll.ensure_control_visible(enabled[next_i])


func _step_footer(by: int) -> void:
	var foot: Array[Button] = _footer_buttons()
	if foot.is_empty():
		return
	var owner: Control = get_viewport().gui_get_focus_owner()
	var at: int = foot.find(owner as Button)
	if at < 0:
		foot[0 if by > 0 else foot.size() - 1].grab_focus()
	elif at + by < 0:
		_step_rows(0)
	else:
		foot[clampi(at + by, 0, foot.size() - 1)].grab_focus()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	if PlaytestNotes.is_typing():
		return
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		if motion.axis == JOY_AXIS_LEFT_Y:
			get_viewport().set_input_as_handled()
			if _closing:
				return
			if absf(motion.axis_value) < DialUI.STICK_REST:
				_stick_held = false
			elif not _stick_held and absf(motion.axis_value) >= DialUI.STICK_PUSH:
				_stick_held = true
				_step_rows(1 if motion.axis_value > 0.0 else -1)
			return
		if motion.axis == JOY_AXIS_LEFT_X:
			get_viewport().set_input_as_handled()
			if _closing:
				return
			if absf(motion.axis_value) < DialUI.STICK_REST:
				_stick_h_held = false
			elif not _stick_h_held and absf(motion.axis_value) >= DialUI.STICK_PUSH:
				_stick_h_held = true
				_step_footer(1 if motion.axis_value > 0.0 else -1)
			return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
	elif event.is_action_pressed(&"ui_down"):
		_step_rows(1)
	elif event.is_action_pressed(&"ui_up"):
		_step_rows(-1)
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		_step_footer(1)
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		_step_footer(-1)
	elif event.is_action_pressed(&"ui_accept"):
		var owner: Control = get_viewport().gui_get_focus_owner()
		if owner is Button and not (owner as Button).disabled:
			(owner as Button).pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func close() -> void:
	if not _closing:
		_closing = true
		remove_from_group(GROUP)
		queue_free()


class _LegendIcon extends Control:
	var _kind: String

	func _init(kind: String) -> void:
		_kind = kind
		custom_minimum_size = Vector2(14, 14)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		_MapCanvas.draw_marker(self, size * 0.5, _kind, 5.0, false)


class _MapCanvas extends Control:
	var _ui: FarmMapUI
	var last_label_rects: Array[Rect2] = []

	func _init(ui: FarmMapUI) -> void:
		_ui = ui
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_pick_near(mb.position)
				accept_event()

	func _pick_near(click_px: Vector2) -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var best_id: String = ""
		var best_dist: float = FarmMapUI.PICK_RADIUS_PX
		for row: Dictionary in _ui._rows:
			if not bool(row["present"]):
				continue
			var pos: Vector2 = FarmMapUI.world_to_map(row["at"], rect)
			var d: float = pos.distance_to(click_px)
			if d <= best_dist:
				best_dist = d
				best_id = str(row["id"])
		if best_id != "":
			_ui.select_place(best_id)

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_texture_rect(FarmMapUI.ground_texture(), rect, false)
		draw_rect(rect, ScopeTheme.GLASS_LINE, false, 2.0)
		var font: Font = ScopeTheme.body_font()
		var font_size: int = 13
		_draw_compass(rect, font, font_size)
		var tractor: Vector2 = FarmMapUI.own_tractor_at()
		if tractor.is_finite():
			var tp: Vector2 = FarmMapUI.world_to_map(tractor, rect)
			var box := Rect2(tp - Vector2(5, 4), Vector2(10, 8))
			draw_rect(box, ScopeTheme.GOLD, true)
			draw_rect(box, ScopeTheme.SHADOW, false, 1.5)
		for row: Dictionary in _ui._rows:
			if not bool(row["present"]):
				continue
			var pos: Vector2 = FarmMapUI.world_to_map(row["at"], rect)
			var sel: bool = str(row["id"]) == _ui.selected_id
			draw_marker(self, pos, str(row["kind"]), 6.0 if sel else 4.5, sel)
		var friends: Array[Dictionary] = FarmMapUI.friends_on_farm()
		for friend: Dictionary in friends:
			var fp: Vector2 = FarmMapUI.world_to_map(friend["at"], rect)
			draw_circle(fp, 6.0, ScopeTheme.SKILL_GROUPS["On foot"])
			draw_arc(fp, 6.5, 0.0, TAU, 16, ScopeTheme.ENAMEL_TOP, 2.0)
		var pose: Dictionary = FarmMapUI.local_player_pose()
		if pose.has("at"):
			var me_px: Vector2 = FarmMapUI.world_to_map(pose["at"], rect)
			var facing: Vector2 = pose["facing"]
			draw_set_transform(me_px, facing.angle(), Vector2(10.0, 10.0))
			draw_colored_polygon(QuestGuide.arrow_shape(), ScopeTheme.SHADOW)
			draw_set_transform(me_px, facing.angle(), Vector2(8.0, 8.0))
			draw_colored_polygon(QuestGuide.arrow_shape(), ScopeTheme.TEAL)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_labels(rect, font, font_size, pose, friends)

	func _draw_compass(rect: Rect2, font: Font, font_size: int) -> void:
		var marks: Array = [
			["N", Vector2(rect.size.x * 0.5 - 4.0, 14.0)],
			["S", Vector2(rect.size.x * 0.5 - 4.0, rect.size.y - 6.0)],
			["W", Vector2(6.0, rect.size.y * 0.5 + 4.0)],
			["E", Vector2(rect.size.x - 14.0, rect.size.y * 0.5 + 4.0)],
		]
		for m: Array in marks:
			draw_string(font, m[1] + Vector2(1, 1), m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ScopeTheme.SHADOW)
			draw_string(font, m[1], m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ScopeTheme.ENAMEL_TOP)

	func _draw_labels(rect: Rect2, font: Font, font_size: int, pose: Dictionary, friends: Array[Dictionary]) -> void:
		last_label_rects.clear()
		var ref_at: Vector2 = pose.get("at", Vector2.ZERO)
		var candidates: Array[Dictionary] = []
		for row: Dictionary in _ui._rows:
			if bool(row["present"]) and str(row["id"]) == _ui.selected_id:
				candidates.append({"text": str(row["name"]), "pos": FarmMapUI.world_to_map(row["at"], rect), "color": ScopeTheme.TEAL})
		for friend: Dictionary in friends:
			candidates.append({"text": str(friend["name"]), "pos": FarmMapUI.world_to_map(friend["at"], rect), "color": ScopeTheme.ENAMEL_TOP})
		var others: Array[Dictionary] = []
		for row: Dictionary in _ui._rows:
			if bool(row["present"]) and str(row["id"]) != _ui.selected_id:
				others.append(row)
		others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["at"] as Vector2).distance_squared_to(ref_at) < (b["at"] as Vector2).distance_squared_to(ref_at))
		for row: Dictionary in others:
			candidates.append({"text": str(row["name"]), "pos": FarmMapUI.world_to_map(row["at"], rect), "color": ScopeTheme.INK})
		var inner := Rect2(Vector2(18, 18), rect.size - Vector2(36, 36))
		for item: Dictionary in candidates:
			var label_text: String = str(item["text"])
			var sz: Vector2 = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var box_sz := Vector2(sz.x + 8.0, sz.y + 4.0)
			var origin: Vector2 = (item["pos"] as Vector2) + Vector2(8.0, -box_sz.y * 0.5)
			origin.x = clampf(origin.x, inner.position.x, inner.end.x - box_sz.x)
			origin.y = clampf(origin.y, inner.position.y, inner.end.y - box_sz.y)
			var box := Rect2(origin, box_sz)
			var overlaps: bool = false
			for kept: Rect2 in last_label_rects:
				if kept.grow(2.0).intersects(box):
					overlaps = true
					break
			if overlaps:
				continue
			last_label_rects.append(box)
			draw_rect(box, ScopeTheme.GLASS_DEEP, true)
			draw_rect(box, ScopeTheme.GLASS_LINE, false, 1.0)
			draw_string(font, origin + Vector2(4.0, sz.y), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, item["color"])

	static func draw_marker(canvas: CanvasItem, at: Vector2, kind: String, r: float, selected: bool) -> void:
		var fill: Color = FarmMapUI.kind_color(kind)
		if selected:
			canvas.draw_arc(at, r + 4.0, 0.0, TAU, 20, ScopeTheme.TEAL, 2.0)
		match kind:
			"home":
				var sq := Rect2(at - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
				canvas.draw_rect(sq, fill, true)
				canvas.draw_rect(sq, ScopeTheme.SHADOW, false, 1.5)
			"work":
				var pts := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
				canvas.draw_colored_polygon(pts, fill)
				canvas.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), ScopeTheme.SHADOW, 1.5)
			"travel":
				var tri := PackedVector2Array([at + Vector2(0, -r * 1.15), at + Vector2(r, r * 0.85), at + Vector2(-r, r * 0.85)])
				canvas.draw_colored_polygon(tri, fill)
				canvas.draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), ScopeTheme.SHADOW, 1.5)
			"water":
				canvas.draw_circle(at, r, fill)
				canvas.draw_arc(at, r, 0.0, TAU, 16, ScopeTheme.SHADOW, 1.5)
			"people":
				canvas.draw_circle(at, r, fill)
				canvas.draw_circle(at, r * 0.45, ScopeTheme.ENAMEL_TOP)
				canvas.draw_arc(at, r, 0.0, TAU, 16, ScopeTheme.SHADOW, 1.5)
			_:
				canvas.draw_circle(at, r, fill)
