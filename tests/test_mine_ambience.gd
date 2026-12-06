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
			if energy < RoverLights.ENERGY * MineAmbience.LAMP_DIM_FLOOR - 0.001 or energy <= 0.0:
				problem = "SpotLight3D energy fell below readable floor: %f" % energy
	if spots == 0:
		problem = "RoverLights created no SpotLight3D children"
	_free(lights)
	_free(slot)
	return problem


func test_reduced_effects_turns_dust_off() -> String:
	for d: int in range(0, MineDepth.MAX_DEPTH + 1):
		if MineAmbience.dust_count(d, true) != 0:
			return "dust_count(%d, true) must be 0 when reduced_effects is enabled" % d

	var ambience := MineAmbience.new()
	_root().add_child(ambience)
	ambience.apply(MineDepth.MAX_DEPTH, null, false)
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
		elif not is_equal_approx(headlights.depth_dim_multiplier, expected_dim):
			problem = "Headlights depth_dim_multiplier mismatch at depth %d: got %f, expected %f" % [
				depth, headlights.depth_dim_multiplier, expected_dim]
		_free(scene)
		if problem != "":
			break

	_restore_state(saved)
	return problem


func test_nothing_in_saves_or_network_state() -> String:
	var saved: Dictionary = _save_state()
	var before_farm: Dictionary = GameState.farm_to_dict()
	var before_keys: Array = before_farm.keys()
	before_keys.sort()

	var packed: PackedScene = load("res://scenes/colony_mine.tscn") as PackedScene
	var day: int = GameClock.get_day_index()
	GameState.world_seed = SEED
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_lent = true
	GameState.rover_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_zone = MineDepth.ZONE
	ZoneDepth.local_depth = MineDepth.MAX_DEPTH
	ZoneDepth.local_layout = MineDepth.layout(SEED, MineDepth.MAX_DEPTH, day)
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(scene)

	var after_farm: Dictionary = GameState.farm_to_dict()
	var after_keys: Array = after_farm.keys()
	after_keys.sort()
	var snap: Dictionary = SaveGame.snapshot()
	var snap_farm: Dictionary = snap.get("farm", {}) as Dictionary

	_free(scene)
	_restore_state(saved)

	if before_keys != after_keys:
		return "GameState.farm_to_dict() keys changed after building MineAmbience"
	for forbidden: String in ["mine_ambience", "lamp_dim", "dust_motes", "depth_dim_multiplier"]:
		if snap_farm.has(forbidden) or after_farm.has(forbidden):
			return "Cosmetic ambience key '%s' leaked into save state" % forbidden
	return ""
