extends "res://tests/coop_farm.gd"
## Lantern Roe (slice 463): what the clean river gives a cook, and only a cook.

const HOST: String = GameState.HOST_PLAYER_ID
const ROE: String = DownstreamCase.ROE
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const HIGH_XP: int = 50000000


## `body` gets a farm of its own.
func _alone(body: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(463)
	farm.local_player_id = HOST
	var bank := WestRiver.bridge_at()
	farm.walkers_node = WalkersScript.new()
	farm.walkers_node.farm = farm
	farm.walkers_node.stand(HOST, Vector3(bank.x, 0, bank.y))
	var problem: String = body.call(farm)
	farm.walkers_node.free()
	farm.free()
	return problem


func _finish_story(farm: GameStateScript) -> void:
	farm.downstream_state = _told()


## The story as a finished farm keeps it.
func _told() -> Dictionary:
	var state: Dictionary = DownstreamCase.clean()
	state.marks.assign(DownstreamCase.ORDER)
	state.lent = true
	state.first_water = "farm"
	state.old_one = {"player": HOST, "fish": "f1"}
	state.ending = "keep"
	return state


func _roe(farm: GameStateScript) -> int:
	return int(farm.walk_collectibles.get(ROE, 0))


func _bite(species: String, spot: String = Fishing.WEST_RIVER) -> Dictionary:
	return {"ok": true, "spot": spot, "species": species, "t": Time.get_ticks_msec() - Fishing.MIN_REEL_MSEC}


func _reel(farm: GameStateScript, species: String, quality_pm: int = 900) -> Dictionary:
	farm._fish_bites[HOST] = _bite(species)
	return farm.fish_reel(quality_pm, HOST)


func test_no_roe_until_the_whole_story_is_told() -> String:
	return _alone(func(farm: GameStateScript) -> String:
		if DownstreamCase.problem(_told()) != "":
			return "The test's finished story is no real one: %s" % DownstreamCase.problem(_told())
		for i: int in DownstreamCase.ORDER.size():
			for id: String in DownstreamCase.ROE_FISH:
				var got: Dictionary = _reel(farm, id)
				if not got.get("ok", false) or got.get("roe", 0) != 0 or _roe(farm) != 0:
					return "%s gave roe before the beat %s: %s" % [id, DownstreamCase.ORDER[i], got]
			if "clean" in DownstreamCase.topics(farm, HOST).map(func(row: Dictionary) -> String: return row.id):
				return "Rick calls the river clean before the beat %s." % DownstreamCase.ORDER[i]
			farm.downstream_state.marks.append(DownstreamCase.ORDER[i])
		return "" if _reel(farm, DownstreamCase.ROE_FISH[0]).get("roe", 0) == 1 and _roe(farm) == 1 else "A clean river gives one roe."
	)


func test_one_for_each_of_the_two_fish_and_no_other() -> String:
	return _alone(func(farm: GameStateScript) -> String:
		_finish_story(farm)
		var told: Array[int] = [0]
		farm.cooking_changed.connect(func() -> void: told[0] += 1)
		for name: StringName in Fishing.species_ids():
			var id: String = String(name)
			var before: int = _roe(farm)
			var wanted: int = 1 if id in ["lantern_perch", "silt_sturgeon"] else 0
			var got: Dictionary = _reel(farm, id)
			if not got.get("ok", false) or got.roe != wanted or _roe(farm) != before + wanted:
				return "%s should give %d roe: %s, %d held." % [id, wanted, got.get("roe"), _roe(farm)]
			if farm.fish_reel(900, HOST).get("ok", false) or _roe(farm) != before + wanted:
				return "Reeling %s twice gave something twice." % id
			if _reel(farm, id, 0).get("ok", false) or _roe(farm) != before + wanted:
				return "%s got away and still gave roe." % id
		if told[0] != 2:
			return "The kitchen should hear of each roe once, heard %d." % told[0]
		for id: String in DownstreamCase.ROE_FISH:
			if Fishing.species(id).get("spots") != [Fishing.WEST_RIVER]:
				return "%s is meant to be a fish of Rick's river only." % id
		farm.walk_collectibles[ROE] = WalkAreaState.COUNT_MAX
		return "" if _reel(farm, "lantern_perch").roe == 0 and _roe(farm) == WalkAreaState.COUNT_MAX else "A full store takes no more."
	)


func test_a_pack_full_of_other_things_or_a_reel_too_soon_gives_none() -> String:
	return _alone(func(farm: GameStateScript) -> String:
		_finish_story(farm)
		farm._fish_bites[HOST] = _bite("lantern_perch")
		farm._fish_bites[HOST]["t"] = Time.get_ticks_msec()
		if farm.fish_reel(900, HOST).get("ok", false) or _roe(farm) != 0:
			return "A reel before the fish could be in gave something."
		for i: int in WalkAreaState.COLLECTIBLES_MAX:
			farm.walk_collectibles["kind_%d" % i] = 1
		var got: Dictionary = _reel(farm, "lantern_perch")
		return "" if got.get("ok", false) and got.roe == 0 and not farm.walk_collectibles.has(ROE) else "A pack with no room for a new kind took roe: %s" % [got]
	)


func test_a_guest_gets_exactly_one() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_finish_story(farm)
		farm.downstream_changed.emit()
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		_walk(who, WestRiver.bridge_at())
		farm._fish_bites[who] = _bite("lantern_perch")
		var got: Variant = _ask(guest, &"fish_reel", [900])
		if not got is Dictionary or not got.get("ok", false) or int(got.get("roe", 0)) != 1:
			return "The guest's perch should come with one roe: %s" % [got]
		# The answer, and the same answer again, late.
		FarmCommands.guest = true
		Fishing.apply_reply(copy, who, got)
		Fishing.apply_reply(copy, who, got)
		FarmCommands.guest = false
		var again: Variant = _ask(guest, &"fish_reel", [900])
		if again is Dictionary and again.get("ok", false):
			return "A second reel landed the same fish."
		_same(guest)
		if not _both(func() -> bool: return _roe(copy) == 1):
			return "The guest holds %d roe, the host %d." % [_roe(copy), _roe(farm)]
		_same(guest)
		FarmCommands.guest = true
		Fishing.apply_reply(copy, who, got)
		FarmCommands.guest = false
		if _roe(farm) != 1 or _roe(copy) != 1:
			return "One fish, one roe: the guest holds %d, the host %d." % [_roe(copy), _roe(farm)]
		if Cooking.have(copy, who, ROE) != 1 or not "clean" in DownstreamCase.topics(copy, who).map(func(row: Dictionary) -> String: return row.id):
			return "The guest's kitchen and the guest's Rick should both know."
		return ""
	)


func test_it_cannot_be_sold_shipped_or_swapped() -> String:
	return _alone(func(farm: GameStateScript) -> String:
		farm.walk_collectibles[ROE] = 50
		farm.player_skill_xp = {HOST: {"trading": HIGH_XP, "fabrication": HIGH_XP}}
		var good: String = FabRules.COLLECTIBLE_INPUT + ROE
		if TradeRules.value_of(good) != 0:
			return "Lantern Roe has a price."
		var before: int = farm.credits
		for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
			if good in [line.get("good"), line.get("get")]:
				return "The trader's screen lists Lantern Roe: %s" % line.id
			TradeRules.execute(farm, line.id, line.kind, 1, HOST)
		for id: String in [good, ROE]:
			for kind: String in ["sell", "barter"]:
				if TradeRules.execute(farm, id, kind, 1, HOST) == "":
					return "The trader took %s." % id
		var sold: Dictionary = farm.sell_fish(ROE, "", 1, HOST)
		if sold.get("ok", false):
			return "Rick's scales bought roe."
		for recipe: Dictionary in DataManager.get_records(&"fab_recipes", "recipes"):
			if (recipe.inputs as Dictionary).has(good):
				return "The workshop uses up roe: %s" % recipe.id
		if _roe(farm) != 50:
			return "Some roe went: %d left of 50 (credits %d, were %d)." % [_roe(farm), farm.credits, before]
		return ""
	)


func test_it_is_saved_and_an_old_farm_loads() -> String:
	return _alone(func(farm: GameStateScript) -> String:
		_finish_story(farm)
		_reel(farm, "silt_sturgeon")
		var data: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		var again: GameStateScript = GameStateScript.new()
		again.build_registry()
		var problem: String = again.farm_from_dict(data)
		if problem == "" and _roe(again) != 1:
			problem = "The roe did not come back."
		var old: Dictionary = data.duplicate(true)
		old.erase("walk_collectibles")
		old.erase("downstream_state")
		if problem == "":
			problem = again.farm_from_dict(old)
		if problem == "" and (_roe(again) != 0 or DownstreamCase.river_clean(again)):
			problem = "An old farm starts with no roe and no clean river."
		again.free()
		return problem
	)


func _with_roe() -> Array[String]:
	var out: Array[String] = []
	for id: String in Cooking.recipe_ids():
		if (Cooking.recipe(id).ingredients as Dictionary).has(ROE):
			out.append(id)
	return out


func test_both_dishes_cook_within_their_tier() -> String:
	var ids: Array[String] = _with_roe()
	if ids.size() != 2:
		return "Two recipes use roe, found %s." % [ids]
	var starts: int = 0
	for id: String in ids:
		var problem: String = _alone(func(farm: GameStateScript) -> String:
			var r: Dictionary = Cooking.recipe(id)
			farm.player_skill_xp = {HOST: {"cooking": HIGH_XP}}
			var pot: Array = []
			for part: String in r.ingredients:
				for n: int in int(r.ingredients[part]):
					pot.append(part)
					if Cooking.ingredient(part).source == "crop":
						farm.harvest_bin.append({"crop_id": part, "in_spec": true})
					else:
						farm.walk_collectibles[part] = int(farm.walk_collectibles.get(part, 0)) + 1
			var out: Dictionary = preload("res://tests/helpers/cook.gd").experiment(farm, pot, HOST) if r.how_learned == "experiment" else preload("res://tests/helpers/cook.gd").cook(farm, id, HOST)
			if not out.get("ok", false) or out.get("dish") != id or int(farm.dishes_held[HOST].get(id, 0)) != 1 or _roe(farm) != 0:
				return "%s did not cook: %s" % [id, out]
			# Cooked again it pays its tier's XP and no more.
			for part: String in r.ingredients:
				for n: int in int(r.ingredients[part]):
					if Cooking.ingredient(part).source == "crop":
						farm.harvest_bin.append({"crop_id": part, "in_spec": true})
					else:
						farm.walk_collectibles[part] = int(farm.walk_collectibles.get(part, 0)) + 1
			var paid: int = int(preload("res://tests/helpers/cook.gd").cook(farm, id, HOST).get("xp", 0))
			var mates: int = 0
			for other: String in Cooking.recipe_ids():
				var mate: Dictionary = Cooking.recipe(other)
				if mate.tier != r.tier or other in ids:
					continue
				mates += 1
				if paid > int(mate.xp) or r.buff.magnitude > mate.buff.magnitude or r.buff.duration_s > mate.buff.duration_s:
					return "%s beats %s: %d XP." % [id, other, paid]
			return "" if mates > 0 and r.buff.kind in MealBuffs.KINDS else "%s stands alone in its tier." % id
		)
		if problem != "":
			return problem
		var recipe: Dictionary = Cooking.recipe(id)
		if recipe.how_learned == "start":
			starts += 1
			if int(recipe.min_level) < 18 or int(recipe.min_level) > 24:
				return "%s should be known about when the fish are." % id
	return "" if starts >= 1 else "One of them must be known from its level."


func test_the_catch_card_says_so_and_fits() -> String:
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var bank := WestRiver.bridge_at()
	CoopWalkers.out[GameState.local_player_id] = [bank.x, 0.0, bank.y, 0.0, 0.0]
	var held: Dictionary = {"story": GameState.downstream_state, "items": GameState.walk_collectibles.duplicate(),
		"bags": GameState.fish_bags.duplicate(true), "log": GameState.fish_log.duplicate(true), "xp": GameState.player_skill_xp.duplicate(true)}
	var problem: String = ""
	for size: float in [1.0, 1.15, 1.25]:
		for clean: bool in [true, false]:
			if problem != "":
				break
			problem = await TextSize.new()._at(size, func() -> String:
				GameState.downstream_state = _told() if clean else DownstreamCase.clean()
				var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, Fishing.WEST_RIVER)
				await (Engine.get_main_loop() as SceneTree).process_frame
				ui._bar = FishingBar.new(1, 0.5)
				ui._bar.qualities.assign([0.9, 0.9, 0.9])
				ui._bar.finished = true
				GameState._fish_bites[GameState.local_player_id] = _bite("silt_sturgeon")
				await ui._reel()
				await (Engine.get_main_loop() as SceneTree).process_frame
				var said: String = ui._info.text
				var wrong: String = TextSize.new()._outside(ui)
				ui.free()
				if not said.contains("sturgeon"):
					return "The sturgeon was not landed: '%s'." % said
				if said.contains("Lantern Roe") != clean:
					return "On a %s river the card says '%s'." % ["clean" if clean else "dirty", said]
				return wrong)
	GameState.downstream_state = held.story
	GameState.walk_collectibles.assign(held.items)
	GameState.fish_bags = held.bags
	GameState.fish_log = held.log
	GameState.player_skill_xp = held.xp
	CoopWalkers.out = out
	GameState._fish_bites.clear()
	return problem


func test_every_line_is_there() -> String:
	for key: String in ["ask_clean", "reply_clean", "roe_line"]:
		if DownstreamCase.line(key) == "":
			return "data/downstream.json has no %s." % key
	if Cooking.ingredient_name(ROE) != "Lantern Roe" or Notebook.item_name(ROE) != "Lantern Roe":
		return "The kitchen and the notebook should call it Lantern Roe."
	return ""
