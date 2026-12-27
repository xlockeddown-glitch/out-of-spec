extends RefCounted

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Helper: GDScript = preload("res://tests/test_fishing.gd")
const Click: GDScript = preload("res://tests/helpers/click.gd")
const ME: String = "player_1"
const TANK: String = "farm_tank"
const GAMES: Array[String] = ["steady", "double", "turner", "long", "easy", "special"]


func test_unlocks_and_every_species_lean() -> String:
	for level: int in range(1, 17):
		var expected: Array[String] = GAMES.slice(0, 1 + int(level >= 5) + int(level >= 10) + int(level >= 15))
		if Fishing.styles(level) != expected:
			return "Wrong styles at %d" % level
	var rng := RandomNumberGenerator.new()
	rng.seed = 789
	for id: StringName in Fishing.all_species_ids():
		var rec: Dictionary = Fishing.species(id)
		if not rec.get("lean") is Array or rec.lean.size() not in [1, 2]:
			return "Missing lean for " + String(id)
		for kind: String in rec.lean:
			if not kind in Fishing.styles(15):
				return "Bad lean for " + String(id)
		for level: int in [1, 5, 10, 15, 99]:
			var memory: Dictionary = {}
			var last: Array[String] = []
			for i: int in 50:
				var kind: String = Fishing.choose_style(rec, level, memory, rng)
				if kind == "easy":
					if rec.rarity != "common" or level < rec.min_fishing_level + 10:
						return "Easy too early"
				elif kind not in Fishing.styles(level):
					return "Locked style"
				if level >= 5 and last == [kind, kind]:
					return "Third " + kind
				last.append(kind)
				if last.size() > 2:
					last.pop_front()
	return ""


## The shares a water had before slice 789: each species weighs its tier's weight.
func _old_shares(spot_id: String, level: int, water_now: Dictionary) -> Dictionary:
	var shares: Dictionary = {}
	var total: float = 0.0
	for id: String in Fishing.eligible(spot_id, level, water_now):
		var tier: String = Fishing.species(id).rarity
		shares[tier] = float(shares.get(tier, 0.0)) + Fishing.rarity_weight(tier)
		total += Fishing.rarity_weight(tier)
	for tier: String in shares:
		shares[tier] /= total
	return shares


func _tiers_of(spot_id: String, level: int, water_now: Dictionary) -> Dictionary:
	var tiers: Dictionary = {}
	for id: String in Fishing.eligible(spot_id, level, water_now):
		tiers.get_or_add(Fishing.species(id).rarity, []).append(id)
	return tiers


func test_rare_odds_never_fall_below_the_old_share_or_pass_half_again() -> String:
	var checked: int = 0
	var waters: Array[Dictionary] = [{"night": false, "lake": false}, {"night": true, "lake": true, "storm": true}]
	for spot_id: StringName in Fishing.spot_ids():
		for water_now: Dictionary in waters:
			for level: int in [1, 5, 10, 18, 25, 40, 60, 85, 99]:
				var old: Dictionary = _old_shares(String(spot_id), level, water_now)
				if old.is_empty():
					continue
				var tiers: Dictionary = _tiers_of(String(spot_id), level, water_now)
				for streak: int in [0, 2, 3, 5, 7, 100]:
					var odds: Dictionary = Fishing.tier_odds(tiers, level, streak)
					var sum: float = 0.0
					for tier: String in odds:
						sum += odds[tier]
						if odds[tier] < -0.000001:
							return "Negative odds at %s" % spot_id
					if absf(sum - 1.0) > 0.000001:
						return "Odds do not add up at %s level %d" % [spot_id, level]
					for tier: String in ["rare", "legendary"]:
						if not old.has(tier):
							continue
						if odds[tier] < old[tier] - 0.000001 or odds[tier] > old[tier] * 1.5 + 0.000001:
							return "%s %s at level %d streak %d is %.3f, was %.3f" % [spot_id, tier, level, streak, odds[tier], old[tier]]
						checked += 1
	return "" if checked > 500 else "Too few waters checked: %d" % checked


func test_quoted_odds_at_the_tank_lake_and_lava_pool() -> String:
	var dry: Dictionary = {"night": false, "lake": false}
	var at_tank: Dictionary = Fishing.tier_odds(_tiers_of(TANK, 40, dry), 40, 0)
	var old_tank: Dictionary = _old_shares(TANK, 40, dry)
	var lava: Dictionary = Fishing.tier_odds(_tiers_of("lava_pool", 60, dry), 60, 0)
	var old_lava: Dictionary = _old_shares("lava_pool", 60, dry)
	var lake: Dictionary = Fishing.tier_odds(_tiers_of(Fishing.WEST_RIVER, 40, {"night": false, "lake": true}), 40, 0)
	var old_lake: Dictionary = _old_shares(Fishing.WEST_RIVER, 40, {"night": false, "lake": true})
	print("Odds tank L40 ", at_tank, " old ", old_tank, "\nlake L40 ", lake, " old ", old_lake, "\nlava L60 ", lava, " old ", old_lava)
	if at_tank.legendary > 0.0135 or at_tank.rare > 0.06 or lake.get("legendary", 0.0) > old_lake.get("legendary", 0.0) * 1.5 + 0.0001:
		return "Tank or lake odds are too high"
	if lava.rare < old_lava.rare or lava.rare > old_lava.rare * 1.5 + 0.0001:
		return "Lava pool rare odds moved too much"
	return ""


func test_seeded_tiers_follow_the_odds() -> String:
	var tiers: Dictionary = _tiers_of("lava_pool", 60, {"night": false, "lake": false})
	for streak: int in [0, 100]:
		var odds: Dictionary = Fishing.tier_odds(tiers, 60, streak)
		var rng := RandomNumberGenerator.new()
		rng.seed = 789
		var counts: Dictionary = {}
		for cast: int in 50000:
			var tier: String = Fishing.roll_tier(tiers, 60, streak, rng)
			counts[tier] = int(counts.get(tier, 0)) + 1
		for tier: String in odds:
			if absf(float(counts.get(tier, 0)) / 50000.0 - odds[tier]) > 0.012:
				return "Rolled %s %d of 50000 at streak %d, expected %.3f" % [tier, counts.get(tier, 0), streak, odds[tier]]
	return ""


## Aim one frame ahead at 120 Hz, with up to two frames of reaction delay.
func _play(bar: FishingBar, rng: RandomNumberGenerator) -> float:
	var delay: int = -1
	for frame: int in 3000:
		var press: bool = bar.off or (bar.tug() and not bar.reeling)
		if bar.hint_left <= 0 and not bar.steering() and not press:
			var gap: float = (bar.center - bar.marker) * bar.direction
			if delay < 0 and gap <= (0.55 if bar.tug() else bar.speed) / 120.0 and gap >= -0.003:
				delay = rng.randi_range(0, 2)
			press = delay == 0
			delay -= 1
		var event: FishingBar.Event = bar.step(1.0 / 120.0, press, false, bar.turn if bar.steering() else 0)
		if event != FishingBar.Event.NONE:
			delay = -1
		if bar.finished:
			return bar.result().quality * 100.0
	return -1000.0


func test_simulated_angler_each_setting() -> String:
	var rng := RandomNumberGenerator.new()
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for kind: String in GAMES:
			rng.seed = 789
			var total: float = 0.0
			for i: int in 100:
				total += _play(FishingBar.new(20, 0.5, rng, kind, kind == "special", mode), rng)
			means[kind] = total / 100.0
		print("Fishing mode ", mode, " means ", means)
		for kind: String in GAMES:
			if means[kind] < 50 or absf(means[kind] - means.steady) > 10 or (mode == MinigameSettings.Mode.OFF and means[kind] != 75):
				return "Quality drift in " + kind
	return ""


func test_tugs_and_release_reel() -> String:
	var bar := FishingBar.new(15, 0.5, null, "long")
	bar.step(0, true)
	bar.step(1.236, false, true)
	if bar.qualities.size() != 1 or bar.qualities[0] < 0.9:
		return "Release did not reel"
	return ""


## Plays a rare fight: tire it (hit or miss), turn it (right, wrong, or not at all), land it (hit or miss).
func _fight(tire: bool, steer: int, land: bool) -> Dictionary:
	var bar := FishingBar.new(15, 0.5, null, "steady", true)
	bar.step(1.5, true)
	if bar.reeling or not bar.tug():
		return {}
	bar.step(0, true)
	bar.step(1.236 if tire else 0.3, true)
	bar.step(0, false, false, bar.turn * steer)
	if steer == 0:
		bar.step(6.1, false)  # never turned: the step times out
	bar.marker = bar.center if land else 0.0
	bar.step(0, true)
	if not bar.finished:
		return {}
	return bar.result()


func test_a_rare_fish_is_lost_without_a_timing_step_whatever_the_steering() -> String:
	for steer: int in [1, -1, 0]:
		var lost: Dictionary = _fight(false, steer, false)
		if lost.is_empty() or lost.caught or lost.quality != 0.0:
			return "Steering %d alone landed it: %s" % [steer, lost]
	for tire: bool in [true, false]:
		var caught: Dictionary = _fight(tire, 1, not tire)
		if caught.is_empty() or not caught.caught or caught.quality <= 0.0:
			return "One timing step should land it: %s" % [caught]
	return ""


func test_turning_it_the_wrong_way_costs_value_not_the_catch_and_gives_no_floor() -> String:
	var right: Dictionary = _fight(true, 1, true)
	var wrong: Dictionary = _fight(true, -1, true)
	var skipped: Dictionary = _fight(true, 0, true)
	if not wrong.caught or wrong.quality >= right.quality or not skipped.caught or skipped.quality >= right.quality:
		return "Wrong steering must pay less: %s %s %s" % [right, wrong, skipped]
	# Only one timing step hit, a wrong turn: well under the old 0.33 floor plus half.
	var thin: Dictionary = _fight(false, -1, true)
	if thin.quality > 0.5 or _fight(true, 1, false).quality > 0.5:
		return "One hit step with a wrong turn pays too much: %s" % [thin]
	return ""


func test_special_difficulty_follows_the_species_gently_and_names_nothing() -> String:
	var seen: Dictionary = {}
	for id: StringName in Fishing.all_species_ids():
		var rec: Dictionary = Fishing.species(String(id))
		var special: bool = rec.rarity in ["rare", "legendary"]
		var public: Dictionary = Fishing.public_bite({"ok": true, "species": String(id), "name": rec.name, "style": "long", "special": special,
				"hot": false, "difficulty": float(rec.difficulty), "level": 30})
		if public.has("species") or public.has("name") or public.style != ("steady" if special else "long"):
			return "Public bite leaks for " + String(id)
		if not special:
			if public.difficulty != float(rec.difficulty):
				return "Ordinary difficulty changed for " + String(id)
			continue
		var steps: float = public.difficulty / 0.05
		if absf(steps - roundf(steps)) > 0.0001 or public.difficulty < 0.4 or public.difficulty > 0.75 or public.difficulty != Fishing.special_difficulty(float(rec.difficulty)):
			return "Bad special difficulty %s for %s" % [public.difficulty, id]
		seen[public.difficulty] = true
	if seen.size() < 5:
		return "Special fights all feel the same: %s" % [seen.keys()]
	if Fishing.special_difficulty(0.97) <= Fishing.special_difficulty(0.7) or Fishing.special_difficulty(0.32) >= Fishing.special_difficulty(0.55):
		return "Not in order"
	return ""


func test_the_leviathan_is_tighter_than_the_blindfish_in_every_style_and_gentle_mode_is_calmer() -> String:
	var blind_listed: float = float(Fishing.species("basalt_blindfish").difficulty)
	var lev_listed: float = float(Fishing.species("lava_lamp_leviathan").difficulty)
	if blind_listed >= lev_listed or Fishing.species("basalt_blindfish").rarity != "uncommon":
		return "Data changed"
	var lev_public: float = Fishing.special_difficulty(lev_listed)
	for level: int in [1, 10, 20, 40, 60, 99]:
		var lev := FishingBar.new(level, lev_public, null, "steady", true)
		var tight: float = lev.tightest_window()
		for kind: String in ["steady", "double", "turner", "long"]:
			var blind := FishingBar.new(level, blind_listed, null, kind)
			if tight >= blind.tightest_window():
				return "Leviathan not tighter than the blindfish (%s) at level %d: %.3f vs %.3f" % [kind, level, tight, blind.tightest_window()]
		var calm := FishingBar.new(level, lev_public, null, "steady", true, MinigameSettings.Mode.RELAXED)
		if calm.tightest_window() <= tight or calm.speed >= lev.speed:
			return "Relaxed mode is not calmer at level %d" % level
	# Every rare and legendary fish plays harder the higher it is listed.
	var last: float = 0.0
	for listed: float in [0.32, 0.55, 0.7, 0.8, 0.9, 0.97]:
		var window: float = FishingBar.new(30, Fishing.special_difficulty(listed), null, "steady", true).tightest_window()
		if last > 0.0 and window > last + 0.0001:
			return "Harder fish got an easier fight at %s" % listed
		last = window
	return ""


func test_junk_notes_no_pay_and_no_repeats() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	var rng: RandomNumberGenerator = helper._rng(789)
	var credits: int = farm.credits
	var why: String = ""
	for cycle: int in 2:
		var notes: Dictionary = {}
		for i: int in 12:
			notes[Fishing.junk(farm, ME, 2, rng).junk] = true
		if notes.size() != 12:
			why = "Repeated note"
	for i: int in 60:
		var got: Dictionary = Fishing.reel(farm, ME, {"ok": true, "style": "junk"}, 750, rng)
		if not got.has("junk") or got.has("value") or got.has("xp"):
			why = "Paid junk"
	if farm.credits != credits or not farm.fish_bags.is_empty() or not farm.fish_log.is_empty() or farm.skill_xp("fishing", ME) != 0:
		why = "Junk changed the farm"
	if Fishing.saved_problem({"fish_paid": {ME: {"note_12": true}}}) == "" or Fishing.saved_problem({"fish_paid": farm.fish_paid}) != "":
		why = "Bad note validation"
	helper._done(farm)
	return why


func test_host_privacy_streak_and_rejected_reels() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	helper._in_dome(farm, ME)
	farm.player_skill_xp[ME] = {"fishing": farm.xp_for_level(60)}
	var why: String = ""
	var seen: bool = false
	for i: int in 100:
		var bite: Dictionary = Fishing.bite(farm, ME, TANK)
		var public: Dictionary = Fishing.public_bite(bite)
		if public.special:
			seen = true
			if public.has("species") or public.has("name") or Fishing.species(bite.species).rarity not in ["rare", "legendary"]:
				why = "Private bite leaked"
	if not seen:
		why = "No special bite"
	farm._angling.clear()
	for i: int in 4:
		farm._fish_last_bite.clear()
		farm.fish_bite(TANK, ME)
		farm._fish_bites[ME].t -= 4000
		var got: Dictionary = farm.fish_reel(800 if i < 3 else 0, ME)
		if got.get("hot") != (i == 2) or farm.fish_reel(800, ME).ok:
			why = "Streak or duplicate reel"
	for attempt: Array in [[0, 600, "steady"], [FishingBar.MAX_MSEC + 1, 600, "long"], [3000, 1001, "easy"], [3000, -1, "steady"], [3000, 500, "old"]]:
		farm._fish_last_bite.clear()
		farm.fish_bite(TANK, ME)
		farm._fish_bites[ME].t -= attempt[0]
		farm._fish_bites[ME].style = attempt[2]
		if farm.fish_reel(attempt[1], ME).ok or farm._fish_bites.has(ME):
			why = "Accepted invalid reel " + str(attempt)
	helper._done(farm)
	return why


const Pages: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const Friends: GDScript = preload("res://tests/test_fishing_pole.gd")


func _press(ui: FishingUI, device: String, side: int = 0) -> void:
	var event: InputEvent
	match device:
		"mouse":
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = ui._track.get_global_rect().get_center() + Vector2(side * 60, 0)
			click.pressed = true
			event = click
		"pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_A if side == 0 else (JOY_BUTTON_DPAD_LEFT if side < 0 else JOY_BUTTON_DPAD_RIGHT)
			pad.pressed = true
			event = pad
		_:
			var key := InputEventKey.new()
			key.keycode = KEY_E if side == 0 else (KEY_LEFT if side < 0 else KEY_RIGHT)
			key.physical_keycode = key.keycode
			key.pressed = true
			event = key
	ui._input(event)
	ui._process(0.0)


func _bite(kind: String) -> Dictionary:
	return {"ok": true, "level": 20, "difficulty": 0.5, "style": "steady" if kind == "special" else kind, "special": kind == "special"}


func test_all_steps_from_each_device_beside_the_phone() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var prior: float = root.content_scale_factor
		var size: Vector2i = root.size
		root.size = Vector2i(1024, 576)
		root.content_scale_factor = 1.25
		var away: bool = GameSettings.put_away()
		if away: GameSettings.toggle_phone()
		var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
		root.add_child(phone)
		FishingUI._forget_seen()  # another suite may have shown a smaller mark
		var ui: FishingUI = FishingUI.open_fishing(root, TANK)
		ui.set_process(false)
		var why: String = ""
		for device: String in ["key", "mouse", "pad"]:
			for kind: String in GAMES + ["junk"]:
				ui._begin(_bite(kind), MinigameSettings.Mode.STANDARD)
				ui._landing = false
				ui._process(0.0)
				var bar: FishingBar = ui._bar
				for frame: int in 3:
					await root.get_tree().process_frame
				var panel: Control = ui._title.get_parent().get_parent().get_parent()
				if panel.get_global_rect().intersects(phone.get_global_rect()) or not ui.get_global_rect().encloses(panel.get_global_rect()) or phone.put_away:
					why = "Panel %s beside phone %s" % [panel.get_global_rect(), phone.get_global_rect()]
				if bar.special:
					_press(ui, device)
					if bar.reeling or not "shadow" in ui._info.text:
						why = "No hint"
					ui._process(1.5)
				for i: int in bar.rounds:
					if bar.tug():
						_press(ui, device)
						ui._process(1.236)
					elif not bar.steering():
						bar.marker = bar.center
					_press(ui, device, bar.turn if bar.steering() else 0)
				if not bar.finished or bar.result().quality < 0.74 or not ui._landing:
					why = "Could not play %s by %s" % [kind, device]
		ui.free()
		phone.free()
		if away: GameSettings.toggle_phone()
		root.size = size
		root.content_scale_factor = prior
		return why)


func test_lost_cast_and_reel_and_close_during_each_step() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var saved: Callable = FarmCommands.remote
		var actions: Array[StringName] = []
		var why: String = ""
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			actions.append(action)
			return "" if action == &"fish_cancel" else null
		var ui: FishingUI = FishingUI.open_fishing(root, TANK)
		if not "No reply" in ui._info.text or actions != [&"fish_bite", &"fish_cancel"]:
			why = "Lost cast"
		ui._begin(_bite("special"), MinigameSettings.Mode.OFF)
		ui._step(1.5, false)
		ui._step(0, true)
		ui._earliest = 0
		ui._process(0)
		if ui._bar != null or not "No reply" in ui._info.text or actions.slice(2) != [&"fish_reel", &"fish_cancel"]:
			why = "Lost reel"
		ui.free()
		FarmCommands.remote = saved
		FarmCommands.guest = false
		GameState.new_farm()
		GameState.fishing_poles[ME] = {"kind": "spare"}
		var at: Vector2 = WestRiver.bridge_at()
		CoopWalkers.stand(ME, Vector3(at.x, 0, at.y))
		for step: int in 4:
			GameState._fish_last_bite.clear()
			ui = FishingUI.open_fishing(root, Fishing.WEST_RIVER)
			ui._begin(_bite("special"), MinigameSettings.Mode.STANDARD)
			for i: int in step:
				ui._step(6, false)
			ui.close()
			if CoopWalkers.lines.has(ME) or GameState._fish_bites.has(ME) or ui._playing:
				why = "Closing left a line"
			await root.get_tree().process_frame
		return why)


func test_two_players_share_water_but_not_bites() -> String:
	var link: Friends = Friends.new()
	return link._play(func(farm: State, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for player: String in [ME, who]:
			farm.fishing_poles[player] = {"kind": "spare"}
			link._walk(player, WestRiver.bridge_at())
		farm.player_skill_xp[who] = {"fishing": farm.xp_for_level(5)}
		farm._angling[who] = {"last": "steady", "run": 2}
		var mine: Dictionary = farm.fish_bite(Fishing.WEST_RIVER, ME)
		var theirs: Dictionary = link._ask(guest, &"fish_bite", [Fishing.WEST_RIVER])
		if mine.get("style") != "steady" or theirs.get("style") != "double" or farm._fish_bites.size() != 2:
			return "The two bites did not stay separate"
		if FarmCommands.problem(&"fish_reel", [800, "steady"]) == "":
			return "Guest picked a style"
		farm._fish_bites[who].special = true
		farm.walkers_node.fishing_pose(who, "strike", farm.walkers_node.lines[who].water)
		farm._fish_bites[who].t -= 2000
		var got: Dictionary = link._ask(guest, &"fish_reel", [750])
		if not got.ok or not farm._fish_bites.has(ME) or farm._angling[who].streak != 1 or farm._angling[ME].streak != 0:
			return "Guest reeled the host's fish"
		if guest.commands.walkers.lines[who].phase != "prize" or farm.walkers_node.lines[ME].phase != "cast":
			return "The host did not share the rare finish"
		link._walk(who, Vector2.ZERO)
		farm.walkers_node.tick(Time.get_ticks_msec())
		if farm.walkers_node.lines.has(who) or farm._angling[who].streak != 0:
			return "Streak or pose followed the guest"
		farm.fish_cancel(ME)
		return "")


func test_rare_pose_reduced_effects_and_cleanup() -> String:
	var prior: bool = GameSettings.reduced_effects()
	var model := WalkerModel.new(ME)
	(Engine.get_main_loop() as SceneTree).root.add_child(model)
	var why: String = ""
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		for phase: String in ["hot_strike", "prize"]:
			model._motion.fish(model, Vector3(0, 0, -4), phase, 0.13)
			var start: Transform3D = model._arms[1].transform
			model._motion.fish(model, Vector3(0, 0, -4), phase, 0.85)
			if reduced != start.is_equal_approx(model._arms[1].transform):
				why = "Wrong motion for " + phase
			if phase == "prize" and not model._prize.visible:
				why = "No fish in hand"
	model._put_away_pole()
	if model._prize.visible or model._school.visible or model._ripples.visible:
		why = "Fishing effects left behind"
	model.free()
	GameSettings.set_reduced_effects(prior)
	return why


func test_the_limit_just_under_and_over_for_easy_double_junk_and_rare() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	helper._in_dome(farm, ME)
	var why: String = ""
	for kind: String in ["easy", "double", "junk", "steady", "special"]:
		var limit: int = FishingBar.deadline({"style": kind, "special": kind == "special"})
		if limit != (FishingBar.MAX_MSEC if kind == "special" else (20550 if kind == "steady" else 8550)):
			why = "Limit for " + kind
		for age: int in [limit - 600, limit - 250, limit + 600]:
			farm._fish_last_bite.clear()
			farm._angling.clear()
			# A fish not met yet never slips off, so every cast here bites.
			farm.fish_log.clear()
			if not farm.fish_bite(TANK, ME).ok:
				why = "No bite for " + kind
				continue
			var held: Dictionary = farm._fish_bites[ME]
			held.t -= age
			held.style = "steady" if kind == "special" else kind
			held.special = kind == "special"
			var got: Dictionary = farm.fish_reel(600, ME)
			if bool(got.get("ok", false)) != (age < limit):
				why = "%s reel %d ms in %s" % [kind, age, got]
			farm.fish_cancel(ME)
	helper._done(farm)
	return why


func test_easy_never_pays_the_perfect_reel_bonus() -> String:
	var helper: Helper = Helper.new()
	var farm: State = helper._state()
	var rng: RandomNumberGenerator = helper._rng(789)
	var got: Dictionary = Fishing.roll_catch("tilapia", 0.95, 30, rng)
	var steady: Array[String] = Fishing.xp_sources_for(farm, ME, got, TANK, false, "steady")
	var easy: Array[String] = Fishing.xp_sources_for(farm, ME, got, TANK, false, "easy")
	var plain: Array[String] = Fishing.xp_sources_for(farm, ME, got, TANK, false)
	helper._done(farm)
	if "fish_perfect_reel" not in steady or "fish_perfect_reel" not in plain or "fish_perfect_reel" in easy:
		return "Perfect reel: steady %s, easy %s" % [steady, easy]
	return ""


func test_progress_steps_differ_without_colour() -> String:
	var seen: Array[float] = [1.0, 0.0]
	var marks: Array[String] = [FishingUI.step_mark(seen, 0), FishingUI.step_mark(seen, 1), FishingUI.step_mark(seen, 2)]
	return "" if marks == ["tick", "cross", "empty"] else "Marks %s" % [marks]


func test_held_keys_and_echoes_do_not_press_or_steer() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var ui: FishingUI = FishingUI.open_fishing(root, TANK)
		ui.set_process(false)
		var why: String = ""
		for kind: String in ["steady", "special"]:
			ui._begin(_bite(kind), MinigameSettings.Mode.STANDARD)
			ui._skip_input = false
			ui._pressed = false
			ui._way = 0
			for code: Key in [KEY_E, KEY_LEFT, KEY_RIGHT]:
				var echo := InputEventKey.new()
				echo.keycode = code
				echo.physical_keycode = code
				echo.pressed = true
				echo.echo = true
				ui._input(echo)
			if ui._pressed or ui._way != 0:
				why = "A held key acted again in " + kind
			var fresh := InputEventKey.new()
			fresh.keycode = KEY_E
			fresh.physical_keycode = KEY_E
			fresh.pressed = true
			ui._input(fresh)
			if not ui._pressed:
				why = "A fresh press did nothing in " + kind
		ui.free()
		return why)


## CLOSE works by mouse while the marker runs and while the line is reeled in, also with a key held down.
func test_close_by_mouse_while_reeling_with_a_key_held() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var why: String = ""
		for reeling: bool in [false, true]:
			for held: bool in [false, true]:
				GameState._fish_last_bite.clear()
				var ui: FishingUI = FishingUI.open_fishing(root, TANK)
				ui.set_process(false)
				ui._begin(_bite("special"), MinigameSettings.Mode.STANDARD)
				ui._skip_input = false
				for frame: int in 3:
					await root.get_tree().process_frame
				ui._bar.reeling = reeling
				var case: String = "reeling %s, key held %s" % [reeling, held]
				var track: Vector2 = ui._track.get_global_rect().get_center()
				Click.half(track, true)
				if not (ui._pressed or ui._way != 0):
					why = "The track missed a press, " + case
				ui._released = false
				Click.half(track, false)
				if reeling and not ui._bar.steering() and not ui._released:
					why = "The track missed a release, " + case
				var key: InputEventKey = preload("res://tests/test_claim_world.gd").new()._press(KEY_E)
				if held:
					root.push_input(key)
				Click.on(ui._close)
				if ui._playing:
					why = "CLOSE did nothing, " + case
					ui.close()
				key.pressed = false
				root.push_input(key)
				if is_instance_valid(ui) and not ui.is_queued_for_deletion():
					ui.free()
				await root.get_tree().process_frame
		return why)
