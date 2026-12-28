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


func _open(depth: int = 0, seed_value: int = 0, lent: bool = false) -> Node:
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
	GameState.set_world_seed(seed_value)
	GameState.rover_zone = MINE
	GameState.rover_depth = depth
	GameState.rover_lent = lent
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
		MineDepth.fan_crate_position(): "Buy a fan (%d CR)" % MineDepth.FAN_COST_CREDITS,
		MineDepth.sign_position(): "Read the sign",
		MineCrawl.hub_position(): "Climb into the crawlspace",
		VentMaze.hub_position(): "Climb into the vent maze",
	}
	for there: Vector3 in prompts:
		# The tractor is right there: the prompt must still wait for the walker.
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, there)
		_rover().global_position = there
		_walk_to(there + FAR)
		if _verb() == str(prompts[there]):
			return _finish("%s prompt came from the tractor, not the walker" % prompts[there])
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, there + FAR * 2.0)
		_rover().global_position = there + FAR * 2.0
		_walk_to(there)
		if _verb() != str(prompts[there]):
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
	# A real gate trip lends the rover (rover_lent); a field rover is not lent. Both count.
	for lent: bool in [true, false]:
		var problem: String = await _mouth(lent)
		if problem != "":
			return problem
	return ""


func _mouth(lent: bool) -> String:
	await _open(0, 0, lent)
	_key(KEY_F)
	await _settle()
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT + FAR * 2.0)
	_rover().global_position = GameState.TUNNEL_EXIT + FAR * 2.0
	_walk_to(GameState.TUNNEL_EXIT)
	if _verb() != "":
		return _finish("lent=%s: at the mouth a walker is offered no drive out: %s" % [lent, _verb()])
	if not _said("get back in the rover"):
		return _finish("lent=%s: a walker at the mouth is not told to get back in: %s" % [lent, _hud()._log_lines])
	_hud()._log_lines.clear()
	var place: Array = GameState.player_places[GameState.local_player_id]
	_key(KEY_E)
	await _settle()
	if not _said(CoopWalkers.REFUSAL) or SceneSwitcher.is_busy() or GameState.player_places[GameState.local_player_id] != place or not _out():
		return _finish("lent=%s: E at the mouth on foot must only say to get in: %s" % [lent, _hud()._log_lines])
	return _finish("")


func test_a_walker_at_the_gate_beside_the_rover_can_still_get_in() -> String:
	for lent: bool in [true, false]:
		await _open(0, 0, lent)
		_key(KEY_F)
		await _settle()
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT)
		_rover().global_position = GameState.TUNNEL_EXIT
		_walk_to(GameState.TUNNEL_EXIT)
		_key(KEY_F)
		await _settle()
		if _out():
			return _finish("lent=%s: a walker at the gate beside the rover could not get in" % lent)
		_finish("")
	return ""


func test_a_tractor_parked_on_a_walker_still_lets_them_back_in() -> String:
	await _open(0)
	_key(KEY_F)
	await _settle()
	var walkers: TunnelWalkers = _walkers()
	var at: Vector3 = walkers._own.global_position
	# A friend parks right on top of the walker.
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	_rover().global_position = at
	if not walkers.rover_in_reach():
		return _finish("A walker under a parked tractor is out of reach of it")
	_walk_to(at)
	_key(KEY_F)
	await _settle()
	if _out():
		return _finish("Could not get back in from beside a tractor parked on the walker")
	return _finish("")


## A world whose depth 1 has bad air today, or -1.
func _air_world() -> int:
	for world: int in 400:
		if not (MineDepth.layout(world, 1, GameClock.get_day_index()).get("bad_air", {}) as Dictionary).is_empty():
			return world
	return -1


func test_the_bad_air_sound_follows_the_walker_not_the_tractor() -> String:
	var world: int = _air_world()
	if world < 0:
		return "No bad air at depth 1 in 400 worlds"
	await _open(1, world)
	var pocket: Dictionary = ZoneDepth.local_layout["bad_air"]
	var inside: Vector3 = MineDepth.pocket_position(pocket)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var ambience: MineAmbience = _scene.get("_ambience") as MineAmbience
	if ambience == null:
		return _finish("No mine ambience")
	_rover().global_position = inside
	_walk_to(inside + FAR * 4.0)
	if not MineDepth.in_pocket(ZoneDepth.local_layout, inside) or ambience._in_bad_air:
		return _finish("The tractor in the pocket made the walker's air bad")
	_rover().global_position = inside + FAR * 4.0
	_walk_to(inside)
	if not ambience._in_bad_air:
		return _finish("A walker in the pocket did not get the bad air")
	return _finish("")


func test_the_mine_has_no_pool_for_the_walker_to_keep_out_of() -> String:
	for depth: int in [0, 1]:
		await _open(depth)
		_key(KEY_F)
		await _settle()
		var walkers: TunnelWalkers = _walkers()
		if walkers._has_pool() or (walkers._own as TunnelWalker).hub:
			return _finish("The mine's walker keeps out of the tubes' pool at depth %d" % depth)
		_finish("")
	return ""


func test_a_hub_verb_beside_the_parked_tractor_is_not_drawn_over_the_tank_prompts() -> String:
	await _open(0)
	_key(KEY_F)
	await _settle()
	# The place of the picture: the walker at the spawn beside the tractor near the way down.
	_walk_to(_walkers()._own.global_position)
	var main: VerbPrompt = _scene.get("_verb_prompt") as VerbPrompt
	# Labels take their size at the next layout pass; a box of no size cannot overlap anything.
	_scene.call("_update_verb_prompt")
	await _tree().process_frame
	await _tree().process_frame
	_scene.call("_update_verb_prompt")
	await _tree().process_frame
	await _tree().process_frame
	if not main.visible or main.text != VerbPrompt.text_for("Go down"):
		return _finish("The way down is not offered beside the parked tractor: %s '%s'" % [_verb(), main.text])
	var shown: int = 0
	for name: String in ["_fuel_prompt", "_dip_prompt", "_calibrate_prompt"]:
		var other: VerbPrompt = _scene.get(name) as VerbPrompt
		if not other.visible:
			continue
		shown += 1
		if other.size.y < 10.0 or main.size.y < 10.0:
			return _finish("%s or the main prompt has no size yet (%s, %s)" % [name, other.size, main.size])
		# Screen y grows downward: the way down sits wholly below this tank prompt.
		if main.position.y < other.position.y + other.size.y:
			return _finish("%s ends at %.0f but the verb starts at %.0f: drawn over it" % [name, other.position.y + other.size.y, main.position.y])
	if shown == 0:
		return _finish("No tank prompt was offered to check against")
	return _finish("")


func test_mine_seams_switch_prompt_and_disappear_for_both_players() -> String:
	await _open(1)
	var seams: Array[Dictionary] = _scene.get("_seams")
	var props: ZoneDepthProps = _scene.get("_depth_props")
	if seams.size() != 3:
		return _finish("Missing seams from the tractor")
	var start: Vector3 = _rover().global_position
	var at: Vector3 = TunnelRock.at(seams[0].cell)
	_rover().global_position = at
	_scene.call("_process", 0.0)
	if _verb() != "Get out to mine this" or _scene.verb_target().action != &"get_out_in":
		return _finish("Wrong tractor prompt. " + _verb())
	_rover().global_position = start
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	_walk_to(at)
	if _verb() != "Mine the seam":
		return _finish("Wrong walker prompt. " + _verb())
	var charges: Array = ZoneDepth.local_layout.charges
	ZoneDepth.local_layout.charges = [{"id": "c0", "cell": seams[0].cell, "safe": false}]
	var hazard: Dictionary = _scene.call("_mine_near")
	ZoneDepth.local_layout.charges = charges
	if hazard.get("kind") != ColonyMine.CHARGE:
		return _finish("A seam hid the charge prompt")
	_key(KEY_E)
	await _settle()
	if props.find_node(seams[0].id).visible or not _said("You mined the seam."):
		return _finish("Mining did not hide the seam or tell the walker")
	GameState.finds_taken = ZoneDepth.with_taken(GameState.finds_taken, MINE, GameClock.get_day_index(), seams[1].id)
	GameState.finds_changed.emit()
	return _finish("A friend's seam stayed visible" if props.find_node(seams[1].id).visible else "")
