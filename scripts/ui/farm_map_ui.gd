class_name FarmMapUI
extends CanvasLayer
## Slice 822: farm map opened from the field phone or actions menu.
## FarmMapGround draws the 240 m farm once, north up. The canvas on it shows you, your tractor, friends on the farm, and the places from data/farm_map.json.

const GROUP: StringName = &"farm_map_screen"
const DATA_PATH: String = "res://data/farm_map.json"
const TITLE: String = "FARM MAP"
## [PLACEHOLDER] Panel width, the map's smallest and largest side, and its text.
const WIDTH: float = 1120.0
const SIDE_MIN: float = 260.0
const SIDE_MAX: float = 620.0
const MAP_TEXT: int = 15
const LEGEND_TEXT: int = 18
## [PLACEHOLDER] With this many screen pixels or more to a unit nothing is enlarged. Two players
## on one screen have about half a pixel each way, so the map and its words grow there.
const FULL_SIZE_PX: float = 0.8
const GROW_MAX: float = 1.4
const PICK_RADIUS_PX: float = 18.0
## On a phone, places whose signs would lie on each other share the sign of the first kind here.
const SHARE_PX: float = 13.0
const SHARE_ORDER: Array[String] = ["quest", "travel", "home", "people", "water", "work"]
const NOT_HERE: String = "not here now"
const AWAY_NOTE: String = "You are not on the farm."
const WAY_OFF_WHY: String = "Lead me there (Show the way is off in Settings)"
const LEAD_TEXT: String = "Lead me there"
const STOP_TEXT: String = "Stop leading me"
## While the tractor errand has the arrow, the place picked here waits its turn.
const SKIP_TEXT: String = "Skip %s"
const HINT: String = "%s / %s  Pick    %s / %s  Keys    %s  Close"

const KINDS: Array[String] = ["quest", "home", "work", "travel", "water", "people", "today"]
const KIND_LABELS: Dictionary = {
	"quest": "Your quest",
	"home": "Home",
	"work": "Work",
	"travel": "Travel",
	"water": "Water",
	"people": "People",
	"today": "Today",
}
const ALL_DONE := "All done for today. Nice work!"

static var _map_rows_cache: Array[Dictionary] = []
static var _known_rows_cache: Array[Dictionary] = []
static var _map_rows_loaded: bool = false
static var _finished_mark: Dictionary = {}
static var _recurring_places: Dictionary[String, bool] = {}

var selected_id: String = ""
var _shell: FieldPanel
var _root: Control
var _canvas: _MapCanvas
var _ground: FarmMapGround
var _legend: HFlowContainer
var _legend_words: Array[Label] = []
var _grown: float = 1.0
var _status_label: Label
var _scroll: ScrollContainer
var _list_box: VBoxContainer
var _lead_button: Button
var _stop_button: Button
var _close_button: Button
var _rows: Array[Dictionary] = []
var _finished_today := false
var _row_buttons: Array[Button] = []
var _ring: StyleBoxFlat = PaperTheme.ring()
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
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if raw is Dictionary:
			_finished_mark = raw.get("finished_mark", {})
			for row: Variant in raw.get("places", []):
				if row is Dictionary:
					_map_rows_cache.append(row as Dictionary)
			for row: Variant in raw.get("known", []):
				if row is Dictionary:
					_known_rows_cache.append(row as Dictionary)
	return _map_rows_cache


## The places of `known` in data/farm_map.json that this player has a reason to know: an open step
## points there, or a step there is done. Quest state is shared with guests, so each sees their own.
static func known_entries(open_places: Variant = null) -> Array[Dictionary]:
	map_entries()
	var who: String = GameState.local_player_id
	var known: Dictionary = open_places.duplicate() if open_places is Dictionary else _open_places(who)
	var own: Dictionary = GameState.player_quest_state.get(who, {})
	for state: Dictionary in [GameState.quest_state, own]:
		for id: String in state:
			for step_id: Variant in state[id].get("steps_done", []):
				known[QuestGuide.place_of(id, str(step_id))] = true
	return _known_rows_cache.filter(func(row: Dictionary) -> bool: return known.has(row.id))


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


## What the Stop key says: during the tractor errand nothing leads to the place yet.
static func stop_text() -> String:
	var place: String = QuestGuide.map_target()
	if place == "" or not QuestGuide.on_errand():
		return STOP_TEXT
	return SKIP_TEXT % str(QuestGuide.where_is(place).get("name", place))


## How much larger the map and its words are drawn, for a small window such as half a screen.
static func grown(window_px: Vector2, units: Vector2) -> float:
	var px: float = minf(window_px.x / maxf(1.0, units.x), window_px.y / maxf(1.0, units.y))
	return clampf(FULL_SIZE_PX / maxf(0.01, px), 1.0, GROW_MAX)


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


static func _today() -> Dictionary:
	return TodaySpots.read(GameState, GameState.local_player_id, GameClock.get_day_index())


## The place of the quest this player follows: pinned, or leading by itself. Its row comes first and
## has the quest's title, and it is here also when the list of places has no such place. {} for none.
static func quest_row() -> Dictionary:
	var who: String = GameState.local_player_id
	var id: String = QuestGuide.followed(GameState, who)
	var place: String = QuestGuide.followed_place(GameState, who) if id != "" else ""
	var where: Dictionary = QuestGuide.where_is(place) if place != "" else {}
	if where.is_empty():
		return {}
	var row: Dictionary = _place_row(place, "quest", where)
	row["mark"] = str(DataManager.get_record(&"quests", id, "quests").get("title", id))
	row["label"] = "%s: %s" % [row.mark, row.name]
	return row


static func _place_row(id: String, kind: String, where: Dictionary) -> Dictionary:
	var present: bool = where.has("at") and (where["at"] as Vector2).is_finite()
	return {
		"id": id,
		"kind": kind,
		"name": str(where.get("name", id)),
		"at": where["at"] if present else Vector2.INF,
		"within_m": float(where.get("within_m", QuestGuide.WITHIN_M)),
		"present": present,
	}


## The followed quest's place, the farm places in their usual order, then one row for each game.
## A finished place stays in the list and steps back on the map.
static func resolved_places(today: Dictionary = {}) -> Array[Dictionary]:
	var open_at: Dictionary = _open_places(GameState.local_player_id)
	var standing: Array[Dictionary] = map_entries()
	var out: Array[Dictionary] = []
	var quest: Dictionary = quest_row()
	if not quest.is_empty():
		out.append(quest)
	for entry: Dictionary in standing + known_entries(open_at):
		var id: String = str(entry.get("id", ""))
		if id == quest.get("id", ""):
			continue
		var kind: String = str(entry.get("kind", "work"))
		var where: Dictionary = QuestGuide.where_is(id)
		if where.is_empty():
			continue
		var row: Dictionary = _place_row(id, kind, where)
		if row.present or kind == "people":
			row["quiet"] = entry not in standing and not open_at.has(id) and not _has_ongoing_work(entry)
			out.append(row)
	if today.is_empty():
		today = _today()
	for game: Dictionary in today.rows:
		out.append(game.merged({"kind": "today", "present": true,
			"label": "%s, %d of %d left" % [game.name, game.left, game.total]}))
	return out


static func _has_ongoing_work(entry: Dictionary) -> bool:
	if _recurring_places.is_empty():
		_recurring_places = WithinReach.recurring_places()
	var id: String = entry.id
	return bool(entry.get("ongoing", false)) or _recurring_places.has(id) or CaveFinds.has_place(id) \
		or DriftFinds.has_place(id) or str(DataManager.get_value(QuestGuide.TABLE, "places/%s/person" % id, "")) != ""


## Use the same shared and personal quest books as the phone's quest list.
static func _open_places(who: String) -> Dictionary:
	var out: Dictionary = {}
	var own: Dictionary = GameState.player_quest_state.get(who, {})
	var day: int = GameClock.get_day_index()
	for row: Dictionary in QuestLog.open_of(GameState, who):
		var quest: Dictionary = DataManager.get_record(&"quests", row.id, "quests")
		var entry: Dictionary = own[row.id] if quest.get("scope") == QuestEngine.SCOPE_PLAYER else GameState.quest_state[row.id]
		# A day's errand points nowhere until it is taken up.
		if QuestEngine.is_daily(quest) and entry.accepted != day:
			continue
		var place: String = QuestGuide.place_of(row.id, QuestLog.open_step(quest, entry).id)
		if place != "":
			out[place] = true
	return out


static func kind_color(kind: String) -> Color:
	match kind:
		"quest":
			return ScopeTheme.GOLD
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
		"today":
			return ScopeTheme.SKILL_GROUPS["Farm"]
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
	_root.mouse_force_pass_scroll_events = false
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(_root)
	_shell = FieldPanel.build(_root, TITLE, WIDTH, true, &"map", PaperTheme.GREEN)
	PaperTheme.paint(_shell.body, PaperTheme.GREEN)
	var columns: HBoxContainer = FieldPanel.side_by_side(_shell.body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 6)
	columns.add_child(left)
	_canvas = _MapCanvas.new(self)
	left.add_child(_canvas)
	_ground = FarmMapGround.new()
	_canvas.add_child(_ground)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override(&"separation", 6)
	columns.add_child(right)
	_status_label = ScopeTheme.label("", PaperTheme.GOOD, FieldPanel.SMALL)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(_status_label)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.resized.connect(_show_pick_soon)
	right.add_child(_scroll)
	var room: MarginContainer = FieldPanel.ring_room(_scroll)
	_list_box = FieldPanel.stack(room, 4)
	_shell.body.add_child(_make_legend())
	_lead_button = _shell.key(LEAD_TEXT, _on_lead_pressed)
	FieldPanel.says_why(_lead_button)
	_stop_button = _shell.key(STOP_TEXT, _on_stop_pressed)
	_close_button = _shell.close_key("CLOSE", close)
	for button: Button in [_lead_button, _stop_button, _close_button]:
		button.add_theme_stylebox_override(&"focus", _ring)
	_fit()
	_refresh()
	_focus_first()
	GameState.farm_loaded.connect(_on_farm_loaded)
	GameState.quests_changed.connect(_on_quests_changed)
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


func _on_quests_changed() -> void:
	_refresh_wait = 0.0


## Runs under the map and the list, so each kind's word has room to stand on one line.
func _make_legend() -> HFlowContainer:
	_legend = HFlowContainer.new()
	_legend.alignment = FlowContainer.ALIGNMENT_CENTER
	_legend.add_theme_constant_override(&"h_separation", 16)
	_legend.add_theme_constant_override(&"v_separation", 4)
	for kind: String in KINDS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override(&"separation", 7)
		item.add_child(_LegendIcon.new(kind))
		var word: Label = ScopeTheme.label(str(KIND_LABELS[kind]), PaperTheme.INK, LEGEND_TEXT)
		word.autowrap_mode = TextServer.AUTOWRAP_OFF
		item.add_child(word)
		_legend_words.append(word)
		_legend.add_child(item)
	return _legend


func _fit() -> void:
	if not is_inside_tree() or _shell == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_grown = grown(Vector2(get_tree().root.size), vp)
	_shell.panel.custom_minimum_size.x = minf(WIDTH * _grown, vp.x - 40.0)
	for word: Label in _legend_words:
		word.add_theme_font_size_override(&"font_size", roundi(LEGEND_TEXT * _grown))
	_status_label.add_theme_font_size_override(&"font_size", roundi(FieldPanel.SMALL * _grown))
	for btn: Button in _row_buttons:
		btn.add_theme_font_size_override(&"font_size", _row_text())
	# What the panel needs besides the map stays the same at every map size.
	_scroll.custom_minimum_size = Vector2(300.0, 120.0)
	var around: float = _shell.panel.get_combined_minimum_size().y - _canvas.custom_minimum_size.y
	var wide := minf(vp.x * 0.55, _shell.panel.custom_minimum_size.x - _scroll.custom_minimum_size.x - 80.0)
	var side: float = clampf(vp.y - around - 24.0, SIDE_MIN, minf(SIDE_MAX * _grown, wide))
	_canvas.custom_minimum_size = Vector2(side, side)
	_canvas.queue_redraw()


func _row_text() -> int:
	return roundi(20 * _grown)


func _refresh(today: Dictionary = {}) -> void:
	if _closing or not is_inside_tree():
		return
	if today.is_empty():
		today = _today()
	_finished_today = today.finished
	_rows = resolved_places(today)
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
	_show_pick_soon()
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
	var heading := false
	for row: Dictionary in _rows:
		if row.kind == "today" and not heading:
			_list_box.add_child(PaperTheme.heading(KIND_LABELS.today, &"clock", PaperTheme.HONEY))
			heading = true
		var id: String = str(row["id"])
		var present: bool = bool(row["present"])
		var label_text: String = row.get("label", row.name)
		if not present:
			label_text = "%s - %s" % [label_text, NOT_HERE]
		var btn: Button = FieldPanel.row_key(label_text, 34.0)
		btn.add_theme_stylebox_override(&"focus", _ring)
		btn.add_theme_font_size_override(&"font_size", _row_text())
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
	if _finished_today:
		_list_box.add_child(PaperTheme.heading(KIND_LABELS.today, &"clock", PaperTheme.HONEY))
		_list_box.add_child(ScopeTheme.label(ALL_DONE))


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
		_show_pick_soon()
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
				_row_buttons[i].grab_focus()
				_scroll.ensure_control_visible(_row_buttons[i])
				_show_pick_soon()
			return


## Again on the next frame: the picked row's look moves the rows once the list is laid out.
func _show_pick_soon() -> void:
	if not get_tree().process_frame.is_connected(_show_pick):
		get_tree().process_frame.connect(_show_pick, CONNECT_ONE_SHOT)


func _show_pick() -> void:
	for btn: Button in _row_buttons:
		if str(btn.get_meta(&"place_id")) == selected_id and btn.is_visible_in_tree():
			_scroll.ensure_control_visible(btn)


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
		_status_label.add_theme_color_override(&"font_color", PaperTheme.WARN)
		_lead_button.text = LEAD_TEXT
		_lead_button.disabled = true
	elif not show_way:
		_status_label.text = picked.get("line", picked.get("name", "")) if can_pick else ""
		_status_label.add_theme_color_override(&"font_color", PaperTheme.INK)
		_lead_button.text = WAY_OFF_WHY
		_lead_button.disabled = true
	else:
		var pose: Dictionary = local_player_pose()
		if picked.has("line"):
			_status_label.text = picked.line
		elif can_pick and pose.has("at"):
			_status_label.text = PlaceBearing.line(str(picked["name"]), pose["at"], picked["at"])
		else:
			_status_label.text = str(picked.get("name", ""))
		_status_label.add_theme_color_override(&"font_color", PaperTheme.GOOD)
		_lead_button.text = LEAD_TEXT
		_lead_button.disabled = not can_pick
	FieldPanel.set_primary(_lead_button, not _lead_button.disabled)
	var leading: String = QuestGuide.map_target()
	_stop_button.text = stop_text()
	_stop_button.visible = leading != ""
	_stop_button.disabled = leading == ""


func _on_lead_pressed() -> void:
	var picked: Dictionary = _selected_row()
	if not is_on_farm() or not GameSettings.show_the_way() or picked.is_empty() or not bool(picked.get("present", false)):
		return
	if QuestGuide.lead_to(str(picked["id"])):
		close()
	else:
		_look_again()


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
		_fit.call_deferred()
	# Rows of people who are away take no focus, so the list also scrolls by itself.
	if not PlaytestNotes.is_open():
		_scroll.scroll_vertical += roundi(Pads.scroll_axis() * 700.0 * delta)
	_refresh_wait -= delta
	if _refresh_wait <= 0.0:
		_refresh_wait = 0.25
		_look_again()
		_refresh_controls()
		_canvas.queue_redraw()


## Moving a marker alone doesn't need new buttons.
func _look_again() -> void:
	var today := _today()
	var now: Array[Dictionary] = resolved_places(today)
	var here: Callable = func(row: Dictionary) -> String: return "%s %s %s" % [row.id, row.get("label", row.name), row.present]
	if _finished_today == today.finished and now.map(here) == _rows.map(here):
		_rows = now
		return
	var picked: String = selected_id
	_refresh(today)
	if selected_id != picked or get_viewport().gui_get_focus_owner() == null:
		_focus_first()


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
	var next_i: int = clampi(at + by, 0, enabled.size() - 1)
	if at < 0:
		# Back from the keys below: to the picked place, not to the top.
		next_i = maxi(enabled.find_custom(func(row: Button) -> bool: return str(row.get_meta(&"place_id")) == selected_id), 0)
	enabled[next_i].grab_focus()
	_scroll.ensure_control_visible(enabled[next_i])
	_show_pick_soon()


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
	if not Controls.panel_input(event):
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
	elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next", false, true):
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
		custom_minimum_size = Vector2(20, 20)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		_MapCanvas.draw_marker(self, size * 0.5, _kind, 7.0, false)


## The places with a sign of their own. On a window large enough that is every place that is there.
## On a phone it is the picked one, then by SHARE_ORDER each that lies on none before it.
## A finished place is a dot and takes no room; one the pointer is on gets its sign back.
func signed_rows(rect: Rect2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pointed: Array[Dictionary] = []
	for row: Dictionary in _rows:
		if not bool(row["present"]) or row.kind == "today" or (_canvas != null and _canvas._quiet(row)):
			continue
		if bool(row.get("quiet", false)) and row.id != selected_id:
			pointed.append(row)
		else:
			out.append(row)
	if _grown <= 1.0:
		return out + pointed
	var turn: Callable = func(row: Dictionary) -> int: return -1 if row.id == selected_id else SHARE_ORDER.find(row.kind)
	var kept: Array[Dictionary] = []
	for want: int in range(-1, SHARE_ORDER.size()):
		for row: Dictionary in out:
			if turn.call(row) != want:
				continue
			var at: Vector2 = world_to_map(row["at"], rect)
			if not kept.any(func(other: Dictionary) -> bool: return world_to_map(other["at"], rect).distance_to(at) < SHARE_PX * _grown):
				kept.append(row)
	return kept + pointed


class _MapCanvas extends Control:
	var _ui: FarmMapUI
	var last_label_rects: Array[Rect2] = []
	var last_label_texts: Array[String] = []
	var last_label_px: int = 0
	var last_quiet: Array[String] = []
	var _hover_id: String = ""
	var _chips: Dictionary[bool, StyleBoxFlat] = {}
	var _pictures: Array[Rect2] = []

	func _init(ui: FarmMapUI) -> void:
		_ui = ui
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true

	func _ready() -> void:
		mouse_exited.connect(_pointer_left)

	func _pointer_left() -> void:
		if _hover_id != "":
			_hover_id = ""
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var next: String = _nearest((event as InputEventMouseMotion).position)
			if next != _hover_id:
				_hover_id = next
				queue_redraw()
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_pick_near(mb.position)
				accept_event()

	func _nearest(click_px: Vector2) -> String:
		var rect: Rect2 = FarmMapGround.land_rect(size)
		var best_id: String = ""
		var best_dist: float = FarmMapUI.PICK_RADIUS_PX
		var on_place := false
		for row: Dictionary in _ui._rows:
			if not bool(row["present"]):
				continue
			if row.kind == "today":
				if not on_place:
					for at: Vector2 in row.places.values():
						var gap := FarmMapUI.world_to_map(at, rect).distance_to(click_px)
						if gap < best_dist:
							best_dist = gap
							best_id = row.id
				continue
			var pos: Vector2 = FarmMapUI.world_to_map(row["at"], rect)
			var d: float = pos.distance_to(click_px)
			if d <= (15.5 if row.id == _ui.selected_id else 9.0) * _ui._grown:
				on_place = true
			if d <= best_dist:
				best_dist = d
				best_id = str(row["id"])
		return best_id

	func _pick_near(click_px: Vector2) -> void:
		var best_id: String = _nearest(click_px)
		if best_id != "":
			_ui.select_place(best_id)

	func _quiet(row: Dictionary) -> bool:
		return bool(row.get("quiet", false)) and row.id != _ui.selected_id and row.id != _hover_id

	func _draw() -> void:
		last_quiet.clear()
		var rect: Rect2 = FarmMapGround.land_rect(size)
		var font: Font = ScopeTheme.body_font()
		var grow: float = _ui._grown
		_draw_compass(font, PhoneZoom.drawn(self, FarmMapUI.MAP_TEXT))
		var faint: float = float(FarmMapUI._finished_mark.get("opacity", 0.0))
		var radius: float = float(FarmMapUI._finished_mark.get("radius", 0.0)) * grow
		for row: Dictionary in _ui._rows:
			if row.present and _quiet(row):
				_draw_done(FarmMapUI.world_to_map(row.at, rect), radius, faint)
				last_quiet.append(row.id)
		# All the small squares go down first, even the picked ones.
		for row: Dictionary in _ui._rows:
			if row.kind == "today":
				for at: Vector2 in row.places.values():
					draw_marker(self, FarmMapUI.world_to_map(at, rect), "today", 4.0 * grow, row.id == _ui.selected_id)
		var tractor: Vector2 = FarmMapUI.own_tractor_at()
		if tractor.is_finite():
			_draw_tractor(FarmMapUI.world_to_map(tractor, rect), grow)
		var picked: Dictionary = {}
		var hovered: Dictionary = {}
		for row: Dictionary in _ui.signed_rows(rect):
			if row.id == _ui.selected_id:
				picked = row
			elif row.id == _hover_id and bool(row.get("quiet", false)):
				hovered = row
			else:
				draw_marker(self, FarmMapUI.world_to_map(row.at, rect), row.kind, 6.5 * grow, false)
		if not picked.is_empty():
			draw_marker(self, FarmMapUI.world_to_map(picked.at, rect), picked.kind, 8.5 * grow, true)
		if not hovered.is_empty():
			draw_marker(self, FarmMapUI.world_to_map(hovered.at, rect), hovered.kind, 6.5 * grow, false)
		var friends: Array[Dictionary] = FarmMapUI.friends_on_farm()
		for friend: Dictionary in friends:
			var fp: Vector2 = FarmMapUI.world_to_map(friend["at"], rect)
			draw_circle(fp, 9.0 * grow, ScopeTheme.CARD_INK, true, -1.0, true)
			draw_circle(fp, 8.0 * grow, ScopeTheme.INK, true, -1.0, true)
			draw_circle(fp, 5.5 * grow, ScopeTheme.SKILL_GROUPS["On foot"], true, -1.0, true)
		var pose: Dictionary = FarmMapUI.local_player_pose()
		if pose.has("at"):
			var me_px: Vector2 = FarmMapUI.world_to_map(pose["at"], rect)
			var facing: float = (pose["facing"] as Vector2).angle()
			for layer: Array in [[21.0, ScopeTheme.CARD_INK], [18.5, ScopeTheme.INK], [14.0, ScopeTheme.RED]]:
				draw_set_transform(me_px, facing, Vector2.ONE * float(layer[0]) * grow)
				draw_colored_polygon(QuestGuide.arrow_shape(), layer[1])
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_labels(rect, font, PhoneZoom.drawn(self, roundi(FarmMapUI.MAP_TEXT * grow)), pose, friends)

	## A finished place: a small pale dot with a tick in it, so it reads as done and not as a stone.
	func _draw_done(at: Vector2, r: float, faint: float) -> void:
		draw_circle(at, r + 1.0, Color(ScopeTheme.CARD_INK, faint * 0.6), true, -1.0, true)
		draw_circle(at, r, Color(ScopeTheme.INK, faint), true, -1.0, true)
		draw_polyline(PackedVector2Array([at + Vector2(-0.5, 0.0) * r, at + Vector2(-0.1, 0.4) * r, at + Vector2(0.55, -0.35) * r]),
			Color(ScopeTheme.CARD_INK, faint), maxf(1.0, r * 0.28), true)

	func _draw_tractor(at: Vector2, grow: float) -> void:
		draw_set_transform(at, 0.0, Vector2.ONE * grow)
		draw_rect(Rect2(-9, -8, 18, 13), ScopeTheme.INK, true)
		draw_rect(Rect2(-7, -1, 14, 5), ScopeTheme.GOLD, true)
		draw_rect(Rect2(-6, -6, 7, 6), ScopeTheme.GOLD, true)
		draw_rect(Rect2(-4.5, -4.5, 4, 3.5), ScopeTheme.SKILL_GROUPS["Lab"], true)
		for wheel: Vector3 in [Vector3(-4, 4, 4), Vector3(5, 5, 3)]:
			draw_circle(Vector2(wheel.x, wheel.y), wheel.z, ScopeTheme.CARD_INK, true, -1.0, true)
			draw_circle(Vector2(wheel.x, wheel.y), wheel.z * 0.4, ScopeTheme.ENAMEL_TOP, true, -1.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	## The four letters stand on the paper round the land.
	func _draw_compass(font: Font, font_size: int) -> void:
		var in_px: float = FarmMapGround.BORDER_PX * 0.5
		for mark: Array in [["N", Vector2(size.x * 0.5, in_px)], ["S", Vector2(size.x * 0.5, size.y - in_px)],
				["W", Vector2(in_px, size.y * 0.5)], ["E", Vector2(size.x - in_px, size.y * 0.5)]]:
			var wide: float = font.get_string_size(mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var down: float = (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
			draw_string(font, (mark[1] as Vector2) + Vector2(-wide * 0.5, down), mark[0], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ScopeTheme.TERRA_DARK)

	func _chip(picked: bool) -> StyleBoxFlat:
		if not _chips.has(picked):
			var made := StyleBoxFlat.new()
			made.bg_color = ScopeTheme.CARD_OK if picked else Color(ScopeTheme.INK, 0.92)
			made.border_color = ScopeTheme.INK if picked else ScopeTheme.ENAMEL_LIP
			made.set_border_width_all(1)
			made.set_corner_radius_all(6)
			_chips[picked] = made
		return _chips[picked]

	## Names the picked place, friends, then what is nearest, each beside its mark where no other
	## name or mark stands. A name with no room is left out; the list has them all.
	func _draw_labels(rect: Rect2, font: Font, font_size: int, pose: Dictionary, friends: Array[Dictionary]) -> void:
		last_label_rects.clear()
		last_label_texts.clear()
		last_label_px = font_size
		var ref_at: Vector2 = pose.get("at", Vector2.ZERO)
		var candidates: Array[Dictionary] = []
		var marks: Array[Vector2] = []
		for friend: Dictionary in friends:
			candidates.append({"text": str(friend["name"]), "at": friend["at"], "picked": false})
			marks.append(FarmMapUI.world_to_map(friend["at"], rect))
		if pose.has("at"):
			marks.append(FarmMapUI.world_to_map(ref_at, rect))
		var others: Array[Dictionary] = []
		var hovered: Dictionary = {}
		for row: Dictionary in _ui._rows:
			if row.kind == "today" and bool(row["present"]):
				for at: Vector2 in row.places.values():
					marks.append(FarmMapUI.world_to_map(at, rect))
		for row: Dictionary in _ui.signed_rows(rect):
			marks.append(FarmMapUI.world_to_map(row["at"], rect))
			var item: Dictionary = {"text": str(row.get("mark", row.name)), "at": row.at, "picked": row.id == _ui.selected_id}
			if item["picked"]:
				candidates.push_front(item)
			elif row.id == _hover_id and bool(row.get("quiet", false)):
				hovered = item
			else:
				others.append(item)
		if not hovered.is_empty():
			var after_pick: int = 1 if not candidates.is_empty() and candidates[0].picked else 0
			candidates.insert(after_pick, hovered)
		others.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["at"] as Vector2).distance_squared_to(ref_at) < (b["at"] as Vector2).distance_squared_to(ref_at))
		candidates.append_array(others)
		var inner: Rect2 = rect.grow(-4.0)
		_pictures = FarmMapGround.pictures(rect)
		var gap: float = 12.0 * _ui._grown
		for item: Dictionary in candidates:
			var pointed: bool = item.picked or item == hovered
			var words: Vector2 = font.get_string_size(item["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			var box_size := Vector2(ceilf(words.x) + 12.0, ceilf(words.y) + 4.0)
			var pos: Vector2 = FarmMapUI.world_to_map(item["at"], rect)
			var box := Rect2()
			# Beside the mark, and for the field's own mark beside its picture.
			var out: Vector2 = Vector2(gap, gap)
			var round_it: Vector2 = pos
			for picture: Rect2 in _pictures:
				if picture.get_center().distance_to(pos) < 6.0:
					round_it = picture.get_center()
					out = picture.size * 0.5 + Vector2(4.0, 4.0)
			for from: Vector2 in [Vector2(out.x, -box_size.y * 0.5), Vector2(-out.x - box_size.x, -box_size.y * 0.5),
					Vector2(-box_size.x * 0.5, out.y), Vector2(-box_size.x * 0.5, -out.y - box_size.y)]:
				var tried := Rect2(round_it + from, box_size)
				if pointed:
					tried.position = tried.position.clamp(inner.position, inner.end - box_size)
				if inner.encloses(tried) and _has_room(tried, pos, marks):
					box = tried
					break
			if not box.has_area():
				if not pointed:
					continue
				box = _roomiest(pos, round_it, out, box_size, inner, marks)
			last_label_rects.append(box)
			last_label_texts.append(str(item["text"]))
			draw_style_box(_chip(item["picked"]), box)
			draw_string(font, box.position + Vector2(6.0, 2.0 + font.get_ascent(font_size)), item["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size,
				ScopeTheme.INK if item["picked"] else ScopeTheme.CARD_INK)

	## Where the picked name goes when no place beside its mark is free: near the mark, off the drawn field and
	## dome, and over as few other marks as it can.
	func _roomiest(pos: Vector2, middle: Vector2, out: Vector2, box_size: Vector2, inner: Rect2, marks: Array[Vector2]) -> Rect2:
		var best := Rect2()
		var best_cost: float = INF
		var stride: float = box_size.y * 0.25
		var reach: Vector2 = out + box_size + Vector2.ONE * stride * 4.0
		for x: int in range(-ceili(reach.x / stride), ceili(out.x / stride) + 5):
			for y: int in range(-ceili(reach.y / stride), ceili(out.y / stride) + 5):
				var tried := Rect2((middle + Vector2(x, y) * stride).clamp(inner.position, inner.end - box_size), box_size)
				var cost: float = pos.distance_to(pos.clamp(tried.position, tried.end))
				if tried.grow(5.0).has_point(pos):
					cost += 1000.0
				for picture: Rect2 in _pictures:
					cost += tried.intersection(picture).get_area() * 10.0
				if cost >= best_cost:
					continue
				for mark: Vector2 in marks:
					if not mark.is_equal_approx(pos) and tried.grow(5.0).has_point(mark):
						cost += box_size.y
				if cost < best_cost:
					best_cost = cost
					best = tried
		return best

	func _has_room(box: Rect2, own: Vector2, marks: Array[Vector2]) -> bool:
		for kept: Rect2 in last_label_rects:
			if kept.grow(2.0).intersects(box):
				return false
		for picture: Rect2 in _pictures:
			if picture.intersects(box):
				return false
		for mark: Vector2 in marks:
			if not mark.is_equal_approx(own) and box.grow(5.0).has_point(mark):
				return false
		return true

	## A place's sign, the same on the map and in the legend: its own shape for each kind, with a
	## light edge so it stands out on any ground.
	static func draw_marker(canvas: CanvasItem, at: Vector2, kind: String, r: float, selected: bool) -> void:
		var fill: Color = FarmMapUI.kind_color(kind).darkened(0.08)
		if selected and kind != "today":
			canvas.draw_circle(at, r + 7.0, ScopeTheme.CARD_OK, true, -1.0, true)
			canvas.draw_circle(at, r + 4.5, ScopeTheme.INK, true, -1.0, true)
		if kind in ["water", "people"]:
			for ring: Array in [[r + 2.5, ScopeTheme.CARD_INK], [r + 1.5, ScopeTheme.INK], [r, fill]]:
				canvas.draw_circle(at, ring[0], ring[1], true, -1.0, true)
			if kind == "people":
				canvas.draw_circle(at, r * 0.42, ScopeTheme.INK, true, -1.0, true)
			return
		var shape := PackedVector2Array()
		for point: Vector2 in outline(kind):
			shape.append(at + point * r)
		for wide: Array in [[2.5, ScopeTheme.CARD_INK], [1.5, ScopeTheme.INK]]:
			for part: PackedVector2Array in Geometry2D.offset_polygon(shape, wide[0], Geometry2D.JOIN_ROUND):
				canvas.draw_colored_polygon(part, wide[1])
		canvas.draw_colored_polygon(shape, fill)
		if kind == "today" and selected:
			canvas.draw_circle(at, r * 0.6, ScopeTheme.CARD_INK)

	## Round markers are drawn as circles above.
	static func outline(kind: String) -> PackedVector2Array:
		match kind:
			"quest":
				var star := PackedVector2Array()
				for i: int in 10:
					star.append(Vector2.UP.rotated(i * PI / 5.0) * (1.55 if i % 2 == 0 else 0.7))
				return star
			"home":
				return PackedVector2Array([Vector2(0, -1.2), Vector2(1.1, -0.2), Vector2(0.8, -0.2), Vector2(0.8, 0.95), Vector2(-0.8, 0.95), Vector2(-0.8, -0.2), Vector2(-1.1, -0.2)])
			"travel":
				return PackedVector2Array([Vector2(0, -1.15), Vector2(1.1, 0.85), Vector2(-1.1, 0.85)])
			"work":
				return PackedVector2Array([Vector2(0, -1.15), Vector2(1.15, 0), Vector2(0, 1.15), Vector2(-1.15, 0)])
			"today":
				return PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
		return PackedVector2Array()
