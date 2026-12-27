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
		page._process(1.7)
		page._process(14.1)
		page._held = true
		GameState.farm_loaded.emit()
		reply_ready.emit()
		var ok: bool = page._closed and not page._held and page._result < 0 and RoverController.input_blocked == blocked
		ok = ok and not FarmCommands._waiting and calls == [&"tame_start", &"tame_step", &"tame_finish", &"tame_cancel"]
		FarmCommands.remote = saved
		MinigameSettings.set_mode(mode)
		return "" if ok else "Late result after loading: %s" % [calls])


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
