class_name StormLook
extends Node3D
## Dust-storm look for the open main farm surface: a hazy butterscotch sky with
## fog, plus camera-local drifting dust. Only add this to the main farm scene.
## The dome, lab and zone scenes are separate scenes and never add StormLook,
## so they stay clear. On the farm itself the look switches off whenever the
## camera focus is below ground level (pits and tunnels).
## DayNight owns the sky and ambient energy every frame; this only touches fog
## and the sky colours.

# [PLACEHOLDER] Look and dust tuning. The look is only a look: nothing here reads or
# writes range, crops or any game state.
const DUST_COUNT: int = 90
const DUST_COUNT_REDUCED: int = 30
const CHECK_INTERVAL_S: float = 0.25
const WIND_DIRECTION := Vector3(0.866025, 0.0, 0.5)
const DUST_HEIGHT_M: float = 1.5
## Dust streaks: long thin quads laid along the wind (metres), and how fast they fly.
const STREAK_SIZE := Vector2(0.05, 1.1)
const DUST_SPEED_MIN: float = 9.0
const DUST_SPEED_MAX: float = 15.0
const DUST_BOX_HALF_M: float = 16.0
const UNDERGROUND_EPSILON_M: float = 0.5
## A dusty pink-tan haze, paler than the red ground so props and water stay apart from it.
const FOG_COLOR := Color(0.80, 0.62, 0.50)
## The night haze: a moonlit grey-lilac, so a storm night is not a brown paste.
const FOG_COLOR_NIGHT := Color(0.50, 0.50, 0.62)
## Depth fog: how opaque the far haze gets (day), and at night (thinner).
const FOG_DENSITY: float = 0.55
const FOG_DENSITY_NIGHT: float = 0.30
const FOG_SKY_AFFECT: float = 0.8
## Metres in front of the camera focus (the target) that stay clear, and the metres
## beyond that over which the haze builds to full.
const FOCUS_CLEAR_M: float = 3.0
const FOG_SPAN_M: float = 34.0
const FOG_CURVE: float = 1.3
## Saturation of the whole view in a storm (1 = unchanged), so lights, water and props
## keep their own colour against the red ground.
const STORM_SATURATION: float = 0.8
const SKY_TINT := Color(0.84, 0.66, 0.46)
const SKY_TINT_STRENGTH: float = 0.5
## The darkest the storm haze lights ever go: the clear-night floor (DayNight), so a
## storm night is no darker than a clear one.
const FOG_NIGHT_MIN: float = DayNight.MOON_FLOOR

@export var environment_node: WorldEnvironment

var _dust: CPUParticles3D
var _until_check: float = 0.0
var _storm: bool = false
var _saved: bool = false
## True while a storm look holds the sky colours (DayNight leaves the sky alone then, slice 315).
static var sky_held: bool = false
var _orig_fog_enabled: bool = false
var _orig_fog_light_color: Color
var _orig_fog_density: float = 0.0
var _orig_fog_sky_affect: float = 0.0
var _orig_fog_energy: float = 1.0
var _orig_fog_mode: int = 0
var _orig_fog_begin: float = 0.0
var _orig_fog_end: float = 0.0
var _orig_fog_curve: float = 1.0
var _orig_adjust_enabled: bool = false
var _orig_adjust_saturation: float = 1.0
var _fog_begin_m: float = 37.0
var _orig_sky_top: Color
var _orig_sky_horizon: Color
var _orig_ground_horizon: Color
var _orig_ground_bottom: Color


## Whether a storm is on today. The only place that touches Weather.
static func storm_today() -> bool:
	return Weather.storm_on(GameState.world_seed, GameClock.get_day_index())


## The look is on only during a storm and only above ground.
static func look_on(storm: bool, underground: bool) -> bool:
	return storm and not underground


## True when the focus sits clearly below the natural (undug) ground height.
static func underground_at(focus_y: float, natural_ground_y: float) -> bool:
	return focus_y < natural_ground_y - UNDERGROUND_EPSILON_M


## Storm fog brightness from the night dimming DayNight writes (0.25..1).
static func fog_energy_for(daylight_level: float) -> float:
	return clampf(daylight_level, FOG_NIGHT_MIN, 1.0)


## Storm haze colour: dusty tan by day, moonlit grey-lilac at night.
static func fog_color_for(daylight_level: float) -> Color:
	return FOG_COLOR_NIGHT.lerp(FOG_COLOR, inverse_lerp(FOG_NIGHT_MIN, 1.0, clampf(daylight_level, FOG_NIGHT_MIN, 1.0)))


## How opaque the far haze gets: thinner at night so the combined darkening stays capped.
static func fog_density_for(daylight_level: float) -> float:
	return lerpf(FOG_DENSITY_NIGHT, FOG_DENSITY, inverse_lerp(FOG_NIGHT_MIN, 1.0, clampf(daylight_level, FOG_NIGHT_MIN, 1.0)))


## Where the haze starts: just in front of the camera's focus, `distance_m` from the lens.
static func fog_begin_for(distance_m: float) -> float:
	return maxf(distance_m - FOCUS_CLEAR_M, 0.0)


static func dust_amount(reduced: bool) -> int:
	return DUST_COUNT_REDUCED if reduced else DUST_COUNT


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	# A thin box, long axis up: align_y turns that axis along each speck's velocity (the
	# wind). A billboard would throw that turn away, so none is used.
	var speck := BoxMesh.new()
	speck.size = Vector3(STREAK_SIZE.x, STREAK_SIZE.y, STREAK_SIZE.x)
	speck.material = material
	var fade := Gradient.new()
	fade.set_color(0, Color(0.80, 0.60, 0.32, 0.0))
	fade.set_color(1, Color(0.72, 0.52, 0.28, 0.0))
	fade.add_point(0.2, Color(0.86, 0.66, 0.36, 0.5))
	fade.add_point(0.65, Color(0.80, 0.60, 0.34, 0.35))

	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.emitting = false
	_dust.amount = dust_amount(GameSettings.reduced_effects())
	_dust.lifetime = 2.2
	_dust.mesh = speck
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(DUST_BOX_HALF_M, 2.0, DUST_BOX_HALF_M)
	_dust.direction = WIND_DIRECTION
	_dust.spread = 3.0
	_dust.gravity = Vector3(0.0, -0.05, 0.0)
	_dust.initial_velocity_min = DUST_SPEED_MIN
	_dust.initial_velocity_max = DUST_SPEED_MAX
	_dust.particle_flag_align_y = true
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.8
	_dust.color_ramp = fade
	_dust.local_coords = false
	add_child(_dust)
	GameSettings.bus().reduced_effects_changed.connect(_on_reduced_effects_changed)
	_storm = storm_today()


func _exit_tree() -> void:
	apply(false)
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", _on_reduced_effects_changed):
		bus.disconnect(&"reduced_effects_changed", _on_reduced_effects_changed)


## Turns the fog and sky tint on or off. Safe to call repeatedly; turning it off
## puts back exactly the values that were there before the first tint.
func apply(storm_active: bool) -> void:
	if environment_node == null or environment_node.environment == null:
		return
	var env: Environment = environment_node.environment
	var sky_material: ProceduralSkyMaterial = null
	if env.sky != null:
		sky_material = env.sky.sky_material as ProceduralSkyMaterial
	if storm_active:
		if _saved:
			return
		_save(env, sky_material)
		sky_held = true
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_sky_affect = FOG_SKY_AFFECT
		env.fog_depth_curve = FOG_CURVE
		env.adjustment_enabled = true
		env.adjustment_saturation = STORM_SATURATION
		_update_fog(env)
		if sky_material != null:
			sky_material.sky_top_color = _orig_sky_top.lerp(SKY_TINT, SKY_TINT_STRENGTH)
			sky_material.sky_horizon_color = _orig_sky_horizon.lerp(SKY_TINT, SKY_TINT_STRENGTH)
			sky_material.ground_horizon_color = _orig_ground_horizon.lerp(SKY_TINT, SKY_TINT_STRENGTH)
			sky_material.ground_bottom_color = _orig_ground_bottom.lerp(SKY_TINT, SKY_TINT_STRENGTH)
	elif _saved:
		# The mode goes first: switching it resets the density.
		env.fog_mode = _orig_fog_mode as Environment.FogMode
		env.fog_enabled = _orig_fog_enabled
		env.fog_light_color = _orig_fog_light_color
		env.fog_sky_affect = _orig_fog_sky_affect
		env.fog_light_energy = _orig_fog_energy
		env.fog_depth_begin = _orig_fog_begin
		env.fog_depth_end = _orig_fog_end
		env.fog_depth_curve = _orig_fog_curve
		env.fog_density = _orig_fog_density
		env.adjustment_enabled = _orig_adjust_enabled
		env.adjustment_saturation = _orig_adjust_saturation
		if sky_material != null:
			sky_material.sky_top_color = _orig_sky_top
			sky_material.sky_horizon_color = _orig_sky_horizon
			sky_material.ground_horizon_color = _orig_ground_horizon
			sky_material.ground_bottom_color = _orig_ground_bottom
		_saved = false
		sky_held = false


## Keeps the storm haze matched to the hour (colour, thickness, light) and to the camera's
## distance while it is on.
func _update_fog_energy() -> void:
	if not _saved or environment_node == null or environment_node.environment == null:
		return
	_update_fog(environment_node.environment)


func _update_fog(env: Environment) -> void:
	var level: float = env.background_energy_multiplier
	env.fog_light_color = fog_color_for(level)
	env.fog_density = fog_density_for(level)
	env.fog_light_energy = fog_energy_for(level)
	env.fog_depth_begin = _fog_begin_m
	env.fog_depth_end = _fog_begin_m + FOG_SPAN_M


func _save(env: Environment, sky_material: ProceduralSkyMaterial) -> void:
	_orig_fog_enabled = env.fog_enabled
	_orig_fog_light_color = env.fog_light_color
	_orig_fog_density = env.fog_density
	_orig_fog_sky_affect = env.fog_sky_affect
	_orig_fog_energy = env.fog_light_energy
	_orig_fog_mode = env.fog_mode
	_orig_fog_begin = env.fog_depth_begin
	_orig_fog_end = env.fog_depth_end
	_orig_fog_curve = env.fog_depth_curve
	_orig_adjust_enabled = env.adjustment_enabled
	_orig_adjust_saturation = env.adjustment_saturation
	if sky_material != null:
		_orig_sky_top = sky_material.sky_top_color
		_orig_sky_horizon = sky_material.sky_horizon_color
		_orig_ground_horizon = sky_material.ground_horizon_color
		_orig_ground_bottom = sky_material.ground_bottom_color
	_saved = true


func _on_reduced_effects_changed(enabled: bool) -> void:
	if _dust != null:
		_dust.amount = dust_amount(enabled)


func _process(delta: float) -> void:
	_until_check -= delta
	if _until_check > 0.0:
		return
	_until_check = CHECK_INTERVAL_S
	_storm = storm_today()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var focus: Variant = FrostWind.focus_of(camera)
	if focus == null:
		_dust.emitting = false
		apply(false)
		return
	var at := Vector2(focus.x, focus.z)
	# Underground only counts when the focus is a real walker/rover target. The
	# non-IsoCamera fallback ray hits y=0, which is not a real ground position.
	var has_target: bool = camera is IsoCamera and is_instance_valid(camera.target)
	var natural_y: float = Terrain.height(at, GameState.dug, true)
	var underground: bool = has_target and underground_at(focus.y, natural_y)
	var active: bool = look_on(_storm, underground)
	if active:
		if camera is IsoCamera:
			_fog_begin_m = fog_begin_for((camera as IsoCamera).distance_m)
		_dust.global_position = Vector3(at.x, Terrain.height(at, GameState.dug) + DUST_HEIGHT_M, at.y)
		_update_fog_energy()
	_dust.emitting = active
	apply(active)
