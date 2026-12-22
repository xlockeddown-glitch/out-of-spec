extends RefCounted
## Flooded Aquifer drips and water-sound hook (slice 174):
## pure strength-at-depth lookup, hub/invalid zeroing, low-end particle budget,
## depth-scaled AudioStreamPlayer hook, reduced-effects toggle, and zero
## save/network state.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func test_strength_grows_with_depth_and_is_zero_at_hub() -> String:
	if not is_zero_approx(AquiferAmbience.strength_at_depth(0)):
		return "Strength at hub (depth 0) should be 0.0"
	if not is_zero_approx(AquiferAmbience.strength_at_depth(-2)):
		return "Strength at negative depth should be 0.0"
	var prev: float = 0.0
	for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
		var s: float = AquiferAmbience.strength_at_depth(depth)
		if s <= prev or s > 1.0:
			return "Strength at depth %d (%.3f) did not grow monotonically above %.3f" % [depth, s, prev]
		prev = s
	if not is_equal_approx(AquiferAmbience.strength_at_depth(AquiferDepth.MAX_DEPTH + 3), prev):
		return "Strength above MAX_DEPTH should clamp to MAX_DEPTH strength"
	return ""


func test_drips_and_water_sound_scale_with_depth_within_budget() -> String:
	var ambience := AquiferAmbience.new()
	ambience.depth = 0
	_root().add_child(ambience)

	var drips := ambience.get_node_or_null("Drips") as CPUParticles3D
	var audio := ambience.get_node_or_null("WaterAmbience") as AudioStreamPlayer
	if drips == null or audio == null:
		ambience.free()
		return "Expected Drips (CPUParticles3D) and WaterAmbience (AudioStreamPlayer) children"
	if drips.amount > AquiferAmbience.MAX_DRIP_COUNT or drips.local_coords \
			or drips.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		ambience.free()
		return "Drips exceeded particle budget, used local_coords, or cast shadows"
	if drips.emitting or not is_zero_approx(ambience.drip_ratio):
		ambience.free()
		return "Drips should be off at hub (depth 0)"
	if not is_equal_approx(audio.volume_db, AquiferAmbience.MUTE_VOLUME_DB):
		ambience.free()
		return "WaterAmbience should be muted at hub (depth 0)"
	if audio.stream != AquiferAmbience.DRIPS_LOOP or audio.playing:
		ambience.free()
		return "WaterAmbience should hold the drips loop and be silent at hub (depth 0)"

	for child: Node in ambience.find_children("*", "", true, false):
		if child is CollisionObject3D or child is CollisionShape3D or child is Light3D:
			ambience.free()
			return "Unexpected physics or light node under AquiferAmbience: %s" % child.name

	ambience.depth = 1
	var ratio_1: float = ambience.drip_ratio
	var vol_1: float = audio.volume_db
	var pitch_1: float = audio.pitch_scale
	if not drips.emitting or ratio_1 <= 0.0:
		ambience.free()
		return "Drips should emit at depth 1"
	if not audio.playing:
		ambience.free()
		return "The dripping should be heard at depth 1"
	var want_1: int = clampi(roundi(AquiferAmbience.MAX_DRIP_COUNT * ratio_1), 1, AquiferAmbience.MAX_DRIP_COUNT)
	if drips.amount != want_1 or drips.amount < 5:
		ambience.free()
		return "Depth 1 drips.amount should be %d (>= 5), got %d" % [want_1, drips.amount]

	ambience.depth = AquiferDepth.MAX_DEPTH
	var ratio_deep: float = ambience.drip_ratio
	var vol_deep: float = audio.volume_db
	var pitch_deep: float = audio.pitch_scale
	var amount_deep: int = drips.amount
	ambience.free()

	if amount_deep != AquiferAmbience.MAX_DRIP_COUNT:
		return "MAX_DEPTH drips.amount should be %d, got %d" % [AquiferAmbience.MAX_DRIP_COUNT, amount_deep]

	if ratio_deep <= ratio_1:
		return "Drip ratio did not grow with depth (%.3f vs %.3f)" % [ratio_deep, ratio_1]
	if vol_deep <= vol_1 or pitch_deep >= pitch_1:
		return "WaterAmbience volume/pitch did not scale with depth"
	return ""


func test_reduced_effects_turns_drips_off() -> String:
	if AquiferAmbience.drips_enabled(0, false):
		return "drips_enabled should be false at depth 0"
	if not AquiferAmbience.drips_enabled(3, false):
		return "drips_enabled should be true at depth 3 when reduced_effects is false"
	if AquiferAmbience.drips_enabled(3, true):
		return "drips_enabled should be false when reduced_effects is true"

	var ambience := AquiferAmbience.new()
	ambience.depth = 4
	_root().add_child(ambience)
	var drips := ambience.get_node("Drips") as CPUParticles3D
	var audio := ambience.get_node("WaterAmbience") as AudioStreamPlayer
	var on_before: bool = drips.emitting
	var amount_before: int = drips.amount
	var volume_before: float = audio.volume_db
	ambience.reduced_effects = true
	var off_when_reduced: bool = not drips.emitting and is_zero_approx(ambience.drip_ratio)
	var amount_reduced: int = drips.amount
	var volume_reduced: float = audio.volume_db
	var processing_reduced: bool = ambience.is_processing()
	ambience.reduced_effects = false
	var on_after_restore: bool = drips.emitting and ambience.drip_ratio > 0.0
	var amount_after: int = drips.amount
	var processing_after: bool = ambience.is_processing()
	ambience.free()

	if not on_before or not off_when_reduced or not on_after_restore:
		return "reduced_effects did not toggle Drips emission cleanly"
	if amount_reduced != amount_before or amount_after != amount_before:
		return "reduced_effects toggle must leave drips.amount alone (%d, %d, %d)" % [amount_before, amount_reduced, amount_after]
	if not is_equal_approx(volume_reduced, volume_before):
		return "reduced_effects must not change the water sound volume"
	if processing_reduced or not processing_after:
		return "_process should be off while drips are off and on while they emit"
	return ""


func test_refresh_at_same_depth_does_not_rewrite_amount() -> String:
	var ambience := AquiferAmbience.new()
	ambience.depth = 3
	_root().add_child(ambience)
	var drips := ambience.get_node("Drips") as CPUParticles3D
	var amount: int = drips.amount
	ambience.refresh()
	ambience.depth = 3
	ambience.refresh()
	var same: bool = drips.amount == amount
	ambience.free()
	if not same:
		return "refresh() at the same depth must leave drips.amount alone"
	return ""


func test_drips_follow_target_then_camera_and_survive_a_freed_target() -> String:
	var ambience := AquiferAmbience.new()
	ambience.depth = 2
	var target := Node3D.new()
	_root().add_child(target)
	target.global_position = Vector3(12.0, 0.0, -7.0)
	ambience.target = target
	_root().add_child(ambience)
	var drips := ambience.get_node("Drips") as CPUParticles3D
	ambience._process(AquiferAmbience.CHECK_INTERVAL_S)
	var at: Vector3 = drips.global_position
	var follows: bool = is_equal_approx(at.x, 12.0) and is_equal_approx(at.z, -7.0) \
			and is_equal_approx(at.y, AquiferAmbience.DRIP_CEILING_Y)

	target.free()
	var survived: bool = true
	ambience._process(AquiferAmbience.CHECK_INTERVAL_S)
	ambience._until_check = 0.0
	ambience._process(AquiferAmbience.CHECK_INTERVAL_S)
	if not is_instance_valid(drips):
		survived = false

	# Camera fallback: no target, an IsoCamera following a node.
	var focus := Node3D.new()
	_root().add_child(focus)
	focus.global_position = Vector3(-4.0, 0.0, 9.0)
	var camera := IsoCamera.new()
	camera.target = focus
	_root().add_child(camera)
	camera.current = true
	ambience._until_check = 0.0
	ambience._process(AquiferAmbience.CHECK_INTERVAL_S)
	var cam_at: Vector3 = drips.global_position
	var cam_follows: bool = is_equal_approx(cam_at.x, -4.0) and is_equal_approx(cam_at.z, 9.0)
	camera.free()
	focus.free()
	ambience.free()

	if not follows:
		return "Drips should move to the target's XZ at DRIP_CEILING_Y, got %s" % at
	if not survived:
		return "Ambience should survive a freed target"
	if not cam_follows:
		return "Drips should fall back to the camera focus, got %s" % cam_at
	return ""


func test_ambience_adds_nothing_to_saves_or_network_state() -> String:
	var before: Dictionary = SaveGame.snapshot()
	var protocol: int = CoopSession.PROTOCOL
	var ambience := AquiferAmbience.new()
	ambience.depth = 3
	_root().add_child(ambience)
	ambience._process(AquiferAmbience.CHECK_INTERVAL_S)
	ambience.reduced_effects = true
	ambience.reduced_effects = false
	var has_net_node: bool = false
	for child: Node in ambience.find_children("*", "", true, false):
		if child is MultiplayerSynchronizer or child is MultiplayerSpawner:
			has_net_node = true
	ambience.free()
	var after: Dictionary = SaveGame.snapshot()

	if has_net_node:
		return "AquiferAmbience must not add multiplayer sync/spawn nodes"
	if protocol != CoopSession.PROTOCOL:
		return "CoopSession.PROTOCOL changed"
	if before != after:
		return "AquiferAmbience mutated the saved snapshot"
	return ""


func test_zone_builds_exactly_one_ambience_and_a_rebuild_does_not_stack() -> String:
	var held: Dictionary = {
		"zone": GameState.rover_zone, "depth": GameState.rover_depth,
		"lent": GameState.rover_lent, "tf": GameState.rover_transforms.duplicate(true),
		"seed": GameState.world_seed, "local_zone": ZoneDepth.local_zone,
		"local_depth": ZoneDepth.local_depth, "layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_at": ZoneDepth.arrive_at, "arrive_pending": ZoneDepth.arrive_pending,
	}
	GameState.rover_zone = AquiferDepth.ZONE
	GameState.rover_depth = 0
	GameState.rover_lent = true
	GameState.rover_transforms.erase(GameState.TUNNEL_ROVER)
	var zone: FloodedAquifer = (load("res://scenes/flooded_aquifer.tscn") as PackedScene).instantiate() as FloodedAquifer
	_root().add_child(zone)
	var problem: String = ""
	var found: Array[Node] = zone.find_children("AquiferAmbience", "", true, false)
	if found.size() != 1:
		problem = "Expected exactly one AquiferAmbience after build, got %d" % found.size()
	elif (found[0] as Node).get_parent() != zone._rover.get_parent():
		problem = "AquiferAmbience should be parented beside the rover, not under %s" % (found[0] as Node).get_parent().name
	elif (found[0] as AquiferAmbience).depth != zone._built_depth:
		problem = "AquiferAmbience.depth should equal _built_depth"
	elif (found[0] as AquiferAmbience).target != null:
		problem = "AquiferAmbience.target should stay unset (per-client camera focus)"
	else:
		zone._build_ambience()
		found = zone.find_children("AquiferAmbience", "", true, false)
		if found.size() != 1:
			problem = "A rebuild left %d AquiferAmbience nodes" % found.size()
	var ambience: Node = zone._ambience
	if zone.get_parent() != null:
		zone.get_parent().remove_child(zone)
	zone.free()
	if problem == "" and is_instance_valid(ambience):
		problem = "AquiferAmbience should be freed with the zone"
	GameState.rover_zone = str(held["zone"])
	GameState.rover_depth = int(held["depth"])
	GameState.rover_lent = bool(held["lent"])
	GameState.rover_transforms = (held["tf"] as Dictionary).duplicate(true)
	GameState.world_seed = int(held["seed"])
	ZoneDepth.local_zone = str(held["local_zone"])
	ZoneDepth.local_depth = int(held["local_depth"])
	ZoneDepth.local_layout = (held["layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_at = held["arrive_at"] as Transform3D
	ZoneDepth.arrive_pending = bool(held["arrive_pending"])
	return problem


func test_game_settings_reduced_effects_applies_to_flooded_aquifer() -> String:
	var held: Dictionary = {
		"zone": GameState.rover_zone, "depth": GameState.rover_depth,
		"lent": GameState.rover_lent, "tf": GameState.rover_transforms.duplicate(true),
		"seed": GameState.world_seed, "local_zone": ZoneDepth.local_zone,
		"local_depth": ZoneDepth.local_depth, "layout": ZoneDepth.local_layout.duplicate(true),
		"arrive_at": ZoneDepth.arrive_at, "arrive_pending": ZoneDepth.arrive_pending,
	}
	var prev_settings_path: String = GameSettings.path
	GameSettings.path = "user://test_aquifer_ambience_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()

	GameSettings.set_reduced_effects(true)
	GameSettings.reset()
	var problem: String = ""
	if not GameSettings.reduced_effects():
		problem = "GameSettings.reduced_effects did not persist across reset()"

	if problem == "":
		var day: int = GameClock.get_day_index()
		GameState.world_seed = 424242
		GameState.rover_zone = AquiferDepth.ZONE
		GameState.rover_depth = 2
		GameState.rover_lent = true
		GameState.rover_transforms.erase(GameState.TUNNEL_ROVER)
		ZoneDepth.local_zone = AquiferDepth.ZONE
		ZoneDepth.local_depth = 2
		ZoneDepth.local_layout = AquiferDepth.layout(GameState.world_seed, 2, day)
		var zone: FloodedAquifer = (load("res://scenes/flooded_aquifer.tscn") as PackedScene).instantiate() as FloodedAquifer
		_root().add_child(zone)
		var ambience: AquiferAmbience = zone._ambience
		var drips: CPUParticles3D = ambience.get_node("Drips") as CPUParticles3D
		if not ambience.reduced_effects or drips.emitting:
			problem = "FloodedAquifer should disable drips on entry when GameSettings.reduced_effects is true"
		else:
			var pause := PauseUI.new()
			_root().add_child(pause)
			var toggle: CheckButton = pause.find_child("ReducedEffectsButton", true, false) as CheckButton
			if toggle == null or not toggle.button_pressed:
				problem = "PauseUI missing ReducedEffectsButton reflecting GameSettings.reduced_effects"
			else:
				toggle.button_pressed = false
				if GameSettings.reduced_effects() or not drips.emitting:
					problem = "Toggling PauseUI ReducedEffectsButton off did not enable drips live"
				else:
					toggle.button_pressed = true
					if not GameSettings.reduced_effects() or drips.emitting:
						problem = "Toggling PauseUI ReducedEffectsButton on did not disable drips live"
			if pause.get_parent() != null:
				pause.get_parent().remove_child(pause)
			pause.free()
		if zone.get_parent() != null:
			zone.get_parent().remove_child(zone)
		zone.free()

	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_settings_path
	GameSettings.reset()
	GameState.rover_zone = str(held["zone"])
	GameState.rover_depth = int(held["depth"])
	GameState.rover_lent = bool(held["lent"])
	GameState.rover_transforms = (held["tf"] as Dictionary).duplicate(true)
	GameState.world_seed = int(held["seed"])
	ZoneDepth.local_zone = str(held["local_zone"])
	ZoneDepth.local_depth = int(held["local_depth"])
	ZoneDepth.local_layout = (held["layout"] as Dictionary).duplicate(true)
	ZoneDepth.arrive_at = held["arrive_at"] as Transform3D
	ZoneDepth.arrive_pending = bool(held["arrive_pending"])
	return problem


func test_toggle_while_detached_is_picked_up_on_reentry() -> String:
	var prev_path: String = GameSettings.path
	GameSettings.path = "user://test_aquifer_detached.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var ambience := AquiferAmbience.new()
	ambience.depth = 2
	_root().add_child(ambience)
	var drips_node := ambience.get_node("Drips") as CPUParticles3D
	var problem: String = ""
	if not drips_node.emitting:
		problem = "Precondition: drips should emit at depth 2 before the detach"
	_root().remove_child(ambience)
	GameSettings.set_reduced_effects(true)
	_root().add_child(ambience)
	if problem != "":
		pass
	elif not ambience.reduced_effects:
		problem = "reduced_effects should be re-read on re-entry"
	elif (ambience.get_node("Drips") as CPUParticles3D).emitting:
		problem = "Drips should be off after re-entry with reduced effects"
	_root().remove_child(ambience)
	ambience.free()
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_path
	GameSettings.reset()
	return problem


func test_detached_ambience_ignores_settings_bus() -> String:
	var prev_path: String = GameSettings.path
	GameSettings.path = "user://test_aquifer_bus.cfg"
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var bus: Object = GameSettings.bus()
	var baseline: int = bus.reduced_effects_changed.get_connections().size()
	var ambience := AquiferAmbience.new()
	_root().add_child(ambience)
	var problem: String = ""
	if bus.reduced_effects_changed.get_connections().size() != baseline + 1:
		problem = "Ambience should connect to the settings bus once"
	_root().remove_child(ambience)
	if problem == "" and bus.reduced_effects_changed.get_connections().size() != baseline:
		problem = "Ambience kept its settings-bus connection after leaving the tree"
	if problem == "":
		GameSettings.set_reduced_effects(true)
		if ambience.reduced_effects:
			problem = "Detached ambience reacted to the settings bus"
	ambience.free()
	GameSettings.set_reduced_effects(false)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = prev_path
	GameSettings.reset()
	return problem


func test_the_dripping_stops_at_the_hub_and_on_leaving_and_starts_again_on_reentry() -> String:
	var ambience := AquiferAmbience.new()
	ambience.depth = 2
	_root().add_child(ambience)
	var audio := ambience.get_node("WaterAmbience") as AudioStreamPlayer
	var below: bool = audio.playing
	ambience.depth = 0
	var hub: bool = audio.playing
	ambience.depth = 2
	_root().remove_child(ambience)
	var left: bool = audio.playing
	_root().add_child(ambience)
	await (Engine.get_main_loop() as SceneTree).process_frame
	var back: bool = audio.playing
	ambience.free()
	if below and not hub and not left and back:
		return ""
	return "Playing below %s, at the hub %s, after leaving %s, back in %s" % [below, hub, left, back]
