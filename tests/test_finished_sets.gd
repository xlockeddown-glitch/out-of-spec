extends "res://tests/coop_farm.gd"
## Slice 1182: the farm's five sets of little things: half done, finished, the shelf and the visitors.

const HOST := GameState.HOST_PLAYER_ID
const GUEST := "player_2"
const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Guide: GDScript = preload("res://tests/test_quest_guide.gd")


func _all(id: String) -> Array:
	match id:
		"stars":
			return StarPictures.pictures().map(func(row: Dictionary) -> String: return row.id)
		"mugs":
			return DataManager.get_records(&"mug_cases").map(func(row: Dictionary) -> String: return FinishedSets.MUG_COUNT + row.id)
		"drift":
			var out: Array = []
			for place: String in DataManager.get_raw(DriftFinds.TABLE).places:
				out.append_array(DriftFinds.kinds(place).map(func(kind: String) -> String: return DriftFinds.SOURCE + kind))
			return out
		"gems":
			return Gems.data().gems.keys()
	return DataManager.get_records(&"fish", "species").filter(func(row: Dictionary) -> bool: return "ice_hole" in row.spots).map(
		func(row: Dictionary) -> String: return row.id)


## Gives `who` the first `many` things of a set.
func _give(farm: Node, id: String, who: String, from: int, to: int) -> void:
	for item: String in _all(id).slice(from, to):
		match id:
			"stars":
				farm.star_finds.get_or_add(who, []).append(item)
			"mugs", "drift":
				farm.action_counts.get_or_add(who, {})[item] = {"count": 1, "xp": 0}
			"gems":
				farm.gem_state.get_or_add(GemCase.KEY, {})[item] = {"gem": item, "by": who, "carat_tenths": 30, "clarity": 812,
					"place": "mine_crawl", "day": 3, "clean": true, "named": item, "cut_tenths": 18, "cut_grade": 90, "density": 400}
			"fish":
				farm.fish_log.get_or_add(who, {})[item] = {"count": 1, "best_cm": 10, "best_kg": 1, "best_stars": 1}


func _farm() -> Node:
	var farm: Node = State.new()
	farm.world_seed = 384
	return farm


func _clear_day(farm: Node, from: int) -> int:
	while Weather.storm_on(farm.world_seed, from):
		from += 1
	return from


func _storm(farm: Node, from: int) -> int:
	while not Weather.storm_on(farm.world_seed, from):
		from += 1
	return from


func _posts(farm: Node) -> Array:
	return farm.phone_log.filter(func(line: String) -> bool: return line.contains("Ilse Varga"))


func test_every_set_has_its_words_and_things() -> String:
	var farm := _farm()
	var problem := ""
	for id: String in FinishedSets.IDS:
		var row: Dictionary = FinishedSets.count(farm, id)
		if row.have != 0 or row.all < 6:
			problem = "%s starts at %s." % [id, row]
		_give(farm, id, GUEST, 0, _all(id).size())
		row = FinishedSets.count(farm, id)
		if row.have != row.all or row.by != ([GUEST] as Array[String]) or row.all != _all(id).size():
			problem = "%s is not complete with everything found: %s" % [id, row]
		if FinishedSets.data.sets[id].lines.keys() != FinishedSets.data.visitors:
			problem = "Somebody has nothing to say about %s." % id
		if not FileAccess.file_exists("res://data/finished_sets.json") or FinishedSets.shelf_text(farm).contains("{"):
			problem = "%s has a gap in its text." % id
	for spot: Dictionary in DataManager.get_records(&"fish", "spots"):
		var kinds: int = DataManager.get_records(&"fish", "species").filter(func(row: Dictionary) -> bool: return spot.id in row.spots).size()
		if kinds >= int(FinishedSets.data.fish_kinds) and not FinishedSets.data.places.has(spot.id):
			problem = "%s needs a name for the middle of a sentence." % spot.id
	farm.free()
	return problem


func test_two_players_finds_count_once_together() -> String:
	var farm := _farm()
	_give(farm, "stars", HOST, 0, 7)
	_give(farm, "stars", GUEST, 5, 12)
	var row: Dictionary = FinishedSets.count(farm, "stars")
	farm.free()
	return "" if row.have == 12 and row.by == ([HOST, GUEST] as Array[String]) else "Two players' finds made %s." % row


func test_half_then_done_once_each() -> String:
	var farm := _farm()
	var problem := ""
	var day := _clear_day(farm, 20)
	FinishedSets.dawn(farm, day)
	if farm.gem_state.has(FinishedSets.KEY):
		problem = "A farm without any finds keeps a list."
	_give(farm, "stars", HOST, 0, 5)
	FinishedSets.dawn(farm, day)
	if not farm.gem_state.has(FinishedSets.KEY):
		problem = "The farm would count as an old save."
	if not _posts(farm).is_empty() or not farm.finished_sets.is_empty():
		problem = "Five of twelve sent a message."
	_give(farm, "stars", HOST, 5, 6)
	FinishedSets.dawn(farm, day)
	FinishedSets.dawn(farm, day + 1)
	if _posts(farm).size() != 1 or not _posts(farm)[0].contains("6 of 12"):
		problem = "Halfway sent %s." % [_posts(farm)]
	_give(farm, "stars", HOST, 6, 12)
	day = _clear_day(farm, day + 2)
	FinishedSets.dawn(farm, day)
	FinishedSets.dawn(farm, _clear_day(farm, day + 1))
	if _posts(farm).size() != 2 or not _posts(farm)[1].contains("from 6 PM to 10 PM"):
		problem = "The finished set sent %s." % [_posts(farm)]
	if FinishedSets.party_on(farm, day) != "stars" or FinishedSets.party_on(farm, _clear_day(farm, day + 1)) != "":
		problem = "The visitors come on the wrong day: %s" % farm.finished_sets
	farm.star_finds.clear()
	FinishedSets.dawn(farm, day + 9)
	if not FinishedSets.is_done(farm, "stars"):
		problem = "A finished set was lost when a player left."
	farm.free()
	return problem


func test_one_evening_a_day_and_none_in_a_storm() -> String:
	var farm := _farm()
	var problem := ""
	var day := _storm(farm, 20)
	for id: String in ["stars", "drift"]:
		_give(farm, id, HOST, 0, 99)
	FinishedSets.dawn(farm, day)
	if FinishedSets.party_on(farm, day) != "" or _posts(farm).size() != 2 or not _posts(farm)[0].contains("first clear evening"):
		problem = "On a stormy day: %s, %s" % [farm.finished_sets, _posts(farm)]
	var first := _clear_day(farm, day + 1)
	FinishedSets.dawn(farm, first)
	var second := _clear_day(farm, first + 1)
	var one := FinishedSets.party_on(farm, first)
	FinishedSets.dawn(farm, second)
	var two := FinishedSets.party_on(farm, second)
	if [one, two] != ["drift", "stars"] or _posts(farm).size() != 4:
		problem = "The evenings went to %s and %s, with %d messages." % [one, two, _posts(farm).size()]
	farm.free()
	return problem


func test_an_old_save_gets_its_pieces_quietly() -> String:
	var farm := _farm()
	for id: String in FinishedSets.IDS:
		_give(farm, id, HOST, 0, 99)
	var saved: Dictionary = farm.farm_to_dict()
	farm.free()
	saved.gem_state.erase(FinishedSets.KEY)
	var later: Node = State.new()
	var problem: String = later.farm_from_dict(saved)
	if problem == "":
		for id: String in FinishedSets.IDS:
			if not FinishedSets.is_done(later, id) or later.finished_sets[id].party != FinishedSets.QUIET:
				problem = "%s did not settle quietly: %s" % [id, later.finished_sets.get(id)]
		FinishedSets.dawn(later, _clear_day(later, 30))
		if not _posts(later).is_empty():
			problem = "An old save got %s." % [_posts(later)]
		var again: Dictionary = JSON.parse_string(JSON.stringify(later.farm_to_dict().gem_state[FinishedSets.KEY]))
		FinishedSets.settle(again)
		if again != later.finished_sets:
			problem = "The sets changed in a save: %s" % again
	later.free()
	return problem


func test_damaged_sets_are_refused() -> String:
	var good := {"stars": {"stage": 2, "day": 3, "all": 12, "by": [HOST], "spot": "", "party": -2}, "fish": {"stage": 1}}
	if FinishedSets.state_problem(good) != "":
		return "A good save was refused."
	for bad: Variant in [[], {"cows": {"stage": 1}}, {"stars": 2}, {"stars": {"stage": 3}}, {"stars": {"stage": 2}},
			{"stars": good.stars.merged({"party": -3}, true)}, {"stars": good.stars.merged({"by": [4]}, true)}, {"stars": good.stars.merged({"day": 1.5}, true)}]:
		if FinishedSets.state_problem(bad) == "":
			return "%s was accepted." % [bad]
	return ""


func test_a_solved_mug_puzzle_counts() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var row: Dictionary = DataManager.get_records(&"mug_cases")[0]
		FinishedSets.solved_mug(farm, HOST, row.id)
		FinishedSets.solved_mug(farm, HOST, row.id)
		return "" if FinishedSets.count(farm, "mugs").have == 1 else "The puzzle did not count.")


func test_a_guest_sees_the_finished_set() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_give(farm, "stars", HOST, 0, 12)
		FinishedSets.dawn(farm, GameClock.get_day_index())
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return FinishedSets.is_done(copy, "stars")):
			return "The guest never heard of it."
		return "" if FinishedSets.party_on(copy, GameClock.get_day_index()) == FinishedSets.party_on(farm, GameClock.get_day_index()) else "The guest has another evening.")


func test_the_visitors_stay_out_of_the_caves_that_day() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		var problem := ""
		for day: int in range(20, 60):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			GameState.finished_sets = {}
			var out: Array = FinishedSets.data.visitors.filter(func(who: String) -> bool: return ChanceTalk.place_of(GameState, who) != "")
			GameState.finished_sets = {"stars": {"stage": 2, "day": day, "all": 12, "by": [HOST], "spot": "", "party": day}}
			if out.any(func(who: String) -> bool: return ChanceTalk.place_of(GameState, who) != ""):
				problem = "Somebody is in two places on day %d." % day
		SaveGame.restore(saved)
		return problem)


func test_the_party_comes_and_goes() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		GameState.finished_sets = {"gems": {"stage": 2, "day": 20, "all": 14, "by": [HOST], "spot": "", "party": 20}}
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 17.5)
		var party := SetsParty.new()
		var heard: Array[String] = []
		party.inspected.connect(func(text: String) -> void: heard.append(text))
		(Engine.get_main_loop() as SceneTree).root.add_child(party)
		var problem := "" if party.guests.is_empty() else "They were early."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 18.5)
		party._process(0)
		if party.guests.size() != 3:
			problem = "%d visitors came." % party.guests.size()
		else:
			for who: String in party.guests:
				party.guests[who].activate()
			if heard.size() != 3 or not heard[2].begins_with("Mungo Reyes: I must have flown"):
				problem = "They said %s." % [heard]
			if not party.find_children("*", "CollisionObject3D", true, false).all(func(part: Node) -> bool: return part is Area3D):
				problem = "Something at the table is solid."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(20, 22.1)
		party._process(0)
		if not party.guests.is_empty():
			problem = "They stayed after ten."
		party.free()
		SaveGame.restore(saved)
		return problem)


func test_the_shelf_shows_what_is_done() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		var shelf := SetsShelf.new()
		var heard: Array[String] = []
		shelf.inspected.connect(func(text: String) -> void: heard.append(text))
		(Engine.get_main_loop() as SceneTree).root.add_child(shelf)
		var problem := "" if shelf.shown().is_empty() else "A new farm has pieces."
		_give(GameState, "stars", HOST, 0, 5)
		shelf.click.activate()
		GameState.finished_sets = {"stars": {"stage": 2, "day": 20, "all": 12, "by": [GameState.local_player_id], "spot": "", "party": -1}}
		GameState.gem_pouch_changed.emit()
		shelf.click.activate()
		if shelf.shown() != (["stars"] as Array[String]):
			problem = "The shelf shows %s." % [shelf.shown()]
		if heard.size() != 2 or not heard[0].contains("star pictures (5 of 12)") \
				or not heard[0].ends_with("\nLook through the telescope at night.") or not heard[1].begins_with("Finished: star pictures.\nStill to finish: outpost finds (0 of ") \
				or heard.any(func(text: String) -> bool: return text.count("\n") != 2):
			problem = "The shelf said %s." % [heard]
		shelf.free()
		SaveGame.restore(saved)
		return problem)


func test_what_now_names_the_last_few() -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameState.new_farm()
		_give(GameState, "stars", HOST, 0, 8)
		var problem := "" if WhatNow._near_set(GameState, [], 20).is_empty() else "Four missing is not nearly done."
		_give(GameState, "stars", HOST, 8, 10)
		var idea := WhatNow._near_set(GameState, [], 20)
		if idea.get("text") != "Find two more star pictures" and idea.get("text") != "Find 2 more star pictures":
			problem = "It said %s." % idea
		if not WhatNow._near_set(GameState, [], 21).is_empty() or WhatNow._near_set(GameState, ["set/stars"], 21).is_empty():
			problem = "It did not take turns with the day's game."
		if WhatNow._done(GameState, HOST, idea):
			problem = "It was done too early."
		_give(GameState, "stars", HOST, 10, 12)
		if not WhatNow._done(GameState, HOST, idea):
			problem = "It stayed after the last one."
		SaveGame.restore(saved)
		return problem)
