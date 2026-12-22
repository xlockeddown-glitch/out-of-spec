extends RefCounted
## A cache in a walk-in area opens once for the whole farm. A friend who joins later, or was away
## that day, gets its recipe cards when they come in, with one line on the phone.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = "player_1"
const KEY: String = "late-friend"
const LINE_START: String = "COOKBOOK:"


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(330330)
	gs.local_player_id = HOST
	return gs


func _join(gs: GameStateScript, key: String = KEY) -> String:
	return gs.let_in_guest(key, {}, [HOST] as Array[String])


func _open(gs: GameStateScript, area_id: String, caches: Array) -> void:
	gs.walk_areas[area_id] = { "levers": [], "looted": caches }


func _lines(gs: GameStateScript) -> Array:
	return gs.phone_log.filter(func(line: String) -> bool: return line.begins_with(LINE_START))


func _cards() -> Array[String]:
	var out: Array[String] = []
	for id: String in Cooking.recipe_ids():
		if str(Cooking.recipe(id)["how_learned"]) == "card":
			out.append(id)
	return out


func test_every_recipe_card_is_in_a_cache_a_late_friend_can_be_caught_up_on() -> String:
	var gs: GameStateScript = _state()
	for area_id: String in WalkArea.ids():
		_open(gs, area_id, WalkArea.get_area(area_id).caches.map(func(cache: Dictionary) -> String: return cache["id"]))
	var found: Array[String] = Cooking.found_recipes(gs)
	var cards: Array[String] = _cards()
	var friend: String = _join(gs)
	var problem := ""
	for id: String in cards:
		if not id in found:
			problem = "No cache holds the card of %s." % id
		elif not (gs.recipes_known.get(friend, {}) as Dictionary).has(id):
			problem = "The friend never got %s." % id
	if problem == "" and (cards.is_empty() or found.size() != cards.size()):
		problem = "Expected the %d card recipes, found %s." % [cards.size(), found]
	if problem == "" and _lines(gs) != [Cooking.caught_up_line(cards.size())]:
		problem = "Expected one line for all of them, got %s." % [_lines(gs)]
	gs.free()
	return problem


func test_a_late_friend_gets_only_what_was_found_and_hears_it_once() -> String:
	var gs: GameStateScript = _state()
	_open(gs, IceCrawl.ID, ["c0", "c1"])
	_open(gs, ColonyRuin.ID, [])
	var friend: String = _join(gs)
	var book: Dictionary = gs.recipes_known.get(friend, {})
	var problem := ""
	if book != { "turnip_bake": 0, "fish_chowder": 0 }:
		problem = "Two open caches should teach two recipes, never cooked, got %s." % [book]
	elif _lines(gs) != [Cooking.caught_up_line(2)]:
		problem = "Expected one line for two recipes, got %s." % [_lines(gs)]
	elif gs.recipes_known.has(HOST):
		problem = "A friend coming in taught the host something."
	else:
		gs.recipes_known[friend]["turnip_bake"] = 3
		if _join(gs) != friend:
			problem = "The same key should be the same player."
		elif _lines(gs).size() != 1 or int(gs.recipes_known[friend]["turnip_bake"]) != 3:
			problem = "Coming back with nothing new should change and say nothing: %s, %s." % [_lines(gs), gs.recipes_known]
	gs.free()
	return problem


func test_a_friend_who_was_away_when_a_cache_opened_gets_it_on_the_next_visit() -> String:
	var gs: GameStateScript = _state()
	var held: Array[String] = CoopSession.players
	CoopSession.players = []
	var friend: String = _join(gs)
	var problem := ""
	if gs.recipes_known.has(friend) or not _lines(gs).is_empty():
		problem = "With no cache open there is nothing to teach or say."
	for area_id: String in WalkArea.ids():
		var ruin: bool = area_id in [ColonyRuin.ID, ColonyRuin.UPPER_ID]
		for cache: Dictionary in WalkArea.get_area(area_id).caches:
			if ruin and "colony_stew" in Cooking.reward_recipes(cache["reward"]):
				_open(gs, area_id, [cache["id"]])
				gs._grant_walk_reward(cache["reward"], HOST)
	if problem == "" and (gs.recipes_known.get(friend, {}) as Dictionary).has("colony_stew"):
		problem = "The friend was away and should get the card on coming back."
	if problem == "" and not (gs.recipes_known.get(HOST, {}) as Dictionary).has("colony_stew"):
		problem = "Whoever is there should learn the ruin's card at once."
	_join(gs)
	if problem == "" and not (gs.recipes_known.get(friend, {}) as Dictionary).has("colony_stew"):
		problem = "The friend came back and still has no Colony Stew."
	if problem == "" and _lines(gs) != [Cooking.caught_up_line(1)]:
		problem = "Expected one line for one recipe, got %s." % [_lines(gs)]
	CoopSession.players = held
	gs.free()
	return problem


func test_an_old_save_catches_up_its_host_quietly_and_then_its_friend() -> String:
	var gs: GameStateScript = _state()
	_open(gs, IceCrawl.ID, ["c0", "a_cache_that_is_gone"])
	_open(gs, "an_area_this_build_lacks", ["c0"])
	var data: Dictionary = gs.farm_to_dict()
	data.erase("recipes_known")
	var before: int = gs.phone_count
	var problem: String = gs.farm_from_dict(data)
	if problem == "" and gs.recipes_known != { HOST: { "turnip_bake": 0 } }:
		problem = "Opening the farm should teach the host the one card found, got %s." % [gs.recipes_known]
	if problem == "" and gs.phone_count != before:
		problem = "Opening the farm should say nothing, got %s." % [gs.phone_log]
	var friend: String = _join(gs)
	if problem == "" and (gs.recipes_known.get(friend, {}) != { "turnip_bake": 0 } or _lines(gs).size() != 1):
		problem = "After a reopen the friend should get one recipe and one line: %s, %s." % [gs.recipes_known, _lines(gs)]
	if problem == "":
		problem = gs.farm_from_dict(gs.farm_to_dict())
	if problem == "" and _lines(gs).size() != 1:
		problem = "A second reopen repeated the line."
	gs.free()
	return problem


func test_a_friend_let_in_by_forgetting_another_still_catches_up() -> String:
	var gs: GameStateScript = _state()
	_open(gs, IceCrawl.ID, ["c0"])
	var last := ""
	for n: int in GameStateScript.MAX_KNOWN_GUESTS + 1:
		last = _join(gs, "friend %d" % n)
	var problem := ""
	if gs.guest_ids.size() != GameStateScript.MAX_KNOWN_GUESTS:
		problem = "The farm should have forgotten one guest, knows %d." % gs.guest_ids.size()
	elif gs.recipes_known.get(last, {}) != { "turnip_bake": 0 }:
		problem = "The newest friend got %s." % [gs.recipes_known.get(last, {})]
	elif gs.recipes_known.size() != GameStateScript.MAX_KNOWN_GUESTS:
		problem = "The forgotten guest's cookbook should go too, %d are left." % gs.recipes_known.size()
	else:
		# Every known friend has a cookbook now: the farm must still open.
		problem = gs.farm_from_dict(gs.farm_to_dict())
	gs.free()
	return problem


func test_a_caught_up_recipe_still_needs_its_level() -> String:
	var gs: GameStateScript = _state()
	var hard := ""
	for area_id: String in WalkArea.ids():
		for cache: Dictionary in WalkArea.get_area(area_id).caches:
			for id: String in Cooking.reward_recipes(cache["reward"]):
				if hard == "" and int(Cooking.recipe(id)["min_level"]) > 1:
					hard = id
					_open(gs, area_id, [cache["id"]])
	var friend: String = _join(gs)
	var problem := ""
	if hard == "":
		problem = "No card recipe needs a level."
	elif Cooking.status(gs, friend, hard) != "locked":
		problem = "%s should be known and locked for a new cook, is %s." % [hard, Cooking.status(gs, friend, hard)]
	gs.free()
	return problem
