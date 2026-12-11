class_name RoverLights
extends Node3D
## The rover's headlights, on or low as GameState has them.

## [PLACEHOLDER]
const ENERGY: float = 3.0
const RANGE_M: float = 11.0
const ANGLE_DEG: float = 28.0
const COLOR := Color("#f5a623")

## Surface rovers (slice 293): the lights follow the clock and the weather, not the
## tunnel switch, and cost no battery. Tunnel scenes leave this off and are unchanged.
@export var surface_mode: bool = false
@export var model_slot: ModelSlot

## Surface beam [PLACEHOLDER]: wider and tilted down for the high camera.
const SURFACE_ENERGY: float = 5.5
const SURFACE_RANGE_M: float = 22.0
const SURFACE_ANGLE_DEG: float = 55.0
const GLOW_ENERGY: float = 4.0
const GLOW_RANGE_M: float = 8.0
const SURFACE_PITCH: float = -0.5
const SURFACE_COLOR := Color("#ffe2a8")
## Lights come on this long before dusk and go off this long after dawn [PLACEHOLDER].
const LEAD_HOURS: float = 0.5
const CONFIG_TABLE: StringName = &"day_night"

var _storm_day: int = -1
var _storm: bool = false
var _surface_on: bool = false
var _dawn_hour: float = 4.5
var _dusk_hour: float = 19.5

## Cosmetic depth-dimming multiplier (e.g. ColonyMine depth ambience), kept
## separate from any gameplay dimming (slice 184) so both can combine cleanly.
var depth_dim_multiplier: float = 1.0:
	set(value):
		depth_dim_multiplier = maxf(value, 0.0)
		_apply_energy()


## True when a surface rover shows its lights: night (with the lead) or a storm.
static func surface_wants_lights(hour: float, storm: bool, dawn_hour: float, dusk_hour: float) -> bool:
	if storm:
		return true
	return hour >= dusk_hour - LEAD_HOURS or hour < dawn_hour + LEAD_HOURS


func _ready() -> void:
	for x: float in [-0.25, 0.25]:
		var beam := SpotLight3D.new()
		beam.position.x = x
		if surface_mode:
			beam.rotation.x = SURFACE_PITCH
			beam.light_color = SURFACE_COLOR
			beam.light_energy = SURFACE_ENERGY
			beam.spot_range = SURFACE_RANGE_M
			beam.spot_angle = SURFACE_ANGLE_DEG
			beam.shadow_enabled = false
		else:
			beam.rotation.x = -0.15
			beam.light_color = COLOR
			beam.light_energy = ENERGY * depth_dim_multiplier
			beam.spot_range = RANGE_M
			beam.spot_angle = ANGLE_DEG
		add_child(beam)
	if surface_mode:
		# A soft glow so the tiles around the rover can be worked too [PLACEHOLDER].
		var glow := OmniLight3D.new()
		glow.position = Vector3(0.0, 1.6, 0.8)
		glow.light_color = SURFACE_COLOR
		glow.light_energy = GLOW_ENERGY
		glow.omni_range = GLOW_RANGE_M
		glow.shadow_enabled = false
		add_child(glow)
		_dawn_hour = DataManager.get_number(CONFIG_TABLE, "dawn_hour", _dawn_hour)
		_dusk_hour = DataManager.get_number(CONFIG_TABLE, "dusk_hour", _dusk_hour)
		GameState.upgrades_changed.connect(_refresh, CONNECT_DEFERRED)
		_refresh()
		_refresh.call_deferred()
		return
	GameState.rover_lights_changed.connect(_refresh)
	# The rover swaps its model after this, for wide treads.
	GameState.upgrades_changed.connect(_refresh, CONNECT_DEFERRED)
	_refresh.call_deferred()


func _process(_delta: float) -> void:
	if surface_mode:
		_update_surface()


## Worked out here on every client from the synced clock and weather: no message.
func _update_surface() -> void:
	var day: int = GameClock.get_day_index()
	if day != _storm_day:
		_storm_day = day
		_storm = StormLook.storm_today()
	var on: bool = surface_wants_lights(GameClock.get_hour(), _storm,
			_dawn_hour, _dusk_hour)
	if on == _surface_on and visible == on:
		return
	_surface_on = on
	visible = on
	if model_slot != null:
		model_slot.set_part_visible("emit_headlights", on)


func _apply_energy() -> void:
	if surface_mode:
		return
	for child: Node in get_children():
		if child is SpotLight3D:
			(child as SpotLight3D).light_energy = ENERGY * depth_dim_multiplier


func _refresh() -> void:
	if surface_mode:
		_surface_on = not _surface_on  # force the model parts to be set again
		_update_surface()
		return
	visible = GameState.rover_lights
	model_slot.set_part_visible("emit_headlights", visible)
