class_name SmithView
extends Control
## The two workbenches use the same light, paper backdrop and camera frame.

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const EMBER := ScopeTheme.AMBER
const FRAME := Vector2i(900, 640)

var _camera := Camera3D.new()
var _front := Control.new()


func _frame(model: Node3D, height: float, eye: Vector3, target: Vector3) -> void:
	custom_minimum_size = Vector2(448, 292)
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	var scene := SubViewport.new()
	scene.size = FRAME
	scene.own_world_3d = true
	scene.transparent_bg = true
	scene.gui_disable_input = true
	scene.msaa_3d = Viewport.MSAA_2X
	add_child(scene)
	var picture := TextureRect.new()
	picture.texture = scene.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for part: Control in [picture, _front]:
		add_child(part)
		part.mouse_filter = MOUSE_FILTER_IGNORE
		part.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scene.add_child(model)
	scene.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = height
	_camera.position = eye
	_camera.look_at(target)
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = CuteLook.CREAM
	_camera.environment.ambient_light_energy = 0.68
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-46, -28, 0)
	scene.add_child(light)


func _draw() -> void:
	draw_style_box(ScopeTheme.box(NotebookPaper.CLOTH_DARK.darkened(0.47), NotebookPaper.CLOTH, 4, 28, 0), Rect2(Vector2.ZERO, size))
	var center := size * 0.5
	for i: int in range(12, 0, -1):
		draw_circle(center, size.y * i / 26.0, Color(EMBER, 0.055))
	for spot: Vector2 in [Vector2(0.12, 0.28), Vector2(0.84, 0.16), Vector2(0.91, 0.54), Vector2(0.21, 0.14)]:
		Art.star(self, size * spot, 7, CuteLook.CREAM)
	draw_set_transform(size * Vector2(0.5, 0.87), 0, Vector2(1, 0.13))
	draw_circle(Vector2.ZERO, size.x * 0.31, Color(ScopeTheme.GLASS_DEEP, 0.65))
