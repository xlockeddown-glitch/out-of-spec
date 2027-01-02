extends RefCounted
## Slice 330: cooking. Recipe resolution, experiment discovery and failure, recipe cards,
## meal buffs (apply, expire, replace), cooking consuming ingredients, the save roundtrip,
## the training table and the fish hook. Every GameState is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const GUEST: String = "player_2"
const QUEST_RECIPE: String = "thin_air_broth"
const HIGH_XP: int = 50000000
const Cook: GDScript = preload("res://tests/helpers/cook.gd")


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
	for kind: String in ["start", "card", "experiment", "quest"]:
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
	var out: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, "reed_porridge", ME)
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
	var out: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, "reed_porridge", ME)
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
	if bool(preload("res://tests/helpers/cook.gd").cook(gs, "berry_broth", ME).get("ok", true)):
		problem = "An experiment recipe cooked without being discovered."
	elif bool(preload("res://tests/helpers/cook.gd").cook(gs, "no_such_dish", ME).get("ok", true)):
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
	var out: Dictionary = Cook.experiment(gs, ["lensberry", "bubble_pods", "lensberry"], ME)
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
		if not bool(preload("res://tests/helpers/cook.gd").cook(gs, "berry_broth", ME).get("ok", false)):
			problem = "A discovered recipe would not cook."
	gs.free()
	return problem


func test_experiment_failure_wastes_ingredients_names_a_silly_dish_and_pays_xp() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "dust_turnip", 1)
	_crops(gs, "lensberry", 1)
	var xp_before: int = gs.skill_xp("cooking")
	var out: Dictionary = Cook.experiment(gs, ["dust_turnip", "lensberry"], ME)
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
	if str(Cook.experiment(gs, ["lensberry"], ME).get("result", "")) != "refused":
		problem = "Experimenting with nothing in hand should be refused."
	else:
		_crops(gs, "biscuit_reed", 2)
		var out: Dictionary = Cook.experiment(gs, ["biscuit_reed", "biscuit_reed"], ME)
		if str(out.get("result", "")) != "known" or _crop_count(gs, "biscuit_reed") != 2:
			problem = "A known recipe should say so and take nothing, got %s." % [out]
	gs.free()
	return problem


func test_experiment_refuses_non_ingredients_and_the_fish_tag_and_takes_nothing() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 2)
	var problem := ""
	for bad: Array in [["no_such_thing"], ["fish_any"], ["biscuit_reed", "fish_any"], ["biscuit_reed", "weird id"]]:
		var out: Dictionary = Cook.experiment(gs, bad, ME)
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
	var under: Dictionary = Cook.experiment(gs, ["lensberry", "lensberry", "bubble_pods"], ME)
	var card: Dictionary = Cook.experiment(gs, ["bubble_pods", "bubble_pods", "bubble_pods", "dust_turnip", "biscuit_reed"], ME)
	if str(under.get("result", "")) != "refused" or not str(under["text"]).contains("level"):
		problem = "An under-level experiment recipe should refuse with a level hint: %s." % [under]
	elif str(card.get("result", "")) != "refused":
		problem = "An unlearned card recipe should refuse: %s." % [card]
	elif gs.harvest_bin.size() != before or gs.dishes_held.has(ME):
		problem = "A refused experiment took ingredients or gave a dish."
	else:
		gs.player_skill_xp = { ME: { "cooking": HIGH_XP } }
		var card_high: Dictionary = Cook.experiment(gs, ["bubble_pods", "bubble_pods", "bubble_pods", "dust_turnip", "biscuit_reed"], ME)
		if str(card_high.get("result", "")) != "refused" or not str(card_high["text"]).contains("card") or gs.harvest_bin.size() != before:
			problem = "A card recipe at level should still need the card: %s." % [card_high]
	gs.free()
	return problem


## A stand-in for the Fishing slice: ids as it lists them, take_fish that can be told to fail.
func _fake_fishing(items: Array, fail: bool) -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends RefCounted\nstatic var held: Array = %s\nstatic var fail: bool = %s\nstatic func hook_ids(_p: String) -> Array:\n\treturn held.duplicate()\nstatic func hook_take(_p: String, id: String) -> bool:\n\tif fail or not held.has(id):\n\t\treturn false\n\theld.erase(id)\n\treturn true\n" % [var_to_str(items), str(fail)]
	script.reload()
	return script


func test_fish_are_taken_by_the_id_fishing_listed_and_a_failed_take_gives_no_dish() -> String:
	var problem := ""
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 1)
	Cooking.fishing_override = _fake_fishing(["fish_carp"], false)
	var ok: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, "fish_fry", ME)
	if not bool(ok.get("ok", false)) or not (Cooking.fishing_override.get("held") as Array).is_empty():
		problem = "A fish listed as fish_carp should be taken as fish_carp: %s." % [ok]
	gs.free()
	if problem == "":
		gs = _state()
		_crops(gs, "biscuit_reed", 1)
		Cooking.fishing_override = _fake_fishing(["carp"], true)
		var out: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, "fish_fry", ME)
		if bool(out.get("ok", true)) or gs.dishes_held.has(ME) or _crop_count(gs, "biscuit_reed") != 1:
			problem = "A failed fish take must refuse with nothing used: %s." % [out]
		gs.free()
	Cooking.fishing_override = null
	return problem


func test_any_fish_takes_the_cheapest_and_never_the_held_old_one() -> String:
	var bags: Dictionary = GameState.fish_bags.duplicate(true)
	var downstream: Dictionary = GameState.downstream_state.duplicate(true)
	var me: String = GameState.local_player_id
	var saved_hook: Script = Cooking.fishing_override
	Cooking.fishing_override = null
	GameState.fish_bags = {me: {"silt_sturgeon": [[190.0, 80.0, 10, 1]], "tilapia": [[20.0, 0.5, 1, 2]]}}
	var problem := ""
	var picks: Dictionary = Cooking.plan(GameState, me, {"ingredients": {"fish_any": 1}})
	if picks != {"fish_tilapia": 1}:
		problem = "The cheap fish should be cooked first, got %s." % [picks]
	GameState.downstream_state.marks = ["old_one"]
	GameState.downstream_state.old_one = {"player": me, "fish": "f2"}
	if problem == "" and (Cooking.fish_ingredients(me) != ["fish_silt_sturgeon"] or Cooking.take_fish(me, "fish_tilapia")):
		problem = "The fish waiting on Rick must not be cooked: %s." % [Cooking.fish_ingredients(me)]
	Cooking.fishing_override = saved_hook
	GameState.fish_bags = bags
	GameState.downstream_state = downstream
	return problem


func test_crops_owed_to_lin_are_not_cooked_and_the_reason_is_told() -> String:
	var gs: GameStateScript = _state()
	gs.harvest_bin.append({ "crop_id": "biscuit_reed", "in_spec": true, "advance": 12 })
	var r: Dictionary = { "ingredients": { "biscuit_reed": 1 } }
	var problem := ""
	if Cooking.have(gs, ME, "biscuit_reed") != 0 or not Cooking.shortage(gs, ME, r).contains("Lin"):
		problem = "An owed crop must not count, and the reason must name Lin."
	var out: Dictionary = Cook.experiment(gs, ["biscuit_reed"], ME)
	if problem == "" and (not str(out.get("text", "")).contains("Lin") or gs.harvest_bin.size() != 1):
		problem = "The pot must refuse an owed crop and say why: %s." % [out]
	_crops(gs, "biscuit_reed", 1)
	if problem == "" and (not Cooking.consume(gs, ME, { "biscuit_reed": 1 }) or gs.harvest_bin.size() != 1 or int(gs.harvest_bin[0].get("advance", 0)) != 12):
		problem = "The paid-for crop is cooked and the owed one stays."
	gs.free()
	return problem


func test_the_pot_is_only_for_a_cook_at_the_stove() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "lensberry", 1)
	gs.player_places = { ME: [ZonePresence.FARM, 0] }
	var out: Dictionary = gs.experiment_dish(["lensberry"], ME)
	var problem := "" if not bool(out.get("ok", true)) and gs.harvest_bin.size() == 1 else "A cook away from the dome spent a crop: %s." % [out]
	gs.free()
	return problem


func test_a_missing_second_fish_preserves_the_first_and_other_ingredients() -> String:
	var gs: GameStateScript = _state()
	_crops(gs, "biscuit_reed", 1)
	gs.walk_collectibles = { "ice_salt": 1 }
	var saved_hook: Script = Cooking.fishing_override
	Cooking.fishing_override = _fake_fishing(["carp"], false)
	var ingredients := { "fish_carp": 2, "biscuit_reed": 1, "ice_salt": 1 }
	var consumed: bool = Cooking.consume(gs, ME, ingredients)
	var held: Array = Cooking.fishing_override.get("held")
	var problem := ""
	if consumed or held != ["carp"] or _crop_count(gs, "biscuit_reed") != 1 or gs.walk_collectibles != { "ice_salt": 1 }:
		problem = "A short catch must refuse without taking its fish, crops or crawl ingredients."
	else:
		Cooking.fishing_override = _fake_fishing(["carp", "carp"], false)
		consumed = Cooking.consume(gs, ME, ingredients)
		held = Cooking.fishing_override.get("held")
		if not consumed or not held.is_empty() or _crop_count(gs, "biscuit_reed") != 0 or int(gs.walk_collectibles.get("ice_salt", 0)) != 0:
			problem = "With two fish held, cooking must consume both fish and the other ingredients."
	Cooking.fishing_override = saved_hook
	gs.free()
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
		var out: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, "turnip_bake", ME)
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


func test_three_veins_completion_teaches_its_quest_recipe_to_participants() -> String:
	var gs: GameStateScript = _state()
	var quest: Dictionary = DataManager.get_record(&"quests", "three_veins", "quests")
	var present: Array[String] = [ME, GUEST]
	var entry: Dictionary = QuestEngine._accepted(gs, quest, present, ME)
	entry["players"] = present.duplicate()
	entry["steps_done"] = ["veins"]
	QuestEngine._finish(gs, quest, entry, present, ME)
	var problem := ""
	if Cooking.status(gs, ME, QUEST_RECIPE) != "known":
		problem = "Finishing Three Veins must teach Thin Air Broth to the quest's owner."
	elif not Cooking.is_known(gs, GUEST, QUEST_RECIPE):
		problem = "Finishing Three Veins must teach Thin Air Broth to the other participant too."
	gs.free()
	return problem


func test_farm_quest_completion_teaches_known_players_without_an_owner() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp[GUEST] = { "cooking": HIGH_XP }
	var present: Array[String] = [ME]
	var problem := ""
	if not QuestEngine.complete_now(gs, "three_veins", present):
		problem = "Three Veins did not complete through the farm quest engine."
	elif not Cooking.is_known(gs, ME, QUEST_RECIPE) or not Cooking.is_known(gs, GUEST, QUEST_RECIPE):
		problem = "Finishing Three Veins must teach the local player and known guests."
	gs.free()
	return problem


func test_loading_three_veins_backfills_its_recipe_once() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp[GUEST] = { "cooking": HIGH_XP }
	var quest: Dictionary = DataManager.get_record(&"quests", "three_veins", "quests")
	var present: Array[String] = [ME]
	var entry: Dictionary = QuestEngine._accepted(gs, quest, present)
	gs.quest_state["three_veins"] = entry
	var problem: String = gs.farm_from_dict(gs.farm_to_dict())
	if problem == "" and not gs.recipes_known.is_empty():
		problem = "An unfinished Three Veins must not teach a recipe on load."
	if problem == "":
		entry["steps_done"] = ["veins"]
		entry["done"] = entry["accepted"]
		gs.quest_state["three_veins"] = entry
		var data: Dictionary = gs.farm_to_dict()
		data.erase("recipes_known")
		problem = gs.farm_from_dict(data)
		if problem == "" and (not Cooking.is_known(gs, ME, QUEST_RECIPE) or not Cooking.is_known(gs, GUEST, QUEST_RECIPE)):
			problem = "Loading a completed Three Veins must teach Thin Air Broth to known players."
	if problem == "":
		var migrated: Dictionary = gs.farm_to_dict()
		problem = gs.farm_from_dict(migrated)
		if problem == "" and (gs.recipes_known != migrated["recipes_known"] or gs.phone_log != migrated["phone_log"]):
			problem = "Reloading must preserve the recipes and phone log without duplicate rewards."
	gs.free()
	return problem


func test_a_friend_who_joins_later_learns_a_finished_farm_quests_recipe() -> String:
	var gs: GameStateScript = _state()
	var present: Array[String] = [ME]
	var problem := ""
	var early: String = gs.let_in_guest("a".repeat(32), {}, present)
	if Cooking.is_known(gs, early, QUEST_RECIPE):
		problem = "A guest must not know the recipe before Three Veins is done."
	elif not QuestEngine.complete_now(gs, "three_veins", present):
		problem = "Three Veins did not complete through the farm quest engine."
	var late: String = gs.let_in_guest("b".repeat(32), {}, present)
	if problem == "" and not Cooking.is_known(gs, late, QUEST_RECIPE):
		problem = "A guest who joins after Three Veins must learn Thin Air Broth on the way in."
	var lines: int = gs.phone_log.size()
	if problem == "" and gs.let_in_guest("b".repeat(32), {}, present) != late:
		problem = "The same guest must come back as the same player."
	elif problem == "" and gs.phone_log.size() != lines:
		problem = "Coming back must not tell the recipe again."
	gs.free()
	return problem


func test_player_scope_backfill_teaches_each_owner_from_the_whole_map() -> String:
	var gs: GameStateScript = _state()
	var third := "player_3"
	gs.player_skill_xp[GUEST] = { "cooking": HIGH_XP }
	gs.player_skill_xp[third] = { "cooking": HIGH_XP }
	# No shipped player-scope quest pays a recipe, so a player-scope copy of Three Veins is used.
	var quest: Dictionary = (DataManager.get_record(&"quests", "three_veins", "quests") as Dictionary).duplicate(true)
	quest["scope"] = QuestEngine.SCOPE_PLAYER
	# Only GUEST and the third player finished it; ME has not.
	for who: String in [GUEST, third]:
		var solo: Array[String] = [who]
		var entry: Dictionary = QuestEngine._accepted(gs, quest, solo, who)
		entry["steps_done"] = ["veins"]
		entry["done"] = entry["accepted"]
		gs.player_quest_state[who] = { "three_veins": entry }
	gs.recipes_known.clear()
	QuestEngine.backfill_recipe_rewards(gs, [quest])
	var problem := ""
	if problem == "":
		if not Cooking.is_known(gs, GUEST, QUEST_RECIPE) or not Cooking.is_known(gs, third, QUEST_RECIPE):
			problem = "Backfill must teach every owner who finished their own Three Veins."
		elif Cooking.is_known(gs, ME, QUEST_RECIPE):
			problem = "Backfill must not teach a player who never finished Three Veins."
	gs.free()
	return problem


func test_validator_needs_recipe_rewards_to_name_a_real_recipe() -> String:
	var quest: Dictionary = (DataManager.get_record(&"quests", "three_veins", "quests") as Dictionary).duplicate(true)
	if QuestEngine.data_problem(quest) != "":
		return "Three Veins should validate: %s" % QuestEngine.data_problem(quest)
	var rewards: Dictionary = quest["rewards"]
	rewards["recipe_no_such_dish"] = true
	if QuestEngine.data_problem(quest) == "":
		return "A recipe_<id> reward naming no recipe must be a data problem."
	rewards.erase("recipe_no_such_dish")
	rewards["recipe_" + QUEST_RECIPE] = "yes"
	if QuestEngine.data_problem(quest) == "":
		return "A recipe_<id> reward that is not true must be a data problem."
	rewards["recipe_" + QUEST_RECIPE] = false
	if QuestEngine.data_problem(quest) == "":
		return "A recipe_<id> reward of false must be a data problem."
	return ""


func test_experiment_refusal_points_to_the_quest() -> String:
	var gs: GameStateScript = _state()
	gs.walk_collectibles = { "aquifer_moss": 1 }
	_crops(gs, "bubble_pods", 2)
	_crops(gs, "dust_turnip", 1)
	var out: Dictionary = Cook.experiment(gs, ["aquifer_moss", "bubble_pods", "bubble_pods", "dust_turnip"], ME)
	var reason: String = str(out.get("text", "")).to_lower()
	var problem := ""
	if str(out.get("result", "")) != "refused" or not reason.contains("quest") or reason.contains("card"):
		problem = "An experiment on an unlearned quest recipe should point to its quest, got %s." % [out]
	elif gs.harvest_bin.size() != 3 or gs.walk_collectibles != { "aquifer_moss": 1 } or gs.dishes_held.has(ME):
		problem = "Refusing the experiment must preserve the ingredients and give no dish."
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


func test_loading_or_starting_a_farm_clears_meal_buffs() -> String:
	var gs: GameStateScript = _state()
	var saved_day: float = GameClock.elapsed_days
	var saved_arrive_from: String = ZoneDepth.arrive_from
	MealBuffs.clear()
	MealBuffs.apply_dish(ME, "reed_porridge", 0.0)
	var why: String = gs.farm_from_dict(gs.farm_to_dict())
	var problem := ""
	if why != "":
		problem = "Loading the farm failed: %s" % why
	elif not MealBuffs.active(ME, 1.0).is_empty():
		problem = "Loading a farm should clear the previous farm's meal buffs."
	else:
		MealBuffs.apply_dish(ME, "reed_porridge", 0.0)
		GameClock.elapsed_days = 0.0
		gs.new_farm()
		if not MealBuffs.active(ME, 1.0).is_empty():
			problem = "Starting a farm should clear the previous farm's meal buffs."
	MealBuffs.clear()
	GameClock.elapsed_days = saved_day
	ZoneDepth.arrive_from = saved_arrive_from
	gs.free()
	return problem


func test_guest_rejoining_same_farm_keeps_meal_buff_without_extending_it() -> String:
	var host: GameStateScript = _state()
	var other_host: GameStateScript = _state()
	other_host.set_world_seed(host.world_seed + 77)
	var guest: GameStateScript = _state()
	var gid: String = "player_2"
	host.guest_ids["tok_a"] = gid
	host.next_player_number = 3
	other_host.guest_ids["tok_a"] = gid
	other_host.next_player_number = 3
	guest.local_player_id = gid
	var saved_guest: bool = FarmCommands.guest
	var saved_open: bool = SaveGame.farm_open
	var saved_day: float = GameClock.elapsed_days
	var saved_arrive: String = ZoneDepth.arrive_from
	FarmCommands.guest = true
	MealBuffs.clear()
	var problem: String = ""
	var join_err: String = FarmSync.join(FarmSync.capture(host), guest)
	if join_err != "":
		problem = "First guest join failed: %s" % join_err
	if problem == "":
		MealBuffs.apply(gid, MealBuffs.MOVE_SPEED, 0.10, 120.0)
		var expires_before: float = float(MealBuffs._active[gid][MealBuffs.MOVE_SPEED]["expires"])
		# Same player rejoins the same farm: boost stays with the exact same expiry.
		if FarmSync.join(FarmSync.capture(host), guest) != "":
			problem = "Guest rejoin failed."
		elif MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED) <= 0.0:
			problem = "Rejoining the same farm cleared the running meal boost."
		elif float(MealBuffs._active[gid][MealBuffs.MOVE_SPEED]["expires"]) != expires_before:
			problem = "Rejoining changed the boost expiry time."
	# Joining a different farm clears the boost.
	if problem == "":
		if FarmSync.join(FarmSync.capture(other_host), guest) != "":
			problem = "Joining another farm failed."
		elif MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED) > 0.0:
			problem = "Joining a different farm must clear the boost."
	# Loading a local save still clears the boost.
	if problem == "":
		MealBuffs.apply(gid, MealBuffs.MOVE_SPEED, 0.10, 120.0)
		if guest.farm_from_dict(host.farm_to_dict()) != "" or MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED) > 0.0:
			problem = "Loading a save must clear the boost."
	MealBuffs.clear()
	FarmCommands.guest = saved_guest
	SaveGame.farm_open = saved_open
	GameClock.elapsed_days = saved_day
	ZoneDepth.arrive_from = saved_arrive
	host.free()
	other_host.free()
	guest.free()
	return problem


func test_farm_sync_notifies_cooking_when_crawl_ingredients_change() -> String:
	var gs: GameStateScript = _state()
	var before: Dictionary = gs.farm_to_dict()
	var observed: Array[Dictionary] = []
	gs.cooking_changed.connect(func() -> void: observed.append(gs.walk_collectibles.duplicate()))
	gs.walk_collectibles = { "ice_salt": 1 }
	FarmSync._show_changes(gs, before, false)
	var problem := ""
	if observed != [{ "ice_salt": 1 }]:
		problem = "A guest should receive cooking_changed with the new crawl ingredients, got %s." % [observed]
	gs.free()
	return problem


func test_busy_cooking_ui_keeps_the_pending_command() -> String:
	var ui := CookingUI.new()
	ui._note = Label.new()
	ui.add_child(ui._note)
	ui._note.text = "Waiting"
	var was_guest: bool = FarmCommands.guest
	var old_remote: Callable = FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = Callable()
	var problem := ""
	for command: Callable in [ui._cook.bind("reed_porridge"), ui._eat.bind("reed_porridge")]:
		ui._busy = true
		await command.call()
		if not ui._busy or ui._note.text != "Waiting":
			problem = "%s interrupted the pending kitchen command." % command.get_method()
			break
	FarmCommands.remote = old_remote
	FarmCommands.guest = was_guest
	ui.free()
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
	elif bool(preload("res://tests/helpers/cook.gd").cook(gs, "fish_fry", ME).get("ok", true)):
		problem = "A fish recipe cooked with no fish."
	gs.free()
	return problem


func test_crawl_cache_recipe_rewards_teach_every_present_player() -> String:
	var gs: GameStateScript = _state()
	gs.player_skill_xp["player_3"] = { "cooking": HIGH_XP }
	var saved_players: Array[String] = CoopSession.players
	CoopSession.players = [GUEST]
	var before: int = gs.phone_count
	gs._grant_walk_reward({ "recipes": ["turnip_bake"], "items": { ColonyRuin.RECIPE_CARD: 1 } }, GUEST)
	CoopSession.players = saved_players
	var problem := ""
	for pid: String in [ME, GUEST]:
		if not Cooking.is_known(gs, pid, "turnip_bake") or not Cooking.is_known(gs, pid, "colony_stew"):
			problem = "Both cache reward forms should teach %s." % pid
			break
	if gs.phone_count != before + 2:
		problem = "Each of the two shared cards should post just once."
	if problem == "" and gs.recipes_known.has("player_3"):
		problem = "The cache taught a player who was absent."
	gs.free()
	return problem


## Slice 452: a pad keeps a real focus when the friend list opens, closes or a dish is given, and
## back closes only the list while it is open.
func test_kitchen_friend_list_keeps_a_pad_focus_and_back_closes_only_the_list() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var held: Array = [CoopSession.players.duplicate(), GameState.local_player_id, GameState.player_places.duplicate(), GameState.dishes_held.duplicate(true)]
	CoopSession.players.assign([ME, GUEST])
	GameState.local_player_id = ME
	GameState.player_places = { ME: [ZonePresence.DOME, 0], GUEST: [ZonePresence.DOME, 0] }
	GameState.dishes_held = { ME: { "reed_porridge": 1, "reed_stew": 1 } }
	var ui := CookingUI.new()
	tree.root.add_child(ui)
	ui.open()
	await tree.process_frame
	var problem := ""
	var give: Button = ui._body.find_child("Give_reed_porridge", true, false) as Button
	if give == null:
		problem = "No GIVE button for the dish."
	else:
		give.pressed.emit()
		await tree.process_frame
		var hands: Node = ui._body.find_child("Friends", true, false)
		var owner: Control = tree.root.gui_get_focus_owner()
		if hands == null or owner == null or not hands.is_ancestor_of(owner):
			problem = "The pad is not on a friend when the list opens."
		else:
			var back := InputEventAction.new()
			back.action = &"ui_cancel"
			back.pressed = true
			ui._unhandled_input(back)
			await tree.process_frame
			owner = tree.root.gui_get_focus_owner()
			if not ui.visible or ui._giving != "" or ui._body.find_child("Friends", true, false) != null:
				problem = "Back should close only the friend list."
			elif owner == null or not ui.is_ancestor_of(owner) or owner.is_queued_for_deletion():
				problem = "The pad lost its focus when the list closed."
			else:
				ui._pick_friend("reed_porridge")
				await tree.process_frame
				await ui._give("reed_porridge", GUEST)
				await tree.process_frame
				owner = tree.root.gui_get_focus_owner()
				if not ui.visible or owner == null or not ui.is_ancestor_of(owner) or owner.is_queued_for_deletion() or (owner is BaseButton and (owner as BaseButton).disabled):
					problem = "The pad lost its focus after a dish was given."
				elif ui._giving != "":
					problem = "The friend list stayed open after the gift."
	ui.hide()
	tree.root.remove_child(ui)
	ui.free()
	CoopSession.players.assign(held[0])
	GameState.local_player_id = held[1]
	GameState.player_places = held[2]
	GameState.dishes_held = held[3]
	return problem


func test_open_kitchen_tracks_company_ingredients_and_meal_time() -> String:
	var held: Array = [CoopSession.players, GameState.local_player_id, GameState.player_places,
		GameState.dishes_held, GameState.harvest_bin, MealBuffs._active]
	CoopSession.players = [ME, GUEST]
	GameState.local_player_id = ME
	GameState.player_places = {ME: [ZonePresence.DOME, 0]}
	GameState.dishes_held = {ME: {"reed_porridge": 1}}
	for id: String in Cooking.recipe_ids().slice(0, 20):
		GameState.dishes_held[ME][id] = 1
	GameState.harvest_bin = []
	MealBuffs._active = {}
	MealBuffs.apply_dish(ME, "reed_porridge")
	var ui := CookingUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.open()
	var problems: Array[String] = []
	if not ui._buff_line(Cooking.recipe("turnip_soup")).ends_with("150 seconds"):
		problems.append("A half minute was rounded away.")
	if not ui._active.visible or not ui._active.text.contains("Active:"):
		problems.append("No meal time shown.")
	# Half a second short of 60: exactly 60 can round up to 61 when no millisecond passes before the page reads it.
	MealBuffs._active[ME][MealBuffs.STAMINA].expires = MealBuffs.now_s() + 59.5
	ui._process(1.0)
	if not ui._active.text.contains("60 s left"):
		problems.append("The clock on the meal did not move.")
	MealBuffs._active[ME][MealBuffs.STAMINA].expires -= 60.0
	ui._process(1.0)
	if ui._active.visible:
		problems.append("An expired meal still shows.")
	if not ui._short.get("reed_porridge", false):
		problems.append("Porridge was ready with an empty bin.")
	# Leave focus on the last GIVE button, then scroll up to read the first rows.
	ui._pick_friend(Cooking.displayable_dishes(GameState, ME)[-1].id)
	for frame: int in 3:
		await ui.get_tree().process_frame
	ui._scroll.scroll_vertical = 40
	_crops(GameState, "biscuit_reed", 2)
	GameState.crops_changed.emit()
	for frame: int in 3:
		await ui.get_tree().process_frame
	if ui._scroll.scroll_vertical != 40:
		problems.append("A harvest moved the kitchen list.")
	if ui._short.get("reed_porridge", true):
		problems.append("The new harvest did not enable porridge.")
	if ui._body.find_child("Friends", true, false) != null:
		problems.append("A plate could leave the dome.")
	ui._scroll.scroll_vertical = 40
	GameState.player_places[GUEST] = [ZonePresence.DOME, 0]
	ui._process(0.1)
	for frame: int in 3:
		await ui.get_tree().process_frame
	if ui._scroll.scroll_vertical != 40:
		problems.append("A friend's arrival moved the kitchen list.")
	if ui._body.find_child("Friends", true, false) == null:
		problems.append("The new arrival cannot take a plate.")
	GameState.player_places.erase(GUEST)
	ui._process(0.1)
	if ui._body.find_child("Friends", true, false) != null:
		problems.append("The guest left but can still take a plate.")
	ui.free()
	CoopSession.players = held[0]
	GameState.local_player_id = held[1]
	GameState.player_places = held[2]
	GameState.dishes_held = held[3]
	GameState.harvest_bin = held[4]
	MealBuffs._active = held[5]
	return " ".join(problems)
