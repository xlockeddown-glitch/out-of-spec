class_name PingUI
extends CanvasLayer
## The ping set's map (slice 455): one ring for each post, drawn as thick as it is unsure, the
## knob that takes the pod's delay off all of them at once, and the mark where they cross.
## Everything shown comes from PingCase.view, which reads only what every player has. The map
## never says where the rings cross best: that is for the player to see. Sizes and colors are
## [PLACEHOLDER].

const GROUP: StringName = &"ping_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const NIGHT := Color("#dfe4f3")
const ROSE := Color("#f6dcd2")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
const PLUM := Color("#6d3f78")
## One color a post, on the map and in the list.
const RING_INKS: Array[Color] = [RUST, NAVY, GREEN, PLUM]
## A pen of its own: orange belongs to warnings.
const MARK_INK := Color("#a3245a")
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
## What one press of a knob button turns, in microseconds.
const TURNS: Array[float] = [-0.05, -0.01, 0.01, 0.05]
## The cross on the map: one press, how soon a held key repeats, and how fast it then goes.
const STEP_M: float = 2.0
const HOLD_S: float = 0.3
const HELD_M_PER_S: float = 34.0

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _side: ScrollContainer
var _map := RingMap.new()
## The cross is being moved: the arrows, the D-pad and the stick are the map's until it is placed.
var _marking := false
var _cross: Vector2
var _held: float = 0.0


static func line(key: String) -> String:
	return PingCase.line(key)


## "" when the local player has the ping set in hand and the pod is still to be found, or why
## the map stays shut.
static func reach_problem() -> String:
	if not PingCase.open(GameState):
		return line("not_asked")
	if not ClaimCase.foot_of(GameState, GameState.local_player_id).is_finite():
		return line("on_foot")
	if PingCase.stage(GameState.second_state) == "":
		return line("borrow_first")
	return "" if PingCase.looking(GameState) else line("found_already")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(PingUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#232937")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_header.add_theme_constant_override(&"separation", 0)
	column.add_child(_header)
	# One line: text that wraps asks for a very tall panel before it has a width.
	_text(_header, line("ui_title"), 30, ScopeTheme.INK, false)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	column.add_child(_body)
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_map.gui_input.connect(_map_clicked)
	_body.add_child(_map)
	_side = ScrollContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_side)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.second_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1420, extent.x - 24), minf(940, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	# Square, and as tall as the header and the footer leave.
	_map.custom_minimum_size = Vector2.ONE * minf(_panel.size.y - 168.0, _panel.size.x * 0.56)


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(delta: float) -> void:
	if reach_problem() != "":
		close()
		return
	if _marking and not _busy:
		var way := Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down")
		_held = _held + delta if way != Vector2.ZERO else 0.0
		if _held > HOLD_S:
			_move_cross(way * HELD_M_PER_S * delta)
	_map.you = ClaimCase.foot_of(GameState, GameState.local_player_id)
	_map.queue_redraw()


var _shown: String = ""

func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _stamp() -> String:
	return str([PingCase.of(GameState.second_state), _marking])


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	# Taking the cross out lands on placing it, and putting it away lands back on the mark.
	if (key in ["place", "leave"]) != _marking and focused != _close:
		key = "place" if _marking else "mark"
	var index := PadPlace.button_index(_stops, focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	var view: Dictionary = PingCase.view(GameState)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 8)
	_side.add_child(notes)
	_map.view = {}
	_map.rings = view
	if _marking:
		_text(_card(notes, NIGHT), line("ui_marking"), BODY, NAVY)
		var row := _card(notes)
		_button(row, "place", line("ui_place"), _place)
		_button(row, "leave", line("ui_leave"), _stop_marking)
	else:
		_posts(notes, view)
		_knob(notes, view)
		_mark(notes, view)
		_moves(notes, view)
		_text(notes, line("ui_intro"), SMALL, ScopeTheme.INK)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			target = button
	_stops.append(_close)
	target.grab_focus()
	_side.set_deferred(&"scroll_vertical", scrolled)


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK, wraps: bool = true) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	if not wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 52
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


## What each post read, what the rings make of it, and the next post.
func _posts(parent: Control, view: Dictionary) -> void:
	var count: int = (view.posts as Array).size()
	var card := _card(parent)
	_text(card, line("ui_rings_head"), 26, GREEN, false)
	for i: int in count:
		_text(card, str(view.post_lines[i]), SMALL, RING_INKS[i])
	if count > 0:
		_text(card, line("ui_ring_u") % PingCase._n(PingCase.ring_u_m()), SMALL)
	if count < PingCase.POSTS:
		_button(card, "put", line("ui_put") % SP811.integer(count + 1), _ask.bind(FarmCommands.request.bind(&"ping_post", [PingCase.NEXT])))
	var meets: bool = view.meets
	_text(_card(parent, MINT if meets else NIGHT), str(view.rings), BODY, GREEN if meets else NAVY)
	for key: String in ["line", "miss"]:
		if str(view[key]) != "":
			_text(_card(parent, ROSE), str(view[key]), SMALL, RUST)


func _knob(parent: Control, view: Dictionary) -> void:
	if (view.posts as Array).is_empty():
		return
	var card := _card(parent)
	_text(card, line("ui_knob_head"), 26, GREEN, false)
	_text(card, str(view.delay_text))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	card.add_child(row)
	for turn: float in TURNS:
		var to: float = clampf(float(view.delay) + turn, PingCase.PLATE_US, PingCase.KNOB_MAX_US)
		_button(row, "knob_%d" % roundi(turn * 100.0), SP811.signed(turn, 2), _ask.bind(FarmCommands.request.bind(&"ping_knob", [to])),
			is_equal_approx(to, float(view.delay)))
	_text(card, line("ui_plate"), SMALL)


func _mark(parent: Control, view: Dictionary) -> void:
	if (view.posts as Array).size() < PingCase.NEEDED:
		return
	var card := _card(parent)
	_text(card, line("ui_mark_head"), 26, GREEN, false)
	_text(card, str(view.mark_line))
	if str(view.check) != "":
		_text(card, str(view.check), BODY, NAVY)
	_button(card, "mark", line("ui_mark" if (view.mark as Array).is_empty() else "ui_mark_again"), _start_marking)
	if not (view.mark as Array).is_empty():
		_text(card, line("ui_find"), SMALL)


## Last of the buttons, so nobody moves a good post by habit.
func _moves(parent: Control, view: Dictionary) -> void:
	if (view.posts as Array).is_empty():
		return
	var card := _card(parent)
	_text(card, line("ui_move_head"), SMALL)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	card.add_child(row)
	for i: int in (view.posts as Array).size():
		_button(row, "move_%d" % i, line("map_post") % SP811.integer(i + 1), _ask.bind(FarmCommands.request.bind(&"ping_post", [i])))


# --- The mark -----------------------------------------------------------------------

func _start_marking() -> void:
	var view: Dictionary = PingCase.view(GameState)
	_cross = Vector2.ZERO
	if not (view.mark as Array).is_empty():
		_cross = PingCase._at(view.mark)
	else:
		for row: Array in view.posts:
			_cross += PingCase._at(row) / (view.posts as Array).size()
	_marking = true
	_held = 0.0
	_map.cross = _cross
	_refresh()


func _stop_marking() -> void:
	_marking = false
	_map.cross = Vector2.INF
	_refresh()


func _move_cross(by: Vector2) -> void:
	_cross = (_cross + by).clamp(Vector2.ONE * -Terrain.HALF_M, Vector2.ONE * Terrain.HALF_M)
	_map.cross = _cross


func _place() -> void:
	var at: Vector2 = _cross
	_marking = false
	_map.cross = Vector2.INF
	_ask(FarmCommands.request.bind(&"ping_mark", [at.x, at.y]))


func _map_clicked(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or _busy or _closing:
		return
	if (PingCase.of(GameState.second_state).posts as Array).size() < PingCase.NEEDED:
		_message.text = line("need_three")
		return
	_cross = _map.to_m(click.position)
	_place()


func _ask(request: Callable) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	_refresh()


# --- Keys and pad -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or (event is InputEventKey and event.physical_keycode == KEY_F11):
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		if _marking:
			_stop_marking()
		else:
			close()
		return
	if _marking and not _busy:
		_mark_keys(event)
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down", true) or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()  # The only button that works until the answer comes.
	elif direction != 0 and _stops.size() == 1:
		_side.scroll_vertical += direction * SCROLL_PX  # nothing to step through: only read
	elif direction != 0:
		_go_to(_stops[posmod(_stops.find(focused) + direction, _stops.size())])
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## While the cross is out, the arrows and the D-pad step it and accept places it. A stick only
## slides it, in _process. Tab still walks the buttons.
func _mark_keys(event: InputEvent) -> void:
	var focused := get_viewport().gui_get_focus_owner() as Button
	if event is InputEventJoypadMotion:
		if Input.get_vector(&"ui_left", &"ui_right", &"ui_up", &"ui_down") != Vector2.ZERO:
			_held = maxf(_held, HOLD_S)
		return
	if event.is_action_pressed(&"ui_accept"):
		if focused in _stops:
			focused.pressed.emit()
		return
	for step: int in [1 if event.is_action_pressed(&"ui_focus_next") else -1 if event.is_action_pressed(&"ui_focus_prev") else 0]:
		if step != 0:
			_go_to(_stops[posmod(_stops.find(focused) + step, _stops.size())])
			return
	var ways: Dictionary[StringName, Vector2] = { &"ui_left": Vector2.LEFT, &"ui_right": Vector2.RIGHT, &"ui_up": Vector2.UP, &"ui_down": Vector2.DOWN }
	for action: StringName in ways:
		if event.is_action_pressed(action):
			_move_cross(ways[action] * STEP_M)


## Moves on to a button and brings it into sight. The first one shows the top of the notes and
## Close shows the end, so nothing on the screen needs a mouse to be read.
func _go_to(button: Button) -> void:
	button.grab_focus()
	if button == _stops[0] and button != _close:
		_side.scroll_vertical = 0
	elif button == _close:
		_side.scroll_vertical = int(_side.get_v_scroll_bar().max_value)
	else:
		_side.ensure_control_visible(button)


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


# --- The map ------------------------------------------------------------------------

## The farm's map with the rings on it. A ring is a band as wide as its give-or-take (k = 2),
## with a thin line down its middle.
class RingMap extends SurveyUI.SurveyMap:
	var rings: Dictionary = {}
	var cross: Vector2 = Vector2.INF
	var you: Vector2 = Vector2.INF

	func to_m(px: Vector2) -> Vector2:
		return (px / _scale() - Vector2.ONE * HALF_M).clamp(Vector2.ONE * -Terrain.HALF_M, Vector2.ONE * Terrain.HALF_M)

	func _draw() -> void:
		super()
		var s: float = _scale()
		var posts: Array = rings.get("posts", [])
		_label(to_px(SecondCase.LANDING), PingCase.line("map_ship"), SurveyUI.INK, true)
		for i: int in posts.size():
			var out: float = PingCase.ring_m(float(posts[i][2]), float(rings.delay)) * s
			draw_arc(to_px(PingCase._at(posts[i])), maxf(out, 1.0), 0.0, TAU, 180, Color(RING_INKS[i], 0.3), 2.0 * PingCase.ring_u_m() * s, true)
			draw_arc(to_px(PingCase._at(posts[i])), maxf(out, 1.0), 0.0, TAU, 180, RING_INKS[i], 1.5, true)
		var marks: Array = rings.get("mark", [])
		var along: Dictionary = PingCase.in_line(posts)
		if not along.is_empty() and PingCase.spread_m(posts) >= PingCase.POSTS_APART_M:
			var way: Vector2 = (along.way as Vector2) * 400.0
			draw_dashed_line(to_px(along.from - way), to_px(along.from + way), Color(SurveyUI.INK, 0.6), 2.0, 9.0)
			if marks.size() == 2:
				var other: Vector2 = to_px(PingCase.mirror(posts, PingCase._at(marks)))
				draw_arc(other, 11.0, 0.0, TAU, 32, SurveyUI.INK, 2.5, true)
				_label(other + Vector2(0.0, 14.0 + _font_px()), PingCase.line("map_other"), SurveyUI.INK, true)
		if you.is_finite():
			draw_circle(to_px(you), 6.0, SurveyUI.INK)
			draw_circle(to_px(you), 3.5, SurveyUI.PAPER)
			_label(to_px(you) + Vector2(16.0, _font_px() * 1.2), PingCase.line("map_you"), SurveyUI.INK)
		for i: int in posts.size():
			var at: Vector2 = to_px(PingCase._at(posts[i]))
			draw_circle(at, 13.0, SurveyUI.PAPER)
			draw_arc(at, 13.0, 0.0, TAU, 32, RING_INKS[i], 3.0, true)
			_label(at + Vector2(0.0, _font_px() * 0.36), SP811.integer(i + 1), RING_INKS[i], true)
		for spot: Array in rings.get("sand", []):
			_x(to_px(PingCase._at(spot)), 6.0, OUT, 2.5)
			_label(to_px(PingCase._at(spot)) + Vector2(0.0, 8.0 + _font_px()), PingCase.line("map_sand"), OUT, true)
		if marks.size() == 2 and not cross.is_finite():
			var at: Vector2 = to_px(PingCase._at(marks))
			var give: float = PingCase.give_m(posts, PingCase._at(marks))
			draw_arc(at, clampf(give, PingCase.NEAR_M, 30.0) * s, 0.0, TAU, 64, MARK_INK, 2.5, true)
			_x(at, 8.0, MARK_INK, 4.0)
			_label(at - Vector2(0.0, 20.0), PingCase.line("map_mark"), MARK_INK, true)
		if cross.is_finite():
			var at: Vector2 = to_px(cross)
			for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(at + way * 5.0, at + way * 26.0, SurveyUI.PAPER, 7.0, true)
				draw_line(at + way * 5.0, at + way * 26.0, MARK_INK, 3.5, true)
			draw_arc(at, 14.0, 0.0, TAU, 32, MARK_INK, 2.5, true)
