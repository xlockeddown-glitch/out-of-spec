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
		var save: Dictionary = farm.farm_to_dict()
		if save.credits != 500 or save.player_pets[ME].days.has("tame/hen") or farm.credits != 498:
			return "A load would keep the fee for a turn that never began."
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


func test_first_cue_reaches_the_host_late() -> String:
	return _case(func(farm: Farm) -> String:
		if not farm.tame_start("hen", "tame", 0, PAL).ok or farm.tame_step(PAL) != "":
			return "Could not start the hen round."
		var turn: Dictionary = farm._taming[PAL]
		turn.started -= TamingBar.duration_ms("hen", 0) - 600
		var early := farm.tame_finish(900, PAL)
		if early.ok or early.get("wait_ms", 0) <= 100 or early.wait_ms > 600 or farm.tame_finish(1001, PAL).has("wait_ms"):
			return "Only a valid early score should get the time left: %s" % [early]
		turn.started -= early.wait_ms + 5000  # The answer and retry take another round trip.
		if not farm.tame_finish(900, PAL).ok or farm.credits != 498 or farm.owned_pets(PAL).get("hen") != "taming" or farm.tame_finish(900, PAL).ok:
			return "The same turn should finish once for one fee."
		turn.started -= CoopSession.answer_timeout_ms
		if not TamingBar.expired(turn):
			return "The retry held the turn open too long."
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


func test_a_hen_that_turns_shy_at_dawn_finishes_a_round_already_started() -> String:
	return _case(func(farm: Farm) -> String:
		var hen: Dictionary = farm._ensure_animal_state("dome_hen")
		hen.unfed_streak = 2
		if not farm.tame_start("hen", "tame", 0).ok or farm.tame_step() != "":
			return "Could not begin the hen's round."
		GameClock.elapsed_days += 1
		farm._step_animals_dawn(GameClock.get_day_index())
		if hen.trust != 0 or farm.tame_problem("hen", PAL) == "":
			return "The hen should be shy for a new turn."
		farm._taming[ME].started -= 12000
		if not farm.tame_finish(850).ok or not farm.owned_pets().has("hen") or farm.credits != 498:
			return "Losing trust at dawn cost the player a paid turn."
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


## Watch every few frames. Remember only signals shown so far.
func _play(style: String, mode: int, delay: int) -> int:
	var bar := TamingBar.new(style, mode, delay % 2 == 0)
	var seen: Array[int] = []
	var held: bool = false
	for frame: int in 1501:
		var tap: int = -1
		if frame % delay == 0:
			held = bar.marker < bar.target if style == "rabbit" else bar.target > 0.5
			if bar.showing() and seen.size() == bar.signal_index():
				seen.append(bar.pattern[bar.signal_index()])
			elif style == "cobalt_sentinel" and not bar.showing() and seen.size() > bar.signal_index():
				tap = seen[bar.signal_index()]
			elif bar.thump() or mode == MinigameSettings.Mode.OFF:
				tap = 0
		bar.step(1.0 / 60, held, tap)
		if bar.finished:
			if mode != MinigameSettings.Mode.OFF and (frame < 599 or frame > 1499):
				return -10000
			return bar.result()
	return -10000


func test_simulated_player() -> String:
	for mode: int in MinigameSettings.Mode.values():
		var means: Array[float] = []
		for style: String in ["hen", "rabbit", "goat", "cobalt_sentinel"]:
			var total: int = 0
			for delay: int in range(2, 9):
				total += _play(style, mode, delay)
			means.append(total / 70.0)
			if TamingBar.new(style, mode, true).width < TamingBar.new(style, mode).width:
				return "Higher level narrowed " + style
		print("Taming mode ", mode, " means ", means)
		if means.min() < 70 or means.max() - means.min() > 10:
			return "Quality drift %s." % [means]
	return ""


func test_fetch_and_rare_need_separate_taps() -> String:
	for style: String in ["play", "rare"]:
		for good: bool in [true, false]:
			var bar := TamingBar.new(style, 0)
			for frame: int in 430:
				bar.step(1.0 / 60, true, 0 if (good and bar.marker >= bar.target) or (not good and frame == 0) else -1)
			if not bar.finished or bar.result() != (1000 if good else 0):
				return "Wrong throw or catch for " + style
	return ""


const Pages: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func test_close_by_mouse_beside_phone() -> String:
	var root: Window = GameState.get_tree().root
	var size: Vector2i = root.size
	var scale: float = root.content_scale_factor
	var blocked: bool = RoverController.input_blocked
	root.size = Vector2i(1024, 576)
	root.content_scale_factor = 1.25
	var away: bool = GameSettings.put_away()
	if away:
		GameSettings.toggle_phone()
	var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	root.add_child(phone)
	var why: String = ""
	for style: String in ["hen", "goat", "rabbit", "cobalt_sentinel", "play", "rare"]:
		var page := TamingUI.new()
		root.add_child(page)
		page._bar = TamingBar.new(style, 0, true)
		page._title.text = TamingUI.TITLES[style]
		for i: int in 4:
			await root.get_tree().process_frame
		var rect: Rect2 = page._panel.get_global_rect()
		if rect.intersects(phone.get_global_rect()) or not page.get_global_rect().encloses(rect) or phone.put_away or rect.end.y > page.size.y - 110:
			why = "%s beside phone %s." % [rect, phone.get_global_rect()]
		for down: bool in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.position = page._back.get_global_rect().get_center()
			mouse.pressed = down
			root.push_input(mouse, true)
		if not page._closed or RoverController.input_blocked != blocked:
			why = "Mouse could not close " + style
			page.close()
	phone.free()
	if away:
		GameSettings.toggle_phone()
	root.size = size
	root.content_scale_factor = scale
	return why


func test_hold_ends_when_focus_leaves() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var page := TamingUI.new()
	root.add_child(page)
	page.set_process(false)
	page._bar = TamingBar.new("goat", 0)
	page._track.grab_focus()
	page._held = true
	page._mouse = true
	page._process(0.01)
	var kept: bool = page._held and page._mouse
	page._back.grab_focus()
	page._process(0.01)
	var stuck: bool = page._held or page._mouse
	page.close()
	if not kept:
		return "A hold on the track was dropped."
	return "The hold stayed after focus left the track." if stuck else ""


func test_lost_replies_and_day_with_result() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = GameState.get_tree().root
		var saved: Callable = FarmCommands.remote
		var blocked: bool = RoverController.input_blocked
		var calls: Array[StringName] = []
		var why: String = ""
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		FarmCommands.guest = true
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		for lost: StringName in [&"tame_start", &"tame_finish", &""]:
			FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
				calls.append(action)
				if action == lost:
					return null
				return "" if action == &"tame_cancel" else {"ok": true, "style": "pat", "rich": false, "words": "Bok!"}
			calls.clear()
			var page := TamingUI.new()
			root.add_child(page)
			page.start("hen", "pat")
			GameClock.elapsed_days += 1
			page._process(0.2)
			if page._hint.text != ("Bok!" if lost == &"" else TamingUI.LOST) or calls.count(&"tame_start") != 1 or calls.count(&"tame_cancel") != int(lost != &""):
				why = "Lost reply or result at dawn: %s" % [calls]
			page.close()
			if RoverController.input_blocked != blocked or FarmCommands._waiting:
				why = "Waiting after close."
		FarmCommands.remote = saved
		MinigameSettings.set_mode(mode)
		return why)


func test_level_gate_and_wider_bands() -> String:
	return _case(func(farm: Farm) -> String:
		for style: String in ["hen", "rabbit", "goat", "cobalt_sentinel"]:
			var level: int = int(Pets.species(style).min_level)
			var animal: String = Pets.species(style).source_animals[0]
			if style == "cobalt_sentinel":
				farm.player_places[ME] = [ZonePresence.DOME, 0]
				farm.enclosures[animal] = {}
			else:
				var at: Vector3 = WildAnimals.HOME_SPOTS[farm.animal_group(animal).home_kind]
				farm.walkers_node.out[ME] = [at.x, 0.0, at.z, 0.0, 0.0]
				farm._ensure_animal_state(animal).trust = 3
			for extra: int in [9, 10]:
				farm.player_skill_xp[ME] = {"taming": farm.xp_for_level(level + extra)}
				var reply: Dictionary = farm.tame_start(style, "tame", 0)
				if not reply.ok or reply.rich != (extra == 10):
					return "Wrong level for %s: %s" % [style, reply]
				farm.tame_cancel()
			var normal := TamingBar.new(style, 0)
			var relaxed := TamingBar.new(style, 1)
			if normal.width >= relaxed.width or normal.pace <= relaxed.pace or normal.width <= TamingBar.new(style, 2).width:
				return "Difficulty for " + style
		return "")


func test_late_guest_sees_the_goat_nine_seconds_in() -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, _guest: Node) -> String:
		farm.walkers_node.pet_pose(ME, "goat", "meet", MinigameSettings.Mode.RELAXED, true)
		var host: PetMoment = farm.walkers_node.pet_poses[ME]
		host.started -= 9000
		var late: Node = net._join()
		if late == null or not net._both(func() -> bool: return late.commands.walkers.pet_poses.has(ME)):
			return "The late guest missed the goat."
		var seen: PetMoment = late.commands.walkers.pet_poses[ME]
		if seen.phase != "meet" or seen.mode != host.mode or not seen.rich or absf(seen.clock() - host.clock()) > 0.5:
			return "The late guest restarted the goat's round."
		return "")


func test_live_guest_and_two_walkers() -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, guest: Node) -> String:
		var friend: String = guest.commands.state.local_player_id
		var actors: Node = guest.commands.walkers
		for id: String in [ME, friend]:
			farm.walkers_node.out[id] = [-22.0, 0.0, 10.0, 0.0, 0.0]
		farm.credits = 100
		farm._ensure_animal_state("dome_hen").trust = 1
		var args: Array = ["hen", "tame", 0]
		if net._send(guest, &"tame", ["hen"]) == "" or net._send(guest, &"tame_start", ["hen", "tame", true]).ok:
			return "Guest took a shortcut."
		if not farm.tame_start("hen", "tame", 0).ok or net._send(guest, &"tame_start", args).get("reason") != "Your friend is with it.":
			return "Guest got the host's animal."
		if not actors.pet_poses.has(ME):
			return "Guest missed the crouch."
		farm.tame_cancel()
		if not net._send(guest, &"tame_start", args).ok or net._send(guest, &"tame_step", []) != "":
			return "Guest could not start."
		farm._taming[friend].started -= 12000
		if not net._send(guest, &"tame_finish", [850]).ok or farm.credits != 98 or actors.pet_poses.has(ME):
			return "Wrong price or pose after handoff."
		return "" if actors.pet_poses[friend].phase == "happy" and farm.owned_pets(friend).has("hen") else "Missed the arrival.")


func test_reduced_effects_and_dusk() -> String:
	return await Pages.new()._with_state(func() -> String:
		var world := WildAnimals.new()
		GameState.get_tree().root.add_child(world)
		var entry: Dictionary = world._groups.dome_hen.animals[0]
		var was: bool = GameSettings.reduced_effects()
		var out: Dictionary = CoopWalkers.out.duplicate()
		CoopWalkers.out[ME] = [-22.0, 0.0, 10.0, 0.0, 0.0]
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 23)
		GameSettings.set_reduced_effects(false)
		CoopWalkers.pet_pose(ME, "hen", "happy")
		world._process(0.1)
		var ok: bool = entry.visual.visible and entry.node.get_node("Heart").visible
		GameSettings.set_reduced_effects(true)
		world._process(0.2)
		var still: Transform3D = entry.node.transform
		world._process(0.2)
		ok = ok and still == entry.node.transform and entry.visual.position.y == 0
		CoopWalkers.pet_pose(ME, "hen", "")
		world._process(0.2)
		ok = ok and not entry.visual.visible and not entry.node.get_node("Heart").visible
		CoopWalkers.out = out
		GameSettings.set_reduced_effects(was)
		world.free()
		return "" if ok else "Dusk or reduced effects left a moving pet.")


signal reply_ready


## Plays on what was on screen 0.2 s ago. `lapses` answers go wrong.
func _careful(style: String, mode: int, rich: bool = false, lapses: int = 0, lag: int = 12) -> int:
	var bar := TamingBar.new(style, mode, rich)
	var views: Array[Dictionary] = []
	var seen: Array[int] = []
	var given: int = -99
	var held: bool = false
	for frame: int in 1501:
		var tap: int = -1
		if bar.showing() and seen.size() == bar.signal_index():
			seen.append(bar.pattern[bar.signal_index()])
		var gap: float = bar.marker - bar.target
		views.append({"hold": gap < 0 if style == "rabbit" else bar.target > 0.5, "thump": bar.thump(),
			"step": bar.step_id, "answer": style == "cobalt_sentinel" and not bar.showing(),
			"ready": bar.step_id >= 0 and (absf(gap) <= bar.width or (lapses > 0 and gap > -0.4))})
		if frame >= lag:
			var view: Dictionary = views[frame - lag]
			held = view.hold
			if view.thump and bar.thump():
				tap = 0
			elif given != bar.step_id and view.step == bar.step_id and (view.answer or (style in ["play", "rare"] and view.ready)):
				given = bar.step_id
				tap = 0
				if style == "cobalt_sentinel":
					tap = seen[bar.signal_index()]
					if lapses > 0:
						tap = 1 - tap
				lapses -= 1
		bar.step(1.0 / 60, held, tap)
		if bar.finished:
			return bar.result()
	return -10000


func test_careful_player_scores() -> String:
	for mode: int in [MinigameSettings.Mode.STANDARD, MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.SHARP]:
		var row: Dictionary = {}
		for style: String in ["hen", "rabbit", "goat"]:
			row[style] = [_careful(style, mode), _careful(style, mode, true)]
		for style: String in ["cobalt_sentinel", "play", "rare"]:
			row[style] = [_careful(style, mode), _careful(style, mode, false, 1)]
		print("Careful mode ", mode, " ", row)
		if mode == MinigameSettings.Mode.STANDARD:
			for style: String in ["hen", "rabbit", "goat"]:
				if row[style].min() < 800 or row[style].max() > 920:
					return "%s pays %s for a careful round." % [style, row[style]]
		if row.cobalt_sentinel != [1000, 857]:
			return "One slip in every other pattern must stay under 95: %s" % [row.cobalt_sentinel]
		if row.play != [1000, 500] or row.rare != [1000, 667] or row.rare[1] >= 850:
			return "One miss must cost the big prize: %s" % [row]
	for style: String in ["hen", "rabbit", "goat", "cobalt_sentinel", "play", "rare", "pat"]:
		var easy := TamingBar.new(style, MinigameSettings.Mode.OFF, true)
		easy.step(0.1, false, 1)
		if not easy.finished or easy.result() >= 850:
			return "One tap paid the perfect bonus for " + style
	return ""


## Letting go late costs more with the goat than with the hen.
func test_goat_needs_slack() -> String:
	var hen: int = _careful("hen", 0, false, 0, 30)
	var goat: int = _careful("goat", 0, false, 0, 30)
	return "" if goat <= hen - 60 else "Slack is free: hen %s, goat %s." % [hen, goat]


func _key(code: Key, down: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event


func _click(at: Vector2, down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = down
	return event


## A page on a running round. `check` gets it, and it is closed after.
func _on_page(style: String, check: Callable) -> String:
	return await Pages.new()._with_state(func() -> String:
		var mode: int = MinigameSettings.mode()
		var blocked: bool = RoverController.input_blocked
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var root: Window = GameState.get_tree().root
		var page := TamingUI.new()
		root.add_child(page)
		page.set_process(false)
		page._bar = TamingBar.new(style, 0)
		for i: int in 3:
			await root.get_tree().process_frame
		var why: Variant = await check.call(page, root)
		page.close()
		MinigameSettings.set_mode(mode)
		if RoverController.input_blocked != blocked:
			return "The controls stayed blocked."
		return why if why is String else "The page test stopped early.")


func test_rollover_presses_and_stick_answers() -> String:
	return await _on_page("cobalt_sentinel", func(page: TamingUI, root: Window) -> String:
		var got: Array[int] = []
		var echo: InputEventKey = _key(KEY_LEFT, true)
		echo.echo = true
		# Right goes down before left is up, then left again before right is up.
		for event: InputEvent in [_key(KEY_LEFT, true), echo, _key(KEY_RIGHT, true), _key(KEY_LEFT, false), _key(KEY_LEFT, true), _key(KEY_RIGHT, false), _key(KEY_LEFT, false)]:
			page._tap = -1
			root.push_input(event, true)
			got.append(page._tap)
		if got != [0, -1, 1, -1, 0, -1, -1]:
			return "Rollover presses gave %s." % [got]
		got.clear()
		for lean: float in [0.4, 0.8, 1.0, 0.5, 0.9, 0.1, -0.9, -1.0, 0.9, 0.0, 0.7]:
			var stick := InputEventJoypadMotion.new()
			stick.axis = JOY_AXIS_LEFT_X
			stick.axis_value = lean
			page._tap = -1
			root.push_input(stick, true)
			got.append(page._tap)
		if got != [-1, 1, -1, -1, -1, -1, 0, -1, -1, -1, 1]:
			return "Stick flicks gave %s." % [got]
		page._stick = 1
		page._tap = -1
		var held := InputEventJoypadMotion.new()
		held.axis = JOY_AXIS_LEFT_X
		held.axis_value = 1
		root.push_input(held, true)
		if page._tap != -1 or not page._track.has_focus():
			return "A stick held from before answered."
		page._show_result("Done", true)
		root.push_input(held, true)
		return "" if page._title.text != "Pets" and page._stick == 1 else "The stick still played after the round.")


func test_mouse_and_key_hold_apart() -> String:
	return await _on_page("goat", func(page: TamingUI, root: Window) -> String:
		var at: Vector2 = page._track.get_global_rect().get_center()
		var pulled: Array[bool] = []
		for event: InputEvent in [_key(KEY_ENTER, true), _click(at, true), _click(at, false), _key(KEY_ENTER, false),
				_click(at, true), _key(KEY_ENTER, true), _key(KEY_ENTER, false), _click(at, false)]:
			root.push_input(event, true)
			page._bar.marker = 0.5
			page._process(0.01)
			pulled.append(page._bar.marker > 0.5)
		return "" if pulled == [true, true, true, false, true, true, true, false] else "Holds mixed: %s" % [pulled])


func test_cues_fit_and_follow_the_window() -> String:
	return await _on_page("hen", func(page: TamingUI, root: Window) -> String:
		var size: Vector2i = root.size
		var scale: float = root.content_scale_factor
		var why: String = ""
		for shape: Array in [[Vector2i(1280, 720), 1.25], [Vector2i(1024, 576), 1.25], [Vector2i(1280, 720), 1.0]]:
			root.size = shape[0]
			root.content_scale_factor = shape[1]
			for style: String in ["hen", "goat", "rabbit", "cobalt_sentinel", "play", "rare"]:
				page._bar = TamingBar.new(style, 0, true)
				page._title.text = TamingUI.TITLES[style]
				var longest: String = TamingUI.WARNING_TEXT
				while not page._bar.finished:
					page._bar.step(0.1, false)
					if not page._bar.finished and page._cue().length() > longest.length():
						longest = page._cue()
				page._hint.text = longest
				for i: int in 4:
					await root.get_tree().process_frame
				var rect: Rect2 = page._panel.get_global_rect()
				var edge: float = page.size.x * FieldPhoneHUD.left_anchor(page.size)
				var text: Rect2 = page._hint.get_global_rect()
				if rect.position.y < 0 or rect.position.x < 0 or rect.end.x > edge + 1 or rect.end.y > page.size.y - 110 \
						or not rect.encloses(text) or text.size.y + 1 < page._hint.get_line_count() * page._hint.get_line_height() \
						or page._track.get_global_rect().intersects(text):
					why = "%s at %s does not fit: %s, text %s, edge %s." % [style, shape, rect, text, edge]
		root.size = size
		root.content_scale_factor = scale
		return why)


func test_the_page_retries_the_same_score_without_canceling() -> String:
	return await Pages.new()._with_state(func() -> String:
		var saved: Callable = FarmCommands.remote
		var calls: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
			calls.append([action, args])
			if action == &"tame_cancel":
				return ""
			return {"ok": false, "wait_ms": 1} if calls.size() == 1 else {"ok": true, "words": "Home!"}
		var page := TamingUI.new()
		GameState.get_tree().root.add_child(page)
		page._pending = true
		await page._finish(900)
		var words := page._hint.text
		page.close()
		FarmCommands.remote = saved
		return "" if words == "Home!" and calls == [[&"tame_finish", [900]], [&"tame_finish", [900]]] else "Bad retry: %s" % [calls])


## Off sends its score only once the first step is answered.
func test_off_waits_for_the_first_step() -> String:
	for refusal: String in ["", "That turn is over."]:
		var why: String = await Pages.new()._with_state(func() -> String:
			var saved: Callable = FarmCommands.remote
			var mode: int = MinigameSettings.mode()
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
			GameState.player_places[ME] = [ZonePresence.DOME, 0]
			FarmCommands.guest = true
			var calls: Array[StringName] = []
			FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
				calls.append(action)
				if action == &"tame_step":
					await reply_ready
					return refusal
				return "" if action == &"tame_cancel" else {"ok": true, "style": "cobalt_sentinel", "rich": false, "words": "Home!"}
			var page := TamingUI.new()
			GameState.get_tree().root.add_child(page)
			page.start("cobalt_sentinel", "tame")
			page._process(0.1)
			var early: Array = calls.duplicate()
			reply_ready.emit()
			var words: String = page._hint.text
			page.close()
			FarmCommands.remote = saved
			MinigameSettings.set_mode(mode)
			var good: bool = calls.has(&"tame_finish") == (refusal == "") and words == ("Home!" if refusal == "" else refusal)
			return "" if good and early == [&"tame_start", &"tame_step"] and not FarmCommands._waiting else "Off sent %s, then %s: %s" % [early, calls, words])
		if why != "":
			return why
	return ""


func test_leaving_gives_back_only_turns_not_begun() -> String:
	return _case(func(farm: Farm) -> String:
		farm._ensure_animal_state("dome_goat").trust = 3
		farm.player_skill_xp[PAL] = {"taming": farm.xp_for_level(50)}
		var at: Vector3 = WildAnimals.HOME_SPOTS[farm.animal_group("dome_goat").home_kind]
		farm.walkers_node.out[PAL] = [at.x, 0.0, at.z, 0.0, 0.0]
		var start: int = farm.credits
		if not farm.tame_start("hen", "tame", 0).ok or farm.tame_step() != "":
			return "No first turn."
		var paid: int = farm.credits
		var other: Dictionary = farm.tame_start("goat", "tame", 0, PAL)
		if not other.ok or farm.credits >= paid or paid >= start:
			return "No second turn: %s" % [other]
		farm._clear_visits("")
		if farm.credits != paid or not farm._taming.is_empty() or not farm.walkers_node.pet_poses.is_empty():
			return "Clearing kept a fee: %d, not %d." % [farm.credits, paid]
		if farm._pet_day(PAL, "tame", "goat") != -1 or farm._pet_day(ME, "tame", "hen") != GameClock.get_day_index():
			return "The wrong day came back."
		return "")


func test_poses_clear_and_one_visit_leads() -> String:
	return _case(func(farm: Farm) -> String:
		var walkers: Node = farm.walkers_node
		farm.grant_pet("hen", "taming")
		farm.set_active_pet("hen")
		while TamingBar.rare(farm.world_seed, GameClock.get_day_index(), ME, "hen"):
			GameClock.elapsed_days += 1
		if not farm.tame_start("hen", "pat", 0).ok or not walkers.pet_poses.has(ME):
			return "No pat."
		farm._pet_record(ME).days[Pets.daily_key("pet", "hen")] = GameClock.get_day_index()
		if farm.tame_finish(750).ok or walkers.pet_poses.has(ME):
			return "A refused pat left its pose."
		walkers.pet_pose(PAL, "hen", "wait")
		walkers.pet_pose(ME, "hen", "home")
		walkers.pet_poses[ME].started += 50
		if PetMoment.lead(walkers.pet_poses, "hen") != walkers.pet_poses[PAL]:
			return "A greeting took the animal from a turn."
		walkers.pet_pose(PAL, "hen", "happy")
		walkers.pet_poses[PAL].started -= 500
		if PetMoment.lead(walkers.pet_poses, "hen") != walkers.pet_poses[ME] or PetMoment.lead(walkers.pet_poses, "goat") != null:
			return "The newest greeting must lead."
		walkers.pet_poses.clear()
		return "")


## Two greetings at one animal: it goes to the newer one and stays there.
func test_two_players_do_not_share_one_hen() -> String:
	return await Pages.new()._with_state(func() -> String:
		var world := WildAnimals.new()
		GameState.get_tree().root.add_child(world)
		world.set_process(false)
		var out: Dictionary = CoopWalkers.out.duplicate()
		CoopWalkers.out[ME] = [-22.0, 0.0, 10.0, 0.0, 0.0]
		CoopWalkers.out[PAL] = [-26.0, 0.0, 10.0, 0.0, 0.0]
		CoopWalkers.pet_pose(PAL, "hen", "wait")
		CoopWalkers.pet_pose(ME, "hen", "home")
		var alone := PetMoment.new(PAL, "hen", "wait", 0, false)
		var entry: Dictionary = world._groups.dome_hen.animals[0]
		for i: int in 60:
			world._process(0.1)
		var at: Vector3 = entry.node.position
		alone.approach(entry, 0.1)
		var apart: float = at.distance_to(entry.node.position)
		CoopWalkers.pet_pose(PAL, "hen", "")
		CoopWalkers.pet_pose(ME, "hen", "")
		CoopWalkers.out = out
		world.free()
		return "" if apart < 0.05 else "The hen was pulled %.2f m between two players." % apart)


## The dome tank only answers the sentinel's own visit.
func test_dome_ignores_a_farm_greeting() -> String:
	return await Pages.new()._with_state(func() -> String:
		var dome: Node = preload("res://scenes/dome_interior.tscn").instantiate()
		GameState.get_tree().root.add_child(dome)
		dome.set_process(false)
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		CoopWalkers.pet_pose(ME, "hen", "home")
		dome._visit_pets(0.1)
		var wrong: bool = dome._showing_pet
		CoopWalkers.pet_pose(ME, "cobalt_sentinel", "wait")
		dome._visit_pets(0.1)
		var right: bool = dome._showing_pet
		CoopWalkers.pet_pose(ME, "cobalt_sentinel", "")
		dome._visit_pets(0.1)
		dome.free()
		return "" if right and not wrong else "The tank spider answered the hen's visit.")


## A guest on the live link, standing by a hen that knows the farm. The host starts with 100 CR.
func _beside_the_hen(check: Callable) -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, guest: Node) -> String:
		var friend: String = guest.commands.state.local_player_id
		farm.walkers_node.out[friend] = [-22.0, 0.0, 10.0, 0.0, 0.0]
		farm.credits = 100
		farm._ensure_animal_state("dome_hen").trust = 1
		var why: Variant = check.call(net, farm, guest, friend)
		return why if why is String else "The live test stopped early.")


## Sends, and gives up on the answer before it can come. The host still gets the press.
func _lose(net: RefCounted, guest: Node, action: StringName, args: Array, arrived: Callable) -> Array:
	for link: Dictionary in net._host_end._links.values():
		link["tokens"] = 20.0
	var got: Array = []
	var wait_ms: int = guest.answer_timeout_ms
	guest.answer_timeout_ms = -1
	var ask: Callable = func() -> void: got.append(await guest.commands.remote.call(action, args))
	ask.call()
	guest.poll()
	guest.answer_timeout_ms = wait_ms
	# Only the host looks, so the late answer stays unread.
	var end: int = Time.get_ticks_msec() + 3000
	while not arrived.call() and Time.get_ticks_msec() < end:
		net._host_end.poll()
		guest._peer.poll()
		OS.delay_msec(1)
	return got


func test_a_lost_finish_is_asked_again_and_pays_once() -> String:
	return _beside_the_hen(func(net: RefCounted, farm: Farm, guest: Node, friend: String) -> String:
		if not net._send(guest, &"tame_start", ["hen", "tame", 0]).ok or net._send(guest, &"tame_step", []) != "":
			return "No turn."
		farm._taming[friend].started -= 12000
		var lost: Array = _lose(net, guest, &"tame_finish", [900], func() -> bool: return farm.owned_pets(friend).has("hen"))
		var xp: int = farm.skill_xp("taming", friend)
		if lost != [null]:
			return "The lost finish said %s." % [lost]
		if farm.credits != 98 or xp == 0 or not farm.owned_pets(friend).has("hen"):
			return "The first finish did not land."
		if not FarmCommands.asks_again(&"tame_finish") or guest._pressed_what.has(&"tame_finish"):
			return "The next finish would wait on the lost one."
		var second: Variant = net._send(guest, &"tame_finish", [900])
		if not second is Dictionary or second.ok or second.reason != "That turn is over.":
			return "The second finish got %s." % [second]
		return "" if farm.credits == 98 and farm.skill_xp("taming", friend) == xp else "Paid twice.")


func test_a_lost_start_gives_the_fee_and_day_back() -> String:
	return _beside_the_hen(func(net: RefCounted, farm: Farm, guest: Node, friend: String) -> String:
		_lose(net, guest, &"tame_start", ["hen", "tame", 0], func() -> bool: return farm._taming.has(friend))
		if farm.credits != 98 or farm._pet_day(friend, "tame", "hen") != GameClock.get_day_index():
			return "The start did not land."
		net._send(guest, &"tame_cancel", [])
		if farm.credits != 100 or farm._pet_day(friend, "tame", "hen") != -1 or farm._taming.has(friend):
			return "A lost start kept the fee or the day: %d CR." % farm.credits
		return "" if net._send(guest, &"tame_start", ["hen", "tame", 0]).ok else "No second try after a lost start.")


func test_disconnect_around_the_first_step() -> String:
	for begun: bool in [false, true]:
		var why: String = _beside_the_hen(func(net: RefCounted, farm: Farm, guest: Node, friend: String) -> String:
			if not net._send(guest, &"tame_start", ["hen", "tame", 0]).ok or (begun and net._send(guest, &"tame_step", []) != ""):
				return "No turn."
			guest.leave()
			if not net._both(func() -> bool: return not farm._taming.has(friend)):
				return "The turn outlived its player."
			if farm.walkers_node.pet_poses.has(friend):
				return "The pose outlived its player."
			return "" if farm.credits == (98 if begun else 100) else "%d CR after a drop, begun %s." % [farm.credits, begun])
		if why != "":
			return why
	return ""


func test_rover_and_bad_poses_on_the_link() -> String:
	return _beside_the_hen(func(net: RefCounted, farm: Farm, guest: Node, friend: String) -> String:
		var poses: Dictionary = guest.commands.walkers.pet_poses
		farm.walkers_node.out[ME] = [-22.0, 0.0, 10.0, 0.0, 0.0]
		farm.walkers_node.pet_pose(ME, "hen", "happy")
		if not net._both(func() -> bool: return poses.has(ME)):
			return "The guest never saw the greeting."
		farm.walkers_node._go_in(ME)
		if not net._both(func() -> bool: return not poses.has(ME)) or farm.walkers_node.pet_poses.has(ME):
			return "The greeting stayed after the ride."
		var kind: int = CoopSession.PET_TOLD
		for bad: Array in [[kind], [kind, ME, "hen", "wait", 0], [kind, ME, "hen", "wait", 0, 1], [kind, ME, "hen", "wait", 9, false],
				[kind, ME, "hen", "fly", 0, false], [kind, ME, "none", "wait", 0, false], [kind, 1, "hen", "wait", 0, false],
				[kind, ME, "hen", "wait", 0.0, false], [kind, ME, "hen", "wait", 0, false, -1],
				[kind, ME, "hen", "wait", 0, false, 32001], [kind, ME, "hen", "wait", 0, false, 1.5]]:
			if guest._guest_read(var_to_bytes(bad)) or not poses.is_empty():
				return "Took a bad pose: %s" % [bad]
		guest._guest_read(var_to_bytes([kind, "player_9", "hen", "wait", 0, false]))
		if not poses.is_empty():
			return "Took a stranger's pose."
		return "" if guest._guest_read(var_to_bytes([kind, ME, "hen", "wait", 0, false])) and poses.has(ME) else "Refused a good pose.")


func test_reload_and_lost_step_release_controls() -> String:
	return await Pages.new()._with_state(func() -> String:
		var blocked: bool = RoverController.input_blocked
		var saved: Callable = FarmCommands.remote
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(0)
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		FarmCommands.guest = true
		var calls: Array[StringName] = []
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			calls.append(action)
			if action == &"tame_step":
				return null
			if action == &"tame_cancel":
				return ""
			if action == &"tame_finish":
				await reply_ready
				return {"ok": true, "words": "Home!"}
			return {"ok": true, "style": "cobalt_sentinel", "rich": true}
		var page := TamingUI.new()
		GameState.get_tree().root.add_child(page)
		page.start("cobalt_sentinel", "tame")
		page._process(2.5)
		page._process(14.1)
		page._held = true
		GameState.farm_loaded.emit()
		reply_ready.emit()
		var ok: bool = page._closed and not page._held and page._result < 0 and RoverController.input_blocked == blocked
		ok = ok and not FarmCommands._waiting and calls == [&"tame_start", &"tame_step", &"tame_finish", &"tame_cancel"]
		FarmCommands.remote = saved
		MinigameSettings.set_mode(mode)
		return "" if ok else "Late result after loading: %s" % [calls])


## The page may wait 10 s for a lost first step before it asks for the finish.
func test_off_finish_after_a_lost_first_step() -> String:
	for late: bool in [false, true]:
		var why: String = await _beside_the_hen(func(net: RefCounted, farm: Farm, guest: Node, friend: String) -> String:
			if not net._send(guest, &"tame_start", ["hen", "tame", MinigameSettings.Mode.OFF]).ok:
				return "No turn."
			var lost: Array = _lose(net, guest, &"tame_step", [], func() -> bool: return farm._taming[friend].begun)
			if lost != [null] or not farm._taming[friend].begun:
				return "The lost step said %s." % [lost]
			farm._taming[friend].started -= 16000 if late else 11000
			var paid: Variant = net._send(guest, &"tame_finish", [MiningBar.OFF_SCORE])
			if not paid is Dictionary or paid.ok == late or farm.owned_pets(friend).has("hen") == late:
				return "Off %s got %s." % ["after 16 s" if late else "after 11 s", paid]
			return "")
		if why != "":
			return why
	return ""


func test_the_round_takes_focus_back_from_close() -> String:
	return await Pages.new()._with_state(func() -> String:
		var saved: Callable = FarmCommands.remote
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		GameState.player_places[ME] = [ZonePresence.DOME, 0]
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			if action != &"tame_start":
				return ""
			await reply_ready
			return {"ok": true, "style": "cobalt_sentinel", "rich": false}
		var page := TamingUI.new()
		GameState.get_tree().root.add_child(page)
		page.start("cobalt_sentinel", "tame")
		page._back.grab_focus()
		var moved: bool = page._back.has_focus()
		reply_ready.emit()
		var good: bool = moved and page._bar != null and page._track.has_focus()
		var warning: String = page._hint.text
		page.close()
		FarmCommands.remote = saved
		MinigameSettings.set_mode(mode)
		if not warning.contains("first cue") or not warning.contains("fee") or not warning.contains("today's try"):
			return "The warning must say when leaving costs the fee and try: " + warning
		return "" if good else "CLOSE kept the focus when the round began.")


func test_off_and_day_reactions() -> String:
	for row: Dictionary in DataManager.get_records(Pets.TABLE, "species"):
		var seen: Dictionary = {}
		for day: int in 4:
			seen[PetMoment.reaction(row.id, day)] = true
		if seen.size() < 4:
			return "Repeated pat for " + str(row.id)
	return _case(func(farm: Farm) -> String:
		if not farm.tame_start("hen", "tame", MinigameSettings.Mode.OFF).ok or farm.tame_step() != "":
			return "Could not use Off."
		if farm.tame_finish(850).ok or not farm.tame_finish(750).ok or farm.skill_xp("taming") != 50:
			return "Off must take only the fair score."
		return "")
