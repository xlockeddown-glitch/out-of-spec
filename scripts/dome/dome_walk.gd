class_name DomeWalk
extends Node3D
## A flat floor in this view only. The outdoor Walker reports positions and steps off
## vehicles, so share its body dimensions, pace and clothes, never its physics tick.

const ARRIVAL := Vector3(0, 0, -2.75)
const FLOOR := Rect2(-6.85, -3.85, 13.7, 9.85)
const FOLLOW: float = 7.0
var model := WalkerModel.new(GameState.local_player_id)
var camera: Camera3D
var closeup: TankCloseup
var facing := Vector2.DOWN
var _rest: bool = true
var _solids: Dictionary[Node3D, Rect2] = {}
var _cover: Dictionary[GeometryInstance3D, AABB] = {}
var _faded: Dictionary[GeometryInstance3D, float] = {}


func _ready() -> void:
	name = "DomeWalk"
	camera = get_parent().get_node("Camera3D")
	closeup = get_parent().get_node("TankCloseup")
	add_child(model)
	GameState.loadouts_changed.connect(_dress)
	GameState.farm_loaded.connect(_arrive)
	# Keep hearing pause even when the rest of the scene stops.
	process_mode = Node.PROCESS_MODE_ALWAYS
	model.process_mode = Node.PROCESS_MODE_PAUSABLE
	_measure()
	GameState.lab_changed.connect(func() -> void: _measure.call_deferred())
	_arrive()


func _dress() -> void:
	var who: String = GameState.local_player_id
	model.dress_suit(who)
	model.set_loadout(GameState.loadout_of(who)["parts"])
	model.set_coat_color(GameState.lab_coat_color(who))


func _arrive() -> void:
	position = ARRIVAL
	facing = Vector2.DOWN
	model.rotation.y = PI
	_rest = true
	_dress()
	follow(0.0)


## Read the actual drawn bases once. A hidden stand comes back at the same place
## when its spider comes home. Nothing here participates in mouse or NPC physics.
func _measure() -> void:
	_restore()
	_solids.clear()
	_cover.clear()
	for child: Node in get_parent().get_children():
		var root: Node = child
		if root == self or not root is Node3D or root is NpcView or root is WalkerModel:
			continue
		if root is HouseWing:
			root = root.get_node("HouseDoor")
		if root.name == &"Room":
			root = root.get_node("RoomModel/AirlockArt") if root.has_node("RoomModel/AirlockArt") else get_parent().get_node("Airlock")
		var parts: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
		if root is GeometryInstance3D:
			parts.append(root)
		for node: Node in parts:
			var part := node as GeometryInstance3D
			if part.layers == 0 or part.is_queued_for_deletion() or part is Label3D:
				continue
			if root is TransferSpot and not (root as TransferSpot)._tray.is_ancestor_of(part):
				continue
			var box: AABB = part.global_transform * part.get_aabb()
			if part is CSGBox3D:
				var size_m: Vector3 = (part as CSGBox3D).size
				box = part.global_transform * AABB(-size_m / 2.0, size_m)
			if box.size.x > FLOOR.size.x or box.end.y < 0.1:
				continue
			if box.end.y > 1.1 and box.size.length() > 0.2:
				_cover[part] = box.grow(0.16)
			if box.position.y < 0.35 and box.size.y > 0.1:
				_solids[part] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


func clear_at(at: Vector2, radius: float = Walker.RADIUS_M) -> bool:
	if not FLOOR.grow(-radius).has_point(at):
		return false
	for part: Node3D in _solids:
		if is_instance_valid(part) and part.is_visible_in_tree():
			var box: Rect2 = _solids[part]
			if at.distance_squared_to(at.clamp(box.position, box.end)) < radius * radius:
				return false
	return true


func blocked() -> bool:
	return not camera.current or closeup.is_away() or PlaytestNotes.is_typing() or RoverController.input_blocked \
		or VerbPrompt.screen_held(get_tree()) or SceneSwitcher.is_airlock_pending() or FastTravel.pending


func _physics_process(delta: float) -> void:
	model.speed_mps = 0.0
	if blocked():
		_rest = true
		return
	var keys: Vector2 = Pads.walk_axes()
	if _rest:
		_rest = not keys.is_zero_approx()
		return
	var to: Vector3 = Walker.heading(keys, camera.global_basis)
	var here := Vector2(position.x, position.z)
	# A cabinet, crate or tank can appear where we were standing.
	if not clear_at(here):
		here = _free_spot(here)
	if to != Vector3.ZERO:
		facing = Vector2(to.x, to.z).normalized()
		model.rotation.y = atan2(-to.x, -to.z)
		var speed: float = Walker.speed_for(Pads.running()) * MealBuffs.factor(MealBuffs.MOVE_SPEED, GameState.local_player_id)
		var step := Vector2(to.x, to.z) * speed * delta
		var count: int = maxi(1, ceili(step.length() / 0.1))
		for i: int in count:
			for along: Vector2 in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
				var next: Vector2 = here + along / count
				if clear_at(next):
					here = next
		model.speed_mps = here.distance_to(Vector2(position.x, position.z)) / delta
	position = Vector3(here.x, 0.0, here.y)


func _free_spot(here: Vector2) -> Vector2:
	for ring: int in range(1, 25):
		for way: int in 16:
			var spot: Vector2 = here + Vector2.from_angle(way * TAU / 16.0) * ring * 0.1
			if clear_at(spot):
				return spot
	return Vector2(ARRIVAL.x, ARRIVAL.z)


func _process(delta: float) -> void:
	if get_tree().paused:
		_rest = true
		return
	model.visible = not closeup.is_away() and not CoopWalkers.pet_poses.has(GameState.local_player_id)
	follow(delta)


func follow(delta: float) -> void:
	if closeup.is_away() or not camera.current:
		_restore()
		return
	# Look through the open end of the arch. Keep the original pitch and stay
	# inside the arch's shoulders even when the walker hugs a side wall.
	var goal := Vector3(clampf(position.x * 0.76, -3.25, 3.25),
		clampf(4.02 - 0.2 * position.z, 3.25, 4.02), maxf(6.32, position.z + 5.35))
	var weight: float = 1.0 if delta == 0.0 or GameSettings.reduced_effects() else 1.0 - exp(-FOLLOW * delta)
	camera.position = camera.position.lerp(goal, weight)
	var head: Vector3 = global_position + Vector3.UP * 1.38
	for part: GeometryInstance3D in _cover:
		if not is_instance_valid(part):
			continue
		var box: AABB = _cover[part]
		if box.intersects_segment(head, camera.global_position) and part.is_visible_in_tree():
			if not _faded.has(part):
				_faded[part] = part.transparency
				part.transparency = 0.84
		elif _faded.has(part):
			part.transparency = _faded[part]
			_faded.erase(part)


func _restore() -> void:
	for part: GeometryInstance3D in _faded:
		if is_instance_valid(part):
			part.transparency = _faded[part]
	_faded.clear()
