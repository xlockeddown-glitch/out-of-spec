extends RefCounted
## Scene tests for hazard first-contact hint toasts (slice 200):
## loads the real belt_claim, colony_mine and flooded_aquifer scenes and checks
## that first contact shows the hint toast/log once and not again.

const SEEN_PATH: String = "user://test_hazard_hint_scenes_seen.cfg"
const SEED: int = 424242
const TEST_DAY_TIME: float = 5.25


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _tips_in(hud: Node) -> int:
	var count: int = 0
	for line: String in hud.get("_log_lines"):
		if line.begins_with("TIP: "):
			count += 1
	return count


func _has_tip(hud: Node, kind: StringName) -> bool:
	var want: String = str(HazardHints.WORDS[kind])
	for line: String in hud.get("_log_lines"):
		if line == want:
			return true
	return false


func _snapshot() -> Dictionary:
	return {
		"path": HazardHints.path,
		"local": GameState.local_player_id,
		"seed": GameState.world_seed,
		"rng_seed": GameState.rng.seed,
		"rng_state": GameState.rng.state,
		"guest": FarmCommands.guest,
		"elapsed_days": GameClock.elapsed_days,
		"rover_zone": GameState.rover_zone,
		"rover_depth": GameState.rover_depth,
		"rover_lent": GameState.rover_lent,
		"rover_transforms": GameState.rover_transforms.duplicate(true),
		"player_places": GameState.player_places.duplicate(true),
		"shuttle_trips": GameState.shuttle_trips.duplicate(true),
		"rooms_shored": GameState.rooms_shored.duplicate(true),
		"air_cleared": GameState.air_cleared.duplicate(true),
		"charges_safe": GameState.charges_safe.duplicate(true),
		"pools_drained": GameState.pools_drained.duplicate(true),
		"valves_shut": GameState.valves_shut.duplicate(true),
		"finds_taken": GameState.finds_taken.duplicate(true),
		"packs_wet": GameState.packs_wet.duplicate(true),
		"floaters_today": GameState.floaters_today.duplicate(true),
		"crystal_ore": GameState.crystal_ore,
		"belt_local_depth": BeltClaim.local_depth,
		"zone": ZoneDepth.local_zone,
		"depth": ZoneDepth.local_depth,
		"layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_at": ZoneDepth.arrive_at,
		"arrive_pending": ZoneDepth.arrive_pending,
	}


func _restore(snap: Dictionary) -> void:
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = str(snap["path"])
	HazardHints.reset()
	GameState.local_player_id = str(snap["local"])
	GameState.world_seed = int(snap["seed"])
	GameState.rng.seed = int(snap["rng_seed"])
	GameState.rng.state = int(snap["rng_state"])
	FarmCommands.guest = bool(snap["guest"])
	GameClock.elapsed_days = float(snap["elapsed_days"])
	GameState.rover_zone = str(snap["rover_zone"])
	GameState.rover_depth = int(snap["rover_depth"])
	GameState.rover_lent = bool(snap["rover_lent"])
	GameState.rover_transforms = (snap["rover_transforms"] as Dictionary).duplicate(true)
	GameState.player_places = (snap["player_places"] as Dictionary).duplicate(true)
	GameState.shuttle_trips = (snap["shuttle_trips"] as Dictionary).duplicate(true)
	GameState.rooms_shored = (snap["rooms_shored"] as Dictionary).duplicate(true)
	GameState.air_cleared = (snap["air_cleared"] as Dictionary).duplicate(true)
	GameState.charges_safe = (snap["charges_safe"] as Dictionary).duplicate(true)
	GameState.pools_drained = (snap["pools_drained"] as Dictionary).duplicate(true)
	GameState.valves_shut = (snap["valves_shut"] as Dictionary).duplicate(true)
	GameState.finds_taken = (snap["finds_taken"] as Dictionary).duplicate(true)
	GameState.packs_wet = (snap["packs_wet"] as Dictionary).duplicate(true)
	GameState.floaters_today = (snap["floaters_today"] as Dictionary).duplicate(true)
	GameState.crystal_ore = int(snap["crystal_ore"])
	BeltClaim.local_depth = int(snap["belt_local_depth"])
	ZoneDepth.local_zone = str(snap["zone"])
	ZoneDepth.local_depth = int(snap["depth"])
	ZoneDepth.local_layout = (snap["layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_at = snap["arrive_at"] as Transform3D
	ZoneDepth.arrive_pending = bool(snap["arrive_pending"])


func _prepare(snap: Dictionary) -> String:
	HazardHints.path = SEEN_PATH
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()
	FarmCommands.guest = false
	GameClock.elapsed_days = TEST_DAY_TIME
	GameState.set_world_seed(SEED)
	GameState.rng.seed = SEED
	var me: String = str(snap["local"])
	if me == "":
		me = GameState.HOST_PLAYER_ID
		GameState.local_player_id = me
	return me


func test_colony_mine_scene_logs_rockfall_hint_once() -> String:
	var snap: Dictionary = _snapshot()
	var me: String = _prepare(snap)
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_depth = 1
	GameState.rover_lent = true
	GameState.rooms_shored = {}
	GameState.air_cleared = {}
	GameState.charges_safe = {}
	GameState.finds_taken = {}

	var packed: PackedScene = load(SceneSwitcher.MINE_SCENE) as PackedScene
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(scene)

	var falls: Array = ZoneDepth.local_layout.get("rockfalls", [])
	if falls.is_empty():
		_drop(scene)
		_restore(snap)
		return "ColonyMine depth 1 layout should have a rockfall."

	var fall_at: Vector3 = MineDepth.rockfall_position(falls[0] as Dictionary)
	var rover: Node3D = scene.get("_rover") as Node3D
	var hud: Node = scene.get("_hud") as Node
	var start_at: Vector3 = TunnelRock.at(ZoneDepth.START_CELL)

	rover.global_position = fall_at
	scene._process(0.0)
	var after_first: int = _tips_in(hud)
	var has_rockfall_tip: bool = _has_tip(hud, &"rockfall")
	var seen_after_first: bool = HazardHints.is_seen(&"rockfall", me)

	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = fall_at
	scene._process(0.0)
	var after_second: int = _tips_in(hud)
	_drop(scene)

	var reloaded: ColonyMine = packed.instantiate() as ColonyMine
	_root().add_child(reloaded)
	(reloaded.get("_rover") as Node3D).global_position = fall_at
	reloaded._process(0.0)
	var after_reload: int = _tips_in(reloaded.get("_hud") as Node)
	_drop(reloaded)

	_restore(snap)
	if after_first != 1 or not seen_after_first or not has_rockfall_tip:
		return "ColonyMine: first rockfall contact should log the rockfall hint once (%d)." % after_first
	if after_second != 1:
		return "ColonyMine: second rockfall contact should not log the hint again (%d)." % after_second
	return "" if after_reload == 0 else "ColonyMine: a reloaded scene should not log the rockfall hint again (%d)." % after_reload


func test_flooded_aquifer_scene_logs_water_and_seal_hints_once() -> String:
	var snap: Dictionary = _snapshot()
	var me: String = _prepare(snap)
	GameState.rover_zone = AquiferDepth.ZONE
	GameState.rover_depth = 1
	GameState.rover_lent = true
	GameState.pools_drained = {}
	GameState.valves_shut = {}
	GameState.finds_taken = {}
	GameState.packs_wet = {}

	var packed: PackedScene = load(SceneSwitcher.AQUIFER_SCENE) as PackedScene
	var scene: FloodedAquifer = packed.instantiate() as FloodedAquifer
	_root().add_child(scene)

	var pools: Array = ZoneDepth.local_layout.get("pools", [])
	var seals: Array = ZoneDepth.local_layout.get("seals", [])
	if pools.is_empty() or seals.is_empty():
		_drop(scene)
		_restore(snap)
		return "FloodedAquifer depth 1 layout should have pools and an open seal."

	var pool_box: Rect2 = AquiferDepth.pool_metres(pools[0] as Dictionary)
	var pool_center: Vector2 = pool_box.get_center()
	var pool_at := Vector3(pool_center.x, 0.0, pool_center.y)
	var seal_at: Vector3 = AquiferDepth.seal_position(seals[0] as Dictionary)
	var start_at: Vector3 = TunnelRock.at(ZoneDepth.START_CELL)
	var rover: Node3D = scene.get("_rover") as Node3D
	var hud: Node = scene.get("_hud") as Node

	rover.global_position = pool_at
	scene._process(0.0)
	var after_pool: int = _tips_in(hud)
	var pool_seen: bool = HazardHints.is_seen(&"water", me)

	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = pool_at
	scene._process(0.0)
	var after_pool_again: int = _tips_in(hud)

	rover.global_position = seal_at
	scene._process(0.0)
	var after_seal: int = _tips_in(hud)
	var seal_seen: bool = HazardHints.is_seen(&"seal", me)

	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = seal_at
	scene._process(0.0)
	var after_seal_again: int = _tips_in(hud)
	var has_water_tip: bool = _has_tip(hud, &"water")
	var has_seal_tip: bool = _has_tip(hud, &"seal")
	_drop(scene)

	var reloaded: FloodedAquifer = packed.instantiate() as FloodedAquifer
	_root().add_child(reloaded)
	var reloaded_rover: Node3D = reloaded.get("_rover") as Node3D
	reloaded_rover.global_position = pool_at
	reloaded._process(0.0)
	reloaded_rover.global_position = seal_at
	reloaded._process(0.0)
	var after_reload: int = _tips_in(reloaded.get("_hud") as Node)
	_drop(reloaded)

	_restore(snap)
	if after_pool != 1 or not pool_seen or not has_water_tip:
		return "FloodedAquifer: first pool contact should log the water hint once (%d)." % after_pool
	if after_pool_again != 1:
		return "FloodedAquifer: second pool contact should not log the water hint again (%d)." % after_pool_again
	if after_seal != 2 or not seal_seen or not has_seal_tip:
		return "FloodedAquifer: first open seal contact should log the seal hint once (%d)." % after_seal
	if after_seal_again != 2:
		return "FloodedAquifer: second open seal contact should not log the seal hint again (%d)." % after_seal_again
	return "" if after_reload == 0 else "FloodedAquifer: a reloaded scene should not log water or seal hints again (%d)." % after_reload


func _trigger_belt_miss(scene: BeltClaim) -> bool:
	var drift: DriftWalker = scene.drift
	if drift.holds.size() < 2:
		return false
	drift.hold_on(0)
	if not drift.push_off(drift.holds[1] - drift.position, 1.0):
		return false
	for _step: int in 40:
		if drift.mode != DriftWalker.Mode.DRIFTING:
			break
		drift.tick(Vector3.ZERO, 0.5)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var deadline_ms: int = Time.get_ticks_msec() + GameState.BELT_MISS_GAP_MS + BeltClaim.MISS_MARGIN_MS + 2000
	while bool(scene.get("_busy")) and Time.get_ticks_msec() < deadline_ms:
		await tree.process_frame
	return not bool(scene.get("_busy")) and drift.mode == DriftWalker.Mode.TETHERED


func test_belt_claim_scene_toasts_drift_hint_once() -> String:
	var snap: Dictionary = _snapshot()
	var me: String = _prepare(snap)
	GameState.shuttle_trips[me] = { "moon": BeltDepth.ZONE, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	GameState.player_places[me] = [BeltDepth.ZONE, 1]
	BeltClaim.local_depth = 1

	var packed: PackedScene = load(BeltClaim.SCENE_PATH) as PackedScene
	var scene: BeltClaim = packed.instantiate() as BeltClaim
	_root().add_child(scene)

	var first_ok: bool = await _trigger_belt_miss(scene)
	var first_toast: String = (scene.get("_hint") as Label).text
	var seen_after_first: bool = HazardHints.is_seen(&"drift", me)

	var second_ok: bool = await _trigger_belt_miss(scene)
	var second_toast: String = (scene.get("_hint") as Label).text
	_drop(scene)

	_restore(snap)
	if not first_ok:
		return "BeltClaim: first missed catch did not complete."
	if not seen_after_first or not str(HazardHints.WORDS[&"drift"]) in first_toast:
		return "BeltClaim: first miss should toast the drift hint, got '%s'." % first_toast
	if not second_ok:
		return "BeltClaim: second missed catch did not complete."
	if str(HazardHints.WORDS[&"drift"]) in second_toast or second_toast != Shuttle.text("belt_claim_miss"):
		return "BeltClaim: second miss should toast without the drift hint, got '%s'." % second_toast
	return ""
