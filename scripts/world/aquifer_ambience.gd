class_name AquiferAmbience
extends Node3D
## Purely cosmetic, local-only atmosphere for the Flooded Aquifer (slice 174):
## ceiling water drips near the player and a depth-scaled water-sound hook.
## Never synced over co-op and never written to saves.

## [PLACEHOLDER] Ambience strength (0.0..1.0) by aquifer depth (0 = hub, 1..6 = depths).
const DEPTH_STRENGTH: Array[float] = [0.0, 0.3, 0.4, 0.5, 0.68, 0.84, 1.0]

## [PLACEHOLDER] Low-end PC drip budget (matches FrostWind.DRIFT_COUNT).
const MAX_DRIP_COUNT: int = 24
const CHECK_INTERVAL_S: float = 0.25
const DRIP_CEILING_Y: float = 3.0
const DRIP_EXTENTS := Vector3(7.0, 0.2, 7.0)
const DRIP_LIFETIME_S: float = 0.7

## [PLACEHOLDER] Water-sound hook tuning (AudioStreamPlayer stream left null until audio lands).
const MUTE_VOLUME_DB: float = -80.0
const MIN_VOLUME_DB: float = -24.0
const MAX_VOLUME_DB: float = -8.0
const MAX_PITCH_SCALE: float = 1.05
const MIN_PITCH_SCALE: float = 0.85

## Current aquifer depth (0 = hub, 1..AquiferDepth.MAX_DEPTH = below).
var depth: int = 0:
	set(value):
		depth = value
		if _drips != null or _audio != null:
			refresh()

## Local accessibility / reduced-effects toggle: turns ceiling drips off. GameSettings is
## the source of truth: it is re-read on every tree entry, so a value set while detached
## does not survive add_child.
var reduced_effects: bool = false:
	set(value):
		reduced_effects = value
		if _drips != null or _audio != null:
			refresh()

## Optional focus target (e.g. Rover); falls back to active camera's centre ray.
var target: Node3D

## Current drip strength 0..1 (CPUParticles3D has no amount_ratio; amount is scaled instead).
var drip_ratio: float = 0.0

var _drips: CPUParticles3D
var _audio: AudioStreamPlayer
var _until_check: float = 0.0


## Pure strength lookup by depth level (0.0 at hub or below 1, growing with depth).
static func strength_at_depth(depth_level: int) -> float:
	if depth_level <= 0:
		return 0.0
	var idx: int = mini(depth_level, DEPTH_STRENGTH.size() - 1)
	return DEPTH_STRENGTH[idx]


## Whether ceiling drips should emit at `depth_level` given `is_reduced_effects`.
static func drips_enabled(depth_level: int, is_reduced_effects: bool) -> bool:
	return not is_reduced_effects and strength_at_depth(depth_level) > 0.0


func _enter_tree() -> void:
	var bus: Object = GameSettings.bus()
	if not bus.is_connected(&"reduced_effects_changed", _on_reduced_effects_changed):
		bus.connect(&"reduced_effects_changed", _on_reduced_effects_changed)
	# A toggle made while detached was missed (disconnected), so re-read it.
	reduced_effects = GameSettings.reduced_effects()


func _exit_tree() -> void:
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", _on_reduced_effects_changed):
		bus.disconnect(&"reduced_effects_changed", _on_reduced_effects_changed)


func _on_reduced_effects_changed(enabled: bool) -> void:
	reduced_effects = enabled


func _ready() -> void:
	_build_drips()
	_build_audio()
	refresh()


func _build_drips() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true

	var drop_mesh := QuadMesh.new()
	drop_mesh.size = Vector2(0.05, 0.14)
	drop_mesh.material = material

	var fade := Gradient.new()
	var bright := Color(AquiferLook.POOL_GLOW_COLOR, 0.78)
	var mid := Color(AquiferLook.WATER_SURFACE_TINT, 0.65)
	fade.set_color(0, Color(AquiferLook.POOL_GLOW_COLOR, 0.0))
	fade.set_color(1, Color(AquiferLook.WATER_SHALLOW, 0.0))
	fade.add_point(0.15, bright)
	fade.add_point(0.55, mid)

	_drips = CPUParticles3D.new()
	_drips.name = "Drips"
	_drips.emitting = false
	_drips.amount = MAX_DRIP_COUNT
	_drips.lifetime = DRIP_LIFETIME_S
	_drips.mesh = drop_mesh
	_drips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drips.emission_box_extents = DRIP_EXTENTS
	_drips.direction = Vector3.DOWN
	_drips.spread = 2.0
	_drips.gravity = Vector3(0.0, -9.8, 0.0)
	_drips.initial_velocity_min = 0.2
	_drips.initial_velocity_max = 0.6
	_drips.scale_amount_min = 0.75
	_drips.scale_amount_max = 1.25
	_drips.color_ramp = fade
	_drips.local_coords = false
	add_child(_drips)


func _build_audio() -> void:
	_audio = AudioStreamPlayer.new()
	_audio.name = "WaterAmbience"
	# [PLACEHOLDER] No water ambient .ogg/.wav exists in assets/ yet; stream stays null as the hook.
	_audio.stream = null
	_audio.volume_db = MUTE_VOLUME_DB
	_audio.pitch_scale = 1.0
	add_child(_audio)


## Updates drip emission and water-sound volume/pitch for the current depth and reduced_effects.
func refresh() -> void:
	var strength: float = strength_at_depth(depth)
	if _drips != null:
		var emit_drips: bool = drips_enabled(depth, reduced_effects)
		drip_ratio = strength if emit_drips else 0.0
		if emit_drips:
			var want: int = clampi(roundi(MAX_DRIP_COUNT * drip_ratio), 1, MAX_DRIP_COUNT)
			if _drips.amount != want:
				_drips.amount = want
		_drips.emitting = emit_drips
		set_process(emit_drips)
	if _audio != null:
		if strength <= 0.0:
			_audio.volume_db = MUTE_VOLUME_DB
			_audio.pitch_scale = 1.0
			if _audio.playing:
				_audio.stop()
		else:
			_audio.volume_db = lerpf(MIN_VOLUME_DB, MAX_VOLUME_DB, strength)
			_audio.pitch_scale = lerpf(MAX_PITCH_SCALE, MIN_PITCH_SCALE, strength)
			if _audio.stream != null and not _audio.playing:
				_audio.play()


func _process(delta: float) -> void:
	if _drips == null or not _drips.emitting:
		return
	_until_check -= delta
	if _until_check > 0.0:
		return
	_until_check = CHECK_INTERVAL_S
	var focus: Variant = _focus_position()
	if focus is Vector3:
		var p: Vector3 = focus as Vector3
		_drips.global_position = Vector3(p.x, DRIP_CEILING_Y, p.z)


func _focus_position() -> Variant:
	if is_instance_valid(target) and target.is_inside_tree():
		return target.global_position
	var vp: Viewport = get_viewport()
	if vp == null:
		return null
	return FrostWind.focus_of(vp.get_camera_3d())
