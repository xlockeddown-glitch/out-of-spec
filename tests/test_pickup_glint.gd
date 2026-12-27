extends RefCounted

const World: GDScript = preload("res://tests/test_claim_world.gd")


func test_strength_falls_with_distance_and_only_the_prompt_wins() -> String:
	var near := PickupGlint.strength(5.0, false)
	var middle := PickupGlint.strength(12.0, false)
	var far := PickupGlint.strength(35.0, false)
	if not (near > middle and middle > 0.5 and far < 0.2 and far > 0.0):
		return "The ring must fade from clear nearby to faint in the distance."
	if PickupGlint.strength(Forage.REACH_M, true) <= near:
		return "The selected find should stand out from closer neighbours."
	return ""


func test_reduced_effects_keeps_only_still_rings() -> String:
	var before := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var signs := PickupGlint.new(2, func(batch: PickupGlint) -> void:
		batch.mark(Vector3.ZERO, Vector2.ZERO, true)
		batch.mark(Vector3.RIGHT, Vector2.ZERO, false, true))
	World.new()._tree().root.add_child(signs)
	signs.refresh()
	var problem := ""
	if signs.rings.visible_instance_count != 2 or signs.sparks.visible_instance_count != 1:
		problem = "The print needs only a ring and the other find needs both."
	GameSettings.set_reduced_effects(true)
	for i: int in 12:
		if signs.rings.visible_instance_count != 2 or signs.sparks.visible_instance_count != 0:
			problem = "Reduced effects left a moving sparkle or took away the ring."
		signs._process(0.25)
	signs.free()
	GameSettings.set_reduced_effects(before)
	return problem


func test_two_batches_five_updates_and_a_clean_load() -> String:
	var calls: Array[int] = [0]
	var signs := PickupGlint.new(48, func(batch: PickupGlint) -> void:
		calls[0] += 1
		for i: int in 48:
			batch.mark(Vector3.RIGHT * i, Vector2.ZERO, false))
	World.new()._tree().root.add_child(signs)
	for frame: int in 60:
		signs._process(1.0 / 60.0)
	var problem := ""
	if signs.get_child_count() != 2 or signs.rings.visible_instance_count != 48 or calls[0] != 5:
		problem = "Expected two shared drawings and five updates, got %d and %d." % [signs.get_child_count(), calls[0]]
	GameState.farm_loaded.emit()
	if signs.rings.visible_instance_count or signs.sparks.visible_instance_count:
		problem = "Old signs survived loading a farm."
	signs.free()
	return problem
