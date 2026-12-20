class_name FrostWind
extends Node3D
## Camera-local dressing for open Frost Flats ground.

# [PLACEHOLDER] Drift budget and wind tuning.
const DRIFT_COUNT: int = 24
## Most particles fit_wind may use, as a multiple of the base count.
const MAX_FIT_GAIN: int = 4
const CHECK_INTERVAL_S: float = 0.25
const WIND_DIRECTION := Vector3(0.707107, 0.0, 0.707107)
const DRIFT_HEIGHT_M: float = 1.25
## Half size of the drift box at DRIFT_COUNT; the box grows with the view at the same density.
const DRIFT_BOX_HALF_M: float = 12.0

var _drift: CPUParticles3D
var _until_check: float = 0.0


static func wind_on(focus: Vector2) -> bool:
	return BiomeData.biome_at(focus) == &"frost_flats" and BiomeData.density_grade_at(focus) == 1


## Follow the rover when available, otherwise project the centre of the view onto y = 0.
static func focus_of(camera: Camera3D) -> Variant:
	if camera == null or not camera.is_inside_tree():
		return null
	if camera is IsoCamera and is_instance_valid(camera.target) and camera.target.is_inside_tree():
		return camera.target.global_position
	var viewport: Viewport = camera.get_viewport()
	var view := viewport.get_parent() as PhoneWorldView
	var centre: Vector2 = view.clear_rect().get_center() if view else viewport.get_visible_rect().get_center()
	var origin: Vector3 = camera.project_ray_origin(centre)
	var direction: Vector3 = camera.project_ray_normal(centre)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)


## Align the box with the screen and keep the same particles per square metre.
static func fit_wind(camera: Camera3D, particles: CPUParticles3D, wind: Vector3,
		half_m: float, count: int) -> void:
	var viewport: Viewport = camera.get_viewport()
	if not viewport.get_parent() is PhoneWorldView or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return
	var pixels: Vector2 = viewport.get_visible_rect().size
	var pitch: float = absf(camera.global_basis.z.y)
	if pixels.y <= 1.0 or pitch < 0.2:
		return
	var half_width: float = ceilf(camera.size * pixels.x * 0.5 / pixels.y) + 2.0
	var half_depth: float = ceilf(camera.size * 0.5 / pitch) + 2.0
	particles.global_rotation = Vector3(0.0, camera.global_rotation.y, 0.0)
	particles.global_position += camera.global_basis.x * camera.h_offset
	particles.direction = particles.global_basis.inverse() * wind
	particles.emission_box_extents = Vector3(half_width, particles.emission_box_extents.y, half_depth)
	var amount: int = mini(roundi(count * half_width * half_depth / (half_m * half_m)), count * MAX_FIT_GAIN)
	# Changing the amount restarts the emitter, so small view changes keep the old one.
	if absf(particles.amount - amount) > amount * 0.15:
		particles.amount = amount


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	var chip := QuadMesh.new()
	chip.size = Vector2(0.14, 0.045)
	chip.material = material
	var fade := Gradient.new()
	fade.set_color(0, Color(0.83, 0.93, 1.0, 0.0))
	fade.set_color(1, Color(0.87, 0.78, 0.64, 0.0))
	fade.add_point(0.18, Color(0.88, 0.96, 1.0, 0.65))
	fade.add_point(0.60, Color(0.87, 0.78, 0.64, 0.43))

	_drift = CPUParticles3D.new()
	_drift.name = "Drift"
	_drift.emitting = false
	_drift.amount = DRIFT_COUNT
	_drift.lifetime = 3.0
	_drift.mesh = chip
	_drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drift.emission_box_extents = Vector3(DRIFT_BOX_HALF_M, 0.75, DRIFT_BOX_HALF_M)
	_drift.direction = WIND_DIRECTION
	_drift.spread = 4.0
	_drift.gravity = Vector3(0.0, -0.12, 0.0)
	_drift.initial_velocity_min = 3.0
	_drift.initial_velocity_max = 5.0
	_drift.scale_amount_min = 0.65
	_drift.scale_amount_max = 1.35
	_drift.color_ramp = fade
	_drift.local_coords = false
	add_child(_drift)


func _process(delta: float) -> void:
	_until_check -= delta
	if _until_check > 0.0:
		return
	_until_check = CHECK_INTERVAL_S
	var camera: Camera3D = get_viewport().get_camera_3d()
	var focus: Variant = focus_of(camera)
	if focus == null:
		_drift.emitting = false
		return
	var at := Vector2(focus.x, focus.z)
	var active: bool = wind_on(at)
	if active:
		var ground_y: float = Terrain.height(at, GameState.dug)
		_drift.global_position = Vector3(at.x, ground_y + DRIFT_HEIGHT_M, at.y)
		fit_wind(camera, _drift, WIND_DIRECTION, DRIFT_BOX_HALF_M, DRIFT_COUNT)
	_drift.emitting = active
