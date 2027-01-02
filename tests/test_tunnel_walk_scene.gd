extends RefCounted
## Exercise the scene's actual input paths, the real tunnel rock and the trip rover.

const TunnelsScene: PackedScene = preload("res://scenes/basalt_tunnels.tscn")
const ZONE: String = ZoneDepth.ZONE
const DRIVE_ACTIONS: Array[StringName] = [&"rover_forward", &"rover_reverse", &"rover_steer_left", &"rover_steer_right", &"walk_run"]
var _saved: Dictionary
var _scene: Node
var _paused: bool
var _input_blocked: bool
var _keys: Dictionary
var _outside: String
var _layout: Array
var _arrival: Array
var _guest: bool
var _remote: Callable
## Never sent: an answer that does not come.
@warning_ignore("unused_signal")
signal _never


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open(depth: int = 0, zone: String = ZONE, world: int = 0, days: float = 0.0) -> Node:
	_saved = SaveGame.snapshot()
	_paused = GameClock.paused
	_input_blocked = RoverController.input_blocked
	_outside = SceneSwitcher.outside
	_layout = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	_arrival = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	_keys = {}
	_guest = FarmCommands.guest
	_remote = FarmCommands.remote
	for action: StringName in DRIVE_ACTIONS:
		_keys[action] = Input.get_action_strength(action)
		Input.action_release(action)
	GameClock.paused = true
	GameClock.elapsed_days = days
	RoverController.input_blocked = false
	ZoneDepth.arrive_pending = false
	GameState.new_farm()
	GameState.set_world_seed(world)
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	GameState.player_places[GameState.local_player_id] = [zone, depth]
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = ZoneDepth.rebuild_pose(null, depth, GameState.world_seed, GameClock.get_day_index(), zone)
	ZoneDepth.follow(depth, GameState.world_seed, GameClock.get_day_index(), zone, GameState.basalt_cleared)
	_scene = TunnelsScene.instantiate() if zone == ZONE else (load(SceneSwitcher.scene_for_zone(zone)) as PackedScene).instantiate()
	_tree().root.add_child(_scene)
	await _tree().physics_frame
	await _tree().physics_frame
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
	RoverController.input_blocked = _input_blocked
	SceneSwitcher.outside = _outside
	ZoneDepth.set_local(_layout[0], _layout[1], _layout[2])
	ZoneDepth.arrive_at = _arrival[0]
	ZoneDepth.arrive_pending = _arrival[1]
	ZoneDepth.arrive_from = _arrival[2]
	for action: StringName in DRIVE_ACTIONS:
		if float(_keys[action]) > 0.0:
			Input.action_press(action, _keys[action])
		else:
			Input.action_release(action)
	return problem


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	_scene.call("_unhandled_input", event)


func _pad_up() -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_UP
	event.pressed = true
	_scene.call("_unhandled_input", event)


func _walkers() -> TunnelWalkers:
	return _scene.get("_walkers") as TunnelWalkers


func _rover() -> RoverController:
	return _scene.get("_rover") as RoverController


func _hud() -> FieldPhoneHUD:
	return _scene.get("_hud") as FieldPhoneHUD


func _said(line: String) -> bool:
	return _hud()._log_lines.has(PlayerText.glue(PlayerText.clean(line)))


## How many lines on this phone say that the player is aboard again.
func _aboard_lines() -> int:
	var count: int = 0
	for line: String in _hud()._log_lines:
		if "back aboard" in line or "before you could get out" in line:
			count += 1
	return count


func _out() -> bool:
	return CoopWalkers.is_in_zone(GameState.local_player_id, ZONE)


func _settle() -> void:
	await _tree().physics_frame
	await _tree().physics_frame


func test_f_out_in_and_camera_at_each_depth() -> String:
	for depth: int in [0, 1, ZoneDepth.MAX_DEPTH]:
		await _open(depth)
		_key(KEY_F)
		await _settle()
		var walkers: TunnelWalkers = _walkers()
		if not _out() or walkers._own == null or walkers.camera.target != walkers._own:
			return _finish("F did not get out and follow the walker at depth %d: %s" % [depth, _hud()._log_lines])
		# When E has a target it takes priority over boarding.
		_scene.set("_hub_near", {})
		var verb: Dictionary = _scene.call("verb_target")
		if verb.get("action") != &"get_out_in" or verb.get("verb") != "Get in rover":
			return _finish("The walker's boarding prompt is missing")
		var at: Vector3 = walkers._own.global_position
		walkers._own.global_position += Vector3.RIGHT * (CoopWalkers.REACH_M * 2.0)
		if not (_scene.call("verb_target") as Dictionary).is_empty():
			return _finish("The rover must be in reach to offer boarding")
		walkers._own.global_position = at
		_key(KEY_F)
		await _settle()
		if _out() or walkers._own != null or walkers.camera.target != _rover():
			return _finish("F did not board and follow the rover at depth %d" % depth)
		_finish("")
	return ""


func test_on_foot_e_uses_the_walker_and_drive_keys_walk() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var pad: ParkingPad = _scene.get("_exit_pad")
	pad.rover_inside = true
	var rack: Vector3 = LavaHub.rack_position() + Vector3.BACK * 2.0
	CoopWalkers.moved(rack, 0.0, 0.0)
	_scene.call("_process", 0.0)
	if _scene.call("verb_target").get("verb") != _scene.VERB_RACK:
		return _finish("The rack beside the walker wins over the tractor on the pad")
	GameState.quest_state["beacon_run"] = {"done": -1, "steps_done": []}
	_key(KEY_E)
	if not _scene.get("_holding_beacon") or SceneSwitcher.is_busy():
		return _finish("E must take a beacon on foot")
	pad.rover_inside = false
	CoopWalkers.moved(_walkers()._own.global_position, 0.0, 0.0)
	var lights: bool = GameState.rover_lights
	if _hud()._lights_label.text != "SUIT LAMP: OFF":
		return _finish("Getting out should show the suit lamp before the first press.")
	_key(KEY_L)
	if not _scene.call("_lamp_on") or lights != GameState.rover_lights or _hud()._lights_label.text != "SUIT LAMP: ON":
		return _finish("L on foot switches only the suit lamp")
	_key(KEY_L)
	if _scene.call("_lamp_on") or lights != GameState.rover_lights or _hud()._lights_label.text != "SUIT LAMP: OFF":
		return _finish("L again turns the suit lamp off: " + _hud()._lights_label.text)
	for key: Key in [KEY_G, KEY_H, KEY_R, KEY_SPACE]:
		_hud()._log_lines.clear()
		_key(key)
		if not _said(CoopWalkers.REFUSAL) or lights != GameState.rover_lights:
			return _finish("Rover key %s did not refuse" % OS.get_keycode_string(key))
	var rover_at: Vector3 = _rover().global_position
	var walker: Walker = _walkers()._own
	var before: Vector3 = walker.global_position
	Input.action_press(&"rover_forward")
	for index: int in 12:
		await _tree().physics_frame
	Input.action_release(&"rover_forward")
	var rover_m: float = rover_at.distance_to(_rover().global_position)
	var walker_m: float = before.distance_to(walker.global_position)
	if not CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id)).is_equal_approx(walker.global_position):
		return _finish("The walker did not report its step")
	if rover_m > 0.05 or walker_m < 0.1:
		return _finish("Drive keys must walk and leave the rover parked (rover %.2f m, walker %.2f m)" % [rover_m, walker_m])
	return _finish("")


func test_flat_rover_and_pad_lights_or_board() -> String:
	await _open()
	GameState.rover_fuel[GameState.TUNNEL_ROVER] = 0.0
	var lights: bool = GameState.rover_lights
	_pad_up()
	if _out() or lights == GameState.rover_lights:
		return _finish("D-pad up aboard must toggle the lights")
	var menu: ActionsMenuUI = _scene.find_child("ActionsMenuUI", true, false) as ActionsMenuUI
	# The menu's synthetic action must choose getting out even though up on a
	# physical pad switches lights.
	if menu == null:
		for candidate: Node in _tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
			if candidate is ActionsMenuUI:
				menu = candidate as ActionsMenuUI
				break
	if menu == null:
		return _finish("The tunnels have no actions menu")
	var found: bool = false
	for row: Dictionary in menu.rows():
		if row["action"] == &"get_out_in" and row["label"] == "Get out of the rover, or back in":
			found = true
	if not found:
		return _finish("Missing get-out row in the tunnel actions menu")
	menu.open()
	menu._pick(&"get_out_in")
	await _tree().process_frame
	await _tree().process_frame
	Input.flush_buffered_events()
	await _settle()
	if not _out():
		return _finish("A flat rover must allow getting out through the pad menu: %s" % _hud()._log_lines)
	lights = GameState.rover_lights
	_pad_up()
	await _settle()
	if _out() or lights != GameState.rover_lights:
		return _finish("D-pad up on foot must board the flat rover")
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("F must allow getting out of a flat rover")
	_key(KEY_F)
	await _settle()
	if _out():
		return _finish("F must allow boarding a flat rover")
	return _finish("")


func test_panel_ignores_f_and_other_zones_let_you_out() -> String:
	await _open()
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	_scene.add_child(panel)
	_key(KEY_F)
	if _out():
		return _finish("F got out through a panel")
	_finish("")
	for zone: String in [OlympusDepth.ZONE, PolarDepth.ZONE, VallesDepth.ZONE]:
		await _open(0, zone)
		_hud()._log_lines.clear()
		if not &"get_out_in" in (_scene.call("_menu_actions") as Array):
			return _finish("No get out row in the menu in %s" % zone)
		_key(KEY_F)
		await _settle()
		if _said(CoopWalkers.NOT_HERE) or not CoopWalkers.is_in_zone(GameState.local_player_id, zone):
			return _finish("F must get out in %s" % zone)
		_key(KEY_F)
		await _settle()
		if CoopWalkers.is_out(GameState.local_player_id):
			return _finish("F must get back in in %s" % zone)
		var lights: bool = GameState.rover_lights
		_pad_up()
		if lights == GameState.rover_lights:
			return _finish("D-pad up must switch the lights in %s" % zone)
		_finish("")
	return ""


func test_friends_only_here_and_host_pose_correction() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var walkers: TunnelWalkers = _walkers()
	var pose: Array = CoopWalkers.pose_of(GameState.local_player_id).duplicate()
	CoopWalkers.in_zone["same"] = {"zone": ZONE, "depth": 0, "pose": pose}
	CoopWalkers.in_zone["below"] = {"zone": ZONE, "depth": 1, "pose": pose}
	CoopWalkers.in_zone["elsewhere"] = {"zone": IceDepth.ZONE, "depth": 0, "pose": pose}
	walkers._process(0.1)
	if not walkers._friends.has("same") or walkers._friends.has("below") or walkers._friends.has("elsewhere"):
		return _finish("Friends drawn at the wrong depth")
	CoopWalkers.in_zone.erase("same")
	CoopWalkers.in_zone.erase("below")
	CoopWalkers.in_zone.erase("elsewhere")
	var before: Vector3 = walkers._own.global_position
	var corrected: Vector3 = before + Vector3.FORWARD * 0.25
	CoopWalkers.in_zone[GameState.local_player_id]["pose"] = [corrected.x, 0.0, corrected.z, 0.0, 0.0]
	walkers._physics_process(0.0)
	if walkers._own.global_position.distance_to(corrected) > 0.01:
		return _finish("The own walker ignored the host pose")
	return _finish("")


## Slice 1283: on foot where they stood, with the rover parked where it was.
func test_save_while_on_foot_loads_on_foot() -> String:
	return await _save_on_foot(false)


## A save from before slice 1283 holds no place on foot.
func test_older_save_while_on_foot_loads_aboard() -> String:
	return await _save_on_foot(true)


func _save_on_foot(older: bool) -> String:
	await _open()
	# A load that always returns the rover to its start must fail here.
	_rover().global_position.z -= 0.75
	await _settle()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var actual: Vector3 = _rover().global_position
	_tree().current_scene = _scene
	var stood: Vector3 = CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id))
	var saved: Dictionary = SaveGame.snapshot()
	if older:
		saved.erase("foot_pose")
		saved.erase("zone_foot")
	var problem: String = SaveGame.restore(saved)
	var loaded_out: bool = _out()
	if loaded_out and CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id)).distance_to(stood) > 0.05:
		return _finish("The load stood the player somewhere else")
	_scene.call("_process", 0.0)
	var told: int = _aboard_lines()
	_tree().current_scene = null
	_scene.free()
	_scene = null
	if told != 0:
		return _finish("A load says nothing of getting back aboard")
	if problem != "" or SaveGame.open_scene != SceneSwitcher.TUNNELS_SCENE or loaded_out == older or GameState.parked_rover_transform(GameState.TUNNEL_ROVER).origin.distance_to(actual) > 0.05:
		return _finish("Save must load %s with the rover at its parked position: %s" % ["aboard" if older else "on foot", problem])
	_scene = TunnelsScene.instantiate()
	_tree().root.add_child(_scene)
	await _settle()
	if _rover().global_position.distance_to(actual) > 0.05:
		return _finish("Reloaded scene did not restore the parked rover")
	if older and (_out() or _walkers()._own != null):
		return _finish("Reloaded scene put a walker beside an older save's rover")
	if not older and (not _out() or _walkers()._own == null or _walkers()._own.global_position.distance_to(stood) > 0.1):
		return _finish("Reloaded scene did not stand the player where they were")
	return _finish("")


## Find a clear start facing a real box, then walk into it and require a slide contact
## with that very body. Recovery alone cannot satisfy the collision assertion.
func _hits_body(walker: TunnelWalker, body: PhysicsBody3D, shape: CollisionShape3D) -> bool:
	var box: BoxShape3D = shape.shape as BoxShape3D
	if box == null:
		return false
	var middle: Vector3 = shape.global_position
	middle.y = 0.0
	await _tree().physics_frame
	for axis: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var extent: float = box.size.x * 0.5 if axis.x != 0.0 else box.size.z * 0.5
		var start: Vector3 = middle + axis * (extent + 0.8)
		if not TunnelWalker.clear_on_floor(walker.get_world_3d().direct_space_state, walker.grid, start, true):
			continue
		walker.global_position = start
		for step: int in 16:
			walker.walk(-axis, 1.0 / 60.0)
			for contact: int in walker.get_slide_collision_count():
				if walker.get_slide_collision(contact).get_collider() == body:
					return true
	return false


func test_real_rock_low_piece_rover_and_prop_stop_a_walker_and_recover() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var walkers: TunnelWalkers = _walkers()
	var walker: TunnelWalker = walkers._own as TunnelWalker
	walkers.set_physics_process(false)
	walker.set_physics_process(false)
	var good: Vector3 = walker.global_position
	walker.walk(Vector3.ZERO, 1.0 / 60.0)
	var rock: TunnelRock = _rover().get_parent().get_node("Rock") as TunnelRock
	var wall: StaticBody3D
	for body: Node in rock.get_children():
		if body is StaticBody3D and str(body.name).begins_with("Rock"):
			wall = body as StaticBody3D
			break
	if wall == null:
		return _finish("No real rock wall")
	walker.global_position = Vector3(wall.global_position.x, 0.0, wall.global_position.z)
	walker.walk(Vector3.ZERO, 1.0 / 60.0)
	if walker.global_position.distance_to(good) > 0.05:
		return _finish("Walker did not recover its last floor spot")
	for invalid: Vector3 in [good - Vector3.UP * 0.2, Vector3(999.0, 0.0, 999.0), _rover().global_position]:
		walker.global_position = invalid
		walker.walk(Vector3.ZERO, 1.0 / 60.0)
		if walker.global_position.distance_to(good) > 0.05:
			return _finish("Walker did not recover from %s" % invalid)
	walker._last_good = Vector3.INF
	walker.global_position = Vector3(wall.global_position.x, 0.0, wall.global_position.z)
	walker.walk(Vector3.ZERO, 1.0 / 60.0)
	if not walkers.rover_in_reach() or not TunnelWalker.clear_on_floor(walker.get_world_3d().direct_space_state, walker.grid, walker.global_position, true):
		return _finish("Without a last good spot, recover beside the rover")
	if not await _hits_body(walker, _rover(), _rover().get_node("CollisionShape3D") as CollisionShape3D):
		return _finish("Walker did not collide with the rover")
	var rack: Node3D = _rover().get_parent().find_child("BeaconRack", true, false) as Node3D
	var prop: StaticBody3D
	for child: Node in rack.get_children():
		if child is StaticBody3D:
			prop = child as StaticBody3D
			break
	if prop == null or not await _hits_body(walker, prop, prop.get_child(0) as CollisionShape3D):
		return _finish("Walker did not collide with the beacon rack")
	var high_hit: bool = false
	var low_hit: bool = false
	for body: Node in rock.get_children():
		if not body is StaticBody3D:
			continue
		var name_text: String = str(body.name)
		if not high_hit and name_text.begins_with("Rock"):
			high_hit = await _hits_body(walker, body as StaticBody3D, body.get_child(0) as CollisionShape3D)
		if not low_hit and name_text.begins_with("Low"):
			low_hit = await _hits_body(walker, body as StaticBody3D, body.get_child(0) as CollisionShape3D)
		if high_hit and low_hit:
			break
	return _finish("" if high_hit and low_hit else "Missing real rock or low-piece collision")


func test_hot_vent_waits_for_boarding() -> String:
	await _open(1)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var vents: Array = _scene.get("_vents")
	if vents.is_empty():
		return _finish("No vent in the test layout")
	var vent: Dictionary = vents[0]
	while not ZoneHazards.is_hot(vent, GameClock.elapsed_days):
		GameClock.elapsed_days += 1.0 / 1440.0
	var at: Vector3 = TunnelRock.at(vent["cell"])
	_rover().global_position = at
	GameState.park_rover(GameState.TUNNEL_ROVER, _rover().global_transform)
	var walker: Walker = _walkers()._own
	var side: Vector3 = _walkers().clear_spot()
	if not side.is_finite():
		return _finish("No room beside the vent")
	walker.global_position = side
	CoopWalkers.moved(side, 0.0, 0.0)
	GameState.zone_heat_trip = false
	_scene.call("_process", 0.0)
	if GameState.zone_heat_trip or str(_scene.get("_in_vent")) != "":
		return _finish("Vent triggered with a walker on foot")
	_key(KEY_F)
	_scene.call("_process", 0.0)
	if _out() or not GameState.zone_heat_trip:
		return _finish("Vent was not judged again after boarding")
	return _finish("")


func test_rover_departure_returns_walker_once() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	# An outside driver changes the depth. The ordinary place signal must begin
	# a rebuild, but keep this test's scene until we have inspected its log.
	_tree().current_scene = _scene
	GameState.rover_depth = 1
	GameState.player_places[GameState.local_player_id] = [ZONE, 1]
	GameState.park_rover(GameState.TUNNEL_ROVER, ZoneDepth.pose_for_depth(1, ZONE))
	GameState.rover_place_changed.emit()
	var line: String = "The rover moved. You are back aboard."
	var problem: String = ""
	if _out() or not SceneSwitcher.is_busy():
		problem = "External depth change did not board the walker and begin a rebuild"
	if SceneSwitcher.is_busy():
		await SceneSwitcher.swap_finished
		_scene = _tree().current_scene
	_tree().current_scene = null
	if _out() or (_scene.get("_walkers") as TunnelWalkers)._own != null:
		problem = "A walker lingered after rebuilding"
	if not _said(line) or _hud()._log_lines.count(line) != 1:
		problem = "The rebuilt phone did not report the return aboard once"
	if problem != "":
		return _finish(problem)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out after rebuilding: %s" % _hud()._log_lines)
	_hud()._log_lines.clear()
	GameState.rover_zone = ""
	GameState.player_places[GameState.local_player_id] = [ZonePresence.FARM, 0]
	GameState.rover_place_changed.emit()
	await _settle()
	if _out() or _walkers()._own != null or not _said(line) or _hud()._log_lines.count(line) != 1:
		return _finish("Leaving the tunnels must also return the walker aboard once")
	return _finish("")


func test_scene_exit_clears_the_local_zone_walker() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	_scene.free()
	_scene = null
	return _finish("Zone walker survived leaving the scene" if _out() else "")


func test_hub_prop_colliders_only_block_tunnel_walkers() -> String:
	await _open()
	var world: Node = _rover().get_parent()
	if _rover().collision_mask & TunnelWalker.PROP_LAYER != 0 or Walker.MASK & TunnelWalker.PROP_LAYER != 0:
		return _finish("Prop layer must be exclusive to tunnel walkers")
	for prop_name: String in ["BeaconRack", "NoticeBoard", "Lift"]:
		var prop: Node = world.find_child(prop_name, true, false)
		var bodies: Array[Node] = prop.find_children("*", "StaticBody3D", true, false)
		if bodies.is_empty():
			return _finish("%s must have a solid prop collider" % prop_name)
		for body: Node in bodies:
			if (body as StaticBody3D).collision_layer != TunnelWalker.PROP_LAYER:
				return _finish("%s collider must be walker-only" % prop_name)
	var camp: CampProps = world.find_child("Camp", true, false) as CampProps
	if camp == null or camp._tent_body == null or camp._tent_body.collision_layer != 0:
		return _finish("The closed camp's tent must leave bare floor")
	GameState.open_camp(ZONE)
	await _tree().process_frame
	await _tree().process_frame
	if camp._tent_body.collision_layer != TunnelWalker.PROP_LAYER:
		return _finish("The opened camp's tent must block tunnel walkers")
	GameState.camps_open.erase(ZONE)
	GameState.camps_changed.emit()
	await _tree().process_frame
	await _tree().process_frame
	if camp._tent_body.collision_layer != 0:
		return _finish("The closed camp must remove its tent collider")
	return _finish("")


const FLOOD_STEP_M: float = 0.5


## Lattice points (finer than the walker, 0.6 m across) in `window` where a walker stands
## clear of the colliders in `mask`. One reused query: the whole map was too slow.
func _clear_points(grid: PackedStringArray, hub: bool, window: Rect2, mask: int) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _rover().get_world_3d().direct_space_state
	var shape: CapsuleShape3D = Walker.capsule()
	shape.radius -= 0.01
	shape.height -= 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = mask
	var clear: Dictionary = {}
	for x: int in range(floori(window.position.x / FLOOD_STEP_M), ceili(window.end.x / FLOOD_STEP_M) + 1):
		for z: int in range(floori(window.position.y / FLOOD_STEP_M), ceili(window.end.y / FLOOD_STEP_M) + 1):
			var spot := Vector3(x * FLOOD_STEP_M, 0.0, z * FLOOD_STEP_M)
			if not TunnelRock.holds_in(grid, spot) or (hub and TunnelRock.in_deep(spot)):
				continue
			query.transform.origin = Vector3(spot.x, Walker.TALL_M * 0.5, spot.z)
			if space.intersect_shape(query, 1).is_empty():
				clear[Vector2i(x, z)] = true
	return clear


static func _flood(clear: Dictionary, first: Vector2i) -> Dictionary:
	var seen: Dictionary = {first: true}
	var todo: Array[Vector2i] = [first]
	while not todo.is_empty():
		var here: Vector2i = todo.pop_back()
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = here + way
			if clear.has(next) and not seen.has(next):
				seen[next] = true
				todo.append(next)
	return seen


## The prop box's footprint on the floor, from its corners.
static func _footprint(body: StaticBody3D) -> Rect2:
	var collider: CollisionShape3D = body.get_child(0) as CollisionShape3D
	var half: Vector3 = (collider.shape as BoxShape3D).size * 0.5
	var first: Vector3 = collider.global_transform * Vector3(-half.x, 0.0, -half.z)
	var rect := Rect2(Vector2(first.x, first.z), Vector2.ZERO)
	for corner: Vector3 in [Vector3(half.x, 0.0, -half.z), Vector3(-half.x, 0.0, half.z), Vector3(half.x, 0.0, half.z)]:
		var point: Vector3 = collider.global_transform * corner
		rect = rect.expand(Vector2(point.x, point.z))
	return rect


## With the camp's tent up, round every walker-only prop collider (out to a cell beyond
## it) each patch of floor a walker could cross without the props is still one patch with
## them: no prop seals a corridor or traps the walker in a pocket.
func test_props_do_not_seal_or_trap_at_any_depth() -> String:
	for depth: int in [0, 1, ZoneDepth.MAX_DEPTH]:
		await _open(depth)
		GameState.open_camp(ZONE)
		await _settle()
		var grid: PackedStringArray = _walkers().grid
		var hub: bool = depth == 0
		var props: int = 0
		for node: Node in _rover().get_parent().find_children("*", "StaticBody3D", true, false):
			var body: StaticBody3D = node as StaticBody3D
			if body.collision_layer != TunnelWalker.PROP_LAYER:
				continue
			props += 1
			var window: Rect2 = _footprint(body).grow(TunnelRock.CELL_M)
			var bare: Dictionary = _clear_points(grid, hub, window, Walker.MASK)
			var solid: Dictionary = _clear_points(grid, hub, window, TunnelWalker.TUNNEL_MASK)
			var judged: Dictionary = {}
			for point: Vector2i in solid:
				if judged.has(point):
					continue
				var across: Dictionary = _flood(bare, point)
				var still: Dictionary = _flood(solid, point)
				for other: Vector2i in across:
					if solid.has(other) and not still.has(other):
						return _finish("%s cuts off floor at %s at depth %d" % [body.get_parent().name, Vector2(other) * FLOOD_STEP_M, depth])
				judged.merge(still)
		if hub and props < 4:
			return _finish("The hub has only %d prop colliders" % props)
		_finish("")
	return ""


## Opens the scene the last one would be rebuilt as.
func _reopen(depth: int) -> void:
	ZoneDepth.follow(depth, GameState.world_seed, GameClock.get_day_index(), ZONE, GameState.basalt_cleared)
	_scene = TunnelsScene.instantiate()
	_tree().root.add_child(_scene)


func test_a_stale_aboard_notice_is_never_said_later() -> String:
	await _open()
	_key(KEY_F)
	GameState.rover_depth = 1
	_scene.call("_check_walker_return")
	if _out() or _aboard_lines() != 0 or _scene.get("_notice") == "":
		return _finish("A notice waits for the rebuild")
	# The scene goes without its rebuild: the player left for elsewhere.
	_scene.free()
	if not CoopWalkers.carried_notice.is_empty():
		return _finish("Only a rebuild carries the notice on")
	GameState.rover_depth = 0
	_reopen(0)
	if _aboard_lines() != 0:
		return _finish("A later visit must not hear the old notice")
	# A rebuild was under way, and a load came before its scene.
	_scene.set("_notice", "You are back aboard.")
	_scene.set("_rebuilding", true)
	_scene.free()
	if CoopWalkers.carried_notice.is_empty():
		return _finish("A rebuild carries the notice")
	GameState.farm_loaded.emit()
	if not CoopWalkers.carried_notice.is_empty():
		return _finish("A load drops the notice")
	# One for another depth is not said, nor kept.
	CoopWalkers.carried_notice = { "zone": ZONE, "depth": 1, "text": "You are back aboard." }
	_reopen(0)
	if _aboard_lines() != 0 or not CoopWalkers.carried_notice.is_empty():
		return _finish("A notice for another depth is dropped")
	return _finish("")


func test_put_back_aboard_is_said_once_with_its_cause() -> String:
	await _open()
	_key(KEY_F)
	_scene.call("_process", 0.0)
	CoopWalkers._go_in(GameState.local_player_id)
	_scene.call("_process", 0.0)
	_scene.call("_process", 0.0)
	if not _said("You are back aboard.") or _aboard_lines() != 1:
		return _finish("Put aboard by the host is said once: %s" % _hud()._log_lines)
	_hud()._log_lines.clear()
	_key(KEY_F)
	_key(KEY_F)
	_scene.call("_process", 0.0)
	if _out() or _aboard_lines() != 0:
		return _finish("The player's own F needs no notice")
	# The hub is not rebuilt on a new day, so they stay standing there and nothing is said (slice 1283).
	_key(KEY_F)
	_scene.call("_process", 0.0)
	_hud()._log_lines.clear()
	var stood: Vector3 = CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id))
	GameClock.elapsed_days += 1.0
	CoopWalkers.prune_zone()
	_scene.call("_process", 0.0)
	_scene.call("_process", 0.0)
	if not _out() or CoopWalkers.spot(CoopWalkers.pose_of(GameState.local_player_id)).distance_to(stood) > 0.05 or _aboard_lines() != 0:
		return _finish("A new day at the camp leaves them standing: %s" % _hud()._log_lines)
	# Somewhere nobody can stand that morning, they are put aboard.
	CoopWalkers.in_zone[GameState.local_player_id]["pose"] = [500.0, 0.0, 500.0, 0.0, 0.0]
	GameClock.elapsed_days += 1.0
	CoopWalkers.prune_zone()
	_scene.call("_process", 0.0)
	_scene.call("_process", 0.0)
	if _out() or not _said("A new day. You are back aboard.") or _aboard_lines() != 1:
		return _finish("A new day is said once: %s" % _hud()._log_lines)
	# A guest hears the host's word before its clock: it waits for the day.
	_hud()._log_lines.clear()
	_key(KEY_F)
	_scene.call("_process", 0.0)
	CoopWalkers._go_in(GameState.local_player_id)
	FarmCommands.guest = true
	_scene.call("_check_walker_return")
	var early: int = _aboard_lines()
	GameClock.elapsed_days += 1.0
	_scene.call("_check_walker_return")
	FarmCommands.guest = false
	if early != 0 or not _said("A new day. You are back aboard.") or _aboard_lines() != 1:
		return _finish("A guest's notice waits for the new day")
	_finish("")
	# A level down is rebuilt for the day: the new phone says it.
	await _open(1)
	_key(KEY_F)
	if not _out():
		return _finish("Could not get out a level down")
	GameClock.elapsed_days += 1.0
	CoopWalkers.prune_zone()
	_scene.call("_check_walker_return")
	if _aboard_lines() != 0:
		return _finish("The phone about to go does not say it")
	_scene.set("_rebuilding", true)
	ZoneDepth.follow(1, GameState.world_seed, GameClock.get_day_index(), ZONE, GameState.basalt_cleared)
	_scene.free()
	_reopen(1)
	if not _said("A new day. You are back aboard.") or _aboard_lines() != 1:
		return _finish("The rebuilt phone says the new day once: %s" % _hud()._log_lines)
	return _finish("")


func test_a_rover_that_moves_before_the_answer_and_an_answer_to_no_scene() -> String:
	await _open()
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		GameState.rover_zone = ""
		return ""
	_key(KEY_F)
	_scene.call("_check_walker_return")
	if _out() or not _said("ROVER: The rover moved before you could get out.") or _aboard_lines() != 1:
		return _finish("The rover moved first, said once: %s" % _hud()._log_lines)
	GameState.rover_zone = ZONE
	FarmCommands.remote = func(_action: StringName, _arguments: Array) -> Variant:
		await _never
		return ""
	_key(KEY_F)
	if not CoopWalkers.asking:
		return _finish("The request waits for its answer")
	_scene.free()
	return _finish("A scene that goes must not leave its request open" if CoopWalkers.asking else "")


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	_scene.call("_unhandled_input", event)


func test_phone_buttons_and_menu_rows_on_foot() -> String:
	await _open()
	GameState.job_board.append(GameState._job_templates()[0].duplicate(true))
	var offers: int = GameState.job_board.size()
	_key(KEY_F)
	if not _out():
		return _finish("Could not get out")
	var presses: Dictionary = {
		"DOME": func() -> void: _hud().enter_dome_pressed.emit(),
		"ACCEPT JOB": func() -> void: _hud().accept_job_pressed.emit(0),
		"ZERO": func() -> void: _hud().zero_steering_pressed.emit(),
		"SPOOL": func() -> void: _hud().slot_spool_pressed.emit(),
		"accept_job_1": _press.bind(&"accept_job_1"),
		"install_spool": _press.bind(&"install_spool"),
	}
	for what: String in presses:
		_hud()._log_lines.clear()
		(presses[what] as Callable).call()
		if _hud()._log_lines.size() != 1 or not _said(CoopWalkers.REFUSAL):
			return _finish("%s on foot must only refuse: %s" % [what, _hud()._log_lines])
		if SceneSwitcher.is_busy() or SceneSwitcher._airlock_pending or GameState.job_board.size() != offers or not _out():
			return _finish("%s on foot must do nothing" % what)
	# Plain panels are not the rover's. What the Loom asks of one, the host refuses.
	for row: StringName in ActionsMenuUI.tunnel_actions():
		if row in ActionsMenuUI.JOB_ACTIONS or row == &"install_spool":
			continue
		_hud()._log_lines.clear()
		_press(row)
		if _said(CoopWalkers.REFUSAL):
			return _finish("%s must stay usable on foot" % row)
	if FarmCommands.execute(GameState.local_player_id, &"set_rover_route", [GameState.TUNNEL_ROVER, []]) != CoopWalkers.REFUSAL:
		return _finish("A route from the Loom is refused on foot")
	return _finish("")


func test_lights_follow_the_lamp_in_use() -> String:
	await _open()
	GameState.rover_lights = false
	GameState.rover_lights_changed.emit()
	CoopWalkers.suit_lamps[GameState.local_player_id] = true
	_key(KEY_F)
	await _settle()
	_scene.call("_process", 0.0)
	if not _out() or _hud()._lights_label.text != "SUIT LAMP: ON":
		return _finish("Getting out did not show the suit lamp.")
	_key(KEY_F)
	await _settle()
	_scene.call("_process", 0.0)
	if _out() or _hud()._lights_label.text != "LIGHTS: LOW":
		return _finish("Boarding did not show the rover lights.")
	return _finish("")


func test_a_locked_seam_gives_way_to_the_vent_sample() -> String:
	await _open(1)
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out.")
	GameState.trip_on_foot = true
	var vent: Dictionary = _scene.get("_vents")[0]
	var at: Vector3 = TunnelRock.at(vent.cell)
	var seams: Array[Dictionary] = _scene.get("_seams")
	seams.append({"kind": "seam", "cell": vent.cell + Vector2i.RIGHT, "id": "d1_seam2", "node": HandMining.NODES.lava_crawl[1]})
	ZoneDepth.local_layout.finds = []
	_walkers()._own.global_position = at
	CoopWalkers.moved(at, 0.0, 0.0)
	_scene.call("_process", 0.0)
	var sample: String = ZoneHazards.sample_id(1, vent.id)
	if _scene.verb_target().get("verb") != "Take a vent sample" or _scene.get("_hub_near").get("id") != sample:
		return _finish("The seam hid the sample.")
	_key(KEY_E)
	await _settle()
	return _finish("" if sample in _scene.call("_taken_today") else "E did not take the sample.")
