class_name PairingUI
extends Control
## The pairing tank's panel: pick a mother, see the climate her eggs need, and stand each reading
## inside the window that the instrument's uncertainty leaves (Pairing). It also says what real
## tarantulas do at each step. It shows readings and
## their uncertainty, never the true climate. Every line is [PLACEHOLDER].

const TEAL: Color = Color("38E1C6")
const AMBER: Color = Color("F5A623")
const TEXT: Color = Color(0.85, 0.95, 0.88)
const DIM: Color = Color(0.6, 0.68, 0.63)
const TITLES: Dictionary = { Pairing.HUMIDITY: "RELATIVE HUMIDITY", Pairing.TEMPERATURE: "TEMPERATURE" }
## How far each side of her own band the scale runs, as a share of its width.
const MARGIN: float = 0.1

var _mother := OptionButton.new()
var _male: Label
var _status: Label
var _hint: Label
var _fact: Label
var _result: Label
var _start: Button
var _close: Button
## Per quantity: { "box", "strip", "slider", "note" }.
## The panel's width, and how wide it gets where larger text leaves a lower screen: fewer lines wrap.
const WIDE: float = 900.0
## With two gauges side by side, so all of it shows under the status card at the plain text size.
const WIDE_TWO: float = 1000.0
const WIDER: float = 1240.0
const LOW_SCREEN: float = 1000.0

## The shortest the scrolling part gets, and one step of the pad or the arrow keys in it.
const SCROLL_MIN: float = 120.0
const SCROLL_STEP: int = 80

var _panel: PanelContainer
var _column: VBoxContainer
## What scrolls where the screen under the status card is too low for all of it: everything but
## the buttons and what they answer.
var _scroll: ScrollContainer
var _body: VBoxContainer
## The gauges, side by side when there are two.
var _grid: GridContainer
var _low: bool = false
var _gauges: Dictionary = {}
var _busy: bool = false
var _shown_progress: String = ""


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# At the lower left, under the dome's status card, so the tank the camera has gone up to shows
	# beside it (TankCloseup).
	var center := MarginContainer.new()
	center.add_theme_constant_override(&"margin_left", 24)
	center.add_theme_constant_override(&"margin_bottom", 88)  # clear of the hint line
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	_panel = panel
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 8)
	panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	outer.add_child(_scroll)
	var column := VBoxContainer.new()
	_column = column
	_body = column
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(column)
	column.add_child(PlanBoardUI._label("PAIRING TANK", TEAL, 30))
	_hint = PlanBoardUI._label("", DIM, 18)
	column.add_child(_hint)
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override(&"separation", 12)
	column.add_child(pick)
	_mother.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mother.add_theme_font_size_override(&"font_size", 20)
	_mother.item_selected.connect(_on_picked.unbind(1))
	pick.add_child(_mother)
	_male = PlanBoardUI._label("", TEXT, 20)
	_male.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_child(_male)
	_status = PlanBoardUI._label("", TEXT, 20)
	column.add_child(_status)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", 28)
	_grid.add_theme_constant_override(&"v_separation", 10)
	column.add_child(_grid)
	for quantity: String in Pairing.QUANTITIES:
		_grid.add_child(_gauge(quantity))
	_fact = PlanBoardUI._label("", DIM, 18)
	column.add_child(_fact)
	_result = PlanBoardUI._label("", AMBER, 20)
	_result.hide()
	outer.add_child(_result)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", 12)
	outer.add_child(buttons)
	_start = PlanBoardUI._button("LET THEM MEET")
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start.pressed.connect(_on_start)
	buttons.add_child(_start)
	_close = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	_close.pressed.connect(hide)
	buttons.add_child(_close)
	_mother.focus_entered.connect(func() -> void: _scroll.set_deferred(&"scroll_vertical", 0))
	hide()
	GameState.pairing_changed.connect(_on_farm_changed)
	GameState.enclosures_changed.connect(_on_farm_changed)
	GameState.calibration_recorded.connect(_on_farm_changed.unbind(1))
	GameState.upgrades_changed.connect(_on_farm_changed)
	GameState.drift_exposure_changed.connect(_on_farm_changed)  # a tag went on or came off


func _gauge(quantity: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: Label = PlanBoardUI._label("", TEXT, 20)
	var strip := ClimateStrip.new()
	strip.custom_minimum_size = Vector2(0, 84)
	var slider := HSlider.new()
	slider.step = Pairing.STEP
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(_refresh.unbind(1))
	slider.focus_entered.connect(_show_gauge.bind(box), CONNECT_DEFERRED)
	var note: Label = PlanBoardUI._label("", DIM, 18)
	for part: Control in [title, strip, slider, note]:
		box.add_child(part)
	_gauges[quantity] = { "box": box, "title": title, "strip": strip, "slider": slider, "note": note }
	return box


func open() -> void:
	if visible or QuestsUI.other_panel_open(get_tree(), self):
		return
	_result.text = ""
	_fill_picker()
	_put_sliders()
	var low: bool = get_viewport_rect().size.y < LOW_SCREEN
	_low = low
	_column.add_theme_constant_override(&"separation", 4 if low else 10)
	show()
	_refresh()
	_scroll.scroll_vertical = 0
	_fit()
	(_close if _mother.disabled else _mother).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
	elif event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_up", true) or event.is_action_pressed(&"ui_down", true):
		# Nothing more to pick that way: the pad and the arrow keys move the text.
		get_viewport().set_input_as_handled()
		_scroll.scroll_vertical += SCROLL_STEP * (-1 if event.is_action_pressed(&"ui_up", true) else 1)


## The days left move with the clock.
func _process(_delta: float) -> void:
	if visible and Pairing.progress_text(GameState) != _shown_progress:
		_refresh()
	if visible:
		_fit()


## Never over the dome's status card: all of it shows where there is room under the card, and
## where there is not, the part over the buttons scrolls.
func _fit() -> void:
	_result.visible = _result.text != ""
	var chrome: float = _panel.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var tall: float = maxf(minf(_body.get_combined_minimum_size().y, TankCloseup.panel_room(self) - chrome), SCROLL_MIN)
	if absf(tall - _scroll.custom_minimum_size.y) > 0.5:
		_scroll.custom_minimum_size.y = tall


## With the pad on a slider, all of its gauge shows, and as much under it as there is room for.
func _show_gauge(box: Control) -> void:
	if visible and box.is_visible_in_tree():
		_scroll.ensure_control_visible(_fact)
		_scroll.ensure_control_visible(box)


## Another player may start a pairing, or calibrate, while this is open.
func _on_farm_changed() -> void:
	if visible:
		var mother: String = _picked()
		_fill_picker()
		# Once a clutch has started the sliders show the host's set points, whoever started it.
		if _picked() != mother or GameState.pairing_state["stage"] != "":
			_put_sliders()
		_refresh()


func _on_picked() -> void:
	_result.text = ""
	_put_sliders()
	_refresh()


func _picked() -> String:
	return str(_mother.get_selected_metadata()) if _mother.selected >= 0 else ""


## The one in the tank while it is in use, else what was picked, else the dome's first.
func _fill_picker() -> void:
	var running: Array = GameState.pairing_state["parents"]
	var ids: Array[String] = Pairing.mothers(GameState)
	var want: String = str(running[0]) if not running.is_empty() else _picked()
	if not want in ids:
		want = ids[0]
	_mother.clear()
	for id: String in ids:
		_mother.add_item(Substrates.species_name(id) + (" (resting)" if Pairing.rest_left(GameState, id) > 0.0 else ""))
		_mother.set_item_metadata(_mother.item_count - 1, id)
		if id == want:
			_mother.select(_mother.item_count - 1)
	_mother.disabled = not running.is_empty()


## Each scale runs a little past her own band. The slider starts at its low end, so the window is the
## player's to find.
func _put_sliders() -> void:
	var state: Dictionary = GameState.pairing_state
	for quantity: String in _gauges:
		var own: Array[float] = Pairing.species_band(_picked(), quantity)
		if own.is_empty():
			continue
		var margin: float = (own[1] - own[0]) * MARGIN
		var slider: HSlider = _gauges[quantity]["slider"]
		slider.set_block_signals(true)
		slider.min_value = snappedf(own[0] - margin, Pairing.STEP)
		slider.max_value = snappedf(own[1] + margin, Pairing.STEP)
		slider.value = float(state[Pairing.QUANTITIES[quantity]["set"]]) if state["stage"] != "" else own[0]
		slider.set_block_signals(false)


func _reading(quantity: String) -> float:
	return snappedf((_gauges[quantity]["slider"] as HSlider).value, Pairing.STEP)


func _refresh() -> void:
	var state: Dictionary = GameState.pairing_state
	var mother: String = _picked()
	var running: bool = state["stage"] != ""
	var problem: String = "" if running else Pairing.mother_problem(GameState, mother)
	_shown_progress = Pairing.progress_text(GameState)
	_hint.text = _hint_text()
	_hint.visible = _hint.text != ""
	if running:
		_status.text = "The %s has the tank. %s. Its readings stay where you set them; how true they are is up to your calibrations." % [
			Substrates.species_name(mother), _shown_progress]
	else:
		_status.text = problem if problem != "" else "Stand each reading in the teal window. The amber is the guard band: her eggs could do well there, but your instrument can't promise it."
	_male.text = "with a male on loan" if not running or state["stage"] == Pairing.COURTING else "on her own: he has gone home"
	var judged: Array[String] = Pairing._running(state) if running else Pairing.judged(GameState)
	var shown: int = 0
	for quantity: String in _gauges:
		_refresh_gauge(quantity, mother, running, problem == "" and quantity in judged)
		shown += 1 if (_gauges[quantity]["box"] as Control).visible else 0
	_grid.columns = maxi(shown, 1)
	_panel.custom_minimum_size.x = WIDER if _low else WIDE_TWO if shown > 1 else WIDE
	_fact.text = Pairing.fact(state["stage"])
	_start.visible = not running
	_start.disabled = _busy or problem != ""


func _refresh_gauge(quantity: String, mother: String, running: bool, shown: bool) -> void:
	var gauge: Dictionary = _gauges[quantity]
	(gauge["box"] as Control).visible = shown
	if not shown:
		return
	var slider: HSlider = gauge["slider"]
	slider.editable = not running
	slider.focus_mode = Control.FOCUS_NONE if running else Control.FOCUS_ALL
	var u: float = Pairing.uncertainty(GameState, quantity)
	var band: Array[float] = Pairing.band_for(mother, quantity)
	var open: Array[float] = Pairing.window(band, u)
	var id: String = Pairing.QUANTITIES[quantity]["instrument"]
	var trouble: String = Pairing.instrument_problem(GameState, quantity)
	if trouble != "":
		open = []
	var inside: bool = trouble == "" and Pairing.holds(open, _reading(quantity))
	var strip: ClimateStrip = gauge["strip"]
	strip.show_climate(slider.min_value, slider.max_value, [Pairing.species_band(mother, quantity)],
		[Substrates.species_name(mother)], band, open, NAN if GameState.is_tagged(id) else _reading(quantity))
	var title: Label = gauge["title"]
	title.text = PlayerText.glue("%s   reading %s" % [TITLES[quantity],
		TagOut.NO_READING if GameState.is_tagged(id) else Pairing.value_text(_reading(quantity), quantity)])
	title.add_theme_color_override(&"font_color", TEAL if inside else AMBER)
	var note: Label = gauge["note"]
	if trouble != "":
		note.text = trouble
	else:
		var sensor: DriftingSensor = GameState.get_sensor(id)
		var wide: String = "Window %s." % Pairing.range_text(open, quantity) if not open.is_empty() else "No window is left. A better calibration opens one."
		note.text = PlayerText.glue("%s The %s: U = %s (k = 2), calibrated day %d, due day %d. U doesn't cover the drift since then.%s" % [
			wide, Pairing.instrument_label(id), sensor.format_value(u, 2).trim_prefix("+"), sensor.last_cal_day, sensor.cal_due_day,
			_drift_line(quantity, mother, running, sensor)])
	note.add_theme_color_override(&"font_color", DIM if trouble == "" and not open.is_empty() else AMBER)


## Only for a clutch the drift can end: the game day by which the drift since the last calibration takes
## the reading from where it stands to the edge of her eggs' band. "" when the clutch hatches first.
func _drift_line(quantity: String, mother: String, running: bool, sensor: DriftingSensor) -> String:
	if quantity != Pairing.HUMIDITY or sensor == null or sensor.daily_drift_rate <= 0.0 or sensor.last_cal_day < 0:
		return ""
	var band: Array[float] = Pairing.band_for(mother, quantity)
	if band.is_empty():
		return ""
	var state: Dictionary = GameState.pairing_state
	var at: float = float(state[Pairing.QUANTITIES[quantity]["set"]]) if running else _reading(quantity)
	var room: float = minf(at - band[0], band[1] - at)
	if room <= 0.0:
		room = (band[1] - band[0]) / 2.0
	# Day 1 begins at 0.0 elapsed days. Only the day of a calibration is kept, so count from its start.
	var by: float = sensor.last_cal_day - 1 + room / sensor.daily_drift_rate
	var began: float = float(state["started"]) if running else GameClock.elapsed_days
	if by >= began + Pairing.num("hatch_days"):
		return ""
	return " It drifts about %s a day, so calibrate it again %s." % [
		sensor.format_value(sensor.daily_drift_rate, 2).trim_prefix("+"),
		"by about day %d" % (floori(by) + 1) if by > GameClock.elapsed_days else "now"]


## Dr. Lin's word until the first hatching.
func _hint_text() -> String:
	if int(GameState.pairing_state["hatched"]) > 0 or GameState.pairing_state["stage"] != "":
		return ""
	return "Dr. Lin: " + Pairing.line("lin/pairing/first")


func _on_start() -> void:
	if _busy:
		return
	_busy = true
	var problem: String = await FarmCommands.request(&"start_pairing", [_picked(), _reading(Pairing.TEMPERATURE), _reading(Pairing.HUMIDITY)])
	_busy = false
	if not is_inside_tree():
		return
	_result.text = PlayerText.glue(problem)
	if visible:
		_refresh()
		if problem == "":
			_close.grab_focus()


## One quantity's scale: her own band on top, then the bar with the band her eggs need, its
## guard band in amber and the window in teal, and a needle at the reading.
class ClimateStrip extends Control:
	const TRACK: Color = Color("#1D222B")
	const PARENT: Color = Color(0.45, 0.55, 0.5)
	const NEEDLE: Color = Color(1, 1, 1)
	const ROW_PX: float = 18.0
	const FONT_PX: int = 15

	var low: float = 0.0
	var high: float = 1.0
	var bands: Array = []
	var names: Array = []
	var band: Array[float] = []
	var window: Array[float] = []
	var reading: float = 0.0

	func show_climate(from: float, to: float, own: Array, who: Array, needed: Array[float], open: Array[float], at: float) -> void:
		low = from
		high = maxf(to, from + 0.001)
		bands = own
		names = who
		band = needed
		window = open
		reading = at
		queue_redraw()

	func x_of(value: float) -> float:
		return clampf((value - low) / (high - low), 0.0, 1.0) * size.x

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		for i: int in bands.size():
			var y: float = i * ROW_PX
			_bar(bands[i], y + 13.0, 4.0, PARENT)
			var at: float = x_of(bands[i][0]) + 4.0
			draw_string(font, Vector2(at, y + 11.0), str(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, PARENT.lightened(0.35))
		var top: float = bands.size() * ROW_PX + 8.0
		var tall: float = size.y - top - 4.0
		draw_rect(Rect2(0.0, top, size.x, tall), TRACK)
		_bar(band, top, tall, AMBER)
		_bar(window, top, tall, TEAL)
		if is_nan(reading):
			return
		var x: float = x_of(reading)
		draw_line(Vector2(x, top - 5.0), Vector2(x, size.y), NEEDLE, 3.0)

	func _bar(range_in: Array[float], y: float, tall: float, color: Color) -> void:
		if not range_in.is_empty():
			var from: float = x_of(range_in[0])
			draw_rect(Rect2(from, y, maxf(x_of(range_in[1]) - from, 2.0), tall), color)
