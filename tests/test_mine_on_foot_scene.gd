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


## A world with bad air at depth 1 on the day _open uses, or -1.
func _air_world() -> int:
	for world: int in 400:
		if not (MineDepth.layout(world, 1, 1).get("bad_air", {}) as Dictionary).is_empty():
			return world
	return -1


func test_bad_air_dims_only_headlights_in_the_pocket() -> String:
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
	var lights := _rover().get_node("Headlights") as RoverLights
	_rover().global_position = inside
	_walk_to(inside + FAR * 4.0)
	if not is_equal_approx(lights.depth_dim_multiplier, MineAmbience.combined_lamp_multiplier(1, true)):
		return _finish("The parked rover in bad air kept full lights.")
	_rover().global_position = inside + FAR * 4.0
	_walk_to(inside)
	if not is_equal_approx(lights.depth_dim_multiplier, MineAmbience.combined_lamp_multiplier(1)):
		return _finish("The walker dimmed a rover outside the pocket.")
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


## A real press, through the window, not a call on the scene.
func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		_tree().root.push_input(event)
	await _settle()


func _park(at: Vector3) -> void:
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	_rover().global_position = at


func _seam(index: int) -> Dictionary:
	return (_scene.get("_seams") as Array[Dictionary])[index]


func _walk_up_to_seam(cell: Vector2i, prompt: String) -> String:
	var walker: Walker = _walkers()._own
	var at := TunnelRock.at(cell)
	# Two cells back along the passage, out of reach, then on foot up to the seam.
	var from := Vector3.INF
	for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var cells: Array = [cell + way, cell + way * 2]
		if cells.all(func(step: Vector2i) -> bool: return not HandMining._rock_at(ZoneDepth.local_layout.grid, step)):
			from = TunnelRock.at(cells[1])
	if not from.is_finite():
		return "No open passage to the seam in this world"
	_walk_to(from)
	if _verb() == prompt:
		return "%s is offered from %.1f m" % [prompt, from.distance_to(at)]
	var keys := Vector2(walker.camera.global_basis.x.dot((at - from).normalized()), 0.0)
	var back := Vector3(walker.camera.global_basis.z.x, 0.0, walker.camera.global_basis.z.z).normalized()
	keys.y = back.dot((at - from).normalized())
	var held: Dictionary = {&"rover_steer_left": -keys.x, &"rover_steer_right": keys.x, &"rover_forward": -keys.y, &"rover_reverse": keys.y}
	for action: StringName in held:
		if held[action] > 0.02:
			Input.action_press(action, held[action])
	for frame: int in 400:
		await _tree().physics_frame
		if walker.global_position.distance_to(at) < 0.6:
			break
	for action: StringName in held:
		Input.action_release(action)
	await _settle()
	var gap: float = walker.global_position.distance_to(at)
	if gap > 0.8:
		return "Something stopped the walker %.1f m from the middle of the seam's place" % gap
	return ""


func test_a_walker_walks_up_to_a_seam_and_mines_it_with_real_keys() -> String:
	await _open(1, 0, true)
	await _press(KEY_F)
	if not _out():
		return _finish("F through the window did not get out")
	var problem: String = await _walk_up_to_seam(_seam(0).cell, "Mine the seam")
	if problem != "":
		return _finish(problem)
	var stone: int = GameState.stone
	await _press(KEY_E)
	if GameState.stone != stone + 2 or not _said("You mined the seam."):
		return _finish("E did not mine the seam: %s" % [_hud()._log_lines])
	await _press(KEY_E)
	return _finish("" if GameState.stone == stone + 2 else "The same seam paid twice")


func test_a_seam_out_of_your_league_gives_a_reason_and_no_key() -> String:
	await _open(2)
	_key(KEY_F)
	await _settle()
	_walk_to(TunnelRock.at(_seam(2).cell))
	var target: Dictionary = _scene.verb_target()
	if target.get("verb") != "Requires Hand Mining 16." or target.get("action") != &"":
		return _finish("Wrong reason, or a key beside it: %s" % target)
	_walk_to(TunnelRock.at(_seam(0).cell))
	return _finish("" if _scene.verb_target().get("action", &"interact") != &"" else "A seam that can be mined lost its key")


func test_walking_to_overlapping_hazards_at_a_locked_seam() -> String:
	await _open(2)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not walk to the hazards.")
	var cell: Vector2i = _seam(2).cell
	var layout := ZoneDepth.local_layout.duplicate()
	ZoneDepth.local_layout = layout
	layout.rockfalls = [{"id": "r0", "cell": cell, "shored": false}]
	layout.bad_air = {"id": "a0", "cell": cell, "cleared": false}
	layout.charges = [{"id": "c0", "cell": cell, "safe": false}]
	var problem: String = await _walk_up_to_seam(cell, "Shore it up")
	if problem != "":
		return _finish(problem)
	_scene.call("_process", 0.0)
	if _verb() != "Shore it up" or _scene.verb_target().get("action") != &"interact":
		return _finish("A rockfall should come first at the seam. Got " + _verb())
	layout.rockfalls[0].shored = true
	_scene.call("_process", 0.0)
	if _verb() != "Run a fan (%d held)" % GameState.mine_fans or _scene.verb_target().get("action") != &"interact":
		return _finish("Bad air should come before the charge. Got " + _verb())
	layout.bad_air.cleared = true
	_scene.call("_process", 0.0)
	if _verb() != "Make the old charge safe":
		return _finish("The charge should come before the locked seam. Got " + _verb())
	layout.charges[0].safe = true
	_scene.call("_process", 0.0)
	var target: Dictionary = _scene.verb_target()
	if target.get("verb") != "Requires Hand Mining 16." or target.get("action") != &"":
		return _finish("Expected the locked seam without a key. Got %s" % target)
	return _finish("")


func test_a_seam_you_cannot_mine_hides_nothing_you_can_use() -> String:
	await _open(3)
	var layout: Dictionary = ZoneDepth.local_layout
	var old: Array = layout.finds
	var at: Vector3 = TunnelRock.at(_seam(2).cell)
	var beside: Vector2i = _seam(2).cell
	var find: Dictionary = old[0].duplicate()
	find.cell = beside
	# A find at the same place: the seam is listed last, so stand the walker nearer to the seam.
	for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if not HandMining._rock_at(layout.grid, beside + way):
			find.cell = beside + way
	layout.finds = [find]
	var start: Vector3 = _rover().global_position
	_park(at)
	_scene.call("_process", 0.0)
	var aboard: Dictionary = _scene.call("_mine_near")
	_park(start)
	_key(KEY_F)
	await _settle()
	_walk_to(at)
	var on_foot: Dictionary = _scene.call("_mine_near")
	layout.finds = old
	if aboard.get("id") != find.id:
		return _finish("From the tractor a seam hides a find in reach: %s" % aboard)
	if on_foot.get("id") != find.id:
		return _finish("A seam that cannot be mined yet hides a find: %s" % on_foot)
	return _finish("")


func test_a_seam_from_the_tractor_leaves_the_lift_and_the_tow() -> String:
	await _open(3)
	var seam: Dictionary = _seam(0)
	var cell: Vector2i = seam.cell
	var finds: Array = ZoneDepth.local_layout.finds
	ZoneDepth.local_layout.finds = []
	# No drawn seam is this near a lift: put one there, as the scene would see it.
	var lift: Vector3 = ZoneDepth.lift_position(3)
	_park(lift)
	var grid: PackedStringArray = ZoneDepth.local_layout.grid
	for y: int in grid.size():
		for x: int in grid[y].length():
			if TunnelRock.at_in(grid, Vector2i(x, y)).distance_to(lift) < 1.0:
				seam.cell = Vector2i(x, y)
	_scene.call("_process", 0.0)
	var near_lift: Dictionary = _scene.call("_mine_near")
	seam.cell = cell
	_park(TunnelRock.at(cell))
	_scene.call("_process", 0.0)
	var hint: String = _verb()
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
	_scene.call("_process", 0.0)
	var flat: String = _verb()
	ZoneDepth.local_layout.finds = finds
	if near_lift.get("kind", "") in ["", "seam"]:
		return _finish("From the tractor a seam hides the lift: %s" % near_lift)
	if hint != "Get out to mine this":
		return _finish("No hint from the tractor: " + hint)
	if not flat.begins_with("Call tow"):
		return _finish("An empty tractor beside a seam cannot call a tow: " + flat)
	return _finish("")


func test_the_way_out_named_on_a_pad_is_the_menu() -> String:
	await _open(1)
	_park(TunnelRock.at(_seam(0).cell))
	_scene.call("_process", 0.0)
	var device: Controls.Device = Controls.last_device
	var present: bool = Controls.pad_present_override
	Controls.pad_present_override = true
	Controls.last_device = Controls.Device.PAD
	var pad: Dictionary = _scene.verb_target()
	Controls.last_device = device
	Controls.pad_present_override = present
	if pad.get("verb") != "[LB + RB] Get out to mine this" or pad.get("action") != &"":
		return _finish("On a pad the hint names a button that only works the lights: %s" % pad)
	return _finish("")


func test_dust_and_dark_keep_off_a_seam_until_it_is_mined() -> String:
	await _open(1)
	var at: Vector3 = TunnelRock.at(_seam(0).cell)
	var before: bool = at in (_scene.call("_mood_spots") as Array)
	GameState.finds_taken = ZoneDepth.with_taken(GameState.finds_taken, MINE, GameClock.get_day_index(), _seam(0).id)
	var after: bool = at in (_scene.call("_mood_spots") as Array)
	return _finish("" if before and not after else "Kept clear before %s, after %s" % [before, after])


func test_a_new_day_brings_the_seams_back_for_a_walker() -> String:
	await _open(1)
	_key(KEY_F)
	await _settle()
	_walk_to(TunnelRock.at(_seam(0).cell))
	_key(KEY_E)
	await _settle()
	var yesterday: String = _seam(0).id
	var day: int = GameClock.get_day_index()
	GameClock.elapsed_days += 1.0
	ZoneDepth.follow(1, GameState.world_seed, day + 1, MINE, GameState.basalt_cleared)
	_scene.free()
	_scene = MineScene.instantiate()
	_tree().root.add_child(_scene)
	await _settle()
	for index: int in 3:
		if not (_scene.get("_depth_props") as ZoneDepthProps).find_node(_seam(index).id).visible:
			return _finish("Seam %d is still empty the next day" % index)
	var stone: int = GameState.stone
	if (await FarmCommands.request(&"take_find", [yesterday, day])) == "" or GameState.stone != stone:
		return _finish("Yesterday's seam paid today")
	return _finish("")


func test_bad_air_lockout_removes_the_seam_key_until_expiry() -> String:
	await _open(1)
	_key(KEY_F)
	await _settle()
	var until: float = GameClock.elapsed_days + MineDepth.BAD_AIR_LOCKOUT_MIN / 1440.0
	GameState.bad_air_until[GameState.local_player_id] = until
	_walk_to(TunnelRock.at(_seam(0).cell))
	var target: Dictionary = _scene.verb_target()
	if target.get("action") != &"" or target.get("verb") != MineDepth.lockout_problem(until, GameClock.elapsed_days):
		return _finish("The seam still offered a key during lockout: %s" % target)
	# The blocked seam gives way to an ordinary find one cell farther away.
	var finds: Array = ZoneDepth.local_layout.finds
	var find: Dictionary = finds[0].duplicate()
	find.cell = _seam(0).cell + Vector2i.RIGHT
	ZoneDepth.local_layout.finds = [find]
	_scene.call("_process", 0.0)
	var nearby: Dictionary = _scene.get("_hub_near")
	target = _scene.verb_target()
	if nearby.get("id") != find.id or target.get("action") != &"" or target.get("verb") != MineDepth.lockout_problem(until, GameClock.elapsed_days):
		return _finish("Wrong find prompt during lockout: %s, %s" % [nearby, target])
	var sent: Array[StringName] = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> String:
		sent.append(action)
		return "Still locked."
	_key(KEY_E)
	FarmCommands.guest = _guest
	FarmCommands.remote = _remote
	if &"take_find" in sent:
		return _finish("A locked find still sent a request.")
	GameClock.elapsed_days = until
	_scene.call("_process", 0.0)
	target = _scene.verb_target()
	if target.get("action") != &"interact" or target.get("verb") != "Mine the seam":
		return _finish("The seam stayed locked: %s" % target)
	GameState.finds_taken = ZoneDepth.with_taken(GameState.finds_taken, MINE, GameClock.get_day_index(), _seam(0).id)
	_scene.call("_process", 0.0)
	target = _scene.verb_target()
	ZoneDepth.local_layout.finds = finds
	if target.get("action") != &"interact" or target.get("verb") != ColonyMine.VERB_FIND:
		return _finish("The ordinary find stayed locked: %s" % target)
	return _finish("")


func test_a_nearer_locked_seam_leaves_a_mineable_seam_in_reach() -> String:
	await _open(1)
	_key(KEY_F)
	await _settle()
	var locked := _seam(2)
	var stone := _seam(0)
	# Keep the walker on a clear tile, between two seams two cells apart.
	var cell: Vector2i = stone.cell
	locked.cell = cell + Vector2i.RIGHT
	stone.cell = cell + Vector2i.LEFT
	_walk_to(TunnelRock.at(cell) + Vector3.RIGHT * 0.5)
	var found: Dictionary = _scene.get("_hub_near")
	if found.get("id") != stone.id or _verb() != "Mine the seam" or _scene.verb_target().get("action") != &"interact":
		return _finish("A locked seam hid the stone: %s, %s" % [found, _verb()])
	return _finish("")
