class_name RingLight
extends Node3D
## Evenkeel going over (slice 418): one bright dot that crosses the top of the view on some
## hours of the night, on farms where the ring stays up. The farm camera always looks down at
## the ground, so the real sky (the WorldEnvironment's, day_night.gd) is never on the screen.
## The dot is placed in front of the camera instead. With reduced effects it stands still, dim.
## It reads the shared state and the clock only, so a guest sees the same one. [PLACEHOLDER] looks.

const COLOR := Color("#fff4cf")
const ACROSS: float = 1.1  # Of the view's width: it comes in from outside and leaves again.
const UP: float = 0.38  # Of the view's height, above the middle.
const ARC: float = 0.05
const SIZE: float = 0.007  # Its radius, of the view's height.
const HALO: float = 3.0  # Times the dot.
const HALO_ALPHA: float = 0.22
const CALM_ALPHA: float = 0.55
const DEPTH_M: float = 1.0  # In front of the camera's near plane.

var _dot: MeshInstance3D
var _halo: MeshInstance3D


func _init() -> void:
	name = "RingLight"
	process_priority = 100  # After the camera has moved.
	top_level = true
	visible = false
	_dot = _ball(1.0, 1.0)
	_halo = _ball(HALO, HALO_ALPHA)


func _ball(radius: float, alpha: float) -> MeshInstance3D:
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.albedo_color = Color(COLOR, alpha)
	skin.no_depth_test = true
	skin.disable_fog = true
	skin.render_priority = 100
	var ball: MeshInstance3D = TunnelLook.part(TunnelLook.sphere(radius), Vector3.ZERO, skin)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	return ball


## How far across the ring is for this player now, 0 to 1, or -1 when it isn't to be seen:
## the ring came down, it's the wrong hour, or they are indoors or underground.
static func share_now() -> float:
	if GameState.vote_choice != VoteCase.STAY:
		return -1.0
	if GameState.place_of(GameState.local_player_id) != ZonePresence.FARM or GameState.depth_of(GameState.local_player_id) != 0:
		return -1.0
	return VoteCase.pass_share(GameClock.get_hour())


func _process(_delta: float) -> void:
	show_at(share_now(), get_viewport().get_camera_3d())


func show_at(share: float, camera: Camera3D) -> void:
	visible = share >= 0.0 and camera != null and camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	if not visible:
		return
	var calm: bool = GameSettings.reduced_effects()
	var along: float = 0.5 if calm else share
	var tall: float = camera.size
	var view: Vector2 = camera.get_viewport().get_visible_rect().size
	var wide: float = tall * view.x / maxf(view.y, 1.0)
	var at := Vector3((along - 0.5) * ACROSS * wide, (UP + ARC * sin(PI * along)) * tall, -camera.near - DEPTH_M)
	at += Vector3(camera.h_offset, camera.v_offset, 0.0)  # The phone and the freight launch shift the picture.
	global_transform = camera.global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tall * SIZE), at)
	(_dot.material_override as StandardMaterial3D).albedo_color.a = CALM_ALPHA if calm else 1.0
	_halo.visible = not calm
