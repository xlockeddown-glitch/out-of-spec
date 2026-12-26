class_name RingUI
extends CanvasLayer
## The camp radio (slice 417): Quade's two monitors, the plot of the last 20 days, the
## scrubber card, and the number Tamsin tells the ring. Every value here comes from the
## shared card or is this player's own unsent answer. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"ring_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = GroundfallUI.SOUNDS
const TALKS: Array[String] = ["called", "places_known", "told"]
const CELLS: Array[Array] = [["hall", "wall"], ["hall", "portable"], ["green", "wall"], ["green", "portable"], ["span", "wall"], ["span", "portable"]]
const CAUSES: Array[String] = ["room", "unit"]
## Each dial's nudges, its least and most, and where it starts.
const NUDGES: Dictionary[String, Array] = { "slope": [-10, 10], "doubt": [-1, 1], "scrub": [-100, -10, -1, 1, 10, 100], "places": [-10, -1, 1, 10] }
const DIAL_LEAST: Dictionary[String, int] = { "slope": 10, "doubt": 0, "scrub": 0, "places": 0 }
const DIAL_MOST: Dictionary[String, int] = { "slope": 200, "doubt": 20, "scrub": 999, "places": 240 }

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has paid for, with what was said. Pressing one again is free.
var _wrong: Dictionary[String, Dictionary] = {}
var _dial: Dictionary[String, int] = { "slope": 60, "doubt": 1, "scrub": 0, "places": 240 }
## What this player thinks makes the rooms differ, and the monitors: one of CAUSES each, or "".
var _cause: Dictionary[String, String] = { "rooms": "", "units": "" }
## The ring already had its number when the screen opened.
var _told_before: bool = false
## The card's step the message is about. Once a friend moves the card past it, the message is old.
var _said_step: int = -1
var _panel: PanelContainer = PanelContainer.new()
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
var _dial_labels: Dictionary[String, Label] = {}
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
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
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = _column(_panel, 10)
	_title = _text(column, "", 32, ScopeTheme.INK)
	_build_talk(column)
	_build_table(column)
	_build_plot(column)
	_build_sum(column, "scrub", ["flow", "in", "out", "doubt"])
	_build_sum(column, "places", ["out", "one", "all"])
	var footer: HBoxContainer = _row(column)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)  # Room for three lines before the first layout.
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.groundfall_changed.connect(_changed)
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
		_text(_sort_part, line("ui_sort_" + which) % RingCase.say(RingCase.rooms_apart() if which == "rooms" else RingCase.num("WALL_LOW_PPM")), SMALL, ScopeTheme.INK)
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
	_text(left, line("ui_plot_note") % [RingCase.say(RingCase.num("WALL_LOW_PPM")), RingCase.say(RingCase.num("HALL_PPM"))], SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_dial(right, "slope")
	_reach = _text(right, "", SMALL, ScopeTheme.INK)
	_build_dial(right, "doubt")
	_button(right, "days", line("ui_plot_send")).pressed.connect(_send.bind("days"))
	_cost(right)


## A card of given numbers, `rows`, beside one dial and its button.
func _build_sum(parent: Control, question: String, rows: Array[String]) -> void:
	var page: HBoxContainer = _row(parent)
	_pages[question] = page
	var left: VBoxContainer = _card(page)
	_text(left, line("ui_scrub_head"), BODY)
	for row: String in rows:
		_text(left, _row_text("%s_%s" % [question, row]))
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(right, line("ui_%s_ask" % question), SMALL, ScopeTheme.INK)
	_build_dial(right, question)
	_button(right, question, line("ui_%s_send" % question)).pressed.connect(_send.bind(question))
	_cost(right)


static func _row_text(row: String) -> String:
	var said: String = line("ui_" + row)
	match row:
		"scrub_flow":
			return said % RingCase.say(RingCase.num("FLOW_M3"))
		"scrub_in":
			return said % RingCase.say(RingCase.num("IN_G"), 1)
		"scrub_out":
			return said % RingCase.say(RingCase.num("OUT_G"), 1)
		"scrub_doubt":
			return said % RingCase.say(RingCase.num("U_SCRUB_KG"))
		"places_out":
			return said % [RingCase.say(RingCase.scrub_kg()), RingCase.say(RingCase.num("U_SCRUB_KG"))]
		"places_one":
			return said % RingCase.say(RingCase.num("BREATH_KG"), 1)
	return said % RingCase.say(RingCase.num("PEOPLE"))


func _build_dial(parent: Control, dial: String) -> void:
	_dial_labels[dial] = _text(parent, "", BODY, ScopeTheme.INK)
	var steps: HBoxContainer = _row(parent)
	steps.add_theme_constant_override(&"separation", 6)
	for by: int in NUDGES[dial]:
		_button(steps, "%s_%d" % [dial, by], RingCase.say(by) if by < 0 else "+" + RingCase.say(by)).pressed.connect(_nudge.bind(dial, by))


func _cost(parent: Control) -> void:
	_text(parent, line("ui_cost") % RingCase.say(RingCase.num("WRONG_H")), SMALL, ScopeTheme.INK)


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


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
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, height: float = 50.0) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", SMALL)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	parent.add_child(button)
	_buttons[key] = button
	return button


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
	_message.text = PlayerText.glue(_opening())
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
	var index: int = PadPlace.button_index(_stops, focused)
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
	_dial_labels["slope"].text = PlayerText.glue(line("ui_slope") % RingCase.say(_dial["slope"]))
	_dial_labels["doubt"].text = PlayerText.glue(line("ui_give") % RingCase.say(_dial["doubt"]))
	_dial_labels["scrub"].text = PlayerText.glue(line("ui_scrub_value") % RingCase.say(_dial["scrub"]))
	_dial_labels["places"].text = PlayerText.glue(line("ui_places_value") % RingCase.say(_dial["places"]))
	_reach.text = PlayerText.glue(line("ui_reach") % [RingCase.say(RingCase.num("LIMIT_PPM")), RingCase.say(RingCase.days_at(_dial["slope"]))])
	_plot.slope = _dial["slope"]
	_plot.doubt = _dial["doubt"]
	_plot.queue_redraw()
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = key == "sort" and "" in _cause.values()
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
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _pick(which: String, cause: String) -> void:
	_cause[which] = cause
	_refresh()


func _nudge(dial: String, by: int) -> void:
	_dial[dial] = clampi(_dial[dial] + by, DIAL_LEAST[dial], DIAL_MOST[dial])
	_refresh()


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"ring_step", [job, RingCase.step_of(GameState)]))


## Sends this player's answer to `question`, unless they have already paid for that one.
func _send(question: String) -> void:
	if _busy or _closing:
		return
	var choice: String = "%s_%s" % [_cause["rooms"], _cause["units"]] if question == "sort" else ""
	var value: int = _dial["slope"] if question == "days" else _dial.get(question, 0)
	var doubt: int = _dial["doubt"] if question == "days" else 0
	var tried: String = "%s %s %d %d" % [question, choice, value, doubt]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"ring_answer", [question, choice, value, doubt, RingCase.step_of(GameState)]), tried)


## The jobs wait while the host answers.
func _ask(request: Callable, tried: String = "") -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	var answer: Variant = await request.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	if tried != "" and answer is Dictionary and answer.get("sound", "") == "bad":
		_wrong[tried] = answer
	_show_answer(answer)
	_refresh()


func _show_answer(answer: Variant) -> void:
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	# A guest can hear back before the new state arrives, so the answer names its step.
	_said_step = maxi(RingCase.step_of(GameState), int(answer.get("step", -1)) if answer is Dictionary else -1)
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


## The last 20 days of the hall's air, and the player's line carried on to the limit.
class Plot extends Control:
	const LEFT: float = 78.0
	const BOTTOM: float = 52.0
	const FROM_DAY: float = -20.0
	const TO_DAY: float = 60.0
	const FROM_PPM: float = 4000.0
	const TO_PPM: float = 11000.0
	const FONT_PX: int = 18
	const LINE := Color("#2f6f8f")
	const LIMIT := Color("#b23a2e")
	const FAINT := Color(0.85, 0.78, 0.62)
	var slope: float = 60.0
	var doubt: float = 1.0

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
		var meets: float = RingCase.days_at(slope)
		var early: float = clampf(meets - doubt, 0.0, TO_DAY)
		var late: float = clampf(meets + doubt, 0.0, TO_DAY)
		if late > early:  # The give or take, as a band on the limit.
			draw_rect(Rect2(at(early, limit) - Vector2(0, 7), Vector2(at(late, limit).x - at(early, limit).x, 14)), Color(LINE, 0.35))
		var log_read: Array[float] = RingCase.log_ppm()
		var start: float = 1.0 - log_read.size()
		var end: float = minf(meets, TO_DAY)
		draw_line(at(start, today + slope * start), at(end, today + slope * end), LINE, 3.0, true)
		for i: int in log_read.size():
			draw_circle(at(start + i, log_read[i] + RingCase.num("WALL_LOW_PPM")), 4.5, RingUI.INK)
		if meets <= TO_DAY:
			draw_circle(at(meets, limit), 6.0, LIMIT)
