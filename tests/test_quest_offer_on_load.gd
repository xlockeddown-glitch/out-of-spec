extends RefCounted
## A save and reload offers what the same minute without a reload would: only a quest
## the save never knew is offered at once; the rest wait for dawn.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _fresh() -> Node:
	var state: Node = GameStateScript.new()
	state.build_registry()
	state.new_farm()
	# As a new farm is started: the first quests are offered before the first save.
	state.update_quests()
	return state


func _state_of(dict: Dictionary) -> Node:
	var state: Node = GameStateScript.new()
	state.build_registry()
	state.new_farm()
	state.farm_from_dict(dict)
	return state


func test_a_save_records_the_quests_it_knew() -> String:
	var state: Node = _fresh()
	var saved: Dictionary = state.farm_to_dict()
	state.free()
	if (saved.get("quests_known", []) as Array).size() != QuestEngine.all_ids().size() or QuestEngine.all_ids().is_empty():
		return "The save must list every quest id, got %s" % [saved.get("quests_known")]
	return ""


func test_a_reload_offers_nothing_a_day_early() -> String:
	var state: Node = _fresh()
	var saved: Dictionary = state.farm_to_dict()
	var before: Dictionary = (saved["quest_state"] as Dictionary).duplicate(true)
	# A quest whose offer is not yet in the farm: dropped from quest_state as if not yet offered.
	var held_back: Array = []
	for id: Variant in before.keys():
		held_back.append(id)
	if held_back.is_empty():
		state.free()
		return "A new farm should have offered quests"
	var drop: String = str(held_back[0])
	saved["quest_state"].erase(drop)
	var loaded: Node = _state_of(saved)
	loaded.update_quests_on_load()
	var offered: bool = (loaded.quest_state as Dictionary).has(drop)
	loaded.free()
	state.free()
	if offered:
		return "%s is known to the save and must wait for dawn, but a load offered it" % drop
	return ""


func test_an_old_save_missing_a_newer_quest_still_gets_it() -> String:
	var state: Node = _fresh()
	var saved: Dictionary = state.farm_to_dict()
	var offered: Array = (saved["quest_state"] as Dictionary).keys()
	if offered.is_empty():
		state.free()
		return "A new farm should have offered quests"
	var unknown: String = str(offered[0])
	saved["quest_state"].erase(unknown)
	(saved["quests_known"] as Array).erase(unknown)
	var loaded: Node = _state_of(saved)
	loaded.update_quests_on_load()
	var got: bool = (loaded.quest_state as Dictionary).has(unknown)
	loaded.free()
	state.free()
	return "" if got else "%s was new to the save and a load must offer it" % unknown


func test_a_save_without_the_field_keeps_todays_look() -> String:
	var state: Node = _fresh()
	var saved: Dictionary = state.farm_to_dict()
	var unknown: String = str((saved["quest_state"] as Dictionary).keys()[0])
	saved["quest_state"].erase(unknown)
	saved.erase("quests_known")
	var loaded: Node = _state_of(saved)
	loaded.update_quests_on_load()
	var got: bool = (loaded.quest_state as Dictionary).has(unknown)
	loaded.free()
	state.free()
	return "" if got else "An old save with no record must still get %s" % unknown


func test_loading_twice_changes_nothing() -> String:
	var state: Node = _fresh()
	var saved: Dictionary = state.farm_to_dict()
	var unknown: String = str((saved["quest_state"] as Dictionary).keys()[0])
	saved["quest_state"].erase(unknown)
	(saved["quests_known"] as Array).erase(unknown)
	var loaded: Node = _state_of(saved)
	loaded.update_quests_on_load()
	var once: Dictionary = (loaded.quest_state as Dictionary).duplicate(true)
	loaded.update_quests_on_load()
	var twice: Dictionary = loaded.quest_state
	var same: bool = once == twice
	loaded.free()
	state.free()
	return "" if same else "A second load changed the quests"


## Roz's quests come at once in play (claim_quests), but not because a farm was opened. The other four
## that do so are in test_load_offers.gd.
func test_a_reload_gives_first_barrel_no_earlier_than_dawn() -> String:
	var barrel: RefCounted = (load("res://tests/test_barrel_case.gd") as GDScript).new()
	return barrel._with_farm(func(farm: Node, walkers: Node) -> String:
		barrel._up(farm, walkers)
		farm.update_quests()
		if not farm.quest_state.has("first_barrel"):
			return "It could not be given at all, so the test shows nothing."
		farm.quest_state.erase("first_barrel")
		var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
		farm.update_quests_on_load()
		if why != "" or farm.quest_state.has("first_barrel"):
			return "Opening the farm gave First Barrel before dawn. " + why
		farm.update_quests()  # As each morning.
		return "" if farm.quest_state.has("first_barrel") else "Dawn did not give First Barrel.")
