class_name MineAmbience
extends Node3D
## Purely cosmetic, local-only depth atmosphere for the Abandoned Colony Mine
## (slice 175): dims the rover's headlights slightly at deeper levels and adds
## low-count floating dust motes in the beam. Never saved or synced.

## Normalized ambience strength by depth (0 = hub, 1..6 = depths) [PLACEHOLDER].
const STRENGTH_BY_DEPTH: Array[float] = [0.0, 0.15, 0.30, 0.48, 0.66, 0.84, 1.0]
## Cosmetic headlight energy multiplier by depth (0 = hub, 1..6 = depths) [PLACEHOLDER].
const LAMP_DIM_BY_DEPTH: Array[float] = [1.0, 0.96, 0.90, 0.84, 0.78, 0.72, 0.66]
## Minimum headlight multiplier so deeper levels stay readable [PLACEHOLDER].
const LAMP_DIM_FLOOR: float = 0.60
## Extra headlight multiplier while inside an uncleared bad-air pocket [PLACEHOLDER].
const BAD_AIR_LAMP_MULT: float = 0.5
## Dust mote particle counts by depth, kept low for low-end PCs [PLACEHOLDER].
const DUST_COUNT_BY_DEPTH: Array[int] = [0, 6, 10, 14, 18, 22, 26]
const MAX_DUST_COUNT: int = 26

## Dust particle look and placement ahead of the headlights [PLACEHOLDER].
const DUST_MOTE_SIZE_M: float = 0.05
const DUST_BOX_EXTENTS := Vector3(3.5, 0.9, 4.5)
const DUST_AHEAD_OFFSET := Vector3(0.0, 0.1, -4.5)
const DUST_LIFETIME_S: float = 3.5

const DIM_OWNER_META: StringName = &"mine_ambience_dim_owner"

var _depth: int = 0
var _in_bad_air: bool = false
var _headlights: RoverLights
var _dust: CPUParticles3D
var _reduced_effects: bool = false


## Pure ambience strength in [0.0, 1.0] for `depth` (0 = hub).
static func strength_at_depth(depth: int) -> float:
	if depth <= 0:
		return 0.0
	var idx: int = mini(depth, STRENGTH_BY_DEPTH.size() - 1)
	return STRENGTH_BY_DEPTH[idx]


## Cosmetic headlight energy multiplier for `depth`, never below LAMP_DIM_FLOOR.
static func lamp_dim_multiplier(depth: int) -> float:
	if depth <= 0:
		return 1.0
	var idx: int = mini(depth, LAMP_DIM_BY_DEPTH.size() - 1)
	return maxf(LAMP_DIM_FLOOR, LAMP_DIM_BY_DEPTH[idx])


## Combined headlight energy multiplier for `depth` and `in_bad_air`: depth dim
## respects LAMP_DIM_FLOOR first, then bad-air dim multiplies on top.
static func combined_lamp_multiplier(depth: int, in_bad_air: bool = false) -> float:
	var base: float = lamp_dim_multiplier(depth)
	return base * BAD_AIR_LAMP_MULT if in_bad_air else base


## Dust mote particle count for `depth`; 0 at the hub or when reduced-effects is on.
static func dust_count(depth: int, reduced_effects: bool = false) -> int:
	if reduced_effects or depth <= 0:
		return 0
	var idx: int = mini(depth, DUST_COUNT_BY_DEPTH.size() - 1)
	return clampi(DUST_COUNT_BY_DEPTH[idx], 0, MAX_DUST_COUNT)


func _enter_tree() -> void:
	var bus: Object = GameSettings.bus()
	if not bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.connect(&"reduced_effects_changed", set_reduced_effects)
	# A toggle made while detached was missed (disconnected), so re-read it.
	_reduced_effects = GameSettings.reduced_effects()
	_apply_lamp_dim()
	_sync_state()


func _ready() -> void:
	_ensure_dust()
	_sync_state()


## Applies depth ambience to `headlights` and configures the local dust emitter.
## Swapping headlights restores the multiplier on the previous ones. Reduced
## effects always comes from GameSettings (the only source; read on every tree entry).
func apply(depth: int, headlights: RoverLights = null) -> void:
	if headlights != _headlights:
		_restore_headlights()
	_depth = depth
	_headlights = headlights
	_reduced_effects = GameSettings.reduced_effects()
	_ensure_dust()
	_apply_lamp_dim()
	_sync_state()


func set_bad_air(in_pocket: bool) -> void:
	if in_pocket == _in_bad_air:
		return
	_in_bad_air = in_pocket
	# Only an attached ambience that owns (or nobody owns) the lights may write them;
	# a detached or superseded zone must not re-dim or steal the lights.
	if not is_inside_tree() or _headlights == null or not is_instance_valid(_headlights):
		return
	var owner_node: Variant = _headlights.get_meta(DIM_OWNER_META, null)
	if owner_node == null or owner_node == self:
		# Claims ownership too, so the write is restored when this zone exits.
		_apply_lamp_dim()


func _apply_lamp_dim() -> void:
	if _headlights != null and is_instance_valid(_headlights):
		_headlights.set_meta(DIM_OWNER_META, self)
		_headlights.depth_dim_multiplier = combined_lamp_multiplier(_depth, _in_bad_air)


func set_reduced_effects(enabled: bool) -> void:
	_reduced_effects = enabled
	_sync_state()


func _exit_tree() -> void:
	var bus: Object = GameSettings.bus()
	if bus.is_connected(&"reduced_effects_changed", set_reduced_effects):
		bus.disconnect(&"reduced_effects_changed", set_reduced_effects)
	_restore_headlights()
	if _dust != null:
		_dust.emitting = false


## Only the ambience that last dimmed the lights may restore them, so an old zone
## leaving the tree after a new zone's apply() does not wipe the new dim.
func _restore_headlights() -> void:
	if _headlights != null and is_instance_valid(_headlights) and _headlights.get_meta(DIM_OWNER_META, null) == self:
		_headlights.remove_meta(DIM_OWNER_META)
		_headlights.depth_dim_multiplier = 1.0


func _process(_delta: float) -> void:
	_sync_state()


func _sync_state() -> void:
	if _dust == null:
		return
	var count: int = dust_count(_depth, _reduced_effects)
	if count <= 0:
		_dust.emitting = false
		return
	# Writing `amount` restarts the particle system, so only write it on change.
	if _dust.amount != count:
		_dust.amount = count
	# No (valid) headlights, nothing to light the motes: do not emit at the origin.
	if _headlights == null or not is_instance_valid(_headlights):
		_headlights = null
		_dust.emitting = false
		return
	if _headlights.is_inside_tree() and _headlights.is_visible_in_tree():
		_dust.global_position = _headlights.to_global(DUST_AHEAD_OFFSET)
		_dust.global_rotation = Vector3(0.0, _headlights.global_rotation.y, 0.0)
		_dust.emitting = true
	else:
		_dust.emitting = false


func _ensure_dust() -> void:
	if _dust != null:
		return
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true

	var mote := QuadMesh.new()
	mote.size = Vector2(DUST_MOTE_SIZE_M, DUST_MOTE_SIZE_M)
	mote.material = material

	var fade := Gradient.new()
	fade.set_color(0, Color(0.95, 0.82, 0.64, 0.0))
	fade.set_color(1, Color(0.95, 0.82, 0.64, 0.0))
	fade.add_point(0.25, Color(0.95, 0.82, 0.64, 0.35))
	fade.add_point(0.75, Color(0.95, 0.82, 0.64, 0.25))

	_dust = CPUParticles3D.new()
	_dust.name = "DustMotes"
	_dust.emitting = false
	_dust.amount = 1
	_dust.lifetime = DUST_LIFETIME_S
	_dust.mesh = mote
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = DUST_BOX_EXTENTS
	_dust.direction = Vector3(0.0, 1.0, 0.0)
	_dust.spread = 180.0
	_dust.gravity = Vector3(0.0, -0.02, 0.0)
	_dust.initial_velocity_min = 0.04
	_dust.initial_velocity_max = 0.14
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.3
	_dust.color_ramp = fade
	_dust.local_coords = false
	add_child(_dust)
