class_name ZoomLabel
extends Label3D


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		scale = Vector3.ONE
	else:
		scale = Vector3.ONE * LabelZoom.factor(global_position.distance_to(camera.global_position))
