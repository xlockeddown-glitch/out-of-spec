extends "res://tests/coop_farm.gd"

signal delayed_reply

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Buttons := preload("res://tests/test_mug_trays.gd")

func test_00_sites() -> String:
	# Keep the original sweep's fixed scene and twenty-day pins, including all three scatters.
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var old := Eggs.new()
	for world: int in range(39) + [384]:
		GameState.world_seed = world
		PathNetwork.reset()
		BigScatter.reset()
		MapFillNear.reset()
		FarmBorders.forget_layout()
		old._layout(world, 0)
		var marks := []
		var scatter := old._scatter(world)
		for day: int in 20:
			var before := old._layout(world, day)
			var nests := _nests(day)
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var sites := FrostZippers.spots(world, day)
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls]:
				return "Frost changed the warm morning."
			var finds: Array[Dictionary] = before[0].finds + before[1].finds
			var count := 0
			for slot: int in FrostZippers.COUNT:
				var at := FrostZippers.place(GameState, slot, day)
				if not at.is_finite():
					continue
				count += 1
				if Terrain.cell_at(at) not in SurveyNails.paths(GameState) or Terrain.water_depth_m(at, true) > 0 or BiomeData.on_road(at):
					return "Unreachable frost, water or road at %s." % at
				if not clear_spot(at, world, finds, before[0].homes) or DrawnPaths.on_drawn_path(at, 0.9):
					return "Blocked ground at %s." % at
				for group: Array in [before[2], before[3], before[4], before[5], nests]:
					if group.any(func(p: Vector2) -> bool: return at.distance_to(p) < 3):
						return "Frost hides an older prompt at %s." % at
				for leg: Array in FrostZippers._traffic:
					if Geometry2D.get_closest_point_to_segment(at, leg[0], leg[1]).distance_to(at) < leg[2]:
						return "Frost on a walk or lane at %s." % at
				if sites.count(at) != 1 or sites.any(func(p: Vector2) -> bool: return p != at and p.distance_to(at) < 7):
					return "Crowded frost."
			if count < 3 or count > 5:
				return "Seed %d, day %d gave %d patches." % [world, day, count]
			if day == 7:
				FrostZippers._day = []
				SurveyNails._bands_key = []
				SurveyNails._spots_key = []
				KnockStones._key = []
				Forage._sites.clear()
				if FrostZippers.spots(world, day) != sites:
					return "Cold ground moved the frost."
			if before != old._layout(world, day) or nests != _nests(day):
				return "Frost moved a find or a nest."
			marks.append(hash(before))
		marks.append(hash(old._scatter(world)))
		if scatter != old._scatter(world) or hash(marks) != Eggs.BEFORE[mini(39, world)]:
			return "Changed older ground on seed %d." % world
		print("Frost through seed ", world)
	return ""

func _nests(day: int) -> Array[Vector2]:
	var sites: Array[Vector2] = []
	for slot: int in EggRuns.COUNT:
		sites.append(EggRuns.place(GameState, slot, day))
	return sites

func test_view() -> String:
	var clock := GameClock.elapsed_days
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12)
	var view := FrostZippersView.new()
	GameState.get_tree().root.add_child(view)
	var problem := _patches(view)
	view.free()
	GameState.frost_zippers = {}
	CoopWalkers.out.assign(out)
	GameClock.elapsed_days = clock
	return problem

func _patches(view: FrostZippersView) -> String:
	var at := FrostZippers.place(GameState, 0, 3)
	CoopWalkers.stand(ME, ForageView._ground(at))
	if view.left.get(0) != at or view.target().get("frost") != 0 or view.target().get("at") != ForageView._ground(at):
		return "Missing patch or prompt."
	var patch := view._patches[0]
	var before := patch.mesh
	GameState.frost_zippers = {"day": 3, "done": {ME: [0]}}
	GameState.frost_zippers_changed.emit()
	if 0 in view.left or view.target() or not patch.visible or not patch.mesh or not before or patch.mesh == before:
		return "Lifted frost kept its prompt or coil."
	var bare := patch.mesh
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	view._process(0.1)
	var next := FrostZippers.place(GameState, 0, 4)
	if view.day != 4 or view.left.get(0) != next or patch.position != ForageView._ground(next) or not patch.mesh or patch.mesh == bare:
		return "No fresh patch at dawn."
	# At the minimum spacing both prompts can reach only the exact midpoint.
	view.left.clear()
	view.left[0] = at - Vector2.RIGHT * 3.5
	view.left[1] = at + Vector2.RIGHT * 3.5
	if view.target().get("frost") != 0:
		return "Unstable tie between patches."
	CoopWalkers.stand(ME, ForageView._ground(at + Vector2.RIGHT * 0.1))
	if view.target().get("frost") != 1:
		return "Reached past the nearer patch."
	for kind: int in 3:
		var sizes := {}
		for tier: String in [""] + MugCall.TIERS:
			var mesh := RoundKit.made("zipper%d_%s" % [kind, tier], FrostZippersView._body.bind(kind, tier))
			if not mesh or mesh.get_surface_count() != 1:
				return "Missing frost mesh %d %s." % [kind, tier]
			sizes[tier] = mesh.surface_get_array_len(0)
		if sizes[""] >= sizes.common or sizes.rare <= sizes.common or sizes.legendary != sizes.common or sizes.uncommon != sizes.common:
			return "Wrong number of curls on patch %d." % kind
	for tier: String in MugCall.TIERS:
		var kit := RoundKit.new()
		FrostZippersView.curl(kit, Vector3.ZERO, tier)
		if not kit.mesh():
			return "No handheld curl for " + tier
	return ""

func test_forks() -> String:
	var counts := [0, 0, 0, 0]
	for day: int in 2500:
		for slot: int in FrostZippers.COUNT:
			counts[MugCall.TIERS.find(FrostPeel.rarity(41, day, slot))] += 1
	for tier: int in 4:
		if absi(counts[tier] - int(Fishing.rarity_weight(MugCall.TIERS[tier])) * 100) > 180:
			return "Wrong weights %s." % [counts]
	for world: int in range(39) + [384]:
		for day: int in 20:
			for slot: int in 4:
				var layers := 2 if FrostPeel.rarity(world, day, slot) == "rare" else 1
				for level: int in [1, 9, 10, 24, 25, 99]:
					for mode: int in 4:
						var path := FrostPeel.forks(world, day, slot, level, mode)
						var length: int = [9, 6, 12, 0][mode] + 3 * (int(level >= 10) + int(level >= 25))
						if path.size() != (0 if mode == 3 else length * layers) or path != FrostPeel.forks(world, day, slot, level, mode):
							return "The next look changed a ribbon or its length."
						var bits := int(mode != 3)
						for side: int in path:
							if side not in [0, 1]:
								return "No solid branch."
							bits = (bits << 1) | side
						if FrostPeel.picks(path) != bits:
							return "Lost a turn in the answer."
	return ""

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := FrostZippers.place(farm, 0, 3)
	if farm.frost_start(0, 3, 0).ok or farm.frost_start(0, 3, 0, "unknown").ok:
		return "Missing walker."
	w.stand(ME, ForageView._ground(at))
	w.lines[ME] = {}
	if farm.frost_start(0, 3, 0).ok or ME in farm._frost_turns:
		return "Peeled with full hands."
	w.lines.erase(ME)
	# Keep the live turn in reach so pruning cannot free the hands first.
	for game: Array in [[KnockStones, farm.knock_start, farm._knocking], [MugTrays, farm.mug_start, farm._mug_turns],
			[EggRuns, farm.egg_start, farm._egg_turns]]:
		var site: Vector2 = game[0].place(farm, 0, 3)
		var start: Callable = game[1]
		var turns: Dictionary = game[2]
		w.stand(ME, ForageView._ground(site))
		if not start.call(0, 3, 3).ok:
			return "Could not start %s." % start.get_method()
		turns[ME].at = at
		w.stand(ME, ForageView._ground(at))
		if farm.frost_start(0, 3, 3).ok or ME not in turns:
			return "Peeled with full hands during %s." % start.get_method()
		farm.cancel_turn(ME)
		if not farm.frost_start(0, 3, 3).ok:
			return "Could not peel after cancel."
		farm._frost_turns[ME].at = site
		w.stand(ME, ForageView._ground(site))
		if start.call(0, 3, 3).ok or ME not in farm._frost_turns:
			return "Dropped a ribbon for %s." % start.get_method()
		farm.cancel_turn(ME)
	w.stand(ME, ForageView._ground(at))
	for ride: Array in [[w.riding, "rover_1"], [w.driving, true]]:
		var record: Dictionary = ride[0]
		record[ME] = ride[1]
		if farm.frost_start(0, 3, 0).ok:
			return "Peeled while riding."
		record.clear()
	# As with the stones, pressing on the trail steps the rider off.
	w.rolling[ME] = "trail"
	var stepped := farm.frost_start(0, 3, 0)
	if not stepped.ok or ME in w.rolling:
		return "Did not step off to peel."
	farm.frost_cancel(stepped.ticket)
	for bad: Array in [[-1, 3, 0], [4, 3, 0], [0, 2, 0], [0, 4, 0], [0, 3, 4]]:
		if farm.frost_start(bad[0], bad[1], bad[2]).ok:
			return "Invalid start %s." % [bad]
	for bad: Array in [[0, 3, 0, 0], [0, 3, 0, 42], [0, 3, 0, "-4"], [0, 3, 1.0]]:
		if FarmCommands.problem(&"frost_start", bad) == "":
			return "Invalid page %s." % [bad]
	var a := farm.frost_start(0, 3, 0, ME, -17)
	if not a.ok or not w.hands_busy(ME) or farm.fish_bite("farm_tank").ok:
		return "No turn or hands free."
	var first := farm._frost_turns[ME]
	var earliest: int = first.from
	var path := FrostPeel.forks(384, 3, 0, a.level, a.mode)
	var picks := FrostPeel.picks(path)
	first.until = Time.get_ticks_msec() + 500
	if farm.frost_start(0, 3, 3, ME, -18) != a or first.from != earliest or first.until <= earliest:
		return "Repeated start replaced the ticket, setting or timer."
	farm.frost_cancel(-17)
	if ME not in farm._frost_turns or farm.frost_finish(a.ticket, picks).ok:
		return "Late cancel or early finish."
	farm.frost_cancel(-18)
	var b := farm.frost_start(0, 3, 0)
	farm.frost_cancel(a.ticket)
	if not b.ok or b.ticket == a.ticket or farm._frost_turns[ME].from <= Time.get_ticks_msec():
		return "Old ticket survived or new one skipped the wait."
	farm._frost_turns[ME].from = 0
	for wrong: int in [0, -picks, picks >> 1, picks * 2, picks ^ 1]:
		if farm.frost_finish(b.ticket, wrong).ok or ME not in farm._frost_turns or farm.skill_xp("scavenging", ME):
			return "Bad answer paid or lost the turn."
	farm._frost_turns[ME].until = 0
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Expired hands."
	for why: String in ["walk", "ride", "dug", "gone", "day"]:
		w.stand(ME, ForageView._ground(at))
		b = farm.frost_start(0, 3, 3)
		if not b.ok:
			return "Could not start before " + why
		match why:
			"walk": w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
			"ride": w.riding[ME] = "rover_1"
			"dug": farm.dug[Terrain.cell_at(at)] = 1
			"gone": w.out.erase(ME)
			"day": GameClock.elapsed_days += 1
		if farm.frost_finish(b.ticket, 0).ok or w.hands_busy(ME):
			return "Paid or kept hands after " + why
		w.riding.clear()
		farm.dug.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12)
	b = farm.frost_start(0, 3, 0)
	farm._frost_turns[ME].from = 0
	var answer := farm.frost_finish(b.ticket, picks)
	if not answer.ok or answer.xp <= 0 or farm.frost_finish(b.ticket, picks) != answer or farm.skill_xp("scavenging", ME) != answer.xp or farm.frost_start(0, 3, 3).ok:
		return "Missing receipt or repeat payment."
	var other := FrostZippers.place(farm, 1, 3)
	farm.dug[Terrain.cell_at(at)] = 1
	var spare := FrostZippers.place(farm, 0, 3)
	if spare == at or not spare.is_finite() or FrostZippers.place(farm, 1, 3) != other:
		return "Digging moved another patch or lost a spare."
	var cell := Terrain.cell_at(spare)
	farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
	var last := FrostZippers.place(farm, 0, 3)
	if last.is_finite():
		farm.structures[Terrain.cell_at(last)] = {"kind": "shed", "rot": 0}
	return "Covered a crop or shed." if FrostZippers.place(farm, 0, 3).is_finite() else ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := FrostZippers.place(farm, 0, 7)
	var args := [0, 7, 0, -15]
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"frost_start", args).ok:
		return "Guest reached across the farm."
	farm.walkers_node.out.erase(who)
	if _ask(guest, &"frost_start", args).ok:
		return "Guest peeled after leaving the farm scene."
	for id: String in [ME, who]:
		_walk(id, at)
	guest.answer_timeout_ms = 150
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"frost_start", args).ok or who not in farm._frost_turns:
		return "No missing start."
	var held: Dictionary = farm._frost_turns[who]
	var a: Dictionary = _ask(guest, &"frost_start", args)
	if not a.ok or a.ticket != held.ticket:
		return "Lost start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen := []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "frost":
			seen.append([id, piece, phase]))
	watcher.join(LOCAL, _host_end.port())
	var pose := FrostZippers.pose_id(held)
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, pose, "peel"])):
		return "Late join missed the peel."
	for bad: String in ["", "01", "1.0", "-1", "frost", "57600"]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "frost", bad, "peel", 0])):
			return "Accepted a bad pose."
	var host := farm.frost_start(0, 7, 3, ME, -18)
	var picks := FrostPeel.picks(FrostPeel.forks(384, 7, 0, a.level, a.mode))
	args = [a.ticket, picks]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if not host.ok or _ask(guest, &"frost_finish", [host.ticket, 0]).ok or _ask(guest, &"frost_finish", [a.ticket, picks ^ 1]).ok:
		return "Accepted a foreign ticket or a guest miss."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"frost_finish", args).ok or who not in farm._frost_turns:
		return "Missing request paid."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"frost_finish", args).ok or who in farm._frost_turns:
		return "Missing answer left the turn open."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("scavenging", who)
	var receipt: Dictionary = _ask(guest, &"frost_finish", args)
	if not receipt.ok or xp <= 0 or xp != receipt.xp or xp != farm.skill_xp("scavenging", who):
		return "Replayed answer paid again or got lost."
	if not farm.frost_finish(host.ticket, 0).ok or farm.skill_xp("scavenging", ME) != xp:
		return "No separate host reward."
	if not _both(func() -> bool: return seen.has([ME, pose, "cheer"]) and seen.has([who, pose, "cheer"])):
		return "The lifts did not reach a friend."
	var lift: Dictionary = watcher.commands.walkers.gathering[who]
	if lift.find.at != at or lift.find.frost != FrostPeel.rarity(384, 7, 0):
		return "Wrong curl or place."
	var next := FrostZippers.place(farm, 1, 7)
	_walk(who, next)
	var b: Dictionary = _ask(guest, &"frost_start", [1, 7, 0, -19])
	if not b.ok or _ask(guest, &"frost_cancel", [-15]) != "" or who not in farm._frost_turns or _ask(guest, &"frost_finish", args).ok:
		return "Late page or old ticket disturbed the next turn."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Left with busy hands."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.frost_zippers != farm.frost_zippers:
		return "Missing ribbons on rejoin."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	if _ask(again, &"frost_start", [0, 7, 3]).ok:
		return "Rejoining paid twice."
	_walk(who, next)
	return "" if _ask(again, &"frost_start", [1, 7, 3]).ok else "New turn blocked after rejoin."

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.frost_zippers = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.frost_zippers != book:
		return "Lost ribbons."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), FrostZippers.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 1, {"day": 0.0, "done": {}}, {"day": -1, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}},
			{"day": day, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"unknown": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}, {"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.frost_zippers = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.frost_zippers = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.frost_zippers.done.is_empty():
		return "Future ribbons counted."
	data.erase("frost_zippers")
	if GameState.farm_from_dict(data) != "" or not GameState.frost_zippers.is_empty():
		return "Old save rejected."
	GameState.frost_zippers = book
	GameState.guest_ids["key"] = "player_2"
	GameState.frost_zippers.done["player_2"] = [1]
	GameState._frost_answers["player_2"] = {"ticket": 5}
	GameState._frost_turns["player_2"] = {"ticket": 7}
	var changes := []
	GameState.frost_zippers_changed.connect(func() -> void: changes.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if changes.size() != 1 or "player_2" in book.done or GameState._frost_turns or GameState._frost_answers:
		return "Forgotten guest kept frost."
	GameState.new_farm()
	return "" if GameState.frost_zippers.is_empty() else "Carried across farms."

func test_page() -> String:
	var root := GameState.get_tree().root
	var view := [root.content_scale_size, root.content_scale_factor, GameClock.paused, GameClock.elapsed_days]
	var clock := [GameClock._host_days, GameClock._host_limit]
	var old := [MinigameSettings.mode(), GameSettings.reduced_effects(), GameSettings.text_size(), GameSettings.sound_volume()]
	var out := CoopWalkers.out.duplicate(true)
	var blocked := RoverController.input_blocked
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	await root.get_tree().process_frame
	var problem := ""
	var host := {"hold": false, "sent": [], "replies": []}
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		if host.hold and host.wait_for == action:
			await delayed_reply
		if action == &"frost_start":
			if host.drop_start and host.sent.size() == 1:
				return null
			return {"ok": true, "ticket": 77, "mode": args[2], "level": 25}
		return host.replies.pop_front() if action == &"frost_finish" else ""
	for mode: int in 8:
		host.drop_start = mode == 3
		host.hold = mode >= 4
		host.wait_for = &"frost_finish" if mode == 7 else &"frost_start"
		host.sent.clear()
		host.replies = [null, {"ok": false, "reason": "A moment."}, {"ok": true, "ticket": 77, "xp": 10}]
		MinigameSettings.set_mode(mode % 4)
		GameSettings.set_reduced_effects(mode == 1)
		var page := await _open_page(root, [21, 1, 7, 3][mode % 4])
		if host.hold:
			page._process(0.1)
			match mode:
				4: Buttons.new()._press(page._back, "mouse")
				5:
					var esc := InputEventKey.new()
					esc.keycode = KEY_ESCAPE
					Buttons.new()._key(root, esc)
				6:
					var back := InputEventJoypadButton.new()
					back.button_index = JOY_BUTTON_B
					Buttons.new()._key(root, back)
				7:
					Buttons.new()._press(page._lift, "key")
					GameState.farm_loaded.emit()
			if not page._closed or not delayed_reply.has_connections() or [&"frost_cancel", [77 if mode == 7 else page._page_id]] not in host.sent:
				problem = "Pending page did not cancel."
			# Deliver a successful reply before the closed page is freed.
			host.replies = [{"ok": true, "ticket": 77, "xp": 8}]
			delayed_reply.emit()
			if page._end >= 0 or (mode != 7 and page._ticket):
				problem = "A late reply changed a closed page."
		else:
			problem = await _buttons(page, root, host)
		page.close()
		if RoverController.input_blocked != blocked:
			problem = "Kept input blocked."
		if problem:
			break
		await root.get_tree().process_frame
	if not problem:
		problem = await _replies(root, host, blocked)
	GameState.frost_zippers = {}
	FarmCommands.remote = Callable()
	FarmCommands.guest = false
	CoopWalkers.out.assign(out)
	root.content_scale_size = view[0]
	root.content_scale_factor = view[1]
	GameClock.paused = view[2]
	GameClock.elapsed_days = view[3]
	GameClock._host_days = clock[0]
	GameClock._host_limit = clock[1]
	MinigameSettings.set_mode(old[0])
	GameSettings.set_reduced_effects(old[1])
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	return problem

func _open_page(root: Window, day: int) -> FrostZippersUI:
	# The guest clock follows the last host even while the local clock is paused.
	GameClock.follow(GameClock.elapsed_at_hour(day, 12), GameClock.seconds_per_day, true)
	FarmBorders.open_ground(384)
	CoopWalkers.stand(ME, ForageView._ground(FrostZippers.place(GameState, 0, day)))
	var page := FrostZippersUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(0, day)
	for frame: int in 3:
		await root.get_tree().process_frame
	return page

func _track_press(page: FrostZippersUI, point: Vector2, down: bool) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = page._track.get_global_rect().get_center() + point * page._fit()
	mouse.global_position = mouse.position
	mouse.pressed = down
	page.get_viewport().push_input(mouse, true)

func _stick(value: float) -> void:
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = value
	Input.parse_input_event(stick)
	Input.flush_buffered_events()

func _buttons(page: FrostZippersUI, root: Window, host: Dictionary) -> String:
	var input := Buttons.new()
	var first := page._lift if host.drop_start else page._keys[0]
	if not first.has_focus():
		return "No opening focus."
	for kind: String in ["key", "pad", "mouse"]:
		input._press(first, kind)
		if page._pulls or page._miss != -1 or host.sent.size() != 1:
			return "Opening %s press acted." % kind
	if not host.drop_start:
		_track_press(page, FrostZippersUI.CURL, true)
		var caught := page._mouse
		_track_press(page, Vector2(156, -66), false)
		if caught or page._pulls or page._miss != -1:
			return "Caught the opening drag."
	else:
		page._process(0.1)
		input._press(page._lift, "mouse")
	if not page._ticket or not page.get_rect().encloses(page._panel.get_global_rect()) or page._track.size.y < 50:
		return "No ticket or oversized panel."
	if page._tier != ["legendary", "rare", "common", "uncommon"][page._mode]:
		return "Wrong frost for day %d." % page._day
	page._seed_axes(Vector2(0.02, -0.02))
	if page._axes[JOY_AXIS_LEFT_X] or page._axes[JOY_AXIS_LEFT_Y]:
		return "Stick drift counted as a held direction."
	if page._path and not page._rest:
		return "Opening input cleared before the stick was held."
	page._seed_axes(Vector2(0.5, -0.5))
	page._process(0.1)
	if page._rest or page._axes[JOY_AXIS_LEFT_X] != 1 or page._axes[JOY_AXIS_LEFT_Y] != -1:
		return "Forgot the held stick when opening input cleared."
	_stick(1.0)
	var stayed := first.has_focus()
	_stick(0.0)
	if not stayed or not first.has_focus() or page._pulls or page._miss != -1:
		return "Held stick moved the mitten."
	var key := InputEventKey.new()
	var pad := InputEventJoypadButton.new()
	if page._path:
		_stick(1.0)
		_stick(0.0)
		if not page._keys[1].has_focus() or page._pulls or page._miss != -1:
			return "Fresh stick push did not focus the second pull."
		first.grab_focus()
		key.keycode = KEY_RIGHT
		input._key(root, key)
		if not page._keys[1].has_focus() or page._pulls or page._miss != -1:
			return "Right did not focus the second pull."
		pad.button_index = JOY_BUTTON_DPAD_RIGHT
		input._key(root, pad)
		if not page._back.has_focus() or page._pulls or page._miss != -1:
			return "Could not reach Close while peeling."
		pad.button_index = JOY_BUTTON_DPAD_LEFT
		input._key(root, pad)
		key.keycode = KEY_LEFT
		input._key(root, key)
	for i: int in page._path.size():
		var side: int = page._path[i]
		if not page._keys[0].has_focus():
			return "No safe pull in focus."
		if i == 0:
			input._press(page._keys[1 - side], "mouse")
			if page._pulls or page._hint.text != FrostZippersUI.MISS:
				return "Miss counted or silent."
		match i % 4:
			0: input._press(page._keys[side], "mouse")
			1, 2:
				var keyboard := i % 4 == 1
				if side:
					key.keycode = KEY_RIGHT
					pad.button_index = JOY_BUTTON_DPAD_RIGHT
					input._key(root, key if keyboard else pad)
				if not page._keys[side].has_focus() or page._pulls.size() != i:
					return "Moving focus pulled a ribbon."
				input._press(page._keys[side], "key" if keyboard else "pad")
			3:
				_track_press(page, FrostZippersUI.CURL, true)
				_track_press(page, Vector2(156 * (side * 2 - 1), -66), false)
		if page._pulls.size() != i + 1:
			return "Missed pull %d." % i
		if page._tier == "rare" and (i + 1) * 2 == page._path.size():
			await root.get_tree().process_frame
			if not page._hint.is_visible_in_tree() or page._hint.text != "A second layer! Follow the next crack.":
				return "Missing second layer."
		if i + 1 < page._path.size():
			if (page._peel == 0) != GameSettings.reduced_effects():
				return "Wrong pull motion setting."
			var next: int = page._path[i + 1]
			if page._gap(next) != 0 or page._gap(1 - next) <= 0:
				return "The visible crack disagrees with the next pull."
		page._process(0.05 if i % 2 == 0 else 0.6)
	if not page._lift.has_focus() or page._lift.text != "Lift ribbon":
		return "No lift."
	page._ready_at = 0
	input._press(page._lift, "key")
	if not page._lost or page._lift.text != "Ask again":
		return "Missing answer looked like a refusal."
	input._press(page._lift, "pad")
	if page._lost or page._hint.text != "A moment.":
		return "No refusal."
	input._press(page._lift, "key")
	if host.sent.size() != 4 + int(host.drop_start) or host.sent.count([&"frost_finish", [77, FrostPeel.picks(page._path)]]) != 3:
		return "Retry lost work."
	if page._pending or not page._back.has_focus() or "10 Scavenging XP" not in page._hint.text or page._end != float(GameSettings.reduced_effects()):
		return "No prize or wrong motion setting."
	await root.get_tree().process_frame
	var prize := ["A whole spiral!", "Two ribbons!", "One long ribbon!", "One long ribbon!"]
	if not page._hint.is_visible_in_tree() or not page._hint.text.begins_with(prize[page._mode]):
		return "Missing %s prize." % page._tier
	return ""

func _replies(root: Window, host: Dictionary, blocked: bool) -> String:
	var input := Buttons.new()
	host.hold = false
	host.drop_start = false
	MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
	for why: String in ["walk", "day", "site", "expired", "sync"]:
		host.sent.clear()
		host.replies = [null] if why == "sync" else [{"ok": false, "reason": FrostPeel.LATER}]
		var page := await _open_page(root, 3)
		input._press(page._lift, "mouse")
		if host.sent.size() != 1 or not page._lift.has_focus() or not RoverController.input_blocked:
			page.close()
			return "Off lifted on opening or left the walker free."
		page._process(0.1)
		match why:
			"walk":
				CoopWalkers.stand(ME, ForageView._ground(page._at + Vector2.RIGHT * 4))
				page._process(0.1)
			"day":
				GameClock.follow(GameClock.elapsed_at_hour(4, 12), GameClock.seconds_per_day, true)
				page._process(0.1)
			"site":
				var cell := Terrain.cell_at(page._at)
				GameState.dug[cell] = 1
				GameState.terrain_changed.emit()
				GameState.dug.erase(cell)
				GameState.terrain_changed.emit()
			"expired", "sync":
				input._press(page._lift, "mouse")
				if why == "sync":
					var fields := {"frost_zippers": {"day": 3, "done": {ME: [0]}}}
					if not page._lost or not page._pending or FarmSync.update_part(FarmSync.part(fields, FarmSync.marks_of(fields), {})) != "":
						page.close()
						return "Could not sync a lost lift."
					page._process(0.1)
				var words := "One long ribbon!  +8 Scavenging XP" if why == "sync" else FrostPeel.LATER
				if page._pending or page._lost or page._lift.visible or not page._back.has_focus() or page._hint.text != words:
					page.close()
					return "Wrong final state after " + why
				page.close()
		var canceled: bool = [&"frost_cancel", [77]] in host.sent
		if not page._closed or RoverController.input_blocked != blocked or canceled != (why in ["walk", "day", "site"]):
			page.close()
			return "Wrong cancel or input state after " + why
		await root.get_tree().process_frame
	return ""
