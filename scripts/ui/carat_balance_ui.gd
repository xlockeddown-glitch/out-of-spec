class_name CaratBalanceUI
extends CanvasLayer
## The carat balance's screen: pick a stone, match it with brass weights, then level it again in water.
## The second page puts two known weights on the pans, so a player can see how far off the balance is.
## The host checks and writes the weight.

const GROUP: StringName = &"carat_balance_screen"
const SHEET := Vector2(1240, 620)
const BODY: int = 22
const KEY_H: float = 79.0
const INK := NotebookSticker.INK
const MINT := NotebookSticker.COLOURS[5]
const PEACH := NotebookSticker.COLOURS[0]
const HONEY := NotebookSticker.COLOURS[3]
const STICK_PUSH: float = 0.6
const STICK_REST: float = 0.3
## A held key or stick steps once, waits, then runs, and runs faster after a while.
const HOLD_WAIT: float = 0.35
const HOLD_FAST: float = 1.2
const SLOW_STEPS: float = 25.0
const FAST_STEPS: float = 120.0
const LIGHT: String = "Too light"
const HEAVY: String = "Too heavy"
const LEVEL: String = "Level"
const EMPTY: String = "Your gem pouch is empty. Find a rough stone and bring it here."
const AIR_FIRST: String = "Make the beam level with the brass weights first."
const AIR_LEVEL: String = "The stone weighs %s carats. Now put it in the water."
const WATER_LEVEL: String = "The beam is level. You can write the weight on the stone's card."
const DONE: String = "The weight is on the stone's card. The buyer pays more for a weighed stone."
const CHECK_INTRO: String = "One pan holds a known weight of %s and the other holds %s. A good balance is level with the rider at %s."
const CHECK_HELP: String = "Slide the rider until the beam is level to see how far off the balance is."
const AWAY: String = "The carat weights are away for calibration until day %s. You can check the balance with them again when they come back."

var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _busy: bool = false
var _check: bool = false
var _water: bool = false
var _index: int = -1
var _seen: String = ""
var _said: String = ""
var _last_cal_day: int = -1
var _last_at: float = -1.0
var _on: Array[bool] = []
var _card_color: Color = NotebookPaper.PAPER.lightened(0.68)
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _chart := VBoxContainer.new()
var _view := CaratBeam.new()
var _state: Label
var _reading: Label
var _message: Label
var _calibrated: Label
var _density: Label
var _spread: Label
var _tabs: Array[Button] = []
var _close: Button
var _down: Button
var _up: Button
var _next: Button
var _write: Button
var _back: Button
var _pan_row := HBoxContainer.new()
var _rider_row := HBoxContainer.new()
var _stones: Array[Button] = []
var _brass: Array[Button] = []
var _gems: Dictionary[String, Label] = {}
var _pushed: Dictionary[int, int] = {}
var _held: int = 0
var _held_for: float = 0.0
var _owed: float = 0.0
var _finger: bool = false


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or not GameState.is_in_service(CaratBalance.ID) or not _here():
		return false
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(CaratBalanceUI.new())
	return true


static func _here() -> bool:
	return GameState.place_of(GameState.local_player_id) == ZonePresence.DOME


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(ScopeTheme.GLASS_DEEP, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_force_pass_scroll_events = false
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var paper := ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 6, 22, 15)
	paper.border_width_bottom = 10
	_panel.oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	_panel.add_theme_stylebox_override(&"panel", paper)
	shade.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	_panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 14)
	column.add_child(header)
	var title := _text(header, "Carat balance", NotebookPaper.CLOTH_DARK, 42)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for check: bool in [false, true]:
		var tab := _button(header, "check" if check else "stones", "Check the balance" if check else "Weigh a stone", _turn.bind(check))
		tab.toggle_mode = true
		_tabs.append(tab)
	_close = _button(header, "close", "Close", close)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override(&"separation", 14)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 290
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_list)
	_build_middle(body)
	_chart.custom_minimum_size.x = 330
	_chart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chart.add_theme_constant_override(&"separation", 5)
	body.add_child(_chart)
	_message = _text(column, "", ScopeTheme.CARD_OK, 25)
	_calibrated = _text(column, "", INK, 20)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_calibrated.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_viewport().size_changed.connect(_fit)
	# Refit after wrapped text gets its final width.
	_panel.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	GameState.gem_pouch_changed.connect(_refresh)
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)
	_fit()
	_turn(false)
	(_stones[0] if not _stones.is_empty() else _tabs[1]).grab_focus()


func _build_middle(body: Control) -> void:
	var middle := VBoxContainer.new()
	middle.add_theme_constant_override(&"separation", 8)
	body.add_child(middle)
	middle.add_child(_view)
	_view.moved.connect(_changed)
	_state = _text(_view, "", INK, 27)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Paper behind the words, so the post never runs through them.
	_state.add_theme_stylebox_override(&"normal", ScopeTheme.box(_card_color, NotebookPaper.PAPER_EDGE, 1, 8, 1))
	_state.position = Vector2(CaratBeam.HUB.x - 72, 176)
	_state.size = Vector2(144, 38)
	_pan_row.add_theme_constant_override(&"separation", 5)
	middle.add_child(_pan_row)
	for i: int in CaratBalance.brass().size():
		var key := _button(_pan_row, "brass:%d" % i, SP811.number(int(CaratBalance.brass()[i]) / 10.0, 1).trim_suffix(".0"), _brass_pressed.bind(i))
		key.toggle_mode = true
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_paint(key, HONEY, 3)
		_brass.append(key)
	_rider_row.add_theme_constant_override(&"separation", 10)
	middle.add_child(_rider_row)
	_down = _rider_key("down", "Left", -1)
	_reading = _text(_rider_row, "", ScopeTheme.CARD_OK, 29)
	_reading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_up = _rider_key("up", "Right", 1)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 10)
	middle.add_child(actions)
	_next = _button(actions, "next", "Put it in the water", _dip)
	_write = _button(actions, "write", "Write it on the card", _record)
	_back = _button(actions, "back", "Weigh it in air again", _lift)
	for key: Button in [_next, _write, _back]:
		key.add_theme_font_size_override(&"font_size", BODY)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _rider_key(key: String, words: String, by: int) -> Button:
	# A finger or the mouse runs the rider while it is held. Keys and pads press the button once.
	var button := _button(_rider_row, key, words, func() -> void:
		if not _finger:
			_step(by))
	button.custom_minimum_size.x = 120
	button.button_down.connect(func() -> void:
		_finger = true
		_start(by))
	button.button_up.connect(_let_go, CONNECT_DEFERRED)
	return button


func _let_go() -> void:
	_finger = false
	_held = 0


## The canvas is much larger than a phone's window, so the sheet grows to fill it.
func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	var room: Vector2 = (extent - Vector2(24, 24)) / SHEET
	_panel.size = SHEET
	_panel.scale = Vector2.ONE * minf(room.x, room.y)
	_panel.position = (extent - SHEET * _panel.scale) / 2.0


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		queue_free()


func _text(parent: Control, words: String, color: Color = INK, pixels: int = BODY) -> Label:
	var label := NotebookUI._words(PlayerText.glue(words), color, pixels)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _note(parent: Control, words: String) -> Label:
	var note := _text(parent, words, INK, 24)
	note.add_theme_stylebox_override(&"normal", ScopeTheme.box(_card_color, NotebookPaper.PAPER_EDGE, 2, 18, 16))
	return note


func _button(parent: Control, key: String, words: String, action: Callable) -> Button:
	var button := NotebookUI._paper_button(PlayerText.glue(words), NotebookPaper.PAPER, false)
	var focus := ScopeTheme.box(Color.TRANSPARENT, NotebookPaper.CLOTH_DARK, 4, 14, 0)
	focus.draw_center = false
	_paint(button, PEACH if key == "close" else _card_color if key.begins_with("stone:") else HONEY)
	button.add_theme_stylebox_override(&"focus", focus)
	button.custom_minimum_size.y = KEY_H
	button.set_meta(&"station_key", key)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _paint(button: Button, face: Color, side: int = 14) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var selected: bool = state in [&"pressed", &"hover_pressed"]
		var fill: Color = MINT if selected else face
		if state in [&"hover", &"hover_pressed"]:
			fill = fill.lerp(NotebookUI.HIGHLIGHTER, 0.45)
		var style := ScopeTheme.box(fill, ScopeTheme.CARD_OK if selected else NotebookPaper.PAPER_EDGE.darkened(0.16), 4 if selected else 2, 14, 5)
		style.border_width_bottom = 4
		style.content_margin_left = side
		style.content_margin_right = side
		button.add_theme_stylebox_override(state, style)


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


# --- The two pages ---------------------------------------------------------------

func _turn(check: bool) -> void:
	if _busy or _closing:
		return
	_check = check
	for i: int in _tabs.size():
		_tabs[i].set_pressed_no_signal((i == 1) == check)
	_reset()
	_refresh()


## Back to the start of a weighing. A weighed stone gets its brass weights back.
func _reset() -> void:
	_said = ""
	_water = false
	_held = 0
	_view.rider = CaratBalance.num("rider_low")
	var left: int = int(_row().carat_tenths) if not _check and Gems.weighed(_row()) else 0
	_on.clear()
	for tenths: int in CaratBalance.brass():
		_on.append(tenths <= left)
		left -= tenths if tenths <= left else 0


## Builds the stones and the chart again, and keeps the focus where it was.
func _refresh() -> void:
	if _busy or _closing:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var key: String = str(focused.get_meta(&"station_key", "")) if focused != null and _panel.is_ancestor_of(focused) else ""
	_clear(_list)
	_stones.clear()
	if _check:
		var brass: int = CaratBalance.num("check_brass_pan")
		var other: int = CaratBalance.num("check_stone_pan")
		_note(_list, CHECK_INTRO % [CaratBalance.carats(brass), CaratBalance.carats(other), CaratBalance.carats(brass - other)])
	else:
		_list_stones()
	_draw_chart()
	_update()
	if key != "" and (not is_instance_valid(focused) or not focused.is_inside_tree()):
		for button: Button in _stones:
			if button.get_meta(&"station_key") == key:
				button.grab_focus()
				return
		_tabs[0].grab_focus()


func _list_stones() -> void:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	# A sale or a find can move the picked stone along the pouch.
	if _index < 0 or _index >= rows.size() or Gems.base_stamp(rows[_index]) != _seen:
		var before: String = _seen
		_index = mini(0, rows.size() - 1)
		for i: int in rows.size():
			if Gems.base_stamp(rows[i]) == _seen:
				_index = i
				break
		_seen = Gems.base_stamp(rows[_index]) if _index >= 0 else ""
		if _seen != before:
			_reset()
	for i: int in rows.size():
		var button := _button(_list, "stone:%d" % i, "%s\n%s" % [Gems.label(rows[i]), Gems.carats(rows[i])], _pick.bind(i))
		button.icon = Gems.picture_of(rows[i])
		button.add_theme_constant_override(&"icon_max_width", 64)
		button.add_theme_font_size_override(&"font_size", BODY)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		button.set_pressed_no_signal(i == _index)
		_stones.append(button)
	if rows.is_empty():
		_note(_list, EMPTY)


func _pick(index: int) -> void:
	if _busy or _closing:
		return
	_index = index
	_seen = Gems.base_stamp(_row())
	_reset()
	for i: int in _stones.size():
		_stones[i].set_pressed_no_signal(i == index)
	_draw_chart()
	_update()


func _row() -> Dictionary:
	var rows: Array = Gems.pouch(GameState, GameState.local_player_id)
	return rows[_index] if _index >= 0 and _index < rows.size() else {}


func _draw_chart() -> void:
	_clear(_chart)
	_gems.clear()
	_density = null
	if _check:
		_density = _note(_chart, "")
		return
	if _row().is_empty():
		return
	_density = _text(_chart, "", ScopeTheme.CARD_OK, 30)
	_spread = _text(_chart, "", INK, 20)
	for gem: String in Refractometer.lookalikes(_row().gem):
		_gems[gem] = _text(_chart, "", INK, BODY)


## Why there is no reading now, or "".
func _problem() -> String:
	var problem: String = CaratBalance.use_problem(GameState, GameState.local_player_id)
	if problem == "" and _check and GameState.at_oirm.has(CaratBalance.WEIGHTS_ID):
		return AWAY % SP811.integer(int(GameState.at_oirm[CaratBalance.WEIGHTS_ID]))
	return problem


func _changed() -> void:
	_said = ""
	_update()


func _tenths() -> int:
	var sum: int = 0
	for i: int in _on.size():
		sum += int(CaratBalance.brass()[i]) if _on[i] else 0
	return sum


## Where the rider levels the beam now, in thousandths.
func _at() -> float:
	if _check:
		return CaratBalance.level_at(GameState, CaratBalance.num("check_brass_pan") - CaratBalance.num("check_stone_pan"))
	return CaratBalance.stone_level(GameState, _row()) if not _row().is_empty() else -1.0


## How much too heavy the stone's side is, in carats. Zero is level.
func _off() -> float:
	if _check or _water:
		return 0.0 if CaratBalance.is_level(_view.rider, _at()) else (_view.rider - _at()) / 1000.0
	return (int(_row().carat_tenths) - _tenths()) / 10.0


## Everything that follows the weights and the rider.
func _update() -> void:
	var problem: String = _problem()
	var row: Dictionary = _row()
	var ready_now: bool = problem == "" and (_check or not row.is_empty())
	var riding: bool = _check or _water
	var off: float = _off() if ready_now else 0.0
	var level: bool = ready_now and is_zero_approx(off)
	_last_at = _at()
	_last_cal_day = GameState.get_sensor(CaratBalance.ID).last_cal_day
	_view.sliding = riding
	_view.wet = _water
	_view.known = _check
	_view.picture = Gems.picture_of(row) if not _check and not row.is_empty() else null
	_view.brass.clear()
	for i: int in _on.size():
		_brass[i].set_pressed_no_signal(_on[i])
		if _on[i]:
			_view.brass.append(int(CaratBalance.brass()[i]))
	if _check:
		_view.brass.append(roundi(CaratBalance.num("check_brass_pan") / 100.0))
	_view.tip(off)
	# In air the words are about the brass weights. In water they are about the rider's side.
	var light: bool = off < 0.0 if riding else off > 0.0
	_state.text = "" if not ready_now else LEVEL if level else LIGHT if light else HEAVY
	_pan_row.visible = not riding
	_rider_row.visible = riding
	_next.visible = not riding
	_write.visible = _water
	_back.visible = _water
	_reading.text = "Rider at %s" % CaratBalance.carats(_view.rider) if problem == "" else TagOut.NO_READING
	_calibrated.text = PlayerText.glue(Refractometer.calibrated_text(GameState, CaratBalance.ID, "balance"))
	var words: String = problem if problem != "" else _said
	if words == "" and ready_now:
		words = _advice(level, light, riding)
	_message.text = PlayerText.glue(words)
	if _density == null:
		return
	if _check:
		_density.text = PlayerText.glue("" if problem != "" else _check_words() if level else CHECK_HELP)
		_density.visible = problem == ""
		return
	_show_fits(row, level and _water)


func _advice(level: bool, light: bool, riding: bool) -> String:
	if not level and riding:
		return "%s. Slide the rider to the %s." % [LIGHT if light else HEAVY, "right" if light else "left"]
	if _check:
		return ""
	if _water:
		var verdict: String = CaratBalance.verdict(_row(), _tenths(), _view.rider)
		return verdict if verdict != "" else WATER_LEVEL
	if level:
		return AIR_LEVEL % SP811.number(_tenths() / 10.0, 1)
	return "%s. %s The brass weights add up to %s carats." % [LIGHT if light else HEAVY,
			"Add a weight." if light else "Take a weight off.", SP811.number(_tenths() / 10.0, 1)]


## The density and the chart. The chart only says what fits once the beam is level in water.
func _show_fits(row: Dictionary, weighed: bool) -> void:
	var tenths: int = _tenths()
	_density.text = PlayerText.glue("Density: %s" % CaratBalance.said(CaratBalance.measured(tenths, _view.rider)) if weighed else "Gem densities")
	var wide: Vector2i = CaratBalance.spread(tenths, _view.rider) if weighed else Vector2i.ZERO
	_spread.text = PlayerText.glue("It could be from %s to %s." % [CaratBalance.said(wide.x), CaratBalance.said(wide.y)] if weighed
			else "These gems look like this stone. Weigh it twice to find its density.")
	for gem: String in _gems:
		var fits: bool = weighed and CaratBalance.fits(gem, tenths, _view.rider)
		_gems[gem].text = "%s\n%s%s" % [Gems.data().gems[gem].name, CaratBalance.range_text(gem), "" if not weighed else "   Fits" if fits else "   Doesn't fit"]
		_gems[gem].add_theme_stylebox_override(&"normal", ScopeTheme.box(MINT if fits else _card_color,
				ScopeTheme.CARD_OK if fits else NotebookPaper.PAPER_EDGE, 3 if fits else 2, 12, 6))


func _check_words() -> String:
	var good: int = CaratBalance.num("check_brass_pan") - CaratBalance.num("check_stone_pan")
	var off: int = _view.rider - good
	var words: String = "The beam is level with the rider at %s. " % CaratBalance.carats(_view.rider)
	if off == 0:
		return words + "That is exactly right."
	words += "That is %s too %s. " % [CaratBalance.carats(absi(off)), "high" if off > 0 else "low"]
	var most: int = roundi(GameState.get_sensor(CaratBalance.ID).mpe * 1000.0)
	if absi(off) <= most:
		return words + "The balance is allowed to be off by up to %s, so you can use it." % CaratBalance.carats(most)
	return words + "The balance is only allowed to be off by %s. Calibrate it at the calibration bench." % CaratBalance.carats(most)


# --- Weighing --------------------------------------------------------------------

func _brass_pressed(i: int) -> void:
	if not _busy and not _closing:
		_on[i] = not _on[i]
		_changed()


func _dip() -> void:
	if _busy or _closing or _problem() != "" or _row().is_empty():
		return
	if not is_zero_approx(_off()):
		_said = AIR_FIRST
		_update()
		return
	_water = true
	_changed()
	_view.grab_focus()


func _lift() -> void:
	if _busy or _closing:
		return
	_water = false
	_changed()
	_brass[0].grab_focus()


func _record() -> void:
	var row: Dictionary = _row()
	if _busy or _closing or row.is_empty():
		return
	if _problem() == "" and not is_zero_approx(_off()):
		_said = CaratBalance.NOT_LEVEL
		_update()
		return
	_busy = true
	_held = 0
	_message.text = "Waiting for the host." if FarmCommands.guest else ""
	var err: String = str(await FarmCommands.request(&"weigh_gem", [_index, Gems.stamp(row), _tenths(), _view.rider]))
	if not is_inside_tree() or _closing:
		return
	_busy = false
	_said = err if err != "" else DONE
	_refresh()


# --- Keys and pad ----------------------------------------------------------------

func _start(by: int) -> void:
	_held = by
	_held_for = 0.0
	_owed = 0.0
	_step(by)


func _step(by: int) -> void:
	if not _busy and not _closing and (_check or _water):
		_view.set_rider(_view.rider + by * CaratBalance.num("rider_step"))


func _process(delta: float) -> void:
	if _closing:
		return
	if not _here() or not GameState.is_in_service(CaratBalance.ID):
		close()
		return
	# The balance drifts, and a guest hears of a calibration from the host.
	if not _busy and (not is_equal_approx(_at(), _last_at) or GameState.get_sensor(CaratBalance.ID).last_cal_day != _last_cal_day
			or (_problem() != "") != (_reading.text == TagOut.NO_READING)):
		_update()
	if _held == 0 or not (_finger or _view.has_focus()):
		_held = 0
		return
	_held_for += delta
	if _held_for < HOLD_WAIT:
		return
	_owed += delta * (FAST_STEPS if _held_for > HOLD_FAST else SLOW_STEPS)
	var whole: int = int(_owed)
	_owed -= whole
	if whole > 0:
		_step(_held * whole)


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _closing or event.is_echo():
		return
	if event is InputEventJoypadMotion:
		if not _fresh_push(event):
			return
	elif event.is_action_released(&"ui_left") or event.is_action_released(&"ui_right"):
		_held = 0
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if _busy:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var push := Vector2i(int(event.is_action_pressed(&"ui_right")) - int(event.is_action_pressed(&"ui_left")),
		int(event.is_action_pressed(&"ui_down")) - int(event.is_action_pressed(&"ui_up")))
	# Shift+Tab also matches ui_focus_next, so ui_focus_prev is checked first.
	var tab: int = -1 if event.is_action_pressed(&"ui_focus_prev") else int(event.is_action_pressed(&"ui_focus_next"))
	if tab != 0:
		var stops: Array[Control] = _stops()
		stops[posmod(stops.find(focused) + tab, stops.size())].grab_focus()
	elif focused == _view and push.x != 0:
		_start(push.x)
	elif push != Vector2i.ZERO:
		_go(focused, push)
	elif event.is_action_pressed(&"ui_accept"):
		if focused is Button and _panel.is_ancestor_of(focused):
			(focused as Button).pressed.emit()
		elif focused == _view:
			(_write if _water else _down).grab_focus()


func _stops() -> Array[Control]:
	var out: Array[Control] = []
	out.append_array(_stones)
	if _view.sliding:
		out.append(_view)
	out.append_array(_brass)
	out.append_array([_down, _up, _next, _write, _back])
	out.append_array(_tabs)
	out.append(_close)
	return out.filter(func(stop: Control) -> bool: return stop.is_visible_in_tree())


## Moves the focus to the nearest stop on that side.
func _go(from: Control, push: Vector2i) -> void:
	if from == null or not _panel.is_ancestor_of(from) or not from.is_visible_in_tree():
		_stops()[0].grab_focus()
		return
	var here: Rect2 = from.get_global_rect()
	var best: Control = null
	var least: float = INF
	for stop: Control in _stops():
		var there: Rect2 = stop.get_global_rect()
		var gap: Vector2 = there.get_center() - here.get_center()
		var ahead: float = gap.dot(Vector2(push))
		# Past this control's own side, so a sideways push never lands in the same column.
		var clear: bool = (there.position.x >= here.end.x - 2.0 or there.end.x <= here.position.x + 2.0) if push.x != 0 \
			else (there.position.y >= here.end.y - 2.0 or there.end.y <= here.position.y + 2.0)
		if stop == from or ahead <= 0.0 or not clear:
			continue
		var far: float = ahead + 2.0 * absf(gap.dot(Vector2(push.y, push.x)))
		if far < least:
			least = far
			best = stop
	if best != null:
		best.grab_focus()


func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var held: int = _pushed.get(motion.axis, 0)
	if absf(motion.axis_value) < STICK_REST:
		_pushed[motion.axis] = 0
		if motion.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X]:
			_held = 0
	elif absf(motion.axis_value) >= STICK_PUSH and held == 0:
		_pushed[motion.axis] = int(signf(motion.axis_value))
		return true
	return false


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
