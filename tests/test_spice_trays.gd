extends RefCounted
## Spice trays: every cookbook ingredient can be got again, spices grow from a find plus Seed
## Stock, and a Nutrient Pack adds to a harvest.

const FarmScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const GUEST: String = "player_2"
const PACK: String = "feed_nutrient_pack"
const GOOD: String = "walk_collectibles/"


func _farm() -> FarmScript:
	var farm: FarmScript = FarmScript.new()
	farm.build_registry()
	farm.set_world_seed(414)
	farm.local_player_id = ME
	farm.credits = 500
	for who: String in [ME, GUEST]:
		for skill: String in ["hydroponics", "cooking", "trading"]:
			farm.add_skill_xp(who, skill, farm.xp_for_level(99))
	return farm


func _crop(item: String) -> Dictionary:
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		if crop.item == item:
			return crop
	return {}


func _spices() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		if HydroRules.is_spice(crop):
			out.append(crop)
	return out


## Every item some on-foot cache pays: { item: [area id, cache id] }.
func _cache_items() -> Dictionary:
	var out: Dictionary = {}
	for area_id: String in WalkArea.ids():
		for cache: Dictionary in WalkArea.get_area(area_id).caches:
			for item: Variant in (cache.get("reward", {}) as Dictionary).get("items", {}):
				if not out.has(item):
					out[item] = [area_id, str(cache.id)]
	return out


## True when `good` can be got as often as wanted. `seen` stops two swaps vouching for each other.
func _repeats(good: String, caches: Dictionary, seen: Array[String] = []) -> bool:
	if good in ["stone", "crystal_ore"]:
		return true
	if good in seen:
		return false
	var trail: Array[String] = seen.duplicate()
	trail.append(good)
	var crop: Dictionary = _crop(good.trim_prefix(GOOD))
	if not crop.is_empty():
		var grows: bool = not HydroRules.is_spice(crop) or caches.has(crop.item)
		var wanted: Dictionary = crop.get("needs", {})
		for item: String in wanted:
			if item != crop.item and not _repeats(GOOD + item, caches, trail):
				grows = false
		if grows:
			return true
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		if line.kind == "buy" and line.good == good:
			return true
		if line.kind == "barter" and line["get"] == good and _repeats(line.good, caches, trail):
			return true
	return false


## True when landing a fish brings `item` every time, not once: Lantern Roe on the clean river.
func _comes_with_every_catch(item: String) -> bool:
	if item != DownstreamCase.ROE:
		return false
	var farm := _farm()
	(farm.downstream_state.marks as Array).assign(DownstreamCase.ORDER)
	for time: int in 3:
		for species: String in DownstreamCase.ROE_FISH:
			DownstreamCase.give_roe(farm, species)
	var held: int = int(farm.walk_collectibles.get(item, 0))
	farm.free()
	return held > 0 and held == 3 * DownstreamCase.ROE_FISH.size()


func test_every_recipe_can_be_cooked_again_and_again() -> String:
	var problems: Array[String] = []
	var caches: Dictionary = _cache_items()
	for id: String in Cooking.recipe_ids():
		for item: Variant in Cooking.recipe(id)["ingredients"]:
			var source: String = str(Cooking.ingredient(str(item)).get("source", ""))
			if source == "catch" and _comes_with_every_catch(str(item)):
				continue
			if source != "crop" and source != "fish" and not _repeats(GOOD + str(item), caches):
				problems.append("%s needs %s, which runs out." % [id, item])
	return "\n".join(problems)


func test_every_tray_crop_is_an_ingredient_and_no_two_recipes_clash() -> String:
	var problems: Array[String] = []
	var used: Dictionary = {}
	for id: String in Cooking.recipe_ids():
		var r: Dictionary = Cooking.recipe(id)
		for item: Variant in r["ingredients"]:
			used[item] = true
		var ids: Array = Cooking.slots(r).map(func(slot: String) -> String: return "fish_carp" if slot == Cooking.FISH_TAG else slot)
		if str(Cooking.resolve(ids).get("id", "")) != id:
			problems.append("%s cannot be told from %s." % [id, Cooking.resolve(ids).get("id", "nothing")])
		if (r["tags"] as Array).has("tray") and str(r["how_learned"]) not in ["start", "experiment"]:
			problems.append("%s needs a card that nothing hands out." % id)
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		if not used.has(crop.item) or Cooking.ingredient(crop.item).is_empty():
			problems.append("%s grows in a tray but goes in no dish." % crop.item)
		if HydroRules.item_name(crop.item) != Cooking.ingredient_name(crop.item):
			problems.append("%s has two names." % crop.item)
	return "\n".join(problems)


## Plants, waits, harvests and cooks one pepper through the host's command table.
func _grow_and_cook(who: String) -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var previous: Node = FarmCommands.state
	var elapsed: float = GameClock.elapsed_days
	FarmCommands.state = farm
	farm.player_places[who] = [ZonePresence.DOME, 0]
	farm.walk_collectibles = { "vent_pepper": 1, "seed_stock": 1 }
	farm.learn_recipe(who, "vent_curry")
	for crop: String in ["dust_turnip", "dust_turnip", "bubble_pods"]:
		farm.harvest_bin.append({ "crop_id": crop, "in_spec": true })
	var said: String = str(FarmCommands.execute(who, &"hydro_plant", [0, "tray_vent_pepper", 1]))
	if said != "" or not farm.walk_collectibles.is_empty() or farm.credits != 500 - int(_crop("vent_pepper").solution_cost):
		problems.append("Planting should take the pepper, the seed and the solution: %s %s." % [said, farm.walk_collectibles])
	if str(HydroRules.tray(farm, 0).get("player", "")) != who:
		problems.append("The tray should be the planter's own.")
	if str(FarmCommands.execute(who, &"hydro_harvest", [0])) == "":
		problems.append("The pepper came up at once.")
	GameClock.elapsed_days = float(int(HydroRules.tray(farm, 0).get("ready_day", 0)))
	said = str(FarmCommands.execute(who, &"hydro_harvest", [0]))
	if said != "" or farm.walk_collectibles != { "vent_pepper": 3 }:
		problems.append("The tray should give three peppers: %s %s." % [said, farm.walk_collectibles])
	var dish: Dictionary = preload("res://tests/helpers/cook.gd").cook(farm, "vent_curry", who)
	if not bool(dish.get("ok", false)) or farm.walk_collectibles != { "vent_pepper": 2 }:
		problems.append("A grown pepper should cook: %s." % dish)
	GameClock.elapsed_days = elapsed
	FarmCommands.state = previous
	farm.free()
	return "\n".join(problems)


func test_the_host_grows_and_cooks_a_spice() -> String:
	return _grow_and_cook(ME)


func test_a_guest_grows_and_cooks_a_spice() -> String:
	return _grow_and_cook(GUEST)


func test_a_short_planting_is_refused_and_takes_nothing() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	for case: Array in [
		[{ "seed_stock": 5 }, 500, HydroRules.NOT_FOUND_YET],
		[{ "vent_pepper": 1 }, 500, "Seed Stock"],
		[{ "vent_pepper": 1, "seed_stock": 1 }, 1, "10 CR"],
	]:
		farm.walk_collectibles.assign(case[0])
		farm.credits = case[1]
		var said: String = HydroRules.plant(farm, 0, "tray_vent_pepper", ME, 5)
		if not said.contains(case[2]) or farm.walk_collectibles != case[0] or farm.credits != case[1] or not farm.hydro_trays.is_empty():
			problems.append("%s with %d CR: said '%s' and left %s, %d CR." % [case[0], case[1], said, farm.walk_collectibles, farm.credits])
	farm.free()
	return "\n".join(problems)


func test_two_trays_cannot_trade_the_last_pepper_for_extra_seed_without_asking() -> String:
	var farm := _farm()
	var commands := preload("res://scripts/autoload/FarmCommands.gd").new()
	commands.state = farm
	var cache: Array = _cache_items()["vent_pepper"]
	farm.walk_areas = { cache[0]: { "levers": [], "looted": [cache[1]] } }
	farm.walk_collectibles = { "vent_pepper": 1, "seed_stock": 4 }
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	farm.player_places[GUEST] = [ZonePresence.DOME, 0]
	var crop := _crop("vent_pepper")
	var shown := int(HydroRules.needs(farm, crop)[HydroRules.SEED])
	var problem := ""
	if commands.execute(ME, &"hydro_plant", [0, "no_such_crop", shown]) != "Unknown crop.":
		problem = "An unknown crop must be refused before comparing seed counts."
	elif commands.execute(ME, &"hydro_plant", [0, crop.id, shown]) != "":
		problem = "The first tray should take the pepper."
	elif commands.execute(GUEST, &"hydro_plant", [1, crop.id, shown]) == "" or not HydroRules.tray(farm, 1).is_empty():
		problem = "The second tray should ask before using extra seed."
	elif farm.walk_collectibles != { "seed_stock": 3 } or farm.credits != 500 - int(crop.solution_cost):
		problem = "The refused tray spent seed or credits."
	elif commands.execute(GUEST, &"hydro_plant", [1, crop.id, shown + HydroRules.REGROW_SEEDS]) != "":
		problem = "A new press with the extra seed should work."
	commands.free()
	farm.free()
	return problem


func test_a_spice_found_once_and_used_up_can_still_be_grown() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var caches: Dictionary = _cache_items()
	for crop: Dictionary in _spices():
		farm.hydro_trays = {}
		farm.walk_collectibles = {}
		farm.walk_areas = {}
		if HydroRules.was_found(farm, crop.item) or HydroRules.shown_name(farm, crop) != HydroRules.UNFOUND:
			problems.append("%s is named before anyone found it." % crop.item)
		if not caches.has(crop.item):
			problems.append("No cache holds %s." % crop.item)
			continue
		farm.walk_areas = { caches[crop.item][0]: { "levers": [], "looted": [caches[crop.item][1]] } }
		var cost: int = 1 + HydroRules.REGROW_SEEDS
		farm.walk_collectibles = { "seed_stock": cost - 1 }
		if HydroRules.plant(farm, 0, crop.id, ME, 5) == "" or farm.walk_collectibles != { "seed_stock": cost - 1 }:
			problems.append("%s regrew for too little seed." % crop.item)
		farm.walk_collectibles = { "seed_stock": cost }
		var said: String = HydroRules.plant(farm, 0, crop.id, ME, 5)
		if said != "" or not farm.walk_collectibles.is_empty() or HydroRules.shown_name(farm, crop) != str(crop.display_name):
			problems.append("%s should regrow from seed once found: '%s'." % [crop.item, said])
	farm.free()
	return "\n".join(problems)


func test_a_nutrient_pack_adds_one_to_a_spice_and_leaves_the_day_cuts_alone() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.walk_collectibles = { "mine_cumin": 1, "seed_stock": 1 }
	if HydroRules.plant(farm, 0, "tray_mine_cumin", ME, 10) != "":
		return "The spice should plant."
	var ready: int = int(HydroRules.tray(farm, 0).ready_day)
	var held: int = farm.skill_xp("hydroponics", ME)
	if not HydroRules.tend(farm, 0, PACK, ME, 10).contains("Nutrient Pack") or str(HydroRules.tray(farm, 0).tends) != "":
		problems.append("A feed with no pack was allowed.")
	farm.walk_collectibles = { "nutrient_pack": 2 }
	if HydroRules.tend(farm, 0, PACK, ME, 10) != "" or HydroRules.tend(farm, 0, PACK, ME, 10) == "" or farm.walk_collectibles != { "nutrient_pack": 1 }:
		problems.append("One pack, once a cycle: %s left." % farm.walk_collectibles)
	if int(HydroRules.tray(farm, 0).ready_day) != ready or farm.skill_xp("hydroponics", ME) != held:
		problems.append("A pack should change neither the day nor the xp.")
	for treatment: String in ["top_up_solution", "check_ph", "flush_salts"]:
		HydroRules.tend(farm, 0, treatment, ME, 10)
	if int(HydroRules.tray(farm, 0).ready_day) != maxi(11, ready - HydroRules.TEND_CUT_MAX):
		problems.append("A pack used up one of the day cuts.")
	# The bonus lives in the tray's own treatment list, so it survives a save.
	var copy := _farm()
	var why: String = copy.farm_from_dict(farm.farm_to_dict())
	if why != "" or HydroRules.harvest(copy, 0, ME, 99) != "" or int(copy.walk_collectibles.get("mine_cumin", 0)) != int(_crop("mine_cumin").yield) + 1:
		problems.append("The fed spice should give one more after a load: %s %s." % [why, copy.walk_collectibles])
	copy.free()
	farm.free()
	return "\n".join(problems)


func test_a_nutrient_pack_is_refused_on_a_sellable_crop_and_kept() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	for who: String in [ME, GUEST]:
		for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
			if HydroRules.is_spice(crop):
				continue
			farm.hydro_trays.clear()
			farm.walk_collectibles = { "nutrient_pack": 3 }
			farm.credits = 500
			if HydroRules.plant(farm, 0, crop.id, who, 10) != "":
				problems.append("%s should plant." % crop.id)
				continue
			if HydroRules.tend(farm, 0, PACK, who, 10) != HydroRules.SPICE_ONLY:
				problems.append("%s should refuse the pack for %s." % [crop.id, who])
			if farm.walk_collectibles != { "nutrient_pack": 3 } or str(HydroRules.tray(farm, 0).tends) != "":
				problems.append("%s used up the pack: %s." % [crop.id, farm.walk_collectibles])
			HydroRules.harvest(farm, 0, who, 99)
			if int(farm.walk_collectibles.get(crop.item, 0)) != int(crop.yield):
				problems.append("%s gave %s, not %d." % [crop.id, farm.walk_collectibles.get(crop.item, 0), int(crop.yield)])
	# A tray an older build fed a pack must not pay the bonus on a sellable crop either.
	farm.hydro_trays = { "0": { "crop": "hydro_melon", "planted_day": 1, "ready_day": 2, "player": ME, "tends": PACK } }
	farm.walk_collectibles = {}
	HydroRules.harvest(farm, 0, ME, 99)
	if int(farm.walk_collectibles.get("hydro_melon", 0)) != int(_crop("hydro_melon").yield):
		problems.append("An old fed melon still got the bonus.")
	if not HydroRules.treatment_text(farm, DataManager.get_record(&"hydro_crops", PACK, "treatments")).contains("spice"):
		problems.append("The pack's text should say it is for spice crops.")
	farm.free()
	return "\n".join(problems)


func test_no_crop_earns_more_from_a_pack_than_the_pack_costs() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var cost: int = TradeRules.value_of(GOOD + "nutrient_pack")
	var bonus: int = int(DataManager.get_record(&"hydro_crops", PACK, "treatments").get("yield_bonus", 0))
	for crop: Dictionary in DataManager.get_records(&"hydro_crops", "crops"):
		farm.hydro_trays.clear()
		farm.walk_collectibles = { "nutrient_pack": 1, "seed_stock": 1, str(crop.item): 1 }
		farm.credits = 500
		HydroRules.plant(farm, 0, crop.id, ME, 10)
		if HydroRules.tend(farm, 0, PACK, ME, 10) != "":
			continue
		var worth: int = bonus * TradeRules.value_of(GOOD + str(crop.item))
		if worth > cost:
			problems.append("%s: a pack adds %d CR, a pack costs %d CR." % [crop.id, worth, cost])
		for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
			if str(line.get("good", "")) == GOOD + str(crop.item) or str(line.get("get", "")) == GOOD + str(crop.item):
				problems.append("%s takes a pack and has trader line %s." % [crop.id, line.id])
	farm.free()
	return "\n".join(problems)


func test_an_old_half_grown_tray_loads_and_harvests() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	var data: Dictionary = farm.farm_to_dict()
	data["hydro_trays"] = { "0": { "crop": "hydro_beans", "planted_day": 4.0, "ready_day": 8.0, "player": ME, "tends": "check_ph" } }
	var why: String = farm.farm_from_dict(data)
	if why != "" or HydroRules.harvest(farm, 0, ME, 7) == "" or HydroRules.harvest(farm, 0, ME, 8) != "":
		problems.append("The old tray should load and wait for its day. %s" % why)
	if int(farm.walk_collectibles.get("hydro_beans", 0)) != int(_crop("hydro_beans").yield):
		problems.append("The old tray should give its usual beans: %s." % farm.walk_collectibles)
	farm.free()
	return "\n".join(problems)


func test_the_trader_swaps_for_salt_crumbs_and_seed() -> String:
	var farm := _farm()
	var problems: Array[String] = []
	farm.crystal_ore = 10
	farm.walk_collectibles = { "hydro_greens": 20 }
	for case: Array in [["barter_ore_salt", "ice_salt"], ["barter_greens_crumb", "crisp_crumb"], ["barter_greens_seed", "seed_stock"]]:
		var said: String = TradeRules.execute(farm, case[0], "barter", 10, ME, 3)
		if said != "" or int(farm.walk_collectibles.get(case[1], 0)) < 1:
			problems.append("%s gave no %s: '%s'." % [case[0], case[1], said])
	farm.free()
	return "\n".join(problems)


func test_bad_needs_and_bonuses_are_refused_by_the_loader() -> String:
	var problems: Array[String] = []
	var crop: Dictionary = _crop("vent_pepper").duplicate()
	var treatment: Dictionary = DataManager.get_record(&"hydro_crops", PACK, "treatments").duplicate()
	if HydroRules.crop_problem(crop) != "" or HydroRules.treatment_problem(treatment) != "":
		problems.append("Shipped rows were refused.")
	for bad: Variant in [[], "seed", { "seed_stock": 0 }, { "seed_stock": 1.5 }, { "seed_stock": true }, { "": 1 }, { 3: 1 }]:
		crop["needs"] = bad
		treatment["needs"] = bad
		if HydroRules.crop_problem(crop) == "" or HydroRules.treatment_problem(treatment) == "":
			problems.append("needs = %s was accepted." % [bad])
	treatment.erase("needs")
	for bad: Variant in [0, -1, 1.5, true, "1"]:
		treatment["yield_bonus"] = bad
		if HydroRules.treatment_problem(treatment) == "":
			problems.append("yield_bonus = %s was accepted." % [bad])
	return "\n".join(problems)


func test_the_tray_screen_takes_focus_and_says_what_a_planting_needs() -> String:
	var problems: Array[String] = []
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var held: Dictionary = GameState.walk_collectibles
	var areas: Dictionary = GameState.walk_areas
	GameState.walk_collectibles = {}
	GameState.walk_areas = {}
	var ui := HydroTrayUI.new()
	root.add_child(ui)
	ui.open()
	if not ui.visible or root.gui_get_focus_owner() != ui._slots:
		problems.append("Opening the trays should focus the tray picker.")
	for index: int in ui._crops.item_count:
		if ui._crops.get_item_metadata(index).item == "vent_pepper":
			ui._crops.select(index)
	ui._refresh()
	if ui._crops.text.contains("Pepper") or ui._planting.text != HydroRules.NOT_FOUND_YET:
		problems.append("An unfound spice was named: '%s' '%s'." % [ui._crops.text, ui._planting.text])
	GameState.walk_collectibles = { "vent_pepper": 2 }
	GameState.cooking_changed.emit()
	for part: String in ["1 Vent Pepper (you have 2)", "1 Seed Stock (you have 0)", "gives 3"]:
		if not ui._planting.text.contains(part):
			problems.append("The planting line should say '%s': '%s'." % [part, ui._planting.text])
	if not ui._crops.text.contains("Vent Pepper"):
		problems.append("A found spice should be named: '%s'." % ui._crops.text)
	# A teammate used the last pepper between the last refresh and the press.
	var cache: Array = _cache_items()["vent_pepper"]
	GameState.walk_areas = { cache[0]: { "levers": [], "looted": [cache[1]] } }
	GameState.walk_collectibles.erase("vent_pepper")
	var sent: Array = []
	var guest := FarmCommands.guest
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		sent.append([action, args])
		return "Try again."
	ui._plant.pressed.emit()
	ui._plant.pressed.emit()  # The answer refreshed the line.
	FarmCommands.remote = remote
	FarmCommands.guest = guest
	if sent != [[&"hydro_plant", [0, "tray_vent_pepper", 1]], [&"hydro_plant", [0, "tray_vent_pepper", 1 + HydroRules.REGROW_SEEDS]]]:
		problems.append("The tray must send each count as last shown. Sent %s." % [sent])
	for index: int in ui._treatments.item_count:
		if ui._treatments.get_item_metadata(index).id == PACK:
			ui._treatments.select(index)
	ui._refresh()
	if not ui._treating.text.contains("1 Nutrient Pack (you have 0)"):
		problems.append("The feed line should say what it takes: '%s'." % ui._treating.text)
	GameState.walk_collectibles = held
	GameState.walk_areas = areas
	root.remove_child(ui)
	ui.free()
	return "\n".join(problems)
