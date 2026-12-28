extends RefCounted
## Slice 836: the Colony Mine's own scene with the player on foot: F, prompts that follow
## the walker, the crate from the walker's place, the tunnel mouth, and a tractor on a walker.

const MINE: String = MineDepth.ZONE
const FAR := Vector3(9.0, 0.0, 0.0)
const MineScene: PackedScene = preload("res://scenes/colony_mine.tscn")
var _saved: Dictionary
var _scene: Node
var _paused: bool
var _blocked: bool
var _outside: String
var _layout: Array
var _arrival: Array
var _guest: bool
var _remote: Callable


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open(depth: int = 0) -> Node:
	_saved = SaveGame.snapshot()
	_paused = GameClock.paused
	_blocked = RoverController.input_blocked
	_outside = SceneSwitcher.outside
	_layout = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	_arrival = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	_guest = FarmCommands.guest
	_remote = FarmCommands.remote
	GameClock.paused = true
	GameClock.elapsed_days = 0.0
	RoverController.input_blocked = false
	ZoneDepth.arrive_pending = false
	GameState.new_farm()
	GameState.set_world_seed(0)
	GameState.rover_zone = MINE
	GameState.rover_depth = depth
	GameState.player_places[GameState.local_player_id] = [MINE, depth]
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = ZoneDepth.rebuild_pose(null, depth, GameState.world_seed, GameClock.get_day_index(), MINE)
	ZoneDepth.follow(depth, GameState.world_seed, GameClock.get_day_index(), MINE, GameState.basalt_cleared)
	_scene = MineScene.instantiate()
	_tree().root.add_child(_scene)
	await _settle()
	return _scene


func _finish(problem: String) -> String:
	if is_instance_valid(_scene):
		_scene.free()
	FarmCommands.guest = _guest
	FarmCommands.remote = _remote
	FarmCommands._waiting = false
	CoopWalkers.forget()
	SaveGame.restore(_saved)
	GameClock.paused = _paused
	RoverController.input_blocked = _blocked
	SceneSwitcher.outside = _outside
	ZoneDepth.set_local(_layout[0], _layout[1], _layout[2])
	ZoneDepth.arrive_at = _arrival[0]
	ZoneDepth.arrive_pending = _arrival[1]
	ZoneDepth.arrive_from = _arrival[2]
	return problem


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	_scene.call("_unhandled_input", event)


func _walkers() -> TunnelWalkers:
	return _scene.get("_walkers") as TunnelWalkers


func _rover() -> RoverController:
	return _scene.get("_rover") as RoverController


func _hud() -> FieldPhoneHUD:
	return _scene.get("_hud") as FieldPhoneHUD


func _out() -> bool:
	return CoopWalkers.is_in_zone(GameState.local_player_id, MINE)


func _settle() -> void:
	await _tree().physics_frame
	await _tree().physics_frame


## The walker stands at `at` (the host and the scene both agree), the tractor stays where it is.
func _walk_to(at: Vector3) -> void:
	CoopWalkers.moved(at, 0.0, 0.0)
	_walkers()._own.global_position = at
	_scene.call("_process", 0.0)


func _said(part: String) -> bool:
	for line: String in _hud()._log_lines:
		if part in line:
			return true
	return false


func _verb() -> String:
	return str((_scene.call("verb_target") as Dictionary).get("verb", ""))


func test_f_out_and_in_in_the_hub_and_a_level_down() -> String:
	for depth: int in [0, 1]:
		await _open(depth)
		_key(KEY_F)
		await _settle()
		if not _out() or _walkers()._own == null or _walkers().camera.target != _walkers()._own:
			return _finish("F did not get out and follow the walker at depth %d: %s" % [depth, _hud()._log_lines])
		if _said(CoopWalkers.NOT_HERE):
			return _finish("The mine still says it cannot be left")
		_scene.set("_hub_near", {})
		if _verb() != "Get in rover":
			return _finish("No boarding prompt on foot at depth %d: %s" % [depth, _verb()])
		_key(KEY_F)
		await _settle()
		if _out() or _walkers()._own != null:
			return _finish("F did not get back in at depth %d" % depth)
		_finish("")
	return ""


func test_prompts_follow_the_walker_not_the_parked_tractor() -> String:
	await _open(0)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var prompts: Dictionary = {
		MineDepth.crate_position(): "Buy a prop",
		MineDepth.fan_crate_position(): "Buy a fan",
		MineDepth.sign_position(): "Read the sign",
		MineCrawl.hub_position(): "Climb into the crawlspace",
		VentMaze.hub_position(): "Climb into the vent maze",
	}
	for there: Vector3 in prompts:
		# The tractor is right there: the prompt must still wait for the walker.
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, there)
		_rover().global_position = there
		_walk_to(there + FAR)
		if _verb().begins_with(str(prompts[there]).substr(0, 8)):
			return _finish("%s prompt came from the tractor, not the walker" % prompts[there])
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, there + FAR * 2.0)
		_rover().global_position = there + FAR * 2.0
		_walk_to(there)
		if not _verb().begins_with(str(prompts[there]).substr(0, 8)):
			return _finish("No %s prompt for the walker (got %s)" % [prompts[there], _verb()])
	return _finish("")


func test_the_crate_is_bought_from_the_walker_with_e() -> String:
	await _open(0)
	GameState.crystal_ore = 100
	_key(KEY_F)
	await _settle()
	var crate: Vector3 = MineDepth.crate_position()
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, crate + FAR * 2.0)
	_rover().global_position = crate + FAR * 2.0
	_walk_to(crate)
	var before: int = GameState.mine_props
	_key(KEY_E)
	await _settle()
	if GameState.mine_props != before + MineDepth.PROPS_PER_BUY:
		return _finish("E at the crate on foot did not buy: %s" % [_hud()._log_lines])
	if _said("too far"):
		return _finish("A walker beside the crate was told it is too far")
	return _finish("")


func test_the_tunnel_mouth_tells_a_walker_to_get_back_in() -> String:
	await _open(0)
	_key(KEY_F)
	await _settle()
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT + FAR * 2.0)
	_rover().global_position = GameState.TUNNEL_EXIT + FAR * 2.0
	_walk_to(GameState.TUNNEL_EXIT)
	if _verb() != "":
		return _finish("At the mouth a walker is offered no drive out: %s" % _verb())
	if not _said("get back in the rover"):
		return _finish("A walker at the mouth is not told to get back in: %s" % [_hud()._log_lines])
	_hud()._log_lines.clear()
	var place: Array = GameState.player_places[GameState.local_player_id]
	_key(KEY_E)
	await _settle()
	if not _said(CoopWalkers.REFUSAL) or SceneSwitcher.is_busy() or GameState.player_places[GameState.local_player_id] != place or not _out():
		return _finish("E at the mouth on foot must only say to get in: %s" % [_hud()._log_lines])
	return _finish("")


func test_a_tractor_parked_on_a_walker_still_lets_them_back_in() -> String:
	await _open(0)
	_key(KEY_F)
	await _settle()
	var walkers: TunnelWalkers = _walkers()
	var at: Vector3 = walkers._own.global_position
	# A friend parks right on top of the walker.
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	_rover().global_position = at
	walkers.set_physics_process(false)
	var walker: TunnelWalker = walkers._own as TunnelWalker
	walker.set_physics_process(false)
	walker.walk(Vector3.ZERO, 1.0 / 60.0)
	if walker.global_position.distance_to(at) < 0.3 or not walkers.rover_in_reach():
		return _finish("The walker was not moved aside and left in reach (%.2f m)" % walker.global_position.distance_to(at))
	_walk_to(walker.global_position)
	_key(KEY_F)
	await _settle()
	if _out():
		return _finish("Could not get back in from beside a tractor parked on the walker")
	return _finish("")
