class_name PairingUI
extends Control
## The pairing tank's panel: pick a mother, see the climate her eggs need, and stand each reading
## inside the window that the instrument's uncertainty leaves (Pairing). It also says what real
## tarantulas do at each step. It shows readings and
## their uncertainty, never the true climate. Every line is [PLACEHOLDER].

const TEAL: Color = PaperTheme.GOOD
const AMBER: Color = PaperTheme.WARN
const TEXT: Color = PaperTheme.INK
const DIM: Color = PaperTheme.MUTED
const TITLES: Dictionary = { Pairing.HUMIDITY: "RELATIVE HUMIDITY", Pairing.TEMPERATURE: "TEMPERATURE" }
## How far each side of her own band the scale runs, as a share of its width.
const MARGIN: float = 0.1
## Until the cards are looked at again without being asked, s.
const REFRESH_S: float = 0.25

var _mother := OptionButton.new()
var _male: Label
var _status: Label
var _hint: Label
var _fact: Label
var _result: Label
var _start: Button
var _close: Button
## Opens the cards of the player's own line (LineUI).
var _line: Button
var _panel: PanelContainer
var _shell: DomeShell
var _chip: PanelContainer
## Per quantity: { "box", "title", "chip", "strip", "slider", "note" }.
var _gauges: Dictionary = {}
var _busy: bool = false
var _shown_progress: String = ""
var _refresh_wait: float = 0.0


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_shell = DomeShell.new(self, "PAIRING TANK", DomeShell.WIDER, &"thermometer", PaperTheme.MINT)
	_shell.stand_low()
	_panel = _shell.panel
	var tank: VBoxContainer = DomeShell.card(_shell.body, PaperTheme.MINT)
	_hint = ScopeTheme.label("", DIM, 18)
	tank.add_child(_hint)
	_mother.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mother.add_theme_font_size_override(&"font_size", 20)
	_mother.item_selected.connect(_on_picked.unbind(1))
	_male = ScopeTheme.label("", TEXT, 20)
	_chip = DomeShell.chip("", DomeShell.OFF)
	var pick: HBoxContainer = DomeShell.row(_male, [_chip])
	pick.add_child(_mother)
	pick.move_child(_mother, 0)
	tank.add_child(pick)
	_status = ScopeTheme.label("", TEXT, 18)
	tank.add_child(_status)
	# The two gauges stand side by side: one above the other they don't fit a low screen.
	var gauges := HBoxContainer.new()
	gauges.add_theme_constant_override(&"separation", 10)
	_shell.body.add_child(gauges)
	_start = DomeShell.primary(ScopeTheme.button("LET THEM MEET"))
	_start.pressed.connect(_on_start)
	_line = DomeShell.key(SpiderLine.line("ui_open"))
	_line.pressed.connect(_on_line)
	_shell.act(_line)
	_shell.act(_start)
	var above: Control = _mother
	for quantity: String in Pairing.QUANTITIES:
		gauges.add_child(_gauge(quantity))
		# Left and right move a slider, so down and up lead a pad from one to the other.
		var slider: HSlider = _gauges[quantity]["slider"]
		above.focus_neighbor_bottom = above.get_path_to(slider)
		slider.focus_neighbor_top = slider.get_path_to(above)
		above = slider
	above.focus_neighbor_bottom = above.get_path_to(_start)
	_start.focus_neighbor_top = _start.get_path_to(above)
	_fact = ScopeTheme.label("", DIM, 18)
	_shell.body.add_child(_fact)
	_result = ScopeTheme.label("", AMBER, 20)
	_shell.body.add_child(_result)
	_close = _shell.close
	_close.pressed.connect(hide)
	hide()
	GameState.pairing_changed.connect(_on_farm_changed)
	GameState.enclosures_changed.connect(_on_farm_changed)
	GameState.calibration_recorded.connect(_on_farm_changed.unbind(1))
	GameState.upgrades_changed.connect(_on_farm_changed)
	GameState.drift_exposure_changed.connect(_on_farm_changed)  # a tag went on or came off


func _gauge(quantity: String) -> PanelContainer:
	var holder := PanelContainer.new()
	holder.theme_type_variation = ScopeTheme.CARD
	PaperTheme.paint(holder, PaperTheme.BLUE if quantity == Pairing.HUMIDITY else PaperTheme.PEACH)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	holder.add_child(box)
	var title: Label = ScopeTheme.label("", TEXT, 20)
	var chip: PanelContainer = DomeShell.chip("", DomeShell.OFF)
	var strip := ClimateStrip.new()
	strip.custom_minimum_size = Vector2(0, 84)
	var slider := HSlider.new()
	slider.step = Pairing.STEP
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(_refresh.unbind(1))
	var note: Label = ScopeTheme.label("", DIM, 18)
	for part: Control in [DomeShell.row(title, [chip]), strip, slider, note]:
		box.add_child(part)
	_gauges[quantity] = { "box": holder, "title": title, "chip": chip, "strip": strip, "slider": slider, "note": note }
	return holder


func open() -> void:
	if visible or QuestsUI.other_panel_open(get_tree(), self):
		return
	_result.text = ""
	_fill_picker()
	_put_sliders()
	_shell.fit()
	show()
	_refresh()
	(_close if _mother.disabled else _mother).grab_focus()


## The line's cards take the screen; this panel comes back when they close.
func _on_line() -> void:
	hide()
	if not LineUI.open_for(self):
		open()
		return
	var cards: Node = get_tree().get_first_node_in_group(LineUI.GROUP)
	cards.tree_exited.connect(_back_from_line)


func _back_from_line() -> void:
	if is_inside_tree():
		open()
		_line.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
	elif event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


## The days left move with the clock, and so do a tarantula's rest and what the instruments are worth.
func _process(delta: float) -> void:
	_refresh_wait -= delta
	if visible and (_refresh_wait <= 0.0 or Pairing.progress_text(GameState) != _shown_progress):
		_refresh_wait = REFRESH_S
		_refresh()
	if visible:
		_shell.fit()  # the status card may have grown a line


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
		_status.text = problem if problem != "" else "Set each reading inside the teal window. The amber is the guard band: her eggs could do well there, but your instrument can't tell for sure."
	if running:
		DomeShell.set_chip(_chip, "IN USE", DomeShell.GOOD)
	else:
		DomeShell.set_chip(_chip, "READY" if problem == "" else "NOT NOW", DomeShell.GOOD if problem == "" else DomeShell.CARE)
	_male.text = "with a male on loan" if not running or state["stage"] == Pairing.COURTING else "on her own: he has gone home"
	# Her own line's cards say who goes in: the planned pair, or the two already in the tank.
	var own: Array = GameState.line_state["cur"] if running else SpiderLine.pair_for(GameState.line_state, mother, GameClock.elapsed_days)
	if own.size() == 2 and mother == GameState.line_state["species"] and (not running or state["stage"] == Pairing.COURTING):
		_male.text = SpiderLine.line("ui_tank_pair") % SpiderLine.pair_text(GameState.line_state, own)
	_line.visible = GameState.line_state["species"] != ""
	var judged: Array[String] = Pairing._running(state) if running else Pairing.judged(GameState)
	for quantity: String in _gauges:
		_refresh_gauge(quantity, mother, running, problem == "" and quantity in judged)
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
	if trouble != "" or open.is_empty():
		DomeShell.set_chip(gauge["chip"], "NO READING" if GameState.is_tagged(id) else "NO WINDOW", DomeShell.CARE)
	else:
		DomeShell.set_chip(gauge["chip"], "IN THE WINDOW" if inside else "OUTSIDE", DomeShell.GOOD if inside else DomeShell.CARE)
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
	if quantity != Pairing.HUMIDITY or sensor == null or sensor.daily_drift() <= 0.0 or sensor.last_cal_day < 0:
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
	var by: float = sensor.last_cal_day - 1 + room / sensor.daily_drift()
	var began: float = float(state["started"]) if running else GameClock.elapsed_days
	if by >= began + Pairing.num("hatch_days"):
		return ""
	return " It drifts about %s a day, so calibrate it again %s." % [
		sensor.format_value(sensor.daily_drift(), 2).trim_prefix("+"),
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
	const PARENT: Color = PaperTheme.MUTED
	const NEEDLE_ON_TRACK: Color = Color(1, 1, 1)
	const NEEDLE: Color = PaperTheme.INK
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
		var font_px: int = PhoneZoom.drawn(self, FONT_PX)
		var row_px: float = ROW_PX + font_px - FONT_PX
		for i: int in bands.size():
			var y: float = (i + 1) * row_px - ROW_PX
			_bar(bands[i], y + 13.0, 4.0, PARENT)
			var at: float = x_of(bands[i][0]) + 4.0
			draw_string(font, Vector2(at, y + 11.0), str(names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, PARENT)
		var top: float = bands.size() * row_px + 8.0
		var tall: float = size.y - top - 4.0
		draw_rect(Rect2(0.0, top, size.x, tall), TRACK)
		_bar(band, top, tall, ScopeTheme.AMBER)
		_bar(window, top, tall, ScopeTheme.TEAL)
		if is_nan(reading):
			return
		var x: float = x_of(reading)
		# Ink tips show on the paper; the white middle shows on the dark track.
		draw_line(Vector2(x, top - 7.0), Vector2(x, size.y), NEEDLE, 5.0)
		draw_line(Vector2(x, top), Vector2(x, top + tall), NEEDLE_ON_TRACK, 3.0)

	func _bar(range_in: Array[float], y: float, tall: float, color: Color) -> void:
		if not range_in.is_empty():
			var from: float = x_of(range_in[0])
			draw_rect(Rect2(from, y, maxf(x_of(range_in[1]) - from, 2.0), tall), color)
