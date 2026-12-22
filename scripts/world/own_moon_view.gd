class_name OwnMoonView
extends Node3D
## The farm's own moon (OwnMoon) at home: the rock going low over the farm with its shadow under it, the
## tug that brings it in on its first day, and a small one on a post by the landing field.
## The farm's camera looks down and shows no sky, so it passes between the camera and the ground.
##
## Only a show, worked out on each screen from the record and the clock: nothing here is saved or sent,
## it has no collision, and it casts no light or shadow that a crop, a panel or a link could notice (the
## shadow only darkens the picture). A rock in front of what the player controls is cut away around it (OccluderFade).
## With reduced effects on it hangs still beside the plot. Every number is a [PLACEHOLDER].

## The post was pressed: what it says.
signal said(text: String)
## The moon has come into the player's picture for the first time (OwnMoonCard).
signal seen(record: Dictionary)

## How wide the rock is, and how high its middle goes over the farm's level ground. The camera is some
## 23 m up, and anything much higher than this would be cut by it at the foot of the picture.
const ACROSS_M: float = 6.4
const UP_M: float = 8.4
const BOB_M: float = 0.25
const TURN_RAD_S: float = 0.10
const SHADOW_M: float = 7.4
const SHADOW_TALL_M: float = 7.0
const SHADOW_SHADER: Shader = preload("res://assets/shaders/moon_shadow.gdshader")
const SHADOW_ALPHA: float = 0.62
## A light of its own, so it can be made out at night. Only the rock is on this layer, so it falls on nothing else.
const OWN_LAYER: int = 1 << 18
const OWN_LIGHT: float = 2.4
const OWN_LIGHT_AT := Vector3(6.5, 5.0, 1.5)
## The tug ahead of the rock on its rope. Halfway it lets go, and climbs away within LEAVE of the pass.
const ROPE_M: float = 7.0
const LEAVE: float = 0.10
const LEAVE_UP_M: float = 26.0
const LEAVE_AHEAD_M: float = 34.0
## The post: on the landing field, past the shuttle's terminal: on ground the scattered things already
## keep off, and out of the terminal's reach, so the same key does not answer for both.
const POST_AT := Vector2(12.5, 103.0)
const POST_UP_M: float = 1.7
const POST_ROCK_M: float = 1.3

## The card is for its first pass. Somebody who slept through that gets it on this many days after.
const CARD_DAYS: int = 1

## Record names already shown on the card by this game since it was started.
static var _shown: Dictionary[String, bool] = {}

var _moon: Node3D
var _turning: Node3D
var _shadow: MeshInstance3D
var _tug: Node3D
var _rope: MeshInstance3D
var _post: Node3D
var _small: Node3D
var _press: Inspectable
## The record this was drawn from.
var _drawn: Dictionary = {}
var _drawn_here: bool = false
var _time_s: float = 0.0


## A placed prop with no entry in data/props.json.
class Press extends Inspectable:
	func _ready() -> void:
		add_to_group(GROUP)


## Puts it on a farm: `world` is what the farm's camera looks at, `screen` holds the farm's panels.
static func install(world: Node, screen: Node, say: Callable) -> OwnMoonView:
	var view := OwnMoonView.new()
	view.said.connect(say)
	var card := OwnMoonCard.new()
	view.seen.connect(card.show_for)
	screen.add_child(card)
	world.add_child(view)
	return view


func _init() -> void:
	name = "OwnMoon"


func _ready() -> void:
	GameState.own_moon_changed.connect(refresh)
	GameState.farm_loaded.connect(refresh)
	GameState.terrain_changed.connect(_seat_post)
	GameState.stone_changed.connect(_seat_post)
	GameState.structures_changed.connect(_seat_post)
	refresh()


## Builds what the record asks for. Nothing at all before it is signed.
func refresh() -> void:
	var here: bool = OwnMoon.is_here(GameState.own_moon, GameClock.get_day_index())
	if GameState.own_moon == _drawn and here == _drawn_here:
		return
	_drawn = GameState.own_moon
	_drawn_here = here
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_moon = null
	_post = null
	if not OwnMoon.is_signed(_drawn):
		return
	_build_post(here)
	if here:
		_build_moon()


func _process(delta: float) -> void:
	_time_s = fmod(_time_s + delta, 3600.0)
	if OwnMoon.is_here(GameState.own_moon, GameClock.get_day_index()) != _drawn_here:
		refresh()
	if _small != null:
		if not GameSettings.reduced_effects():
			_small.rotation.y = _time_s * 0.5
	if _moon != null:
		show_at(GameClock.elapsed_days)


## Puts it where the clock says. `visible` is false between passes and for somebody below ground.
func show_at(elapsed_days: float) -> void:
	var share: float = OwnMoon.pass_share(_drawn, elapsed_days)
	var up: bool = share >= 0.0 and GameState.place_of(GameState.local_player_id) == ZonePresence.FARM \
			and GameState.depth_of(GameState.local_player_id) == 0
	_moon.visible = up
	_shadow.visible = up
	if not up:
		return
	var calm: bool = GameSettings.reduced_effects()
	var ground: Vector2 = OwnMoon.STILL_AT if calm else OwnMoon.ground_at(share)
	var bob: float = 0.0 if calm else BOB_M * sin(_time_s * 0.7)
	_moon.position = Vector3(ground.x, UP_M + bob, ground.y)
	_shadow.position = Vector3(ground.x, 1.0, ground.y)
	if not calm:
		# The long one goes end over end; the others turn as a ball does.
		_turning.rotation = Vector3(0.35, _time_s * TURN_RAD_S, _time_s * TURN_RAD_S * (1.6 if _drawn["rock"] == "potato" else 0.4))
	_show_tug(share, OwnMoon.is_towed(_drawn, elapsed_days) and not calm)
	if not _shown.has(_key()) and GameClock.get_day_index() <= int(_drawn["arrives_day"]) + CARD_DAYS and _in_picture():
		_shown[_key()] = true
		seen.emit(_drawn)


func _key() -> String:
	return "%s:%d" % [_drawn["name"], _drawn["arrives_day"]]


func _in_picture() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(_moon.global_position)


## The tug pulls until the rock is over the plot, lets go and climbs away.
func _show_tug(share: float, towing: bool) -> void:
	_tug.visible = towing and share < 0.5 + LEAVE
	_rope.visible = _tug.visible and share <= 0.5
	if not _tug.visible:
		return
	var before: Vector2 = OwnMoon.ground_at(minf(share, 0.5))
	var way2: Vector2 = (OwnMoon.ground_at(minf(share, 0.5) + 0.02) - before).normalized()
	var way := Vector3(way2.x, 0.0, way2.y)
	var gone: float = clampf((share - 0.5) / LEAVE, 0.0, 1.0)
	var from: Vector3 = _moon.position if share <= 0.5 else Vector3(before.x, UP_M, before.y)
	var at: Vector3 = from + way * (ROPE_M + LEAVE_AHEAD_M * gone * gone) + Vector3.UP * (0.9 + 0.2 * sin(_time_s * 1.9) + LEAVE_UP_M * gone * gone * gone)
	_tug.position = at - _moon.position
	_tug.basis = Basis.looking_at(way, Vector3.UP).rotated(way, 0.05 * sin(_time_s * 1.3))
	if _rope.visible:
		var hook: Vector3 = _tug.position + _tug.basis * OwnMoonModel.HOOK
		var end: Vector3 = way * ACROSS_M * 0.42
		_rope.position = (hook + end) * 0.5
		_rope.basis = Basis(Quaternion(Vector3.UP, (hook - end).normalized())).scaled_local(Vector3(1.0, hook.distance_to(end), 1.0))


func _build_moon() -> void:
	_moon = Node3D.new()
	_moon.name = "Moon"
	add_child(_moon)
	_turning = Node3D.new()
	_turning.name = "Turning"
	_moon.add_child(_turning)
	var rock: MeshInstance3D = OwnMoonModel.rock(_drawn["rock"], ACROSS_M)
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rock.material_override = OccluderFade.convert_material(rock.material_override)
	rock.layers = 1 | OWN_LAYER
	_turning.add_child(rock)
	var glow := OmniLight3D.new()
	glow.name = "OwnLight"
	glow.light_cull_mask = OWN_LAYER
	glow.light_color = OwnMoonModel.LAMP
	glow.light_energy = OWN_LIGHT
	glow.omni_range = 14.0
	glow.omni_attenuation = 0.6
	glow.shadow_enabled = false
	glow.position = OWN_LIGHT_AT
	_moon.add_child(glow)
	_tug = OwnMoonModel.tug()
	_moon.add_child(_tug)
	_rope = TunnelLook.part(TunnelLook.cylinder(0.05, 1.0), Vector3.ZERO, TunnelLook.flat_mat(OwnMoonModel.CREAM))
	_rope.name = "Rope"
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_moon.add_child(_rope)
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.mesh = TunnelLook.box(Vector3(SHADOW_M, SHADOW_TALL_M, SHADOW_M))
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin := ShaderMaterial.new()
	skin.shader = SHADOW_SHADER
	skin.render_priority = -10  # under every label and glass
	skin.set_shader_parameter(&"radius_m", SHADOW_M * 0.5)
	skin.set_shader_parameter(&"half_height_m", SHADOW_TALL_M * 0.5)
	skin.set_shader_parameter(&"dark", SHADOW_ALPHA)
	_shadow.material_override = skin
	add_child(_shadow)
	show_at(GameClock.elapsed_days)


func _build_post(here: bool) -> void:
	_post = Node3D.new()
	_post.name = "Post"
	add_child(_post)
	OwnMoonModel._drum(_post, Vector3(0.0, 0.1, 0.0), 0.55, 0.2, ScopeTheme.ENAMEL_LIP)
	OwnMoonModel._drum(_post, Vector3(0.0, POST_UP_M * 0.5, 0.0), 0.12, POST_UP_M, OwnMoonModel.BRASS)
	OwnMoonModel._box(_post, Vector3(0.0, 0.95, 0.18), Vector3(1.3, 0.46, 0.08), OwnMoonModel.CREAM)
	var plate := Label3D.new()
	plate.name = "Plate"
	plate.text = _drawn["name"]
	plate.font = ScopeTheme.display_font()
	plate.font_size = 48
	plate.outline_size = 0
	plate.modulate = ScopeTheme.CARD_INK
	plate.position = Vector3(0.0, 0.95, 0.235)
	plate.double_sided = false
	var wide: float = plate.font.get_string_size(plate.text, HORIZONTAL_ALIGNMENT_CENTER, -1, plate.font_size).x
	plate.pixel_size = minf(0.0065, 1.18 / maxf(wide, 1.0))
	_post.add_child(plate)
	_post.rotation.y = PI * 0.25  # its plate to the farm's camera
	OwnMoonModel._drum(_post, Vector3(0.0, POST_UP_M, 0.0), 0.3, 0.08, OwnMoonModel.BRASS)
	_small = null
	if here:
		_small = Node3D.new()
		_small.name = "Small"
		_small.position.y = POST_UP_M + 0.12 + POST_ROCK_M * 0.5
		_small.add_child(OwnMoonModel.rock(_drawn["rock"], POST_ROCK_M))
		_post.add_child(_small)
	_press = Press.new()
	_press.name = "Press"
	_press.hint = _drawn["name"]
	_press.verb = "Read"
	_press.collision_layer = 8
	_press.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.3, POST_UP_M + POST_ROCK_M, 1.3)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	_press.add_child(shape)
	_post.add_child(_press)
	_press.clicked.connect(func() -> void: said.emit(OwnMoon.post_text(GameState, GameState.own_moon, GameClock.get_day_index())))
	_seat_post()


## On the ground as it is dug now. Out of the way while somebody has built on its spot.
func _seat_post() -> void:
	if _post == null:
		return
	_post.position = Vector3(POST_AT.x, Terrain.height(POST_AT, GameState.dug), POST_AT.y)
	var cell: Vector2i = Terrain.cell_at(POST_AT)
	_post.visible = not GameState.stone_pieces.has(cell) and Structures.find_origin(cell, GameState.structures) == Structures.NO_ORIGIN
	_press.enabled = _post.visible
