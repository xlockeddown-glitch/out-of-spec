extends RefCounted
## Scene tests for hazard first-contact hint toasts (slice 200):
## loads the real belt_claim, colony_mine and flooded_aquifer scenes and checks
## that first contact shows the hint toast/log once and not again, not even in a
## reloaded scene (the seen file persists), and that the check can fire at all
## (a positive control after the seen file is cleared).

const SEEN_PATH: String = "user://test_hazard_hint_scenes_seen.cfg"
const SEED: int = 424242
const TEST_DAY_TIME: float = 5.25


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _drop(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


## Frees the given nodes, restores every global and returns `message` (so a failure
## path is one line: `return _finish(snap, nodes, "why")`).
func _finish(snap: Dictionary, nodes: Array, message: String) -> String:
	for node: Variant in nodes:
		_drop(node as Node)
	_restore(snap)
	return message


## Every hint line a HazardHints kind can show; one matcher for logs and toasts.
func _hint_words() -> Array[String]:
	var words: Array[String] = []
	for value: Variant in HazardHints.WORDS.values():
		words.append(str(value))
	return words


## The number of hazard-hint lines in the HUD's log.
func _tips_in(hud: Node) -> int:
	var count: int = 0
	var words: Array[String] = _hint_words()
	for line: String in hud.get("_log_lines"):
		if line in words:
			count += 1
	return count


## The log is capped (FieldPhoneHUD.MAX_LOG_LINES), so each phase below starts from an
## empty log: a repeat can then never be hidden by the first tip scrolling out.
func _clear_log(hud: Node) -> void:
	hud.set("_log_lines", PackedStringArray())


func _has_tip(hud: Node, kind: StringName) -> bool:
	return str(HazardHints.WORDS[kind]) in (hud.get("_log_lines") as PackedStringArray)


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
		"belt_miss_at": (GameState.get("_belt_miss_at") as Dictionary).duplicate(true),
		"belt_clock": GameState.belt_clock,
		"belt_local_depth": BeltClaim.local_depth,
		"zone": ZoneDepth.local_zone,
		"depth": ZoneDepth.local_depth,
		"layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_at": ZoneDepth.arrive_at,
		"arrive_pending": ZoneDepth.arrive_pending,
		"mouse_mode": Input.mouse_mode,
	}


func _restore(snap: Dictionary) -> void:
	# The test file goes first, then the real path comes back. reset() only drops the
	# in-memory copy (the real file is lazily re-read and is never written by a test).
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.path = str(snap["path"])
	HazardHints.reset()
	GameState.local_player_id = str(snap["local"])
	GameState.set_world_seed(int(snap["seed"]))  # also re-seeds the sensors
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
	GameState.set("_belt_miss_at", (snap["belt_miss_at"] as Dictionary).duplicate(true))
	GameState.belt_clock = snap["belt_clock"] as Callable
	BeltClaim.local_depth = int(snap["belt_local_depth"])
	ZoneDepth.local_zone = str(snap["zone"])
	ZoneDepth.local_depth = int(snap["depth"])
	ZoneDepth.local_layout = (snap["layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_at = snap["arrive_at"] as Transform3D
	ZoneDepth.arrive_pending = bool(snap["arrive_pending"])
	Input.mouse_mode = snap["mouse_mode"] as Input.MouseMode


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


## Forgets this PC's hints on disk and in memory (the positive control).
func _forget_hints() -> void:
	DirAccess.remove_absolute(SEEN_PATH)
	HazardHints.reset()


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
	if packed == null:
		return _finish(snap, [], "ColonyMine scene failed to load.")
	var scene: ColonyMine = packed.instantiate() as ColonyMine
	if scene == null:
		return _finish(snap, [], "ColonyMine scene did not instantiate as ColonyMine.")
	_root().add_child(scene)
	var rover: Node3D = scene.get("_rover") as Node3D
	var hud: Node = scene.get("_hud") as Node
	var falls: Array = ZoneDepth.local_layout.get("rockfalls", [])
	if rover == null or hud == null:
		return _finish(snap, [scene], "ColonyMine: _rover or _hud was not found (renamed?).")
	if falls.is_empty():
		return _finish(snap, [scene], "ColonyMine depth 1 layout should have a rockfall.")

	var fall_at: Vector3 = MineDepth.rockfall_position(falls[0] as Dictionary)
	var start_at: Vector3 = TunnelRock.at(ZoneDepth.START_CELL)

	rover.global_position = fall_at
	scene._process(0.0)
	var after_first: int = _tips_in(hud)
	var has_rockfall_tip: bool = _has_tip(hud, &"rockfall")
	var seen_after_first: bool = HazardHints.is_seen(&"rockfall", me)

	_clear_log(hud)
	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = fall_at
	scene._process(0.0)
	var after_second: int = _tips_in(hud)
	_drop(scene)

	# Reload: only the file on disk carries the seen state across (memory dropped).
	HazardHints.reset()
	var reloaded: ColonyMine = packed.instantiate() as ColonyMine
	if reloaded == null:
		return _finish(snap, [], "ColonyMine reload did not instantiate.")
	_root().add_child(reloaded)
	var reloaded_rover: Node3D = reloaded.get("_rover") as Node3D
	var reloaded_hud: Node = reloaded.get("_hud") as Node
	var reloaded_falls: Array = ZoneDepth.local_layout.get("rockfalls", [])
	if reloaded_rover == null or reloaded_hud == null or reloaded_falls.is_empty():
		return _finish(snap, [reloaded], "ColonyMine reload: rover, hud or rockfall missing.")
	var reloaded_at: Vector3 = MineDepth.rockfall_position(reloaded_falls[0] as Dictionary)
	reloaded_rover.global_position = reloaded_at
	reloaded._process(0.0)
	var after_reload: int = _tips_in(reloaded_hud)

	# Positive control: with the seen state gone, the same contact tells the hint again.
	_forget_hints()
	_clear_log(reloaded_hud)
	reloaded_rover.global_position = start_at
	reloaded._process(0.0)
	reloaded_rover.global_position = reloaded_at
	reloaded._process(0.0)
	var after_control: int = _tips_in(reloaded_hud)

	if after_first != 1 or not seen_after_first or not has_rockfall_tip:
		return _finish(snap, [reloaded], "ColonyMine: first rockfall contact should log the rockfall hint once (%d)." % after_first)
	if after_second != 0:
		return _finish(snap, [reloaded], "ColonyMine: second rockfall contact should not log the hint again (%d)." % after_second)
	if after_reload != 0:
		return _finish(snap, [reloaded], "ColonyMine: a reloaded scene should not log the rockfall hint again (%d)." % after_reload)
	if after_control != 1:
		return _finish(snap, [reloaded], "ColonyMine: contact after clearing the seen hints should log the hint (%d); the contact check may not fire." % after_control)
	return _finish(snap, [reloaded], "")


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
	if packed == null:
		return _finish(snap, [], "FloodedAquifer scene failed to load.")
	var scene: FloodedAquifer = packed.instantiate() as FloodedAquifer
	if scene == null:
		return _finish(snap, [], "FloodedAquifer scene did not instantiate as FloodedAquifer.")
	_root().add_child(scene)
	var rover: Node3D = scene.get("_rover") as Node3D
	var hud: Node = scene.get("_hud") as Node
	var pools: Array = ZoneDepth.local_layout.get("pools", [])
	var seals: Array = ZoneDepth.local_layout.get("seals", [])
	if rover == null or hud == null:
		return _finish(snap, [scene], "FloodedAquifer: _rover or _hud was not found (renamed?).")
	if pools.is_empty() or seals.is_empty():
		return _finish(snap, [scene], "FloodedAquifer depth 1 layout should have pools and an open seal.")

	var pool_center: Vector2 = AquiferDepth.pool_metres(pools[0] as Dictionary).get_center()
	var pool_at := Vector3(pool_center.x, 0.0, pool_center.y)
	var seal_at: Vector3 = AquiferDepth.seal_position(seals[0] as Dictionary)
	var start_at: Vector3 = TunnelRock.at(ZoneDepth.START_CELL)

	rover.global_position = pool_at
	scene._process(0.0)
	var after_pool: int = _tips_in(hud)
	var pool_seen: bool = HazardHints.is_seen(&"water", me)
	var has_water_first: bool = _has_tip(hud, &"water")

	_clear_log(hud)
	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = pool_at
	scene._process(0.0)
	var after_pool_again: int = _tips_in(hud)

	rover.global_position = seal_at
	scene._process(0.0)
	var after_seal: int = _tips_in(hud)
	var seal_seen: bool = HazardHints.is_seen(&"seal", me)
	var has_seal_tip: bool = _has_tip(hud, &"seal")

	_clear_log(hud)
	rover.global_position = start_at
	scene._process(0.0)
	rover.global_position = seal_at
	scene._process(0.0)
	var after_seal_again: int = _tips_in(hud)
	_drop(scene)

	# Reload: only the file on disk carries the seen state across (memory dropped).
	HazardHints.reset()
	var reloaded: FloodedAquifer = packed.instantiate() as FloodedAquifer
	if reloaded == null:
		return _finish(snap, [], "FloodedAquifer reload did not instantiate.")
	_root().add_child(reloaded)
	var reloaded_rover: Node3D = reloaded.get("_rover") as Node3D
	var reloaded_hud: Node = reloaded.get("_hud") as Node
	var reloaded_pools: Array = ZoneDepth.local_layout.get("pools", [])
	var reloaded_seals: Array = ZoneDepth.local_layout.get("seals", [])
	if reloaded_rover == null or reloaded_hud == null or reloaded_pools.is_empty() or reloaded_seals.is_empty():
		return _finish(snap, [reloaded], "FloodedAquifer reload: rover, hud, pool or seal missing.")
	var reloaded_center: Vector2 = AquiferDepth.pool_metres(reloaded_pools[0] as Dictionary).get_center()
	var reloaded_pool_at := Vector3(reloaded_center.x, 0.0, reloaded_center.y)
	var reloaded_seal_at: Vector3 = AquiferDepth.seal_position(reloaded_seals[0] as Dictionary)
	reloaded_rover.global_position = reloaded_pool_at
	reloaded._process(0.0)
	reloaded_rover.global_position = reloaded_seal_at
	reloaded._process(0.0)
	var after_reload: int = _tips_in(reloaded_hud)

	# Positive control: with the seen state gone, both contacts tell their hints again.
	_forget_hints()
	_clear_log(reloaded_hud)
	reloaded_rover.global_position = start_at
	reloaded._process(0.0)
	reloaded_rover.global_position = reloaded_pool_at
	reloaded._process(0.0)
	reloaded_rover.global_position = reloaded_seal_at
	reloaded._process(0.0)
	var after_control: int = _tips_in(reloaded_hud)

	if after_pool != 1 or not pool_seen or not has_water_first:
		return _finish(snap, [reloaded], "FloodedAquifer: first pool contact should log the water hint once (%d)." % after_pool)
	if after_pool_again != 0:
		return _finish(snap, [reloaded], "FloodedAquifer: second pool contact should not log the water hint again (%d)." % after_pool_again)
	if after_seal != 1 or not seal_seen or not has_seal_tip:
		return _finish(snap, [reloaded], "FloodedAquifer: first open seal contact should log the seal hint once (%d)." % after_seal)
	if after_seal_again != 0:
		return _finish(snap, [reloaded], "FloodedAquifer: second open seal contact should not log the seal hint again (%d)." % after_seal_again)
	if after_reload != 0:
		return _finish(snap, [reloaded], "FloodedAquifer: a reloaded scene should not log water or seal hints again (%d)." % after_reload)
	if after_control != 2:
		return _finish(snap, [reloaded], "FloodedAquifer: contacts after clearing the seen hints should log both hints (%d); the contact check may not fire." % after_control)
	return _finish(snap, [reloaded], "")


## Drives one missed catch: a push toward another handhold that is overshot. Waits a
## frame for the scene to react, then until its walker lock (_busy) lifts. True only
## when the walker really counted a miss and ended on the tether.
func _trigger_belt_miss(scene: BeltClaim) -> String:
	var drift: DriftWalker = scene.drift
	if drift == null or drift.holds.size() < 2:
		return "no holds"
	var misses_before: int = drift.misses
	drift.hold_on(0)
	if not drift.push_off(drift.holds[1] - drift.position, 1.0):
		return "the push was refused"
	for _step: int in 40:
		if drift.mode != DriftWalker.Mode.DRIFTING:
			break
		drift.tick(Vector3.ZERO, 0.5)
	if drift.misses != misses_before + 1:
		return "%d misses, mode %d" % [drift.misses - misses_before, drift.mode]
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var start: int = Time.get_ticks_msec()
	var frames: int = 0
	await tree.process_frame  # the scene may react in _process rather than in tick
	var deadline_ms: int = Time.get_ticks_msec() + GameState.BELT_MISS_GAP_MS + BeltClaim.MISS_MARGIN_MS + 3000
	while bool(scene.get("_busy")) and Time.get_ticks_msec() < deadline_ms:
		await tree.process_frame
		frames += 1
	if bool(scene.get("_busy")) or drift.mode != DriftWalker.Mode.TETHERED:
		return "busy %s, mode %d, %d frames, %d ms, time scale %s, at %s, steer %s" % [scene.get("_busy"), drift.mode, frames,
			Time.get_ticks_msec() - start, Engine.time_scale, drift.position,
			Input.get_vector(&"rover_steer_left", &"rover_steer_right", &"rover_forward", &"rover_reverse")]
	return ""


## The toast text after a miss, or null when the hint label is missing.
func _toast_of(scene: BeltClaim) -> Variant:
	var label: Label = scene.get("_hint") as Label
	return null if label == null else label.text


func test_belt_claim_scene_toasts_drift_hint_once() -> String:
	# What earlier tests deferred all runs in the first frame anybody waits for: minutes of it in a full
	# run, which used up the time a miss gets. The queue empties after the signal, so two frames.
	for _frame: int in 2:
		await (Engine.get_main_loop() as SceneTree).process_frame
	var snap: Dictionary = _snapshot()
	var me: String = _prepare(snap)
	GameState.shuttle_trips[me] = { "moon": BeltDepth.ZONE, "ends_at": GameClock.elapsed_days + 3.0, "expedition": true }
	GameState.player_places[me] = [BeltDepth.ZONE, 1]
	BeltClaim.local_depth = 1
	GameState.set("_belt_miss_at", {})
	var drift_word: String = str(HazardHints.WORDS[&"drift"])
	var wait_text: String = Shuttle.text("belt_claim_miss")

	var packed: PackedScene = load(BeltClaim.SCENE_PATH) as PackedScene
	if packed == null:
		return _finish(snap, [], "BeltClaim scene failed to load.")
	var scene: BeltClaim = packed.instantiate() as BeltClaim
	if scene == null:
		return _finish(snap, [], "BeltClaim scene did not instantiate as BeltClaim.")
	_root().add_child(scene)
	if _toast_of(scene) == null:
		return _finish(snap, [scene], "BeltClaim: _hint label was not found (renamed?).")

	# Each miss is checked at once: a failed one returns before the next slow miss.
	var why: String = await _trigger_belt_miss(scene)
	if why != "":
		return _finish(snap, [scene], "BeltClaim: first missed catch did not complete: %s." % why)
	var first_toast: String = str(_toast_of(scene))
	if not HazardHints.is_seen(&"drift", me) or not drift_word in first_toast:
		return _finish(snap, [scene], "BeltClaim: first miss should toast the drift hint, got '%s'." % first_toast)

	why = await _trigger_belt_miss(scene)
	if why != "":
		return _finish(snap, [scene], "BeltClaim: second missed catch did not complete: %s." % why)
	var second_toast: String = str(_toast_of(scene))
	if drift_word in second_toast or second_toast != wait_text:
		return _finish(snap, [scene], "BeltClaim: second miss should toast without the drift hint, got '%s'." % second_toast)
	_drop(scene)

	# Reload: only the file on disk carries the seen state across (memory dropped).
	HazardHints.reset()
	var reloaded: BeltClaim = packed.instantiate() as BeltClaim
	if reloaded == null:
		return _finish(snap, [], "BeltClaim reload did not instantiate.")
	_root().add_child(reloaded)
	if _toast_of(reloaded) == null:
		return _finish(snap, [reloaded], "BeltClaim reload: _hint label was not found.")
	why = await _trigger_belt_miss(reloaded)
	if why != "":
		return _finish(snap, [reloaded], "BeltClaim: missed catch in the reloaded scene did not complete: %s." % why)
	var reload_toast: String = str(_toast_of(reloaded))
	if drift_word in reload_toast or reload_toast != wait_text:
		return _finish(snap, [reloaded], "BeltClaim: a reloaded scene should toast a miss without the drift hint, got '%s'." % reload_toast)

	# Positive control: with the seen state gone, a miss toasts the hint again.
	_forget_hints()
	why = await _trigger_belt_miss(reloaded)
	if why != "":
		return _finish(snap, [reloaded], "BeltClaim: control missed catch did not complete: %s." % why)
	var control_toast: String = str(_toast_of(reloaded))
	if not drift_word in control_toast:
		return _finish(snap, [reloaded], "BeltClaim: a miss after clearing the seen hints should toast the drift hint, got '%s'." % control_toast)
	return _finish(snap, [reloaded], "")
