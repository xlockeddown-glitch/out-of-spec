class_name Walker
extends CharacterBody3D
## This screen's player on foot. The world and the rover stop it; it stops nobody.

## [PLACEHOLDER]
const SPEED_MPS: float = 4.0
## Holding walk_run (Shift) runs this much faster on the farm (slice 336).
const RUN_MULTIPLIER: float = 1.8
const RADIUS_M: float = 0.3
const TALL_M: float = 1.6
const CLIMB_DEG: float = 50.0
const SNAP_M: float = 0.4
const FALL_MPS2: float = 9.8
## The ground and the rocks, and the rover.
const MASK: int = 1 | 2
## Under the ground by this much, it is put back on it.
const UNDER_M: float = 0.3
## Deep water's blocks are this near its body, and it is freed [ASSUMPTION].
const INSIDE_M: float = RADIUS_M - 0.05
## Freed, it stands this far from the blocks, and the search steps this far, to this far.
const FREE_M: float = RADIUS_M + 0.1
const FREE_STEP_M: float = 0.25
const FREE_SEARCH_M: float = 16.0
const FREE_WAYS: int = 24

var camera: Camera3D
var paddle_walk: Callable
var model := WalkerModel.new(GameState.local_player_id)
## True while walk_run is held (set each physics tick, and by walk()).
var running: bool = false


func _init() -> void:
	collision_layer = 0
	collision_mask = MASK
	floor_max_angle = deg_to_rad(CLIMB_DEG)
	floor_snap_length = SNAP_M
	var shape := CollisionShape3D.new()
	shape.shape = capsule()
	shape.position.y = TALL_M / 2.0
	add_child(shape)
	add_child(model)


static func capsule() -> CapsuleShape3D:
	var made := CapsuleShape3D.new()
	made.radius = RADIUS_M
	made.height = TALL_M
	return made


## W is up the screen, whatever way the camera looks. `keys` is right and down.
static func heading(keys: Vector2, view: Basis) -> Vector3:
	var right := Vector3(view.x.x, 0.0, view.x.z).normalized()
	var back := Vector3(view.z.x, 0.0, view.z.z).normalized()
	return (right * keys.x + back * keys.y).limit_length()


func _physics_process(delta: float) -> void:
	var blocked: bool = PlaytestNotes.is_typing() or RoverController.input_blocked or RoverController.panel_has_stick(get_tree())
	# Someone in the snow lies still anyway: a note or a panel lets the angel finish.
	if blocked and not CoopWalkers.driving.has(GameState.local_player_id) and GameState.local_player_id not in CoopWalkers.angels:
		CoopWalkers.step_off(GameState.local_player_id)
	var keys := Vector2.ZERO if blocked else Vector2(
		Input.get_axis(&"rover_steer_left", &"rover_steer_right"),
		Input.get_axis(&"rover_forward", &"rover_reverse"))
	running = not PlaytestNotes.is_typing() and Input.is_action_pressed(&"walk_run")
	if paddle_walk.is_valid() and not PlaytestNotes.is_typing() and CoopWalkers.on_farm(GameState.local_player_id):
		walk(paddle_walk.call(), delta)
	else:
		walk(Vector3(keys.x, 0, keys.y) if CoopWalkers.driving.has(GameState.local_player_id) else heading(keys, camera.global_basis), delta)
	# The old scene may step once more while its replacement fades in.
	if (self is TunnelWalker) == CoopWalkers.is_in_zone(GameState.local_player_id):
		CoopWalkers.moved(global_position, rotation.y, model.speed_mps)


## Lifts it out of ground that rose under it. To ground that sank it falls.
func keep_above_ground() -> void:
	var ground_m: float = Footbridge.ground(Vector2(global_position.x, global_position.z), GameState.dug)
	global_position.y = maxf(global_position.y, ground_m)


## Out of water that has just turned deep under it, after a dig or a stone: to the
## nearest place, any way round, that is dry enough and clear of the blocks.
func leave_deep_water() -> void:
	var here := Vector2(global_position.x, global_position.z)
	var to: Vector2 = clear_of_deep_water(here)
	if to == here:
		return
	global_position = Vector3(to.x, Footbridge.ground(to, GameState.dug), to.y)
	velocity = Vector3.ZERO
	# Said at once, or the farm takes this screen's walker back to where it was.
	CoopWalkers.moved(global_position, rotation.y, 0.0)


## `at`, if it is neither in deep water nor inside a block; else the nearest place
## that is on the land, clear of deep water, rocks and walls. With none, `at`.
static func clear_of_deep_water(at: Vector2) -> Vector2:
	if not _is_stuck(at):
		return at
	var radius: float = FREE_STEP_M
	while radius <= FREE_SEARCH_M:
		var best: Vector2 = at
		var best_gap: float = -1.0
		for way: int in FREE_WAYS:
			var spot: Vector2 = at + Vector2.from_angle(TAU * way / FREE_WAYS) * radius
			if _is_free(spot) and _water_gap_m(spot) > best_gap:
				best = spot
				best_gap = _water_gap_m(spot)
		if best_gap >= 0.0:
			return best
		radius += FREE_STEP_M
	return at


## Metres from `at` to the nearest deep water, 0 in it.
static func _water_gap_m(at: Vector2) -> float:
	if Footbridge.carries(at):
		return INF
	return minf(PitWater.gap_m(at), minf(Ford.gap_m(at), minf(WestRiver.gap_m(at), PuckerLake.gap_m(at))))


static func _is_stuck(at: Vector2) -> bool:
	return Footbridge.is_deep(at) or _water_gap_m(at) < INSIDE_M


static func _is_free(at: Vector2) -> bool:
	var edge_m: float = Terrain.HALF_M - RADIUS_M
	if maxf(absf(at.x), absf(at.y)) > edge_m or Footbridge.is_deep(at):
		return false
	if _water_gap_m(at) < FREE_M or HillDressing.clear_of_rocks(at) != at:
		return false
	var middle: Vector2i = Terrain.cell_at(at)
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			if GameState.stone_pieces.get(middle + Vector2i(x, z), -1) == StonePieces.WALL:
				return false
	return true


## The speed for a held (or not held) walk_run key, before wading.
static func speed_for(is_running: bool) -> float:
	return SPEED_MPS * RUN_MULTIPLIER if is_running else SPEED_MPS


func _roll(who: String, here: Vector2, to: Vector3, delta: float) -> Vector3:
	var road: FirstWheels = CoopWalkers.roads[who]
	if road.sample(here, GameState.stone_pieces, Time.get_ticks_msec()):
		model._motion.bump_s = 0.26
	if to != Vector3.ZERO:
		rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), delta * 5.0)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, rotation.y)
	var normal: Vector3 = get_floor_normal() if is_on_floor() else Vector3.UP
	var uphill: float = rad_to_deg(atan2(-normal.dot(forward), normal.y))
	running = false
	var kind: String = CoopWalkers.rolling[who]
	var empty: bool = FirstWheels.powered(kind) and GameState.ride_charge(who, kind) == 0.0
	return forward * road.coast(kind, to.length(), uphill, delta, empty, Motorcycle.has_company(CoopWalkers, who))


var cart_speed: float = 0.0
var road := FirstWheels.new()


func _drive(keys: Vector2, delta: float, who: String) -> void:
	var pose: Array = CoopWalkers.out[who]
	var start := GolfCart.transform_of(pose)
	var here := GolfCart.flat(start.origin)
	road.sample(here, GameState.stone_pieces, Time.get_ticks_msec())
	var top := 11.0 if road.path else 7.0
	if GameState.carts[who].used >= GolfCart.RANGE_M:
		top = 4.0
	var goal := -keys.y * (top if keys.y < 0 else 2.5)
	cart_speed = move_toward(pose[4], goal, delta * (16.0 if absf(goal) < absf(pose[4]) else 7.0))
	var distance := cart_speed * delta
	var yaw: float = pose[3] - keys.x * distance / 3.0
	var t := Transform3D(Basis(Vector3.UP, yaw), start.origin)
	t.origin = GolfCart.ground(GameState, here - GolfCart.flat(t.basis.z) * distance)
	var cart: GolfCart = CoopWalkers.cart_nodes.get(who)
	if not GolfCart.clear(GameState, who, t, [], false, start) or (cart and cart.blocked(t, false, start)):
		t = start
		cart_speed = 0.0
	global_transform = t
	velocity = -t.basis.z * cart_speed
	model.speed_mps = cart_speed


func walk(to: Vector3, delta: float) -> void:
	if CoopWalkers.driving.has(GameState.local_player_id) and GameState.carts.has(GameState.local_player_id):
		_drive(Vector2(to.x, to.z), delta, GameState.local_player_id)
		return
	for cart: GolfCart in CoopWalkers.cart_nodes.values():
		var inside: Vector3 = cart.to_local(global_position).abs()
		if inside.x < 0.7 + RADIUS_M and inside.z < 1.1 + RADIUS_M:
			add_collision_exception_with(cart)
		else:
			remove_collision_exception_with(cart)
	Footbridge.let_through(self)
	var fall: float = 0.0 if is_on_floor() else velocity.y - FALL_MPS2 * delta
	var who: String = GameState.local_player_id
	var here := Vector2(global_position.x, global_position.z)
	var wet: bool = Footbridge.wades(here)
	if CoopWalkers.rolling.has(who) and (wet or not CoopWalkers.on_farm(who) or CoopWalkers.hands_busy(who)):
		CoopWalkers.step_off(who)
	if CoopWalkers.rolling.has(who):
		velocity = _roll(who, here, to, delta)
	else:
		running = not PlaytestNotes.is_typing() and Input.is_action_pressed(&"walk_run")
		var pace: float = speed_for(running) * MealBuffs.factor(MealBuffs.MOVE_SPEED, who)
		velocity = to * pace * (Terrain.WATER_SPEED if wet else 1.0)
		if to != Vector3.ZERO:
			rotation.y = atan2(-to.x, -to.z)
	velocity.y = fall
	var before: Vector3 = global_position
	move_and_slide()
	# The host refuses deep water by its exact edge; the blocks are coarser.
	if Footbridge.is_deep(Vector2(global_position.x, global_position.z)) and not Footbridge.is_deep(Vector2(before.x, before.z)):
		global_position = Vector3(before.x, global_position.y, before.z)
	var edge_m: float = Terrain.HALF_M - RADIUS_M
	global_position.x = clampf(global_position.x, -edge_m, edge_m)
	global_position.z = clampf(global_position.z, -edge_m, edge_m)
	var ground_m: float = Footbridge.ground(Vector2(global_position.x, global_position.z), GameState.dug)
	if global_position.y < ground_m - UNDER_M:
		global_position.y = ground_m
		velocity.y = 0.0
	var speed: Vector3 = get_real_velocity()
	model.speed_mps = Vector2(speed.x, speed.z).length()
	if CoopWalkers.rolling.has(who) and Footbridge.wades(Vector2(global_position.x, global_position.z)):
		# Host: count the last stretch on wheels before reporting a stop in the water.
		if not FarmCommands.guest:
			CoopWalkers.moved(global_position, rotation.y, model.speed_mps)
		CoopWalkers.step_off(who)
		model.speed_mps = 0.0
