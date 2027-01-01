class_name RiverLeaper
extends Node3D
## Slice 388: now and then a small fish leaps from the West River near the camera. Only
## drawn, each PC its own, and it says nothing of what bites there.
## Every number here is a [PLACEHOLDER].

const MODEL: String = "river_leaper"
const WAIT_S := Vector2(4.0, 10.0)
const LEAP_S: float = 0.95
const LEAP_M := Vector2(1.1, 0.55)
## Only leaps this near what the camera looks at are seen.
const NEAR_CAMERA_M: float = 32.0
const DROP := Color("#cfe6e0")

var _fish: MeshInstance3D
var _splash: CPUParticles3D
var _wait_s: float = WAIT_S.x
var _leap_s: float = -1.0
var _from := Vector3.ZERO
var _way := Vector3.RIGHT


## Where a fish may leap: the middle of the river, off the ford and the bridge.
static func spots() -> PackedVector3Array:
	var out := PackedVector3Array()
	var line: Array[Vector3] = WestRiver.line_points()
	for i: int in line.size() - 1:
		var at := Vector2(line[i].x, line[i].y)
		if Terrain.is_deep(at) and not WestRiver.on_bridge(at, 2.0) and not Footbridge.is_over(at, 2.0):
			out.append(Vector3(at.x, WestRiver.level_m(at), at.y))
	return out


func _ready() -> void:
	_fish = MeshInstance3D.new()
	_fish.mesh = RiverLook.mesh_of(MODEL)
	_fish.scale = Vector3.ONE * RiverLook.VOXEL_M
	_fish.visible = false
	add_child(_fish)
	_splash = CPUParticles3D.new()
	_splash.emitting = false
	_splash.one_shot = true
	_splash.explosiveness = 1.0
	_splash.amount = 9
	_splash.lifetime = 0.5
	_splash.direction = Vector3.UP
	_splash.spread = 35.0
	_splash.initial_velocity_min = 1.0
	_splash.initial_velocity_max = 2.0
	var drop := BoxMesh.new()
	drop.size = Vector3.ONE * 0.07
	var look := StandardMaterial3D.new()
	look.albedo_color = DROP
	look.roughness = 1.0
	drop.material = look
	_splash.mesh = drop
	add_child(_splash)
	GameSettings.bus().reduced_effects_changed.connect(_reduce)
	_reduce(GameSettings.reduced_effects())


## A fish caught in the air goes back under, not left hanging there.
func _reduce(enabled: bool) -> void:
	_splash.visible = not enabled
	if enabled:
		_fish.visible = false
		_leap_s = -1.0


func _process(delta: float) -> void:
	if GameSettings.reduced_effects() or GameClock.paused:
		return
	if _leap_s >= 0.0:
		_leap(delta)
		return
	_wait_s -= delta
	if _wait_s > 0.0:
		return
	_wait_s = randf_range(WAIT_S.x, WAIT_S.y)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or _fish.mesh == null:
		return
	# What the camera looks at on the ground.
	var ahead: Vector3 = -camera.global_basis.z
	var eye: Vector3 = camera.global_position
	var seen: Vector3 = eye + ahead * (eye.y / -ahead.y) if ahead.y < -0.1 else eye
	var near: Array[Vector3] = []
	for spot: Vector3 in spots():
		if spot.distance_to(seen) < NEAR_CAMERA_M:
			near.append(spot)
	if near.is_empty():
		return
	_from = near.pick_random()
	_way = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	_leap_s = 0.0
	_drops(_from)


func _leap(delta: float) -> void:
	_leap_s += delta
	var t: float = _leap_s / LEAP_S
	_fish.visible = t < 1.0
	if t >= 1.0:
		_leap_s = -1.0
		_drops(_from + _way * LEAP_M.x)
		return
	_fish.position = _from + _way * (LEAP_M.x * t) + Vector3.UP * (LEAP_M.y * 4.0 * t * (1.0 - t) - 0.25)
	var nose: Vector3 = (_way * LEAP_M.x + Vector3.UP * (LEAP_M.y * 4.0 * (1.0 - 2.0 * t))).normalized()
	var side: Vector3 = _way.cross(Vector3.UP)
	_fish.basis = Basis(nose, side.cross(nose), side).scaled(Vector3.ONE * RiverLook.VOXEL_M)


func _drops(at: Vector3) -> void:
	_splash.position = at
	_splash.restart()
