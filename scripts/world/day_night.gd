class_name DayNight
extends DirectionalLight3D
## Drives the farm sun from GameClock (hours in data/day_night.json): rises at
## 04:30, peaks at noon, sets at 19:30, so the 06:00 start of each game day is
## already light. Warm at dawn and dusk, fading to dim blue moonlight over a short
## twilight. Also scales the sky and ambient light so nights read as nights.

signal daylight_changed

var _night: bool = false

const CONFIG_TABLE: StringName = &"day_night"
const COLOR_LOW_SUN := Color(1.0, 0.62, 0.38)
const COLOR_HIGH_SUN := Color(1.0, 0.97, 0.92)
const COLOR_MOON := Color(0.55, 0.65, 1.0)

## A turning sun redraws every shadow's edge each frame, and the edges crawl. So it turns in steps:
## a shadow's tip moves about this far for each metre of the thing's height, then holds still.
const SHADOW_STEP_M: float = 0.02
## Each stretch of this many hours is cut into even steps, more of them where shadows move fast.
const STRETCH_HOURS: float = 0.25
## The clock counts days, so the same hour differs by a hair from day to day: a step starts this early.
const CLOCK_SLACK_HOURS: float = 0.00001

@export var environment_node: WorldEnvironment
@export var day_energy: float = 1.0
## [PLACEHOLDER] The darkest ambient (a clear night): raised from 0.25 so plot lines can
## just be seen by moonlight. A storm never goes below it (StormLook).
const MOON_FLOOR: float = 0.40
@export var night_energy: float = 0.16
@export var min_ambient: float = MOON_FLOOR

## Whose pass dims this sun: the camp, or a standing stone 10 to 24 km away (UmbraStonePlace).
var post: int = UmbraSky.CAMP
var _dawn_hour: float
var _dusk_hour: float
var _dawn_yaw_deg: float
var _dusk_yaw_deg: float
var _min_elevation_deg: float
var _max_elevation_deg: float
var _twilight_hours: float
## The scene's own sky colors, put back on exit.
var _default_sky_top: Color
var _default_sky_horizon: Color
var _has_default_sky: bool = false


func _ready() -> void:
	var sky_material: ProceduralSkyMaterial = _sky_material()
	if sky_material != null:
		_default_sky_top = sky_material.sky_top_color
		_default_sky_horizon = sky_material.sky_horizon_color
		_has_default_sky = true
	_dawn_hour = DataManager.get_number(CONFIG_TABLE, "dawn_hour", NAN)
	_dusk_hour = DataManager.get_number(CONFIG_TABLE, "dusk_hour", NAN)
	_dawn_yaw_deg = DataManager.get_number(CONFIG_TABLE, "dawn_yaw_deg", NAN)
	_dusk_yaw_deg = DataManager.get_number(CONFIG_TABLE, "dusk_yaw_deg", NAN)
	_min_elevation_deg = DataManager.get_number(CONFIG_TABLE, "min_elevation_deg", NAN)
	_max_elevation_deg = DataManager.get_number(CONFIG_TABLE, "max_elevation_deg", NAN)
	_twilight_hours = DataManager.get_number(CONFIG_TABLE, "twilight_hours", NAN)
	for value: float in [_dawn_hour, _dusk_hour, _dawn_yaw_deg, _dusk_yaw_deg,
			_min_elevation_deg, _max_elevation_deg, _twilight_hours]:
		if not is_finite(value):
			push_error("DayNight: expected numeric settings in data/day_night.json.")
			set_process(false)
			return
	if _dawn_hour < 0.0 or _dawn_hour >= _dusk_hour or _dusk_hour >= GameClock.HOURS_PER_DAY:
		push_error("DayNight: expected dawn before dusk within one wall-clock day.")
		set_process(false)
	elif _min_elevation_deg < 0.0 or _min_elevation_deg > _max_elevation_deg or _max_elevation_deg > 90.0:
		push_error("DayNight: expected 0 <= min_elevation_deg <= max_elevation_deg <= 90.")
		set_process(false)
	elif _twilight_hours <= 0.0:
		push_error("DayNight: expected twilight_hours > 0.")
		set_process(false)


func _process(_delta: float) -> void:
	var hour: float = GameClock.get_hour()
	if _night != LabExterior.is_night(hour, _dawn_hour, _dusk_hour):
		_night = not _night
		daylight_changed.emit()
	var t: float = inverse_lerp(_dawn_hour, _dusk_hour, hour)  # 0 dawn .. 1 dusk
	var daylight: float = clampf(sin(clampf(t, 0.0, 1.0) * PI), 0.0, 1.0)
	var is_day: bool = t > 0.0 and t < 1.0

	rotation_degrees = sun_degrees(held_hour(hour))

	# Phobos before the Sun, from the clock alone. Reduced effects doesn't change it: it is slow
	# (no flash), it is what the quest is about, and all players must see the same light.
	var share: float = UmbraPass.share(GameClock.elapsed_days, post) if is_day else 1.0

	if is_day:
		light_energy = lerpf(night_energy, day_energy, sqrt(daylight)) * share
		light_color = COLOR_LOW_SUN.lerp(COLOR_HIGH_SUN, clampf(daylight * 2.0, 0.0, 1.0))
	else:
		light_energy = night_energy
		# Fade warm sun to moonlight over the twilight, both after dusk and before dawn.
		var hours_into_night: float = minf(fposmod(hour - _dusk_hour, GameClock.HOURS_PER_DAY),
			fposmod(_dawn_hour - hour, GameClock.HOURS_PER_DAY))
		light_color = COLOR_LOW_SUN.lerp(COLOR_MOON, clampf(hours_into_night / _twilight_hours, 0.0, 1.0))

	if is_day:
		light_color = light_color.lerp(CuteLook.SUN, daylight * 0.5)

	if environment_node and environment_node.environment:
		var env: Environment = environment_node.environment
		var level: float = lerpf(min_ambient, 1.0, daylight) * share
		env.background_energy_multiplier = level
		env.ambient_light_energy = level
	_update_sky()


## Where the sun stands at `hour`, degrees, turning smoothly.
func sun_degrees(hour: float) -> Vector3:
	var t: float = inverse_lerp(_dawn_hour, _dusk_hour, hour)
	var elevation: float = maxf(sin(clampf(t, 0.0, 1.0) * PI) * _max_elevation_deg, _min_elevation_deg)
	var yaw: float = lerpf(_dawn_yaw_deg, _dusk_yaw_deg, clampf(t, 0.0, 1.0))
	if t <= 0.0 or t >= 1.0:
		# Count from dusk across midnight, then ease toward the next dawn azimuth.
		var night_hours: float = GameClock.HOURS_PER_DAY - (_dusk_hour - _dawn_hour)
		var hours_since_dusk: float = fposmod(hour - _dusk_hour, GameClock.HOURS_PER_DAY)
		var night_progress: float = smoothstep(0.0, 1.0, hours_since_dusk / night_hours)
		var night_arc_deg: float = fposmod(_dawn_yaw_deg - _dusk_yaw_deg, rad_to_deg(TAU))
		yaw = _dusk_yaw_deg + night_arc_deg * night_progress
	return Vector3(-elevation, yaw, 0.0)


## The hour the sun's direction is held at. From the clock alone, so a sleep or a clock put back
## lands right and all players see the same shadows.
func held_hour(hour: float) -> float:
	hour += CLOCK_SLACK_HOURS
	var start: float = floorf(hour / STRETCH_HOURS) * STRETCH_HOURS
	var moved_m: float = shadow_tip(sun_degrees(start)).distance_to(shadow_tip(sun_degrees(start + STRETCH_HOURS)))
	var steps: float = maxf(1.0, ceilf(moved_m / SHADOW_STEP_M))
	return start + floorf((hour - start) / STRETCH_HOURS * steps) / steps * STRETCH_HOURS


## Where the shadow of a point 1 m up falls on flat ground, m, for a sun at `degrees`.
static func shadow_tip(degrees: Vector3) -> Vector2:
	return Vector2.from_angle(deg_to_rad(degrees.y)) / tan(deg_to_rad(maxf(-degrees.x, 1.0)))


## The sky material is shared with the packed scene: put the scene's own colours back on exit
## so a reload never takes the colors written here for the scene's own.
func _exit_tree() -> void:
	var sky_material: ProceduralSkyMaterial = _sky_material()
	if not _has_default_sky or sky_material == null:
		return
	# StormLook may restore its saved colours as it leaves too: put ours back after it.
	var top: Color = _default_sky_top
	var horizon: Color = _default_sky_horizon
	var restore := func() -> void:
		sky_material.sky_top_color = top
		sky_material.sky_horizon_color = horizon
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.process_frame.connect(restore, CONNECT_ONE_SHOT)
	else:
		restore.call()


func _sky_material() -> ProceduralSkyMaterial:
	if environment_node == null or environment_node.environment == null or environment_node.environment.sky == null:
		return null
	return environment_node.environment.sky.sky_material as ProceduralSkyMaterial


## Keeps the sky in its year-round colors, also after someone else (StormLook restoring after a storm)
## changed them. Leaves the sky alone while a storm look holds it: before it does (a storm day entered
## fresh) these go on first, so the storm tint always starts from them.
func _update_sky() -> void:
	if not _has_default_sky or StormLook.sky_held:
		return
	var sky_material: ProceduralSkyMaterial = _sky_material()
	if sky_material == null:
		return
	if sky_material.sky_top_color != CuteLook.SKY or sky_material.sky_horizon_color != CuteLook.HORIZON:
		sky_material.sky_top_color = CuteLook.SKY
		sky_material.sky_horizon_color = CuteLook.HORIZON
