class_name PairingUI
extends Control
## The pairing tank's panel: pick two tarantulas, see where their climates meet, and stand each
## reading inside the window that the instrument's uncertainty leaves (Pairing). It shows readings and
## their uncertainty, never the true climate. Every line is [PLACEHOLDER].

const TEAL: Color = Color("38E1C6")
const AMBER: Color = Color("F5A623")
const TEXT: Color = Color(0.85, 0.95, 0.88)
const DIM: Color = Color(0.6, 0.68, 0.63)
const TITLES: Dictionary = { Pairing.HUMIDITY: "RELATIVE HUMIDITY", Pairing.TEMPERATURE: "TEMPERATURE" }
## How far each side of the overlap the scale runs, as a share of its width.
const MARGIN: float = 0.3
const FIRST_PAIR: String = "cobalt_sentinel"

var _first := OptionButton.new()
var _second := OptionButton.new()
var _status: Label
var _hint: Label
var _young: Label
var _result: Label
var _start: Button
var _close: Button
## Per quantity: { "box", "strip", "slider", "note" }.
var _gauges: Dictionary = {}
var _busy: bool = false
var _shown_progress: String = ""


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 0)
	panel.add_theme_stylebox_override(&"panel", PlanBoardUI._panel_style())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)
	column.add_child(PlanBoardUI._label("PAIRING TANK", TEAL, 30))
	_hint = PlanBoardUI._label("", DIM, 18)
	column.add_child(_hint)
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override(&"separation", 12)
	column.add_child(pick)
	for button: OptionButton in [_first, _second]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 20)
		button.item_selected.connect(_on_pair_picked.unbind(1))
		pick.add_child(button)
	_status = PlanBoardUI._label("", TEXT, 20)
	column.add_child(_status)
	for quantity: String in Pairing.QUANTITIES:
		column.add_child(_gauge(quantity))
	_young = PlanBoardUI._label("", DIM, 18)
	column.add_child(_young)
	_start = PlanBoardUI._button("PUT THEM TOGETHER")
	_start.pressed.connect(_on_start)
	column.add_child(_start)
	_result = PlanBoardUI._label("", AMBER, 20)
	column.add_child(_result)
	_close = PlanBoardUI._button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"))
	_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close.pressed.connect(hide)
	column.add_child(_close)
	hide()
	GameState.pairing_changed.connect(_on_farm_changed)
	GameState.enclosures_changed.connect(_on_farm_changed)
	GameState.calibration_recorded.connect(_on_farm_changed.unbind(1))
	GameState.upgrades_changed.connect(_on_farm_changed)
	GameState.drift_exposure_changed.connect(_on_farm_changed)  # a tag went on or came off


func _gauge(quantity: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	var title: Label = PlanBoardUI._label("", TEXT, 20)
	var strip := ClimateStrip.new()
	strip.custom_minimum_size = Vector2(0, 84)
	var slider := HSlider.new()
	slider.step = Pairing.STEP
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(_refresh.unbind(1))
	var note: Label = PlanBoardUI._label("", DIM, 18)
	for part: Control in [title, strip, slider, note]:
		box.add_child(part)
	_gauges[quantity] = { "box": box, "title": title, "strip": strip, "slider": slider, "note": note }
	return box


func open() -> void:
	if visible or QuestsUI.other_panel_open(get_tree(), self):
		return
	_result.text = ""
	_fill_pickers()
	_put_sliders()
	show()
	_refresh()
	(_close if _first.disabled else _first).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
	elif event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


## The days left move with the clock.
func _process(_delta: float) -> void:
	if visible and Pairing.progress_text(GameState) != _shown_progress:
		_refresh()


## Another player may start a pairing, or calibrate, while this is open.
func _on_farm_changed() -> void:
	if visible:
		var pair: Array[String] = _pair()
		_fill_pickers()
		if _pair() != pair:
			_put_sliders()
		_refresh()


func _on_pair_picked() -> void:
	_result.text = ""
	_put_sliders()
	_refresh()


func _pair() -> Array[String]:
	return [_picked(_first), _picked(_second)]


static func _picked(button: OptionButton) -> String:
	return str(button.get_selected_metadata()) if button.selected >= 0 else ""


## The two in the tank while a pairing runs, else what was picked, else the first pair to try.
func _fill_pickers() -> void:
	var running: Array = GameState.pairing_state["parents"]
	var ids: Array[String] = Pairing.parents(GameState)
	var others: Array[String] = ids.slice(1)
	var fallback: Array[String] = [ids[0], FIRST_PAIR if FIRST_PAIR in ids else (others[0] if not others.is_empty() else ids[0])]
	for i: int in 2:
		var button: OptionButton = [_first, _second][i]
		var want: String = str(running[i]) if not running.is_empty() else _picked(button)
		if not want in ids:
			want = fallback[i]
		button.clear()
		for id: String in ids:
			button.add_item(Substrates.species_name(id) + (" (resting)" if Pairing.rest_left(GameState, id) > 0.0 else ""))
			button.set_item_metadata(button.item_count - 1, id)
			if id == want:
				button.select(button.item_count - 1)
		button.disabled = not running.is_empty()


## Each scale runs a little past the pair's overlap. The slider starts at the first one's own ideal,
## so the window is the player's to find.
func _put_sliders() -> void:
	var state: Dictionary = GameState.pairing_state
	var pair: Array[String] = _pair()
	for quantity: String in _gauges:
		var shared: Array[float] = Pairing.overlap(Pairing.species_band(pair[0], quantity), Pairing.species_band(pair[1], quantity))
		if shared.is_empty():
			continue
		var margin: float = (shared[1] - shared[0]) * MARGIN
		var slider: HSlider = _gauges[quantity]["slider"]
		var own: Array[float] = Pairing.species_band(pair[0], quantity)
		slider.set_block_signals(true)
		slider.min_value = snappedf(shared[0] - margin, Pairing.STEP)
		slider.max_value = snappedf(shared[1] + margin, Pairing.STEP)
		slider.value = float(state[Pairing.QUANTITIES[quantity]["set"]]) if state["stage"] != "" else (own[0] + own[1]) / 2.0
		slider.set_block_signals(false)


func _reading(quantity: String) -> float:
	return snappedf((_gauges[quantity]["slider"] as HSlider).value, Pairing.STEP)


func _refresh() -> void:
	var state: Dictionary = GameState.pairing_state
	var pair: Array[String] = _pair()
	var running: bool = state["stage"] != ""
	var problem: String = "" if running else Pairing.pair_problem(GameState, pair[0], pair[1])
	_shown_progress = Pairing.progress_text(GameState)
	_hint.text = _hint_text()
	_hint.visible = _hint.text != ""
	if running:
		_status.text = "The %s and the %s have the tank. %s. Its readings stay where you set them; how true they are is up to your calibrations." % (
			Pairing.names(state["parents"]) + [_shown_progress])
	else:
		_status.text = problem if problem != "" else "Stand each reading in the teal window. The amber is the guard band: the pair could live there, but your instrument can't promise it."
	var judged: Array[String] = Pairing._running(state) if running else Pairing.judged(GameState)
	for quantity: String in _gauges:
		_refresh_gauge(quantity, pair, running, problem == "" and quantity in judged)
	_young.text = "" if problem != "" else "Their young would be at home in %s and %s." % [
		_young_text(pair, Pairing.HUMIDITY), _young_text(pair, Pairing.TEMPERATURE)]
	_young.visible = _young.text != ""
	_start.visible = not running
	_start.disabled = _busy or problem != ""


func _refresh_gauge(quantity: String, pair: Array[String], running: bool, shown: bool) -> void:
	var gauge: Dictionary = _gauges[quantity]
	(gauge["box"] as Control).visible = shown
	if not shown:
		return
	var slider: HSlider = gauge["slider"]
	slider.editable = not running
	slider.focus_mode = Control.FOCUS_NONE if running else Control.FOCUS_ALL
	var u: float = Pairing.uncertainty(GameState, quantity)
	var band: Array[float] = Pairing.band_for(pair[0], pair[1], quantity)
	var open: Array[float] = Pairing.window(band, u)
	var id: String = Pairing.QUANTITIES[quantity]["instrument"]
	var trouble: String = Pairing.instrument_problem(GameState, quantity)
	if trouble != "":
		open = []
	var inside: bool = trouble == "" and Pairing.holds(open, _reading(quantity))
	var strip: ClimateStrip = gauge["strip"]
	strip.show_climate(slider.min_value, slider.max_value, [Pairing.species_band(pair[0], quantity), Pairing.species_band(pair[1], quantity)],
		Pairing.names(pair), band, open, NAN if GameState.is_tagged(id) else _reading(quantity))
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
		note.text = PlayerText.glue("%s The %s: U = %s (k = 2), calibrated day %d, due day %d. U doesn't cover the drift since then." % [
			wide, Pairing.instrument_label(id), sensor.format_value(u, 2).trim_prefix("+"), sensor.last_cal_day, sensor.cal_due_day])
	note.add_theme_color_override(&"font_color", DIM if trouble == "" and not open.is_empty() else AMBER)


## Dr. Lin's word until the first hatching.
func _hint_text() -> String:
	if int(GameState.pairing_state["hatched"]) > 0 or GameState.pairing_state["stage"] != "":
		return ""
	return "Dr. Lin: " + Pairing.line("lin/pairing/" + ("first_pair" if GameState.is_caught(FIRST_PAIR) else "no_second"))


static func _young_text(pair: Array[String], quantity: String) -> String:
	var band: Dictionary = Pairing.offspring_band(pair[0], pair[1], quantity)
	return PlayerText.glue("(%s ± %s) %s" % [SP811.number(band["ideal"], 1), SP811.number(band["tolerance"], 1), Pairing.QUANTITIES[quantity]["unit"]])


func _on_start() -> void:
	if _busy:
		return
	_busy = true
	var pair: Array[String] = _pair()
	var problem: String = await FarmCommands.request(&"start_pairing", [pair[0], pair[1], _reading(Pairing.TEMPERATURE), _reading(Pairing.HUMIDITY)])
	_busy = false
	if not is_inside_tree():
		return
	_result.text = PlayerText.glue(problem)
	if visible:
		_refresh()
		if problem == "":
			_close.grab_focus()


## One quantity's scale: both parents' bands on top, then the bar with the band the pair needs, its
## guard band in amber and the window in teal, and a needle at the reading.
class ClimateStrip extends Control:
	const TRACK: Color = Color("#1D222B")
	const PARENT: Color = Color(0.45, 0.55, 0.5)
	const NEEDLE: Color = Color(1, 1, 1)
	const ROW_PX: float = 18.0
	const FONT_PX: int = 15

	var low: float = 0.0
	var high: float = 1.0
	var parents: Array = []
	var names: Array = []
	var band: Array[float] = []
	var window: Array[float] = []
	var reading: float = 0.0

	func show_climate(from: float, to: float, bands: Array, who: Array, needed: Array[float], open: Array[float], at: float) -> void:
		low = from
		high = maxf(to, from + 0.001)
		parents = bands
		names = who
		band = needed
		window = open
		reading = at
		queue_redraw()

	func x_of(value: float) -> float:
		return clampf((value - low) / (high - low), 0.0, 1.0) * size.x

	func _draw() -> void:
		var font: Font = get_theme_default_font()
		for i: int in parents.size():
			var y: float = i * ROW_PX
			_bar(parents[i], y + 13.0, 4.0, PARENT)
			var at: float = x_of(parents[i][0]) + 4.0
			draw_string(font, Vector2(at, y + 11.0), str(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_PX, PARENT.lightened(0.35))
		var top: float = parents.size() * ROW_PX + 8.0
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
