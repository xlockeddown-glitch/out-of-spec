extends RefCounted
## Slice 330: cooking. Recipe resolution, experiment discovery and failure, recipe cards,
## meal buffs (apply, expire, replace), cooking consuming ingredients, the save roundtrip,
## the training table and the fish hook. Every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const HIGH_XP: int = 50000000


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(330330)
	gs.local_player_id = ME
	gs.player_skill_xp = { ME: { "cooking": HIGH_XP } }
	return gs


func _crops(gs: GameStateScript, crop_id: String, count: int, in_spec: bool = true) -> void:
	for n: int in count:
		gs.harvest_bin.append({ "crop_id": crop_id, "in_spec": in_spec })


func _crop_count(gs: GameStateScript, crop_id: String) -> int:
	var n: int = 0
	for entry: Dictionary in gs.harvest_bin:
		if str(entry.get("crop_id", "")) == crop_id:
			n += 1
	return n


func test_cooking_recipes_and_ingredients_load_with_enough_variety() -> String:
	var ids: Array[String] = Cooking.recipe_ids()
	if ids.size() < 40:
		return "Expected 40+ recipes, found %d." % ids.size()
	var how: Dictionary = {}
	for id: String in ids:
		var r: Dictionary = Cooking.recipe(id)
		how[str(r["how_learned"])] = true
		for ing: Variant in r["ingredients"]:
			if Cooking.ingredient(str(ing)).is_empty():
				return "%s uses an unknown ingredient %s." % [id, ing]
		if float((r["buff"] as Dictionary)["magnitude"]) > MealBuffs.MAX_MAGNITUDE:
			return "%s buffs more than %.0f%%." % [id, MealBuffs.MAX_MAGNITUDE * 100.0]
		if str((r["buff"] as Dictionary)["kind"]) not in MealBuffs.KINDS:
			return "%s has an unknown buff kind." % id
	for kind: String in ["start", "card", "experiment"]:
		if not how.has(kind):
			return "No recipe is learned by %s." % kind
	return ""


func test_resolve_matches_exact_ingredients_in_any_order() -> String:
	var a: Dictionary = Cooking.resolve(["lensberry", "bubble_pods", "lensberry"])
	if str(a.get("id", "")) != "berry_broth":
		return "Two lensberries and a pod should resolve to berry_broth, got %s." % [a]
	var b: Dictionary = Cooking.resolve(["bubble_pods", "lensberry", "lensberry"])
	if str(b.get("id", "")) != "berry_broth":
		return "Order must not matter."
	if not Cooking.resolve(["lensberry", "bubble_pods", "lensberry", "dust_turnip"]).is_empty():
		return "An extra ingredient must not match."
	if not Cooking.resolve(["lensberry"]).is_empty():
		return "Too little must not match."
	if not Cooking.resolve([]).is_empty():
		return "An empty pot matches nothing."
	return ""


func test_resolve_takes_any_fish_for_the_fish_tag() -> String:
	var r: Dictionary = Cooking.resolve(["fish_carp", "biscuit_reed"])
	if str(r.get("id", "")) != "fish_fry":
		return "Any fish plus a reed should resolve to fish_fry, got %s." % [r]
	return ""


func test_cooking_consumes_ingredients_and_gives_a_dish_and_xp() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = {}
	_crops(gs, "biscuit_reed", 3)
	var before: int = gs.skill_xp("cooking")
	var out: Dictionary = gs.cook_dish("reed_porridge", ME)
	var problem := ""
	if not bool(out.get("ok", false)):
		problem = "Cooking failed: %s" % [out]
	elif _crop_count(gs, "biscuit_reed") != 1:
		problem = "Two reeds should be used up, %d left of 3." % _crop_count(gs, "biscuit_reed")
	elif int((gs.dishes_held[ME] as Dictionary).get("reed_porridge", 0)) != 1:
		problem = "The dish is not in hand."
	elif gs.skill_xp("cooking") <= before:
		problem = "Cooking paid no XP."
	elif Cooking.cooked_count(gs, ME, "reed_porridge") != 1:
		problem = "The cooked count did not rise."
	gs.free()
	return problem


func test_cooking_refuses_when_ingredients_are_short_and_takes_nothing() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 1)
	var out: Dictionary = gs.cook_dish("reed_porridge", ME)
	var problem := ""
	if bool(out.get("ok", true)):
		problem = "Cooking with one reed should be refused."
	elif _crop_count(gs, "biscuit_reed") != 1:
		problem = "A refused cook took ingredients."
	elif gs.dishes_held.has(ME):
		problem = "A refused cook made a dish."
	gs.free()
	return problem


func test_cooking_refuses_below_the_recipe_level_and_unknown_recipes() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = {}
	_crops(gs, "lensberry", 3)
	_crops(gs, "bubble_pods", 3)
	var problem := ""
	if bool(gs.cook_dish("berry_broth", ME).get("ok", true)):
		problem = "An experiment recipe cooked without being discovered."
	elif bool(gs.cook_dish("no_such_dish", ME).get("ok", true)):
		problem = "A missing recipe cooked."
	elif Cooking.status(gs, ME, "turnip_soup") != "locked":
		problem = "A level 8 start recipe should be locked at level 1, is %s." % Cooking.status(gs, ME, "turnip_soup")
	gs.free()
	return problem


func test_experiment_discovers_a_recipe_then_it_can_be_cooked() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "lensberry", 2)
	_crops(gs, "bubble_pods", 1)
	var xp_before: int = gs.skill_xp("cooking")
	var out: Dictionary = gs.experiment_dish(["lensberry", "bubble_pods", "lensberry"], ME)
	var problem := ""
	if str(out.get("result", "")) != "discovered":
		problem = "Expected a discovery, got %s." % [out]
	elif not Cooking.is_known(gs, ME, "berry_broth"):
		problem = "The recipe was not learned."
	elif _crop_count(gs, "lensberry") != 0 or _crop_count(gs, "bubble_pods") != 0:
		problem = "The ingredients were not used."
	elif gs.skill_xp("cooking") <= xp_before:
		problem = "Discovery paid no XP."
	elif int((gs.dishes_held[ME] as Dictionary).get("berry_broth", 0)) != 1:
		problem = "The discovered dish is not in hand."
	else:
		_crops(gs, "lensberry", 2)
		_crops(gs, "bubble_pods", 1)
		if not bool(gs.cook_dish("berry_broth", ME).get("ok", false)):
			problem = "A discovered recipe would not cook."
	gs.free()
	return problem


func test_experiment_failure_wastes_ingredients_names_a_silly_dish_and_pays_xp() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "dust_turnip", 1)
	_crops(gs, "lensberry", 1)
	var xp_before: int = gs.skill_xp("cooking")
	var out: Dictionary = gs.experiment_dish(["dust_turnip", "lensberry"], ME)
	var problem := ""
	if str(out.get("result", "")) != "failed":
		problem = "Expected a failure, got %s." % [out]
	elif str(out.get("name", "")) == "" or str(out["name"]) not in Cooking.FAIL_DISHES:
		problem = "A failure needs a silly name from the list."
	elif _crop_count(gs, "dust_turnip") != 0 or _crop_count(gs, "lensberry") != 0:
		problem = "A failed experiment should use the ingredients up."
	elif gs.skill_xp("cooking") != xp_before + Cooking.source_xp(Cooking.FAIL_SOURCE):
		problem = "A failure pays the cook_fail XP."
	elif Cooking.fail_name(["a", "b"]) != Cooking.fail_name(["b", "a"]):
		problem = "The same set must make the same silly dish."
	gs.free()
	return problem


func test_experiment_refuses_what_you_do_not_hold_and_known_recipes_cost_nothing() -> String:
	var gs: GameStateScript = _state()
	var problem := ""
	if str(gs.experiment_dish(["lensberry"], ME).get("result", "")) != "refused":
		problem = "Experimenting with nothing in hand should be refused."
	else:
		_crops(gs, "biscuit_reed", 2)
		var out: Dictionary = gs.experiment_dish(["biscuit_reed", "biscuit_reed"], ME)
		if str(out.get("result", "")) != "known" or _crop_count(gs, "biscuit_reed") != 2:
			problem = "A known recipe should say so and take nothing, got %s." % [out]
	gs.free()
	return problem


func test_experiment_refuses_non_ingredients_and_the_fish_tag_and_takes_nothing() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 2)
	var problem := ""
	for bad: Array in [["no_such_thing"], ["fish_any"], ["biscuit_reed", "fish_any"], ["biscuit_reed", "weird id"]]:
		var out: Dictionary = gs.experiment_dish(bad, ME)
		if str(out.get("result", "")) != "refused" or bool(out.get("ok", true)):
			problem = "%s should be refused, got %s." % [bad, out]
			break
		if _crop_count(gs, "biscuit_reed") != 2:
			problem = "%s took ingredients." % [bad]
			break
	gs.free()
	return problem


func test_experiment_on_a_recipe_you_may_not_make_refuses_and_takes_nothing() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp = {}
	_crops(gs, "lensberry", 2)
	_crops(gs, "bubble_pods", 3)
	_crops(gs, "dust_turnip", 1)
	_crops(gs, "biscuit_reed", 1)
	var problem := ""
	var before: int = gs.harvest_bin.size()
	var under: Dictionary = gs.experiment_dish(["lensberry", "lensberry", "bubble_pods"], ME)
	var card: Dictionary = gs.experiment_dish(["bubble_pods", "bubble_pods", "bubble_pods", "dust_turnip", "biscuit_reed"], ME)
	if str(under.get("result", "")) != "refused" or not str(under["text"]).contains("level"):
		problem = "An under-level experiment recipe should refuse with a level hint: %s." % [under]
	elif str(card.get("result", "")) != "refused":
		problem = "An unlearned card recipe should refuse: %s." % [card]
	elif gs.harvest_bin.size() != before or gs.dishes_held.has(ME):
		problem = "A refused experiment took ingredients or gave a dish."
	else:
		gs.player_skill_xp = { ME: { "cooking": HIGH_XP } }
		var card_high: Dictionary = gs.experiment_dish(["bubble_pods", "bubble_pods", "bubble_pods", "dust_turnip", "biscuit_reed"], ME)
		if str(card_high.get("result", "")) != "refused" or not str(card_high["text"]).contains("card") or gs.harvest_bin.size() != before:
			problem = "A card recipe at level should still need the card: %s." % [card_high]
	gs.free()
	return problem


## A stand-in for the Fishing slice: ids as it lists them, take_fish that can be told to fail.
func _fake_fishing(items: Array, fail: bool) -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends RefCounted\nstatic var held: Array = %s\nstatic var fail: bool = %s\nstatic func fish_items(_p: String) -> Array:\n\treturn held.duplicate()\nstatic func take_fish(_p: String, id: String) -> bool:\n\tif fail or not held.has(id):\n\t\treturn false\n\theld.erase(id)\n\treturn true\n" % [var_to_str(items), str(fail)]
	script.reload()
	return script


func test_fish_are_taken_by_the_id_fishing_listed_and_a_failed_take_gives_no_dish() -> String:
	var problem := ""
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 1)
	Cooking.fishing_override = _fake_fishing(["fish_carp"], false)
	var ok: Dictionary = gs.cook_dish("fish_fry", ME)
	if not bool(ok.get("ok", false)) or not (Cooking.fishing_override.get("held") as Array).is_empty():
		problem = "A fish listed as fish_carp should be taken as fish_carp: %s." % [ok]
	gs.free()
	if problem == "":
		gs = _state()
		_crops(gs, "biscuit_reed", 1)
		Cooking.fishing_override = _fake_fishing(["carp"], true)
		var out: Dictionary = gs.cook_dish("fish_fry", ME)
		if bool(out.get("ok", true)) or gs.dishes_held.has(ME) or _crop_count(gs, "biscuit_reed") != 1:
			problem = "A failed fish take must refuse with nothing used: %s." % [out]
		gs.free()
	Cooking.fishing_override = null
	return problem


func test_cooking_commands_refuse_bad_input_through_farm_commands() -> String:
	for case: Array in [
		[&"cook_dish", [5]], [&"cook_dish", []], [&"eat_dish", [[]]], [&"experiment_dish", ["not_an_array"]], [&"experiment_dish", []],
	]:
		if FarmCommands.problem(case[0], case[1]) == "":
			return "%s with %s should be a problem." % [case[0], case[1]]
		if typeof(FarmCommands.refusal(case[0], "no")) == TYPE_NIL:
			return "%s refusal has no shape." % case[0]
	for good: Array in [[&"cook_dish", ["reed_porridge"]], [&"eat_dish", ["reed_porridge"]], [&"experiment_dish", [["a"]]]]:
		if FarmCommands.problem(good[0], good[1]) != "":
			return "%s should be a valid request: %s." % [good[0], FarmCommands.problem(good[0], good[1])]
	return ""


func test_a_recipe_card_teaches_once_and_unlocks_cooking() -> String:
	var gs: GameStateScript = _state()
	var problem := ""
	if Cooking.status(gs, ME, "turnip_bake") != "unknown":
		problem = "A card recipe should start unknown."
	elif not gs.learn_recipe(ME, "turnip_bake"):
		problem = "The card did not teach."
	elif gs.learn_recipe(ME, "turnip_bake"):
		problem = "A second card should teach nothing."
	elif gs.learn_recipe(ME, "no_such_dish"):
		problem = "An unknown recipe id taught something."
	elif Cooking.status(gs, ME, "turnip_bake") != "known":
		problem = "The learned recipe is not known."
	else:
		_crops(gs, "dust_turnip", 3)
		_crops(gs, "suncatch_squash", 1)
		var xp_before: int = gs.skill_xp("cooking")
		var out: Dictionary = gs.cook_dish("turnip_bake", ME)
		if not bool(out.get("ok", false)):
			problem = "The learned recipe would not cook: %s" % [out]
		elif gs.skill_xp("cooking") - xp_before < Cooking.source_xp(Cooking.CARD_SOURCE):
			problem = "The first cook of a card recipe should pay the card bonus."
	gs.free()
	return problem


func test_cards_are_per_player() -> String:
	var gs: GameStateScript = _state()
	gs.learn_recipe(ME, "turnip_bake")
	var problem := ""
	if Cooking.status(gs, "player_2", "turnip_bake") == "known":
		problem = "Player 2 learned player 1's card."
	gs.free()
	return problem


func test_meal_buffs_apply_cap_expire_and_replace() -> String:
	MealBuffs.clear()
	var problem := ""
	if MealBuffs.factor(MealBuffs.MOVE_SPEED, ME, 0.0) != 1.0:
		problem = "No buff should leave the factor at 1."
	elif not MealBuffs.apply(ME, MealBuffs.MOVE_SPEED, 0.40, 9999.0, 100.0):
		problem = "A valid buff was refused."
	elif absf(MealBuffs.factor(MealBuffs.MOVE_SPEED, ME, 101.0) - 1.15) > 0.0001:
		problem = "Magnitude must cap at 15%%: %f." % MealBuffs.factor(MealBuffs.MOVE_SPEED, ME, 101.0)
	elif MealBuffs.remaining(ME, MealBuffs.MOVE_SPEED, 100.0) > MealBuffs.MAX_DURATION_S:
		problem = "Duration must be capped."
	elif MealBuffs.factor(MealBuffs.MOVE_SPEED, ME, 100.0 + MealBuffs.MAX_DURATION_S + 1.0) != 1.0:
		problem = "The buff did not expire."
	else:
		MealBuffs.clear()
		MealBuffs.apply(ME, MealBuffs.STAMINA, 0.10, 60.0, 0.0)
		if absf(MealBuffs.factor(MealBuffs.STAMINA, ME, 1.0) - 0.9) > 0.0001:
			problem = "Stamina buff should cut the drain to 0.9."
		MealBuffs.apply(ME, MealBuffs.STAMINA, 0.05, 30.0, 10.0)
		if absf(MealBuffs.factor(MealBuffs.STAMINA, ME, 11.0) - 0.95) > 0.0001:
			problem = "The newest buff of a kind should replace the old one."
		elif MealBuffs.active(ME, 11.0).size() != 1:
			problem = "Only one buff per kind: %s." % [MealBuffs.active(ME, 11.0)]
		elif MealBuffs.apply(ME, "bogus", 0.1, 10.0, 0.0):
			problem = "An unknown kind was accepted."
		elif MealBuffs.factor(MealBuffs.STAMINA, "player_2", 11.0) != 1.0:
			problem = "Buffs are per player."
	MealBuffs.clear()
	return problem


func test_eating_a_dish_takes_it_and_its_buff_applies() -> String:
	MealBuffs.clear()
	var gs: GameStateScript = _state()
	gs.dishes_held[ME] = { "reed_porridge": 1 }
	var problem := ""
	if gs.eat_dish("reed_porridge", ME) != "":
		problem = "Eating a held dish should work."
	elif gs.dishes_held[ME].has("reed_porridge"):
		problem = "The dish was not used up."
	elif gs.eat_dish("reed_porridge", ME) == "":
		problem = "Eating with none left should be refused."
	elif not MealBuffs.apply_dish(ME, "reed_porridge", 0.0):
		problem = "The dish gave no buff."
	elif MealBuffs.active(ME, 1.0).is_empty():
		problem = "The buff is not active."
	gs.free()
	MealBuffs.clear()
	return problem


func test_displayable_dishes_and_the_display_hook() -> String:
	var gs: GameStateScript = _state()
	gs.dishes_held[ME] = { "reed_porridge": 2, "pod_mash": 1 }
	var seen: Array[String] = []
	gs.dish_displayed.connect(func(id: String) -> void: seen.append(id))
	var dishes: Array[Dictionary] = Cooking.displayable_dishes(gs, ME)
	var problem := ""
	if dishes.size() != 2:
		problem = "Expected 2 displayable dishes, got %d." % dishes.size()
	elif not gs.display_dish("pod_mash", ME) or seen != ["pod_mash"]:
		problem = "display_dish should emit dish_displayed."
	elif gs.display_dish("roast_turnip", ME):
		problem = "A dish you do not hold cannot be displayed."
	gs.free()
	return problem


func test_cooking_state_survives_a_save_roundtrip() -> String:
	var gs: GameStateScript = _state()
	gs.learn_recipe(ME, "turnip_bake")
	gs.dishes_held[ME] = { "reed_porridge": 2 }
	var data: Variant = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var gs2: GameStateScript = _state()
	var problem := ""
	if not data is Dictionary:
		problem = "The save did not parse."
	else:
		var why: String = gs2.farm_dict_problem(data)
		if why != "":
			problem = "Valid cooking data was rejected: %s" % why
		else:
			why = gs2.farm_from_dict(data)
			if why != "":
				problem = "Loading failed: %s" % why
			elif not Cooking.is_known(gs2, ME, "turnip_bake"):
				problem = "The learned recipe was lost."
			elif int((gs2.dishes_held.get(ME, {}) as Dictionary).get("reed_porridge", 0)) != 2:
				problem = "The dishes in hand were lost or not integers: %s." % [gs2.dishes_held]
	gs.free()
	gs2.free()
	return problem


func test_an_old_save_without_the_cooking_keys_loads_empty() -> String:
	var gs: GameStateScript = _state()
	var data: Dictionary = gs.farm_to_dict()
	data.erase("recipes_known")
	data.erase("dishes_held")
	var gs2: GameStateScript = _state()
	gs2.recipes_known = { "x": { "y": 1 } }
	var problem := ""
	var why: String = gs2.farm_dict_problem(data)
	if why != "":
		problem = "An old save was rejected: %s" % why
	else:
		why = gs2.farm_from_dict(data)
		if why != "":
			problem = "An old save failed to load: %s" % why
		elif not gs2.recipes_known.is_empty() or not gs2.dishes_held.is_empty():
			problem = "Missing keys should load empty."
	gs.free()
	gs2.free()
	return problem


func test_a_bad_cooking_save_is_rejected() -> String:
	var gs: GameStateScript = _state()
	var data: Dictionary = gs.farm_to_dict()
	data["dishes_held"] = "soup"
	var problem := ""
	if gs.farm_dict_problem(data) == "":
		problem = "A string for dishes_held should be rejected."
	gs.free()
	return problem


func test_cooking_training_table_is_complete_and_sorted() -> String:
	var gs: GameStateScript = _state()
	var table: Array = DataManager.get_record(&"skills", "cooking", "skills").get("training", [])
	var problem := ""
	var sources: Dictionary = {}
	var last: int = 0
	var last_tier: int = 1
	if table.size() < 12:
		problem = "Need at least 12 training rows, found %d." % table.size()
	for row: Variant in table:
		if problem != "":
			break
		var src: String = str(row["source"])
		var record: Dictionary = DataManager.get_record(&"skills", src, "xp_sources")
		sources[src] = true
		if record.is_empty():
			problem = "Row source %s is not an xp source." % src
		elif int(record.get("xp", -1)) != int(row["xp"]):
			problem = "Row %s pays %d but the source pays %s." % [src, int(row["xp"]), record.get("xp")]
		elif str(record.get("skill", "cooking")) != "cooking":
			problem = "Source %s belongs to another skill." % src
		elif int(row["min_level"]) < last:
			problem = "Rows are not sorted at %s." % src
		elif int(row["min_level"]) - last_tier > 5 and last > 0:
			problem = "More than 5 levels pass before %s." % src
		last = int(row["min_level"])
		last_tier = last
	if problem == "" and sources.size() < 12:
		problem = "Need 12 distinct sources, found %d." % sources.size()
	if problem == "" and not gs.training_gaps("cooking").is_empty():
		problem = "Training gaps: %s" % [gs.training_gaps("cooking")]
	gs.free()
	return problem


func test_fish_hook_returns_nothing_when_fishing_is_absent() -> String:
	if Cooking.fishing_script() != null:
		return ""
	if not Cooking.fish_ingredients(ME).is_empty():
		return "Fish ingredients should be empty without Fishing."
	if Cooking.take_fish(ME, "fish_carp"):
		return "take_fish should be false without Fishing."
	var gs: GameStateScript = _state()
	var problem := ""
	if Cooking.have(gs, ME, "fish_any") != 0:
		problem = "No fish should be held."
	elif bool(gs.cook_dish("fish_fry", ME).get("ok", true)):
		problem = "A fish recipe cooked with no fish."
	gs.free()
	return problem


## Slice 324's colony ruin hands over "recipe_card_colony_stew" as a cache item.
func test_the_colony_recipe_card_item_teaches() -> String:
	var gs: GameStateScript = _state()
	if Cooking.recipe("colony_stew").is_empty():
		return "colony_stew is not in the recipe data."
	gs._grant_walk_reward({ "items": { GameStateScript.RECIPE_CARD_PREFIX + "colony_stew": 1 } }, ME)
	if Cooking.status(gs, ME, "colony_stew") != "known":
		return "The colony card did not teach the recipe."
	return ""
