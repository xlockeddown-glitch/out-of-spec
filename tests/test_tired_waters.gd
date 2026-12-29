extends "res://tests/coop_farm.gd"
## Slice 832: a fishing water gets tired after a few fish a day, and the ford
## pool can be fished. Every GameState is freed and the clock is put back.

const ME: String = "player_1"
const BITE_KEYS: Array[String] = ["species", "name", "style", "special", "promised", "hot", "difficulty"]


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(832832)
	gs.local_player_id = ME
	gs.fishing_poles[ME] = {"kind": "spare"}
	gs.player_skill_xp[ME] = {"fishing": gs.xp_for_level(60)}
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	gs.set_meta(&"saved_areas", CoopWalkers.in_area.duplicate(true))
	CoopWalkers.in_area.erase(ME)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 12.0)
	return gs


func _done(gs: GameStateScript) -> void:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	CoopWalkers.in_area = gs.get_meta(&"saved_areas")
	if gs.walkers_node != null:
		gs.walkers_node.free()
	gs.free()


func _stand(gs: GameStateScript, at: Vector2) -> void:
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	if gs.walkers_node == null:
		gs.walkers_node = CoopWalkers.get_script().new()
		gs.walkers_node.farm = gs
	gs.walkers_node.stand(ME, Vector3(at.x, 0.0, at.y))


func _lake() -> Vector2:
	var end: Vector3 = WestRiver.LINE[WestRiver.LINE.size() - 1]
	return Vector2(end.x, end.y)


func _sixty(gs: GameStateScript, spot_id: String) -> String:
	var seen: PackedStringArray = []
	for n: int in 60:
		var bite: Dictionary = Fishing.bite(gs, ME, spot_id)
		var parts: PackedStringArray = []
		for key: String in BITE_KEYS:
			parts.append(str(bite.get(key)))
		seen.append(",".join(parts))
	return "|".join(seen).md5_text()


func _fixed_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng


## Lands one hand-built bite. The fixed seed gives every fish the same size.
func _land(gs: GameStateScript, spot_id: String, species_id: String, more: Dictionary = {}) -> Dictionary:
	var bite: Dictionary = {"ok": true, "spot": spot_id, "species": species_id}
	bite.merge(more, true)
	var before: int = int(gs.player_skill_xp[ME]["fishing"])
	var got: Dictionary = Fishing.reel(gs, ME, bite, 500, _fixed_rng())
	if got.get("ok", false) and int(got.xp) != int(gs.player_skill_xp[ME]["fishing"]) - before:
		got["xp"] = -1  # the card and the skill total disagree
	return got


func _count(gs: GameStateScript, key: String, n: int) -> void:
	Fishing._set_landed(gs, ME, key, GameClock.get_day_index(), n)


func _quest(gs: GameStateScript) -> Dictionary:
	return {"accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}


## Written down from the tree before this slice: the casts must not move.
func test_sixty_casts_are_the_same_bites_as_before() -> String:
	var waters: Array = [["farm_tank", "farm_tank", null], ["west_river", "west_river", WestRiver.bridge_at()],
		["west_river", "lake", _lake()], ["pucker_lake", "pucker_lake", null], ["cave_pool", "cave_pool", null]]
	var want: Dictionary = {
		"farm_tank": "da2017403fc6fb4f1dfc1bbf1340b294",
		"west_river": "397152243f89d50b744bfb7f97621c4b",
		"lake": "0a216d5ac837720661031285f61c2368",
		"pucker_lake": "8761ccad522673874318309d913da91b",
		"cave_pool": "3f97449b8cb847ec495fd6da8493baae",
	}
	var problems: Array[String] = []
	for water: Array in waters:
		var gs: GameStateScript = _state()
		if water[2] != null:
			_stand(gs, water[2])
		var got: String = _sixty(gs, water[0])
		if got != want.get(water[1], ""):
			problems.append("\"%s\": \"%s\"," % [water[1], got])
		_done(gs)
	return "\n".join(problems)


func test_xp_by_hand_for_fish_one_to_sixteen() -> String:
	var want: Dictionary = {
		"whiteleg_shrimp": [8, 8, 8, 8, 8, 6, 6, 4, 4, 2, 2, 2, 2, 2, 2, 2],
		"koi_carp": [20, 20, 20, 20, 20, 15, 15, 10, 10, 5, 5, 5, 5, 5, 5, 5],
		"lantern_koi": [93, 93, 93, 93, 93, 70, 70, 47, 47, 23, 23, 23, 23, 23, 23, 23],
		"dome_button": [2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1],
	}
	var problems: Array[String] = []
	for id: String in want:
		var each: GameStateScript = _state()
		var seen: Array = []
		for n: int in 16:
			seen.append(int(_land(each, "farm_tank", id).get("xp", -2)))
		seen[0] -= 30  # the first of a species
		if str(seen) != str(want[id]):
			problems.append("%s gave %s." % [id, seen])
		_done(each)
	var gs: GameStateScript = _state()
	_count(gs, "farm_tank", 13)
	var first: Dictionary = _land(gs, "farm_tank", "koi_carp")
	if int(first.get("xp", 0)) != 35:
		problems.append("A first koi as the 14th fish gives 5 and the whole 30, not %s." % first.get("xp"))
	Fishing.reel(gs, ME, {"ok": true, "spot": "farm_tank", "species": "koi_carp"}, 0)
	Fishing.reel(gs, ME, {"ok": true, "spot": "farm_tank", "style": "junk"}, 500, _fixed_rng())
	if Fishing.landed_today(gs, ME, "farm_tank") != 14:
		problems.append("A fish that escapes does not count.")
	var legend: Dictionary = _land(gs, "farm_tank", "gilded_koi")
	if legend.get("xp") != 382:
		problems.append("The first legendary pays 2 + 30 + 150 + 200, got %s." % legend.get("xp"))
	_done(gs)
	return "\n".join(problems)


func test_each_water_and_player_counts_apart() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var waters: Array = [["west_river", "west_river"], ["west_river", "west_river_lake"],
		["ford_pool", "ford_pool"], ["pucker_lake", "pucker_lake"], ["cave_pool", "cave_pool"]]
	_count(gs, "farm_tank", 15)
	for water: Array in waters:
		if Fishing.resting(gs, ME, water[0], water[1]):
			problems.append("The tank tired %s." % water[1])
		_land(gs, water[0], "whiteleg_shrimp", {"water": water[1]})
		if Fishing.landed_today(gs, ME, water[1]) != 1:
			problems.append("%s did not count its own fish." % water[1])
	if Fishing.landed_today(gs, "player_2", "farm_tank") != 0 or Fishing.resting(gs, "player_2", "farm_tank", "farm_tank"):
		problems.append("One player tired the water for another.")
	_stand(gs, _lake())
	var bite: Dictionary = Fishing.bite(gs, ME, "west_river")
	if bite.get("water") != "west_river_lake":
		problems.append("A lake bite carries the lake, not %s." % bite.get("water"))
	_done(gs)
	return "\n".join(problems)


func test_a_resting_water_refuses_only_ordinary_bites() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	_plain_day(gs, "farm_tank")
	_count(gs, "farm_tank", 14)
	if not Fishing.bite(gs, ME, "farm_tank").get("ok", false):
		problems.append("The 15th fish still bites.")
	_count(gs, "farm_tank", 15)
	# Today's order is a promised fish: it bites past the rest, and is not the refusal under test.
	var before: String = ""
	var refused: Dictionary = {"ok": true, "promised": true}
	for attempt: int in 10:
		if not refused.get("ok", false):
			break
		before = _untouched(gs)
		refused = Fishing.bite(gs, ME, "farm_tank")
	if refused.get("ok", false) or not refused.get("resting", false) or before != _untouched(gs):
		problems.append("The 16th bite should be refused and change nothing: %s" % refused)

	gs.downstream_state.marks.append("fish")
	if Fishing.lively_water(gs, ME, "west_river_lake") != "The West River":
		problems.append("The nearest open water to the lake is the river.")
	var named: String = Fishing.tired_line(gs, ME, "farm_tank")
	if not named.begins_with(Fishing.RESTING) or not named.ends_with(" is still lively."):
		problems.append("A resting water names another: %s" % named)
	# From the dome the nearest open water counts from the dome itself, not from the map's origin.
	var near: String = ""
	var near_gap: float = INF
	for row: Array in [["The ford pool", Terrain.WASH_AT], ["The West River", WestRiver.bridge_at()], ["The lake", _lake()]]:
		if PlaceLabels.DOME_AT.distance_to(row[1]) < near_gap:
			near_gap = PlaceLabels.DOME_AT.distance_to(row[1])
			near = row[0]
	if named != Fishing.RESTING + " %s is still lively." % near or near == "The West River":
		problems.append("From the dome the nearest water is %s, the page says: %s" % [near, named])
	for key: String in ["west_river", "west_river_lake", "ford_pool", "pucker_lake"]:
		_count(gs, key, 15)
	if not Fishing.tired_line(gs, ME, "farm_tank").ends_with("They'll be back in the morning."):
		problems.append("With every water resting: %s" % Fishing.tired_line(gs, ME, "farm_tank"))
	for key: String in ["west_river", "west_river_lake", "ford_pool", "pucker_lake"]:
		_count(gs, key, 0)

	# The Old One, an open counter quest, the river's first fish and the Pucker promise.
	_stand(gs, _lake())
	_count(gs, "west_river_lake", 15)
	_count(gs, "west_river", 15)
	gs.downstream_state.marks.erase("fish")
	gs.fish_log[ME] = {"red_mud_minnow": {"count": 1}}
	gs.quest_state["the_old_one"] = _quest(gs)
	# These stories are exactly what still_wanted checks, so the water never rests while they wait.
	if Fishing.resting(gs, ME, "west_river_lake", "west_river_lake"):
		problems.append("A lake with the Old One's ask open does not rest.")
	var old: Dictionary = Fishing.bite(gs, ME, "west_river")
	if old.get("species") != DownstreamCase.OLD_ONE:
		problems.append("The Old One must bite at a resting lake: %s" % old)
	gs.quest_state.erase("the_old_one")
	gs.downstream_state.marks.append("fish")
	_stand(gs, WestRiver.bridge_at())
	if not Fishing.resting(gs, ME, "west_river", "west_river"):
		problems.append("The river should rest with no quest open.")
	gs.player_quest_state[ME] = {"daily_rill_river": _quest(gs)}
	if Fishing.resting(gs, ME, "west_river", "west_river") or not Fishing.bite(gs, ME, "west_river").get("ok", false):
		problems.append("An open quest can still be finished at the river.")
	gs.player_quest_state.erase(ME)
	gs.downstream_state.marks.erase("fish")
	gs.fish_log.erase(ME)
	if Fishing.resting(gs, ME, "west_river", "west_river"):
		problems.append("Until the first river fish, the river does not rest.")
	if not Fishing.bite(gs, ME, "west_river").get("ok", false):
		problems.append("The story's first river fish must still bite.")
	_count(gs, "pucker_lake", 15)
	gs.pucker_state["mark"] = "met"
	_stand(gs, Vector2(PuckerLake.CENTER.x, PuckerLake.CENTER.y))
	if Fishing.resting(gs, ME, "pucker_lake", "pucker_lake"):
		problems.append("Until the sample is taken, Pucker's lake does not rest.")
	var sample: Dictionary = Fishing.bite(gs, ME, "pucker_lake")
	if not sample.get("ok", false) or not sample.get("promised", false):
		problems.append("A promised Pucker bite must not be refused.")
	_done(gs)
	return "\n".join(problems)


## Moves the clock to a day when today's order can bite at `spot_id`; returns it.
func _order_day(gs: GameStateScript, spot_id: String) -> String:
	for day: int in range(2, 120):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		var order: String = Fishing.todays_order(gs, ME)
		if order != "" and order in Fishing.eligible(spot_id, 60, Fishing.water(gs, ME, spot_id)):
			return order
	return ""


## Moves the clock to a day when today's order cannot bite at `spot_id`, so a resting water is plainly shut.
func _plain_day(gs: Node, spot_id: String) -> void:
	for day: int in range(2, 120):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		if not Fishing.todays_order(gs, ME) in Fishing.eligible(spot_id, 60, Fishing.water(gs, ME, spot_id)):
			return


## What a refused bite may not change: counts, the tired water and the line's own streak (not the host-only refusal count).
func _untouched(gs: Node) -> String:
	var line: Dictionary = (gs._angling.get(ME, {}) as Dictionary).duplicate()
	line.erase("refused")
	line.erase("refused_key")
	line.erase("refused_day")
	if not line.has("casts"):
		line.clear()
	return var_to_str([gs.action_counts, line, gs.fish_tired])


func test_a_resting_water_keeps_todays_order_and_the_page_agrees() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var order: String = _order_day(gs, "farm_tank")
	if order == "":
		problems.append("No day had an order the tank can give.")
	_count(gs, "farm_tank", 15)
	var line: String = Fishing.tired_line(gs, ME, "farm_tank")
	if not Fishing.resting(gs, ME, "farm_tank", "farm_tank") or Fishing.shut(gs, ME, "farm_tank", "farm_tank") \
			or not line.begins_with(Fishing.RESTING) or not line.ends_with(Fishing.OPEN_REASON) or line.contains("lively"):
		problems.append("A resting water with today's order open says why casting is open: %s" % line)
	var took: int = 0
	var refused: int = 0
	for n: int in 200:
		var before: String = _untouched(gs)
		var bite: Dictionary = Fishing.bite(gs, ME, "farm_tank")
		if bite.get("ok", false):
			took += 1
			if bite.species != order or not bite.promised:
				problems.append("Only the order bites at a resting water, not %s." % bite.species)
		else:
			refused += 1
			if not bite.get("resting", false) or before != _untouched(gs):
				problems.append("An ordinary bite is refused and changes nothing: %s" % bite)
	if took == 0 or refused == 0:
		problems.append("Expected the order and refusals in 200 casts: %d and %d." % [took, refused])
	# The river's hinted kind: the page and the host agree on every day.
	gs.downstream_state.marks.append("fish")
	gs.fish_log[ME] = {"red_mud_minnow": {"count": 12}}
	_stand(gs, WestRiver.bridge_at())
	var opened: int = 0
	for day: int in range(2, 60):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		_count(gs, "west_river", 15)
		var seen_ok: bool = false
		for n: int in 100:
			var tried: Dictionary = Fishing.bite(gs, ME, "west_river")
			seen_ok = seen_ok or tried.get("ok", false)
		var shut: bool = Fishing.shut(gs, ME, "west_river", "west_river")
		opened += 1 if seen_ok else 0
		if seen_ok and shut:
			problems.append("Day %d: the host gave a promised bite but the page is shut." % day)
			break
	if opened == 0:
		problems.append("No day had a hinted or ordered river kind.")
	_done(gs)
	return "\n".join(problems)


func test_three_order_catches_end_the_promise_for_today() -> String:
	var gs: GameStateScript = _state()
	var order: String = _order_day(gs, "farm_tank")
	_count(gs, "farm_tank", Fishing.rest_after())
	for n: int in 3:
		if not Fishing.promised_open(gs, ME, "farm_tank") or not _land(gs, "farm_tank", order).get("ok", false):
			_done(gs)
			return "The tank should still give order fish %d." % (n + 1)
	var shut: bool = Fishing.shut(gs, ME, "farm_tank", "farm_tank") and Fishing.bite(gs, ME, "farm_tank").get("resting", false)
	gs.player_skill_xp["player_2"] = {"fishing": gs.xp_for_level(60)}
	var other: bool = Fishing.promised_open(gs, "player_2", "farm_tank")
	GameClock.elapsed_days += 1.0
	var fresh: bool = Fishing.landed_today(gs, ME, Fishing.ORDER_COUNT) == 0
	_done(gs)
	return "" if shut and other and fresh else "The order limit should last one day for one angler."


## Casting again at a resting water with a promised fish open must not roll the same refusal for ever.
func test_a_refused_cast_rolls_again_and_the_promised_fish_comes() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	gs.downstream_state.marks.append("fish")
	gs.fish_log[ME] = {"red_mud_minnow": {"count": 12}}
	var runs: Array[int] = []
	for spot_id: String in ["farm_tank", "west_river"]:
		_stand(gs, WestRiver.bridge_at() if spot_id == "west_river" else Vector2(18.5, 7.0))
		for day: int in range(2, 62):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			gs._angling.erase(ME)
			_count(gs, spot_id, 15)
			if not Fishing.promised_open(gs, ME, spot_id):
				continue
			var cast: int = gs.action_count("fish_cast", ME)
			var tried: int = 0
			var came: Dictionary = {}
			while tried < 20 and came.is_empty():
				tried += 1
				var bite: Dictionary = Fishing.bite(gs, ME, spot_id)
				if bite.get("ok", false):
					came = bite
			if came.is_empty() or not came.get("promised", false):
				problems.append("%s day %d: no promised fish in 20 casts." % [spot_id, day])
				continue
			if gs.action_count("fish_cast", ME) != cast + 1 or gs._angling[ME].has("refused"):
				problems.append("%s day %d: refusals must not use the cast number, and the fish ends the run." % [spot_id, day])
			runs.append(tried)
	if runs.is_empty():
		problems.append("No day had a promised fish at a resting water.")
	runs.sort()
	var worst: int = runs[-1] if not runs.is_empty() else 0
	print("S832 casts to the promised fish over %d days: median %d, worst %d" % [runs.size(), runs[runs.size() / 2] if not runs.is_empty() else 0, worst])
	if worst > Fishing.RETRIES_BEFORE_PROMISED + 1:
		problems.append("The promised fish took %d casts." % worst)
	_done(gs)
	return "\n".join(problems)


## An angler on day `day` at `at` who has done nothing yet, with the hinted river kinds open.
func _angler(at: Vector2, day: int) -> GameStateScript:
	var gs: GameStateScript = _state()
	gs.downstream_state.marks.append("fish")
	gs.fish_log[ME] = {"red_mud_minnow": {"count": 12}}
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
	_stand(gs, at)
	return gs


## Refuses up to `most` casts at `spot_id` (its water resting); returns how many were refused.
func _refuse(gs: GameStateScript, spot_id: String, key: String, most: int) -> int:
	_count(gs, key, 15)
	var refused: int = 0
	while refused < most and Fishing.promised_open(gs, ME, spot_id):
		if Fishing.bite(gs, ME, spot_id).get("ok", false):
			return -1
		refused += 1
	return refused


## What the retry count may not do: a cast on a new day, or at another water, rolls like a clean angler's.
func test_a_leftover_retry_count_never_moves_another_cast() -> String:
	var problems: Array[String] = []
	var dawns: int = 0
	var lakes: int = 0
	var opened: int = 0
	for day: int in range(2, 40):
		# Refusals today, then dawn.
		var gs: GameStateScript = _angler(Vector2(18.5, 7.0), day)
		var refused: int = _refuse(gs, "farm_tank", "farm_tank", 3)
		if refused > 0:
			dawns += 1
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 12.0)
			var next: String = var_to_str(Fishing.bite(gs, ME, "farm_tank"))
			_done(gs)
			var clean: GameStateScript = _angler(Vector2(18.5, 7.0), day + 1)
			if next != var_to_str(Fishing.bite(clean, ME, "farm_tank")):
				problems.append("Day %d: a cast after dawn rolled differently from a clean angler's." % day)
			_done(clean)
		else:
			_done(gs)
		# Refusals at the resting lake, then a cast in the fresh river.
		gs = _angler(_lake(), day)
		refused = _refuse(gs, "west_river", "west_river_lake", 3)
		if refused > 0:
			lakes += 1
			_stand(gs, WestRiver.bridge_at())
			var river: String = var_to_str(Fishing.bite(gs, ME, "west_river"))
			_done(gs)
			var fresh: GameStateScript = _angler(WestRiver.bridge_at(), day)
			if river != var_to_str(Fishing.bite(fresh, ME, "west_river")):
				problems.append("Day %d: a river cast after lake refusals rolled differently from a clean angler's." % day)
			_done(fresh)
		else:
			_done(gs)
		# Refusals at the resting river, then a quest that wants river fish opens it again.
		gs = _angler(WestRiver.bridge_at(), day)
		refused = _refuse(gs, "west_river", "west_river", 3)
		if refused > 0:
			opened += 1
			gs.player_quest_state[ME] = {"daily_rill_river": _quest(gs)}
			var wanted: String = var_to_str(Fishing.bite(gs, ME, "west_river"))
			_done(gs)
			var asked: GameStateScript = _angler(WestRiver.bridge_at(), day)
			_count(asked, "west_river", 15)
			asked.player_quest_state[ME] = {"daily_rill_river": _quest(asked)}
			if wanted != var_to_str(Fishing.bite(asked, ME, "west_river")):
				problems.append("Day %d: a cast after a quest opened the river rolled differently from a clean angler's." % day)
			_done(asked)
		else:
			_done(gs)
	if dawns < 3 or lakes < 3 or opened < 3:
		problems.append("Too few days gave refusals to test: %d at dawn, %d lake to river, %d opened again." % [dawns, lakes, opened])
	return "\n".join(problems)


## A walk away (fish_cancel) leaves the same water on the same day still resting, so the count goes on.
func test_the_retry_count_goes_on_after_a_cancel() -> String:
	var problems: Array[String] = []
	var tried: int = 0
	for day: int in range(2, 40):
		var gs: GameStateScript = _angler(Vector2(18.5, 7.0), day)
		var refused: int = _refuse(gs, "farm_tank", "farm_tank", 3)
		if refused < 3:
			_done(gs)
			continue
		tried += 1
		gs.fish_cancel(ME)
		if int(gs._angling[ME].get("refused", 0)) != 3:
			problems.append("Day %d: a cancel must leave the count at 3." % day)
		var casts: int = 3
		var came: Dictionary = {}
		while casts < 8 and came.is_empty():
			casts += 1
			var bite: Dictionary = Fishing.bite(gs, ME, "farm_tank")
			if bite.get("ok", false):
				came = bite
		if came.is_empty() or not came.get("promised", false):
			problems.append("Day %d: no promised fish by the 8th cast after a cancel." % day)
		_done(gs)
	if tried < 3:
		problems.append("Too few days to test a cancel: %d." % tried)
	return "\n".join(problems)


func test_dawn_and_a_clock_put_back() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	_stand(gs, _lake())
	var held: Dictionary = Fishing.bite(gs, ME, Fishing.WEST_RIVER)
	_count(gs, "west_river_lake", 15)
	_stand(gs, WestRiver.bridge_at())
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
	if Fishing.landed_today(gs, ME, "west_river_lake") != 0 or Fishing.resting(gs, ME, Fishing.WEST_RIVER, "west_river_lake"):
		problems.append("Dawn should wake the water.")
	# A line held over dawn counts for the new day: 8 and the first-of-a-species 30.
	held.species = "red_mud_minnow"
	held.style = "steady"
	var got: Dictionary = Fishing.reel(gs, ME, held, 500, _fixed_rng())
	if int(got.get("xp", 0)) != 38 or Fishing.landed_today(gs, ME, "west_river_lake") != 1:
		problems.append("A reel after dawn is the new day's first: %s" % got.get("xp"))
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12.0)
	if Fishing.landed_today(gs, ME, "west_river_lake") != 0:
		problems.append("A day later than the clock counts as nothing.")
	_done(gs)
	return "\n".join(problems)


func test_the_ford_pool_fishes_from_every_side() -> String:
	var problems: Array[String] = []
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var poles: Dictionary = GameState.fishing_poles.duplicate(true)
	GameState.fishing_poles[GameState.local_player_id] = {"kind": "spare"}
	var held_riding: Dictionary = CoopWalkers.riding.duplicate(true)
	var me: String = GameState.local_player_id
	var farm: Node = load("res://scripts/main_farm.gd").new()
	var gs: GameStateScript = _state()
	for turn: int in 16:
		var way := Vector2.from_angle(TAU * turn / 16.0)
		var at: Vector2 = Terrain.WASH_AT
		while Ford.gap_m(at) < 0.5 and at.distance_to(Terrain.WASH_AT) < 30.0:
			at += way * 0.25
		_stand(gs, at)
		CoopWalkers.stand(me, Vector3(at.x, 0.0, at.y))
		var prompt: Dictionary = farm._frost_pool_target()
		var bite: Dictionary = Fishing.bite(gs, ME, Fishing.FORD_POOL)
		if bite.get("water") != Fishing.FORD_POOL:
			problems.append("A bite by the ford went to another water.")
		var float_at: Vector3 = Fishing.float_at(gs, ME, "ford_pool")
		if prompt.get("spot") != "ford_pool" or prompt.get("verb") != "Fish" or not Fishing.at_spot(gs, ME, "ford_pool") \
				or bool(Fishing.water(gs, ME, "ford_pool").lake):
			problems.append("At %s the water is not the pool: %s" % [at, prompt])
		if Ford.gap_m(Vector2(float_at.x, float_at.z)) > 0.01:
			problems.append("At %s the float lands dry, at %s." % [at, float_at])
	for at: Vector2 in [WestRiver.bridge_at(), _lake()]:
		CoopWalkers.stand(me, Vector3(at.x, 0.0, at.y))
		if farm._frost_pool_in_reach().get("spot") != "west_river":
			problems.append("The river changed at %s." % at)
	CoopWalkers.stand(me, Vector3(Terrain.WASH_AT.x, 0.0, Terrain.WASH_AT.y))
	if farm.verb_target().get("spot") != "ford_pool":
		problems.append("On foot in the ford, E is Fish at the pool: %s" % [farm.verb_target()])
	CoopWalkers.out.erase(me)
	CoopWalkers.riding[me] = "cart_1"
	var riding: Dictionary = farm.verb_target()
	if riding.get("spot", "") != "" or riding.get("verb", "") == Fishing.GET_OUT:
		problems.append("A rover in the ford keeps its own verbs: %s" % riding)

	_stand(gs, Terrain.WASH_AT)
	CoopWalkers.out.erase(me)
	CoopWalkers.stand(me, Vector3(Terrain.WASH_AT.x, 0.0, Terrain.WASH_AT.y))
	if farm._frost_pool_target().get("spot") != "ford_pool":
		problems.append("The ford has no fishing prompt on foot.")
	var seen: Dictionary = {}
	for n: int in 600:
		seen[str(Fishing.bite(gs, ME, "ford_pool").get("species"))] = true
	for id: StringName in Fishing.all_species_ids():
		if "ford_pool" in Fishing.species(String(id)).get("spots", []) and not seen.has(String(id)):
			problems.append("%s never bit in the pool." % id)
	gs.fish_tired.clear()
	var catch: Dictionary = _land(gs, "ford_pool", "whiteleg_shrimp")
	if catch.xp != 36 or gs.action_count("fish_west_river", ME) != 0:
		problems.append("The pool should give 6 and the first 30 and leave the river counter alone.")
	# A river kind from the pool moves the river quest counter once per fish, with no XP of its own.
	var minnow: Dictionary = _land(gs, "ford_pool", "red_mud_minnow")
	if minnow.xp != 36 or gs.action_count("fish_west_river", ME) != 1 or gs.action_xp("fish_west_river", ME) != 0:
		problems.append("A minnow from the pool counts once for the river counter and pays the pool's 6 and the first 30: %s" % minnow.xp)
	_land(gs, "ford_pool", "ford_dace")
	if gs.action_count("fish_west_river", ME) != 2 or gs.action_count("fish_ford_pool", ME) != 3 or Fishing.river_catches(gs, ME) != 2 \
			or gs._angling.get(ME, {}).has("caught_day"):
		problems.append("Two river kinds make two on the counter, and the river is not marked fished.")
	# Small fry that live in the river too pay their own count there, so at the pool they add nothing to the river's.
	var ask: Dictionary = DataManager.get_record(&"quests", "daily_rill_river", "quests")
	var words: String = QuestEngine.step_text(ask.steps[0])
	if "not small fry" not in words or "ford" not in words:
		problems.append("The river ask leaves out which catches count: " + words)
	var fry: Dictionary = _land(gs, "ford_pool", "dust_bunny")
	if not fry.get("ok", true) or gs.action_count("fish_west_river", ME) != 2:
		problems.append("A dust bunny from the pool must not move the river counter: %d" % gs.action_count("fish_west_river", ME))
	if not str(Fishing.log_lines(gs, ME)).contains("Ford pool"):
		problems.append("The log should name the Ford pool.")
	GameState.fishing_poles = poles
	CoopWalkers.out = held_out
	CoopWalkers.riding = held_riding
	farm.free()
	_done(gs)
	return "\n".join(problems)


func test_the_count_is_saved_and_checked() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	_count(gs, "farm_tank", 7)
	Fishing._set_landed(gs, "player_2", "west_river", GameClock.get_day_index(), 3)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	data["fish_tired"] = JSON.parse_string(JSON.stringify(data["fish_tired"]))
	var again: GameStateScript = GameStateScript.new()
	again.build_registry()
	var why: String = again.farm_from_dict(data)
	if why != "" or Fishing.landed_today(again, ME, "farm_tank") != 7:
		problems.append("A reload lost the day's catch: %s" % why)
	var old: Dictionary = data.duplicate(true)
	old.erase("fish_tired")
	why = again.farm_from_dict(old)
	if why != "" or not again.fish_tired.is_empty():
		problems.append("An older save should load with no water tired: %s" % why)
	for bad: Variant in [5, [], {"day": 3}, {"landed": {}}, {"day": -1, "landed": {}}, {"day": "x", "landed": {}}, {"day": NAN, "landed": {}},
			{"day": 3, "landed": 3}, {"day": 3, "landed": {ME: 3}}, {"day": 3, "landed": {2: {}}}, {"day": 3, "landed": {ME: {"farm_tank": -1}}},
			{"day": 3, "landed": {ME: {"farm_tank": "2"}}}, {"day": 3, "landed": {ME: {4: 1}}},
			{"day": 3.5, "landed": {}}, {"day": 3, "landed": {ME: {"ford_pool": 1.5}}}, {"day": 3, "landed": {ME: {"dry": 1}}}]:
		data["fish_tired"] = bad
		if gs.farm_dict_problem(data) == "":
			problems.append("A save with fish_tired %s should be refused." % [bad])
	gs.guest_ids["h"] = "player_2"
	gs._forget_a_guest([ME] as Array[String])
	if (gs.fish_tired["landed"] as Dictionary).has("player_2") or Fishing.landed_today(gs, ME, "farm_tank") != 7:
		problems.append("Only the forgotten guest's catch should go.")
	gs.new_farm()
	if not gs.fish_tired.is_empty():
		problems.append("A new farm starts with no water tired.")
	again.free()
	_done(gs)
	return "\n".join(problems)


func test_a_guest_gets_the_hosts_numbers_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var copy: GameStateScript = guest.commands.state
		_walk(who, WestRiver.bridge_at())
		farm.fishing_poles[who] = {"kind": "spare"}
		farm.downstream_state.marks.append("fish")
		Fishing._set_landed(farm, who, "west_river", GameClock.get_day_index(), 9)
		var bite: Variant = _ask(guest, &"fish_bite", ["west_river"])
		if not bite is Dictionary or not bite.get("ok", false):
			return "The guest got no bite: %s" % [bite]
		farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC + 100
		farm._fish_bites[who].merge({"species": "red_mud_minnow", "style": "steady"}, true)
		var before: int = int(farm.player_skill_xp.get(who, {}).get("fishing", 0))
		var got: Variant = _ask(guest, &"fish_reel", [500])
		if not got is Dictionary or not got.get("ok", false) or int(got.xp) != int(farm.player_skill_xp[who]["fishing"]) - before:
			return "The guest's card and the skill total differ: %s" % [got]
		if got.get("tired", [0, 0])[1] != 10 or farm.action_xp("fish_west_river", who) != 2:
			return "The 10th fish pays the river row at 25 percent (2 of 8): %s, %s" % [got.get("tired"), farm.action_xp("fish_west_river", who)]
		var retry: Variant = _ask(guest, &"fish_reel", [500])
		if retry is Dictionary and retry.get("ok", false) and retry != got:
			return "A repeated reel gave a different catch."
		FarmCommands.guest = true
		Fishing.apply_reply(copy, who, got)
		Fishing.apply_reply(copy, who, got)
		FarmCommands.guest = false
		if Fishing.landed_today(farm, who, "west_river") != 10 or Fishing.landed_today(copy, who, "west_river") != 10:
			return "One fish counted %s and %s." % [Fishing.landed_today(farm, who, "west_river"), Fishing.landed_today(copy, who, "west_river")]
		if not _same(guest) or not _both(func() -> bool: return copy.fish_tired == farm.fish_tired and copy.player_skill_xp == farm.player_skill_xp):
			return "The count did not reach the guest."
		var late: Node = _join()
		if late == null or not _both(func() -> bool: return late.commands.state.fish_tired == farm.fish_tired):
			return "A late joiner should get the day's count."
		return ""
	)


func _send(view: Viewport, event: InputEvent) -> void:
	for pressed: bool in [true, false]:
		event.set("pressed", pressed)
		view.push_input(event.duplicate(), true)


func test_the_page_says_how_the_water_feels() -> String:
	var tree: SceneTree = Engine.get_main_loop()
	var me: String = GameState.local_player_id
	var held: Dictionary = {}
	var next_id: int = GameState.fish_next_id
	for field: String in ["_fish_last_bite", "_fish_bites", "_angling", "fish_tired", "fishing_poles", "player_skill_xp", "player_places", "fish_log", "fish_bags", "action_counts"]:
		held[field] = (GameState.get(field) as Dictionary).duplicate(true)
	var held_scale: float = tree.root.content_scale_factor
	var held_size: Vector2i = tree.root.content_scale_size
	var held_day: float = GameClock.elapsed_days
	GameState.fish_tired = {}
	GameState._fish_bites.erase(me)
	GameState._fish_last_bite.erase(me)
	GameState.fishing_poles[me] = {"kind": "spare"}
	GameState.player_skill_xp[me] = {"fishing": GameState.xp_for_level(60)}
	GameState.player_places[me] = [ZonePresence.DOME, 0]
	_plain_day(GameState, "farm_tank")
	var problems: Array[String] = []
	var ui: FishingUI = FishingUI.open_fishing(tree.root, "farm_tank")
	await tree.process_frame
	if not ui._playing or not ui._track.visible:
		problems.append("A fresh tank should let the player cast.")
	var wary: String = "The fish here are getting wary. Less practice from each one."
	for row: Array in [[0, ""], [4, ""], [5, wary], [11, wary], [12, "Nearly quiet here. 3 more before this water rests."],
			[14, "Nearly quiet here. 1 more before this water rests."]]:
		Fishing._set_landed(GameState, me, "farm_tank", GameClock.get_day_index(), row[0])
		if (ui._tired_line.text if ui._tired.visible else "") != row[1] or ui._again.disabled:
			problems.append("At %d the page says \"%s\"." % [row[0], ui._tired_line.text])
	GameState.fish_log[me] = {}
	GameState.fish_bags[me] = {}
	_land(GameState, "farm_tank", "whiteleg_shrimp")
	var got: Dictionary = _land(GameState, "farm_tank", "whiteleg_shrimp")
	ui._show_catch(got)
	if not ui._stamp.text.contains("+2 XP") or got.xp != 2:
		problems.append("The card should show the same 2 XP as the reel.")
	var held_window: Vector2i = tree.root.size
	# Large text, then a phone-sized window: the game scales its canvas to the window.
	for size: Array in [[1.25, Vector2i(1280, 720), Vector2i(1280, 720)], [1.0, held_size, Vector2i(390, 844)]]:
		ui.close()
		await tree.process_frame
		tree.root.content_scale_factor = size[0]
		tree.root.content_scale_size = size[1]
		tree.root.size = size[2]
		Fishing._set_landed(GameState, me, "farm_tank", GameClock.get_day_index(), 15)
		ui = FishingUI.open_fishing(tree.root, "farm_tank")
		for frame: int in 3:
			await tree.process_frame
		var text: String = ui._tired_line.text
		if not text.begins_with(Fishing.RESTING) or not (text.ends_with(" is still lively.") or text.ends_with("back in the morning.")):
			problems.append("Resting, the page says \"%s\"." % text)
		if ui._track.visible:
			problems.append("A resting water leaves no empty reel bar.")
		var shown: Rect2 = ui.get_viewport().get_visible_rect()
		for control: Control in [ui._tired_line, ui._drops, ui._again, ui._close]:
			if not shown.grow(1.0).encloses(control.get_global_rect()):
				problems.append("%s does not fit in %s: %s" % [control.get_class(), shown.size, control.get_global_rect()])
		var focus: Control = ui.get_viewport().gui_get_focus_owner()
		if not ui._again.visible or not ui._again.disabled or focus != ui._buttons.get_child(1):
			problems.append("Resting, CAST AGAIN is off and the pad is on the next button, not %s." % [focus])
	tree.root.content_scale_factor = held_scale
	tree.root.content_scale_size = held_size
	tree.root.size = held_window
	await tree.process_frame
	# Mouse, pad and keys all leave a resting water alone.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = ui._again.get_global_rect().get_center()
	_send(ui.get_viewport(), click)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	_send(ui.get_viewport(), pad)
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.physical_keycode = KEY_LEFT
	_send(ui.get_viewport(), key)
	if ui.get_viewport().gui_get_focus_owner() == ui._again:
		problems.append("Keys or pad reached the resting CAST AGAIN.")
	await tree.process_frame
	if ui._track.visible or not ui._again.disabled or ui._playing or Fishing.landed_today(GameState, me, "farm_tank") != 15:
		problems.append("A resting water took a cast.")
	for event: InputEvent in [click, pad, key]:
		var log_button: Button = ui._buttons.get_child(1)
		log_button.grab_focus()
		if event == click:
			click.position = log_button.get_global_rect().get_center()
		elif event == key:
			key.keycode = KEY_ENTER
			key.physical_keycode = KEY_ENTER
		else:
			pad.button_index = JOY_BUTTON_A
		_send(ui.get_viewport(), event)
		await tree.process_frame
		if not is_instance_valid(ui._over):
			problems.append("%s did not open the catch log." % event.get_class())
		else:
			ui._over.close()
			await tree.process_frame
	# Dawn with the page open.
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 12.0)
	for frame: int in 2:
		await tree.process_frame
	if ui._tired.visible or ui._again.disabled or not ui._track.visible:
		problems.append("Dawn should clear the open page.")
	# Dusk on the same day: the night fish come, so the open page asks again whether it may cast.
	ui._again.disabled = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 22.0)
	for frame: int in 2:
		await tree.process_frame
	if ui._again.disabled:
		problems.append("Dusk should make the open page ask again.")
	GameClock.elapsed_days = held_day
	GameState.fish_next_id = next_id
	ui.close()
	await tree.process_frame
	for field: String in held:
		GameState.set(field, held[field])
	return "\n".join(problems)
