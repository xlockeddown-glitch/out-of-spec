class_name TunnelWalker
extends Walker
## A walker on the built tunnel grid, with a level walking surface.

const WADE_FACTOR: float = 0.6
const PROP_LAYER: int = 16
const TUNNEL_MASK: int = Walker.MASK | PROP_LAYER

var grid: PackedStringArray
var hub: bool = false
var fallback: Callable
var _last_good := Vector3.INF
## The mine cart's speed.
var _pace: float = 0.0
var _on_cart: bool = false


func _init() -> void:
	super()
	collision_mask = TUNNEL_MASK


## Allow ordinary wall contact during movement. Getting out needs clearance
## for the full radius, as checked by the host.
static func clear_on_floor(space: PhysicsDirectSpaceState3D, map: PackedStringArray, at: Vector3, is_hub: bool, spawning: bool = false, cart: bool = false) -> bool:
	if not at.is_finite() or not TunnelRock.holds_in(map, at) or (is_hub and TunnelRock.in_deep(at)):
		return false
	var shape: CapsuleShape3D = Walker.capsule()
	if cart:
		shape.radius = MineCart.RADIUS_M
	shape.radius += 0.01 if spawning else -0.01
	shape.height -= 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = TUNNEL_MASK | (MineCart.PROP_LAYER if cart else 0)
	query.transform.origin = Vector3(at.x, Walker.TALL_M * 0.5, at.z)
	return space.intersect_shape(query, 1).is_empty()


func _valid(at: Vector3) -> bool:
	return is_zero_approx(at.y) and clear_on_floor(get_world_3d().direct_space_state, grid, at, hub, false, _on_cart)


func room_for_cart() -> bool:
	return clear_on_floor(get_world_3d().direct_space_state, grid, global_position, hub, true, true)


func _cart_body(on: bool) -> void:
	if on == _on_cart:
		return
	_on_cart = on
	var body := get_child(0) as CollisionShape3D
	(body.shape as CapsuleShape3D).radius = MineCart.RADIUS_M if on else Walker.RADIUS_M
	collision_mask = TUNNEL_MASK | (MineCart.PROP_LAYER if on else 0)
	_pace = 0.0


func _recover() -> void:
	if _valid(global_position):
		_last_good = global_position
		return
	if _on_cart and not _valid(_last_good):
		# A moved rover may leave only enough room for a walker.
		CoopWalkers.step_off(GameState.local_player_id)
		_cart_body(false)
	var safe: Vector3 = _last_good if _valid(_last_good) else fallback.call()
	if safe.is_finite():
		global_position = safe
		_last_good = safe
	velocity = Vector3.ZERO
	_pace = 0.0


func walk(to: Vector3, delta: float) -> void:
	_cart_body(MineCart.riding(CoopWalkers, GameState.local_player_id))
	_recover()
	if _on_cart:
		_drive_cart(to, delta)
		return
	running = not PlaytestNotes.is_typing() and Input.is_action_pressed(&"walk_run")
	var speed_mps: float = speed_for(running) * MealBuffs.factor(MealBuffs.MOVE_SPEED, GameState.local_player_id)
	if AquiferDepth.wading_at(Vector2(global_position.x, global_position.z)):
		speed_mps *= WADE_FACTOR
	# Wind slows a walker by half as much as it slows the rover.
	speed_mps *= 1.0 - (1.0 - VallesDepth.wind_factor_at(Vector2(global_position.x, global_position.z))) * 0.5
	velocity = to * speed_mps
	if to != Vector3.ZERO:
		rotation.y = atan2(-to.x, -to.z)
	move_and_slide()
	global_position.y = 0.0
	_recover()
	var speed: Vector3 = get_real_velocity()
	model.speed_mps = Vector2(speed.x, speed.z).length()


## The cart turns on the spot, so no corner can hold it, and slides along rock as a walker does.
func _drive_cart(to: Vector3, delta: float) -> void:
	running = false
	if to != Vector3.ZERO:
		rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), MineCart.TURN_RAD_S * delta)
	_pace = MineCart.coast(_pace, MineCart.top_mps(GameState, GameState.local_player_id), minf(to.length(), 1.0), delta)
	velocity = -global_basis.z * _pace
	move_and_slide()
	global_position.y = 0.0
	var real: Vector3 = get_real_velocity()
	var speed: float = Vector2(real.x, real.z).length()
	if speed < _pace * MineCart.BLOCKED_SHARE:
		_pace = minf(_pace, MineCart.NUDGE_MPS)
	_recover()
	model.speed_mps = speed


## A solid prop that only tunnel walkers collide with.
static func prop_box(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PROP_LAYER
	body.collision_mask = 0
	body.position = at
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	parent.add_child(body)
	return body
