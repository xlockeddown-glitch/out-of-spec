class_name SmithForgeView
extends Control
## The moving parts use the same model and hinges as the forge in the room.

const Art := preload("res://scripts/ui/gem_instrument_art.gd")
const EMBER := ScopeTheme.AMBER
const STEEL := ScopeTheme.GLASS_LINE
const FRAME := Vector2i(900, 640)

var model := SmithForgeStand.MODEL.instantiate() as Node3D
var board: Node3D = model.find_child("Bellows", true, false)
var folds: Node3D = model.find_child("BellowsLeather", true, false)
var _needle: Node3D = model.find_child("Needle", true, false)
var _bar := MeshInstance3D.new()
var _steel := StandardMaterial3D.new()
var _camera := Camera3D.new()
var _front := Control.new()
var _phase := 0.0
var _puff := false
var _burst := 0.0


func _ready() -> void:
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
	_front.draw.connect(_draw_burst)
	scene.add_child(model)
	scene.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 18.5
	_camera.position = Vector3(-9, 21, 36)
	_camera.look_at(Vector3(0, 7, 0))
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = CuteLook.CREAM
	_camera.environment.ambient_light_energy = 0.68
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-46, -28, 0)
	scene.add_child(light)
	var billet := BoxMesh.new()
	billet.size = Vector3(7.6, 0.8, 1.2)
	_bar.mesh = billet
	_bar.material_override = _steel
	_steel.emission_enabled = true
	model.add_child(_bar)
	_bar.position = model.find_child("Coals", true, false).position + Vector3(0, 1.55, 1.8)


func _draw() -> void:
	draw_style_box(ScopeTheme.box(NotebookPaper.CLOTH_DARK.darkened(0.47), NotebookPaper.CLOTH, 4, 28, 0), Rect2(Vector2.ZERO, size))
	var center := size * 0.5
	for i: int in range(12, 0, -1):
		draw_circle(center, size.y * i / 26.0, Color(EMBER, 0.055))
	for spot: Vector2 in [Vector2(0.12, 0.28), Vector2(0.84, 0.16), Vector2(0.91, 0.54), Vector2(0.21, 0.14)]:
		Art.star(self, size * spot, 7, CuteLook.CREAM)
	draw_set_transform(size * Vector2(0.5, 0.87), 0, Vector2(1, 0.13))
	draw_circle(Vector2.ZERO, size.x * 0.31, Color(ScopeTheme.GLASS_DEEP, 0.65))


func show_reading(reading: int, maximum: int, working: bool) -> void:
	_bar.visible = working
	if not working and _burst > 0.0:
		_burst = 0.0
		_front.queue_redraw()
	_needle.rotation.z = lerpf(2.2, -2.2, float(reading) / maximum)
	var heat := clampf(float(reading) / float(Smithing.numbers().harden.full_to_c), 0.0, 1.0)
	var red := ScopeTheme.CARD_ALERT.lerp(ScopeTheme.RED, 0.45)
	_steel.albedo_color = STEEL.lerp(red, heat * 2.0) if heat < 0.5 else red.lerp(ScopeTheme.TERRA.lerp(EMBER, 0.38), heat * 2.0 - 1.0)
	_steel.emission = _steel.albedo_color * heat


func pump(delta: float, held: bool) -> void:
	if not held and is_equal_approx(_phase, roundf(_phase)):
		return
	var motion: Dictionary = SmithForgeStand.layout.bellows
	var speed: float = Smithing.numbers().work.pumps_per_s
	if GameSettings.reduced_effects():
		_phase = 0.0
	elif held:
		_phase = fposmod(_phase + delta * speed, 1.0)
	else:
		_phase = move_toward(_phase, roundf(_phase), delta * speed)
	var a := float(motion.stroke_radians) * (1.0 - cos(TAU * _phase)) / 2.0
	var h: float = motion.open_half_angle
	var b := h - a / 2.0
	board.rotation.z = a
	folds.rotation.z = float(motion.open_mid_angle) + a / 2.0
	folds.scale = Vector3(cos(b) / cos(h), sin(b) / sin(h), 1.0)


func burst(steam: bool) -> void:
	_puff = steam
	_burst = 0.0 if GameSettings.reduced_effects() else 1.0
	_front.queue_redraw()


func _process(delta: float) -> void:
	if _burst > 0.0:
		_burst = maxf(0.0, _burst - delta / float(Smithing.numbers().work.burst_s))
		_front.queue_redraw()


func _draw_burst() -> void:
	if _burst <= 0.0:
		return
	var picture := Vector2(FRAME)
	var offset := _camera.unproject_position(_bar.global_position) - picture / 2.0
	var origin := size / 2.0 + offset * minf(size.x / picture.x, size.y / picture.y)
	var t := 1.0 - _burst
	for i: int in 11:
		var ray := Vector2.UP.rotated((i - 5) * 0.28)
		if _puff:
			var at := origin + Vector2(ray.x * (20 + t * 40), -t * (65 + 12 * (i % 4)))
			_front.draw_circle(at, 8 + t * 19, Color(Color.WHITE, _burst * 0.6))
		else:
			var at := origin + ray * t * (90 + 18 * (i % 3)) + Vector2.DOWN * 44 * t * t
			Art.star(_front, at, 3 + 6 * _burst, Color(CuteLook.CREAM if i % 2 else EMBER, _burst))
