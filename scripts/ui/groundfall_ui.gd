class_name GroundfallUI
extends CanvasLayer
## The laundry pod's hatch (slice 416): meeting Tamsin, the Air Card, and a word with the
## four once they have camped. Only shared readings appear here, and talking at the camp
## changes nothing. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"groundfall_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const PPM_STEPS: Array[int] = [-1000, -100, -10, 10, 100, 1000]
const PPM_MOST: int = 9990
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	"page": preload("res://assets/sounds/door_wipe.wav"),
	"read": preload("res://assets/sounds/door_hold.wav"),
	"good": preload("res://assets/sounds/door_better.wav"),
	"bad": preload("res://assets/sounds/door_unclear.wav"),
}

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
## Wrong answers this player has paid for, with what was said. Pressing one again is free.
var _wrong: Dictionary[String, Dictionary] = {}
## Already camped when the screen opened, so it greets instead of showing the landing.
var _camped_before: bool = false
var _choice: String = ""
var _ppm: int = -1
var _panel: PanelContainer = PanelContainer.new()
var _title: Label
var _talk: Control
var _said: Label
var _card_page: Control
var _true: Dictionary[String, Label] = {}
var _shown: Dictionary[String, Label] = {}
var _fit_part: Control
var _why_part: Control
var _ppm_label: Label
var _result: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return GroundfallCase.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return GroundfallCase.reach_problem(GameState, GameState.local_player_id, slack)


static func person_name(who: String) -> String:
	return line("people/" + who)


## Who the local player stands nearest to at the camp.
static func nearest_person() -> String:
	return GroundfallCamp.person_near(ClaimCase.foot_of(GameState, GameState.local_player_id))


## What E does here now.
static func verb() -> String:
	match GameState.groundfall_stage:
		"called":
			return line("verb_called")
		"landed":
			return line("verb_talk") % person_name(nearest_person())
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
	scene.add_child(GroundfallUI.new())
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
	_build_card(column)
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
	_camped_before = GameState.groundfall_stage == "landed"
	if _camped_before:
		_say(nearest_person())
	_fit()
	_refresh()
	_message.text = PlayerText.glue(_opening())


## The hatch before the card, and the camp after it: one page of talk.
func _build_talk(parent: Control) -> void:
	var page: VBoxContainer = _column(parent, 12)
	_talk = page
	_said = _text(_card(page), "", BODY)
	_button(page, "meet", line("ui_meet")).pressed.connect(_step.bind("meet"))
	var people: HBoxContainer = _row(page)
	for who: String in GroundfallCase.PEOPLE:
		_button(people, who, person_name(who)).pressed.connect(_say.bind(who))


func _build_card(parent: Control) -> void:
	var page: HBoxContainer = _row(parent)
	_card_page = page
	var left: VBoxContainer = _card(page)
	_text(left, line("ui_head") % SP811.number(GroundfallCase.num("LIMIT_PPM"), 0), BODY)
	var table: GridContainer = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override(&"h_separation", 12)
	table.add_theme_constant_override(&"v_separation", 4)
	left.add_child(table)
	for head: String in ["what", "true", "shown"]:
		_text(table, line("ui_col_" + head), SMALL, ScopeTheme.CARD_INK_MUTED)
	for what: String in GroundfallCase.reads_all():
		_text(table, line("ui_row_" + what))
		_true[what] = _text(table)
		var cell: HBoxContainer = _row(table)
		cell.custom_minimum_size.y = 46
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_shown[what] = _text(cell)
		_shown[what].size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_button(cell, what, line("ui_take"), 46).pressed.connect(_step.bind(what))
	_text(left, line("ui_doubt") % SP811.number(GroundfallCase.num("U_READ_PPM"), 0), SMALL, ScopeTheme.CARD_INK_MUTED)
	var right: VBoxContainer = _column(page, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result = _text(right, "", BODY, ScopeTheme.INK)
	_fit_part = _column(right, 8)
	_text(_fit_part, line("ui_fit"), SMALL, ScopeTheme.INK)
	for choice: String in GroundfallCase.FITS:
		var pick: Button = _button(_fit_part, choice, line("ui_" + choice))
		pick.toggle_mode = true
		pick.pressed.connect(_pick.bind(choice))
	_ppm_label = _text(_fit_part, "", BODY, ScopeTheme.INK)
	var steps: HBoxContainer = _row(_fit_part)
	steps.add_theme_constant_override(&"separation", 6)
	for by: int in PPM_STEPS:
		_button(steps, "ppm_%d" % by, SP811.number(by, 0) if by < 0 else "+" + SP811.number(by, 0)).pressed.connect(_nudge.bind(by))
	_button(_fit_part, "send", line("ui_fit_send")).pressed.connect(_send_fit)
	_why_part = _column(right, 8)
	_text(_why_part, line("ui_why"), SMALL, ScopeTheme.INK)
	for why: String in GroundfallCase.WHYS:
		_button(_why_part, why, line("ui_why_" + why)).pressed.connect(_answer.bind("why", why))
	for part: Control in [_fit_part, _why_part]:
		_text(part, line("ui_cost") % SP811.number(GroundfallCase.num("WRONG_H"), 0), SMALL, ScopeTheme.INK)
	_button(right, "sign", line("ui_sign")).pressed.connect(_step.bind("sign"))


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
	if not _busy:
		_refresh()


## The first line on the screen: what to do next. Talk pages say it all above.
static func _opening() -> String:
	match GameState.groundfall_stage:
		"called", "landed":
			return ""
		"read":
			return line("ui_met")
		"solved" when not GroundfallCase.has_read(GameState.groundfall_state, "here") or not GroundfallCase.has_read(GameState.groundfall_state, "card"):
			return line("ui_solved_unread")
	return line("ui_" + GameState.groundfall_stage)


static func _lines(key: String) -> String:
	return "\n".join(PackedStringArray(DataManager.get_value(GroundfallCase.TABLE, key, [])))


static func _ppm_text(ppm: float) -> String:
	return line("ui_ppm") % SP811.number(ppm, 0)


## What the card's "Really" column can say: the bottles' labels, and our air once corrected.
static func true_text(what: String) -> String:
	match what:
		"shelter":
			return line("ui_ppm") % GroundfallCase.band_text(GroundfallCase.as_gain()) if int(GameState.groundfall_state.get("air", 0)) > 0 else line("ui_unknown")
		"zero":
			return _ppm_text(0.0)
		"span":
			return line("ui_span_true") % [SP811.number(GroundfallCase.num("SPAN_PPM"), 0), SP811.number(GroundfallCase.bottle_doubt(), 0)]
	return line("ui_blank")


static func shown_text(what: String) -> String:
	if what in GroundfallCase.PRESSURE_READS:
		return line("ui_kpa") % SP811.number(GroundfallCase.kpa(what), 0)
	return _ppm_text(GroundfallCase.shown_ppm(what))


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.groundfall_stage
	if stage == "":
		close()
		return
	var state: Dictionary = GameState.groundfall_state
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	var talking: bool = stage == "called" or stage == "landed"
	_title.text = line("ui_title_hatch" if stage == "called" else "ui_title_camp" if stage == "landed" else "ui_title")
	_talk.visible = talking
	_card_page.visible = not talking
	if stage == "called":
		_said.text = PlayerText.glue(_lines("ui_hatch"))
	elif stage == "landed" and not _camped_before:
		_camped_before = true
		_said.text = PlayerText.glue(_lines("ui_landed"))
	if _ppm < 0 and GroundfallCase.has_read(state, "shelter"):
		_ppm = roundi(GroundfallCase.shown_ppm("shelter"))
	for what: String in GroundfallCase.reads_all():
		_true[what].text = PlayerText.glue(true_text(what))
		_shown[what].text = PlayerText.glue(shown_text(what))
		_shown[what].visible = GroundfallCase.has_read(state, what)
	var can_fit: bool = stage in ["read", "spanned"] and GroundfallCase.has_read(state, "span")
	_fit_part.visible = can_fit
	_why_part.visible = stage == "solved" and GroundfallCase.has_read(state, "here") and GroundfallCase.has_read(state, "card")
	_result.visible = stage in ["solved", "explained"]
	_result.text = PlayerText.glue(line("ui_result") % GroundfallCase.band_text(GroundfallCase.as_gain()))
	_ppm_label.text = PlayerText.glue(line("ui_result") % SP811.number(_ppm, 0))
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = key == "send" and _choice == ""
		if key == "meet":
			button.visible = stage == "called"
		elif key in GroundfallCase.PEOPLE:
			button.visible = stage == "landed"
		elif key in GroundfallCase.reads_all():
			button.visible = not talking and not GroundfallCase.has_read(state, key)
		elif key in GroundfallCase.WHYS:
			button.visible = _why_part.visible
		elif key == "sign":
			button.visible = stage == "explained"
		else:
			button.visible = can_fit
		if key in GroundfallCase.FITS:
			button.set_pressed_no_signal(key == _choice)
			button.text = line("ui_picked" if key == _choice else "ui_not_picked") % line("ui_" + key)
		if button.visible and not button.disabled:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


## A line from one of the four. Only this player hears it.
func _say(who: String) -> void:
	_said.text = PlayerText.glue(VoteCase.daily_line(GameState, who, GameClock.get_day_index()))


func _pick(choice: String) -> void:
	_choice = choice
	_refresh()


func _nudge(by: int) -> void:
	_ppm = clampi(_ppm + by, 0, PPM_MOST)
	_refresh()


func _step(job: String) -> void:
	_ask(FarmCommands.request.bind(&"groundfall_step", [job, _card_step()]))


func _send_fit() -> void:
	_answer("fit", _choice, _ppm)


## The count of readings is part of the answer, since a new reading can change the hint.
func _answer(question: String, choice: String, ppm: int = 0) -> void:
	if _busy or _closing:
		return
	var tried: String = "%s %s %d %d" % [question, choice, ppm, GameState.groundfall_state.get("reads", []).size()]
	if _wrong.has(tried):
		_show_answer(_wrong[tried])
	else:
		_ask(FarmCommands.request.bind(&"groundfall_answer", [question, choice, ppm, _card_step()]), tried)


## Which card the player acted on: the host refuses a press on an older one.
func _card_step() -> int:
	return int(GameState.groundfall_state.get("step", 0))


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
