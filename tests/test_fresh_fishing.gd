extends RefCounted

const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const Helper: GDScript = preload("res://tests/test_fishing.gd")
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


func test_seeded_tiers_and_streak_cap() -> String:
	var rng := RandomNumberGenerator.new()
	var tiers: Dictionary = {"common": [], "uncommon": [], "rare": [], "legendary": []}
	for streak: int in [0, 100]:
		rng.seed = 789
		var counts: Dictionary = {"rare": 0, "legendary": 0}
		for cast: int in 50000:
			var tier: String = Fishing.roll_tier(tiers, streak, rng)
			if counts.has(tier):
				counts[tier] += 1
		print("Streak ", streak, " in 50000: ", counts)
		if absf(counts.rare / 500.0 - (12 if streak == 0 else 15)) > 0.6 or absf(counts.legendary / 500.0 - (3 if streak == 0 else 5)) > 0.4:
			return "Unexpected tier odds"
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


func test_tugs_and_missed_rare_steps() -> String:
	var bar := FishingBar.new(15, 0.5, null, "long")
	bar.step(0, true)
	bar.step(1.236, false, true)
	if bar.qualities.size() != 1 or bar.qualities[0] < 0.9:
		return "Release did not reel"
	for hit: int in [-1, 0, 1, 2]:
		bar = FishingBar.new(15, 0.5, null, "steady", true)
		bar.step(1.5, true)
		if bar.reeling or not bar.tug():
			return "Hint ate a press"
		bar.step(0, true)
		bar.step(1.236 if hit == 0 else 0.3, true)
		bar.step(0, false, false, bar.turn if hit == 1 else -bar.turn)
		bar.marker = bar.center if hit == 2 else 0.0
		bar.step(0, true)
		if not bar.finished or bar.result().caught != (hit >= 0) or bar.result().quality > 0.34:
			return "Wrong rare miss rule"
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
		var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
		root.add_child(phone)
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
