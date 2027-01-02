class_name DoorGreaseUI
extends CanvasLayer
## The dome door test (slice 405): both holds side by side, each loss with its
## uncertainty, and the jobs. Only shared readings appear here. Sizes and colours
## are [PLACEHOLDER].

const GROUP: StringName = &"door_grease_screen"
const INK := ScopeTheme.CARD_INK
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
const SOUND_DB: float = -8.0  # [PLACEHOLDER]
const SOUNDS: Dictionary[String, AudioStream] = {
	"hold": preload("res://assets/sounds/door_hold.wav"),
	"grease": preload("res://assets/sounds/door_grease.wav"),
	"wipe": preload("res://assets/sounds/door_wipe.wav"),
	"better": preload("res://assets/sounds/door_better.wav"),
	"unclear": preload("res://assets/sounds/door_unclear.wav"),
}

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _panel: PanelContainer = PanelContainer.new()
var _before: Label
var _after: Label
var _plot: LossPlot = LossPlot.new()
var _hold_label: Label
var _message: Label = PlanBoardUI._label("", PaperTheme.WARN, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _close: Button
var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


## Each hold's loss as a dot with its uncertainty as a bar, on one scale.
class LossPlot extends Control:
	const ROW: float = 34.0
	const NAMES_WIDTH: float = 76.0
	var results: Array[Dictionary] = []

	func _draw() -> void:
		var low: float = 0.0
		var high: float = 0.01
		for one: Dictionary in results:
			low = minf(low, one.loss - one.u)
			high = maxf(high, one.loss + one.u)
		var pad: float = (high - low) * 0.05
		var x: Callable = func(loss: float) -> float: return remap(loss, low - pad, high + pad, NAMES_WIDTH, size.x)
		var zero_x: float = x.call(0.0)
		draw_line(Vector2(zero_x, 0), Vector2(zero_x, size.y), ScopeTheme.CARD_INK_MUTED, 2.0)
		var font: Font = get_theme_default_font()
		var normal_px: int = get_theme_default_font_size()
		var font_size: int = PhoneZoom.drawn(self, normal_px)
		var larger: bool = font_size > normal_px
		var zero_box := Rect2()
		var caps: Array[float] = []
		if larger:
			# Place the label between rows and keep it clear of the ends of the error bars.
			zero_box = PhoneZoom.word_box(font, "0", font_size, Vector2(0, ROW))
			zero_box.position.x = zero_x + 6
		else:
			PhoneZoom.paint_word(self, font, Vector2(zero_x + 6, normal_px * 0.8), "0",
				HORIZONTAL_ALIGNMENT_LEFT, -1, normal_px, ScopeTheme.CARD_INK_MUTED)
		var label_dy: float = normal_px * 0.35
		if larger:
			label_dy = (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		for i: int in results.size():
			var y: float = ROW * (i + 0.5)
			PhoneZoom.paint_word(self, font, Vector2(0, y + label_dy), DoorGreaseUI.line("ui_row_before" if i == 0 else "ui_row_after"),
				HORIZONTAL_ALIGNMENT_LEFT, NAMES_WIDTH, font_size, DoorGreaseUI.INK)
			var from: float = x.call(results[i].loss - results[i].u)
			var to: float = x.call(results[i].loss + results[i].u)
			draw_line(Vector2(from, y), Vector2(to, y), DoorGreaseUI.INK, 4.0)
			for end: float in [from, to]:
				draw_line(Vector2(end, y - 9), Vector2(end, y + 9), DoorGreaseUI.INK, 4.0)
				if larger and y + 11 > zero_box.position.y and y - 11 < zero_box.end.y:
					caps.append(end)
			draw_circle(Vector2(x.call(results[i].loss), y), 8.0, DoorGreaseUI.INK)
		if larger:
			caps.sort()
			for cap: float in caps:
				if cap > zero_box.position.x - 4 and cap < zero_box.end.x + 4:
					zero_box.position.x = cap + 4
			PhoneZoom.paint_word(self, font, zero_box.position + Vector2(0, font.get_ascent(font_size)), "0",
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ScopeTheme.CARD_INK_MUTED)


static func line(key: String) -> String:
	return DoorGrease.line(key)


static func reach_problem(slack: float = 0.0) -> String:
	return DoorGrease.reach_problem(GameState, GameState.local_player_id, slack)


static func hold_key(hours: float) -> String:
	return "hold_%d" % roundi(hours * 60.0)


static func hold_name(hours: float) -> String:
	return Shuttle.span_text(hours)


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(DoorGreaseUI.new())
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
	shade.theme = PaperTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PaperTheme.sheet()
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	PaperTheme.head(_text(column, line("ui_title"), 32, PaperTheme.TITLE_INK), &"door", PaperTheme.HONEY)
	var cards: HBoxContainer = _row(column)
	_before = _text(_card(cards, line("ui_before")))
	_after = _text(_card(cards, line("ui_after")))
	var plot: VBoxContainer = _card(column, line("ui_plot") % SP811.number(DoorGrease.num("K"), 0))
	_plot.custom_minimum_size.y = LossPlot.ROW * 2.0
	plot.add_child(_plot)
	_hold_label = _text(column, line("ui_hold"), SMALL, PaperTheme.INK)
	var times: HBoxContainer = _row(column)
	for hours: float in DoorGrease.holds():
		_button(times, hold_key(hours), hold_name(hours)).pressed.connect(_job.bind(&"door_hold", [hours]))
	var jobs: HBoxContainer = _row(column)
	_button(jobs, "grease", line("ui_grease")).pressed.connect(_job.bind(&"door_grease", []))
	_button(jobs, "wipe", line("ui_wipe")).pressed.connect(_job.bind(&"door_wipe", []))
	var footer: HBoxContainer = _row(column)
	footer.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	GameState.door_changed.connect(_changed)
	GameState.marmalade_changed.connect(_changed)
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	_fit()
	_refresh()
	_message.text = PlayerText.glue(_opening())


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1144.0) - 24.0


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	parent.add_child(row)
	return row


func _card(parent: Control, title: String) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", PaperTheme.card(parent, 14))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	_text(column, title, 26)
	return column


func _text(parent: Control, said: String = "", size: int = SMALL, color: Color = INK) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.custom_minimum_size.y = 56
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


## The first line on the screen: what to do next, or how it came out.
static func _opening() -> String:
	var state: Dictionary = GameState.door_state
	if not (state.get("after", {}) as Dictionary).is_empty():
		return DoorGrease.verdict(state.before, state.after)
	return line("ui_" + GameState.door_stage)


static func hold_text(hold: Dictionary) -> String:
	if hold.is_empty():
		return line("ui_no_hold")
	var out: Dictionary = DoorGrease.result(hold)
	var said: String = line("ui_reads") % [Shuttle.span_text(hold.hours),
		SP811.number(hold.p1, 2), SP811.number(hold.t1, 1), SP811.number(hold.p2, 2), SP811.number(hold.t2, 1)]
	said += "\n" + line("ui_fixed") % [SP811.number(DoorGrease.num("T_REF"), 0), SP811.number(out.first, 3), SP811.number(out.second, 3)]
	said += "\n" + line("ui_loss") % [SP811.number(out.loss, 3), SP811.number(out.u, 3)]
	if out.loss <= out.u:
		said += "\n" + line("ui_unsure")
	return said


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var stage: String = GameState.door_stage
	if stage == "":
		close()
		return
	var state: Dictionary = GameState.door_state
	var focused: Control = get_viewport().gui_get_focus_owner()
	var index: int = PadPlace.button_index(_stops, focused)
	_before.text = PlayerText.glue(hold_text(state.get("before", {})))
	_after.text = PlayerText.glue(hold_text(state.get("after", {})))
	_plot.results.clear()
	for key: String in ["before", "after"]:
		if not (state.get(key, {}) as Dictionary).is_empty():
			_plot.results.append(DoorGrease.result(state[key]))
	_plot.queue_redraw()
	(_plot.get_parent().get_parent() as Control).visible = not _plot.results.is_empty()
	_hold_label.visible = stage != "done"
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.disabled = false
		button.visible = stage == "held" if key == "grease" else stage == "greased" if key == "wipe" else stage != "done"
		if button.visible:
			_stops.append(button)
	_stops.append(_close)
	if focused not in _stops:
		_stops[clampi(index, 0, _stops.size() - 1)].grab_focus()


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button in _stops and not button.disabled else null


## The jobs wait while the host answers. The step says which screen the player acted on.
func _job(action: StringName, args: Array) -> void:
	if _busy or _closing:
		return
	_busy = true
	for button: Button in _buttons.values():
		button.disabled = true
	var step: int = GameState.door_state.get("step", 0)
	var answer: Variant
	match action:
		&"door_hold":
			answer = await FarmCommands.request(&"door_hold", args + [step])
		&"door_grease":
			answer = await FarmCommands.request(&"door_grease", [step])
		&"door_wipe":
			answer = await FarmCommands.request(&"door_wipe", [step])
	if _closing or not is_inside_tree():
		return
	_busy = false
	_message.text = PlayerText.glue(WellUI.said_by(answer))
	if answer is Dictionary and SOUNDS.has(answer.get("sound", "")):
		_sound.stream = SOUNDS[answer.sound]
		_sound.play()
	_refresh()


var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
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
