class_name LabStatusLamp
extends ModelSlot
## A lamp on a lab prop that follows the game: the chiller's status bar shows
## whether the dome's climate is in band, the cal pad sign whether the pad is free.
## Teal is good, amber is not. Updates on signals, plus a slow check for sensor drift.

enum Source { CLIMATE, PAD }

const GOOD: Color = Color("#38E1C6")  # same teal as ScopeTheme.TEAL
const BAD: Color = Color("#F5A623")  # same amber as ScopeTheme.AMBER
## Seconds between checks for drift, which has no signal. [PLACEHOLDER]
const POLL_S: float = 1.0

@export var source: Source = Source.CLIMATE
## The emit_* part to recolour.
@export var lamp_part: String = "emit_status_bar"

var _good: bool = true
var _applied: bool = false
var _pad: ParkingPad = null


func _ready() -> void:
	super()
	if source == Source.PAD:
		_pad = get_parent() as ParkingPad
		if _pad:
			_pad.rover_entered.connect(refresh)
			_pad.rover_exited.connect(refresh)
	else:
		GameState.molt_changed.connect(_on_molt_changed)
		GameState.calibration_recorded.connect(_on_calibration_recorded)
		var timer := Timer.new()
		timer.wait_time = POLL_S
		timer.timeout.connect(refresh)
		add_child(timer)
		timer.start()
	refresh()


## Recomputes the lamp and recolours it if it changed.
func refresh() -> void:
	var good: bool = pad_free(_pad.rover_inside) if source == Source.PAD and _pad else climate_in_band(GameState.molt_pause_causes())
	if _applied and good == _good:
		return
	_good = good
	_applied = set_part_color(lamp_part, lamp_color(good))


func is_good() -> bool:
	return _good


func _on_molt_changed(_progress: float, _stage: int) -> void:
	refresh()


func _on_calibration_recorded(_record: Dictionary) -> void:
	refresh()


## The dome's temperature and humidity are in band when nothing holds the molt back.
static func climate_in_band(pause_causes: PackedStringArray) -> bool:
	return pause_causes.is_empty()


## The field cal pad is free while no rover sits on it.
static func pad_free(rover_inside: bool) -> bool:
	return not rover_inside


static func lamp_color(good: bool) -> Color:
	return GOOD if good else BAD
