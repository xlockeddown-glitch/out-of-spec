class_name RingUI
extends CanvasLayer
## The camp radio (slice 417): Quade's two monitors, the plot of the last 20 days, the
## scrubber card, and the number Tamsin tells the ring. Every value here comes from the
## shared card or is this player's own unsent answer. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"ring_screen"
const PAPER := NotebookPaper.PAPER
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const EDGE: float = 12.0
const SCROLL_STEP: int = 120
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = GroundfallUI.SOUNDS
const TALKS: Array[String] = ["called", "places_known", "told"]
const CELLS: Array[Array] = [["hall", "wall"], ["hall", "portable"], ["green", "wall"], ["green", "portable"], ["span", "wall"], ["span", "portable"]]
const CAUSES: Array[String] = ["room", "unit"]
const NUDGES: Array[int] = [-10, 10]

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has paid for, with what was said. Pressing one again is free.
static var _wrong: Dictionary[String, Dictionary] = {}
var _stick: GroundfallUI.Stick = GroundfallUI.Stick.new()
var _dial: Dictionary[String, int] = { "slope": 60, "places": int(RingCase.num("PEOPLE")) }
## What this player thinks makes the rooms differ, and the monitors: one of CAUSES each, or "".
var _cause: Dictionary[String, String] = { "rooms": "", "units": "" }
## The ring already had its number when the screen opened.
var _told_before: bool = false
## The card's step the message is about. Once a friend moves the card past it, the message is old.
var _said_step: int = -1
var _panel: PanelContainer = PanelContainer.new()
var _scroll: ScrollContainer = ScrollContainer.new()
var _title: Label
var _talk: Control
var _said: Label
var _pages: Dictionary[String, Control] = {}
var _cell_labels: Array[Label] = []
var _span_row: Array[Control] = []
var _ask_part: Control
var _sort_part: Control
var _plot: Plot
var _reach: Label
var _capacity: Control
var _count: Label
var _output: Label
var _rooms: Control
var _message: Label = ScopeTheme.label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Control] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return RingCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return RingCase.reach_problem(GameState, GameState.local_player_id, slack)


## What E does here now.
static func verb() -> String:
	match GameState.ring_stage:
		"called":
			return line("verb_called")
		"places_known":
			return line("verb_tell")
		"told":
			return line("verb_after")
	return line("verb_card")


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(RingUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.ENAMEL_LIP, 3, 14, 18)
	_panel.add_theme_stylebox_override(&"panel", style)
	# The card is centred. The title and the footer stay put; when the largest text makes the card
	# taller than the screen, only the body between them scrolls.
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_title = _text(column, "", 32, ScopeTheme.INK)
	GroundfallUI.safe_focus(_title)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	var body: VBoxContainer = _column(_scroll, 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.minimum_size_changed.connect(_fit)  # Wrapped text only knows its height once it has its width.
	_build_talk(body)
	_build_table(body)
	_build_plot(body)
	_build_scrub(body)
	_build_places(body)
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)  # Room for three lines before the first layout.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = ScopeTheme.button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	GroundfallUI.outline(_close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.groundfall_changed.connect(_changed)
	GameState.farm_loaded.connect(close)
	if not GameState.farm_loaded.is_connected(_forget):
		GameState.farm_loaded.connect(_forget)
	if GameState.ring_stage == "called":
		_forget()
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_told_before = GameState.ring_stage == "told"
	_fit()
	_refresh()
	_open_line()


## The call, Tamsin at the switch, and the radio afterwards: one page of talk.
func _build_talk(parent: Control) -> void:
	var page: VBoxContainer = _column(parent, 12)
	_talk = page
	_said = _text(_card(page), "", BODY)
	_button(page, "answer", line("ui_answer")).pressed.connect(_step.bind("answer"))
	_button(page, "tell", line("ui_tell")).pressed.connect(_step.bind("tell"))


## Both monitors in both rooms, and what to ask or say about them.
func _build_table(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_pages["table"] = page
	var left: VBoxContainer = _card(page)
	_text(left, line("ui_head_table"), BODY)
	_rooms = GroundfallUI.picture(left, 156, _draw_rooms)
	var table: GridContainer = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override(&"h_separation", 12)
	table.add_theme_constant_override(&"v_separation", 14)
	left.add_child(table)
	_text(table, "")
	for unit: String in RingCase.UNITS:
		_text(table, line("ui_unit_" + unit), SMALL, ScopeTheme.CARD_INK_MUTED)
	for i: int in CELLS.size():
		var room: String = CELLS[i][0]
		if i % 2 == 0:
			var head: Label = _text(table, line("ui_row_span") % RingCase.say(RingCase.num("SPAN_PPM")) if room == "span" else line("ui_row_" + room))
			if room == "span":
				_span_row.append(head)
		var cell: Label = _text(table, "", 30)
		_cell_labels.append(cell)
		if room == "span":
			_span_row.append(cell)
	_text(left, line("ui_doubt") % RingCase.say(RingCase.num("U_READ_PPM")), SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ask_part = _column(right, 8)
	_text(_ask_part, line("ui_ask"), SMALL, ScopeTheme.INK)
	for ask: String in RingCase.ASKS:
		_button(_ask_part, ask, line("ui_ask_" + ask)).pressed.connect(_step.bind(ask))
	_sort_part = _column(right, 8)
	_text(_sort_part, line("ui_sort"), SMALL, ScopeTheme.INK)
	for which: String in ["rooms", "units"]:
		_text(_sort_part, line("ui_sort_" + which), SMALL, ScopeTheme.INK)
		var picks: HBoxContainer = _row(_sort_part)
		for cause: String in CAUSES:
			var pick: Button = _button(picks, "%s_%s" % [which, cause], line("ui_" + cause))
			pick.toggle_mode = true
			pick.pressed.connect(_pick.bind(which, cause))
	_button(_sort_part, "sort", line("ui_sort_send")).pressed.connect(_send.bind("sort"))
	_cost(_sort_part)
	_button(right, "span", line("ui_span")).pressed.connect(_step.bind("span"))


func _build_plot(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_pages["plot"] = page
	var left: VBoxContainer = _card(page)
	left.get_parent().size_flags_stretch_ratio = 1.4
	_plot = Plot.new()
	_plot.custom_minimum_size = Vector2(0, 330)
	_plot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_plot)
	var early: int = roundi(RingCase.days_at(RingCase.fit().slope)) - int(_plot.doubt)
	_text(left, line("ui_plot_note") % RingCase.say(early), SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(right, line("ui_slope"), BODY, ScopeTheme.INK)
	_build_dial(right, "slope")
	_reach = _text(right, "", SMALL, ScopeTheme.INK)
	_button(right, "days", line("ui_plot_send")).pressed.connect(_send.bind("days"))
	_cost(right)


## The wall meter is square. The portable has a handle. Only draw known readings.
func _draw_rooms(art: Control) -> void:
	for i: int in 2:
		var x: float = i * art.size.x * 0.5 + 10
		var w: float = art.size.x * 0.5 - 20
		var room: String = RingCase.ROOMS[i]
		art.draw_rect(Rect2(x, 34, w, 88), ScopeTheme.ENAMEL, true)
		art.draw_rect(Rect2(x, 34, w, 88), INK, false, 3)
		if i == 1:
			art.draw_polyline(PackedVector2Array([Vector2(x, 33), Vector2(x + w / 2, 4), Vector2(x + w, 33)]), INK, 4)
		art.draw_string(art.get_theme_default_font(), Vector2(x, 147), line("ui_row_" + room), HORIZONTAL_ALIGNMENT_CENTER, w, 20, INK)
		for j: int in 2:
			var unit: String = RingCase.UNITS[j]
			if not RingCase.has_cell(RingCase.state_of(GameState), room, unit):
				continue
			var mid: float = x + (0.25 + j * 0.5) * w
			if j == 1:
				art.draw_rect(Rect2(mid - 11, 40, 22, 12), INK, false, 4)
			art.draw_rect(Rect2(mid - 28, 49, 56, 64), INK)
			var level: float = 52 * RingCase.shown_ppm(room, unit) / RingCase.num("HALL_PPM")
			art.draw_rect(Rect2(mid - 21, 107 - level, 42, level), ScopeTheme.TEAL)


func _build_scrub(parent: Control) -> void:
	var page: VBoxContainer = _column(parent, 10)
	_pages["scrub"] = page
	_text(page, line("ui_scrub_ask"), BODY, ScopeTheme.INK)
	GroundfallUI.picture(page, 80, _draw_flow)
	for choice: String in RingCase.SCRUB_PICKS:
		var pick: Button = _button(page, choice, line("ui_piece_" + choice))
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.draw.connect(_draw_piece.bind(pick, choice))
		pick.pressed.connect(_send.bind("scrub", choice))
	_cost(page)


func _draw_flow(art: Control) -> void:
	var left: float = RingCase.num("OUT_G") / RingCase.num("IN_G")
	GroundfallUI.bar(art, 0, line("ui_scrub_in"), 1, ScopeTheme.TEAL)
	GroundfallUI.bar(art, 36, line("ui_scrub_out"), left, ScopeTheme.TEAL)
	var edge: float = 130 + (art.size.x - 140) * left
	art.draw_dashed_line(Vector2(edge, 0), Vector2(edge, 68), ScopeTheme.INK, 3)


func _draw_piece(art: Control, choice: String) -> void:
	var left: float = RingCase.num("OUT_G") / RingCase.num("IN_G")
	var fraction: float = { "in": 1.0, "caught": 1.0 - left, "out": left }[choice]
	var w: float = art.size.x - 140
	art.draw_rect(Rect2(130, 13, w, 24), ScopeTheme.GLASS_DEEP)
	art.draw_rect(Rect2(130 + w * (1 - fraction), 13, w * fraction, 24), ScopeTheme.AMBER)


func _build_places(parent: Control) -> void:
	var page: VBoxContainer = _column(parent, 10)
	_pages["places"] = page
	_text(page, line("ui_places_ask"), BODY, ScopeTheme.INK)
	_output = _text(page, "", SMALL, ScopeTheme.INK)
	_capacity = GroundfallUI.picture(page, 96, _draw_places)
	_count = _text(page, "", BODY, ScopeTheme.INK)
	_build_dial(page, "places")
	_button(page, "places", line("ui_places_send")).pressed.connect(_send.bind("places"))
	_cost(page)


func _draw_places(art: Control) -> void:
	var width: float = (art.size.x - 20) * 10 / RingCase.num("PEOPLE")
	var edge: float = 10 + width * RingCase.safe_places() / 10
	var gap: int = _dial.places - RingCase.safe_places()
	art.draw_rect(Rect2(10, 64, edge - 10, 16), ScopeTheme.AMBER if gap < 0 else ScopeTheme.TEAL)
	art.draw_line(Vector2(edge, 4), Vector2(edge, 86), ScopeTheme.INK, 4)
	for i: int in int(RingCase.num("PEOPLE") / 10):
		var at := Vector2(10 + (i + 0.5) * width, 15)
		var full: bool = i * 10 < _dial.places
		var tint: Color = ScopeTheme.INK_DIM
		if full:
			tint = ScopeTheme.TEAL if at.x < edge else ScopeTheme.RED
		art.draw_circle(at, 8, tint, full, -1 if full else 2)
		art.draw_rect(Rect2(at + Vector2(-10, 11), Vector2(20, 17)), tint, full, -1 if full else 2)
		for side: int in [-1, 1]:
			var foot: Vector2 = at + Vector2(5 * side, 28)
			art.draw_line(foot, foot + Vector2(0, 10), tint, 6 if full else 2)
		if full and at.x > edge:
			for side: int in [-1, 1]:
				art.draw_line(at + Vector2(-6, 20 - side * 6), at + Vector2(6, 20 + side * 6), INK, 3)


func _build_dial(parent: Control, dial: String) -> void:
	var steps: HBoxContainer = _row(parent)
	for by: int in NUDGES:
		var words: String = "Flatter" if by < 0 else "Steeper"
		if dial == "places":
			words = RingCase.say(by) if by < 0 else "+" + RingCase.say(by)
		_button(steps, "%s_%d" % [dial, by], words).pressed.connect(_nudge.bind(dial, by))


func _cost(parent: Control) -> void:
	_text(parent, line("ui_cost") % RingCase.say(RingCase.num("WRONG_H")), SMALL, ScopeTheme.INK)


func _fit() -> void:
	if not is_inside_tree():
		return
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0
	# The body gets the height it needs, up to what the screen has left beside the title and footer.
	_scroll.custom_minimum_size.y = 0.0
	var around: float = _panel.get_combined_minimum_size().y
	var room: float = get_viewport().get_visible_rect().size.y - 2.0 * EDGE - around
	_scroll.custom_minimum_size.y = maxf(80.0, minf(_scroll.get_child(0).get_combined_minimum_size().y, room))
	_show_focus.call_deferred()


## A body that has just grown or shrunk may have left the focused button where follow_focus could not reach it.
func _show_focus() -> void:
	if _closing or not is_inside_tree():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and _scroll.is_ancestor_of(focused):
		_scroll.ensure_control_visible(focused)


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", gap)
	parent.add_child(column)
	return column


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	return _column(panel, 6)


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = ScopeTheme.label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, height: float = 50.0) -> Button:
	var button: Button = ScopeTheme.button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	GroundfallUI.outline(button)
	parent.add_child(button)
	_buttons[key] = button
	return button


static func _forget() -> void:
	_wrong.clear()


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


func _changed() -> void:
	if _busy:
		return
	_refresh()
	if not _closing and RingCase.step_of(GameState) > _said_step:
		_open_line()


func _open_line() -> void:
	var last: Dictionary = _wrong.get("last", {})
	_message.text = PlayerText.glue(last.line if last.get("step", -1) == RingCase.step_of(GameState) else _opening())
	_said_step = RingCase.step_of(GameState)


## Which page of the card `stage` is on.
static func page_of(stage: String) -> String:
	match stage:
		"ring_read", "swapped", "sorted":
			return "table"
		"wall_wrong":
			return "plot"
		"days_given":
			return "scrub"
		"scrubber_known":
			return "places"
	return ""


## The first line on the screen: what to do next. Talk pages say it all above.
static func _opening() -> String:
	var stage: String = GameState.ring_stage
	if stage in TALKS:
		return ""
	var said: String = line("ui_" + stage)
	match stage:
		"ring_read":
			return said % RingCase.say(absf(RingCase.shown_ppm("green", "portable") - RingCase.shown_ppm("hall", "wall")))
		"wall_wrong":
			return said % RingCase.say(RingCase.num("WALL_LOW_PPM"))
		"days_given":
			var state: Dictionary = RingCase.state_of(GameState)
			return said % [RingCase.say(state.days), RingCase.say(state.doubt)]
	return said


static func _lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(RingCase.TABLE, key, [])))


## A reading, or "?" while nobody has taken it.
static func cell_text(room: String, unit: String) -> String:
	return RingCase.say(RingCase.shown_ppm(room, unit)) if RingCase.has_cell(RingCase.state_of(GameState), room, unit) else line("ui_unknown")


## The talk page's words. The wall's days are what it believes: its own reading, the true climb.
func _talk_text(stage: String) -> String:
	if stage == "called":
		return _lines("ui_called") % RingCase.say(floorf((RingCase.num("LIMIT_PPM") - RingCase.shown_ppm("hall", "wall")) / RingCase.fit().slope))
	if stage == "places_known":
		return _lines("ui_tell_first")
	if _told_before:
		return VoteCase.radio_line(GameState, GameClock.get_day_index())
	var stay: int = int(RingCase.state_of(GameState).places)
	return _lines("ui_told") % [RingCase.say(stay), RingCase.say(RingCase.num("PEOPLE") - stay)]


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.ring_stage
	if stage == "":
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var shown: String = page_of(stage)
	_title.text = line({ "plot": "ui_title_plot", "scrub": "ui_title_scrub", "places": "ui_title_scrub" }.get(shown, "ui_title"))
	_talk.visible = shown == ""
	if shown == "":
		_said.text = PlayerText.glue(_talk_text(stage))
	for page: String in _pages:
		_pages[page].visible = page == shown
	for i: int in CELLS.size():
		_cell_labels[i].text = cell_text(CELLS[i][0], CELLS[i][1])
	for part: Control in _span_row:
		part.visible = stage == "sorted"
	_ask_part.visible = stage == "ring_read"
	_sort_part.visible = stage == "swapped"
	_rooms.queue_redraw()
	_capacity.queue_redraw()
	var gap: int = _dial.places - RingCase.safe_places()
	var status: String = "Too many" if gap > 0 else ("OK" if gap == 0 else ("Close. Room for more." if gap == -10 else "Room for more"))
	_count.text = line("ui_places_value") % [RingCase.say(_dial.places), status]
	_output.text = PlayerText.glue(line("ui_places_out") % [RingCase.say(RingCase.state_of(GameState).get("scrub", 0)), RingCase.say(RingCase.num("U_SCRUB_KG"))])
	_plot.slope = _dial.slope
	_reach.text = PlayerText.glue(line("ui_reach") % [RingCase.say(RingCase.days_at(RingCase.fit().slope)), RingCase.say(_plot.doubt)])
	_reach.visible = absf(_plot.slope - RingCase.fit().slope) <= RingCase.num("SLOPE_NEAR")
	_plot.queue_redraw()
	_stops.clear()
	_stops.append(_title)
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = key == "sort" and "" in _cause.values()
		if key == "sort":
			button.text = "Pick both first" if button.disabled else line("ui_sort_send")
			FieldPanel.says_why(button)
		if key == "answer":
			button.visible = stage == "called"
		elif key == "tell":
			button.visible = stage == "places_known"
		elif key == "span":
			button.visible = stage == "sorted"
		for which: String in _cause:
			for cause: String in CAUSES:
				if key == "%s_%s" % [which, cause]:
					button.set_pressed_no_signal(_cause[which] == cause)
					button.text = line("ui_picked" if _cause[which] == cause else "ui_not_picked") % line("ui_" + cause)
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_title.grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _pick(which: String, cause: String) -> void:
	_cause[which] = cause
	_refresh()


func _nudge(dial: String, by: int) -> void:
	if dial == "slope":
		_dial.slope = clampi(_dial.slope + by, RingCase.MIN_TILT, RingCase.MAX_TILT)
	else:
		_dial.places = clampi(_dial.places + by, 0, int(RingCase.num("PEOPLE")))
	_refresh()


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"ring_step", [job, RingCase.step_of(GameState)]))


## Sends this player's answer to `question`, unless they have already paid for that one.
func _send(question: String, piece: String = "") -> void:
	if _busy or _closing:
		return
	var choice: String = "%s_%s" % [_cause["rooms"], _cause["units"]] if question == "sort" else piece
	var value: int = _dial["slope"] if question == "days" else _dial.get(question, 0)
	var tried: String = "%s %s %d" % [question, choice, value]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"ring_answer", [question, choice, value, 0, RingCase.step_of(GameState)]), tried)


## The jobs wait while the host answers.
func _ask(request: Callable, tried: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	_message.text = FarmCommands.WAITING_TEXT
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	if tried != "" and answer is Dictionary and answer.get("sound", "") == "bad":
		_wrong[tried] = answer
		_wrong["last"] = answer
	_show_answer(answer)
	_refresh()


func _show_answer(answer: Variant) -> void:
	var said: String = WellUI.said_by(answer)
	_message.text = PlayerText.glue("No reply. Check the card. The hour may have been spent." if said in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER] else said)
	# A guest can hear back before the new state arrives, so the answer names its step.
	_said_step = maxi(RingCase.step_of(GameState), int(answer.get("step", -1)) if answer is Dictionary else -1)
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if _scroll_by(event) or (event is InputEventJoypadMotion and not _stick.fresh(event)):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var left: bool = event.is_action_pressed(&"ui_left")
	var right: bool = event.is_action_pressed(&"ui_right")
	if not _busy and (left or right) and GameState.ring_stage in ["wall_wrong", "scrubber_known"]:
		_nudge("slope" if _plot.is_visible_in_tree() else "places", 10 if right else -10)
		return
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused is Button and focused in _stops and not focused.disabled:
		focused.pressed.emit()


## Page Up, Page Down, Home, End and the phone's scroll actions move the body, which no button may be showing.
func _scroll_by(event: InputEvent) -> bool:
	if event.is_action_pressed(&"phone_scroll_up", true) or (event is InputEventKey and event.pressed and event.keycode == KEY_PAGEUP):
		_scroll.scroll_vertical -= SCROLL_STEP
	elif event.is_action_pressed(&"phone_scroll_down", true) or (event is InputEventKey and event.pressed and event.keycode == KEY_PAGEDOWN):
		_scroll.scroll_vertical += SCROLL_STEP
	elif event is InputEventKey and event.pressed and event.keycode == KEY_HOME:
		_scroll.scroll_vertical = 0
	elif event is InputEventKey and event.pressed and event.keycode == KEY_END:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
	else:
		return false
	return true


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


## The player tilts the solid line. The dashed forecast always uses the best fit.
class Plot extends Control:
	const LEFT: float = 78.0
	const BOTTOM: float = 52.0
	const FROM_DAY: float = -20.0
	const TO_DAY: float = 60.0
	const FROM_PPM: float = 4000.0
	const TO_PPM: float = 11000.0
	const FONT_PX: int = 18
	const LINE := NotebookPaper.CLOTH_DARK
	const LIMIT := ScopeTheme.CARD_ALERT
	const FAINT := NotebookPaper.PAPER_EDGE
	var slope: float = 60.0
	var doubt: float = ceili(RingCase.days_doubt())

	func at(day: float, ppm: float) -> Vector2:
		return Vector2(remap(day, FROM_DAY, TO_DAY, LEFT, size.x - 8.0), remap(ppm, FROM_PPM, TO_PPM, size.y - BOTTOM, 8.0))

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		var limit: float = RingCase.num("LIMIT_PPM")
		var today: float = RingCase.num("HALL_PPM")
		for ppm: float in [4000.0, 6000.0, 8000.0, 10000.0]:
			draw_line(at(FROM_DAY, ppm), at(TO_DAY, ppm), FAINT, 1.0)
			draw_string(font, Vector2(0, at(0, ppm).y + 6.0), SP811.number(ppm, 0), HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, FONT_PX, RingUI.INK)
		for day: float in [-20.0, 0.0, 20.0, 40.0, 60.0]:
			var foot: Vector2 = at(day, FROM_PPM)
			draw_line(foot, foot + Vector2(0, 5), RingUI.INK, 1.0)
			var said: String = RingUI.line("ui_plot_today") if day == 0.0 else SP811.number(day, 0)
			draw_string(font, foot + Vector2(-40.0 if day < TO_DAY else -72.0, 22), said, HORIZONTAL_ALIGNMENT_CENTER if day < TO_DAY else HORIZONTAL_ALIGNMENT_RIGHT, 80, FONT_PX, RingUI.INK)
		draw_string(font, Vector2(LEFT, size.y - 6.0), RingUI.line("ui_plot_axis"), HORIZONTAL_ALIGNMENT_CENTER, size.x - LEFT, FONT_PX, RingUI.INK)
		draw_line(at(FROM_DAY, limit), at(TO_DAY, limit), LIMIT, 2.0)
		draw_string(font, at(FROM_DAY, limit) + Vector2(6, -6), RingUI.line("ui_plot_limit") % SP811.number(limit, 0), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, LIMIT)
		var meets: float = RingCase.days_at(RingCase.fit().slope)
		var early: float = clampf(meets - doubt, 0.0, TO_DAY)
		var late: float = clampf(meets + doubt, 0.0, TO_DAY)
		if late > early:  # The give or take, as a band on the limit.
			draw_rect(Rect2(at(early, limit) - Vector2(0, 7), Vector2(at(late, limit).x - at(early, limit).x, 14)), Color(LINE, 0.35))
		var log_read: Array[float] = RingCase.log_ppm()
		var start: float = 1.0 - log_read.size()
		var first: float = maxf(start, (FROM_PPM - today) / slope)
		draw_line(at(first, today + slope * first), at(0, today), LINE, 4.0, true)
		draw_dashed_line(at(0, today), at(meets, limit), LINE, 3.0, 8.0)
		draw_line(at(early, limit) - Vector2(0, 13), at(early, limit) + Vector2(0, 13), LIMIT, 3)
		for i: int in log_read.size():
			draw_circle(at(start + i, log_read[i] + RingCase.num("WALL_LOW_PPM")), 4.5, RingUI.INK)
		if meets <= TO_DAY:
			draw_circle(at(meets, limit), 6.0, LIMIT)
