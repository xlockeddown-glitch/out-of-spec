class_name StarUI
extends CanvasLayer
## The screen of Captain Quill's star scope (slice 453): the sky tonight, the sights taken from
## each stand, the working to tell her, and at the end three arrows on one map. Everything
## shown comes from StarCase.view, so a guest sees what the host sees and nobody sees how far
## out the scope's level is. Sizes and colors are [PLACEHOLDER].

const GROUP: StringName = &"star_screen"
const PAPER := Color("#fff1d3")
const MINT := Color("#d6efdc")
const NIGHT := Color("#dfe4f3")
const INK := ScopeTheme.CARD_INK
const GREEN := Color("#126056")
const RUST := Color("#943e2b")
const NAVY := Color("#2f3d6b")
const ARROW_INKS: Array[Color] = [RUST, NAVY, GREEN]
## The screen stays open this far past the stand's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SCROLL_PX: int = 120
const TRACK_H: float = 44.0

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


static func line(key: String) -> String:
	return StarCase.line(key)


## The stand the local player is at, "ship" or "datum", or "".
static func my_spot(slack: float = 0.0) -> String:
	return StarCase.spot_at(ClaimCase.foot_of(GameState, GameState.local_player_id), slack)


## "" when the local player stands on foot at one of the two stands with the scope lent, or
## why the screen stays shut.
static func reach_problem(slack: float = 0.0) -> String:
	if not StarCase.open(GameState):
		return line("not_asked")
	if not ClaimCase.foot_of(GameState, GameState.local_player_id).is_finite():
		return line("on_foot")
	if StarCase.stage(GameState.second_state) == "":
		return line("borrow_first")
	return "" if my_spot(slack) != "" else line("too_far")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(StarUI.new())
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
	# The sky's line changes with the hour, and nothing else says so.
	var tick := Timer.new()
	tick.wait_time = 1.0
	tick.autostart = true
	tick.timeout.connect(_changed)
	add_child(tick)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	_panel.size = Vector2(minf(1180, extent.x - 24), minf(940, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if reach_problem(REACH_SLACK) != "":
		close()


var _shown: String = ""

func _changed() -> void:
	# Rebuilt only when what it would show is different, so a held button keeps its focus.
	if not _busy and _shown != _stamp():
		_refresh()


func _stamp() -> String:
	return str([StarCase.of(GameState.second_state), StarCase.sky_problem(GameState), my_spot(REACH_SLACK)])


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_shown = _stamp()
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	var scrolled: int = _side.scroll_vertical
	for child: Node in _side.get_children():
		if child is VBoxContainer:
			_side.remove_child(child)
			child.queue_free()
	_stops.clear()
	var view: Dictionary = StarCase.view(GameState)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override(&"separation", 8)
	_side.add_child(notes)
	if bool(view.done):
		_reveal(notes, view)
	else:
		_text(notes, line("ui_intro"), SMALL, ScopeTheme.INK)
		if str(view.stage) != "sighted":  # with every sight in, the sky has nothing left to say
			_text(_card(notes, NIGHT), str(view.sky), BODY, NAVY)
		_text(_card(notes, MINT), str(view.verdict), BODY, GREEN)
		_stands(notes, view)
		_answers(notes, view)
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


## The two stands side by side: what each has read, and the sights still to take from the one
## the player is standing at.
func _stands(parent: Control, view: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	parent.add_child(row)
	var here: String = my_spot(REACH_SLACK)
	var dark: bool = StarCase.sky_problem(GameState) == ""
	for spot: Dictionary in view.spots:
		var card := _card(row)
		_text(card, str(spot.head), 26, GREEN, false)
		for said: String in spot.lines:
			_text(card, said)
		if (spot.lines as Array).is_empty():
			_text(card, line("ui_none_yet"), SMALL)
		if str(spot.spot) != here:
			if int(spot.left.east) + int(spot.left.west) > 0:
				_text(card, line("ui_elsewhere"), SMALL, RUST)
			continue
		for side: String in StarCase.SIDES:
			if int(spot.left[side]) > 0:
				_button(card, "sight_" + side, line("ui_sight_" + side),
					_ask.bind(FarmCommands.request.bind(&"star_sight", [side])), not dark)


## The workings that can be told to the captain with what has been sighted so far.
func _answers(parent: Control, view: Dictionary) -> void:
	var card := _card(parent)
	if (view.picks as Array).is_empty():
		_text(card, line("ui_no_answer"), SMALL, RUST)
		return
	_text(card, line("ui_answer_head"), BODY, RUST)
	for row: Dictionary in view.picks:
		_button(card, "pick_" + str(row.pick), str(row.text), _ask.bind(FarmCommands.request.bind(&"star_answer", [str(row.pick)])))


## The end of it: three arrows on one map, then one plain line.
func _reveal(parent: Control, view: Dictionary) -> void:
	var map := _card(parent)
	_text(map, line("after_arrows_head"), 26, GREEN)
	var longest: float = 1.0
	for arrow: Dictionary in view.arrows:
		longest = maxf(longest, float(arrow.east_m) + float(arrow.give_m))
	for i: int in (view.arrows as Array).size():
		var arrow: Dictionary = view.arrows[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		map.add_child(row)
		var name_label := _text(row, str(arrow.name), BODY, ARROW_INKS[i], false)
		name_label.size_flags_horizontal = Control.SIZE_FILL
		name_label.custom_minimum_size.x = 210
		var track := Control.new()
		track.name = "Arrow%d" % i
		track.custom_minimum_size = Vector2(240, TRACK_H)
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.draw.connect(_draw_arrow.bind(track, float(arrow.east_m), float(arrow.give_m), longest, ARROW_INKS[i]))
		row.add_child(track)
		var value := _text(row, StarCase.arrow_line(arrow), BODY, INK, false)
		value.size_flags_horizontal = Control.SIZE_FILL
		value.custom_minimum_size.x = 230
	var plain := _text(_card(parent, MINT), str(view.after[0]), 34, RUST)
	plain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(parent, str(view.after[1]), BODY, ScopeTheme.INK)
	_text(_card(parent, NIGHT), str(view.verdict), SMALL, NAVY)
	var said := _card(parent)
	for words: String in view.said:
		_text(said, words, SMALL, INK)


## One arrow, drawn to the scale of the longest: a shaft from the left edge, a head, and a
## paler band at its tip as wide as its give-or-take.
func _draw_arrow(track: Control, east_m: float, give_m: float, longest: float, ink: Color) -> void:
	var per_m: float = (track.size.x - 8.0) / longest
	var mid: float = track.size.y * 0.5
	var tip: float = east_m * per_m
	var band := Rect2(tip - give_m * per_m, mid - 15.0, 2.0 * give_m * per_m, 30.0)
	track.draw_rect(band, Color(ink, 0.22))
	track.draw_rect(band, Color(ink, 0.7), false, 2.0)
	track.draw_line(Vector2(0, mid - 14.0), Vector2(0, mid + 14.0), ink, 3.0)
	track.draw_line(Vector2(0, mid), Vector2(tip - 10.0, mid), ink, 6.0)
	track.draw_colored_polygon(PackedVector2Array([Vector2(tip, mid), Vector2(tip - 16.0, mid - 11.0), Vector2(tip - 16.0, mid + 11.0)]), ink)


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
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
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
