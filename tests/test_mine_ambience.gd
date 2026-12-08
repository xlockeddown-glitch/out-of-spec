extends RefCounted
## Colony Mine depth ambience (slice 175): lamp dimming and dust motes grow
## with depth, stay above a readable floor, respect reduced-effects, add no
## collision or lights, and stay out of saves and network state.

const SEED: int = 424242


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _has_forbidden_node(node: Node) -> bool:
	if node is CollisionObject3D or node is Light3D or node is GPUParticles3D:
		return true
	for child: Node in node.get_children():
		if _has_forbidden_node(child):
			return true
	return false


func _save_state() -> Dictionary:
	return {
		"rover_zone": GameState.rover_zone,
		"rover_depth": GameState.rover_depth,
		"rover_lent": GameState.rover_lent,
		"rover_lights": GameState.rover_lights,
		"world_seed": GameState.world_seed,
		"local_zone": ZoneDepth.local_zone,
		"local_depth": ZoneDepth.local_depth,
		"local_layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_pending": ZoneDepth.arrive_pending,
	}


func _restore_state(saved: Dictionary) -> void:
	GameState.rover_zone = str(saved["rover_zone"])
	GameState.rover_depth = int(saved["rover_depth"])
	GameState.rover_lent = bool(saved["rover_lent"])
	GameState.rover_lights = bool(saved["rover_lights"])
	GameState.world_seed = int(saved["world_seed"])
	ZoneDepth.local_zone = str(saved["local_zone"])
	ZoneDepth.local_depth = int(saved["local_depth"])
	ZoneDepth.local_layout = (saved["local_layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_pending = bool(saved["arrive_pending"])


func test_strength_dimming_and_dust_grow_with_depth() -> String:
	if not is_equal_approx(MineAmbience.strength_at_depth(0), 0.0):
		return "Hub strength_at_depth(0) should be 0.0"
	if not is_equal_approx(MineAmbience.lamp_dim_multiplier(0), 1.0):
		return "Hub lamp_dim_multiplier(0) should be 1.0"
	if MineAmbience.dust_count(0) != 0:
		return "Hub dust_count(0) should be 0"

	for d: int in range(1, MineDepth.MAX_DEPTH + 1):
		if MineAmbience.strength_at_depth(d) <= MineAmbience.strength_at_depth(d - 1):
			return "strength_at_depth did not grow at depth %d" % d
		if MineAmbience.lamp_dim_multiplier(d) >= MineAmbience.lamp_dim_multiplier(d - 1):
			return "lamp_dim_multiplier did not dim further at depth %d" % d
		if MineAmbience.dust_count(d) <= MineAmbience.dust_count(d - 1):
			return "dust_count did not grow at depth %d" % d
		if MineAmbience.dust_count(d) > MineAmbience.MAX_DUST_COUNT:
			return "dust_count exceeded low-end budget at depth %d" % d
	return ""


func test_lamp_never_dims_below_readable_floor() -> String:
	if MineAmbience.LAMP_DIM_FLOOR < 0.5:
		return "LAMP_DIM_FLOOR is below 0.5"
	for d: int in range(0, MineDepth.MAX_DEPTH + 5):
		var mult: float = MineAmbience.lamp_dim_multiplier(d)
		if mult < MineAmbience.LAMP_DIM_FLOOR:
			return "lamp_dim_multiplier(%d) fell below floor: %f" % [d, mult]

	var slot := ModelSlot.new()
	var lights := RoverLights.new()
	lights.model_slot = slot
	_root().add_child(slot)
	_root().add_child(lights)
	lights.depth_dim_multiplier = MineAmbience.lamp_dim_multiplier(MineDepth.MAX_DEPTH)
	var problem: String = ""
	var spots: int = 0
	for child: Node in lights.get_children():
		if child is SpotLight3D:
			spots += 1
			var energy: float = (child as SpotLight3D).light_energy
			var want: float = RoverLights.ENERGY * MineAmbience.lamp_dim_multiplier(MineDepth.MAX_DEPTH)
			if not is_equal_approx(energy, want) or energy < RoverLights.ENERGY * MineAmbience.LAMP_DIM_FLOOR - 0.001:
				problem = "SpotLight3D energy %f should equal ENERGY * multiplier %f" % [energy, want]
	if spots == 0:
		problem = "RoverLights created no SpotLight3D children"
	lights.depth_dim_multiplier = 1.0
	for child: Node in lights.get_children():
		if child is SpotLight3D and not is_equal_approx((child as SpotLight3D).light_energy, RoverLights.ENERGY):
			problem = "Resetting the multiplier to 1.0 did not restore full energy"
	_free(lights)
	_free(slot)
	return problem


func test_multiplier_set_before_add_child_applies() -> String:
	var slot := ModelSlot.new()
	var lights := RoverLights.new()
	lights.model_slot = slot
	lights.depth_dim_multiplier = 0.7
	_root().add_child(slot)
	_root().add_child(lights)
	var problem: String = ""
	var spots: int = 0
	for child: Node in lights.get_children():
		if child is SpotLight3D:
			spots += 1
			if not is_equal_approx((child as SpotLight3D).light_energy, RoverLights.ENERGY * 0.7):
				problem = "Multiplier set before _ready was not applied to the beams"
	if spots == 0:
		problem = "No beams created"
	_free(lights)
	_free(slot)
	return problem


func _lit_rig(depth: int) -> Dictionary:
	var slot := ModelSlot.new()
	var lights := RoverLights.new()
	lights.model_slot = slot
	_root().add_child(slot)
	_root().add_child(lights)
	var ambience := MineAmbience.new()
	_root().add_child(ambience)
	ambience.apply(depth, lights)
	return {"slot": slot, "lights": lights, "ambience": ambience}


func test_dust_follows_headlights_and_stops_when_hidden() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	var dust := ambience.get_node("DustMotes") as CPUParticles3D
	var problem: String = ""
	lights.visible = true
	lights.global_position = Vector3(10.0, 0.0, -5.0)
	ambience._process(0.016)
	if not dust.emitting:
		problem = "Dust should emit with lit headlights"
	elif not dust.global_position.is_equal_approx(lights.to_global(MineAmbience.DUST_AHEAD_OFFSET)):
		problem = "Dust did not follow the headlights"
	else:
		lights.visible = false
		ambience._process(0.016)
		if dust.emitting:
			problem = "Dust kept emitting with the lights off"
	_free(ambience)
	_free(lights)
	_free(rig["slot"])
	return problem


func test_freed_headlights_stop_dust_without_error() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var ambience: MineAmbience = rig["ambience"]
	var dust := ambience.get_node("DustMotes") as CPUParticles3D
	_free(rig["lights"])
	_free(rig["slot"])
	ambience._process(0.016)
	ambience._process(0.016)
	var problem: String = "" if not dust.emitting else "Dust kept emitting after the headlights were freed"
	_free(ambience)
	return problem


func test_dust_amount_stable_across_frames() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var ambience: MineAmbience = rig["ambience"]
	var dust := ambience.get_node("DustMotes") as CPUParticles3D
	var want: int = MineAmbience.dust_count(MineDepth.MAX_DEPTH)
	var problem: String = ""
	for i: int in 5:
		ambience._process(0.016)
		if dust.amount != want:
			problem = "Dust amount %d != %d on frame %d" % [dust.amount, want, i]
	_free(ambience)
	_free(rig["lights"])
	_free(rig["slot"])
	return problem


func test_multiplier_restored_on_exit_and_swap() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	var problem: String = ""
	if is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Multiplier was not applied"
	else:
		var slot2 := ModelSlot.new()
		var lights2 := RoverLights.new()
		lights2.model_slot = slot2
		_root().add_child(slot2)
		_root().add_child(lights2)
		ambience.apply(MineDepth.MAX_DEPTH, lights2)
		if not is_equal_approx(lights.depth_dim_multiplier, 1.0):
			problem = "Old headlights kept the dim after a swap"
		elif is_equal_approx(lights2.depth_dim_multiplier, 1.0):
			problem = "New headlights were not dimmed"
		_root().remove_child(ambience)
		if not is_equal_approx(lights2.depth_dim_multiplier, 1.0):
			problem = "Multiplier not restored when the ambience left the tree"
		_free(lights2)
		_free(slot2)
	ambience.free()
	_free(lights)
	_free(rig["slot"])
	return problem


func test_reduced_effects_turns_dust_off() -> String:
	var prev_settings_path: String = GameSettings.path
	GameSettings.path = "user://test_mine_dust_off.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var result: String = _reduced_effects_turns_dust_off()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_settings_path
	GameSettings.reset()
	return result


func _reduced_effects_turns_dust_off() -> String:
	for d: int in range(0, MineDepth.MAX_DEPTH + 1):
		if MineAmbience.dust_count(d, true) != 0:
			return "dust_count(%d, true) must be 0 when reduced_effects is enabled" % d

	var ambience := MineAmbience.new()
	_root().add_child(ambience)
	var slot := ModelSlot.new()
	var lights := RoverLights.new()
	lights.model_slot = slot
	_root().add_child(slot)
	_root().add_child(lights)
	ambience.apply(MineDepth.MAX_DEPTH, lights)
	var dust := ambience.get_node_or_null("DustMotes") as CPUParticles3D
	var problem: String = ""
	if dust == null:
		problem = "MineAmbience missing DustMotes CPUParticles3D"
	elif not dust.emitting:
		problem = "DustMotes did not emit at depth %d with reduced_effects off" % MineDepth.MAX_DEPTH
	else:
		ambience.set_reduced_effects(true)
		if dust.emitting:
			problem = "DustMotes kept emitting when reduced_effects was turned on"
	_free(ambience)
	_free(lights)
	_free(slot)
	return problem


func test_colony_mine_applies_ambience_without_collision_or_lights() -> String:
	var saved: Dictionary = _save_state()
	var problem: String = ""
	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var day: int = GameClock.get_day_index()

	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_lent = true
	GameState.rover_lights = true

	for depth: int in [0, 1, MineDepth.MAX_DEPTH]:
		GameState.rover_depth = depth
		ZoneDepth.local_zone = MineDepth.ZONE
		ZoneDepth.local_depth = depth
		ZoneDepth.local_layout = MineDepth.layout(SEED, depth, day) if depth > 0 else {}
		var scene: ColonyMine = packed.instantiate() as ColonyMine
		_root().add_child(scene)
		var world: Node3D = scene.get_node("WorldView/WorldViewport/World") as Node3D
		var ambience: MineAmbience = world.get_node_or_null("MineAmbience") as MineAmbience
		var headlights: RoverLights = world.get_node("Rover/Headlights") as RoverLights
		var expected_dim: float = MineAmbience.lamp_dim_multiplier(depth)
		if ambience == null:
			problem = "ColonyMine missing MineAmbience at depth %d" % depth
		elif _has_forbidden_node(ambience):
			problem = "MineAmbience added collision, Light3D, or GPUParticles3D at depth %d" % depth
		elif world.get_children().filter(func(n: Node) -> bool: return n is MineAmbience).size() != 1:
			problem = "Expected exactly one MineAmbience at depth %d" % depth
		elif not is_equal_approx(headlights.depth_dim_multiplier, expected_dim):
			problem = "Headlights depth_dim_multiplier mismatch at depth %d: got %f, expected %f" % [
				depth, headlights.depth_dim_multiplier, expected_dim]
		if problem == "":
			for child: Node in headlights.get_children():
				if child is SpotLight3D and not is_equal_approx((child as SpotLight3D).light_energy, RoverLights.ENERGY * expected_dim):
					problem = "Beam energy not dimmed at depth %d" % depth
		_free(scene)
		if problem != "":
			break

	_restore_state(saved)
	return problem


func test_nothing_in_saves_or_network_state() -> String:
	var saved: Dictionary = _save_state()
	var before: String = JSON.stringify(GameState.farm_to_dict())
	var protocol_before: int = CoopSession.PROTOCOL

	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var day: int = GameClock.get_day_index()
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_lent = true
	GameState.rover_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_zone = MineDepth.ZONE
	ZoneDepth.local_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_layout = MineDepth.layout(SEED, MineDepth.MAX_DEPTH, day)
	var before_snap: String = JSON.stringify(SaveGame.snapshot()["farm"])
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(scene)
	var after_snap: String = JSON.stringify(SaveGame.snapshot()["farm"])
	var after: String = JSON.stringify(GameState.farm_to_dict())
	_free(scene)
	_restore_state(saved)

	if before_snap != after_snap:
		return "Building the mine ambience changed the save snapshot"
	if before == "" or after == "":
		return "farm_to_dict produced nothing"
	if protocol_before != CoopSession.PROTOCOL:
		return "CoopSession.PROTOCOL changed"
	return ""


func test_lamp_dim_reapplied_on_reentry() -> String:
	var saved: Dictionary = _save_state()
	var prev_settings_path: String = GameSettings.path
	GameSettings.path = "user://test_mine_ambience_reentry.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()

	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	var expected_dim: float = MineAmbience.lamp_dim_multiplier(MineDepth.MAX_DEPTH)
	var problem: String = ""

	_root().remove_child(ambience)
	if not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Exiting tree should restore headlights to 1.0"
	else:
		_root().add_child(ambience)
		if not is_equal_approx(lights.depth_dim_multiplier, expected_dim):
			problem = "Re-entering tree did not re-apply lamp dim: got %f, expected %f" % [
				lights.depth_dim_multiplier, expected_dim]
	_free(ambience)
	_free(lights)
	_free(rig["slot"])

	if problem == "":
		var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
		var day: int = GameClock.get_day_index()
		GameState.world_seed = SEED
		GameState.rover_zone = MineDepth.ZONE
		GameState.rover_lent = true
		GameState.rover_lights = true
		GameState.rover_depth = MineDepth.MAX_DEPTH
		ZoneDepth.local_zone = MineDepth.ZONE
		ZoneDepth.local_depth = MineDepth.MAX_DEPTH
		ZoneDepth.local_layout = MineDepth.layout(SEED, MineDepth.MAX_DEPTH, day)
		for pass_idx: int in 2:
			var scene: ColonyMine = packed.instantiate() as ColonyMine
			_root().add_child(scene)
			var hl: RoverLights = scene.get_node("WorldView/WorldViewport/World/Rover/Headlights") as RoverLights
			if not is_equal_approx(hl.depth_dim_multiplier, expected_dim):
				problem = "ColonyMine entry %d did not apply lamp dim: got %f, expected %f" % [
					pass_idx + 1, hl.depth_dim_multiplier, expected_dim]
			_free(scene)
			if problem != "":
				break

	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_settings_path
	GameSettings.reset()
	_restore_state(saved)
	return problem


func test_game_settings_reduced_effects_applies_to_colony_mine() -> String:
	var saved: Dictionary = _save_state()
	var prev_settings_path: String = GameSettings.path
	GameSettings.path = "user://test_mine_ambience_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings.set_reduced_effects(true)

	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var day: int = GameClock.get_day_index()
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_lent = true
	GameState.rover_lights = true
	GameState.rover_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_zone = MineDepth.ZONE
	ZoneDepth.local_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_layout = MineDepth.layout(SEED, MineDepth.MAX_DEPTH, day)
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(scene)

	var world: Node3D = scene.get_node("WorldView/WorldViewport/World") as Node3D
	var dust: CPUParticles3D = world.get_node("MineAmbience/DustMotes") as CPUParticles3D
	var problem: String = ""
	if dust.emitting:
		problem = "DustMotes should not emit on entry when GameSettings.reduced_effects is true"
	else:
		GameSettings.set_reduced_effects(false)
		if not dust.emitting:
			problem = "DustMotes did not start emitting when GameSettings.reduced_effects changed to false"
		else:
			GameSettings.set_reduced_effects(true)
			if dust.emitting:
				problem = "DustMotes did not stop emitting when GameSettings.reduced_effects changed to true"

	_free(scene)
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_settings_path
	GameSettings.reset()
	_restore_state(saved)
	return problem


func test_toggle_while_detached_is_picked_up_on_reentry() -> String:
	var prev_path: String = GameSettings.path
	GameSettings.path = "user://test_mine_detached.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	var dust := ambience.get_node("DustMotes") as CPUParticles3D
	var problem: String = ""
	lights.visible = true
	ambience._process(0.016)
	if not dust.emitting:
		problem = "Precondition: dust should emit before the detach"
	_root().remove_child(ambience)
	GameSettings.set_reduced_effects(true)
	_root().add_child(ambience)
	ambience._process(0.016)
	if problem == "" and dust.emitting:
		problem = "Dust should stay off after re-entry when reduced effects was enabled while detached"
	_free(ambience)
	_free(lights)
	_free(rig["slot"])
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_path
	GameSettings.reset()
	return problem


func test_bad_air_survives_exit_and_reentry() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	ambience.set_bad_air(true)
	var expected: float = MineAmbience.combined_lamp_multiplier(MineDepth.MAX_DEPTH, true)
	_root().remove_child(ambience)
	var problem: String = ""
	if not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Exit should restore headlights to 1.0"
	else:
		_root().add_child(ambience)
		if not is_equal_approx(lights.depth_dim_multiplier, expected):
			problem = "Re-entry lost the bad-air dim: got %f, expected %f" % [lights.depth_dim_multiplier, expected]
	_free(ambience)
	_free(lights)
	_free(rig["slot"])
	return problem


func test_detached_ambience_ignores_settings_bus() -> String:
	var prev_path: String = GameSettings.path
	GameSettings.path = "user://test_mine_bus.cfg"
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var bus: Object = GameSettings.bus()
	var baseline: int = bus.reduced_effects_changed.get_connections().size()
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var ambience: MineAmbience = rig["ambience"]
	var problem: String = ""
	if bus.reduced_effects_changed.get_connections().size() != baseline + 1:
		problem = "Ambience should connect to the settings bus once while in the tree"
	_root().remove_child(ambience)
	if problem == "" and bus.reduced_effects_changed.get_connections().size() != baseline:
		problem = "Ambience kept its settings-bus connection after leaving the tree"
	if problem == "":
		GameSettings.set_reduced_effects(true)
		if ambience._reduced_effects:
			problem = "Detached ambience reacted to the settings bus"
	ambience.free()
	_free(rig["lights"])
	_free(rig["slot"])
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_path
	GameSettings.reset()
	return problem


func test_old_zone_exit_after_new_zone_apply_keeps_new_dim() -> String:
	var rig: Dictionary = _lit_rig(1)
	var lights: RoverLights = rig["lights"]
	var zone_a: MineAmbience = rig["ambience"]
	var zone_b := MineAmbience.new()
	_root().add_child(zone_b)
	zone_b.apply(MineDepth.MAX_DEPTH, lights)
	var expected: float = MineAmbience.lamp_dim_multiplier(MineDepth.MAX_DEPTH)
	var problem: String = ""
	if expected >= 1.0 or expected >= MineAmbience.lamp_dim_multiplier(1):
		problem = "Precondition: B's depth must dim more than A's and below 1.0"
	_root().remove_child(zone_a)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, expected):
		problem = "Old zone exit wiped the new zone's dim: got %f, expected %f" % [lights.depth_dim_multiplier, expected]
	elif problem == "":
		_root().remove_child(zone_b)
		if not is_equal_approx(lights.depth_dim_multiplier, 1.0):
			problem = "Last owner exit should restore headlights to 1.0"
	zone_a.free()
	zone_b.free()
	_free(lights)
	_free(rig["slot"])
	return problem


func test_superseded_zone_bad_air_does_not_steal_lights() -> String:
	var rig: Dictionary = _lit_rig(1)
	var lights: RoverLights = rig["lights"]
	var zone_a: MineAmbience = rig["ambience"]
	var zone_b := MineAmbience.new()
	_root().add_child(zone_b)
	zone_b.apply(MineDepth.MAX_DEPTH, lights)
	var expected: float = MineAmbience.lamp_dim_multiplier(MineDepth.MAX_DEPTH)
	var problem: String = ""
	# A stealing the lights would write combined(1, true), so B's dim must differ from it.
	if expected >= 1.0 or is_equal_approx(expected, MineAmbience.combined_lamp_multiplier(1, true)):
		problem = "Precondition: B's dim must be below 1.0 and differ from A's bad-air dim"
	elif lights.get_meta(MineAmbience.DIM_OWNER_META, null) != zone_b or not is_equal_approx(lights.depth_dim_multiplier, expected):
		problem = "Precondition: B should own the lights with its dim applied"
	zone_a.set_bad_air(true)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, expected):
		problem = "Superseded zone's bad air rewrote the lights: got %f" % lights.depth_dim_multiplier
	elif problem == "" and lights.get_meta(MineAmbience.DIM_OWNER_META, null) != zone_b:
		problem = "Superseded zone's bad air took lamp ownership from B"
	_root().remove_child(zone_a)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, expected):
		problem = "Superseded zone exit wiped B's dim: got %f, expected %f" % [lights.depth_dim_multiplier, expected]
	zone_a.free()
	_free(zone_b)
	_free(lights)
	_free(rig["slot"])
	return problem


func test_bad_air_on_unowned_lights_is_restored_on_exit() -> String:
	var rig: Dictionary = _lit_rig(1)
	var lights: RoverLights = rig["lights"]
	var zone_a: MineAmbience = rig["ambience"]
	var zone_b := MineAmbience.new()
	_root().add_child(zone_b)
	zone_b.apply(MineDepth.MAX_DEPTH, lights)
	_root().remove_child(zone_b)
	var problem: String = ""
	if lights.has_meta(MineAmbience.DIM_OWNER_META) or not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Precondition: B's exit should leave the lights unowned at 1.0"
	zone_a.set_bad_air(true)
	var expected: float = MineAmbience.combined_lamp_multiplier(1, true)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, expected):
		problem = "Bad air did not dim the unowned lights: got %f, expected %f" % [lights.depth_dim_multiplier, expected]
	elif problem == "" and expected >= 1.0:
		problem = "Precondition: the bad-air dim must be below 1.0 for the restore to show"
	elif problem == "" and lights.get_meta(MineAmbience.DIM_OWNER_META, null) != zone_a:
		problem = "A should own the lights it dimmed before it exits"
	_root().remove_child(zone_a)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Zone exit left the bad-air dim stuck: got %f" % lights.depth_dim_multiplier
	elif problem == "" and lights.has_meta(MineAmbience.DIM_OWNER_META):
		problem = "Zone exit left lamp ownership behind"
	zone_a.free()
	zone_b.free()
	_free(lights)
	_free(rig["slot"])
	return problem


func test_detached_ambience_bad_air_leaves_lights_untouched() -> String:
	var rig: Dictionary = _lit_rig(MineDepth.MAX_DEPTH)
	var lights: RoverLights = rig["lights"]
	var ambience: MineAmbience = rig["ambience"]
	_root().remove_child(ambience)
	var problem: String = ""
	if not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Precondition: exit should restore 1.0"
	ambience.set_bad_air(true)
	if problem == "" and not is_equal_approx(lights.depth_dim_multiplier, 1.0):
		problem = "Detached set_bad_air re-dimmed the lights: got %f" % lights.depth_dim_multiplier
	elif problem == "" and lights.has_meta(MineAmbience.DIM_OWNER_META):
		problem = "Detached set_bad_air claimed lamp ownership"
	if problem == "":
		_root().add_child(ambience)
		var expected: float = MineAmbience.combined_lamp_multiplier(MineDepth.MAX_DEPTH, true)
		if not is_equal_approx(lights.depth_dim_multiplier, expected):
			problem = "Re-entry should apply the stored bad-air dim: got %f, expected %f" % [lights.depth_dim_multiplier, expected]
	_free(ambience)
	_free(lights)
	_free(rig["slot"])
	return problem
