extends RefCounted
## Slice 326: fishing. The star and value curve, the minigame's logic, the catch
## log and bag saving and loading, a spot in every area, the Fishing training
## band, seeded catch rolls, and the per-player rule. Every GameState is freed
## and the clock is put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const AREAS: Array[String] = ["aquifer_crawl", "ice_crawl", "lava_crawl", "mine_crawl"]


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(326326)
	gs.local_player_id = ME
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.125
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _catch(species_id: String, stars: int, length: float) -> Dictionary:
	return { "species": species_id, "length_cm": length, "weight_kg": length * 0.02, "stars": stars }


func test_at_least_thirty_species_each_at_a_known_spot() -> String:
	var problems: Array[String] = []
	var ids: Array[StringName] = Fishing.species_ids()
	if ids.size() < 30:
		problems.append("Only %d species." % ids.size())
	for id: StringName in ids:
		var rec: Dictionary = Fishing.species(String(id))
		for spot_id: String in rec["spots"]:
			if Fishing.spot(spot_id).is_empty():
				problems.append("%s names unknown spot %s." % [id, spot_id])
		var span: Array = rec["length_cm"]
		if float(span[0]) >= float(span[1]):
			problems.append("%s length range is empty." % id)
		if DataManager.get_record(&"fish", StringName(str(rec["rarity"])), "rarity").is_empty():
			problems.append("%s has an unknown rarity." % id)
	return "" if problems.is_empty() else "\n".join(problems)


func test_star_multiplier_and_value_strictly_increase_with_ten_over_nine() -> String:
	var problems: Array[String] = []
	for stars: int in range(2, Fishing.MAX_STARS + 1):
		if Fishing.star_multiplier(stars) <= Fishing.star_multiplier(stars - 1):
			problems.append("Multiplier does not rise at %d stars." % stars)
		if Fishing.value_of("koi_carp", 0.5, stars) <= Fishing.value_of("koi_carp", 0.5, stars - 1):
			problems.append("Value does not rise at %d stars." % stars)
	if Fishing.value_of("koi_carp", 0.5, 10) <= Fishing.value_of("koi_carp", 0.5, 9):
		problems.append("10 stars is not worth more than 9.")
	if Fishing.value_of("koi_carp", 0.9, 5) <= Fishing.value_of("koi_carp", 0.1, 5):
		problems.append("A bigger fish is not worth more.")
	if Fishing.grade_stars(1.0, 1.0) != 10 or Fishing.grade_stars(0.0, 0.0) != 1:
		problems.append("The grade should run from 1 to 10 stars.")
	if Fishing.grade_stars(0.8, 1.0) <= Fishing.grade_stars(0.8, 0.0):
		problems.append("A better reel should grade higher.")
	return "" if problems.is_empty() else "\n".join(problems)


func test_the_minigame_zone_grows_with_level_and_shrinks_with_difficulty() -> String:
	var problems: Array[String] = []
	if FishingBar.zone_width(60, 0.5) <= FishingBar.zone_width(1, 0.5):
		problems.append("A higher level should widen the zone.")
	if FishingBar.zone_width(10, 0.9) >= FishingBar.zone_width(10, 0.1):
		problems.append("A harder species should narrow the zone.")
	var bar := FishingBar.new(1, 0.5, _rng(7))
	bar.marker = 0.2
	bar.center = 0.2
	bar.direction = 1.0
	var event: FishingBar.Event = bar.step(0.0, true)
	if event != FishingBar.Event.HIT or bar.qualities.size() != 1 or bar.qualities[0] < 0.99:
		problems.append("A press at the centre should be a full hit: %s %s" % [event, bar.qualities])
	return "" if problems.is_empty() else "\n".join(problems)


func test_the_minigame_finishes_after_three_rounds_and_grades_the_result() -> String:
	var problems: Array[String] = []
	var perfect := FishingBar.new(20, 0.3, _rng(3))
	var last: FishingBar.Event = FishingBar.Event.NONE
	for i: int in FishingBar.ROUNDS:
		perfect.marker = perfect.center
		last = perfect.step(0.0, true)
	var good: Dictionary = perfect.result()
	if last != FishingBar.Event.FINISHED or not perfect.finished or not bool(good["caught"]) or float(good["quality"]) < 0.99:
		problems.append("Three centred presses should finish with full quality: %s" % [good])
	var slow := FishingBar.new(1, 0.5, _rng(4))
	var steps: int = 0
	while not slow.finished and steps < 10000:
		slow.step(0.5, false)
		steps += 1
	var lost: Dictionary = slow.result()
	if not slow.finished or bool(lost["caught"]) or float(lost["quality"]) != 0.0:
		problems.append("Never pressing should lose the fish: %s" % [lost])
	if perfect.step(0.1, true) != FishingBar.Event.NONE:
		problems.append("A finished bar should ignore steps.")
	return "" if problems.is_empty() else "\n".join(problems)


func test_a_catch_roll_is_the_same_for_the_same_seed_and_in_range() -> String:
	var problems: Array[String] = []
	var a: Dictionary = Fishing.roll_catch("glacier_char", 0.7, 30, _rng(99))
	var b: Dictionary = Fishing.roll_catch("glacier_char", 0.7, 30, _rng(99))
	if a != b:
		problems.append("The same seed rolled two different catches.")
	var span: Array = Fishing.species("glacier_char")["length_cm"]
	if float(a["length_cm"]) < float(span[0]) or float(a["length_cm"]) > float(span[1]):
		problems.append("The length %s is outside the species' range." % a["length_cm"])
	var pick_a: String = Fishing.pick_species("aquifer_pool", 30, _rng(5))
	var pick_b: String = Fishing.pick_species("aquifer_pool", 30, _rng(5))
	if pick_a != pick_b or pick_a == "":
		problems.append("Species pick is not repeatable.")
	if not Fishing.pick_species("lava_pool", 1, _rng(5)).is_empty():
		problems.append("A level 1 player should not catch at a level 50 spot.")
	for id: String in Fishing.eligible("farm_tank", 1):
		if int(Fishing.species(id)["min_fishing_level"]) > 1:
			problems.append("%s is not catchable at level 1." % id)
	return "" if problems.is_empty() else "\n".join(problems)


func test_every_area_has_a_spot_and_the_surface_kinds_are_defined() -> String:
	var problems: Array[String] = []
	for area_id: String in AREAS:
		var area: WalkArea = WalkArea.get_area(area_id)
		if area == null or area.fishing_spots.is_empty():
			problems.append("%s has no fishing spot." % area_id)
			continue
		for pool: Dictionary in area.fishing_spots:
			if area.char_at(pool["cell"]) != WalkArea.FLOOR:
				problems.append("%s's pool is not on a floor cell." % area_id)
			if Fishing.spot(str(pool["id"])).is_empty():
				problems.append("%s's spot %s is not in fish.json." % [area_id, pool["id"]])
		if Fishing.spot_for_area(area_id) == "":
			problems.append("fish.json lists no spot for %s." % area_id)
	for kind: String in ["farm_tank", "frost_hole", "ice_hole", "aquifer_pool", "cave_pool", "lava_pool"]:
		if Fishing.spot(kind).is_empty() or Fishing.eligible(kind, 99).is_empty():
			problems.append("Spot %s is missing or has no species." % kind)
	return "" if problems.is_empty() else "\n".join(problems)


func test_fishing_training_has_no_gaps_and_every_source_is_set_up() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var gaps: Array[String] = gs.training_gaps("fishing")
	if not gaps.is_empty():
		problems.append("Fishing training has gaps: %s" % [gaps])
	for id: StringName in Fishing.spot_ids():
		var source: String = str(Fishing.spot(String(id))["xp_source"])
		var rec: Dictionary = DataManager.get_record(&"skills", StringName(source), "xp_sources")
		if rec.is_empty() or str(rec["skill"]) != "fishing":
			problems.append("Spot %s's XP source %s is missing." % [id, source])
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_catches_stack_by_species_and_take_fish_removes_one() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var first: bool = Fishing.record_catch(gs, ME, _catch("tilapia", 3, 20.0))
	var second: bool = Fishing.record_catch(gs, ME, _catch("tilapia", 8, 30.0))
	if not first or second:
		problems.append("Only the first tilapia should be new.")
	var entry: Dictionary = Fishing.log_entry(gs, ME, "tilapia")
	if int(entry["count"]) != 2 or int(entry["best_stars"]) != 8 or float(entry["best_cm"]) != 30.0:
		problems.append("The log should keep count and bests: %s" % [entry])
	var items: Array[Dictionary] = Fishing.fish_items(gs, ME)
	if items.size() != 2 or int(items[0]["stars"]) != 8:
		problems.append("The bag should hold two fish, best first: %s" % [items])
	var worth: int = Fishing.bag_value(gs, ME)
	var taken: Dictionary = Fishing.take_fish(gs, ME, str(items[0]["id"]))
	if int(taken.get("stars", 0)) != 8 or Fishing.fish_items(gs, ME).size() != 1 or Fishing.bag_value(gs, ME) >= worth:
		problems.append("take_fish should hand back the fish and leave one.")
	if not Fishing.take_fish(gs, ME, "nope").is_empty():
		problems.append("A bad fish id should give nothing.")
	if not Fishing.fish_items(gs, "player_2").is_empty():
		problems.append("Another player's bag should be empty.")
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_the_log_and_bag_survive_a_save_and_load_and_unknown_species_read_unknown() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	Fishing.record_catch(gs, ME, _catch("koi_carp", 6, 44.5))
	Fishing.record_catch(gs, "player_2", _catch("tilapia", 2, 15.0))
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	if gs.farm_dict_problem(data) != "":
		problems.append("A save with a catch log was refused: %s" % gs.farm_dict_problem(data))
	var loaded: GameStateScript = _state()
	if loaded.farm_from_dict(data) != "":
		problems.append("The save did not load.")
	var entry: Dictionary = Fishing.log_entry(loaded, ME, "koi_carp")
	if int(entry.get("count", 0)) != 1 or float(entry.get("best_cm", 0.0)) != 44.5 or int(entry.get("best_stars", 0)) != 6:
		problems.append("The log did not round-trip: %s" % [entry])
	if Fishing.fish_items(loaded, ME).size() != 1 or not Fishing.log_entry(loaded, ME, "tilapia").is_empty():
		problems.append("Player 1 should keep only their own koi.")
	if Fishing.log_entry(loaded, "player_2", "tilapia").is_empty():
		problems.append("Player 2's tilapia was lost.")
	var lines: Array[Dictionary] = Fishing.log_lines(loaded, ME)
	var known: int = 0
	for line: Dictionary in lines:
		if bool(line["known"]):
			known += 1
		elif line["name"] != "???":
			problems.append("An unknown species should read ???.")
	if known != 1 or lines.size() != Fishing.species_ids().size():
		problems.append("The panel should list every species with one known: %d of %d" % [known, lines.size()])
	data["fish_log"] = { ME: { "koi_carp": { "count": -1, "best_cm": 1.0, "best_kg": 1.0, "best_stars": 1 } } }
	if gs.farm_dict_problem(data) == "":
		problems.append("A negative catch count should be refused.")
	data["fish_log"] = 5
	if gs.farm_dict_problem(data) == "":
		problems.append("A fish log that is not a dictionary should be refused.")
	_done(loaded)
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_a_reel_records_for_that_player_only_and_a_lost_fish_gives_nothing() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var bite: Dictionary = Fishing.bite(gs, ME, "farm_tank")
	if not bool(bite.get("ok", false)):
		problems.append("A level 1 player should get a bite at the tank: %s" % [bite])
	else:
		var lost: Dictionary = Fishing.reel(gs, ME, bite, 0, _rng(1))
		if bool(lost.get("ok", false)) or not Fishing.fish_items(gs, ME).is_empty():
			problems.append("A lost fish should leave the bag empty.")
		var got: Dictionary = Fishing.reel(gs, ME, bite, 800, _rng(1))
		if not bool(got.get("ok", false)) or Fishing.fish_items(gs, ME).size() != 1:
			problems.append("A reeled fish should land in the bag: %s" % [got])
		if not Fishing.fish_items(gs, "player_2").is_empty():
			problems.append("Another player's bag changed.")
	if bool(Fishing.bite(gs, ME, "lava_pool").get("ok", false)):
		problems.append("The lava pool should be gated by level.")
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)
