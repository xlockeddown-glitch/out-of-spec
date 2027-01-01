class_name DailyDialUI
extends CanvasLayer

const D := preload("res://scripts/quest/daily_dials.gd")
const PAPER := Color("#fff0ce")
const INK := Color("#49303a")
const RED := Color("#c84332")
var dial: Dictionary
var day: int
var answers: Array[int]
var buttons: Array[Button] = []
var note := ScopeTheme.label("", INK, 24)
var face := Control.new()
var written: bool
var _close: Button
var _busy: bool
var _before: Control
var _blocked: bool
var _held: Dictionary[int, int] = {}

static func open_for(parent: Node, id: String) -> void:
	if QuestsUI.other_panel_open(parent.get_tree()) or not D.is_open(GameState, id):
		return
	var page := DailyDialUI.new()
	page.name = "DailyDialUI"
	page.dial = D.row(id)
	parent.add_child(page)

func _ready() -> void:
	layer = 90
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(host)
	var shell := FieldPanel.build(host, dial.title, 950, true, &"dial", PaperTheme.HONEY)
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(PAPER, ScopeTheme.GOLD, 4, 24, 20))
	shell.body.add_child(paper)
	var row := FieldPanel.side_by_side(paper)
	face.custom_minimum_size = Vector2(456, 496)
	face.focus_mode = Control.FOCUS_ALL
	face.draw.connect(_draw_face)
	row.add_child(face)
	var column := FieldPanel.stack(row, 15)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(ScopeTheme.label(D.line("question"), INK, 29))
	for i: int in 3:
		var button := ScopeTheme.button("", 32)
		button.add_theme_font_override(&"font", NotebookUI.hand_font())
		button.custom_minimum_size.y = 66
		button.pressed.connect(_choose.bind(i))
		column.add_child(button)
		buttons.append(button)
	note.custom_minimum_size.y = 134
	column.add_child(note)
	_close = shell.close_key(SideCase.words("close"), queue_free)
	GameState.farm_loaded.connect(queue_free)
	GameState.dials_changed.connect(_sync)
	_turn(GameClock.get_day_index())

func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_inside_tree() and _before.is_visible_in_tree():
		_before.grab_focus()

func _turn(today: int) -> void:
	day = today
	answers = D.choices(GameState.world_seed, dial, day)
	written = false
	note.text = ""
	for i: int in 3:
		buttons[i].text = PlayerText.glue(D.number(dial, answers[i]) + " " + dial.unit)
		buttons[i].disabled = false
	face.grab_focus()
	_sync()
	face.queue_redraw()

func _sync() -> void:
	if not written and GameState.dial_days.get(GameState.local_player_id, {}).get(dial.id, -1) == day:
		_finish(D.line("again"))

func _finish(words: String) -> void:
	written = true
	note.text = words
	face.grab_focus()
	for button: Button in buttons:
		button.disabled = true
	face.queue_redraw()

func _process(_delta: float) -> void:
	if GameClock.get_day_index() > day:
		_turn(GameClock.get_day_index())
		note.text = D.line("fresh")

func _choose(index: int) -> void:
	if _busy or written:
		return
	_busy = true
	var asked: int = day
	var reply: Variant = await FarmCommands.request(&"read_dial", [dial.id, day, answers[index]])
	_busy = false
	if asked != day or not is_inside_tree():
		return
	if reply is Dictionary and reply.has("today"):
		_turn(reply.today)
	if reply is Dictionary and reply.ok:
		_finish(reply.line)
	else:
		note.text = reply.get("line", reply.get("reason", "")) if reply is Dictionary else str(reply)

func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or (event is InputEventKey and event.physical_keycode == KEY_F11):
		return
	if event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		var old: int = _held.get(event.axis, 0)
		if absf(event.axis_value) < DialUI.STICK_REST:
			_held.erase(event.axis)
		if absf(event.axis_value) < DialUI.STICK_PUSH or old == signf(event.axis_value):
			return
		_held[event.axis] = int(signf(event.axis_value))
	var focus: Control = get_viewport().gui_get_focus_owner()
	var stops: Array[Control] = []
	if not written:
		stops.append_array(buttons)
	stops.append(_close)
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
	elif event.is_action_pressed(&"ui_accept") and focus in stops:
		(focus as Button).pressed.emit()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next", false, true):
		stops[posmod(stops.find(focus) + 1, stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		stops[posmod(stops.find(focus) - 1 if focus in stops else -1, stops.size())].grab_focus()

func _text(at: Vector2, words: String, px: int) -> void:
	face.draw_string(NotebookUI.hand_font(), at + Vector2(-70, px * 0.34), words, HORIZONTAL_ALIGNMENT_CENTER, 140, px, INK)

func _draw_face() -> void:
	var center := Vector2(222, 198)
	face.draw_circle(center + Vector2.DOWN * 5, 196, INK, true, -1, true)
	face.draw_circle(center, 196, ScopeTheme.GOLD, true, -1, true)
	face.draw_circle(center, 181, Color("#fffae9"), true, -1, true)
	var last: int = D.last(dial)
	for i: int in last + 1:
		var way := Vector2.from_angle(PressureDial.angle_for(i, last))
		var big: bool = i % D.DIVISION == 0
		face.draw_line(center + way * (100 if big else 110), center + way * 124, INK, 9 if big else 5, true)
		if big:
			_text(center + way * 152, D.number(dial, i), 32)
	_text(center + Vector2.DOWN * 105, dial.unit, 30)
	var angle: float = PressureDial.angle_for(D.reading(GameState.world_seed, dial, day), last)
	var tip: Vector2 = center + Vector2.from_angle(angle) * 106
	face.draw_line(center, tip, RED, 14, true)
	face.draw_circle(tip, 7, RED, true, -1, true)
	face.draw_circle(center, 22, INK, true, -1, true)
	face.draw_circle(center, 12, ScopeTheme.GOLD, true, -1, true)
	_text(Vector2(76, 450), D.line("book"), 29)
	face.draw_style_box(ScopeTheme.box(Color("#ebd1a1"), PAPER, 0, 24), Rect2(144, 410, 287, 80))
	var strip: Array[int] = D.book(GameState.world_seed, dial, day, written)
	for i: int in strip.size():
		if strip[i] >= 0:
			face.draw_circle(Vector2(167 + i * 40, 479 - 58.0 * strip[i] / last), 9, RED if i == 6 else INK, true, -1, true)
