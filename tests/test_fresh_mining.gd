extends RefCounted

const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const ME: String = "player_1"
const Miner: GDScript = preload("res://tests/helpers/miner.gd")


func test_unlocks_runs_and_surprises() -> String:
	for level: int in range(1, 17):
		var open: Array[String] = MiningBar.styles(level)
		if open != ["steady", "crack", "rhythm", "pry"].slice(0, 1 + int(level >= 5) + int(level >= 10) + int(level >= 15)):
			return "Wrong styles at level %d." % level
		var memory: Dictionary = {}
		for i: int in 80:
			var node: Dictionary = {"kind": ["ore", "crystal", "ice"][i % 3], "min_level": level}
			if MiningBar.choose(node, level, false, memory) not in open or (level >= 5 and memory.run > 2):
				return "Locked or repeated style."
	var bag: Dictionary = {}
	var seen: Dictionary = {}
	for i: int in MiningBar.SURPRISES.size():
		seen[MiningBar.surprise(bag)] = true
	return "" if seen.size() >= 8 and seen.size() == MiningBar.SURPRISES.size() else "Repeated surprise."


func test_daily_shine_and_extra_pieces() -> String:
	var count: int = 0
	var total: int = 0
	for rows: Array in HandMining.NODES.values():
		for row: Dictionary in rows:
			for world: int in 20:
				for day: int in 100:
					count += int(MiningBar.special(world, day, row))
					total += 1
	var share: float = float(count) / total
	print("Special share ", share)
	if absf(share - 0.06) > 0.005 or MiningBar.special(0, 0, {"kind": "green"}):
		return "Wrong special rate."
	for level: int in [5, 20, 40, 60]:
		var base: float = 0
		var extra: float = 0
		for rows: Array in HandMining.NODES.values():
			for row: Dictionary in rows:
				if row.min_level <= level:
					base += float(row.count) / row.respawn_days
					extra += 0.06 * ceili(row.count * 0.5) / row.respawn_days
		print("Level ", level, " base ", base, " extra ", extra, " percent ", 100 * extra / base)
		if extra >= base * 0.1:
			return "Too many pieces."
	return ""


## Aim by the visible distance, with up to four frames of delay at 120 Hz.
func _play(kind: String, mode: int, rng: RandomNumberGenerator) -> float:
	if mode == MinigameSettings.Mode.OFF:
		return MiningBar.OFF_SCORE / 10.0
	var bar := MiningBar.new(kind, mode)
	var delay: int = rng.randi_range(0, 4)
	for frame: int in 970:
		var hit: bool = bar.gap() <= bar.pace / 120.0 and bar.index == bar.scores.size()
		if hit:
			delay -= 1
		var tap: bool = hit and delay < 0
		bar.step(1.0 / 120, tap or (kind == "pry" and not bar.leaning))
		if tap:
			delay = rng.randi_range(0, 4)
		if bar.finished:
			if frame < 359 or frame > 960:
				return -10000
			return bar.result() / 10.0
	return -10000


func test_simulated_miner_each_setting() -> String:
	var rng := RandomNumberGenerator.new()
	for mode: int in MinigameSettings.Mode.values():
		var means: Dictionary = {}
		for kind: String in MiningBar.STYLES:
			rng.seed = 790
			var total: float = 0
			for trial: int in 100:
				total += _play(kind, mode, rng)
			means[kind] = total / 100
			if means[kind] < 60 or absf(means[kind] - means.steady) > 10:
				return "Quality drift %s." % means
		print("Mining mode ", mode, " means ", means)
	var bar := MiningBar.new("special")
	bar.step(6, false)
	if bar.result() != 0:
		return "Impossible to miss."
	bar = MiningBar.new("pry")
	bar.step(0, true)
	bar.step(bar.target(), false, true)
	bar.step(2, false)
	return "" if bar.result() == 1000 else "Release missed."


func _place_miner(farm: Farm, who: String, area: WalkArea, row: Dictionary) -> void:
	var at: Vector3 = area.cell_to_world(row.cell)
	farm.walkers_node.in_area[who] = {"area": area.id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _host_case(check: Callable, special: bool = false) -> String:
	var farm: Farm = Farm.new()
	farm.build_registry()
	farm.set_world_seed(790)
	farm.local_player_id = ME
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.walkers_node.farm = farm
	var previous: Node = FarmCommands.state
	var walkers: Node = FarmCommands.walkers
	var guest: bool = FarmCommands.guest
	var day: float = GameClock.elapsed_days
	FarmCommands.state = farm
	FarmCommands.walkers = farm.walkers_node
	FarmCommands.guest = false
	var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
	var seam: Dictionary = area.node_in("stone_seam")
	_place_miner(farm, ME, area, seam)
	var problem: String = "Could not find a matching seam day."
	for candidate: int in range(1, 501):
		if MiningBar.special(farm.world_seed, candidate, seam) == special:
			GameClock.elapsed_days = candidate + 0.5
			problem = check.call(farm, seam)
			break
	GameClock.elapsed_days = day
	FarmCommands.guest = guest
	FarmCommands.walkers = walkers
	FarmCommands.state = previous
	farm.walkers_node.free()
	farm.free()
	return problem


func _start_seam(who: String = ME, off: bool = false) -> Dictionary:
	return FarmCommands.execute(who, &"mine_start", [MineCrawl.ID, "stone_seam", MinigameSettings.Mode.OFF if off else 0])


func _finish_seam(farm: Farm, quality: int, who: String = ME, age: int = 5300) -> Dictionary:
	if farm._mining.has(who):
		farm._mining[who].started = Time.get_ticks_msec() - age
	return FarmCommands.execute(who, &"mine_finish", [quality])


func test_host_rejects_invalid_swings_and_pays_one_miner() -> String:
	return _host_case(_race_seam)


func _race_seam(farm: Farm, seam: Dictionary) -> String:
	var first: Dictionary = _start_seam()
	if not first.ok or first.style not in ["steady", "crack", "rhythm", "pry"]:
		return "Unexpected ordinary start %s" % first
	farm._mining[ME].started = Time.get_ticks_msec() - 5300
	var retry: Dictionary = _start_seam()
	if not retry.ok or retry.style != first.style or FarmCommands.execute(ME, &"mine_finish", [850]).ok:
		return "Restart rerolled the style or kept the previous timer."
	if not _start_seam().ok or _finish_seam(farm, 850, ME, 120000).ok:
		return "Expired swing accepted or restart refused."
	for args: Array in [["850"], [850, "special"], [-1], [1001]]:
		if not _start_seam().ok:
			return "Could not start before forged finish."
		farm._mining[ME].started = Time.get_ticks_msec() - 5300
		var refusal: Dictionary = FarmCommands.execute(ME, &"mine_finish", args)
		if refusal.ok or refusal.reason == "":
			return "Accepted forged finish %s" % [args]
	if not _start_seam().ok or FarmCommands.execute(ME, &"mine_cancel", []) != "" or _finish_seam(farm, 850).ok:
		return "Cancellation failed."
	_place_miner(farm, "player_2", WalkArea.get_area(MineCrawl.ID), seam)
	if not _start_seam().ok or not _start_seam("player_2").ok or farm.stone != 0:
		return "Both miners should be able to start without payment."
	if not _finish_seam(farm, 0, "player_2").ok or _finish_seam(farm, 0).ok or _finish_seam(farm, 0, "player_2").ok:
		return "Only the first finish should succeed."
	if farm.stone != seam.count or farm.skill_xp("hand_mining", ME) != 0:
		return "Repeated payment or XP awarded to the loser."
	return ""


func test_powered_greenhouse_plant_stays_a_plain_harvest() -> String:
	return _host_case(_check_plant)


func _check_plant(farm: Farm, _seam: Dictionary) -> String:
	var area: WalkArea = WalkArea.get_area(ColonyRuin.UPPER_ID)
	farm.walk_areas[area.id] = {"breakers": ["greenhouse"]}
	_place_miner(farm, ME, area, area.node_in("lettuce"))
	if FarmCommands.execute(ME, &"mine_start", [area.id, "lettuce", 0]).ok or farm._mining.has(ME):
		return "Started a mining bar on lettuce."
	return FarmCommands.execute(ME, &"walk_mine_node", [area.id, "lettuce"])


func test_plain_harvest_cannot_take_a_deposit_with_a_game() -> String:
	for special: bool in [false, true]:
		for reserved: bool in [false, true]:
			var problem: String = _host_case(_check_bypass.bind(special, reserved), special)
			if problem != "":
				return "Special %s, reserved %s: %s" % [special, reserved, problem]
	return ""


func _check_bypass(farm: Farm, seam: Dictionary, special: bool, reserved: bool) -> String:
	var miner: String = "player_2" if reserved else ME
	_place_miner(farm, miner, WalkArea.get_area(MineCrawl.ID), seam)
	if reserved and not _start_seam(miner).ok:
		return "Could not start."
	if FarmCommands.execute(ME, &"walk_mine_node", [MineCrawl.ID, seam.id]) != "Start a swing to mine this deposit.":
		return "Skipped the game."
	if farm.stone != 0 or farm.skill_xp("hand_mining", ME) != 0 or farm.walk_area_state(MineCrawl.ID).node_taken_days.has(seam.id):
		return "The refusal took the deposit."
	if not reserved and not _start_seam(miner).ok:
		return "The refusal blocked the game."
	if not _finish_seam(farm, 700, miner).ok or farm.stone != seam.count + int(special):
		return "The round lost its pay."
	return "" if farm.fish_paid.get(miner, {}).has("mine_ore") == special else "Wrong notebook entry."


func test_leaving_or_cancelling_frees_the_deposit() -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
		var seam: Dictionary = area.node_in("stone_seam")
		var args: Array = [area.id, seam.id, 0]
		for leave: bool in [false, true]:
			_place_miner(farm, who, area, seam)
			if not net._send(guest, &"mine_start", args).ok or not farm._mining.has(who):
				return "Could not start."
			if leave:
				farm._walkers().leave_area(who)
			else:
				net._send(guest, &"mine_cancel", [])
			if farm._mining.has(who) or farm.walk_area_state(area.id).node_taken_days.has(seam.id):
				return "The round stayed behind."
		return "" if Miner.mine(farm, area.id, seam.id, ME) == "" and farm.stone == seam.count else "The deposit was not free.")


func test_host_rewards_against_plain_seam() -> String:
	for mode: String in ["ordinary", "special", "off", "mastered"]:
		var scores: Array = {"ordinary": [0, 700, 850], "special": [699, 700], "off": [750], "mastered": [0]}[mode]
		for score: int in scores:
			var problem: String = _host_case(_check_reward.bind(mode, score), mode == "special")
			if problem != "":
				return "%s %d %s" % [mode, score, problem]
	return ""


func _check_reward(farm: Farm, seam: Dictionary, mode: String, score: int) -> String:
	if mode == "mastered":
		farm.add_skill_xp(ME, "hand_mining", farm.xp_for_level(30))
	var before: int = farm.skill_xp("hand_mining", ME)
	var reason: String = Miner.mine(farm, MineCrawl.ID, seam.id, ME)
	var base: int = farm.skill_xp("hand_mining", ME) - before
	if reason != "" or base != 25 or farm.stone != seam.count:
		return "Plain mining failed %s" % reason
	farm.walk_areas.erase(MineCrawl.ID)
	var start: Dictionary = _start_seam(ME, mode == "off")
	if not start.ok or (mode == "mastered" and start.style != "plain") or (mode == "special" and start.style != "special"):
		return "Incorrect start %s" % start
	var finish: Dictionary = _finish_seam(farm, score, ME, 10 if mode in ["off", "mastered"] else 5300)
	var bonus: int = 3 if score == 850 else 0
	var extra: int = int(mode == "special" and score >= 700)
	if not finish.ok or farm.stone != 2 * seam.count + extra or farm.skill_xp("hand_mining", ME) != before + 2 * base + bonus:
		return "Incorrect payout %s with %d stone and %d XP" % [finish, farm.stone, farm.skill_xp("hand_mining", ME) - before - base]
	return ""


func test_special_survives_cancelling_and_mastering() -> String:
	return _host_case(_same_shine, true)


func _same_shine(farm: Farm, seam: Dictionary) -> String:
	farm.add_skill_xp(ME, "hand_mining", farm.xp_for_level(40))
	_place_miner(farm, "player_2", WalkArea.get_area(MineCrawl.ID), seam)
	for who: String in [ME, "player_2", ME]:
		var reply: Dictionary = _start_seam(who)
		if not reply.ok or reply.style != "special":
			return "Special changed."
		farm.mine_cancel(who)
	if not _start_seam().ok or not _finish_seam(farm, 700).ok:
		return "Special lost."
	var notes: Array[Dictionary] = Notebook.sections(Notebook.FISH, farm, ME)
	if notes.back().title != "INSIDE THE ROCK" or notes.back().rows.size() != 1:
		return "Missing notebook entry."
	return ""


func test_location_types_and_style_are_checked() -> String:
	return _host_case(_forgeries)


func _forgeries(farm: Farm, _seam: Dictionary) -> String:
	for args: Array in [[0, "stone_seam", 0], ["?", "?", 0], [MineCrawl.ID, "?", 0], [MineCrawl.ID, "stone_seam", 99], [MineCrawl.ID, "stone_seam", false]]:
		if FarmCommands.execute(ME, &"mine_start", args).ok:
			return "Bad request accepted."
	if not _start_seam().ok:
		return "Valid start refused."
	farm._mining[ME].style = "unknown"
	if _finish_seam(farm, 900).ok or not _start_seam().ok:
		return "Unknown style accepted."
	farm.walkers_node.in_area[ME].pose[0] += 40.0
	if _finish_seam(farm, 900).ok or _start_seam().ok or farm.stone != 0:
		return "Mined from too far away."
	return ""


const Pages: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func _tap(page: MiningUI, device: String) -> void:
	var event: InputEvent
	if device == "mouse":
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = page._track.get_global_rect().get_center()
		mouse.pressed = true
		event = mouse
	elif device == "pad":
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = true
		event = pad
	else:
		var key := InputEventKey.new()
		key.keycode = KEY_E
		key.physical_keycode = KEY_E
		key.pressed = true
		event = key
	page._input(event)
	page._process(0)
	event.set("pressed", false)
	page._input(event)
	page._process(0)


func test_all_steps_beside_phone_and_lost_answers() -> String:
	return await Pages.new()._with_state(_pages)


func _pages() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var size: Vector2i = root.size
	var scale: float = root.content_scale_factor
	root.size = Vector2i(1024, 576)
	root.content_scale_factor = 1.25
	var away: bool = GameSettings.put_away()
	if away: GameSettings.toggle_phone()
	var phone: FieldPhoneHUD = preload("res://ui/field_phone_hud.tscn").instantiate()
	root.add_child(phone)
	var blocked: bool = RoverController.input_blocked
	var saved: Callable = FarmCommands.remote
	var calls: Array[StringName] = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		calls.append(action)
		return "" if action == &"mine_cancel" else null
	var why: String = ""
	var room := WalkAreaScene.new()
	room.area = WalkArea.get_area(MineCrawl.ID)
	var page := MiningUI.new()
	root.add_child(page)
	var ask: bool = MinigameSettings.ask_before_quick()
	MinigameSettings.set_ask_before_quick(false)
	page.start(room, room.area.nodes[0])
	MinigameSettings.set_ask_before_quick(ask)
	if not page._closed or calls != [&"mine_start", &"mine_cancel"]:
		why = "Lost start."
	room.free()
	for device: String in ["mouse", "pad", "key"]:
		for style: String in MiningBar.STYLES:
			calls.clear()
			page = MiningUI.new()
			root.add_child(page)
			page.set_process(false)
			page._pending = true
			page._begin(style, MinigameSettings.Mode.STANDARD)
			var bar: MiningBar = page._bar
			for beat: int in MiningBar.BEATS[style].size():
				for frame: int in 2:
					await root.get_tree().process_frame
				var rect: Rect2 = page._panel.get_global_rect()
				if rect.intersects(phone.get_global_rect()) or not page.get_global_rect().encloses(rect) or phone.put_away:
					why = "Panel %s beside phone %s" % [rect, phone.get_global_rect()]
				if style == "pry":
					_tap(page, device)
				page._process(bar.gap())
				_tap(page, device)
				page._process(bar.duration() - bar.elapsed + 0.001)
			if not bar.finished or bar.result() != 1000:
				why = "Missed %s by %s." % [style, device]
			if not page._closed or calls != [&"mine_finish", &"mine_cancel"] or RoverController.input_blocked != blocked:
				why = "Lost finish left controls blocked."
	phone.free()
	if away: GameSettings.toggle_phone()
	FarmCommands.remote = saved
	root.size = size
	root.content_scale_factor = scale
	return why


func test_swing_split_still_pose_and_cleanup() -> String:
	var prior: bool = GameSettings.reduced_effects()
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var model := WalkerModel.new(ME)
	root.add_child(model)
	var why: String = ""
	for reduced: bool in [false, true]:
		GameSettings.set_reduced_effects(reduced)
		var effect := MiningEffects.new()
		root.add_child(effect)
		effect.begin(model, "split", "ore", Vector3.FORWARD)
		effect._process(0.2)
		var arm: Transform3D = model._arms[1].transform
		effect._process(0.32)
		if not model._pick.visible or reduced != arm.is_equal_approx(model._arms[1].transform):
			why = "Wrong pick pose."
		if effect.skip() or not effect.piece.visible or effect.halves.size() != 2:
			why = "Missing split or skipped too soon."
		effect._process(0.6)
		if not effect.skip() or model._pick.visible or effect.visible:
			why = "Pick or split left behind."
		effect.free()
	model.free()
	GameSettings.set_reduced_effects(prior)
	return why


func test_close_at_each_beat_restores_controls() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var blocked: bool = RoverController.input_blocked
	for style: String in MiningBar.STYLES:
		for i: int in MiningBar.BEATS[style].size():
			var page := MiningUI.new()
			root.add_child(page)
			page._begin(style, MinigameSettings.Mode.STANDARD)
			for beat: int in i:
				page._process(page._bar.duration())
			var back := InputEventJoypadButton.new()
			back.button_index = JOY_BUTTON_B
			back.pressed = true
			page._input(back)
			if not page._closed or RoverController.input_blocked != blocked or page.visible:
				return "Could not close %s at step %d." % [style, i]
	return ""


func test_live_guest_sees_both_picks_and_one_payment() -> String:
	var net: RefCounted = preload("res://tests/test_pucker_coop.gd").new()
	return net._play(func(farm: Farm, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var area: WalkArea = WalkArea.get_area(MineCrawl.ID)
		var seam: Dictionary = area.node_in("stone_seam")
		var phases: Array[String] = []
		guest.commands.walkers.pick_shown.connect(func(id: String, room: String, node: String, phase: String, _mode: int) -> void:
			if room == area.id and node == seam.id:
				phases.append(id + phase))
		for miner: String in [ME, who]:
			_place_miner(farm, miner, area, seam)
		var args: Array = [area.id, seam.id, 0]
		var host: Dictionary = net._host_end.commands.execute(ME, &"mine_start", args)
		var start: Variant = net._send(guest, &"mine_start", args)
		if not host.ok or not start is Dictionary or not start.ok or start.style != host.style:
			return "The two screens did not see the same seam."
		for miner: String in [ME, who]:
			farm._mining[miner].started -= 5300
		var paid: Variant = net._send(guest, &"mine_finish", [0])
		if not paid is Dictionary or not paid.ok or farm.mine_finish(900, ME).ok:
			return "The guest should have won the race."
		if not net._both(func() -> bool: return phases.size() == 4 and guest.commands.state.stone == farm.stone):
			return "The guest missed a pose or payment. %s" % [phases]
		var hit: String = "split" if host.style == "special" else "hit"
		return "" if phases == [ME + host.style, who + host.style, who + hit, ME] else "Wrong poses %s" % [phases])


func test_each_clock_and_difficulty() -> String:
	for style: String in MiningBar.STYLES:
		var standard := MiningBar.new(style)
		var relaxed := MiningBar.new(style, MinigameSettings.Mode.RELAXED)
		var sharp := MiningBar.new(style, MinigameSettings.Mode.SHARP)
		if relaxed.window <= standard.window or relaxed.pace >= standard.pace or sharp.window >= standard.window:
			return "Wrong difficulty for " + style
		for mode: int in [0, 1, 2]:
			var total: float = 0
			for beat: float in MiningBar.BEATS[style]:
				total += beat
			var ms: int = roundi(total * 1000 / MinigameSettings.speed_factor(mode))
			if not MiningBar.in_time(style, ms, mode) or MiningBar.in_time(style, ms - 150, mode) or MiningBar.in_time(style, ms + 3400, mode):
				return "Wrong clock for " + style
	return ""


signal delayed


func test_load_or_close_ignores_late_start_and_finish() -> String:
	return await Pages.new()._with_state(func() -> String:
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var room := WalkAreaScene.new()
		room.area = WalkArea.get_area(MineCrawl.ID)
		var saved: Callable = FarmCommands.remote
		var blocked: bool = RoverController.input_blocked
		var why: String = ""
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
			if action == &"mine_cancel":
				return ""
			await delayed
			return {"ok": true, "style": "steady", "count": 2}
		for finish: bool in [false, true]:
			var page := MiningUI.new()
			root.add_child(page)
			if finish:
				page._pending = true
				page._finish(900)
				GameState.farm_loaded.emit()
			else:
				page._scene = room
				page._node = room.area.nodes[0]
				page._start_mine()
				page.close()
			delayed.emit()
			if not page._closed or page._bar != null or RoverController.input_blocked != blocked or FarmCommands._waiting:
				why = "A late answer kept the controls."
		room.free()
		FarmCommands.remote = saved
		return why)
