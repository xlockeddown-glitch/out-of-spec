class_name BreakfastUI
extends CanvasLayer
## Pim's galley log. The readings and the verdict follow the farm. How far the player has come with the
## two screws, and the reply to a wrong answer, belong to this screen.

const GROUP: StringName = &"breakfast_screen"
## The page is drawn larger on a small window, so its 60 unit keys stay 48 pixels tall.
const PIXELS_PER_UNIT := 0.8
const PANEL := Vector2(1080, 470)
const HOLD_MS := 450
const Pictures := preload("res://scripts/ui/hand_pictures.gd")

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _day := -1
var _stage := ""
## How many of the spare's two screws are right: first the day ring, then the rate.
var _turned := 0
var _drawn := []
var _hold_until := 0
var _pushed: Dictionary[int, bool] = {}
var _shade := ColorRect.new()
var _panel := PanelContainer.new()
var _intro: Label
var _readings: Array[Label] = []
var _relay: Label
var _message: Label
## Where a HandWork on this page says what went wrong.
var _shell := {}
var _close: Button
var _map: Button
var _answers := VBoxContainer.new()
var _stops: Array[Button] = []


static func line(key: String) -> String:
	return BreakfastCase.line(key)


static func near(slack: float = 0.0) -> bool:
	return BreakfastCase.has_log(GameState) and BreakfastCase.reach_problem(
		GameState, GameState.local_player_id, BreakfastCase.KEEPER, slack) == ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not near():
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(BreakfastUI.new())
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	_shade.color = Color(0.08, 0.05, 0.08, 0.68)
	_shade.add_to_group(QuestsUI.MODAL_GROUP)
	_shade.theme = ScopeTheme.theme()
	_shade.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	add_child(_shade)
	_panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(ScopeTheme.SHADOW, ScopeTheme.ENAMEL_LIP, 4, 18, 16))
	_shade.add_child(_panel)
	# Give wrapping labels a width before their first height request reaches the panel.
	var space := Control.new()
	_panel.add_child(space)
	var column := VBoxContainer.new()
	space.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override(&"separation", 10)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 10)
	column.add_child(header)
	_label(header, line("title"), ScopeTheme.INK, 30)
	_map = _button(header, "", _ask_about_map)
	var ring := ScopeTheme.focus_box()
	ring.shadow_size = 0
	_map.add_theme_stylebox_override("focus", ring)
	_close = _button(header, line("close"), close)
	_close.custom_minimum_size.x = 140
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 16)
	column.add_child(body)
	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paper.add_theme_stylebox_override(&"panel", ScopeTheme.box(ClockUI.PAPER, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	body.add_child(paper)
	var log_book := VBoxContainer.new()
	log_book.alignment = BoxContainer.ALIGNMENT_CENTER
	log_book.add_theme_constant_override(&"separation", 10)
	paper.add_child(log_book)
	_intro = _label(log_book, line("intro"), ClockUI.INK)
	for index: int in 2:
		_readings.append(_label(log_book, BreakfastCase.reading(index), ClockUI.GREEN))
	_relay = _label(log_book, "", ClockUI.RUST)
	var work := VBoxContainer.new()
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.alignment = BoxContainer.ALIGNMENT_CENTER
	work.add_theme_constant_override(&"separation", 10)
	body.add_child(work)
	_answers.add_theme_constant_override(&"separation", 10)
	work.add_child(_answers)
	_message = _label(work, "", ScopeTheme.AMBER)
	_shell.note = _message
	get_viewport().size_changed.connect(_fit)
	GameState.breakfast_changed.connect(_refresh)
	GameState.curios_changed.connect(_refresh)
	GameState.side_changed.connect(_refresh)
	GameClock.day_started.connect(_new_day)
	GameClock.guest_time_shown.connect(_new_day)
	_fit()
	_refresh()


func _label(parent: Control, words: String, color: Color, size_px: int = 20) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(words), color, size_px)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, words: String, action: Callable) -> Button:
	var button := PlanBoardUI._button(PlayerText.glue(words))
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", 22)
	button.custom_minimum_size.y = 60
	button.pressed.connect(action)
	parent.add_child(button)
	_stops.append(button)
	return button


func _fit() -> void:
	if not is_inside_tree():
		return
	var zoom := maxf(1.0, PIXELS_PER_UNIT / get_viewport().get_screen_transform().get_scale().y)
	_shade.scale = Vector2.ONE * zoom
	_shade.size = get_viewport().get_visible_rect().size / zoom
	_panel.size = PANEL.min(_shade.size - Vector2(16, 16))
	_panel.position = (_shade.size - _panel.size) / 2


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _process(_delta: float) -> void:
	if not near(ClockUI.REACH_SLACK):
		close()
	elif _relay.visible:
		_relay.text = PlayerText.glue(BreakfastCase.relay_words(GameState))  # A friend may come or go.


func _new_day(_index: int = 0) -> void:
	if _day != GameClock.get_day_index():
		_refresh()


func _refresh() -> void:
	if _closing or not is_inside_tree() or _busy:
		return
	_day = GameClock.get_day_index()
	if not BreakfastCase.has_log(GameState):
		close()
		return
	if _stage != GameState.breakfast_stage:
		_message.text = ""
	_stage = GameState.breakfast_stage
	_intro.visible = _stage in ["offered", "read_one"]
	_readings[0].visible = _stage == "read_one"
	_readings[1].visible = _stage in ["read_two", "solved"]
	_relay.visible = _stage == "read_two"
	var asks_map := PimMapQuest.can_ask(GameState) or IceEchoQuest.can_ask(GameState)
	_map.text = IceEchoQuest.line("verb") if IceEchoQuest.can_ask(GameState) else PimMapQuest.line("verb")
	if _drawn == [_stage, _turned, asks_map]:
		return  # News from elsewhere leaves the job in the player's hands alone.
	_drawn = [_stage, _turned, asks_map]
	_map.visible = asks_map
	_hold_until = Time.get_ticks_msec() + HOLD_MS
	for old: Node in _answers.get_children():
		_answers.remove_child(old)
		old.queue_free()
	_stops.clear()
	match _stage:
		"offered", "read_one":
			if _stage == "read_one":
				_message.text = PlayerText.glue(line("counts"))
			_work("signal", _signal)
		"read_two" when _turned < 2:
			var screw: String = ["day", "rate"][_turned]
			_label(_answers, line(screw + "_ask"), ScopeTheme.INK)
			_work(screw, _ring if _turned == 0 else _screw)
		"read_two":
			_label(_answers, BreakfastCase.question(), ScopeTheme.INK)
			for which: String in ["rate", "day"]:
				_button(_answers, BreakfastCase.choice(which), _send.bind(&"", which))
		"solved":
			_message.text = PlayerText.glue(BreakfastCase.verdict())
	if asks_map:
		_stops.append(_map)
	_stops.append(_close)
	_stops[0].grab_focus()


func _work(id: String, art: Callable) -> void:
	HandWork.add_to(self, _answers, BreakfastCase.job(id).merged({"art": art}))


## Ballast's screen: the signal runs along the line and the lamp lights while the dot is under it.
static func _signal(c: HandWork.Bench, value: float) -> void:
	var track := c.size.x - 60
	var lamp := 30 + track * (c.place.x + c.place.y) / 200
	var lit := value >= c.place.x and value <= c.place.y
	Pictures.ground(c, Pictures.BLUE)
	Pictures.bar(c, Vector2(30, 92), Vector2(30 + track, 92), 4, Pictures.CREAM)
	Pictures.bar(c, Vector2(30 + track * c.place.x / 100, 92), Vector2(30 + track * c.place.y / 100, 92), 12, Pictures.LEAF)
	Pictures.dot(c, Vector2(lamp, 42), 26, Pictures.BRASS)
	Pictures.dot(c, Vector2(lamp, 42), 20, Pictures.HEAT if lit else Pictures.INK)
	Pictures.dot(c, Vector2(30 + track * value / 100, 92), 11, Pictures.RED)


static func _ring(c: HandWork.Bench, value: float) -> void:
	_counter(c, value, BreakfastCase.job("day").top, BreakfastCase.number("earth_day_s") + value)


static func _screw(c: HandWork.Bench, value: float) -> void:
	_counter(c, value, BreakfastCase.job("rate").top, BreakfastCase.elapsed("spare_s") - value)


## The dial that turns and the spare's count. No mark shows where to stop, because the relay's count says that.
static func _counter(c: HandWork.Bench, value: float, top: float, count: float) -> void:
	Pictures.ground(c, Pictures.SAND)
	var middle := Vector2(72, 64)
	Pictures.dot(c, middle, 54, Pictures.BRASS)
	Pictures.dot(c, middle, 46, Pictures.CREAM)
	for i: int in 12:
		var ray := Vector2.from_angle(TAU * i / 12)
		c.draw_line(middle + ray * 36, middle + ray * 43, Pictures.INK, 2, true)
	Pictures.bar(c, middle, middle + Vector2.from_angle(TAU * value / top - PI / 2) * 34, 5, Pictures.RED)
	var window := Rect2(150, 30, c.size.x - 170, 68)
	Pictures.ground(c, Pictures.INK, window)
	Pictures.text(c, line("count") % SP811.number(count, 0), window.get_center(), Pictures.CREAM, 36)


## Pim's map is offered from the log too, so an unfinished log never hides it.
func _ask_about_map() -> void:
	var scene := get_parent()
	_closing = true
	scene.remove_child(self)  # first, so this page gives the controls back before the map takes them
	queue_free()
	if IceEchoQuest.can_ask(GameState):
		IceEchoQuest.open(scene, false)
	else:
		PimMapUI.show_page(scene)


## What a HandWork calls when its job is done, and the two answers. Only the signals and the answer go to
## the farm. Turning the spare stays with this page until it is right.
func _send(_action: StringName, what: String) -> void:
	if _busy or _closing or Time.get_ticks_msec() < _hold_until:
		return
	if what in ["day", "rate"] and _turned < 2:
		_turned += 1
		_refresh()
		_message.text = PlayerText.glue(BreakfastCase.turned(what))
		return
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	var reply: Dictionary
	if what == "signal":
		reply = await FarmCommands.request(&"breakfast_read", [_stage])
	else:
		reply = await FarmCommands.request(&"breakfast_answer", BreakfastCase.pair(what))
	if not is_inside_tree() or _closing:
		return
	_busy = false
	for button: Button in _stops:
		button.disabled = false
	_message.text = PlayerText.glue(WellUI.said_by(reply))
	_refresh()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event is InputEventJoypadMotion:
		if absf(event.axis_value) < CurioBenchUI.STICK_REST:
			_pushed.erase(event.axis)
		if absf(event.axis_value) < CurioBenchUI.STICK_PUSH or _pushed.has(event.axis):
			return
		_pushed[event.axis] = true
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var accept := event.is_action_pressed(&"ui_accept")
	if _busy:
		_close.grab_focus()
		if accept and focused == _close:
			close()
		return
	var step := int(event.is_action_pressed(&"ui_focus_next", false, true)) - int(event.is_action_pressed(&"ui_focus_prev", false, true))
	if step == 0:
		step = int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
	if step == 0:
		step = int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
	if step != 0:
		_stops[posmod(_stops.find(focused) + step, _stops.size())].grab_focus()
	elif accept and focused in _stops:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
