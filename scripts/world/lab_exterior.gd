class_name LabExterior
extends ModelSlot
## The calibration lab's outside on the farm (geodesic_lab.glb). Its lit panels
## emit_lab_l1..l3 show the lab's size: one pair for small, two for medium,
## all three for large.

const PANEL_PART := "emit_lab_l%d"
const PANEL_COUNT := 3
const BEACON_PART := "emit_beacon"
## Beacon flashes per second at night. [PLACEHOLDER]
const BLINK_HZ: float = 0.5

var _dawn_hour: float = 4.5
var _dusk_hour: float = 19.5
var _time: float = 0.0
var _beacon_on: bool = true


func _ready() -> void:
	super()
	GameState.lab_changed.connect(show_lab_size)
	show_lab_size()
	_dawn_hour = DataManager.get_number(&"day_night", "dawn_hour", _dawn_hour)
	_dusk_hour = DataManager.get_number(&"day_night", "dusk_hour", _dusk_hour)
	_update_beacon()


func _exit_tree() -> void:
	if GameState.lab_changed.is_connected(show_lab_size):
		GameState.lab_changed.disconnect(show_lab_size)


func _process(delta: float) -> void:
	_time += delta
	_update_beacon()


func _update_beacon() -> void:
	var lit: bool = beacon_lit(GameClock.get_hour(), _dawn_hour, _dusk_hour, _time)
	if lit != _beacon_on:
		_beacon_on = lit
		set_part_visible(BEACON_PART, lit)


## Lights the panel pairs up to the lab's size (GameState.lab_size, 0 = small).
func show_lab_size() -> void:
	for level: int in PANEL_COUNT:
		set_part_visible(PANEL_PART % (level + 1), level <= GameState.lab_size)


## Night is before dawn or from dusk on (hours from data/day_night.json).
static func is_night(hour: float, dawn_hour: float, dusk_hour: float) -> bool:
	return hour < dawn_hour or hour >= dusk_hour


## The apex beacon: off by day, flashing at night (`time` in seconds).
static func beacon_lit(hour: float, dawn_hour: float, dusk_hour: float, time: float) -> bool:
	return is_night(hour, dawn_hour, dusk_hour) and fmod(time * BLINK_HZ, 1.0) < 0.5
