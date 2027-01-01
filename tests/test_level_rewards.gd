extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const Ground: GDScript = preload("res://tests/test_forage.gd")
const STEPS: Dictionary = {
	"run_drain": ["stamina", 1.0, 0.9, 0.85, 0.85, 0.8, 0.75],
	"stamina_refill": ["stamina", 1.0, 1.0, 1.0, 1.2, 1.2, 1.2],
	"climb_drain": ["climbing", 1.0, 0.9, 0.85, 0.8, 0.75, 0.7],
	"lamp_reach": ["spelunking", 1.0, 1.15, 1.22, 1.3, 1.4, 1.5],
	"air_use": ["suit_ops", 1.0, 0.9, 0.85, 0.8, 0.75, 0.75],
	"extra_refills": ["suit_ops", 0, 0, 0, 0, 0, 1],
	"extra_find": ["scavenging", 0, 0.10, 0.12, 0.15, 0.2, 0.25],
}


func test_every_step_and_plateau() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var errors: Array[String] = []
	for id: String in STEPS:
		var row: Array = STEPS[id]
		for level: int in [1, 9, 10, 19, 20, 29, 30, 44, 45, 59, 60, 99]:
			farm.player_skill_xp = {HOST: {row[0]: farm.xp_for_level(level)}}
			var index: int = 1 + int(level >= 10) + int(level >= 20) + int(level >= 30) + int(level >= 45) + int(level >= 60)
			if not is_equal_approx(farm.skill_perk(id, HOST), row[index]):
				errors.append("%s at %d should be %s." % [id, level, row[index]])
	farm.free()
	return "\n".join(errors)


func test_broken_or_missing_rows_leave_rates_alone() -> String:
	var rows: Dictionary = DataManager._records[&"skills"]["perks"]
	var farm: GameStateScript = GameStateScript.new()
	farm.player_skill_xp = {HOST: {"stamina": farm.xp_for_level(99), "scavenging": farm.xp_for_level(99)}}
	var errors: Array[String] = []
	for id: StringName in [&"run_drain", &"extra_find"]:
		var held: Dictionary = rows[id]
		rows.erase(id)
		if farm.skill_perk(id, HOST) != held.base:
			errors.append("Missing " + id)
		for bad: Variant in [null, 5, [null], [{"level": [], "value": 0.5}], [{"level": 10, "value": "bad"}],
				[{"level": 10, "value": 0.5}, {"level": 60, "value": -1}]]:
			rows[id] = held.duplicate()
			rows[id].steps = bad
			if farm.skill_perk(id, HOST) != held.base:
				errors.append("Broken %s paid for %s." % [id, bad])
		for wrong: Dictionary in [{"base": null}, {"base": "1"}, {"base": 1.0 - float(held.base)}, {"base": 2}, {"skill": 5}, {"skill": "juggling"}]:
			rows[id] = held.merged(wrong, true)
			if farm.skill_perk(id, HOST) != held.base:
				errors.append("%s paid with %s." % [id, wrong])
			if ("extra item" in farm.skill_effects_text("scavenging", HOST)) != (id != &"extra_find") \
					or ("Running" in farm.skill_effects_text("stamina", HOST)) != (id != &"run_drain"):
				errors.append("The card promised %s with %s." % [id, wrong])
		rows[id] = held
	# A perk no code reads gives nothing, and the card must not promise it.
	rows[&"wings"] = {"id": "wings", "skill": "bypass", "base": 1, "steps": [{"level": 10, "value": 2}]}
	farm.player_skill_xp[HOST].bypass = farm.xp_for_level(99)
	if farm.skill_perk("wings", HOST) != 1.0 or farm.skill_perk("no_such_perk", HOST) != 1.0 or "Nothing new" in farm.skill_effects_text("bypass", HOST):
		errors.append("An unknown perk paid or showed.")
	var log := ErrorLog.new()
	OS.add_logger(log)
	rows[&"horns"] = rows[&"wings"].merged({"id": "horns"}, true)
	for i: int in 3:
		farm.skill_effects_text("bypass", HOST)
		farm.skill_up_text("bypass", 10)
	OS.remove_logger(log)
	if log.told.size() != 1 or not "horns" in log.told[0]:
		errors.append("An unknown perk was told %d times." % log.told.size())
	rows.erase(&"horns")
	rows.erase(&"wings")
	farm.free()
	return "\n".join(errors)


## One broken perk takes only its own words away: the skill's other perk is still promised.
func test_one_broken_perk_is_not_promised() -> String:
	var rows: Dictionary = DataManager._records[&"skills"]["perks"]
	var farm: GameStateScript = GameStateScript.new()
	farm._previous_level = 1
	var errors: Array[String] = []
	for case: Array in [
			[&"run_drain", "stamina", "Level 10: Running tires you 10 % slower.", "Level 30: Stamina returns 20 % faster."],
			[&"air_use", "suit_ops", "Level 10: Your suit uses 10 % less air.", "Level 60: 1 extra air refill per visit."]]:
		var held: Dictionary = rows[case[0]]
		for broken: bool in [false, true]:
			for wrong: Dictionary in [{"steps": null}, {"base": "1"}] if broken else [{}]:
				rows[case[0]] = held.merged(wrong, true)
				for level: int in [1, 9]:
					farm.player_skill_xp = {HOST: {case[1]: farm.xp_for_level(level)}}
					# The card shows both; the second line hides itself when they are the same.
					for said: String in [farm.skill_effects_text(case[1], HOST), farm.skill_milestone_text(case[1], HOST)]:
						if said != case[3 if broken else 2]:
							errors.append("%s at %d with %s: %s" % [case[1], level, wrong, said])
				if ("%" in farm.skill_up_text(case[1], 10)) == broken:
					errors.append("%s announced %s." % [case[1], farm.skill_up_text(case[1], 10)])
		rows[case[0]] = held
	farm.free()
	return "\n".join(errors)


## The code knows each perk's skill, so a row that names another skill, none, or is gone is not promised.
func test_a_perk_with_a_wrong_skill_is_not_promised() -> String:
	var rows: Dictionary = DataManager._records[&"skills"]["perks"]
	var held: Dictionary = rows[&"extra_find"]
	var skill_less: Dictionary = held.duplicate()
	skill_less.erase("skill")
	var farm: GameStateScript = GameStateScript.new()
	farm._previous_level = 1
	var first: int = int(held.steps[0].level)
	var errors: Array[String] = []
	for case: Array in [["whole", held], ["another skill", held.merged({"skill": "stamina"}, true)], ["no skill", skill_less], ["erased", {}]]:
		if case[1].is_empty():
			rows.erase(&"extra_find")
		else:
			rows[&"extra_find"] = case[1]
		var whole: bool = case[0] == "whole"
		farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(first), "stamina": farm.xp_for_level(first)}}
		var perk_words: Array = farm._milestones("scavenging").filter(func(row: Dictionary) -> bool: return row.level in [10, 20, 30, 45, 60])
		if perk_words.is_empty() == whole:
			errors.append("%s: %s" % [case[0], perk_words])
		if farm.skill_up_text("scavenging", first).contains("one extra item") != whole:
			errors.append("%s announced %s" % [case[0], farm.skill_up_text("scavenging", first)])
		if (farm.skill_perk("extra_find", HOST) > 0.0) != whole:
			errors.append("%s gives %s." % [case[0], farm.skill_perk("extra_find", HOST)])
		if farm._perk_levels("stamina", 10) != [10]:
			errors.append("%s changed stamina: %s" % [case[0], farm._perk_levels("stamina", 10)])
	rows[&"extra_find"] = held
	farm.free()
	return "\n".join(errors)


func test_table_and_code_name_the_same_perks() -> String:
	var listed: Array = DataManager.get_records(&"skills", "perks").map(func(row: Dictionary) -> String: return row.id)
	var known: Array = GameState.PERK_BASES.keys()
	listed.sort()
	known.sort()
	if listed != known:
		return "The table has %s, the code reads %s." % [listed, known]
	for row: Dictionary in DataManager.get_records(&"skills", "perks"):
		if GameState._perk_row(row.id) != row:
			return "%s has a bad base or skill." % row.id
	return ""


func test_broken_milestones_keep_the_good_ones() -> String:
	var skills: Dictionary = DataManager._records[&"skills"]["skills"]
	var held: Dictionary = skills[&"stamina"]
	var farm: GameStateScript = GameStateScript.new()
	var errors: Array[String] = []
	var good: Dictionary = {"level": 10, "text": "Ten."}
	for rows: Variant in [null, 5, "ten", [], [null, 7, {}, {"level": "10", "text": "Bad."}, {"level": 10}, {"level": 10, "text": 3}]]:
		for keep: bool in [false, true]:
			if keep and not rows is Array:
				continue
			skills[&"stamina"] = held.duplicate()
			skills[&"stamina"].milestones = rows + [good] if keep else rows
			var words: Array[String] = []
			for level: int in [1, 60]:
				farm.player_skill_xp = {HOST: {"stamina": farm.xp_for_level(level)}}
				words.append(farm.skill_milestone_text("stamina", HOST))
				words.append(farm.skill_effects_text("stamina", HOST))
			farm._previous_level = 8
			words.append(farm.skill_up_text("stamina", 11))
			farm._previous_level = 0
			var expected: Array[String] = ["", "No effect yet", "", "No effect yet", "SKILL UP: Stamina 11."]
			if keep:
				# Level 60 has no row here, so only the preview and the last milestone speak.
				expected = ["Level 10: Ten.", "Level 10: Ten.", "Level 10: Ten. (reached)", "No effect yet", "SKILL UP: Stamina 11. Ten."]
			if words != expected:
				errors.append("%s gave %s." % [rows, words])
	# Rows out of order: the next one is the lowest above the level, the last one the highest.
	skills[&"stamina"] = held.duplicate()
	skills[&"stamina"].milestones = [{"level": 60, "text": "Sixty."}, null, {"level": 30, "text": "Thirty."}, good]
	for step: Array in [[1, "Level 10: Ten."], [10, "Level 30: Thirty."], [30, "Level 60: Sixty."], [60, "Level 60: Sixty. (reached)"]]:
		farm.player_skill_xp = {HOST: {"stamina": farm.xp_for_level(step[0])}}
		if farm.skill_milestone_text("stamina", HOST) != step[1]:
			errors.append("Out of order at %d: %s" % [step[0], farm.skill_milestone_text("stamina", HOST)])
	farm._previous_level = 1
	if not farm.skill_up_text("stamina", 60).begins_with("SKILL UP: Stamina 60. Sixty."):
		errors.append("Out of order jump: " + farm.skill_up_text("stamina", 60))
	skills[&"stamina"] = held
	farm.free()
	return "\n".join(errors)


func _visit(body: Callable, area_id: String = OlympusCrawl.ID) -> String:
	var xp: Dictionary = GameState.player_skill_xp
	var paths: Dictionary = GameState.skill_picks
	var meals: Dictionary = MealBuffs._active
	var areas: Dictionary = GameState.walk_areas
	var old_area: String = WalkAreaScene.area_id
	var old_cell: Vector2i = WalkAreaScene.arrive_cell
	GameState.player_skill_xp = {GameState.local_player_id: {}}
	GameState.skill_picks = {}
	GameState.walk_areas = {}
	MealBuffs._active = {}
	WalkAreaScene.area_id = area_id
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	var result: Variant = body.call(scene, GameState.local_player_id)
	scene.free()
	WalkAreaScene.area_id = old_area
	WalkAreaScene.arrive_cell = old_cell
	GameState.walk_areas = areas
	GameState.player_skill_xp = xp
	GameState.skill_picks = paths
	MealBuffs._active = meals
	return result if result is String else "The visit ended early."


## Measure a whole bar to within one tick, including recovery from exhaustion.
func _seconds(bar: Stamina, run: bool, climb: bool) -> float:
	bar.value = Stamina.MAX if run or climb else 0.0
	bar.exhausted = not (run or climb)
	for ticks: int in range(1, 1201):
		bar.tick(0.01, run, climb)
		if bar.value == (0.0 if run or climb else Stamina.MAX):
			return ticks * 0.01
	return -1.0


func test_running_climbing_and_rest_with_a_meal_and_stride() -> String:
	return _visit(func(scene: WalkAreaScene, who: String) -> String:
		var bar: Stamina = scene.walker.stamina
		var mine: Dictionary = GameState.player_skill_xp[who]
		mine.stamina = GameState.xp_for_level(9)
		if GameState.take_skill_step("stride", who) != "":
			return "No On Foot step."
		MealBuffs.apply(who, MealBuffs.STAMINA, 0.1, 100)
		bar.drain_mult = MealBuffs.factor(MealBuffs.STAMINA, who)
		for pair: Array in [[1, 1], [10, 1], [1, 10], [10, 10], [20, 20], [30, 30], [45, 45], [60, 60]]:
			mine.stamina = GameState.xp_for_level(pair[0])
			mine.climbing = GameState.xp_for_level(pair[1])
			scene._apply_perks()
			var run: float = STEPS.run_drain[[1, 10, 20, 30, 45, 60].find(pair[0]) + 1]
			var climb: float = STEPS.climb_drain[[1, 10, 20, 30, 45, 60].find(pair[1]) + 1]
			var rest: float = 1.2 if pair[0] >= 30 else 1.0
			if absf(_seconds(bar, true, false) - 100.0 / (20 * run * 0.9)) > 0.011:
				return "Running time at %s used the wrong drain." % [pair]
			if absf(_seconds(bar, true, true) - 100.0 / (30 * climb * 0.9)) > 0.011:
				return "Climbing time at %s used the wrong drain." % [pair]
			if absf(_seconds(bar, false, false) - 100.0 / (15 * rest)) > 0.011 or bar.exhausted:
				return "Rest time at %s used the wrong refill." % [pair]
		var farm: GameStateScript = GameStateScript.new()
		farm.skill_picks = GameState.skill_picks.duplicate(true)
		farm.add_walk_distance(95.0, who)
		var gained: int = farm.skill_xp("stamina", who)
		farm.free()
		return "" if gained == 1 else "Stride lost its walking XP.")


func test_air_and_refill_counter() -> String:
	return _visit(func(scene: WalkAreaScene, who: String) -> String:
		MealBuffs.apply(who, MealBuffs.SUIT_AIR, 0.1, 100)
		for limit: float in [WalkAreaState.AIR_LIMIT_S, OlympusCrawl.AIR_LIMIT_S]:
			# Give the mine a station for this test. Only Olympus has them today.
			var cave: WalkArea = OlympusCrawl.build()
			if limit == WalkAreaState.AIR_LIMIT_S:
				cave = MineCrawl.build()
				cave.hazards.air = true
				cave.refills.append({"id": "tank", "cell": cave.spawn_cell})
			scene.area = cave
			scene.walker.global_position = cave.cell_to_world(cave.spawn_cell)
			for level: int in [1, 10, 30, 44, 45, 59, 60]:
				scene.state = WalkAreaState.new(cave)
				GameState.player_skill_xp[who].suit_ops = GameState.xp_for_level(level)
				scene._apply_perks()
				for second: int in 10:
					scene.tick_hazards(1.0)
				var rate: float = 1.0 if level < 10 else (0.9 if level < 30 else 0.8 if level < 45 else 0.75)
				if not is_equal_approx(scene.state.air_left_s(), limit - 9.0 * rate):
					return "Air used at %d with a %s s tank." % [level, limit]
				var uses: int = 4 if level >= 60 else 3
				for left: int in range(uses, 0, -1):
					if not scene.readout_text().contains("REFILLS %d" % left) or scene.state.refills_left() != left:
						return "Refill counter at %d should show %d." % [level, left]
					if scene.state.use_refill() != "" or scene.state.air_left_s() != limit:
						return "An available refill failed."
				scene.state.tick_air(1.0)
				if scene.state.use_refill() != "Empty" or scene.state.air_used_s <= 0 or not "REFILLS 0" in scene.readout_text():
					return "Empty station disagrees with the counter."
		return "")


func test_level_during_a_visit_and_lamps_out() -> String:
	return _visit(func(scene: WalkAreaScene, who: String) -> String:
		var inside: Vector2i = OlympusCrawl.DARK_CHAMBER.position + Vector2i.ONE
		scene.walker.global_position = scene.area.cell_to_world(inside)
		scene.track_cell()
		scene.state.tick_air(12.0)
		scene.state.refills_used = 3
		scene.stamina.tick(1.0, true)
		GameState.give_skill_xp("spelunking", GameState.xp_for_level(60), "friend")
		if scene._torch.omni_range != 5.0:
			return "A friend's lamp reached this player."
		for skill: String in ["suit_ops", "spelunking", "stamina", "climbing"]:
			GameState.give_skill_xp(skill, GameState.xp_for_level(60), who)
		if scene.state.air_used_s != 12.0 or scene.stamina.value != 80.0 or not "REFILLS 1" in scene._readout.text:
			return "A level reset the visit or missed the last refill."
		if scene._torch.omni_range != 7.5 or scene.state.light_reach_at(inside) != 7.5:
			return "The dark chamber did not brighten at once."
		scene.refresh()
		if scene.state.air_used_s != 12.0 or scene.state.refills_used != 3:
			return "A refresh gave back the air."
		scene.state.tick_air(10)
		scene.stamina.tick(1, true)
		scene.stamina.tick(1, false, true)
		scene.stamina.tick(1, false)
		if scene.state.air_used_s != 19.5 or scene.stamina.value != 62 or scene.state.refills_left() != 1:
			return "A refresh lost the new rates."
		scene._lamps_out = true
		scene._update_torch()
		if scene._torch.omni_range != WalkAreaState.DARK_TORCH_M:
			return "The lamps-out moment was brighter."
		scene.walker.global_position = scene.area.cell_to_world(scene.area.spawn_cell)
		scene.track_cell()
		return "" if scene._torch.omni_range == WalkAreaState.LIT_TORCH_M else "A lit cell changed.")


func test_fourth_refill_after_a_level_in_the_visit() -> String:
	return _visit(func(scene: WalkAreaScene, who: String) -> String:
		var tank: Dictionary = scene.area.refills[0]
		scene.walker.global_position = scene.area.cell_to_world(tank.cell)
		GameState.player_skill_xp[who].suit_ops = GameState.xp_for_level(59)
		scene._apply_perks()
		for i: int in 3:
			scene._on_refill(tank.id)
		scene.state.tick_air(20.0)
		var used: float = scene.state.air_used_s
		scene._on_refill(tank.id)
		if used <= 0.0 or scene.state.air_used_s != used:
			return "A fourth refill came before level 60."
		GameState.give_skill_xp("suit_ops", GameState.xp_for_level(60) - GameState.xp_for_level(59), who)
		if scene.state.air_used_s != used or scene.state.refills_left() != 1:
			return "The level changed the air used, or gave no refill."
		scene._on_refill(tank.id)
		if scene.state.air_used_s != 0.0 or scene.state.refills_left() != 0:
			return "The fourth refill did not fill the tank."
		scene.state.tick_air(20.0)
		scene._on_refill(tank.id)
		return "" if scene.state.air_used_s > 0.0 else "A fifth refill came.")


func test_lamp_in_rooms_with_breakers() -> String:
	return _visit(func(scene: WalkAreaScene, who: String) -> String:
		GameState.give_skill_xp("spelunking", GameState.xp_for_level(60), who)
		var cells: Dictionary[String, Vector2i] = {}
		for room: Dictionary in scene.area.rooms:
			cells[room.id] = room.rect.position + Vector2i.ONE
		var far: float = WalkAreaState.DARK_TORCH_M * 1.5
		for step: Array in [["hab", "", far], ["lab", "", far], ["hab", "hab", WalkAreaState.LIT_TORCH_M], ["lab", "", far]]:
			if step[1] != "":
				scene.state.breakers.append(step[1])
			scene.walker.global_position = scene.area.cell_to_world(cells[step[0]])
			scene.track_cell()
			scene._update_torch()
			if scene._torch.omni_range != step[2]:
				return "The lamp reached %s m in %s." % [scene._torch.omni_range, step]
		return "", ColonyRuin.ID)


func test_early_dew_keeps_its_draw_over_midnight() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(60)}}
		var won: int = 0
		var turned: int = 0
		for day: int in range(3, 30):
			for i: int in 3:
				var id: String = "dew_%d" % i
				var counts: Array[int] = []
				# Before midnight, then after it: the same pearl on two farm days.
				for when: float in [GameClock.elapsed_at_hour(day, 4.5), float(day)]:
					GameClock.elapsed_days = when
					farm.forage_taken = {}
					farm.walk_collectibles.clear()
					Ground.new()._stand(farm, ZoneDepth.find_in(Forage.current(farm.world_seed), id).at)
					var answer: String = farm.take_forage(id, GameClock.get_day_index(), HOST)
					counts.append(farm.walk_collectibles.get("hydro_greens", 0))
					if counts[-1] != (2 if answer == GameState.SHARP_EYES else 1):
						return "%s on day %d gave %d and said '%s'." % [id, day, counts[-1], answer]
				if counts[0] != counts[1]:
					return "%s changed at midnight after day %d: %s." % [id, day, counts]
				won += int(counts[0] == 2)
				turned += int(farm._sharp_eyes(id, day, HOST) != farm._sharp_eyes(id, day + 1, HOST))
		return "" if won > 0 and turned > 0 else "No draw here could have shown a change.")


func test_extra_find_rates_repeat_across_loads() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var other: GameStateScript = GameStateScript.new()
	farm.set_world_seed(384)
	other.set_world_seed(384)
	var errors: Array[String] = []
	for level: int in [10, 20, 30, 60]:
		farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(level)}}
		other.player_skill_xp = farm.player_skill_xp.duplicate(true)
		var count: int = 0
		for i: int in 5000:
			var id: String = "stone_%d" % (i % 4)
			var day: int = 1 + floori(i / 4.0)
			var won: bool = farm._sharp_eyes(id, day, HOST)
			if won != other._sharp_eyes(id, day, HOST):
				errors.append("The same draw changed.")
				break
			count += int(won)
		var rate: float = count / 5000.0
		print("Scavenging ", level, " extra finds ", count, " / 5000")
		if absf(rate - farm.skill_perk("extra_find", HOST)) > 0.02:
			errors.append("Level %d gave %d extras." % [level, count])
	farm.free()
	other.free()
	return "\n".join(errors)


func test_finished_find_lucky_and_last_space() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _today: Array[Dictionary]) -> String:
		farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(60)}}
		for lucky: bool in [false, true]:
			var day: int = 1
			while day < 5000 and (not farm._sharp_eyes("stone_0", day, HOST) or ForageBar.choose(384, day, "stone_0", 60, true) != ("lucky" if lucky else "brush")):
				day += 1
			if day == 5000:
				return "No matching stone."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			var find: Dictionary = ZoneDepth.find_in(Forage.current(farm.world_seed), "stone_0")
			Ground.new()._stand(farm, find.at)
			for space: int in [1, 3]:
				farm.forage_taken = {}
				farm.stone = StonePieces.MAX_STONE - space
				var start: Dictionary = farm.forage_start(find.id, day, MinigameSettings.Mode.OFF, true, HOST)
				if not start.ok:
					return "No start: %s" % [start]
				var result: Dictionary = farm.forage_finish(start.ticket, MiningBar.OFF_SCORE, HOST)
				var expected: int = mini(space, 2)
				if result.get("count") != expected or farm.stone != StonePieces.MAX_STONE - space + expected:
					return "Lucky %s with %d places gave %s." % [lucky, space, result]
				if farm.forage_finish(start.ticket, MiningBar.OFF_SCORE, HOST).ok:
					return "A second finish paid again."
			if not lucky:
				farm.forage_taken = {}
				farm.stone = StonePieces.MAX_STONE - 1
				if farm.take_forage(find.id, day, HOST) != "" or farm.stone != StonePieces.MAX_STONE:
					return "The quick pick lost the last space."
		return "")


func test_guest_uses_own_scavenging() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day: int = GameClock.get_day_index()
		# Pick a winning slot before varying the two levels independently.
		farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(60)}, who: {"scavenging": farm.xp_for_level(60)}}
		var target: Dictionary = {}
		for find: Dictionary in Forage.current(farm.world_seed).finds:
			if find.kind not in ["stone", "pebble", "packet", "ore", "tin"] or ForageBar.lucky(farm.world_seed, day, find.id):
				continue
			if farm._sharp_eyes(find.id, day, who):
				target = find
				break
		if target.is_empty():
			return "No bonus slot for the guest."
		_walk(who, target.at)
		_walk(HOST, Vector2.ZERO)
		var good: String = Forage.good(target.kind)
		for level: int in [60, 1]:
			farm.forage_taken = {}
			farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(61 - level)}, who: {"scavenging": farm.xp_for_level(level)}}
			for link: Dictionary in _host_end._links.values():
				link.tokens = float(SessionScript.BURST)
			var before: int = TradeRules.stock(farm, good)
			var reply: Variant = _ask(guest, &"take_forage", [target.id, day])
			var expected: String = "Sharp eyes: one extra." if level == 60 else ""
			if reply != expected or TradeRules.stock(farm, good) != before + (2 if level == 60 else 1):
				return "Guest at %d got '%s' and %d items." % [level, reply, TradeRules.stock(farm, good) - before]
			if _ask(guest, &"take_forage", [target.id, day]) != "Someone already picked it up.":
				return "The guest got to ask twice."
		return "")


## Finds the guest can take with one press, the ones with an extra last.
func _guest_finds(farm: GameStateScript, who: String) -> Array[Dictionary]:
	var plain: Array[Dictionary] = []
	var sharp: Array[Dictionary] = []
	var day: int = GameClock.get_day_index()
	for find: Dictionary in Forage.current(farm.world_seed).finds:
		if find.kind in ["stone", "pebble", "packet", "ore", "tin"] and not ForageBar.lucky(farm.world_seed, day, find.id):
			(sharp if farm._sharp_eyes(find.id, day, who) else plain).append(find)
	return plain + sharp


func test_guest_finishes_a_find_with_own_scavenging() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.player_skill_xp = {who: {"scavenging": farm.xp_for_level(60)}}
		var day: int = GameClock.get_day_index()
		var games: Array[Dictionary] = _guest_finds(farm, who).filter(func(at: Dictionary) -> bool:
			return farm._sharp_eyes(at.id, day, who) and ForageBar.choose(farm.world_seed, day, at.id, 60, true) == "brush")
		if games.is_empty():
			return "No bonus slot for the guest."
		var find: Dictionary = games[0]
		var low: int = ForageBar.LEVELS.brush
		_walk(who, find.at)
		_walk(HOST, Vector2.ZERO)
		var good: String = Forage.good(find.kind)
		for level: int in [60, low]:
			farm.forage_taken = {}
			farm.player_skill_xp = {HOST: {"scavenging": farm.xp_for_level(60 + low - level)}, who: {"scavenging": farm.xp_for_level(level)}}
			for link: Dictionary in _host_end._links.values():
				link.tokens = float(SessionScript.BURST)
			var before: int = TradeRules.stock(farm, good)
			var start: Variant = _ask(guest, &"forage_start", [find.id, day, MinigameSettings.Mode.OFF, true])
			if not start is Dictionary or not start.get("ok", false):
				return "The guest could not start: %s" % [start]
			var count: int = 2 if level == 60 else 1
			var result: Variant = _ask(guest, &"forage_finish", [start.ticket, MiningBar.OFF_SCORE])
			if not result is Dictionary or result.get("count") != count or TradeRules.stock(farm, good) != before + count:
				return "Guest at %d got %s." % [level, result]
		return "")


func test_an_extra_find_moves_the_quest_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.lab_xp = farm.xp_for_level(3)
		farm.player_skill_xp = {who: {"scavenging": farm.xp_for_level(60)}}
		var ask: Dictionary = DataManager.get_record(&"quests", "daily_bram_pockets", "quests")
		QuestEngine._update_dailies(farm, [ask], [HOST], true)
		if QuestEngine.daily_ask(farm, HOST) != ask:
			return "Bram did not ask."
		var finds: Array[Dictionary] = _guest_finds(farm, who).slice(-3)
		_walk(HOST, Vector2.ZERO)
		for i: int in 3:
			_walk(who, finds[i].at)
			var reply: Variant = _ask(guest, &"take_forage", [finds[i].id, GameClock.get_day_index()])
			if reply != GameState.SHARP_EYES:
				return "Find %d said '%s'." % [i + 1, reply]
			if QuestEngine.daily_done(farm, HOST) != (i == 2):
				return "The quest was wrong after %d finds." % (i + 1)
		return "")


func test_milestone_cards_and_toasts() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var errors: Array[String] = []
	for id: String in STEPS:
		var skill: String = STEPS[id][0]
		var rows: Array = DataManager.get_record(&"skills", skill, "skills").milestones
		farm.player_skill_xp = {HOST: {}}
		if farm.skill_effects_text(skill, HOST) != "Level 10: " + rows[0].text:
			errors.append("No preview for " + skill)
		for i: int in 4:
			var level: int = rows[i].level
			farm.player_skill_xp[HOST][skill] = farm.xp_for_level(level)
			var value: float = farm.skill_perk(id, HOST)
			if value == STEPS[id][i + 1]:
				continue
			var number: int = int(value) if id == "extra_refills" else roundi(absf(value - STEPS[id][1]) * 100)
			if not str(number) in rows[i].text or not rows[i].text in farm.skill_effects_text(skill, HOST):
				errors.append("Wrong words for %s at %d." % [id, level])
	var messages: Array[String] = []
	farm.skill_leveled.connect(func(_who: String, skill: String, level: int) -> void:
		messages.append(farm.skill_up_text(skill, level)))
	farm.player_skill_xp = {HOST: {}}
	for level: int in [9, 10, 11]:
		farm.give_skill_xp("stamina", farm.xp_for_level(level) - farm.skill_xp("stamina", HOST), HOST)
	farm.player_skill_xp[HOST].stamina = farm.xp_for_level(8)
	var old: Dictionary = FarmSync._levels(farm)
	farm.give_skill_xp("stamina", farm.xp_for_level(31) - farm.xp_for_level(8), HOST)
	FarmSync._show_news(farm, {}, old)
	var jump: String = "SKILL UP: Stamina 31. Stamina returns 20 % faster. 1 more reward in Skills."
	if messages != ["SKILL UP: Stamina 9.", "SKILL UP: Stamina 10. Running tires you 10 % slower.", "SKILL UP: Stamina 11.", jump, jump]:
		errors.append("Wrong host or guest toast: %s" % [messages])
	if farm.skill_up_text("bypass", 10) != "SKILL UP: Bypass 10. Stray cases allow 15 % more presses.":
		errors.append("Bypass lost its first reward.")
	if farm.skill_up_text("bypass", 11) != "SKILL UP: Bypass 11.":
		errors.append("A quiet level added words.")
	# From, to, words. A better rate takes the place of the one before it.
	for row: Array in [
			["stamina", 1, 60, "SKILL UP: Stamina 60. Running tires you 25 % slower. 1 more reward in Skills."],
			["stamina", 1, 99, "SKILL UP: Stamina 99. Your certificates can carry the title Stamina 99. 2 more rewards in Skills."],
			["stamina", 30, 60, "SKILL UP: Stamina 60. Running tires you 25 % slower."],
			["suit_ops", 9, 61, "SKILL UP: Suit Ops 61. 1 extra air refill per visit. 1 more reward in Skills."],
			["scavenging", 1, 60, "SKILL UP: Scavenging 60. 25 % chance of one extra item."]]:
		farm._previous_level = row[1]
		farm.player_skill_xp[HOST][row[0]] = farm.xp_for_level(row[2])
		var said: String = farm.skill_up_text(row[0], row[2])
		if said != row[3]:
			errors.append("%s from %d said: %s" % [row[0], row[1], said])
	# The Skills page does not list what other skills gave, so the line must not send anyone there.
	for level: int in [30, 60]:
		farm._previous_level = 9
		var told: String = farm.skill_up_text("cooking", level)
		var top: String = DataManager.get_record(&"skills", "cooking", "skills").milestones.filter(
			func(at: Dictionary) -> bool: return at.level == level)[0].text
		if told != "SKILL UP: Cooking %d. %s %s" % [level, top, "1 more reward." if level == 30 else "2 more rewards."]:
			errors.append("Cooking said: " + told)
	farm._previous_level = 0
	farm.player_skill_xp[HOST].stamina = farm.xp_for_level(99)
	if farm.skill_effects_text("stamina", HOST) != "Stamina returns 20 % faster. Running tires you 25 % slower.":
		errors.append("The top card lost a benefit or kept the old rate.")
	farm.free()
	return "\n".join(errors)


func test_guest_pickup_notes() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			return GameState.SHARP_EYES if action == &"take_forage" else {"ok": true, "count": 2}
		var why: String = ""
		for kind: String in ["tap", "finish", "lucky", "missed"]:
			var page := ForageUI.new()
			(Engine.get_main_loop() as SceneTree).root.add_child(page)
			page.set_process(false)
			page.start({"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}, 7, true)
			if kind == "tap":
				page._quick()
			else:
				page._odd = kind in ["lucky", "missed"]
				page._finish(600 if kind == "missed" else 850)
			if not page.paid or page.words.contains("Sharp eyes: one extra.") != (kind != "lucky"):
				why = "Guest %s got '%s'." % [kind, page.words]
			page.close()
		FarmCommands.remote = remote
		return why)


func test_plain_pickup_says_the_extra() -> String:
	return await preload("res://tests/test_planboard_kestrel_ui.gd").new()._with_state(func() -> String:
		var remote: Callable = FarmCommands.remote
		var answer: Array[String] = [""]
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return answer[0]
		var view := ForageView.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		var why: String = ""
		var stone: String = TradeRules.good_name(Forage.good("stone"))
		for row: Array in [[GameState.SHARP_EYES, "Picked up 2 %s. Sharp eyes: one extra." % stone],
				["", "Picked up %s." % stone], ["Walk a little closer.", "Walk a little closer."]]:
			answer[0] = row[0]
			var said: String = await view.pick_up({"forage": {"id": "stone_0", "kind": "stone", "at": Vector2.ZERO}, "day": 7, "style": "pick"})
			# A first find or a surprise may follow.
			if not said.begins_with(row[1]) or said.count("Sharp eyes") != int(row[0] == GameState.SHARP_EYES):
				why += "'%s' showed as '%s'. " % [row[0], said]
		view.free()
		FarmCommands.remote = remote
		return why)


## The newest message as the player sees it on the phone's message page, or what is wrong with it.
static func newest_message_problem(hud: FieldPhoneHUD, line: String) -> String:
	if hud.put_away or hud._comms_list.get_child_count() == 0:
		return "No message is listed."
	var row: Control = hud._comms_list.get_child(0)
	var labels: Array[Node] = row.find_children("*", "Label", true, false)
	var body: Label = labels[-1]
	if PlayerText.glue(labels[0].text + ": " + body.text) != PlayerText.glue(line):
		return "It says '%s: %s'." % [labels[0].text, body.text]
	if not body.is_visible_in_tree() or body.clip_text or body.max_lines_visible != -1 or body.get_visible_line_count() != body.get_line_count():
		return "Not every line shows."
	var seen: Rect2 = hud._page_scroll.get_global_rect().grow(1.0)
	if not seen.encloses(row.get_global_rect()):
		return "%s is outside the page %s." % [row.get_global_rect(), seen]
	return ""


func test_large_text_with_the_phone_open() -> String:
	var sizing := preload("res://tests/test_text_size.gd").new()
	return await sizing._on_a_farm(1.25, func(holder: Node) -> String:
		var who: String = GameState.local_player_id
		GameState.player_skill_xp[who] = {"stamina": GameState.xp_for_level(60), "suit_ops": GameState.xp_for_level(60)}
		var hud: FieldPhoneHUD = sizing.HudScene.instantiate()
		holder.add_child(hud)
		hud.set_page(FieldPhoneHUD.Page.COMMS, false)
		var line: String = GameState.skill_up_text("scavenging", 60)
		hud.push_log(line)
		var menu := SkillsUI.new()
		holder.add_child(menu)
		menu.open()
		menu._lay_out(GameState.skill_ids().size() + 1)
		await sizing._frames(8)
		var problems: Array[String] = [sizing._outside(menu) + sizing._outside(hud)]
		var misfit: String = newest_message_problem(hud, line)
		if misfit != "":
			problems.append("The level-up line did not fit the open phone: " + misfit)
		# The longest jumps short of level 99.
		for row: Array in [["stamina", 60], ["stamina", 59], ["suit_ops", 60], ["earthworks", 60]]:
			hud._log_lines.clear()
			GameState._previous_level = 1
			line = GameState.skill_up_text(row[0], row[1])
			GameState._previous_level = 0
			hud.push_log(line)
			await sizing._frames(4)
			misfit = newest_message_problem(hud, line)
			if not line.contains(" more reward") or misfit != "":
				problems.append("%s: %s" % [line, misfit])
		for id: String in ["stamina", "suit_ops", "scavenging"]:
			var card: PanelContainer = menu._cards[id]
			var effects: Label = card.get_child(0).get_child(1)
			if card.size.y > menu._scroll.size.y or effects.text.strip_edges() != GameState.skill_effects_text(id, who):
				problems.append("The %s card did not fit or showed the wrong rewards." % id)
			if id == "scavenging" and card.get_child(0).get_child(4).visible:
				problems.append("The card repeated its level 10 preview.")
		menu.close()
		return "\n".join(problems.filter(func(problem: String) -> bool: return problem != "")))


## Put away, the watch names SKILL UP and says the whole sentence, whatever colons it has.
func test_level_lines_on_the_watch() -> String:
	return await preload("res://tests/test_phone_watch.gd").new()._with_watch(func(hud: FieldPhoneHUD) -> String:
		if not hud.put_away:
			return "The phone is out."
		var errors: Array[String] = []
		for row: Array in [
				["earthworks", 1, 60, "Earthworks 60. Wring the Blocks: green band 75 % wider. 3 more rewards."],
				["earthworks", 9, 10, "Earthworks 10. Wring the Blocks: green band 25 % wider."],
				["stamina", 8, 31, "Stamina 31. Stamina returns 20 % faster. 1 more reward in Skills."],
				["stamina", 9, 10, "Stamina 10. Running tires you 10 % slower."],
				["stamina", 10, 11, "Stamina 11."]]:
			hud.strip.clear()
			GameState._previous_level = row[1]
			var line: String = GameState.skill_up_text(row[0], row[2])
			GameState._previous_level = 0
			hud.push_log(line)
			await (Engine.get_main_loop() as SceneTree).process_frame
			var sender: Label = hud.strip.sender
			var body: Label = hud.strip.body
			if not body.visible or sender.text != "SKILL UP" or body.text != PlayerText.glue(row[3]) or body.get_line_count() > body.max_lines_visible \
					or body.position.y + body.size.y * body.scale.y > hud.strip.face.size.y - 6.0:
				errors.append("%s | %s (%d lines)" % [sender.text, body.text, body.get_line_count()])
		# Other news keeps the watch's two lines.
		hud.strip.clear()
		hud.push_log("SYS: " + "The link is slow. ".repeat(12))
		await (Engine.get_main_loop() as SceneTree).process_frame
		if hud.strip.body.max_lines_visible != 2 or hud.strip.face.size.y != hud.strip.key.position.y + 25 + hud.strip.EXTRA:
			errors.append("Other news grew the watch.")
		return "\n".join(errors))


## Engine errors told while it listens.
class ErrorLog extends Logger:
	var told: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		told.append(rationale if rationale != "" else code)
