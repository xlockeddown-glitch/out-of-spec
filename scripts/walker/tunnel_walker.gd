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


func _init() -> void:
	super()
	collision_mask = TUNNEL_MASK


## Allow ordinary wall contact during movement. Getting out needs clearance
## for the full radius, as checked by the host.
static func clear_on_floor(space: PhysicsDirectSpaceState3D, map: PackedStringArray, at: Vector3, is_hub: bool, spawning: bool = false) -> bool:
	if not at.is_finite() or not TunnelRock.holds_in(map, at) or (is_hub and TunnelRock.in_deep(at)):
		return false
	var shape: CapsuleShape3D = Walker.capsule()
	shape.radius += 0.01 if spawning else -0.01
	shape.height -= 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = TUNNEL_MASK
	query.transform.origin = Vector3(at.x, Walker.TALL_M * 0.5, at.z)
	return space.intersect_shape(query, 1).is_empty()


func _valid(at: Vector3) -> bool:
	return is_zero_approx(at.y) and clear_on_floor(get_world_3d().direct_space_state, grid, at, hub)


func _recover() -> void:
	if _valid(global_position):
		_last_good = global_position
		return
	var safe: Vector3 = _last_good if _valid(_last_good) else fallback.call()
	if safe.is_finite():
		global_position = safe
		_last_good = safe
	velocity = Vector3.ZERO


func walk(to: Vector3, _delta: float) -> void:
	_recover()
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
