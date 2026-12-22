class_name ComicLook
extends MeshInstance3D
## The inked comic look for one camera on this screen: a full-screen quad that stands in for the
## cute pass, and a copy of the scene's Environment that only this camera uses. Nothing here is
## saved or sent: each player's own "Brochure Style" setting picks the level.
##   ComicLook.enter(camera, scope) when a comic place is built, ComicLook.leave(camera) on the way out.

enum Level { OFF, LIGHT, FULL }

const NAMES: Array[String] = ["Off", "Light", "Full"]
const NODE_NAME := "ComicPost"
## False until a comic place can be reached; set it to true in the slice that adds the first one.
const PLACES_IN_BUILD: bool = false
const POST: Shader = preload("res://assets/shaders/comic_post.gdshader")
const SKY: Shader = preload("res://assets/shaders/comic_sky.gdshader")
const AMBIENT := Color("#B9A6E0")
const AMBIENT_ENERGY: float = 0.42
## No soft edge: the engine's is grainy, and the bands would turn the grain into sparkle.
const SHADOW_BLUR: float = 0.0
## A hard shadow edge specks the ground and round corners with their own shadow. More normal bias
## clears the ground; round corners need shadows cast by the far side of things (see _turn).
const SHADOW_NORMAL_BIAS: float = 5.0
const HATCH: float = 0.38
const HALFTONE: float = 0.03
const ENTER_S: float = 0.8
const LEAVE_S: float = 0.4

var _camera: Camera3D
var _ink := ShaderMaterial.new()
var _amount: float = 1.0
var _ramp: Tween
var _comic_environment: Environment
var _sun: DirectionalLight3D
## What was there before, put back when the look is off.
var _environment_before: Environment
var _sun_blur_before: float = 1.0
var _sun_reversed_before: bool = false
var _sun_normal_bias_before: float = 2.0
var _offset_before := Vector2.ZERO
var _on: bool = false


## What to draw: the player's pick, held at Light while effects are reduced.
static func level() -> Level:
	var picked: int = GameSettings.comic_look()
	return (mini(picked, Level.LIGHT) if GameSettings.reduced_effects() else picked) as Level


static func on_camera(camera: Camera3D) -> ComicLook:
	return camera.get_node_or_null(NODE_NAME) as ComicLook


## Starts the look on `camera`, for the scene under `scope`. A second call gives the same one back.
## Call it once the camera is in the tree, so the cute pass is already there to hide.
static func enter(camera: Camera3D, scope: Node, ramp_s: float = ENTER_S) -> ComicLook:
	var look: ComicLook = on_camera(camera)
	if look == null:
		look = ComicLook.new()
		look._set_up(camera, scope)
		camera.add_child(look)
		look._amount = 0.0
	look.set_amount(1.0, ramp_s)
	return look


## Ends it and puts everything back, at once or after fading out.
static func leave(camera: Camera3D, ramp_s: float = 0.0) -> void:
	var look: ComicLook = on_camera(camera)
	if look == null:
		return
	look.set_amount(0.0, ramp_s)
	if look._ramp != null:
		look._ramp.tween_callback(look._remove)
	else:
		look._remove()


## How much of the look shows, 0 to 1. At 0 the place looks as it does with the setting off.
## Only Full fades; Light and Off change at once.
func set_amount(to: float, ramp_s: float = 0.0) -> void:
	if _ramp != null:
		_ramp.kill()
		_ramp = null
	to = clampf(to, 0.0, 1.0)
	if ramp_s <= 0.0 or level() != Level.FULL or not is_inside_tree():
		_show_amount(to)
		return
	_ramp = create_tween()
	_ramp.tween_method(_show_amount, _amount, to, ramp_s)


func _set_up(camera: Camera3D, scope: Node) -> void:
	name = NODE_NAME
	visible = false
	_camera = camera
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	mesh = quad
	_ink.shader = POST
	_ink.render_priority = -127
	material_override = _ink
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# After the camera has moved for this frame.
	process_priority = 100
	var suns: Array[Node] = scope.find_children("*", "DirectionalLight3D", true, false)
	if not suns.is_empty():
		_sun = suns[0] as DirectionalLight3D
	var worlds: Array[Node] = scope.find_children("*", "WorldEnvironment", true, false)
	var from: Environment = null
	if not worlds.is_empty():
		from = (worlds[0] as WorldEnvironment).environment
	_comic_environment = comic_environment(from)
	GameSettings.bus().comic_look_changed.connect(_on_setting.unbind(1))
	GameSettings.bus().reduced_effects_changed.connect(_on_setting.unbind(1))


## A changed copy; `from` itself is left alone.
static func comic_environment(from: Environment) -> Environment:
	var made: Environment = Environment.new() if from == null else from.duplicate() as Environment
	made.ssao_enabled = false
	made.glow_enabled = false
	made.fog_enabled = false
	made.volumetric_fog_enabled = false
	made.adjustment_enabled = false
	made.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	made.tonemap_exposure = 1.0
	made.background_energy_multiplier = 1.0
	made.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	made.ambient_light_color = AMBIENT
	made.ambient_light_energy = AMBIENT_ENERGY
	made.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var paint := ShaderMaterial.new()
	paint.shader = SKY
	made.sky = Sky.new()
	made.sky.sky_material = paint
	made.background_mode = Environment.BG_SKY
	return made


func _show_amount(to: float) -> void:
	_amount = to
	_apply()


func _on_setting() -> void:
	if _ramp != null and level() != Level.FULL:
		# Nothing fades off Full: finish now what was fading.
		_ramp.custom_step(1000.0)
	_apply()


func _apply() -> void:
	var now: Level = level()
	_turn(now != Level.OFF and _amount > 0.0)
	if not _on:
		return
	_ink.set_shader_parameter(&"amount", _amount)
	# Light never gets the hatch or the dots: their settings are taken off, not set to 0.
	var full: bool = now == Level.FULL
	_ink.set_shader_parameter(&"depth_pairs", 4 if full else 2)
	_ink.set_shader_parameter(&"hatch", HATCH if full else null)
	_ink.set_shader_parameter(&"halftone", HALFTONE if full else null)


## Swaps the comic pass for the cute one, or back. Never both.
func _turn(on: bool) -> void:
	visible = on
	if on == _on:
		return
	_on = on
	if is_instance_valid(_camera):
		var cute := _camera.get_node_or_null(^"CutePost") as Node3D
		if cute != null:
			cute.visible = not on
		if on:
			_environment_before = _camera.environment
			_offset_before = Vector2(_camera.h_offset, _camera.v_offset)
			_camera.environment = _comic_environment
		else:
			_camera.environment = _environment_before
			_camera.h_offset = _offset_before.x
			_camera.v_offset = _offset_before.y
	if is_instance_valid(_sun):
		if on:
			_sun_blur_before = _sun.shadow_blur
			_sun_reversed_before = _sun.shadow_reverse_cull_face
			_sun_normal_bias_before = _sun.shadow_normal_bias
		_sun.shadow_blur = SHADOW_BLUR if on else _sun_blur_before
		_sun.shadow_reverse_cull_face = on or _sun_reversed_before
		_sun.shadow_normal_bias = SHADOW_NORMAL_BIAS if on else _sun_normal_bias_before


## Whatever takes this node out of the tree, a shared sun or environment is put back.
func _exit_tree() -> void:
	_turn(false)


func _remove() -> void:
	_turn(false)
	_camera.remove_child(self)
	queue_free()


## Thin dark lines crawl if the picture moves by part of a pixel. So the view is nudged, by half
## a pixel at most, to where the world lands on whole pixels. The camera itself does not move.
func _process(_delta: float) -> void:
	if not _on or _camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		return
	var nudge: Vector2 = pixel_nudge(_camera, get_viewport().get_texture().get_size())
	_camera.h_offset = _offset_before.x + nudge.x
	_camera.v_offset = _offset_before.y + nudge.y


## How far right and up, in metres, to the nearest whole pixel of the world.
static func pixel_nudge(camera: Camera3D, view_px: Vector2) -> Vector2:
	var across_px: float = view_px.y if camera.keep_aspect == Camera3D.KEEP_HEIGHT else view_px.x
	if across_px <= 0.0:
		return Vector2.ZERO
	var pixel_m: float = camera.size / across_px
	var axes: Basis = camera.global_basis.orthonormalized()
	var at := Vector2(camera.global_position.dot(axes.x), camera.global_position.dot(axes.y))
	return at.snapped(Vector2.ONE * pixel_m) - at
