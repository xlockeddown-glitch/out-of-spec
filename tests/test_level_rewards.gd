extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const Ground: GDScript = preload("res://tests/test_forage.gd")
const STEPS: Dictionary = {
	"run_drain": ["stamina", 1.0, 0.9, 0.9, 0.75],
	"stamina_refill": ["stamina", 1.0, 1.0, 1.2, 1.2],
	"climb_drain": ["climbing", 1.0, 0.9, 0.8, 0.7],
	"lamp_reach": ["spelunking", 1.0, 1.15, 1.3, 1.5],
	"air_use": ["suit_ops", 1.0, 0.9, 0.8, 0.8],
	"extra_refills": ["suit_ops", 0, 0, 0, 1],
	"extra_find": ["scavenging", 0, 0.10, 0.15, 0.25],
}


func test_every_step_and_plateau() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var errors: Array[String] = []
	for id: String in STEPS:
		var row: Array = STEPS[id]
		for level: int in [1, 9, 10, 29, 30, 59, 60, 99]:
			farm.player_skill_xp = {HOST: {row[0]: farm.xp_for_level(level)}}
			var index: int = 1 + int(level >= 10) + int(level >= 30) + int(level >= 60)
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
		rows[id] = held
	farm.free()
	return "\n".join(errors)


func _visit(body: Callable) -> String:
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
	WalkAreaScene.area_id = OlympusCrawl.ID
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
		for pair: Array in [[1, 1], [10, 1], [1, 10], [10, 10], [30, 30], [60, 60]]:
			mine.stamina = GameState.xp_for_level(pair[0])
			mine.climbing = GameState.xp_for_level(pair[1])
			scene._apply_perks()
			var run: float = STEPS.run_drain[[1, 10, 30, 60].find(pair[0]) + 1]
			var climb: float = STEPS.climb_drain[[1, 10, 30, 60].find(pair[1]) + 1]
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
			for level: int in [1, 10, 30, 59, 60]:
				scene.state = WalkAreaState.new(cave)
				GameState.player_skill_xp[who].suit_ops = GameState.xp_for_level(level)
				scene._apply_perks()
				for second: int in 10:
					scene.tick_hazards(1.0)
				var rate: float = 1.0 if level < 10 else (0.9 if level < 30 else 0.8)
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
		scene.state.tick_air(10)
		scene.stamina.tick(1, true)
		scene.stamina.tick(1, false, true)
		scene.stamina.tick(1, false)
		if scene.state.air_used_s != 20 or scene.stamina.value != 62 or scene.state.refills_left() != 1:
			return "A refresh lost the new rates."
		scene._lamps_out = true
		scene._update_torch()
		if scene._torch.omni_range != WalkAreaState.DARK_TORCH_M:
			return "The lamps-out moment was brighter."
		scene.walker.global_position = scene.area.cell_to_world(scene.area.spawn_cell)
		scene.track_cell()
		return "" if scene._torch.omni_range == WalkAreaState.LIT_TORCH_M else "A lit cell changed.")


func test_extra_find_rates_repeat_across_loads() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var other: GameStateScript = GameStateScript.new()
	farm.set_world_seed(384)
	other.set_world_seed(384)
	var errors: Array[String] = []
	for level: int in [10, 30, 60]:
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


func test_milestone_cards_and_toasts() -> String:
	var farm: GameStateScript = GameStateScript.new()
	var errors: Array[String] = []
	for id: String in STEPS:
		var skill: String = STEPS[id][0]
		var rows: Array = DataManager.get_record(&"skills", skill, "skills").milestones
		farm.player_skill_xp = {HOST: {}}
		if farm.skill_effects_text(skill, HOST) != "Level 10: " + rows[0].text:
			errors.append("No preview for " + skill)
		for i: int in 3:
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
	var jump: String = "SKILL UP: Stamina 31. Stamina returns 20 % faster."
	if messages != ["SKILL UP: Stamina 9.", "SKILL UP: Stamina 10. Running tires you 10 % slower.", "SKILL UP: Stamina 11.", jump, jump]:
		errors.append("Wrong host or guest toast: %s" % [messages])
	if farm.skill_up_text("bypass", 10) != "SKILL UP: Bypass 10.":
		errors.append("A quiet milestone added words.")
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


func test_large_text_with_the_phone_open() -> String:
	var sizing := preload("res://tests/test_text_size.gd").new()
	return await sizing._on_a_farm(1.25, func(holder: Node) -> String:
		var who: String = GameState.local_player_id
		GameState.player_skill_xp[who] = {"stamina": GameState.xp_for_level(60), "suit_ops": GameState.xp_for_level(60)}
		var hud: FieldPhoneHUD = sizing.HudScene.instantiate()
		holder.add_child(hud)
		var line: String = GameState.skill_up_text("scavenging", 60)
		hud.push_log(line)
		var menu := SkillsUI.new()
		holder.add_child(menu)
		menu.open()
		menu._lay_out(GameState.skill_ids().size() + 1)
		await sizing._frames(8)
		var problem: String = sizing._outside(menu) + sizing._outside(hud)
		if hud.put_away or not hud._log_label.is_visible_in_tree() or not hud._log_label.text.contains(PlayerText.glue(line)) \
				or hud._log_label.size.y > hud._log_scroll.size.y or hud._log_label.size.x > hud._log_scroll.size.x:
			problem = "The level-up line did not fit the open phone."
		for id: String in ["stamina", "suit_ops", "scavenging"]:
			var card: PanelContainer = menu._cards[id]
			var effects: Label = card.get_child(0).get_child(1)
			if card.size.y > menu._scroll.size.y or effects.text.strip_edges() != GameState.skill_effects_text(id, who):
				problem = "The %s card did not fit or showed the wrong rewards." % id
			if id == "scavenging" and card.get_child(0).get_child(4).visible:
				problem = "The card repeated its level 10 preview."
		menu.close()
		return problem)
