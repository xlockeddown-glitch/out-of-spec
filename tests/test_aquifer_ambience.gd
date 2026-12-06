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
	if drips.emitting or not is_zero_approx(drips.amount_ratio):
		ambience.free()
		return "Drips should be off at hub (depth 0)"
	if not is_equal_approx(audio.volume_db, AquiferAmbience.MUTE_VOLUME_DB):
		ambience.free()
		return "WaterAmbience should be muted at hub (depth 0)"
	if audio.stream != null:
		ambience.free()
		return "Expected WaterAmbience.stream to stay null placeholder hook"

	for child: Node in ambience.find_children("*", "", true, false):
		if child is CollisionObject3D or child is CollisionShape3D or child is Light3D:
			ambience.free()
			return "Unexpected physics or light node under AquiferAmbience: %s" % child.name

	ambience.depth = 1
	var ratio_1: float = drips.amount_ratio
	var vol_1: float = audio.volume_db
	var pitch_1: float = audio.pitch_scale
	if not drips.emitting or ratio_1 <= 0.0:
		ambience.free()
		return "Drips should emit at depth 1"

	ambience.depth = AquiferDepth.MAX_DEPTH
	var ratio_deep: float = drips.amount_ratio
	var vol_deep: float = audio.volume_db
	var pitch_deep: float = audio.pitch_scale
	ambience.free()

	if ratio_deep <= ratio_1:
		return "Drip amount_ratio did not grow with depth (%.3f vs %.3f)" % [ratio_deep, ratio_1]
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
	var on_before: bool = drips.emitting
	ambience.reduced_effects = true
	var off_when_reduced: bool = not drips.emitting and is_zero_approx(drips.amount_ratio)
	ambience.reduced_effects = false
	var on_after_restore: bool = drips.emitting and drips.amount_ratio > 0.0
	ambience.free()

	if not on_before or not off_when_reduced or not on_after_restore:
		return "reduced_effects did not toggle Drips emission cleanly"
	return ""


func test_ambience_adds_nothing_to_saves_or_network_state() -> String:
	var before: Dictionary = SaveGame.snapshot()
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
	if before["farm"] != after["farm"]:
		return "AquiferAmbience mutated saved farm state"
	return ""
