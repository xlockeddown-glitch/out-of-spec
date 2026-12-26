extends RefCounted

func test_two_hundred_days() -> String:
	var context := LayoutSweep.lane_context()
	for world_seed: int in [0, 7, 99, 384, 424242]:
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var previous: Array[Dictionary] = []
		for day: int in 40:
			var today := Meetings.for_day(world_seed, day)
			if today == previous or today != Meetings.for_day(world_seed, day):
				return "The daily layout did not change or did not repeat."
			previous = today
			var problem := _check(today, Forage.for_day(world_seed, day), FarmBorders.open_ground(world_seed), reachable)
			if problem != "":
				return "Seed %d day %d. %s" % [world_seed, day, problem]
	return ""


func _check(today: Array[Dictionary], finds: Array[Dictionary], ground: FarmBorders.Taken, reachable: Dictionary) -> String:
	var counts: Dictionary = {}
	var sides: Dictionary = {}
	var gifts: int = 0
	var seen: Dictionary = {}
	for m: Dictionary in today:
		var at: Vector2 = m.at
		if seen.has(m.id) or seen.values().any(func(p: Vector2) -> bool: return at.distance_to(p) < 20):
			return "Crowded or repeated meeting %s." % m
		seen[m.id] = at
		if not ground.is_free(at, 4, {Terrain.cell_at(at): true}) or not reachable.has(Terrain.cell_at(at)):
			return "Blocked home at %s." % at
		if FarmBorders._cells(at, 4, 0).keys().any(func(c: Vector2i) -> bool: return ground.dressing.has(c)) or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 4:
			return "Blocked ground at %s." % at
		if OuterFill.on_drawn_path(at, 4) or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			return "Traffic or wet ground at %s." % at
		for p: Vector3 in WildAnimals.HOME_SPOTS.values():
			if at.distance_to(Vector2(p.x, p.z)) < 15:
				return "Too near a feeding spot."
		if finds.any(func(f: Dictionary) -> bool: return at.distance_to(f.at) < 8):
			return "Too near a find."
		var ring: bool = maxf(absf(at.x), absf(at.y)) >= 80
		if m.kind != "night_rabbits" and ring != (m.kind in ["pair", "file", "far_hen", "sleepers"]):
			return "Wrong region for %s." % m
		if ring:
			sides[Vector2(signf(at.x), 0) if absf(at.x) > 80 else Vector2(0, signf(at.y))] = true
		counts[m.kind] = int(counts.get(m.kind, 0)) + 1
		if m.gift in ["stone", "seed_stock"]:
			gifts += 1
	if gifts != 1 or sides.size() != 4 or counts != {"chicks": 1, "lookout": 1, "pair": 2, "file": 1, "far_hen": 1, "night_rabbits": 2, "sleepers": 1}:
		return "Got %s, %d sides, %d gifts." % [counts, sides.size(), gifts]
	return ""


func test_clock_loops() -> String:
	var host := Meetings.for_day(384, 1)
	var guest := Meetings.for_day(384, 1)
	for i: int in host.size():
		for minute: int in 1440:
			var at := Meetings.at_time(host[i], minute)
			if at.distance_to(host[i].at) > 3 or at != Meetings.at_time(guest[i], minute) or at != Meetings.at_time(host[i], minute + 1440):
				return "Loop left home or disagreed at %s." % minute
	return ""


const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func _with_farm(check: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12.0)
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	var problem: String = check.call(farm, Meetings.for_day(farm.world_seed, 1))
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


func _stand(farm: State, at: Vector2) -> void:
	farm.walkers_node.stand(HOST, Vector3(at.x, 0, at.y))


func test_free_refusals_and_one_reward() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var calls: Array[bool] = []
		farm.meetings_changed.connect(func() -> void: calls.append(true))
		var m: Dictionary = today.front()
		var moved := "It has moved on."
		if farm.meet_animal(m.id, 1) != "Walk a little closer.":
			return "Called from a vehicle."
		_stand(farm, today.back().at)
		if farm.meet_animal(today.back().id, 1) != moved:
			return "Sleeping goats in daylight."
		var reach: float = 3.5 + Meetings.KINDS[m.kind].radius
		_stand(farm, m.at + Vector2.RIGHT * (reach + 0.01))
		if farm.meet_animal(m.id, 1) != "Walk a little closer.":
			return "Called from too far away."
		_stand(farm, m.at + Vector2.RIGHT * (reach - 0.01))
		if farm.meet_animal(m.id, 0) != moved or farm.meet_animal("missing", 1) != moved:
			return "Accepted a stale or invented slot."
		var cell := Terrain.cell_at(m.at) + Vector2i.RIGHT
		farm.structures[cell] = {"kind": "shed", "rot": 0}
		if farm.meet_animal(m.id, 1) != moved:
			return "Walked through a shed."
		farm.structures.clear()
		farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
		if farm.meet_animal(m.id, 1) != moved:
			return "Walked through a planting."
		farm.plantings.clear()
		if not calls.is_empty() or not farm.animals_met.is_empty() or farm.skill_xp("taming", HOST) != 0:
			return "A refusal changed the farm."
		var expected: Dictionary = {"chicks": 4, "lookout": 5, "pair": 6, "file": 7, "far_hen": 8, "night_rabbits": 9, "sleepers": 10}
		for meet: Dictionary in today:
			if Meetings.KINDS[meet.kind].night:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 19.5)
			if meet != m:
				_stand(farm, meet.at)
			var before := farm.skill_xp("taming", HOST)
			var signals := calls.size()
			var line: String = DataManager.get_value(&"animals", "meetings/" + meet.kind).lines[0]
			var item := "stone" if meet.gift == "stone" else FabRules.COLLECTIBLE_INPUT + "seed_stock"
			var stock := TradeRules.stock(farm, item)
			if meet.gift != "":
				line += " There's something by its feet: %s." % TradeRules.good_name(item)
			if farm.meet_animal(meet.id, 1) != line or farm.meet_animal(meet.id, 1) != "You've already stopped here today.":
				return "Wrong line or second press for %s." % meet.id
			if calls.size() != signals + 1 or farm.skill_xp("taming", HOST) != before + expected[meet.kind] or TradeRules.stock(farm, item) != stock + int(meet.gift != ""):
				return "Wrong signal, XP or gift for %s." % meet.id
		return "")


func test_today_yesterday_and_bad_books() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var m: Dictionary = today.front()
		_stand(farm, m.at)
		farm.meet_animal(m.id, 1)
		var book := farm.farm_to_dict()
		farm.animals_met.clear()
		if farm.farm_from_dict(book) != "" or not farm.met_today(m.id, HOST):
			return "Reload lost this player's meeting."
		var old := book.duplicate(true)
		old.erase("animals_met")
		if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty():
			return "An old save inherited visits."
		for bad: Variant in [1, {"day": -1, "players": {}}, {"day": 1}, {"day": 1, "players": []},
				{"day": 1, "players": {1: []}}, {"day": 1, "players": {HOST: 2}}, {"day": 1, "players": {HOST: ["unknown"]}},
				{"day": 1, "players": {HOST: [m.id, m.id]}}, {"day": 1, "players": {HOST: [5]}}]:
			old.animals_met = bad
			if not farm.farm_from_dict(old).contains("animals_met"):
				return "Accepted bad record %s." % [bad]
		old.animals_met = {"day": 0, "players": {HOST: [m.id]}}
		if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty() or farm.farm_from_dict(book) != "":
			return "Day zero or valid reload failed."
		GameClock.elapsed_days += 1.0
		if farm.met_today(m.id, HOST) or not farm.farm_to_dict().animals_met.is_empty() or farm.farm_from_dict(book) != "" or not farm.animals_met.is_empty():
			return "Yesterday's record survived."
		_stand(farm, Meetings.for_day(farm.world_seed, 2).front().at)
		return "" if farm.meet_animal(m.id, 2).begins_with("The last chick stops") else "The line did not rotate.")


func test_notebook_remembers_a_friend() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var hidden := Notebook._animals(farm).slice(3)
		for m: Dictionary in today:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22.0 if Meetings.KINDS[m.kind].night else 12.0)
			farm.walkers_node.stand("player_2", Vector3(m.at.x, 0, m.at.y))
			farm.meet_animal(m.id, 1, "player_2")
		GameClock.elapsed_days += 1.0
		var known := Notebook._animals(farm).slice(3)
		if hidden.size() != 7 or known.size() != 7:
			return "Seven rows should follow the feeding groups."
		for i: int in 7:
			var hint: String = "Take a walk close to home." if i < 2 else ("Go out after dark." if i >= 5 else "Far out, where the fields end.")
			var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + Meetings.KINDS.keys()[i])
			if hidden[i].name != "???" or hidden[i].text != hint or hidden[i].found:
				return "Spoiled a meeting."
			if not known[i].found or known[i].name != words.name or known[i].text != words.verb:
				return "Forgot a friend's visit."
		return "")
