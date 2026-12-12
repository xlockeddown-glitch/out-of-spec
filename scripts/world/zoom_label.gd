class_name ZoomLabel
extends Label3D

var _base_scale: Vector3 = Vector3.ONE


func _ready() -> void:
	_base_scale = scale


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		scale = _base_scale
	else:
		scale = _base_scale * LabelZoom.factor_for(camera, global_position)
