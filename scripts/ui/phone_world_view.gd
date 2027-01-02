class_name PhoneWorldView
extends SubViewportContainer
## Draw under the phone, keeping the follow target centred beside it.

@onready var _viewport: SubViewport = $WorldViewport
@onready var _phone: Control = get_node_or_null("../HUDLayer/FieldPhoneHUD") as Control
var _camera: Camera3D


func _ready() -> void:
	_fit_text_size()
	get_viewport().size_changed.connect(_fit_text_size)
	resized.connect(_fit_text_size)
	_update_camera()


## The view as it stands on the screen, in the same units as the panels beside it.
func shown_size() -> Vector2:
	return size * scale


## A larger text size leaves fewer units on the screen, and a stretched picture would be drawn
## with that many fewer pixels. So the picture keeps its pixels and is scaled down onto the
## screen, while the world's viewport still counts in the screen's units: a place in the world
## and the mouse land where they did.
func _fit_text_size() -> void:
	var larger: float = get_window().content_scale_factor
	if is_equal_approx(larger, 1.0):
		if not stretch:
			_viewport.size_2d_override_stretch = false
			_viewport.size_2d_override = Vector2i.ZERO
			scale = Vector2.ONE
			anchor_right = 1.0
			anchor_bottom = 1.0
			stretch = true
		return
	stretch = false
	scale = Vector2.ONE / larger
	anchor_right = larger
	anchor_bottom = larger
	_viewport.size = Vector2i(size.round())
	_viewport.size_2d_override = Vector2i(shown_size().round())
	_viewport.size_2d_override_stretch = true


func clear_rect() -> Rect2:
	var shown: Vector2 = shown_size()
	var width: float = shown.x
	if is_instance_valid(_phone) and _phone.is_visible_in_tree():
		var edge: float = _phone.global_position.x - global_position.x
		if _phone is FieldPhoneHUD and _phone.put_away:
			return Rect2(Vector2.ZERO, shown)
		# On a large window the offset is only the phone sliding in. On a small one it is the place
		# where PhoneZoom stood the enlarged phone, which is the edge to keep clear of.
		if _phone is FieldPhoneHUD and not PhoneZoom.is_small():
			edge -= _phone.offset_left
		# A phone that has not been laid out yet sits at 0; keep the full view until it does.
		if edge > 0.0:
			width = minf(edge, width)
	return Rect2(0.0, 0.0, width, shown.y)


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
	var shift: float = height_m * (shown_size().x - clear_rect().size.x) * 0.5 / shown_size().y
	if current.h_offset != shift:
		current.h_offset = shift
