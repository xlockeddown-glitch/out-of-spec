class_name LongListStand
extends SubViewportContainer
## The stand in Kestrel's Long List: a small lit stage on which what is picked turns slowly.
## Every page of the list has its own.

## [PLACEHOLDER] size, px, and how fast it turns.
const VIEW_SIZE := Vector2i(480, 220)
const TURN_RAD_S: float = 0.5
const FIRST_TURN_RAD: float = 0.35

var _turntable: Node3D
var _camera: Camera3D
var _shown: Node3D


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(VIEW_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = VIEW_SIZE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = PaperTheme.BLUE.lerp(Color.WHITE, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ScopeTheme.ENAMEL_TOP
	env.ambient_light_energy = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sun.light_energy = 1.1
	view.add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = 32.0
	view.add_child(_camera)
	_turntable = Node3D.new()
	view.add_child(_turntable)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_turntable.rotation.y += TURN_RAD_S * delta


## Puts `model` (or nothing) on the stand and frees what was there. `wide_m` is its widest side and
## `tall_m` its height, as seen from a little above.
func put(model: Node3D, wide_m: float = 1.0, tall_m: float = 1.0) -> void:
	if _shown != null:
		_shown.free()
	_shown = model
	if model == null:
		return
	_turntable.add_child(model)
	_turntable.rotation.y = FIRST_TURN_RAD
	var across: float = maxf(wide_m * 0.62, tall_m * 1.55)
	var middle := Vector3(0.0, tall_m * 0.46, 0.0)
	var back: float = across / (2.0 * tan(deg_to_rad(_camera.fov) / 2.0)) + 1.0
	_camera.look_at_from_position(middle + Vector3(0.0, 0.38, 1.0).normalized() * back, middle, Vector3.UP)
