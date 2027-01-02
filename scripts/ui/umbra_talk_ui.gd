class_name UmbraTalkUI
extends UmbraPage

var _who: int
var _ask := -1
var _title: Label
var _speech: Label
var _hint: Label
var _unit: Label
var _cost: Label
var _dial: HBoxContainer
var _wheels: CurioWheels
var _paper: HBoxContainer
var _cover: Label
var _moon: Control
var _diameter: float
var _until: float


static func open_for(from: Node, who: int) -> bool:
	if who not in [UmbraQuests.HESTER, UmbraQuests.BOARD] or not UmbraQuests.opened(GameState):
		return false
	var page := UmbraTalkUI.new()
	page._who = who
	if not _open(page, from):
		return false
	page._send(page._request.bind(who))
	return true


func _spot() -> Vector2:
	return UmbraQuests.spot(_who)


func _harmless() -> Button:
	if _dial.visible:
		return _wheels.keys[0]
	return _buttons.name if _buttons.name.visible else _buttons.close


## Slice 571: beside Close, the way over to an everyday talk with Hester.
func _ready() -> void:
	super()
	if _who == UmbraQuests.HESTER:
		var talk: Button = _button(_message.get_parent(), "talk", UmbraTalk.value("just"), _to_talk)
		talk.size_flags_horizontal = Control.SIZE_SHRINK_END
		talk.custom_minimum_size.x = _layout.close_width
		talk.get_parent().move_child(talk, _buttons.close.get_index())
		_order()


func _build(column: VBoxContainer) -> void:
	_title = PaperTheme.head(_text(column, UmbraQuests.words("board_title") if _who == UmbraQuests.BOARD else NpcFigure.NAMES["hester"], _layout.title), &"moon", PaperTheme.LILAC)
	GameState.farm_loaded.connect(close)
	var name_key: Button = _button(column, "name", NpcFigure.NAMES["hester"], func() -> void: pass)
	name_key.flat = true
	name_key.add_theme_font_override(&"font", NotebookUI.hand_font())
	name_key.add_theme_font_size_override(&"font_size", _layout.title + 8)
	for part: StringName in [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
		name_key.add_theme_color_override(part, PaperTheme.TITLE_INK)
	_speech = _text(column, "")
	_hint = _text(column, "", _layout.text, PaperTheme.WARN)
	_paper = _row(column)
	_moon = Control.new()
	_moon.custom_minimum_size = Vector2.ONE * 126.0
	_paper.add_child(_moon)
	_moon.draw.connect(_draw_moon)
	var tray: VBoxContainer = _column(_paper)
	var sizes: HBoxContainer = _row(tray)
	for km: float in DataManager.get_value(UmbraCase.TABLE, "society/moons", []):
		_button(sizes, str(km), UmbraQuests.words("paper").format({"km": SP811.number(km, 1)}), _lay.bind(km))
	_cover = _text(tray, "")
	_dial = _row(column)
	_set_wheels(2 if UmbraStone.is_open(GameState) else 1)
	_unit = _text(_dial, "", _layout.title)
	_unit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_unit.autowrap_mode = TextServer.AUTOWRAP_OFF  # Or the row gives it the width of one letter.
	_cost = _text(_dial, UmbraQuests.words("cost"))
	_button(column, "card", UmbraEdge.line("card/open"), _to_card)
	_button(column, "report", UmbraQuests.words("report"), _report)


func _set_wheels(decimals: int) -> void:
	if _wheels != null:
		_wheels.queue_free()
		_dial.remove_child(_wheels)
	_wheels = CurioWheels.new({"kind": CurioCase.NOISEMAKER, "decimals": decimals})
	_dial.add_child(_wheels)
	_dial.move_child(_wheels, 0)
	for i: int in _wheels.keys.size():
		_buttons["digit%d" % i] = _wheels.keys[i]
	_order()


## Keep the last digit before Report and Close when a friend finishes Blink.
func _order() -> void:
	for key: String in ["report", "talk", "close"]:
		if _buttons.has(key):
			var button: Button = _buttons[key]
			_buttons.erase(key)
			_buttons[key] = button


func _draw_moon() -> void:
	var center: Vector2 = _moon.size / 2.0
	_moon.draw_circle(center, 60.0, ScopeTheme.AMBER, true, -1.0, true)
	if _diameter > 0.0:
		_moon.draw_circle(center, 60.0 * _diameter / UmbraSky.num("sky/blur_km"), ScopeTheme.SHADOW, true, -1.0, true)


func _lay(km: float) -> void:
	_diameter = km
	var share: float = 100.0 * pow(km / UmbraSky.num("sky/blur_km"), 2.0)
	_cover.text = PlayerText.glue(UmbraQuests.words("cover").format({"share": SP811.number(share, 1)}))
	_moon.queue_redraw()


func _refresh() -> void:
	var state: Dictionary = GameState.umbra_state
	var next: int = UmbraQuests.question(GameState) if _who == UmbraQuests.HESTER else -1
	var changed: bool = next != _ask
	if changed:
		if next in [UmbraQuests.SPEED, UmbraQuests.SHADE]:
			if _wheels.keys.size() < 5:
				_set_wheels(2)
			if _ask != -1:
				_hold_until = Time.get_ticks_msec() + HOLD_MS
		_ask = next
		_wheels.retry()
		_wheels._clear_digits()
	_speech.text = PlayerText.glue(UmbraQuests.say(GameState, _who))
	_hint.text = UmbraQuests.last_hint(state) if _who == UmbraQuests.HESTER else ""
	_hint.visible = _hint.text != ""
	# A guest can hear the slip before the shared countdown arrives.
	if _hint.visible and _message.text.begins_with(PlayerText.glue(_hint.text)):
		_message.text = ""
	_dial.visible = _ask in [UmbraQuests.LOSS, UmbraQuests.MOON] and UmbraQuests.paired(state)
	if _ask == UmbraQuests.SPEED:
		_dial.visible = not UmbraQuests.reading(state, GameState.world_seed, GameClock.elapsed_days).is_empty()
	elif _ask in [UmbraQuests.SHADE, UmbraQuests.MINUTES]:
		_dial.visible = true
	_buttons.name.visible = _who == UmbraQuests.HESTER and not _dial.visible and (_ask == UmbraQuests.SPEED or UmbraMeters.stage_index(state) >= UmbraCase.ORDER.find("timed"))
	_title.visible = not _buttons.name.visible
	_paper.visible = _dial.visible and _ask == UmbraQuests.MOON
	_buttons["card"].visible = _ask in [UmbraQuests.FLAG, UmbraQuests.GLOBE]
	_buttons.card.text = UmbraWidest.line("globe") if _ask == UmbraQuests.GLOBE else UmbraEdge.line("card/open")
	_buttons["report"].visible = _dial.visible or (_ask == UmbraQuests.MARKS and not UmbraMeters.passed_list(state).is_empty())
	_unit.text = UmbraQuests.words("unit_moon" if _ask == UmbraQuests.MOON else "unit_loss")
	if _ask in [UmbraQuests.SPEED, UmbraQuests.SHADE]:
		_unit.text = UmbraQuests.line("speed_unit" if _ask == UmbraQuests.SPEED else "width_unit")
	var small: bool = _ask == UmbraQuests.MINUTES and get_viewport().get_visible_rect().size.y < 440
	_cost.visible = not small
	# Set every time, so a bigger window or the next question gets the full page back.
	_panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet(8 if small else int(_layout.margin)))
	_message.custom_minimum_size.y = 0 if small else int(_layout.answer_height)
	_speech.add_theme_font_size_override(&"font_size", 18 if small else int(_layout.text))
	if _ask == UmbraQuests.MINUTES:
		_unit.text = UmbraWidest.line("unit")
		_title.visible = not small
		_hint.visible = _hint.visible and (not small or UmbraQuests.waiting(state))
		if _hint.visible and small:
			_dial.hide()
			_buttons.report.hide()
	_off("report", UmbraQuests.waiting(state))
	if changed:
		_harmless().grab_focus()


func _process(delta: float) -> void:
	super(delta)
	# The first wrap can briefly give the panel a taller minimum before it gets its width.
	if _ask == UmbraQuests.MINUTES and _panel.size.y > _panel.get_combined_minimum_size().y + 1.0:
		_panel.reset_size()
	_until -= delta
	if not _closing and _until <= 0.0:
		_until = UmbraMeters.num("look_every_s")
		_changed()


## Hester puts the instrument in front of us.
func _to_card() -> void:
	if _busy or _closing or Time.get_ticks_msec() < _hold_until:
		return
	var open: Callable = UmbraGlobeUI.open_for if _ask == UmbraQuests.GLOBE else UmbraCardUI.open_for
	tree_exited.connect(_hand_on.bind(open, get_parent()), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	close()


func _to_talk() -> void:
	if _busy or _closing or Time.get_ticks_msec() < _hold_until:
		return
	tree_exited.connect(_hand_on.bind(ConversationUI.open_for.bind("hester"), get_parent()), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	close()


func _report() -> void:
	_send(_request.bind(_ask))


func _request(what: int) -> Dictionary:
	var answer: Dictionary
	if what in [UmbraQuests.LOSS, UmbraQuests.MOON, UmbraQuests.SPEED, UmbraQuests.SHADE, UmbraQuests.MINUTES]:
		answer = await FarmCommands.request(&"umbra_answer", [what, _wheels.answer(), 0])
		_wheels.retry()  # The next digit begins a new number.
	else:
		answer = await FarmCommands.request(&"umbra_do", [what])
	var said: String = answer.get("said", WellUI.said_by(answer))
	# The changing prompt and the paid hint already have their own lines.
	if what == UmbraQuests.HESTER and said.begins_with(UmbraQuests.words("hello")):
		said = UmbraQuests.words("hello") + " " + UmbraQuests.words("safety")
	elif answer.get("ok", false) and what in [UmbraQuests.HESTER, UmbraQuests.BOARD, UmbraQuests.MOON, UmbraQuests.MINUTES]:
		said = ""
	elif UmbraQuests.waiting(GameState.umbra_state) and said.begins_with(UmbraQuests.last_hint(GameState.umbra_state)):
		said = ""
	return {"line": said}


func _input(event: InputEvent) -> void:
	var focus := get_viewport().gui_get_focus_owner() as Button
	if not _closing and not _busy and _dial.visible and focus != null:
		if event is InputEventKey and _wheels.type_key(event, focus):
			get_viewport().set_input_as_handled()
			return
		if focus in _wheels.keys:
			var up: int = int(event.is_action_pressed(&"ui_up")) - int(event.is_action_pressed(&"ui_down"))
			if up != 0:
				if not event is InputEventJoypadMotion or _fresh_push(event):
					_wheels.turn(focus, up)
				get_viewport().set_input_as_handled()
				return
	super(event)
	# After a step to the side, a digit goes into the wheel that has the focus.
	if focus != null and focus in _wheels.keys and not focus.has_focus():
		_wheels.moved()
