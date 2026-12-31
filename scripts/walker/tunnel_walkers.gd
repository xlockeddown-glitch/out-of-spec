class_name TunnelWalkers
extends FarmWalkers
## Tunnel walkers share the farm's model and cosmetic synchronization.

## How far the suit lamp reaches without a `light` gem.
const LAMP_RANGE_M: float = 10.0

var zone: String
var depth: int
var grid: PackedStringArray
## A drained pool rebuilds this same floor around the players.
var keep_on_floor: bool = false
var _lamp: OmniLight3D


func _exit_tree() -> void:
	if not keep_on_floor and not GameState.trip_on_foot and CoopWalkers.is_in_zone(GameState.local_player_id, zone):
		CoopWalkers.went_in()


func _physics_process(_delta: float) -> void:
	var own: String = GameState.local_player_id
	var poses: Dictionary = CoopWalkers.zone_poses(zone, depth)
	if not poses.has(own):
		if _own != null:
			_own.set_physics_process(false)
			_own.queue_free()
			_own = null
		_aim(rover)
		return
	var at: Vector3 = CoopWalkers.spot(poses[own])
	if _own == null:
		var walker := TunnelWalker.new()
		walker.name = "Walker"
		walker.camera = camera
		walker.grid = grid
		walker.hub = _has_pool()
		walker.fallback = _recovery_spot
		walker.position = at
		walker.rotation.y = rover.global_rotation.y
		_own = walker
		add_child(walker)
		_lamp = OmniLight3D.new()
		_lamp.position = Vector3.UP * 1.5
		_lamp.light_energy = 2.4
		_lamp.light_color = Color("fff3d4")
		walker.add_child(_lamp)
		_reach_lamp()
		if not GameState.gem_pouch_changed.is_connected(_reach_lamp):
			GameState.gem_pouch_changed.connect(_reach_lamp)
			GameState.farm_loaded.connect(_reach_lamp)
	elif not _own.global_position.is_equal_approx(at):
		# moved() records our position every step. CoopWalkers already filters
		# guest corrections, so even a small remaining change is authoritative.
		_own.global_position = at
		_own.velocity = Vector3.ZERO
	(_own as TunnelWalker).grid = grid
	_lamp.visible = CoopWalkers.suit_lamps.get(own, false)
	_show_own(own)


## The reach changes only with the gem book: the carried tool, or the gem in it.
func _reach_lamp() -> void:
	if is_instance_valid(_lamp):
		_lamp.omni_range = LAMP_RANGE_M * (1.0 + Smithing.share(GameState, GameState.local_player_id, "light"))


func _process(delta: float) -> void:
	_show_friends(CoopWalkers.zone_poses(zone, depth), delta)


## Only the Lava Tubes' hub has the deep sump to keep out of.
func _has_pool() -> bool:
	return depth == 0 and zone == ZoneDepth.ZONE


func clear_spot(for_rover: RoverController = null) -> Vector3:
	var target: RoverController = rover if for_rover == null else for_rover
	var middle: Vector3 = target.global_position
	middle.y = 0.0
	var offsets: Array[Vector3] = SPOTS.duplicate()
	for radius: float in [1.15, 1.4, 1.7, 2.0, 2.5, 3.0, 4.0, 5.0]:
		for index: int in 16:
			offsets.append(Vector3(radius, 0.0, 0.0).rotated(Vector3.UP, TAU * index / 16.0))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for offset: Vector3 in offsets:
		var at: Vector3 = middle + offset.rotated(Vector3.UP, target.global_rotation.y)
		at.y = 0.0
		if not TunnelWalker.clear_on_floor(space, grid, at, _has_pool(), true):
			continue
		var ray := PhysicsRayQueryParameters3D.create(middle + Vector3.UP * 0.5, at + Vector3.UP * 0.5, TunnelWalker.TUNNEL_MASK, [target.get_rid()])
		if space.intersect_ray(ray).is_empty():
			return at
	return Vector3.INF


## Recovery can be needed after another driver has parked across the last good spot.
## If the rover's immediate surroundings are blocked, return to the closest clear
## floor cell to it. Disembarking still requires an unobstructed way beside the rover.
func _recovery_spot() -> Vector3:
	var beside: Vector3 = clear_spot()
	if beside.is_finite():
		return beside
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var nearest := Vector3.INF
	var distance: float = INF
	for z: int in grid.size():
		for x: int in grid[z].length():
			var at: Vector3 = TunnelRock.at_in(grid, Vector2i(x, z))
			var gap: float = at.distance_squared_to(rover.global_position)
			if gap < distance and TunnelWalker.clear_on_floor(space, grid, at, _has_pool()):
				distance = gap
				nearest = at
	return nearest
