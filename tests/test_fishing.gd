extends RefCounted
## Slice 326: fishing. The star and value curve, the minigame's logic, the catch
## log and bag saving and loading, a spot in every area, the Fishing training
## band, seeded catch rolls, and the per-player rule. Every GameState is freed
## and the clock is put back.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ME: String = "player_1"
const AREAS: Array[String] = ["aquifer_crawl", "ice_crawl", "lava_crawl", "mine_crawl", "valles_crawl", "polar_crawl", "olympus_crawl"]


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(326326)
	gs.local_player_id = ME
	gs.fishing_poles[ME] = {"kind": "spare"}
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = 0.125
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	if gs.walkers_node != null:
		gs.walkers_node.free()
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


func test_catch_card_and_bag_price_the_same_length() -> String:
	var rng := _rng(912)
	for roll: int in 500:
		var got: Dictionary = Fishing.roll_catch("gilded_koi", 0.95, 60, rng)
		if got.value != Fishing.fish_value(got.species, got.length_cm, got.stars):
			return "The catch card and bag disagree at %s cm." % got.length_cm
	return ""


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
	for kind: String in ["farm_tank", "frost_hole", "ice_hole", "aquifer_pool", "cave_pool", "lava_pool", "west_river", "ford_pool"]:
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
	for spot_id: String in ["lava_pool", "ice_hole", "frost_hole", "aquifer_pool", "cave_pool", "west_river", "ford_pool"]:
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
			var pool: Vector3 = WalkArea.get_area(area_id).cell_to_world(Fishing.AREA_SPOT_CELLS[area_id][1])
			CoopWalkers.in_area[ME] = { "area": str(area_id), "pose": [pool.x, pool.y, pool.z, 0.0, 0.0] }
			if not Fishing.at_spot(gs, ME, spot_id):
				problems.append("%s should work for a player inside %s." % [spot_id, area_id])
			if Fishing.at_spot(gs, ME, "farm_tank") or Fishing.at_spot(gs, ME, "frost_hole"):
				problems.append("The farm spots should not work inside %s." % area_id)
	CoopWalkers.in_area.erase(ME)
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	var before: Dictionary = CoopWalkers.out.duplicate(true)
	var pools: Dictionary = FrostDressing.feature_footprints(gs.world_seed)
	for label: String in pools:
		if label.begins_with("FrozenPool"):
			var center: Vector2 = pools[label].get_center()
			CoopWalkers.out[ME] = [center.x, 0.0, center.y, 0.0, 0.0]
			break
	if not Fishing.at_spot(gs, ME, "frost_hole"):
		problems.append("The frost hole should work on the farm.")
	if Fishing.at_spot(gs, ME, "farm_tank"):
		problems.append("The tank should not work on the farm.")
	_in_dome(gs, ME)
	if not Fishing.at_spot(gs, ME, "farm_tank"):
		problems.append("The tank should work in the dome.")
	CoopWalkers.out = before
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


func test_full_basket_blocks_the_host_before_a_cast_but_never_a_reel() -> String:
	var gs := _state()
	_in_dome(gs, ME)
	var problems: Array[String] = []
	for level: int in 100:
		var steps: Array = [10, 25, 40, 60, 80].filter(func(step: int) -> bool: return level >= step)
		if Fishing.basket_limit(level) != 20 + 4 * steps.size():
			problems.append("Bad basket at level %d." % level)
	var bite := Fishing.bite(gs, ME, "farm_tank")
	for i: int in 20:
		Fishing.record_catch(gs, ME, _catch("tilapia" if i % 2 else "channel_catfish", 3, 20))
	var actions := gs.action_counts.duplicate(true)
	var memory := gs._angling.duplicate(true)
	var no := gs.fish_bite("farm_tank", ME)
	if no.ok or no.get("reason") != "Your fish basket is full (20 of 20). Sell or cook a few first." or not gs._fish_bites.is_empty() or actions != gs.action_counts or memory != gs._angling:
		problems.append("The host spent a full basket cast.")
	Fishing.reel(gs, ME, bite, 900, _rng(3))
	if Fishing.basket_count(gs, ME) != 21:
		problems.append("A fish already hooked was lost.")
	for mark: String in ["none", "q7"]:
		gs.pucker_state.mark = mark
		var lake := Fishing.bite(gs, ME, Fishing.PUCKER_LAKE)
		for attempt: int in 100:
			if mark == "none" or (lake.get("let_go", false) and lake.style != "junk"):
				break
			lake = Fishing.bite(gs, ME, Fishing.PUCKER_LAKE)
		var got := Fishing.reel(gs, ME, lake, 900, _rng(4))
		if not got.get("released", false) or got.get("let_go", false) != (mark == "q7") or got.xp <= 0 or got.log.count < 1 or Fishing.basket_count(gs, ME) != 21:
			problems.append("A full basket should log and release at %s." % mark)
	_done(gs)
	return "\n".join(problems)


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
	for i: int in Fishing.SAVED_PER_KIND + 1:
		over.append([20.0, 0.4, 3, i + 1])
	cases["over the save bound"] = { "fish_next_id": over.size(), "fish_bags": { ME: { "tilapia": over } } }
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
	if gs.walkers_node == null:
		gs.walkers_node = CoopWalkers.get_script().new()
		gs.walkers_node.farm = gs
	gs.walkers_node.stand(ME, Vector3(at.x, 0.0, at.y))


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
	if bite.get("steady") != 0 or bite.get("smooth") != 0:
		problems.append("The spare pole changed the bar.")
	for key: Variant in bite:
		if not str(key) in ["ok", "difficulty", "level", "style", "special", "hot", "steady", "smooth"]:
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
	if all.size() != 15:
		problems.append("The river has %d species, not 15." % all.size())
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
			if got != {"night": hour != 12.0, "lake": at.y > WestRiver.LAKE_Z, "season": "spring", "storm": Weather.storm_on(gs.world_seed, 1)}:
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


# --- The river has seasons ---------------------------------------------------------

## The eight kinds the river had first. They must bite all year.
const FIRST_EIGHT: Array[String] = ["red_mud_minnow", "canal_chub", "ford_dace", "reed_darter", "two_moon_loach", "lantern_perch", "silt_sturgeon", "canal_king"]
## Every other river kind: [its season or "" for any, whether it waits for a storm, whether for the night].
const SEASONAL: Dictionary = {
	"meltwater_bleak": ["spring", false, false], "sunbank_gudgeon": ["summer", false, false],
	"copper_rudd": ["autumn", false, false], "cold_bed_bream": ["winter", false, false],
	"long_night_burbot": ["winter", false, true],
	"dust_wake_skimmer": ["", true, false], "stormglass_eel": ["", true, false],
}


## A day of `gs` in `season`, with or without a storm; 0 if none in 40 years.
func _day_with(gs: GameStateScript, season: String, storm: bool) -> int:
	for day: int in range(1, 28 * 40):
		if String(Weather.season_for_day(day)) == season and Weather.storm_on(gs.world_seed, day) == storm:
			return day
	return 0


func test_seasonal_and_storm_fish_keep_to_their_days() -> String:
	var problems: Array[String] = []
	var seasons: Array[String] = []
	seasons.assign(EnvScatter.SEASONS)
	for season: String in seasons:
		for storm: bool in [false, true]:
			for night: bool in [false, true]:
				for lake: bool in [false, true]:
					var here: Dictionary = { "night": night, "lake": lake, "season": season, "storm": storm }
					var ids: Array[String] = Fishing.eligible("west_river", 99, here)
					for id: String in SEASONAL:
						var rule: Array = SEASONAL[id]
						var want: bool = (rule[0] == "" or rule[0] == season) and (not rule[1] or storm) and (not rule[2] or night)
						if ids.has(id) != want:
							problems.append("%s %s in %s." % [id, "does not bite" if want else "bites", here])
					for id: String in FIRST_EIGHT:
						var rec: Dictionary = Fishing.species(id)
						if ids.has(id) != ((night or not rec.get("night", false)) and (lake or not rec.get("lake", false))):
							problems.append("%s should not mind the season: %s." % [id, here])
					# What a guest is told of a bite may not name a seasonal fish, at any level that can hook it.
					for id: String in ids:
						if not SEASONAL.has(id):
							continue
						for level: int in [Fishing.level_needed(id, "west_river"), 99]:
							if not Fishing.eligible("west_river", level, here).any(func(other: String) -> bool:
									return other != id and Fishing.species(other)["difficulty"] == Fishing.species(id)["difficulty"]):
								problems.append("At level %d only %s has its difficulty in %s." % [level, id, here])
	for id: StringName in Fishing.species_ids():
		var rec: Dictionary = Fishing.species(String(id))
		var special: bool = rec.has("seasons") or rec.has("storm")
		if special != SEASONAL.has(String(id)) or (special and rec["spots"] != ["west_river"]):
			problems.append("%s should not have a season or a storm." % id)
		for season: Variant in rec.get("seasons", []):
			if not season in seasons:
				problems.append("%s names no season: %s." % [id, season])
		if special and rec["rarity"] == "legendary":
			problems.append("%s should not be legendary." % id)
	return "\n".join(problems.slice(0, 8))


func test_the_host_reads_the_season_and_the_storm_for_a_bite() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var saved: Dictionary = CoopWalkers.in_area.duplicate(true)
	CoopWalkers.in_area.erase(ME)
	_by_river(gs, WestRiver.bridge_at())
	gs.player_skill_xp[ME] = { "fishing": gs.xp_for_level(60) }
	for season: StringName in EnvScatter.SEASONS:
		for storm: bool in [false, true]:
			var day: int = _day_with(gs, String(season), storm)
			if day == 0:
				problems.append("No day of %s with storm %s." % [season, storm])
				continue
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 23.0)
			var bit: Dictionary = {}
			for n: int in 250:
				bit[str(Fishing.bite(gs, ME, "west_river").get("species", ""))] = true
			for id: String in SEASONAL:
				var rule: Array = SEASONAL[id]
				# 250 casts: a common or uncommon fish of the day is all but certain to bite.
				var due: bool = (rule[0] == "" or rule[0] == String(season)) and (not rule[1] or storm)
				if (bit.has(id) and not due) or (due and not bit.has(id) and Fishing.species(id)["rarity"] != "rare"):
					problems.append("%s on a day of %s, storm %s: %s." % [id, season, storm, bit.keys()])
			# The panel says the same, and names no fish.
			var said: String = Fishing.water_text(gs, ME, "west_river")
			if said != "%s water.%s" % [String(season).capitalize(), " Dust storm." if storm else ""]:
				problems.append("The panel says '%s' in %s, storm %s." % [said, season, storm])
			_by_river(gs, DownstreamCase.RILL_AT)
			var rick: String = Fishing.water_text(gs, ME, "west_river")
			if not rick.begins_with(said + "\nRick: ") or rick.length() < said.length() + 20:
				problems.append("Rick has no line in %s, storm %s." % [season, storm])
			_by_river(gs, WestRiver.bridge_at())
			if Fishing.water_text(gs, ME, "farm_tank") != "" or Fishing.water_text(gs, ME, "frost_hole") != "":
				problems.append("Only the river has seasons.")
	CoopWalkers.in_area = saved
	_done(gs)
	return "\n".join(problems.slice(0, 6))


func test_a_player_who_fishes_all_year_can_meet_every_river_fish() -> String:
	var problems: Array[String] = []
	for world_seed: int in range(1, 11):
		var met: Dictionary = {}
		var stormy: bool = false
		for day: int in range(1, 29):
			var storm: bool = Weather.storm_on(world_seed, day)
			stormy = stormy or storm
			for id: String in Fishing.eligible("west_river", 99, { "night": true, "lake": true, "season": String(Weather.season_for_day(day)), "storm": storm }):
				met[id] = true
		if not stormy:
			problems.append("Seed %d has no storm in its first year; pick another for this test." % world_seed)
		elif met.size() != 15:
			problems.append("Seed %d offers only %d river fish in a year." % [world_seed, met.size()])
	return "\n".join(problems)


func test_the_log_hints_at_seasonal_fish_only_after_some_river_fish() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var after: int = int(DataManager.get_number(&"fish", "river/hint_after", 0.0))
	var hints := func() -> Array:
		return Fishing.log_lines(gs, ME).filter(func(line: Dictionary) -> bool: return not line["known"] and line["text"] != "???")
	for n: int in 30:
		Fishing.record_catch(gs, ME, _catch("tilapia", 3, 20.0))
	for n: int in after - 1:
		Fishing.record_catch(gs, ME, _catch("canal_chub", 3, 20.0))
	if after < 2 or not hints.call().is_empty():
		problems.append("A hint came before %d river fish: %s" % [after, hints.call()])
	Fishing.record_catch(gs, ME, _catch("canal_chub", 3, 20.0))
	# At level 1 only the kinds that player can hook, and never a name.
	var texts: Array = hints.call().map(func(line: Dictionary) -> String: return line["text"])
	if texts != ["something in the West River bites only in spring", "something in the West River bites only in winter"]:
		problems.append("Level 1 is told %s." % [texts])
	gs.player_skill_xp[ME] = { "fishing": gs.xp_for_level(60) }
	var rows: Array = hints.call()
	if rows.size() != SEASONAL.size():
		problems.append("Level 60 gets %d hints, not %d." % [rows.size(), SEASONAL.size()])
	for row: Dictionary in rows:
		if row["name"] != "???" or str(Fishing.species(row["id"])["name"]).to_lower() in str(row["text"]).to_lower():
			problems.append("The hint names its fish: %s" % [row])
	# A found one says when it bites; a fish of any day says nothing.
	Fishing.record_catch(gs, ME, _catch("long_night_burbot", 3, 40.0))
	for line: Dictionary in Fishing.log_lines(gs, ME):
		if line["id"] == "long_night_burbot" and not str(line["text"]).ends_with("  bites in winter, after dark"):
			problems.append("The burbot's line: %s" % line["text"])
		if line["id"] in ["canal_chub", "tilapia"] and "bites" in str(line["text"]):
			problems.append("%s should not say when it bites." % line["id"])
	_done(gs)
	return "\n".join(problems)


## A farm saved before the river had seasons, by a player with a full log.
func test_an_old_full_log_loads_and_has_seven_more_to_find() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	for id: StringName in Fishing.species_ids():
		if not SEASONAL.has(String(id)):
			Fishing.record_catch(gs, ME, _catch(String(id), 3, 20.0))
	gs.fish_paid[ME] = { "fish_log_half": true, "fish_log_most": true, "fish_log_complete": true, "fish_grand_slam": true }
	var loaded: GameStateScript = _state()
	var why: String = str(loaded.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict()))))
	if why != "" or Fishing.species_found(loaded, ME) != 48 or Fishing.species_ids().size() != 55:
		problems.append("%s %d of %d found." % [why, Fishing.species_found(loaded, ME), Fishing.species_ids().size()])
	# The rest fill the log, and what a full log paid once is not paid again.
	for id: String in SEASONAL:
		var fish: Dictionary = _sized(id, 3, 20.0)
		var paid: Array[String] = Fishing.xp_sources_for(loaded, ME, fish, "west_river", Fishing.record_catch(loaded, ME, fish))
		if "fish_log_complete" in paid or "fish_grand_slam" in paid or not "fish_new_species" in paid:
			problems.append("%s paid %s." % [id, paid])
	if Fishing.species_found(loaded, ME) != 55:
		problems.append("The log should be full again.")
	_done(loaded)
	_done(gs)
	return "\n".join(problems)


## On the first day of a new season Rick says that the fish have changed.
func test_rick_notices_each_new_season() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var said: Dictionary = {}
	for day: int in range(2, 30):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
		NpcMoods.dawn(gs, day)
		var mood: Dictionary = NpcMoods.view(gs, DownstreamCase.NPC)
		if (day - 1) % EnvScatter.SEASON_DAYS == 0:
			said[mood["reason"]] = true
			if mood["mood"] != "cheerful":
				problems.append("Rick is %s on day %d." % [mood["mood"], day])
		elif mood["mood"] != "steady":
			problems.append("Rick is still %s on day %d." % [mood["mood"], day])
	if said.size() != 4:
		problems.append("Rick has %d season lines, not 4: %s" % [said.size(), said.keys()])
	_done(gs)
	return "\n".join(problems)


func test_the_panel_shows_the_rivers_water_and_the_log_its_hints() -> String:
	var problems: Array[String] = []
	var tree: SceneTree = Engine.get_main_loop()
	var me: String = GameState.local_player_id
	var log_before: Dictionary = GameState.fish_log.duplicate(true)
	var river: FishingUI = FishingUI.open_fishing(tree.root, "west_river")
	var tank: FishingUI = FishingUI.open_fishing(tree.root, "farm_tank")
	await tree.process_frame
	if not river._water.visible or river._water.text != Fishing.water_text(GameState, me, "west_river") or not " water." in river._water.text:
		problems.append("The river's panel says '%s'." % river._water.text)
	if tank._water.visible:
		problems.append("The tank's panel should not speak of the season.")
	river.free()
	tank.free()
	GameState.fish_log = { me: { "canal_chub": { "count": 99, "best_cm": 20.0, "best_kg": 0.3, "best_stars": 4 } } }
	var page: FishingUI = FishingUI.open_log(tree.root)
	await tree.process_frame
	var hinted: int = 0
	for label: Label in page._scroll.get_child(0).find_children("*", "Label", true, false):
		hinted += 1 if label.text.begins_with("???   something in the West River bites only") else 0
	if hinted < 2:
		problems.append("The log shows %d hints." % hinted)
	page.free()
	GameState.fish_log = log_before
	return "\n".join(problems)


func test_a_guest_keeps_the_hosts_catch_day() -> String:
	var host: GameStateScript = _state()
	var guest: GameStateScript = _state()
	var was: float = GameClock.elapsed_days
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 23)
	var day: int = GameClock.get_day_index()
	var got: Dictionary = Fishing.reel(host, "player_2", {"ok": true, "species": "red_mud_minnow", "spot": Fishing.WEST_RIVER, "style": "steady"}, 750, rng)
	# The answer arrives when the guest's own clock is already on the next day.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 1)
	Fishing.apply_reply(guest, "player_2", got)
	var kept: Variant = guest._angling.get("player_2", {}).get("caught_day")
	GameClock.elapsed_days = was
	_done(host)
	_done(guest)
	return "" if got.get("ok", false) and kept == day else "Caught on day %d, but the guest kept %s." % [day, kept]
