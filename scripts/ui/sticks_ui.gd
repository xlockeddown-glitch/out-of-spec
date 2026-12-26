class_name SticksUI
extends CanvasLayer
## B Shift's one panel (slice 420): the knocking pipe, everyone and everything in the
## tunnel, and the shift log, which is a book with pages. What a station says and what can be
## done there comes from SticksCase.page(). Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"sticks_screen"
const HATCH: String = "hatch"
const BOOK: String = "book"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	"knock": preload("res://assets/sounds/farm_stamp.wav"),
	"page": preload("res://assets/sounds/door_wipe.wav"),
	"good": preload("res://assets/sounds/door_better.wav"),
}

var station: String = HATCH
## Called once the host has let this player climb down.
var on_enter: Callable
var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _day: int = -1
var _page: int = 0  # The log's open page.
var _panel: PanelContainer = PanelContainer.new()
var _said: Label
var _count: Label
var _message: Label = PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


static func line(key: String) -> String:
	return SticksCase.line(key)


static func reach_problem(where: String = HATCH, slack: float = 0.0) -> String:
	if where == HATCH:
		return SticksCase.reach_problem(GameState, GameState.local_player_id, slack)
	return SticksCase.inside_problem(GameState, GameState.local_player_id)


## What E does at the hatch now.
static func verb() -> String:
	return line("verb_open" if SticksCase.is_open(GameState) else "verb_called")


static func open_for(from: Node, where: String = HATCH, enter: Callable = Callable()) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem(where) != "":
		return false
	var panel := SticksUI.new()
	panel.station = where
	panel.on_enter = enter
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(panel)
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
	_text(column, line("ui_title/" + station), 32, ScopeTheme.INK)
	var card: VBoxContainer = _card(column)
	_said = _text(card, "", BODY)
	if station == BOOK:
		_said.custom_minimum_size.y = 210  # The longest page, so the buttons stay put.
		_count = _text(card, "", SMALL, ScopeTheme.CARD_INK_MUTED)
	for job: String in SticksCase.JOBS:
		_button(column, job, line("ui_job/" + job)).pressed.connect(_step.bind(job))
	var turns: HBoxContainer = _row(column)
	for by: int in [-1, 1]:
		_button(turns, "prev" if by < 0 else "next", line("ui_prev" if by < 0 else "ui_next")).pressed.connect(_turn.bind(by))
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
	GameState.sticks_changed.connect(_changed)
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_fit()
	_refresh()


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
	if reach_problem(station, REACH_SLACK) != "":
		close()
	elif station == BOOK and not _busy and _day != GameClock.get_day_index():
		_message.text = ""
		_refresh()


func _changed() -> void:
	if not _busy:
		_refresh()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	_day = GameClock.get_day_index()
	var page: Dictionary = SticksCase.page(GameState, station, _day)
	var reading: bool = _reading(page)
	var last: int = SticksCase.log_pages().size() - 1
	_said.text = PlayerText.glue(SticksCase.log_text(_page) if reading else str(page.said))
	if _count != null:
		_count.visible = reading
		_count.text = PlayerText.glue(line("ui_page") % [SP811.number(_page + 1, 0), SP811.number(last + 1, 0)])
		var logged: int = GameState.sticks_state.get("logged_day", -1)
		if logged >= 0 and logged in [_day, _day - 1]:
			_count.text += "     " + line("urn_today" if logged == _day else "urn_yesterday")
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = false
		if key == "prev":
			button.visible = reading and _page > 0
		elif key == "next":
			button.visible = reading and _page < last
		else:
			# The last page counts the log as read. The button is only for when that was refused.
			button.visible = key in page.jobs and (key != "read" or _page == last)
		if button.visible:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## True while the log lies open: Wendell lets people read it once they have met Aggie.
func _reading(page: Dictionary) -> bool:
	return station == BOOK and str(page.said) == ""


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


func _turn(by: int) -> void:
	if _busy or _closing:
		return
	var last: int = SticksCase.log_pages().size() - 1
	_page = clampi(_page + by, 0, last)
	_message.text = ""
	_play("page")
	if _page == last and "read" in SticksCase.page(GameState, station, GameClock.get_day_index()).jobs:
		_step("read")
	else:
		_refresh()
		if by < 0 and _page == 0 or by > 0 and _page == last:
			_stops[0].grab_focus()


## The buttons wait while the host answers.
func _step(job: String) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	var step: int = GameState.sticks_state.get("step", 0)
	if job == "log":
		step = _day
		var mode: int = MinigameSettings.mode()
		if mode != MinigameSettings.Mode.OFF:
			var gauge: HoldTheReading = preload("res://ui/minigames/hold_the_reading.tscn").instantiate()
			add_child(gauge)
			gauge.skip_hint = line("urn_skip")
			gauge.result_line = line("urn_result")
			var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id, MinigameScore.HOLD_SKILL)
			gauge.play(share, mode, SticksCase.gauge_seed(GameState.world_seed, step), line("urn_subject"))
			await gauge.finished
			gauge.queue_free()
			if _closing:
				return
	var answer: Variant = await FarmCommands.request(&"sticks_step", [job, step])
	if _closing or not is_inside_tree():
		return
	_busy = false
	if job == "enter" and answer is Dictionary and answer.get("ok", false):
		if on_enter.is_valid():
			on_enter.call()
		close()
		return
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	if answer is Dictionary:
		_play(str(answer.get("sound", "")))
	_refresh()


func _play(sound: String) -> void:
	if SOUNDS.has(sound):
		_sound.stream = SOUNDS[sound]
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
