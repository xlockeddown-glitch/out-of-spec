extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Pantry: GDScript = preload("res://tests/test_cooking.gd")
const ME: String = "player_1"
const DISH: String = "reed_porridge"


func test_unlocks_leans_and_bag() -> String:
	for level: int in range(1, 37):
		var open: Array[String] = CookingBar.styles(level)
		if open != ["stir", "season", "flip", "simmer"].slice(0, 1 + int(level >= 8) + int(level >= 20) + int(level >= 35)):
			return "Wrong styles at %d." % level
		var memory: Dictionary = {}
		for turn: int in 50:
			if CookingBar.choose(Cooking.recipe("fish_fry"), level, memory) not in open or (level >= 8 and memory.run > 2):
				return "Locked or repeated style."
	var lean: Dictionary = {"fish_fry": ["flip"], "lantern_toast": ["flip"], "reed_stew": ["simmer", "stir"],
		"nominal_salad": ["season"], "red_planet_ketchup": ["season"]}
	for id: String in lean:
		var hits: int = 0
		for turn: int in 600:
			hits += int(CookingBar.choose(Cooking.recipe(id), 40, {}) in lean[id])
		if hits < 200 * lean[id].size():
			return "Missing lean for " + id
	var bag: Dictionary = {}
	var seen: Dictionary = {}
	for turn: int in CookingBar.SURPRISES.size():
		seen[MiningBar.surprise(bag, CookingBar.SURPRISES)] = true
	return "" if seen.size() >= 8 and seen.size() == CookingBar.SURPRISES.size() else "Repeated surprise."


func test_calendar_and_pay() -> String:
	var days: int = 1700
	var count: int = 0
	for level: int in [5, 20, 40, 60, 99]:
		var ids: Array[String] = []
		var base: int = 0
		var bonus: float = 0
		for id: String in Cooking.recipe_ids():
			var r: Dictionary = Cooking.recipe(id)
			if r.min_level <= level and (level == 99 or r.how_learned == "start"):
				ids.append(id)
				base += r.xp + (Cooking.source_xp(Cooking.TOPPING_SOURCE) if Cooking._uses_rare(r.ingredients) else 0)
				bonus += roundi(r.xp * 0.1) * 0.9
		var met: int = 0
		count = 0
		for world: int in 10:
			var dry: int = 0
			for day: int in 170:
				var before: int = count
				for id: String in ids:
					count += int(CookingBar.special(world, day, id))
				met += int(count > before)
				dry = dry + 1 if count == before else 0
				if dry > 2:
					return "Beginner missed three days."
		var share: float = float(count) / (days * ids.size())
		print("Cooking ", level, " recipes ", ids.size(), " days ", float(met) / days, " share ", share,
			" extra servings ", float(count) / days, " XP ", bonus, " of ", base)
		if absf(share - 0.06) > 0.005 or bonus >= base * 0.1:
			return "Orders or XP out of range."
	return ""


## Read the visible mark every few frames. The player never knows the next mark.
func _play(kind: String, mode: int, delay: int) -> float:
	if mode == MinigameSettings.Mode.OFF:
		return CookingBar.OFF_SCORE / 10.0
	var bar := CookingBar.new(kind, mode)
	var held: bool = false
	for frame: int in 481:
		var tap: int = -1
		if frame % delay == 0:
			held = bar.marker <= bar.target
			if bar.task() == "simmer":
				if bar.marker >= bar.target + 0.065:
					tap = 0
			elif bar.marker >= bar.target:
				tap = bar.ticket[bar.index] if kind == "season" else 0
		bar.step(1.0 / 60, held, tap)
		if bar.finished:
			if frame < 179 or frame >= 480 or not CookingBar.in_time(kind, roundi((frame + 1) * 1000.0 / 60), mode):
				return -10000
			return bar.result() / 10.0
	return -10000


func test_simulated_chef() -> String:
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for kind: String in CookingBar.BEATS:
			var total: float = 0
			for trial: int in 30:
				total += _play(kind, mode, 2 + trial % 4)
			means[kind] = total / 30
		print("Cooking mode ", mode, " ", means)
		for kind: String in means:
			if means[kind] < 60 or absf(means[kind] - means.stir) > 10:
				return "Cooking quality drift %s." % means
	var miss := CookingBar.new("special")
	miss.step(6, false)
	return "" if miss.finished and miss.result() < 700 else "Cannot miss the order."


func _case(check: Callable, special: bool = false) -> String:
	var farm: Farm = Pantry.new()._state()
	var previous: Node = FarmCommands.state
	var guest: bool = FarmCommands.guest
	var day: float = GameClock.elapsed_days
	FarmCommands.guest = false
	FarmCommands.state = farm
	farm.player_skill_xp.clear()
	farm.player_places[ME] = [ZonePresence.DOME, 0]
	Pantry.new()._crops(farm, "biscuit_reed", 24)
	GameClock.elapsed_days = 0
	while CookingBar.special(farm.world_seed, GameClock.get_day_index(), DISH) != special:
		GameClock.elapsed_days += 1
	var why: String = check.call(farm)
	GameClock.elapsed_days = day
	FarmCommands.state = previous
	FarmCommands.guest = guest
	farm.free()
	return why


func _start() -> Dictionary:
	return FarmCommands.execute(ME, &"cook_start", [DISH, 0])


func _finish(farm: Farm, quality: int, age: int = 5700) -> Dictionary:
	var play: Dictionary = farm._cooking[ME]
	play.started = Time.get_ticks_msec() - age
	return FarmCommands.execute(ME, &"cook_finish", [play.ticket, quality])


func test_payment_and_mastery() -> String:
	return _case(func(farm: Farm) -> String:
		var base: Dictionary = farm.cook_dish(DISH, ME)
		if not base.ok or base.xp != 10:
			return "Plain cooking changed."
		for score: int in [0, 700, 849, 850]:
			var first: Dictionary = _start()
			if not first.ok or not _finish(farm, score).ok or farm.cook_finish(first.ticket, score, ME).ok:
				return "Missing or double payment."
		if farm.dishes_held[ME][DISH] != 5 or farm.skill_xp("cooking", ME) != 51 or farm.harvest_bin.size() != 14:
			return "Wrong great threshold, dish count or XP."
		farm.recipes_known[ME][DISH] = 10
		if Cooking.mastered(farm, ME, DISH):
			return "Level gate missing."
		farm.add_skill_xp(ME, "cooking", farm.xp_for_level(11))
		return "" if Cooking.mastered(farm, ME, DISH) and _start().ok else "Mastery or optional game missing.")


func test_special_once() -> String:
	return _case(func(farm: Farm) -> String:
		for score: int in [699, 700, 850]:
			if _start().style != "special" or farm.cook_cancel(ME) != "" or _start().style != "special" or not _finish(farm, score).ok:
				return "Order changed."
			if farm.dishes_held[ME][DISH] != {699: 1, 700: 3, 850: 4}[score]:
				return "Wrong second serving."
		GameClock.elapsed_days += 17
		if not _start().ok or not _finish(farm, 700).ok or farm.dishes_held[ME][DISH] != 6 or Cooking.cooked_count(farm, ME, DISH) != 4:
			return "Next day blocked or extra quest credit."
		return "", true)


func test_reservations_and_forgeries() -> String:
	return _case(func(farm: Farm) -> String:
		for args: Array in [[DISH, "0"], ["missing", 0], ["berry_broth", 0], ["turnip_soup", 0], [DISH, 8], [3, 0]]:
			if FarmCommands.execute(ME, &"cook_start", args).ok:
				return "Invalid start."
		var old: Dictionary = _start()
		if not old.ok or not _start().ok or farm.cook_finish(old.ticket, 900, ME).ok or farm.cook_dish(DISH, ME).ok:
			return "Replaced ticket or plain bypass."
		if _finish(farm, 850, 0).ok or not _start().ok or _finish(farm, 850, 20000).ok:
			return "Clock bypass."
		for score: Variant in ["850", -1, 1001, true]:
			var start: Dictionary = _start()
			farm._cooking[ME].started -= 5000
			if FarmCommands.execute(ME, &"cook_finish", [start.ticket, score]).ok:
				return "Forged score."
		if not _start().ok:
			return "Restart refused."
		farm._cooking[ME].style = "fake"
		if _finish(farm, 900).ok or not _start().ok or farm.cook_cancel(ME) != "" or farm.harvest_bin.size() != 24:
			return "Bad style or cancellation charged."
		var off: Dictionary = farm.cook_start(DISH, MinigameSettings.Mode.OFF, ME)
		if farm.cook_finish(off.ticket, 850, ME).ok or not _start().ok:
			return "Great score with game off."
		farm.harvest_bin.resize(1)
		var lost: Dictionary = _finish(farm, 900)
		if lost.ok or lost.text == "" or farm.harvest_bin.size() != 1 or _start().ok or not farm.dishes_held.is_empty():
			return "Missing ingredients charged."
		return "")
