class_name IsoCamera
extends Camera3D
## Fixed-angle follow camera. Default is true isometric
## (pitch = -atan(1/sqrt(2)) = -35.264 deg, yaw = 45 deg), orthographic.

@export var target: Node3D
@export var pitch_deg: float = -35.264
@export var yaw_deg: float = 45.0
@export var distance_m: float = 40.0
@export var use_orthographic: bool = true
## Orthographic view height in metres on a 16:9 screen or a wider one. A taller one sees more, so
## that it sees as much to the sides (GameSettings.taller).
@export var ortho_size_m: float = 22.0
## Higher = snappier follow. 0 = no smoothing.
@export var follow_smoothing: float = 6.0
## Rocks and the dome dither away where they hide the target (OccluderFade); display only, this camera only.
@export var fade_occluders: bool = true

var fade_strength: float = 0.0
var _taller: float = 1.0


func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL if use_orthographic else PROJECTION_PERSPECTIVE
	show_height(ortho_size_m)
	get_tree().root.size_changed.connect(_on_resized)
	rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	if target:
		global_position = _desired_position()
	CuteLook.install(self)


## Sees `height_m` from top to bottom, on a 16:9 screen.
func show_height(height_m: float) -> void:
	ortho_size_m = height_m
	_taller = GameSettings.taller()
	size = ortho_size_m * _taller


func _on_resized() -> void:
	if not is_equal_approx(_taller, GameSettings.taller()):
		show_height(ortho_size_m)


func _process(delta: float) -> void:
	if fade_occluders:
		update_fade(delta)
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var desired: Vector3 = _desired_position()
	if follow_smoothing <= 0.0:
		global_position = desired
	else:
		global_position = global_position.lerp(desired, 1.0 - exp(-follow_smoothing * delta))


func _desired_position() -> Vector3:
	# Camera looks down its -Z, so back off along +Z.
	return target.global_position + global_transform.basis.z * distance_m


## Feeds the cut-out shaders this frame's target; a lost target eases the cut out rather than snapping.
func update_fade(delta: float) -> void:
	var live: bool = is_instance_valid(target) and target.is_inside_tree()
	fade_strength = OccluderFade.step_strength(fade_strength, live, delta)
	var at: Vector3 = target.global_position if live else OccluderFade.last_target - Vector3.UP * OccluderFade.LIFT_M
	OccluderFade.update(at, global_transform.basis.z, fade_strength)
