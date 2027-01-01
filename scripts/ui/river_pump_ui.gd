class_name RiverPumpUI
extends CanvasLayer
## The river pump's panel (slice 389): at the pump, its two dials, speed and
## WD-1 work; at the meter, its digits, the weighed tank and the stopwatch.
## Everything shown comes from RiverPump.view, so a guest sees what the host
## sees and never which gauge lies. Sizes and colours are [PLACEHOLDER].

const GROUP: StringName = &"river_pump_screen"
const PAPER := Color("#fff1d3")
const INK := ScopeTheme.CARD_INK
## A second paper, for a worksheet lying on a card.
const SHEET := Color("#f7e2b8")
const GOOD := Color("#126056")
const WARN := Color("#7a4a00")
## The screen stays open this far past a spot's own reach, so a step aside doesn't shut it.
const REACH_SLACK: float = 1.0
const BODY: int = 24
const SMALL: int = 22
## The tank stopwatch runs this many times faster than real time. [PLACEHOLDER]
const TANK_CLOCK_RATE: float = 10.0
const GAME_SCENE: PackedScene = preload("res://ui/minigames/pump_to_points.tscn")

var _blocked_before: bool
var _focus_before: Control
var _closing := false
var _busy := false
var _panel := PanelContainer.new()
var _header := HBoxContainer.new()
var _column := VBoxContainer.new()
var _body := HBoxContainer.new()
var _message := PlanBoardUI._label("", ScopeTheme.AMBER, SMALL)
var _stops: Array[Button] = []
var _close: Button
var _dials: Array[PressureDial] = []
var _from: Node
var _spot: Vector2 = RiverPump.PUMP_AT
var _at_meter := false
var _playing := false
var _game: PumpToPoints
var _speed_sending := false
var _speed_pending := 0
var _filling := false
var _fill_seconds: float = 0.0
var _fill_on := false
var _fill_speed: int = 0
var _clock_label: Label
var _tank: TankGauge
var _spill_label: Label
## The last view shown (tests read it).
var shown: Dictionary = {}
## On a guest, the host's own view from its last answer. The answer comes before the farm it
## changed does, so this stands in until that arrives (_changed()).
var _ahead: Dictionary = {}


static func line(key: String) -> String:
	return RiverPump.line(key)


## The nearer work spot to `at`.
static func nearer_spot(at: Vector2) -> Vector2:
	if not at.is_finite():
		return RiverPump.PUMP_AT
	return RiverPump.PUMP_AT if at.distance_to(RiverPump.PUMP_AT) <= at.distance_to(RiverPump.METER_AT) else RiverPump.METER_AT


## "" when the local player stands on foot by the nearer spot, or why not.
static func reach_problem(slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(nearer_spot(at)) > RiverPump.REACH_M + slack:
		return line("too_far")
	return ""


static func open_for(from: Node) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree := from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or reach_problem() != "":
		return false
	var screen := RiverPumpUI.new()
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	screen._spot = nearer_spot(at)
	screen._at_meter = screen._spot == RiverPump.METER_AT
	screen._from = from
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.08, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style := PlanBoardUI._panel_style()
	style.bg_color = Color("#243337")
	style.border_color = ScopeTheme.ENAMEL_LIP
	_panel.add_theme_stylebox_override(&"panel", style)
	shade.add_child(_panel)
	_panel.add_child(_column)
	_column.add_child(_header)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 18)
	_column.add_child(_body)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 12)
	_column.add_child(footer)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_message)
	_close = PlanBoardUI._button(line("ui_close"))
	_close.add_theme_font_size_override(&"font_size", BODY)
	_close.custom_minimum_size = Vector2(170, 52)
	_close.set_meta(&"station_key", "close")
	_close.pressed.connect(close)
	footer.add_child(_close)
	get_viewport().size_changed.connect(_fit)
	GameState.river_changed.connect(_changed)
	GameState.downstream_changed.connect(_changed)
	_fit()
	_refresh()


func _fit() -> void:
	var extent := get_viewport().get_visible_rect().size
	# Larger text leaves fewer units: close up the edges so the fullest page still fits.
	(_panel.get_theme_stylebox(&"panel") as StyleBoxFlat).set_content_margin_all(10 if _tight() else 18)
	_column.add_theme_constant_override(&"separation", 6 if _tight() else 12)
	_panel.size = Vector2(minf(1400, extent.x - 24), minf(860, extent.y - 24))
	_panel.position = (extent - _panel.size) * 0.5
	for dial: PressureDial in _dials:
		if is_instance_valid(dial):
			dial.custom_minimum_size = Vector2.ONE * _dial_side()


func _tight() -> bool:
	return get_viewport().get_visible_rect().size.y < 900.0


func _dial_side() -> float:
	# Room is kept under a dial for its test, trim and three points.
	return clampf(_panel.size.y - 580.0, 200.0, 280.0)


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func close() -> void:
	if not _closing:
		_closing = true
		_filling = false
		if is_instance_valid(_game) and _game.is_playing():
			_game.skip()
		queue_free()


func _my_reach_problem(slack: float = 0.0) -> String:
	var at: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	if not at.is_finite():
		return line("on_foot")
	if at.distance_to(_spot) > RiverPump.REACH_M + slack:
		return line("too_far")
	return ""


func _process(delta: float) -> void:
	if _closing:
		return
	if _my_reach_problem(REACH_SLACK) != "":
		close()
		return
	if not _filling:
		return
	_fill_seconds += delta * TANK_CLOCK_RATE
	var view: Dictionary = _view()
	var state: Dictionary = view.get("state", {}) as Dictionary
	if bool(state.get("on", false)) != _fill_on or int(state.get("speed", 0)) != _fill_speed:
		_cancel_fill(line("ui_fill_changed"))
		return
	if _fill_seconds >= RiverPump.num("PROVE_MAX_S"):
		_fill_seconds = RiverPump.num("PROVE_MAX_S")
		_cancel_fill(line("ui_fill_max") % SP811.number(RiverPump.num("PROVE_MAX_S"), 0))
		return
	_show_fill(view)


func _view() -> Dictionary:
	return RiverPump.view(GameState) if _ahead.is_empty() else _ahead


## Keeps what a host's answer says about the pump, when this farm has not caught up with it.
func _take(answer: Variant) -> void:
	_message.text = PlayerText.glue(said_by(answer))
	var told: Variant = (answer as Dictionary).get("view") if answer is Dictionary else null
	_ahead = told if FarmCommands.guest and told is Dictionary and told.get("state") != GameState.river_state else {}


func _changed() -> void:
	_ahead = {}
	if _filling:
		var view: Dictionary = _view()
		var state: Dictionary = view.get("state", {}) as Dictionary
		if bool(state.get("on", false)) != _fill_on or int(state.get("speed", 0)) != _fill_speed:
			_cancel_fill(line("ui_fill_changed"))
			return
	if not _busy and not _playing:
		_refresh()


func _cancel_fill(said: String) -> void:
	_filling = false
	_message.text = PlayerText.glue(said)
	_refresh()


## The stopwatch seconds so far in the fill now running (tests read it).
func fill_seconds_now() -> float:
	return _fill_seconds


func _show_fill(view: Dictionary) -> void:
	var litres: float = float(view.get("tank_kg_s", 0.0)) * _fill_seconds
	if is_instance_valid(_clock_label):
		_clock_label.text = PlayerText.glue(line("ui_clock") % SP811.number(floorf(_fill_seconds), 0))
	if is_instance_valid(_tank):
		_tank.set_level(litres, float(view.get("tare_kg", 0.0)) + litres, float(view.get("tank_l", 0.0)))
	if is_instance_valid(_spill_label):
		_spill_label.visible = litres > float(view.get("tank_l", 0.0))


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	var focused := get_viewport().gui_get_focus_owner()
	var key: String = focused.get_meta(&"station_key", "") if focused != null else ""
	var index := PadPlace.button_index(_stops, focused)
	_clear(_header)
	_clear(_body)
	_stops.clear()
	_dials.clear()
	_clock_label = null
	_tank = null
	_spill_label = null
	var view: Dictionary = _view()
	shown = view
	var title := _text(_header, line("ui_meter_title" if _at_meter else "ui_title"), 30, ScopeTheme.INK)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	# Slice 391: alone on the farm, Rick reads the plant's panel out to you here.
	var read_out: String = DownstreamCase.solo_line(GameState)
	if read_out != "":
		_text(_header, read_out, SMALL, ScopeTheme.INK)
	if _at_meter:
		_meter_page(view)
	else:
		_pump_page(view)
	var target: Button = _close
	if focused != _close and not _stops.is_empty():
		target = _stops[clampi(index, 0, _stops.size() - 1)]
	for button: Button in _stops:
		var its_key: String = button.get_meta(&"station_key", "")
		if its_key == key or (key == "" and its_key in ["power", "start"]):
			target = button
	_stops.append(_close)
	target.grab_focus()


func _card(parent: Control, color: Color = PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 10
	panel.add_theme_stylebox_override(&"panel", ScopeTheme.box(color, ScopeTheme.ENAMEL_LIP, 2, 10, 14))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)
	return column


func _text(parent: Control, said: String, size: int = BODY, color: Color = INK) -> Label:
	var label := PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String, action: Callable, locked: bool = false) -> Button:
	var button := PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	button.set_meta(&"station_key", key)
	parent.add_child(button)
	button.disabled = locked
	if not locked:
		_stops.append(button)
		button.pressed.connect(action)
	return button


## A button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	for button: Button in _stops:
		if button.get_meta(&"station_key", "") == key:
			return button
	if _close != null and _close.get_meta(&"station_key", "") == key:
		return _close
	return null


## What a gauge's test says on its chip.
static func chip_text(test: Dictionary) -> String:
	if test.is_empty():
		return line("ui_chip_untested")
	return line("ui_chip_true") if bool(test.get("ok", false)) else line("ui_chip_wrong")


## The plain word for the dials' boost state.
static func boost_word(state: StringName) -> String:
	match state:
		GaugeRules.LOW:
			return line("ui_word_low")
		GaugeRules.HIGH:
			return line("ui_word_high")
		_:
			return line("ui_word_healthy")


static func _boost_color(state: StringName) -> Color:
	match state:
		GaugeRules.LOW:
			return WARN
		GaugeRules.HIGH:
			return ScopeTheme.CARD_ALERT
		_:
			return GOOD


## The true look of the water at the pipe's end, in plain words.
static func flow_word(flowing: String) -> String:
	match flowing:
		"dribble":
			return line("ui_flow_dribble")
		"steady":
			return line("ui_flow_steady")
		"relief":
			return line("ui_flow_relief")
		_:
			return line("ui_flow_none")


func _ready_line(parent: Control, view: Dictionary) -> void:
	if bool(view.get("ready", false)):
		_text(parent, line("ui_ready"), BODY, GOOD)


# --- At the pump ------------------------------------------------------------------

func _pump_page(view: Dictionary) -> void:
	var state: Dictionary = view.get("state", {}) as Dictionary
	_gauge_card("before", view)
	_gauge_card("after", view)
	var column := _card(_body)
	column.add_theme_constant_override(&"separation", 12)
	var boost_state: StringName = view.get("boost_state", GaugeRules.IN) as StringName
	var boost := _text(column, line("ui_by_dials") % [SP811.number(float(view.get("boost_shown", 0.0)), 0), boost_word(boost_state)], 28, _boost_color(boost_state))
	boost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var band := _text(column, line("ui_healthy") % [SP811.number(float(view.get("band_lo", 0.0)), 0), SP811.number(float(view.get("band_hi", 0.0)), 0)])
	band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_line(column, view)
	var speed: int = int(state.get("speed", 0))
	var speed_max: int = RiverPump.whole("SPEED_MAX")
	var of := _text(column, line("ui_speed_of") % [SP811.number(float(speed), 0), SP811.number(float(speed_max), 0)])
	of.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override(&"separation", 10)
	column.add_child(speed_row)
	_button(speed_row, "speed_down", line("ui_minus"), _speed.bind(-1), speed <= 0)
	_button(speed_row, "speed_up", line("ui_plus"), _speed.bind(1), speed >= speed_max)
	var hours: Dictionary = view.get("hours", {}) as Dictionary
	_button(column, "power", line("ui_power_off" if bool(state.get("on", false)) else "ui_power_on"), _power)
	_button(column, "listen", line("ui_listen") % Shuttle.span_text(float(hours.get("listen", 0.0))), _listen)
	if not bool(view.get("owns_wd1", false)):
		_text(column, RiverPump.line("no_wd1"), SMALL, ScopeTheme.CARD_ALERT)


## One gauge on its own card: its dial, what its last test said, and its own test and trim.
func _gauge_card(gauge: String, view: Dictionary) -> void:
	var state: Dictionary = view.get("state", {}) as Dictionary
	var test: Dictionary = (state.get("tests", {}) as Dictionary).get(gauge, {}) as Dictionary
	var reading: float = float(state.get("dial_" + gauge, 0.0))
	var column := _card(_body)
	var heading := _text(column, line("ui_before" if gauge == "before" else "ui_after"))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dial := PressureDial.new()
	dial.name = "DialBefore" if gauge == "before" else "DialAfter"
	dial.unit = line("ui_kpa")
	dial.custom_minimum_size = Vector2.ONE * _dial_side()
	dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dial.set_reading(reading, 0.0, 0.0)
	_dials.append(dial)
	column.add_child(dial)
	var shown_reading := _text(column, line("ui_reading") % SP811.number(reading, 0), 28)
	shown_reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var chip_color: Color = ScopeTheme.CARD_INK_MUTED if test.is_empty() else (GOOD if bool(test.get("ok", false)) else ScopeTheme.CARD_ALERT)
	var chip := _text(column, chip_text(test), SMALL, chip_color)
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hours: Dictionary = view.get("hours", {}) as Dictionary
	if bool(view.get("owns_wd1", false)):
		_button(column, "test_" + gauge, line("ui_test") % Shuttle.span_text(float(hours.get("test", 0.0))), _test.bind(gauge))
		if bool((view.get("legal", {}) as Dictionary).get("river_trim_" + gauge, false)):
			_button(column, "trim_" + gauge, line("ui_trim") % Shuttle.span_text(float(hours.get("trim", 0.0))), _trim.bind(gauge))
	if not test.is_empty():
		_test_table(column, test)


func _test_table(parent: Control, test: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 2)
	parent.add_child(grid)
	for heading: String in [line("ui_kpa"), line("ui_table_wd1"), line("ui_table_dial"), line("ui_table_diff")]:
		_text(grid, heading, SMALL, ScopeTheme.CARD_INK_MUTED)
	var refs: Array = test.get("ref", []) as Array
	var dials: Array = test.get("dial", []) as Array
	for i: int in mini(refs.size(), dials.size()):
		_text(grid, line("ui_point") % str(i + 1), SMALL)
		_text(grid, SP811.number(float(refs[i]), 1), SMALL)
		_text(grid, SP811.number(float(dials[i]), 0), SMALL)
		_text(grid, SP811.number(float(dials[i]) - float(refs[i]), 1), SMALL)


# --- At the meter -----------------------------------------------------------------

func _meter_page(view: Dictionary) -> void:
	var state: Dictionary = view.get("state", {}) as Dictionary
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 14)
	_body.add_child(column)
	var top := _card(column)
	var digits := _text(top, line("ui_meter_digits") % SP811.number(float(state.get("meter_lpm", 0.0)), 1), 44)
	digits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var flow := _text(top, line("ui_flow_at") % flow_word(str(state.get("flowing", "none"))))
	flow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_line(top, view)
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override(&"separation", 18)
	column.add_child(middle)
	var tank_column := _card(middle)
	var tank_word := _text(tank_column, line("ui_tank_word"))
	tank_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tank = TankGauge.new()
	_tank.name = "Tank"
	_tank.custom_minimum_size = Vector2(300, 240)
	_tank.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tank_column.add_child(_tank)
	_clock_label = _text(tank_column, line("ui_clock") % SP811.number(floorf(_fill_seconds), 0), 28)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spill_label = _text(tank_column, line("ui_spilling"), SMALL, ScopeTheme.CARD_ALERT)
	_spill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spill_label.visible = false
	_show_fill(view)
	var side := _card(middle)
	side.add_theme_constant_override(&"separation", 10)
	_text(side, line("ui_prove_hint") % [SP811.number(RiverPump.num("PROVE_MIN_S"), 0), SP811.number(float(view.get("tank_l", 0.0)), 0)], SMALL)
	var legal: Dictionary = view.get("legal", {}) as Dictionary
	var hours: Dictionary = view.get("hours", {}) as Dictionary
	var jobs := HBoxContainer.new()
	jobs.add_theme_constant_override(&"separation", 10)
	side.add_child(jobs)
	if _filling:
		_button(jobs, "stop", line("ui_tank_stop"), _prove_stop)
	else:
		_button(jobs, "start", line("ui_tank_start"), _prove_start, not bool(legal.get("river_prove", false)))
	_button(jobs, "listen", line("ui_listen") % Shuttle.span_text(float(hours.get("listen", 0.0))), _listen)
	if not _filling and not bool(legal.get("river_prove", false)):
		_text(side, RiverPump.line("no_flow"), SMALL, ScopeTheme.CARD_ALERT)
	_worksheet(side, view)
	if bool(legal.get("river_set_meter", false)):
		_button(side, "set_meter", line("ui_set_meter") % Shuttle.span_text(float(hours.get("set_meter", 0.0))), _set_meter)


func _worksheet(parent: Control, view: Dictionary) -> void:
	var state: Dictionary = view.get("state", {}) as Dictionary
	var proof: Dictionary = state.get("proof", {}) as Dictionary
	if str(state.get("last", "")) == "prove_short":
		# The last good run, if there is one, still stands below.
		_text(parent, line("ui_verdict_short"), BODY, ScopeTheme.CARD_ALERT)
	if proof.is_empty():
		if str(state.get("last", "")) == "meter_set":
			_text(parent, line("ui_prove_again"), BODY, INK)
		return
	var card := _card(parent, SHEET)
	var gross: float = float(proof.get("gross_kg", 0.0))
	var tare: float = float(proof.get("tare_kg", 0.0))
	_text(card, line("ui_work_gross") % SP811.number(gross, 1))
	_text(card, line("ui_work_tare") % SP811.number(tare, 1))
	_text(card, line("ui_work_caught") % SP811.number(gross - tare, 1))
	_text(card, line("ui_work_meter") % SP811.number(float(proof.get("meter_l", 0.0)), 1))
	_text(card, line("ui_work_diff") % SP811.number(float(proof.get("error_pct", 0.0)), 1))
	var tol: String = SP811.number(RiverPump.num("PROVE_TOL_PCT"), 1)
	if bool(proof.get("spilled", false)):
		_text(card, line("ui_verdict_spilled"), BODY, ScopeTheme.CARD_ALERT)
	elif bool(proof.get("ok", false)):
		_text(card, line("ui_verdict_within") % tol, BODY, GOOD)
		_text(card, line("ui_proved"), BODY, GOOD)
	else:
		_text(card, line("ui_verdict_outside") % tol, BODY, ScopeTheme.CARD_ALERT)


# --- Asking the host ----------------------------------------------------------------

## What a reply says: the host's line, or a refusal's reason.
static func said_by(answer: Variant) -> String:
	if answer is Dictionary:
		return str(answer.get("line", answer.get("reason", "")))
	return str(answer)


## Locks the buttons while the host answers. False when a job is already out or the screen is closing.
func _begin() -> bool:
	if _busy or _closing or _playing:
		return false
	_busy = true
	for button: Button in _stops:
		button.disabled = button != _close
	return true


## Shows the host's reply and puts the buttons back to what is legal now.
func _settle(answer: Variant) -> void:
	if _closing or not is_inside_tree():
		return
	_busy = false
	_take(answer)
	_refresh()


func _power() -> void:
	if not _begin():
		return
	var state: Dictionary = shown.get("state", {}) as Dictionary
	_settle(await FarmCommands.request(&"river_power", [not bool(state.get("on", false))]))


func _listen() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"river_listen", []))


func _trim(gauge: String) -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"river_trim", [gauge]))


func _set_meter() -> void:
	if not _begin():
		return
	_settle(await FarmCommands.request(&"river_set_meter", []))


func _speed(by: int) -> void:
	if _playing or _closing:
		return
	if _speed_sending:
		_speed_pending = clampi(_speed_pending + by, -RiverPump.whole("SPEED_MAX"), RiverPump.whole("SPEED_MAX"))
		return
	if not _begin():
		return
	_speed_sending = true
	var delta: int = by
	while delta != 0:
		var state: Dictionary = shown.get("state", {}) as Dictionary
		var target: int = clampi(int(state.get("speed", 0)) + delta, 0, RiverPump.whole("SPEED_MAX"))
		if target == int(state.get("speed", 0)):
			break
		_speed_pending = 0
		var answer: Variant = await FarmCommands.request(&"river_speed", [target])
		if _closing or not is_inside_tree():
			_speed_sending = false
			return
		_take(answer)
		shown = _view()
		delta = _speed_pending
	_speed_sending = false
	_busy = false
	_refresh()


func _test(gauge: String) -> void:
	if _playing or not _begin():
		return
	_playing = true
	var score: int = MinigameScore.SKIPPED
	if MinigameSettings.mode() != MinigameSettings.Mode.OFF and _from != null and is_instance_valid(_from) and _from.has_method("_play_farm_minigame"):
		var game: PumpToPoints = GAME_SCENE.instantiate() as PumpToPoints
		_game = game
		add_child(game)
		var share: float = MinigameScore.sweet_share(GameState, GameState.local_player_id)
		var motion_seed: int = hash([gauge, Time.get_ticks_usec()])
		var subject: String = line("ui_before") if gauge == "before" else line("ui_after")
		var played: Variant = await _from.call("_play_farm_minigame", game, MinigameScore.PUMP_TO_POINTS, motion_seed,
			func(seed_value: int) -> void: game.play(share, MinigameSettings.mode(), seed_value, subject),
			func() -> bool: return not _closing and is_inside_tree() and _my_reach_problem(REACH_SLACK) == "", false)
		score = int(played) if played is int or played is float else MinigameScore.SKIPPED
		_game = null
		if is_instance_valid(game) and game.get_parent() == self:
			game.queue_free()
	_playing = false
	if _closing or not is_inside_tree() or _my_reach_problem(REACH_SLACK) != "":
		_busy = false
		return
	_settle(await FarmCommands.request(&"river_test", [gauge, score]))


func _prove_start() -> void:
	if _filling or _busy or _playing or _closing:
		return
	var state: Dictionary = shown.get("state", {}) as Dictionary
	_filling = true
	_fill_seconds = 0.0
	_fill_on = bool(state.get("on", false))
	_fill_speed = int(state.get("speed", 0))
	_refresh()


func _prove_stop() -> void:
	if not _filling or not _begin():
		return
	_filling = false
	var seconds: float = _fill_seconds
	_settle(await FarmCommands.request(&"river_prove", [seconds]))


# --- Keys and pad -----------------------------------------------------------------

var _stick_push := Controls.Stick.new()


func _input(event: InputEvent) -> void:
	if not Controls.panel_input(event):
		return
	get_viewport().set_input_as_handled()
	if _stick_push.repeat(event):
		return
	if _closing or _playing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		return
	if not _at_meter and event.is_action_pressed(&"ui_left"):
		_speed(-1)
		return
	if not _at_meter and event.is_action_pressed(&"ui_right"):
		_speed(1)
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var direction := 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and _busy:
		_close.grab_focus()
	elif direction != 0:
		_stops[posmod(_stops.find(focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in _stops and not focused.disabled:
		focused.pressed.emit()


func _unhandled_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


# --- Drawings ---------------------------------------------------------------------

## The weighed tank: its rim, the water standing in it, and the scale's number.
class TankGauge extends Control:
	var litres: float = 0.0
	var capacity: float = 120.0
	var kg: float = 20.0

	func set_level(new_litres: float, new_kg: float, new_capacity: float) -> void:
		litres = new_litres
		kg = new_kg
		capacity = new_capacity
		queue_redraw()

	func _draw() -> void:
		var tank := Rect2(Vector2(30, 18), Vector2(maxf(size.x - 60.0, 10.0), maxf(size.y - 58.0, 10.0)))
		draw_rect(tank, Color("#4f7285"), false, 4.0)
		var share: float = clampf(litres / capacity, 0.0, 1.0) if capacity > 0.0 else 0.0
		var water := Rect2(tank.position + Vector2(3, tank.size.y * (1.0 - share) + 3), Vector2(maxf(tank.size.x - 6.0, 0.0), maxf(tank.size.y * share - 6.0, 0.0)))
		if share > 0.0:
			draw_rect(water, Color("#3d7ea6"))
		if litres > capacity and capacity > 0.0:
			draw_line(tank.position + Vector2(-8, 0), tank.position + Vector2(tank.size.x + 8.0, 0), Color("#3d7ea6"), 5.0, true)
		var font: Font = get_theme_default_font()
		if font != null:
			var text: String = RiverPump.line("ui_tank_kg") % SP811.number(kg, 1)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2((size.x - width) * 0.5, size.y - 12.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, ScopeTheme.CARD_INK)
