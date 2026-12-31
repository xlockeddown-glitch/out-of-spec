class_name GemCaseView
extends Control
## A single stone turning about its center. Draw the velvet behind the transparent
## viewport so the picture can stand still without rendering the model again.

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const BRASS := ScopeTheme.GOLD

static var velvet := ScopeTheme.CARD_OK.lerp(ScopeTheme.GLASS_DEEP, 0.3)
static var deep := ScopeTheme.CARD_OK.lerp(ScopeTheme.GLASS_DEEP, 0.65)

var viewport := SubViewport.new()
var pivot := Node3D.new()
var _image := TextureRect.new()
var _gem := ""
var _occupied := false
var _manual := false
var _drag := -1
var _time := 0.0
var stick := Vector2.ZERO


func _ready() -> void:
	set_meta(&"station_key", "view")
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(470, 250)
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_force_pass_scroll_events = false
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	viewport.size = Vector2i(416, 416)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	# Tilt about the screen, whichever way the stone has turned.
	pivot.rotation_order = EULER_ORDER_XYZ
	viewport.add_child(pivot)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.24
	camera.position.z = 2.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.75
	viewport.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, -35, 0)
	key.light_energy = 1.25
	viewport.add_child(key)
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_image)
	_image.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func display(id: String, occupied: bool) -> void:
	if id == _gem and occupied == _occupied:
		return
	_gem = id
	_occupied = occupied
	focus_mode = Control.FOCUS_ALL if occupied else Control.FOCUS_NONE
	_manual = false
	_time = 0.0
	_drag = -1
	pivot.rotation = Vector3.ZERO
	for child: Node in pivot.get_children():
		child.free()
	if occupied:
		var model := (load(GemCase.MODEL % id) as PackedScene).instantiate() as Node3D
		var mesh := model.find_child("body", true, false) as MeshInstance3D
		var box := mesh.transform * mesh.get_aabb()
		model.scale = Vector3.ONE / box.size[box.size.max_axis_index()]
		model.position = -(model.basis * box.get_center())
		pivot.add_child(model)
		_image.texture = viewport.get_texture()
		_image.modulate = Color.WHITE
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_image.texture = load(Gems.CUT_PICTURE % id) as Texture2D
		_image.modulate = Color(ScopeTheme.GLASS_DEEP.darkened(0.8), 0.52)
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(ScopeTheme.box(deep, NotebookPaper.CLOTH_DARK, 4, 22, 0), rect)
	draw_style_box(ScopeTheme.box(velvet, Color.WHITE if has_focus() else BRASS, 4 if has_focus() else 2, 18, 0), rect.grow(-8))
	var center := size * 0.5
	for i: int in 26:
		draw_circle(center, size.y * (0.48 - i * 0.016), Color(ScopeTheme.TEAL, 0.018), true, -1, true)
	for x: float in [32.0, size.x - 32.0]:
		for y: float in [32.0, size.y - 32.0]:
			Art.star(self, Vector2(x, y), 12, BRASS)
	draw_set_transform(Vector2(center.x, size.y * 0.916), 0, Vector2(1, 0.12))
	for i: int in 12:
		draw_circle(Vector2.ZERO, size.y * (0.26 - i * 0.015), Color(ScopeTheme.GLASS_DEEP.darkened(0.8), 0.045), true, -1, true)


func turn(by: Vector2) -> void:
	if not _occupied:
		return
	_manual = true
	pivot.rotation.y += by.x
	pivot.rotation.x = clampf(pivot.rotation.x + by.y, -PI / 2, PI / 2)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(delta: float) -> void:
	if not _occupied:
		return
	if stick.length() > GemScreen.STICK_REST:
		turn(stick * delta * 2.5)
	elif not _manual and not GameSettings.reduced_effects():
		# Sway instead of spinning, so the bright face stays in view.
		_time += delta
		pivot.rotation.y = sin(_time * 0.65) * 0.85
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _gui_input(event: InputEvent) -> void:
	if not _occupied:
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var finger: int = event.index if event is InputEventScreenTouch else -2
		if event.pressed and _drag == -1:
			_drag = finger
			_manual = true
			grab_focus()
		elif not event.pressed and finger == _drag:
			_drag = -1
	elif (event is InputEventScreenDrag and event.index == _drag) or (event is InputEventMouseMotion and _drag == -2):
		turn(event.relative * (TAU / size.x))
	else:
		return
	accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		stick = Vector2.ZERO
		_drag = -1
