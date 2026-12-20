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


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _open(depth: int = 0, zone: String = ZONE) -> Node:
	_saved = SaveGame.snapshot()
	_paused = GameClock.paused
	_input_blocked = RoverController.input_blocked
	_outside = SceneSwitcher.outside
	_layout = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	_arrival = [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	_keys = {}
	for action: StringName in DRIVE_ACTIONS:
		_keys[action] = Input.get_action_strength(action)
		Input.action_release(action)
	GameClock.paused = true
	GameClock.elapsed_days = 0.0
	RoverController.input_blocked = false
	ZoneDepth.arrive_pending = false
	GameState.new_farm()
	GameState.set_world_seed(0)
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


func test_on_foot_e_and_dig_refuse_and_drive_keys_walk() -> String:
	await _open()
	_key(KEY_F)
	await _settle()
	if not _out():
		return _finish("Could not get out")
	var pad: ParkingPad = _scene.get("_exit_pad")
	pad.rover_inside = true
	_hud()._log_lines.clear()
	_key(KEY_E)
	if not _said(CoopWalkers.REFUSAL) or SceneSwitcher.is_busy():
		return _finish("E operated the exit from on foot")
	pad.rover_inside = false
	_scene.set("_hub_near", {"kind": "hatch", "id": ""})
	_hud()._log_lines.clear()
	_key(KEY_E)
	if not _said(CoopWalkers.REFUSAL) or GameState.rover_depth != 0:
		return _finish("E operated the way down from on foot")
	var lights: bool = GameState.rover_lights
	for key: Key in [KEY_G, KEY_H, KEY_L, KEY_R, KEY_SPACE]:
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
	GameState.rover_battery[GameState.TUNNEL_ROVER] = 0.0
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
	if _out():
		return _finish("F must allow boarding a flat rover")
	return _finish("")


func test_panel_ignores_f_and_other_zones_refuse() -> String:
	await _open()
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	_scene.add_child(panel)
	_key(KEY_F)
	if _out():
		return _finish("F got out through a panel")
	_finish("")
	for zone: String in [IceDepth.ZONE, OlympusDepth.ZONE, MineDepth.ZONE, AquiferDepth.ZONE, PolarDepth.ZONE, VallesDepth.ZONE]:
		await _open(0, zone)
		_hud()._log_lines.clear()
		_key(KEY_F)
		if not _said(CoopWalkers.NOT_HERE) or CoopWalkers.is_out(GameState.local_player_id) or _walkers() != null or &"get_out_in" in (_scene.call("_menu_actions") as Array):
			return _finish("F must refuse in %s" % zone)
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


func test_save_while_on_foot_loads_aboard() -> String:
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
	var saved: Dictionary = SaveGame.snapshot()
	var problem: String = SaveGame.restore(saved)
	var loaded_out: bool = _out()
	_tree().current_scene = null
	_scene.free()
	_scene = null
	if problem != "" or SaveGame.open_scene != SceneSwitcher.TUNNELS_SCENE or loaded_out or GameState.parked_rover_transform(GameState.TUNNEL_ROVER).origin.distance_to(actual) > 0.05:
		return _finish("Save must load aboard at the rover's parked position: " + problem)
	_scene = TunnelsScene.instantiate()
	_tree().root.add_child(_scene)
	await _settle()
	if _walkers()._own != null or _rover().global_position.distance_to(actual) > 0.05:
		return _finish("Reloaded scene did not restore the parked rover with no walker")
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
		await SceneSwitcher.scene_swapped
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
