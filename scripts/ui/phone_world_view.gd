class_name PhoneWorldView
extends SubViewportContainer
## Draw under the phone, keeping the follow target centred beside it.

@onready var _viewport: SubViewport = $WorldViewport
@onready var _phone: Control = get_node_or_null("../HUDLayer/FieldPhoneHUD") as Control
var _camera: Camera3D


func _ready() -> void:
	_update_camera()


func clear_rect() -> Rect2:
	var width: float = size.x
	if is_instance_valid(_phone) and _phone.is_visible_in_tree():
		var edge: float = _phone.global_position.x - global_position.x
		# A phone that has not been laid out yet sits at 0; keep the full view until it does.
		if edge > 0.0:
			width = minf(edge, width)
	return Rect2(0.0, 0.0, width, size.y)


func _process(_delta: float) -> void:
	_update_camera()


func _update_camera() -> void:
	var current: Camera3D = _viewport.get_camera_3d()
	if current != _camera:
		if is_instance_valid(_camera):
			_camera.h_offset = 0.0
		_camera = current
	if current == null or size.y <= 0.0:
		return
	var height_m: float = current.size
	if current.projection == Camera3D.PROJECTION_PERSPECTIVE:
		var depth: float = (current as IsoCamera).distance_m if current is IsoCamera else current.near
		height_m = 2.0 * depth * tan(deg_to_rad(current.fov) * 0.5)
	var shift: float = height_m * (size.x - clear_rect().size.x) * 0.5 / size.y
	if current.h_offset != shift:
		current.h_offset = shift
