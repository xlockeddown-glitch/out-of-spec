extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const START := Vector2(0, 26)


func _pet(farm: Node, who: String, kind: String = "hen") -> void:
	farm.grant_pet(kind, "gift", who)
	farm.set_active_pet(kind, who)
	farm._walkers().stand(who, Vector3(START.x, 0, START.y))


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(819)
	farm.walkers_node = WalkersScript.new()
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	_pet(farm, ME)
	var result: Variant = check.call(farm)
	GameClock.elapsed_days = held
	farm.walkers_node.free()
	farm.free()
	return result if result is String else "Stopped early."


func test_paid_once() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 6):
			if PetFetch.start(farm, ME, "hen", n, 0.5, 0) != "":
				return "Missing throw."
			PetFetch.advance(farm, 12)
			var before: Dictionary = farm.fetch_books.duplicate(true)
			PetFetch.start(farm, ME, "hen", n, 0.5, 0)
			if farm.skill_xp("taming", ME) != mini(n, 3) or before != farm.fetch_books or not farm.fetch_runs.is_empty():
				return "Replay paid twice or changed the book."
		GameClock.elapsed_days = 1.0
		PetFetch.start(farm, ME, "hen", 6, 0.5, 0)
		return "" if farm.skill_xp("taming", ME) == 4 and farm.player_pets[ME].days.is_empty() else "Day or outing credit.")


func test_book() -> String:
	return _farm(func(farm: Node) -> String:
		PetFetch.start(farm, ME, "hen", 1, 0.5, 0)
		var saved: Dictionary = farm.farm_to_dict()
		if saved.has("fetch_runs") or farm.farm_from_dict(saved) != "" or not farm.fetch_runs.is_empty() or not farm.fetch_books[ME].pets.hen:
			return "Lost a sticker or kept a run."
		for bad: Variant in [NAN, INF, -1, 1.5, "1", true, PetFetch.LIMIT + 1]:
			saved.fetch_books[ME].best = bad
			if farm.farm_dict_problem(saved) == "":
				return "Bad best accepted."
		saved.fetch_books[ME].best = 0
		for key: String in ["pets", "finds"]:
			saved.fetch_books[ME][key].bogus = true
			if farm.farm_dict_problem(saved) == "":
				return "Unknown sticker."
			saved.fetch_books[ME][key].erase("bogus")
		saved.erase("fetch_books")
		return "" if farm.farm_from_dict(saved) == "" and farm.fetch_books.is_empty() else "Old save.")


func test_seed() -> String:
	var seen: Dictionary = {}
	var count := 0
	for n: int in 4096:
		var found := PetFetch.find_for(819, 0, ME, n)
		if found != PetFetch.find_for(819, 0, ME, n):
			return "Find changed."
		if found != "":
			count += 1
			seen[found] = true
	return "" if seen.size() == 6 and abs(count - 512) < 90 else "Find odds."


func test_water() -> String:
	return _farm(func(farm: Node) -> String:
		var at := PetFetch.landing(farm, Vector2(53, 8), Vector2.RIGHT, 10)
		return "" if not FirstWheels.wading(at) and at.x < 60 and at.x > 53 else "Wet toy at %s." % at)


func test_deadline() -> String:
	return _farm(func(farm: Node) -> String:
		PetFetch.start(farm, ME, "hen", 1, 1.0, 0)
		# Simulate a stalled return beyond even the longest normal path.
		farm.fetch_runs[ME].toy += Vector2.UP * 40
		PetFetch.advance(farm, 12.0)
		return "" if farm.fetch_runs.is_empty() else "Still running after 12 s.")
