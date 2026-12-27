extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const Pens: GDScript = preload("res://tests/test_pets.gd")
const Tamer: GDScript = preload("res://tests/helpers/tamer.gd")
const ME: String = GameState.HOST_PLAYER_ID
const PAL: String = "player_2"


func _case(check: Callable) -> String:
	var pens: RefCounted = Pens.new()
	var farm: Farm = pens._farm()
	var before: float = GameClock.elapsed_days
	farm.walkers_node.farm = farm
	for who: String in [ME, PAL]:
		farm.walkers_node.out[who] = [-22.0, 0.0, 10.0, 0.0, 0.0]
	farm._ensure_animal_state("dome_hen").trust = 1
	var why: String = check.call(farm)
	GameClock.elapsed_days = before
	pens._free(farm)
	return why


func test_shy_and_old_pay_at_each_score() -> String:
	for score: int in [0, 700, 849, 850, 1000]:
		var why: String = _case(func(farm: Farm) -> String:
			farm._ensure_animal_state("dome_hen").trust = 0
			if Tamer.win(farm, "hen") != "Still shy: leave feed 1 more day" or farm.credits != 500 or not farm._taming.is_empty():
				return "Shy hen charged or did not explain."
			farm._ensure_animal_state("dome_hen").trust = 1
			var base: int = Pens.new()._xp("pet_tame_hen")
			if Tamer.win(farm, "hen", score) != "" or farm.owned_pets().get("hen") != "taming" or farm.credits != 498:
				return "A finished try must bring the hen home at the old price."
			if farm.tame_finish(score).ok or farm.skill_xp("taming") != base + (ceili(base * 0.1) if score >= 850 else 0):
				return "Wrong XP or repeated finish at %d." % score
			return "")
		if why != "":
			return why
	return ""


func test_reservation_retry_and_refund() -> String:
	return _case(func(farm: Farm) -> String:
		var start: Dictionary = farm.tame_start("hen", "tame", 0)
		if not start.ok or farm.tame_start("hen", "tame", 0) != start or farm.credits != 498 or farm._pet_day(ME, "tame", "hen") != GameClock.get_day_index():
			return "A repeated start charged twice or lost the day."
		if farm.tame_start("hen", "tame", 0, PAL).get("reason") != "Your friend is with it.":
			return "Second reservation."
		if farm.tame_start("bad", "tame", 0).ok or farm.tame_start("hen", "bad", 0).ok or farm.tame_start("hen", "tame", 4).ok:
			return "Unknown game."
		farm.tame_cancel()
		if farm.credits != 500 or farm._pet_day(ME, "tame", "hen") != -1 or farm.skill_xp("taming") != 0:
			return "Lost the refund."
		if not farm.tame_start("hen", "tame", 0, PAL).ok or farm.tame_step(PAL) != "":
			return "Friend could not take a turn."
		farm.tame_cancel(PAL)
		if farm.tame_start("hen", "tame", 0, PAL).ok or farm.credits != 498:
			return "Refund after the first step."
		return "")


func test_clock_place_and_dawn() -> String:
	return _case(func(farm: Farm) -> String:
		if farm.tame_finish(900).ok or not farm.tame_start("hen", "tame", 0).ok or farm.tame_step() != "" or farm.tame_finish(900).ok:
			return "No start or too fast."
		var turn: Dictionary = farm._taming[ME]
		turn.started -= 12000
		farm.walkers_node.out[ME][0] += 10
		if farm.tame_finish(850).ok:
			return "Too far."
		farm.walkers_node.out[ME][0] -= 10
		farm.walkers_node.out[ME][1] += 10
		turn.started -= 6000
		if farm.tame_finish(850).ok:
			return "Too late."
		turn.started += 6000
		GameClock.elapsed_days += 1
		if not farm.tame_finish(0).ok or farm._pet_day(ME, "tame", "hen") != GameClock.get_day_index() - 1:
			return "Dawn took tomorrow or height mattered."
		return "")


func test_pat_fetch_and_best_day() -> String:
	return _case(func(farm: Farm) -> String:
		farm.grant_pet("hen", "taming")
		farm.set_active_pet("hen")
		if farm.tame_start("hen", "play", 0).ok:
			return "Play before level 15."
		farm.give_skill_xp("taming", farm.xp_for_level(15), ME)
		for style: String in ["play", "pat", "rare", "rare"]:
			GameClock.elapsed_days += 1
			while TamingBar.rare(farm.world_seed, GameClock.get_day_index(), ME, "hen") != (style == "rare"):
				GameClock.elapsed_days += 1
			var day: int = GameClock.get_day_index()
			var activity: String = "play" if style == "play" else "pat"
			var start: Dictionary = farm.tame_start("hen", activity, 0)
			if start.get("style") != style or farm.pet_companion() == "":
				return "Pat bypass or wrong game."
			farm.tame_cancel()
			if farm.tame_start("hen", activity, 0) != start:
				return "Rerolled."
			var before: int = farm.skill_xp("taming")
			var win: bool = style == "rare" and farm._pet_day(ME, "best", "hen") == -1
			farm._taming[ME].started -= TamingBar.duration_ms(style, 0)
			if not farm.tame_finish(900 if win else 750).ok or farm.skill_xp("taming") != before + (44 if win else 40):
				return "Wrong pat XP."
			if farm.tame_start("hen", "play", 0).ok or farm.pet_companion() == "" or farm.credits != 500:
				return "Paid twice."
			if (farm._pet_day(ME, "best", "hen") == day) != win or Pets.saved_problem(farm.player_pets) != "":
				return "Wrong best day."
		return "")


func test_rare_share_and_surprises() -> String:
	var n: int = 0
	for world: int in 80:
		for day: int in 500:
			n += int(TamingBar.rare(world, day, PAL, "hen"))
	print("Rare share ", n, "/40000")
	var seen: Dictionary = {}
	var bag: Dictionary = {}
	for i: int in 8:
		seen[MiningBar.surprise(bag, TamingBar.SURPRISES)] = true
	return "" if absf(n / 40000.0 - 0.05) < 0.005 and seen.size() == 8 else "Rare rate or surprise repeat."


func test_guest_shapes_and_closed_shortcut() -> String:
	for args: Array in [[1, "tame", 1], ["hen", [], 1], ["hen", "tame", "0"]]:
		if FarmCommands.execute(PAL, &"tame_start", args).ok:
			return "Accepted bad start."
	for args: Array in [[true], [850.0], ["850"], ["hen", 850]]:
		if FarmCommands.execute(PAL, &"tame_finish", args).ok:
			return "Accepted bad finish."
	return "" if FarmCommands.problem(&"tame", ["hen"]) != "" else "Old shortcut still open."
