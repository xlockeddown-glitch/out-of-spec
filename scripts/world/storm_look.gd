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
## Slice 314: low wind-blown dust near the ground (no rain-like streaks): a haze of soft
## puffs, a few rolling dust sheets, gusts, and the odd small dust devil.
const DUST_COUNT: int = 70 # [PLACEHOLDER]
const DUST_COUNT_REDUCED: int = 24 # [PLACEHOLDER]
const CHECK_INTERVAL_S: float = 0.25
const WIND_DIRECTION := Vector3(0.866025, 0.0, 0.5)
## Ground haze: soft flat puffs in a thin slab between these heights above the ground (m).
const HAZE_MIN_M: float = 0.1 # [PLACEHOLDER]
const HAZE_MAX_M: float = 0.8 # [PLACEHOLDER]
## One puff quad (m): wider than tall, so it lies low like blown dust, never a line.
const PUFF_SIZE := Vector2(2.4, 0.9) # [PLACEHOLDER]
const DUST_SPEED_MIN: float = 1.5 # [PLACEHOLDER]
const DUST_SPEED_MAX: float = 4.0 # [PLACEHOLDER]
## Sideways scatter of the drift (degrees, kept flat on the ground).
const DUST_SPREAD_DEG: float = 22.0 # [PLACEHOLDER]
const DUST_LIFETIME_S: float = 4.0 # [PLACEHOLDER]
## Puff opacity, and how much a gust thickens it.
const DUST_ALPHA: float = 0.28 # [PLACEHOLDER]
const DUST_BOX_HALF_M: float = 16.0
## Dust sheets: wide low translucent bands that roll along the wind across the box.
const SHEET_COUNT: int = 4 # [PLACEHOLDER]
const SHEET_WIDTH_M: float = 15.0 # [PLACEHOLDER]
const SHEET_HEIGHT_MIN_M: float = 0.6 # [PLACEHOLDER]
const SHEET_HEIGHT_MAX_M: float = 1.2 # [PLACEHOLDER]
const SHEET_SPEED: float = 2.2 # [PLACEHOLDER]
const SHEET_ALPHA: float = 0.22 # [PLACEHOLDER]
## Sideways spread of the sheets (m either side of the focus) and their slow wave.
const SHEET_LANE_HALF_M: float = 9.0 # [PLACEHOLDER]
const SHEET_WAVE_HZ: float = 0.15 # [PLACEHOLDER]
## Gusts: every GUST_GAP_MIN..MAX seconds the wind swells for GUST_LENGTH_S.
const GUST_GAP_MIN_S: float = 6.0 # [PLACEHOLDER]
const GUST_GAP_MAX_S: float = 14.0 # [PLACEHOLDER]
const GUST_LENGTH_S: float = 2.0 # [PLACEHOLDER]
## At a gust's peak: drift speed x(1 + this), dust opacity x(1 + this), sheets x(1 + this).
const GUST_SPEED_BOOST: float = 0.8 # [PLACEHOLDER]
const GUST_ALPHA_BOOST: float = 0.5 # [PLACEHOLDER]
const GUST_SHEET_SURGE: float = 1.2 # [PLACEHOLDER]
## Dust devil: now and then a small swirling column wanders across the box, then fades.
const DEVIL_GAP_MIN_S: float = 25.0 # [PLACEHOLDER]
const DEVIL_GAP_MAX_S: float = 50.0 # [PLACEHOLDER]
const DEVIL_LIFE_MIN_S: float = 8.0 # [PLACEHOLDER]
const DEVIL_LIFE_MAX_S: float = 12.0 # [PLACEHOLDER]
const DEVIL_FADE_IN_S: float = 1.5 # [PLACEHOLDER]
const DEVIL_FADE_OUT_S: float = 2.0 # [PLACEHOLDER]
## Distance it wanders over its life (m), its ring radius (m, 1-1.5 m wide) and puff count.
const DEVIL_TRAVEL_M: float = 14.0 # [PLACEHOLDER]
const DEVIL_RADIUS_M: float = 0.6 # [PLACEHOLDER]
const DEVIL_COUNT: int = 40 # [PLACEHOLDER]
const DEVIL_RISE_SPEED: float = 1.3 # [PLACEHOLDER]
const DEVIL_LIFETIME_S: float = 2.6 # [PLACEHOLDER]
const DEVIL_PUFF_M: float = 0.55 # [PLACEHOLDER]
const DEVIL_ALPHA: float = 0.55 # [PLACEHOLDER]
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
## Whose pass dims the light here, as in DayNight.
var post: int = UmbraSky.CAMP

var _dust: CPUParticles3D
var _sheets_root: Node3D
var _sheets: Array[MeshInstance3D] = []
var _sheet_ground_y: PackedFloat32Array = []
var _devil: CPUParticles3D
## The devil puff's shared material: its albedo alpha fades the whole devil at once
## (particle colours are baked at emission, so fading those would lag by a lifetime).
var _devil_material: StandardMaterial3D
## True while the dust is showing (storm, above ground).
var _dust_on: bool = false
var _rng := RandomNumberGenerator.new()
## Seconds of storm look so far; gusts and devils are timed on it.
var _time: float = 0.0
var _gust_start: float = -INF
var _next_gust: float = 0.0
var _sheet_travel: float = 0.0
var _devil_start: float = -INF
var _devil_life: float = 0.0
var _devil_heading: float = 0.0
var _next_devil: float = 0.0
## Natural ground under the camera focus, refreshed every check.
var _focus_ground := Vector3.ZERO
var _devil_ground_y: float = 0.0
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


## Rolling sheets shown: none with reduced effects.
static func sheet_count(reduced: bool) -> int:
	return 0 if reduced else SHEET_COUNT


## Dust devils happen only without reduced effects.
static func devils_on(reduced: bool) -> bool:
	return not reduced


## A gust's strength `since_start` seconds after it began: 0 before and after, a smooth
## 0..1..0 swell over GUST_LENGTH_S.
static func gust_envelope(since_start: float) -> float:
	if since_start <= 0.0 or since_start >= GUST_LENGTH_S:
		return 0.0
	return pow(sin(PI * since_start / GUST_LENGTH_S), 2.0)


## Gust strength at time `t` for the gust that began at `gust_start`.
static func gust_level(t: float, gust_start: float) -> float:
	return gust_envelope(t - gust_start)


## Seconds from one gust's start to the next, from a 0..1 roll.
static func gust_gap(roll: float) -> float:
	return GUST_LENGTH_S + lerpf(GUST_GAP_MIN_S, GUST_GAP_MAX_S, clampf(roll, 0.0, 1.0))


## A dust devil's opacity `elapsed` seconds into a `life`-second visit: 0 outside it,
## ramping in at the start and out at the end.
static func devil_fade(elapsed: float, life: float) -> float:
	if elapsed <= 0.0 or elapsed >= life:
		return 0.0
	return clampf(minf(elapsed / DEVIL_FADE_IN_S, (life - elapsed) / DEVIL_FADE_OUT_S), 0.0, 1.0)


## Where the devil stands (XZ, relative to the focus) `elapsed` seconds into its visit:
## it crosses the box along `heading` (radians) with a slow sideways wander.
static func devil_offset(elapsed: float, life: float, heading: float) -> Vector2:
	var u: float = clampf(elapsed / maxf(life, 0.001), 0.0, 1.0)
	var along := Vector2(cos(heading), sin(heading))
	var side := Vector2(-along.y, along.x)
	return along * lerpf(-DEVIL_TRAVEL_M * 0.5, DEVIL_TRAVEL_M * 0.5, u) + side * sin(u * TAU * 1.5) * 1.5


## A sheet's place along the wind (m from the focus), looping through the box.
static func sheet_along(travel: float, index: int) -> float:
	var spacing: float = 2.0 * DUST_BOX_HALF_M / float(SHEET_COUNT)
	return wrapf(travel + index * spacing, -DUST_BOX_HALF_M, DUST_BOX_HALF_M)


## A sheet's opacity scale: fades in and out at the box edges so the loop never pops.
static func sheet_edge_fade(along: float) -> float:
	return clampf(sin(PI * (along + DUST_BOX_HALF_M) / (2.0 * DUST_BOX_HALF_M)), 0.0, 1.0)


## A sheet's height (m), spread over the 0.6-1.2 m range.
static func sheet_height(index: int) -> float:
	return lerpf(SHEET_HEIGHT_MIN_M, SHEET_HEIGHT_MAX_M, float(index % 3) / 2.0)


## A soft round dust texture with a translucent center and clear edges.
static func soft_puff_texture() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fade.set_color(0, Color(1, 1, 1, 0.6)) # [PLACEHOLDER]
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.5, Color(1, 1, 1, 0.2)) # [PLACEHOLDER]
	fade.add_point(0.8, Color(1, 1, 1, 0.04)) # [PLACEHOLDER]
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


static func _dust_material(texture: Texture2D, billboard: BaseMaterial3D.BillboardMode) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.billboard_mode = billboard
	material.billboard_keep_scale = true
	return material


func _ready() -> void:
	_rng.randomize()
	var puff_tex: GradientTexture2D = soft_puff_texture()
	var puff := QuadMesh.new()
	puff.size = PUFF_SIZE
	puff.material = _dust_material(puff_tex, BaseMaterial3D.BILLBOARD_PARTICLES)
	# The white life ramp changes opacity while preserving the dust tint.
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	fade.add_point(0.25, Color(1, 1, 1, 1.0))
	fade.add_point(0.7, Color(1, 1, 1, 0.8))

	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.emitting = false
	_dust.amount = dust_amount(GameSettings.reduced_effects())
	_dust.lifetime = DUST_LIFETIME_S
	_dust.mesh = puff
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(DUST_BOX_HALF_M, (HAZE_MAX_M - HAZE_MIN_M) * 0.5, DUST_BOX_HALF_M)
	_dust.direction = WIND_DIRECTION
	_dust.spread = DUST_SPREAD_DEG
	_dust.flatness = 1.0
	_dust.gravity = Vector3.ZERO
	_dust.initial_velocity_min = DUST_SPEED_MIN
	_dust.initial_velocity_max = DUST_SPEED_MAX
	_dust.scale_amount_min = 0.7
	_dust.scale_amount_max = 1.5
	_dust.color_ramp = fade
	_dust.local_coords = false
	add_child(_dust)

	_sheets_root = Node3D.new()
	_sheets_root.name = "DustSheets"
	_sheets_root.top_level = true
	add_child(_sheets_root)
	for i: int in SHEET_COUNT:
		var quad := QuadMesh.new()
		quad.size = Vector2(SHEET_WIDTH_M, sheet_height(i))
		var sheet := MeshInstance3D.new()
		sheet.name = "Sheet%d" % i
		sheet.mesh = quad
		# Faces the camera about the up axis, so a sheet never shows edge-on as a line.
		sheet.material_override = _dust_material(puff_tex, BaseMaterial3D.BILLBOARD_FIXED_Y)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.visible = false
		_sheets_root.add_child(sheet)
		_sheets.append(sheet)
	_sheet_ground_y.resize(SHEET_COUNT)

	var swirl := QuadMesh.new()
	swirl.size = Vector2(DEVIL_PUFF_M, DEVIL_PUFF_M)
	_devil_material = _dust_material(puff_tex, BaseMaterial3D.BILLBOARD_PARTICLES)
	_devil_material.albedo_color.a = 0.0
	swirl.material = _devil_material
	_devil = CPUParticles3D.new()
	_devil.name = "DustDevil"
	_devil.emitting = false
	_devil.amount = DEVIL_COUNT
	_devil.lifetime = DEVIL_LIFETIME_S
	_devil.mesh = swirl
	_devil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_devil.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_devil.emission_ring_axis = Vector3.UP
	_devil.emission_ring_radius = DEVIL_RADIUS_M
	_devil.emission_ring_inner_radius = DEVIL_RADIUS_M * 0.6
	_devil.emission_ring_height = 0.1
	_devil.direction = Vector3.UP
	_devil.spread = 8.0
	_devil.initial_velocity_min = DEVIL_RISE_SPEED * 0.8
	_devil.initial_velocity_max = DEVIL_RISE_SPEED * 1.2
	# Tangential pull (around the up axis) spins the puffs; a small inward pull keeps the column narrow.
	_devil.gravity = Vector3(0.0, -0.1, 0.0)
	_devil.tangential_accel_min = 5.0
	_devil.tangential_accel_max = 7.0
	_devil.radial_accel_min = -1.2
	_devil.radial_accel_max = -0.8
	_devil.scale_amount_min = 0.8
	_devil.scale_amount_max = 1.4
	_devil.color_ramp = fade
	_devil.local_coords = true
	_devil.top_level = true
	_devil.visible = false
	add_child(_devil)

	GameSettings.bus().reduced_effects_changed.connect(_on_reduced_effects_changed)
	_storm = storm_today()
	_tint_dust(1.0, 0.0)


func _exit_tree() -> void:
	apply(false)
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", _on_reduced_effects_changed):
		bus.disconnect(&"reduced_effects_changed", _on_reduced_effects_changed)


## Turns the fog and sky tint on or off. Safe to call repeatedly; turning it off
## puts back exactly the values that were there before the first tint.
func apply(storm_active: bool) -> void:
	_show_dust(storm_active, GameSettings.reduced_effects())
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
	env.fog_light_color = fog_color_for(_hour_level(level))
	env.fog_density = fog_density_for(_hour_level(level))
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
	if not devils_on(enabled):
		_end_devil()
	_show_dust(_dust_on, enabled)


## Dust on or off: haze emitting, sheets shown (unless reduced). Off stops everything.
func _show_dust(on: bool, reduced: bool) -> void:
	if _dust == null:
		return
	if on and not _dust_on:
		_time = 0.0
		_gust_start = -INF
		_next_gust = gust_gap(_rng.randf())
		_next_devil = lerpf(DEVIL_GAP_MIN_S, DEVIL_GAP_MAX_S, _rng.randf())
	var switching_on: bool = on and not _dust_on
	_dust_on = on
	_dust.emitting = on
	var shown: int = sheet_count(reduced) if on else 0
	for i: int in _sheets.size():
		_sheets[i].visible = i < shown
	if switching_on:
		# Place the sheets (and any devil) at the focus now, so nothing draws a frame at the origin.
		_animate(0.0)
	if not on:
		_end_devil()


func _end_devil() -> void:
	if _devil == null:
		return
	_devil.emitting = false
	_devil.visible = false
	_devil_material.albedo_color.a = 0.0
	_devil_start = -INF


## Starts a dust devil now (it then fades and crosses as usual). Does nothing while the
## look is off or with reduced effects, or while a devil is already out.
func start_devil() -> void:
	if not _dust_on or not devils_on(GameSettings.reduced_effects()) or _devil_start != -INF:
		return
	_devil_start = _time
	_devil_life = lerpf(DEVIL_LIFE_MIN_S, DEVIL_LIFE_MAX_S, _rng.randf())
	_devil_heading = _rng.randf() * TAU
	_devil.restart()
	_devil.emitting = true
	_devil.visible = true
	_place_devil()


## The level the hour would give without a pass, so Phobos doesn't turn the haze to evening.
func _hour_level(level: float) -> float:
	return level / UmbraPass.share(GameClock.elapsed_days, post)


## Dust colours follow the hour (tan by day, grey-lilac at night) and thicken in a gust.
func _tint_dust(level: float, gust: float) -> void:
	var tint: Color = fog_color_for(_hour_level(level)) * lerpf(0.30, 0.85, inverse_lerp(FOG_NIGHT_MIN, 1.0, level)) # [PLACEHOLDER]
	var boost: float = 1.0 + GUST_ALPHA_BOOST * gust
	_dust.color = Color(tint, clampf(DUST_ALPHA * boost, 0.0, 1.0))
	for sheet: MeshInstance3D in _sheets:
		(sheet.material_override as StandardMaterial3D).albedo_color = Color(tint, SHEET_ALPHA)
	_devil.color = Color(tint, DEVIL_ALPHA)


func _daylight_level() -> float:
	if environment_node == null or environment_node.environment == null:
		return 1.0
	return environment_node.environment.background_energy_multiplier


## Per-frame dust motion while the look is on: gusts, rolling sheets, the dust devil.
func _animate(delta: float) -> void:
	_time += delta
	if _time >= _next_gust:
		_gust_start = _time
		_next_gust = _time + gust_gap(_rng.randf())
	var gust: float = gust_level(_time, _gust_start)
	_dust.speed_scale = 1.0 + GUST_SPEED_BOOST * gust
	var level: float = _daylight_level()
	_tint_dust(level, gust)
	var wind := Vector3(WIND_DIRECTION.x, 0.0, WIND_DIRECTION.z).normalized()
	var side := Vector3(-wind.z, 0.0, wind.x)
	_sheet_travel += delta * SHEET_SPEED * (1.0 + GUST_SHEET_SURGE * gust)
	for i: int in _sheets.size():
		var sheet: MeshInstance3D = _sheets[i]
		if not sheet.visible:
			continue
		var along: float = sheet_along(_sheet_travel, i)
		var lane: float = lerpf(-SHEET_LANE_HALF_M, SHEET_LANE_HALF_M, float(i) / maxf(SHEET_COUNT - 1, 1))
		lane += sin(_time * TAU * SHEET_WAVE_HZ + i * 1.7) * 1.5
		var spot: Vector3 = _focus_ground + wind * along + side * lane
		# The slow wave lifts and lowers each sheet a little as it rolls.
		var lift: float = 0.5 + 0.5 * sin(_time * TAU * SHEET_WAVE_HZ * 1.3 + i * 2.3)
		sheet.global_position = Vector3(spot.x, _sheet_ground_y[i] + sheet_height(i) * 0.5 - 0.1, spot.z)
		sheet.scale = Vector3(1.0, lerpf(0.8, 1.1, lift) * (1.0 + 0.25 * gust), 1.0)
		var mat := sheet.material_override as StandardMaterial3D
		mat.albedo_color.a = clampf(SHEET_ALPHA * sheet_edge_fade(along) * (0.7 + 0.3 * lift) * (1.0 + GUST_ALPHA_BOOST * gust), 0.0, 1.0)
	_animate_devil()


func _animate_devil() -> void:
	if not devils_on(GameSettings.reduced_effects()):
		return
	if _devil_start == -INF:
		if _time < _next_devil:
			return
		start_devil()
		return
	if _time - _devil_start >= _devil_life:
		_end_devil()
		_next_devil = _time + lerpf(DEVIL_GAP_MIN_S, DEVIL_GAP_MAX_S, _rng.randf())
		return
	_place_devil()


## Moves the devil along its path and fades the whole column (material alpha, instant).
func _place_devil() -> void:
	var elapsed: float = _time - _devil_start
	var at: Vector2 = devil_offset(elapsed, _devil_life, _devil_heading)
	_devil.global_position = Vector3(_focus_ground.x + at.x, _devil_ground_y, _focus_ground.z + at.y)
	_devil_material.albedo_color.a = devil_fade(elapsed, _devil_life)


func _process(delta: float) -> void:
	if _dust_on:
		_animate(delta)
	_until_check -= delta
	if _until_check > 0.0:
		return
	_until_check = CHECK_INTERVAL_S
	_storm = storm_today()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var focus: Variant = FrostWind.focus_of(camera)
	if focus == null:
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
		var ground_y: float = Terrain.height(at, GameState.dug)
		_focus_ground = Vector3(at.x, ground_y, at.y)
		_dust.global_position = Vector3(at.x, ground_y + (HAZE_MIN_M + HAZE_MAX_M) * 0.5, at.y)
		FrostWind.fit_wind(camera, _dust, WIND_DIRECTION, DUST_BOX_HALF_M, dust_amount(GameSettings.reduced_effects()))
		_refresh_grounds()
		_update_fog_energy()
	apply(active)


## The ground under each sheet and the devil, sampled at the check rate (cheap enough).
func _refresh_grounds() -> void:
	for i: int in _sheets.size():
		var p: Vector3 = _sheets[i].global_position
		_sheet_ground_y[i] = Terrain.height(Vector2(p.x, p.z), GameState.dug) if _sheets[i].visible else _focus_ground.y
	if _devil.visible:
		var d: Vector3 = _devil.global_position
		_devil_ground_y = Terrain.height(Vector2(d.x, d.z), GameState.dug)
	else:
		_devil_ground_y = _focus_ground.y
