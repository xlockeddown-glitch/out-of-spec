extends RefCounted
## Slice 326: fishing. The star and value curve, the minigame's logic, the catch
## log and bag saving and loading, a spot in every area, the Fishing training
## band, seeded catch rolls, and the per-player rule. Every GameState is freed
## and the clock is put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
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
	for kind: String in ["farm_tank", "frost_hole", "ice_hole", "aquifer_pool", "cave_pool", "lava_pool", "west_river"]:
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


func _in_dome(gs: GameStateScript, player: String) -> void:
	gs.player_places[player] = [ZonePresence.DOME, 0]


func _sized(species_id: String, stars: int, length: float) -> Dictionary:
	var got: Dictionary = _catch(species_id, stars, length)
	got["size_pos"] = 0.5
	return got


func test_value_rises_with_every_star_for_every_species() -> String:
	var problems: Array[String] = []
	for id: StringName in Fishing.species_ids():
		for size_pos: float in [0.0, 0.5, 1.0]:
			for stars: int in range(2, Fishing.MAX_STARS + 1):
				if Fishing.value_of(String(id), size_pos, stars) <= Fishing.value_of(String(id), size_pos, stars - 1):
					problems.append("%s at size %s does not rise at %d stars." % [id, size_pos, stars])
	return "" if problems.is_empty() else "\n".join(problems.slice(0, 5))


func test_the_host_bite_and_reel_through_game_state() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	_in_dome(gs, ME)
	if bool(gs.fish_reel(800, ME).get("ok", false)):
		problems.append("A reel with no bite should give nothing.")
	var bite: Dictionary = gs.fish_bite("farm_tank", ME)
	if not bool(bite.get("ok", false)):
		problems.append("A bite at the tank was refused: %s" % [bite])
	elif bite.has("species") or bite.has("name") or not bite.has("level") or not bite.has("difficulty"):
		problems.append("The client should get level and difficulty only: %s" % [bite])
	var again: Dictionary = gs.fish_bite("farm_tank", ME)
	if bool(again.get("ok", false)) or gs._fish_bites.has(ME):
		problems.append("A bite while one waits should be refused and drop the old one.")
	if bool(gs.fish_bite("farm_tank", ME).get("ok", false)):
		problems.append("A second bite right after should wait out the cooldown.")
	gs._fish_last_bite[ME] = int(gs._fish_last_bite[ME]) - 10000
	bite = gs.fish_bite("farm_tank", ME)
	if not bool(bite.get("ok", false)):
		problems.append("A bite after the cooldown was refused: %s" % [bite])
	var fast: Dictionary = gs.fish_reel(900, ME)
	if bool(fast.get("ok", false)) or gs._fish_bites.has(ME) or not Fishing.fish_items(gs, ME).is_empty():
		problems.append("A reel faster than the minigame can finish should be refused.")
	gs._fish_last_bite[ME] = int(gs._fish_last_bite[ME]) - 10000
	gs.fish_bite("farm_tank", ME)
	(gs._fish_bites[ME] as Dictionary)["t"] = int((gs._fish_bites[ME] as Dictionary)["t"]) - 10000
	var xp_before: int = gs.skill_xp("fishing", ME)
	var got: Dictionary = gs.fish_reel(900, ME)
	if not bool(got.get("ok", false)) or Fishing.fish_items(gs, ME).size() != 1:
		problems.append("A reel after the minigame time should land the fish: %s" % [got])
	elif gs.skill_xp("fishing", ME) <= xp_before or int(got.get("xp", 0)) <= 0:
		problems.append("The catch should pay XP.")
	elif not got.get("log") is Dictionary or not got.get("bag") is Array or (got["bag"] as Array).size() != 1:
		problems.append("The reply should carry the log entry and the bag: %s" % [got])
	if bool(gs.fish_reel(900, ME).get("ok", false)):
		problems.append("A second reel for one bite should give nothing.")
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_a_player_can_only_fish_where_they_are() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	if bool(gs.fish_bite("farm_tank", ME).get("ok", false)):
		problems.append("The tank should be refused to someone on the farm.")
	_in_dome(gs, ME)
	for spot_id: String in ["lava_pool", "ice_hole", "frost_hole", "aquifer_pool", "cave_pool", "west_river"]:
		if bool(gs.fish_bite(spot_id, ME).get("ok", false)):
			problems.append("%s should be refused in the dome." % spot_id)
	if not bool(gs.fish_bite("farm_tank", ME).get("ok", false)):
		problems.append("The tank should work in the dome.")
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_every_crawl_spot_works_inside_its_area_and_farm_spots_on_the_farm() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var saved: Dictionary = CoopWalkers.in_area.duplicate(true)
	for spot_id: String in ["aquifer_pool", "cave_pool", "ice_hole", "lava_pool"]:
		var areas: Array = Fishing.spot(spot_id).get("areas", [])
		if areas.is_empty():
			problems.append("%s has no areas key in fish.json." % spot_id)
			continue
		for area_id: Variant in areas:
			CoopWalkers.in_area[ME] = { "area": str(area_id), "pose": [0.0, 0.0, 0.0, 0.0, 0.0] }
			if not Fishing.at_spot(gs, ME, spot_id):
				problems.append("%s should work for a player inside %s." % [spot_id, area_id])
			if Fishing.at_spot(gs, ME, "farm_tank") or Fishing.at_spot(gs, ME, "frost_hole"):
				problems.append("The farm spots should not work inside %s." % area_id)
	CoopWalkers.in_area.erase(ME)
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	if not Fishing.at_spot(gs, ME, "frost_hole"):
		problems.append("The frost hole should work on the farm.")
	if Fishing.at_spot(gs, ME, "farm_tank"):
		problems.append("The tank should not work on the farm.")
	_in_dome(gs, ME)
	if not Fishing.at_spot(gs, ME, "farm_tank"):
		problems.append("The tank should work in the dome.")
	CoopWalkers.in_area = saved
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_a_refused_bite_that_only_needs_a_wait_can_retry() -> String:
	var gs: GameStateScript = _state()
	_in_dome(gs, ME)
	gs.fish_bite("farm_tank", ME)
	gs._fish_bites.erase(ME)
	var again: Dictionary = gs.fish_bite("farm_tank", ME)
	var problem: String = "" if bool(again.get("retry", false)) and not bool(again.get("ok", false)) else "A cooldown refusal should say retry: %s" % [again]
	_done(gs)
	return problem


func test_fish_bite_and_reel_are_farm_commands() -> String:
	for action: StringName in [&"fish_bite", &"fish_reel"]:
		if not action in FarmCommands.ACTIONS:
			return "%s must be registered in FarmCommands.ACTIONS." % action
	return ""


func test_float_ids_from_json_load_into_an_int_fish_next_id() -> String:
	var gs: GameStateScript = _state()
	Fishing.record_catch(gs, ME, _sized("koi_carp", 6, 44.5))
	var data: Dictionary = gs.farm_to_dict()
	for key: String in ["fish_log", "fish_bags", "fish_paid"]:
		data[key] = JSON.parse_string(JSON.stringify(data[key]))
	var other: GameStateScript = _state()
	var problem: String = str(other.farm_from_dict(data))
	if problem == "" and (other.fish_next_id != gs.fish_next_id or Fishing.fish_items(other, ME).size() != 1):
		problem = "The loaded farm lost the fish or the id counter (%d vs %d)." % [other.fish_next_id, gs.fish_next_id]
	_done(gs)
	_done(other)
	return problem


func test_one_hit_and_two_misses_score_a_third_and_a_big_delta_bounces() -> String:
	var problems: Array[String] = []
	var bar := FishingBar.new(10, 0.5, _rng(7))
	bar.marker = bar.center
	var first: FishingBar.Event = bar.step(0.0, true)
	bar.marker = 0.0 if bar.center > 0.5 else 1.0
	var second: FishingBar.Event = bar.step(0.0, true)
	bar.marker = 0.0 if bar.center > 0.5 else 1.0
	var third: FishingBar.Event = bar.step(0.0, true)
	var out: Dictionary = bar.result()
	if first != FishingBar.Event.HIT or second != FishingBar.Event.MISS or third != FishingBar.Event.FINISHED:
		problems.append("Expected HIT, MISS, FINISHED, got %s, %s, %s." % [first, second, third])
	if not bool(out["caught"]) or absf(float(out["quality"]) - 1.0 / 3.0) > 0.01:
		problems.append("One perfect hit in three rounds should be caught at a third: %s" % [out])
	var sweep := FishingBar.new(1, 0.5, _rng(8))
	sweep.marker = 0.9
	sweep.direction = 1.0
	sweep.speed = 1.0
	sweep.step(0.5, false)
	if absf(sweep.marker - 0.6) > 0.001 or sweep.direction != -1.0:
		problems.append("A bounce off the top should come back to 0.6 going down: %s, %s." % [sweep.marker, sweep.direction])
	sweep.marker = 0.5
	sweep.direction = 1.0
	sweep.step(1.7, false)  # 0.5 + 1.7 = 2.2: off the top (to -0.2), off the bottom (to 0.2)
	if absf(sweep.marker - 0.2) > 0.001 or sweep.direction != 1.0:
		problems.append("A large delta should bounce twice and end at 0.2 going up: %s, %s." % [sweep.marker, sweep.direction])
	return "" if problems.is_empty() else "\n".join(problems)


func test_legendary_and_milestone_xp_pay_once() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var legend: String = Fishing.legendary_ids()[0]
	var first_catch: Dictionary = _sized(legend, 9, 60.0)
	var first: Array[String] = Fishing.xp_sources_for(gs, ME, first_catch, "farm_tank", Fishing.record_catch(gs, ME, first_catch))
	var second_catch: Dictionary = _sized(legend, 9, 60.0)
	var second: Array[String] = Fishing.xp_sources_for(gs, ME, second_catch, "farm_tank", Fishing.record_catch(gs, ME, second_catch))
	if not "fish_legendary" in first or "fish_legendary" in second:
		problems.append("The legendary source should pay on the first catch only: %s then %s" % [first, second])
	var half: int = 0
	for id: StringName in Fishing.species_ids().slice(0, 25):
		var fish: Dictionary = _sized(String(id), 3, 20.0)
		if "fish_log_half" in Fishing.xp_sources_for(gs, ME, fish, "farm_tank", Fishing.record_catch(gs, ME, fish)):
			half += 1
	if half != 1:
		problems.append("The 20-species milestone should pay once, paid %d times." % half)
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_fish_ids_stay_with_their_fish_after_another_is_taken() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	Fishing.record_catch(gs, ME, _sized("tilapia", 3, 20.0))
	Fishing.record_catch(gs, ME, _sized("tilapia", 5, 25.0))
	Fishing.record_catch(gs, ME, _sized("tilapia", 7, 30.0))
	var items: Array[Dictionary] = Fishing.fish_items(gs, ME)
	var keep: String = str(items[2]["id"])
	var keep_stars: int = int(items[2]["stars"])
	Fishing.take_fish(gs, ME, str(items[0]["id"]))
	var taken: Dictionary = Fishing.take_fish(gs, ME, keep)
	if int(taken.get("stars", 0)) != keep_stars:
		problems.append("A fish id should still name the same fish: %s" % [taken])
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_the_protocol_is_120() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "PROTOCOL is %d, expected %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]


func test_a_guest_keeps_the_reply_and_json_round_trips_the_log() -> String:
	var problems: Array[String] = []
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	Fishing.record_catch(host, "player_2", _sized("koi_carp", 6, 44.5))
	var reply: Dictionary = {
		"ok": true, "species": "koi_carp",
		"log": Fishing.log_entry(host, "player_2", "koi_carp").duplicate(),
		"bag": ((host.fish_bags["player_2"] as Dictionary)["koi_carp"] as Array).duplicate(true),
	}
	Fishing.apply_reply(guest, "player_2", reply)
	if int(Fishing.log_entry(guest, "player_2", "koi_carp").get("count", 0)) != 1 or Fishing.fish_items(guest, "player_2").size() != 1:
		problems.append("The guest should hold the host's log entry and bag.")
	var data: Dictionary = JSON.parse_string(JSON.stringify({
		"fish_log": host.fish_log, "fish_bags": host.fish_bags, "fish_next_id": host.fish_next_id, "fish_paid": host.fish_paid }))
	if Fishing.saved_problem(data) != "":
		problems.append("A JSON round trip of the log was refused: %s" % Fishing.saved_problem(data))
	_done(host)
	_done(guest)
	return "" if problems.is_empty() else "\n".join(problems)


func test_bad_saved_fish_data_is_refused() -> String:
	var problems: Array[String] = []
	var good_fish: Array = [20.0, 0.4, 3, 1]
	var cases: Dictionary = {
		"unknown species in log": { "fish_log": { ME: { "nope": { "count": 1, "best_cm": 1.0, "best_kg": 1.0, "best_stars": 1 } } } },
		"eleven stars in log": { "fish_log": { ME: { "tilapia": { "count": 1, "best_cm": 1.0, "best_kg": 1.0, "best_stars": 11 } } } },
		"huge count": { "fish_log": { ME: { "tilapia": { "count": 2.0e9, "best_cm": 1.0, "best_kg": 1.0, "best_stars": 1 } } } },
		"unknown fish species": { "fish_next_id": 1, "fish_bags": { ME: { "nope": [good_fish] } } },
		"non-array fish": { "fish_next_id": 1, "fish_bags": { ME: { "tilapia": [5] } } },
		"negative number": { "fish_next_id": 1, "fish_bags": { ME: { "tilapia": [[-1.0, 0.4, 3, 1]] } } },
		"eleven stars in bag": { "fish_next_id": 1, "fish_bags": { ME: { "tilapia": [[20.0, 0.4, 11, 1]] } } },
		"repeated id": { "fish_next_id": 1, "fish_bags": { ME: { "tilapia": [good_fish, good_fish] } } },
		"id past the counter": { "fish_next_id": 0, "fish_bags": { ME: { "tilapia": [good_fish] } } },
	}
	var over: Array = []
	for i: int in Fishing.BAG_CAP + 1:
		over.append([20.0, 0.4, 3, i + 1])
	cases["over the bag cap"] = { "fish_next_id": 100, "fish_bags": { ME: { "tilapia": over } } }
	for label: String in cases:
		if Fishing.saved_problem(cases[label]) == "":
			problems.append("Should be refused: %s." % label)
	if Fishing.saved_problem({ "fish_next_id": 1, "fish_bags": { ME: { "tilapia": [good_fish] } } }) != "":
		problems.append("A good bag was refused.")
	return "" if problems.is_empty() else "\n".join(problems)


func test_forgetting_a_guest_erases_their_fish_data() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.guest_ids["h"] = "player_2"
	Fishing.record_catch(gs, "player_2", _sized("tilapia", 3, 20.0))
	gs.fish_paid["player_2"] = { "fish_log_half": true }
	gs._fish_bites["player_2"] = { "ok": true }
	gs._fish_last_bite["player_2"] = 1
	var present: Array[String] = [ME]
	gs._forget_a_guest(present)
	if gs.fish_log.has("player_2") or gs.fish_bags.has("player_2") or gs.fish_paid.has("player_2") or gs._fish_bites.has("player_2") or gs._fish_last_bite.has("player_2"):
		problems.append("A forgotten guest's fish data should be gone.")
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


# --- Slice 388: the West River ---------------------------------------------------

func _by_river(gs: GameStateScript, at: Vector2) -> void:
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	gs.rover_transforms[gs.rover_for(ME)] = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y))


func test_the_river_is_fished_from_its_bank_at_level_1() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var saved: Dictionary = CoopWalkers.in_area.duplicate(true)
	CoopWalkers.in_area.erase(ME)
	# Just in and just out of the line's reach, all down the bank.
	for z: int in range(20, 60, 5):
		var at := Vector2(WestRiver.AREA.position.x, z)
		while WestRiver.shore_m(at) > Fishing.RIVER_REACH_M and at.x < WestRiver.AREA.end.x:
			at.x += 0.05
		_by_river(gs, at)
		if not Fishing.at_spot(gs, ME, "west_river"):
			problems.append("The river must be in reach at %s." % at)
		_by_river(gs, at + Vector2.LEFT * 0.3)
		if WestRiver.shore_m(at + Vector2.LEFT * 0.3) > Fishing.RIVER_REACH_M and Fishing.at_spot(gs, ME, "west_river"):
			problems.append("The river must be out of reach just past %s." % at)
	_by_river(gs, Vector2(0.0, 0.0))
	if Fishing.at_spot(gs, ME, "west_river") or bool(gs.fish_bite("west_river", ME).get("ok", false)):
		problems.append("The river must be out of reach from the middle of the farm.")
	_by_river(gs, WestRiver.bridge_at())
	if not Fishing.at_spot(gs, ME, "west_river"):
		problems.append("The river must be in reach from its bridge.")
	var bite: Dictionary = gs.fish_bite("west_river", ME)
	if not bool(bite.get("ok", false)):
		problems.append("A level 1 player must get a bite: %s" % [bite])
	for key: Variant in bite:
		if not str(key) in ["ok", "difficulty", "level"]:
			problems.append("The bite tells the player its %s." % key)
	if Fishing.eligible("west_river", 1).size() < 2 or not Fishing.spot("west_river").has("xp_source"):
		problems.append("The river must have fish at level 1.")
	CoopWalkers.in_area = saved
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems)


func test_night_fish_and_lake_fish_keep_to_their_hour_and_water() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var all: Array[String] = Fishing.eligible("west_river", 99)
	if all.size() != 8:
		problems.append("The river has %d species, not 8." % all.size())
	for id: String in all:
		var rec: Dictionary = DataManager.get_record(&"fish", StringName(id), "species")
		for key: String in ["night", "lake"]:
			var off: Array[String] = Fishing.eligible("west_river", 99, {key: false})
			if off.has(id) == bool(rec.get(key, false)):
				problems.append("%s is wrong when %s is false." % [id, key])
		if rec["rarity"] == "legendary" and not bool(rec.get("lake", false)):
			problems.append("The legendary fish must keep to the lake.")
	# The host reads the hour and the place itself.
	var lake: Vector3 = WestRiver.LINE[WestRiver.LINE.size() - 1]
	for hour: float in [12.0, 23.0, 2.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, hour)
		for at: Vector2 in [WestRiver.bridge_at(), Vector2(lake.x, lake.y)]:
			_by_river(gs, at)
			var got: Dictionary = Fishing.water(gs, ME, "west_river")
			if got != {"night": hour != 12.0, "lake": at.y > WestRiver.LAKE_Z}:
				problems.append("At %.0f h by %s: %s" % [hour, at, got])
			gs.player_skill_xp[ME] = { "fishing": gs.xp_for_level(60) }
			# A bite itself keeps to them: all but certain to fail within 80 if it didn't.
			for n: int in 80:
				var rec: Dictionary = Fishing.species(str(Fishing.bite(gs, ME, "west_river").get("species", "")))
				if (bool(rec.get("night", false)) and not got["night"]) or (bool(rec.get("lake", false)) and not got["lake"]):
					problems.append("%s bit at %.0f h by %s." % [rec.get("name"), hour, at])
					break
	for n: int in 60:
		var id: String = Fishing.pick_species("west_river", 99, _rng(n), {"night": false, "lake": false})
		if bool(DataManager.get_record(&"fish", StringName(id), "species").get("night", false)) or bool(DataManager.get_record(&"fish", StringName(id), "species").get("lake", false)):
			problems.append("%s bit by day in the river." % id)
	_done(gs)
	return "" if problems.is_empty() else "\n".join(problems.slice(0, 6))


## A guest is told a bite's difficulty for its bar, so no river fish may have one of its own.
func test_a_river_bites_difficulty_does_not_name_the_fish() -> String:
	var by_difficulty: Dictionary = {}
	for id: String in Fishing.eligible("west_river", 99):
		var difficulty: float = float(Fishing.species(id)["difficulty"])
		by_difficulty[difficulty] = int(by_difficulty.get(difficulty, 0)) + 1
	for difficulty: float in by_difficulty:
		if by_difficulty[difficulty] < 2:
			return "Only one river fish has the difficulty %s." % difficulty
	return ""
