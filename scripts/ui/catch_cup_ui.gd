class_name CatchCupUI
extends Control
## The catch cup: over the Cobalt Sentinel its humidity is set by what the hygrometer
## shows, over the vent spider its temperature by the thermometer. Closing it is the one try.

## The reading it was closed at: relative humidity in %, or the temperature in °C.
signal closed(reading: float)

## Where the cup starts and what one press does, in percent. [PLACEHOLDER]
const START_PCT: float = 55.0
const MIST_PCT: float = 5.0
const VENT_PCT: float = 2.0
## The same by temperature, in °C. COOL is fine enough to correct a known error. [PLACEHOLDER]
const START_C: float = 24.0
const WARM_C: float = 2.0
const COOL_C: float = 0.2

var reading_pct: float = START_PCT
var reading_c: float = START_C
## The vent spider is under it, so it goes by temperature.
var by_temperature: bool = false

var _ideal: Label
var _reading: Label
var _band: Label
var _mist: Button
var _vent: Button


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override(&"panel", PaperTheme.sheet())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	column.add_child(PaperTheme.head(PlanBoardUI._label("CATCH CUP", PaperTheme.TITLE_INK, 30), &"cup", PaperTheme.PEACH))
	_ideal = PlanBoardUI._label("", PaperTheme.INK, 20)
	_reading = PlanBoardUI._label("", PaperTheme.INK, 28)
	_band = PlanBoardUI._label("", PaperTheme.MUTED, 18)
	for label: Label in [_ideal, _reading, _band]:
		column.add_child(label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	column.add_child(row)
	_mist = _add(row, "MIST", _change.bind(1))
	_vent = _add(row, "VENT", _change.bind(-1))
	_add(row, "CLOSE THE CUP", _on_close)
	_add(row, "LEAVE  (%s)" % Controls.key_label(&"ui_cancel"), hide)
	GameState.drift_exposure_changed.connect(_refresh)  # another player may tag it with the cup open
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		hide()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open(for_vent_spider: bool = false) -> void:
	by_temperature = for_vent_spider
	reading_pct = START_PCT
	reading_c = START_C
	_mist.text = "WARM" if by_temperature else "MIST"
	_vent.text = "COOL" if by_temperature else "VENT"
	_refresh()
	show()
	_mist.grab_focus()


func _add(row: HBoxContainer, text: String, pressed: Callable) -> Button:
	var button: Button = PlanBoardUI._button(text)
	button.pressed.connect(pressed)
	row.add_child(button)
	return button


## One press up (1) or down (-1).
func _change(way: int) -> void:
	if by_temperature:
		# Whole tenths, as the thermometer shows them.
		reading_c = clampf(roundf((reading_c + (WARM_C if way > 0 else -COOL_C)) * 10.0) / 10.0, VentSpider.CUP_MIN_C, VentSpider.CUP_MAX_C)
	else:
		reading_pct = clampf(reading_pct + (MIST_PCT if way > 0 else -VENT_PCT), 0.0, 100.0)
	_refresh()


func _on_close() -> void:
	hide()
	closed.emit(reading_c if by_temperature else reading_pct)


## Only what the instrument shows; what the air really is comes out at the catch.
func _refresh() -> void:
	var id: String = GameState.THERMOMETER_ID if by_temperature else GameState.HYGROMETER_ID
	var sensor: DriftingSensor = GameState.get_sensor(id)
	var label: String = "Thermometer" if by_temperature else "Hygrometer"
	if by_temperature:
		var vent: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, StringName(VentSpider.SPECIES))
		_ideal.text = "Ideal temperature (%s ± %s) °C" % [
			SP811.number(float(vent["ideal_temp_c"]), 1), SP811.number(float(vent["temp_tolerance_c"]), 1)]
	else:
		var species: Dictionary = DataManager.get_record(GameState.SPECIES_TABLE, GameState.SENTINEL)
		_ideal.text = "Ideal relative humidity (%s ± %s) %%" % [
			SP811.number(float(species["ideal_humidity_pct"]), 0), SP811.number(GameState.CUP_TOLERANCE_PCT, 0)]
	if GameState.is_tagged(id):
		_reading.text = "%s reads %s" % [label, TagOut.NO_READING]
		_band.text = TagOut.TAG
		_band.add_theme_color_override(&"font_color", PaperTheme.MUTED)
		return
	_reading.text = "%s reads %s" % [label, SP811.number(reading_c, 1) + " °C" if by_temperature else SP811.number(reading_pct, 0) + " %"]
	var band: int = sensor.get_observed_band()
	# Its own limit is wider than hers, so say whose tolerance it is in.
	_band.text = "%s%s  ·  %s" % [DriftingSensor.band_label(band),
		" to its own ± %s °C" % SP811.number(sensor.mpe, 1) if by_temperature else "",
		"CAL " + DriftingSensor.overdue_text(sensor.cal_due_day) if sensor.is_overdue(GameClock.get_day_index())
		else "cal due day %d" % sensor.cal_due_day]
	_band.add_theme_color_override(&"font_color", { DriftingSensor.Band.IN_BAND: PaperTheme.GOOD, DriftingSensor.Band.GUARDBAND: PaperTheme.WARN }.get(band, PaperTheme.BAD))
