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
			push_warning("LabStatusLamp %s: Source.PAD needs a ParkingPad parent; lamp left as is." % name)
			return
	else:
		GameState.molt_changed.connect(_on_molt_changed)
		GameState.calibration_recorded.connect(_on_calibration_recorded)
		var timer := Timer.new()
		timer.wait_time = POLL_S
		timer.timeout.connect(refresh)
		add_child(timer)
		timer.start()
	refresh()


func _exit_tree() -> void:
	if GameState.molt_changed.is_connected(_on_molt_changed):
		GameState.molt_changed.disconnect(_on_molt_changed)
	if GameState.calibration_recorded.is_connected(_on_calibration_recorded):
		GameState.calibration_recorded.disconnect(_on_calibration_recorded)
	if is_instance_valid(_pad):
		if _pad.rover_entered.is_connected(refresh):
			_pad.rover_entered.disconnect(refresh)
		if _pad.rover_exited.is_connected(refresh):
			_pad.rover_exited.disconnect(refresh)


## Recomputes the lamp and recolours it if it changed.
func refresh() -> void:
	var good: bool
	if source == Source.PAD:
		if _pad == null:
			return
		good = pad_free(_pad.rover_inside)
	else:
		good = GameState.climate_tag_reason() == "" and climate_in_band(SpiderMood.display_band(""))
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


## In band by what the climate instruments read, right or wrong, as the tanks' lights are
## (SpiderMood): the lamp must not give a hidden error away.
static func climate_in_band(display: DriftingSensor.Band) -> bool:
	return display != DriftingSensor.Band.OUT_OF_TOLERANCE


## The field cal pad is free while no rover sits on it.
static func pad_free(rover_inside: bool) -> bool:
	return not rover_inside


static func lamp_color(good: bool) -> Color:
	return GOOD if good else BAD
