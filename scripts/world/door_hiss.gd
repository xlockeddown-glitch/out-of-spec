class_name DoorHiss
extends Node3D
## The dome door's leak, seen and heard (slice 405): puffs at the seal from Bram asking
## until the grease goes on, clear wax or cloudy. It is a hint and never the answer.
## Sizes, colours and timings are [PLACEHOLDER].

const SEAL_AT := Vector3(0.9, 1.2, 1.1) * LabDome.SCALE
const LOOP: AudioStream = preload("res://assets/sounds/door_hiss.wav")
const LOUD_DB: float = -14.0
const NEAR_M: float = 3.0
const FAR_M: float = 14.0

var _puffs := CPUParticles3D.new()
var _audio := AudioStreamPlayer.new()


## A child of the door, so it follows the door's place and turn.
static func build() -> DoorHiss:
	var hiss: DoorHiss = DoorHiss.new()
	hiss.name = "DoorHiss"
	hiss.position = SEAL_AT
	return hiss


func _ready() -> void:
	_puffs.name = "Puffs"
	_puffs.amount = 8
	_puffs.lifetime = 1.4
	_puffs.direction = Vector3(0.3, 0.3, 1)
	_puffs.spread = 14.0
	_puffs.gravity = Vector3.ZERO
	_puffs.initial_velocity_min = 0.5
	_puffs.initial_velocity_max = 0.9
	_puffs.scale_amount_min = 0.6
	_puffs.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	_puffs.color_ramp = fade
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.22
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = material
	_puffs.mesh = mesh
	_puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_puffs)
	# The farm's camera hangs far above its own viewport, so the player's distance sets the volume.
	_audio.name = "Hiss"
	_audio.stream = LOOP
	_audio.volume_linear = 0.0
	add_child(_audio)
	GameState.door_changed.connect(refresh)
	GameState.marmalade_changed.connect(refresh)
	GameSettings.bus().reduced_effects_changed.connect(refresh.unbind(1))
	refresh()


func refresh() -> void:
	var on: bool = DoorGrease.hisses(GameState)
	visible = on
	_puffs.emitting = on and not GameSettings.reduced_effects()
	set_process(on)
	if on and not _audio.playing:
		_audio.play()
	elif not on:
		_audio.stop()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var walker: Node3D = camera.get("target") as Node3D if camera != null else null
	var away: float = global_position.distance_to(walker.global_position) if walker != null and walker.is_inside_tree() else FAR_M
	_audio.volume_linear = db_to_linear(LOUD_DB) * loudness(away)


func is_heard() -> bool:
	return _audio.playing and _audio.volume_linear > 0.0


## 1 beside the door, 0 out of earshot.
static func loudness(away_m: float) -> float:
	return pow(clampf(inverse_lerp(FAR_M, NEAR_M, away_m), 0.0, 1.0), 2.0)
