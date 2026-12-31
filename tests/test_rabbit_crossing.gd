extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Buttons := preload("res://tests/test_mug_trays.gd")

func test_00_ground() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var old := Eggs.new()
	var traffic := _traffic()
	for world: int in range(39) + [384]:
		GameState.world_seed = world
		PathNetwork.reset()
		BigScatter.reset()
		MapFillNear.reset()
		FarmBorders.forget_layout()
		SurveyNails._spots_key = []
		SurveyNails._bands_key = []
		OldShapes._key = []
		KnockStones._key = []
		MugTrays._day = []
		RabbitCrossing._key = []
		Forage._sites.clear()
		var marks := []
		old._layout(world, 0)
		var scatter := hash(old._scatter(world))
		for day: int in 20:
			var before := old._layout(world, day)
			marks.append(hash(before))
			var nests: Array[Vector2] = []
			for i: int in EggRuns.COUNT:
				nests.append(EggRuns.place(GameState, i, day))
			var kept := [Forage._ground, Forage._morning, Forage._sites.duplicate(), Forage._pearls]
			var seen: Array[Vector2] = []
			for slot: int in RabbitCrossing.COUNT:
				var at := RabbitCrossing.place(GameState, slot, day)
				if not at.is_finite():
					continue
				var cell := Terrain.cell_at(at)
				var ground := FarmBorders.open_ground(world)
				if cell not in SurveyNails.paths(GameState) or cell in ground.dressing or not OldShapes.open(GameState, at) \
						or not ground.is_free(at, RabbitCrossing.RADIUS_M, {}) \
						or not clear_spot(at, world, before[0].finds + before[1].finds, before[0].homes) \
						or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0 or DrawnPaths.on_drawn_path(at, 0.9):
					return "Bad crossing at %s, seed %d, day %d." % [at, world, day]
				for leg: Array in traffic:
					if BiomeData.segment_gap(at, leg[0], leg[1]) < 3:
						return "Crossing at %s too close to %s." % [at, leg]
				for p: Vector2 in before[2] + before[3] + before[4] + before[5] + nests + seen:
					if at.distance_to(p) < (8 if p in seen else 4):
						return "Too close at %s and %s." % [at, p]
				seen.append(at)
			if seen.size() < 3 or seen.size() > 5:
				return "Seed %d day %d has %d crossings." % [world, day, seen.size()]
			if kept != [Forage._ground, Forage._morning, Forage._sites, Forage._pearls] or before != old._layout(world, day):
				return "An older stop moved."
			for i: int in EggRuns.COUNT:
				if EggRuns.place(GameState, i, day) != nests[i]:
					return "Moved a nest."
		marks.append(hash(old._scatter(world)))
		if marks.back() != scatter or hash(marks) != Eggs.BEFORE[mini(39, world)]:
			return "Old scatter or daily layout changed on seed %d." % world
	return ""

func _traffic() -> Array[Array]:
	var legs: Array[Array] = []
	for id: String in NpcRounds.ids():
		var points := NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i].zone == "farm" and points[i - 1].zone == "farm":
				legs.append([points[i - 1].at, points[i].at])
	var stops := RoverAutopilot.stop_ids()
	for start: String in stops:
		for end: String in stops:
			var here := RoverAutopilot.stop_position(start)
			var goal := RoverAutopilot.stop_position(end)
			for hop: int in 12:
				if here == goal:
					break
				var next := RoverAutopilot.waypoint(here, goal)
				legs.append([Vector2(here.x, here.z), Vector2(next.x, next.z)])
				here = next
	return legs

# Explore every legal single flip, from every possible starting position.
func test_every_layout() -> String:
	var odds := {}
	for count: int in range(2, 5):
		var ways := 1 << count
		for start: int in ways:
			var queue: Array[int] = [start]
			var cursor := 0
			while cursor < queue.size():
				for i: int in count:
					var next := RabbitBridges.flip(queue[cursor], i)
					if next not in queue:
						queue.append(next)
				cursor += 1
			if queue.size() != ways:
				return "Isolated bridge."
		for world: int in 40:
			for day: int in 20:
				for slot: int in RabbitCrossing.COUNT:
					var level: int = [1, 10, 25][count - 2]
					var row := RabbitBridges.deal(world, day, slot, level)
					if row != RabbitBridges.deal(world, day, slot, level) or row.count != count or row.routes.size() != 4:
						return "Unstable route or wrong level."
					if (row.family in range(4)) != (row.rarity in ["rare", "legendary"]):
						return "Missing family."
					odds[row.rarity] = true
					odds[row.asleep] = true
					var prev: int = row.start
					for route: int in row.routes:
						if prev not in range(ways) or route not in range(ways) or prev == route:
							return "Unreachable or already open."
						prev = route
					var picks := _answer(row)
					for mode: int in 4:
						if not RabbitBridges.accepts(row, mode, 0 if mode == 3 else picks) or RabbitBridges.accepts(row, mode, picks ^ 1):
							return "Bad verdict."
	return "" if odds.size() == 6 else "Missing rarity or sleeper."

func _answer(row: Dictionary) -> int:
	var picks := 1
	for route: int in row.routes:
		picks = picks * 16 + route
	return picks

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := RabbitCrossing.place(farm, 0, 3)
	if not at.is_finite() or farm.rabbit_start(0, 3, 0).ok:
		return "No site or no walker."
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
	if farm.rabbit_start(0, 3, 0).ok:
		return "Out of reach."
	w.stand(ME, ForageView._ground(at))
	w.riding[ME] = "rover_1"
	if farm.rabbit_start(0, 3, 0).ok:
		return "Riding."
	w.riding.clear()
	farm._fish_bites[ME] = {}
	if farm.rabbit_start(0, 3, 0).ok:
		return "Hands full."
	farm._fish_bites.clear()
	if farm.rabbit_start(-1, 3, 0).ok or farm.rabbit_start(4, 3, 0).ok or farm.rabbit_start(0, 4, 0).ok or farm.rabbit_start(0, 3, 4).ok:
		return "Bad start."
	var first := farm.rabbit_start(0, 3, 0, ME, -17)
	var picks := _answer(RabbitBridges.deal(384, 3, 0, 1))
	if not first.ok or first != farm.rabbit_start(0, 3, 3, ME, -18) or not w.hands_busy(ME) or farm.pole_start("") != "Finish what you're doing first.":
		return "Did not reserve one turn."
	farm.rabbit_cancel(-17)
	if ME not in farm._rabbit_turns or farm.rabbit_finish(first.ticket, picks).ok:
		return "Old page canceled or early answer paid."
	farm.rabbit_cancel(-18)
	var second := farm.rabbit_start(0, 3, 1)
	farm.rabbit_cancel(first.ticket)
	if not second.ok or first.ticket == second.ticket or farm._rabbit_turns[ME].from <= Time.get_ticks_msec():
		return "Old ticket skipped the wait."
	farm._rabbit_turns[ME].from = 0
	if farm.rabbit_finish(first.ticket, picks).ok:
		return "Reused a ticket."
	for bad: int in [0, -picks, picks >> 4, picks ^ 1, picks << 4, picks + 65536]:
		if farm.rabbit_finish(second.ticket, bad).ok or not w.hands_busy(ME) or farm.skill_xp("husbandry", ME):
			return "A wrong route paid or ended the turn."
	farm._rabbit_turns[ME].until = 0
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Expired turn."
	var turn := farm.rabbit_start(0, 3, 3)
	w.stand(ME, ForageView._ground(at + Vector2.DOWN * 6))
	if farm.rabbit_finish(turn.ticket, 0).ok or w.hands_busy(ME):
		return "Paid from far away."
	w.stand(ME, ForageView._ground(at))
	turn = farm.rabbit_start(0, 3, 3)
	farm.dug[Terrain.cell_at(at)] = 1
	var spare := RabbitCrossing.place(farm, 0, 3)
	if farm.rabbit_finish(turn.ticket, 0).ok or spare == at or w.hands_busy(ME):
		return "Kept a buried crossing."
	farm.dug.clear()
	turn = farm.rabbit_start(0, 3, 3)
	if farm.rabbit_finish(turn.ticket, picks).ok:
		return "Off took a puzzle."
	var answer := farm.rabbit_finish(turn.ticket, 0)
	if not answer.ok or answer != farm.rabbit_finish(turn.ticket, 0) or farm.skill_xp("husbandry", ME) != 14 or farm.rabbit_start(0, 3, 0).ok:
		return "Lost or duplicate payout."
	var other := RabbitCrossing.place(farm, 1, 3)
	w.stand(ME, ForageView._ground(other))
	if not farm.rabbit_start(1, 3, 0).ok:
		return "Next turn refused."
	GameClock.elapsed_days += 1
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Kept yesterday's turn."
	# Find a crossing with room for the whole well pad on bare ground.
	for day: int in range(4, 14):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		for slot: int in RabbitCrossing.COUNT:
			var site := RabbitCrossing.place(farm, slot, day)
			if not site.is_finite() or not Terrain.can_dig(Terrain.cell_at(site)):
				continue
			var pad := WellRig.pad_cells(Terrain.cell_at(site) - Vector2i.ONE * WellRig.PAD_HALF)
			if pad.all(func(c: Vector2i) -> bool: return Structures.bare_ground_problem(c, farm.world_seed) == ""):
				return _build_over(farm, site, slot, day)
	return "No crossing with room to build."

func _build_over(farm: GameStateScript, at: Vector2, slot: int, day: int) -> String:
	var cell := Terrain.cell_at(at)
	var target := Vector3i(cell.x, 0, cell.y)
	farm.stone = 3
	farm.walkers_node.stand(ME, ForageView._ground(at + Vector2.RIGHT * 2))
	for kind: String in ["fence", "channel", "well"]:
		if not farm.rabbit_start(slot, day, 0).ok or farm._rabbit_turns[ME].at != at:
			return "No turn before building a %s." % kind
		if kind == "well":
			farm.claim_state.stake = {"good": true, "seam": [at.x, at.y]}
			if not farm.well_setup(ME).ok or not WellRig.on_pad(farm.well_state, cell):
				return "Crossing blocked the well pad."
		else:
			var why := farm.place_structure(target, "fence", 0) if kind == "fence" else farm.place_stone(target, StonePieces.CHANNEL)
			if why != "":
				return "Could not build a %s over the crossing. %s" % [kind, why]
		var spare := RabbitCrossing.place(farm, slot, day)
		if ME in farm._rabbit_turns or farm.walkers_node.hands_busy(ME) or not spare.is_finite() or spare == at:
			return "Building a %s kept the turn or lost the spare." % kind
		farm.structures.clear()
		farm.stone_pieces.clear()
	return ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := RabbitCrossing.place(farm, 0, 7)
	for bad: Array in [[0, 7, 0, 0], [0, 7, 0, ME], [0, 7, 1.0], [0, 7, 0, -1, -2]]:
		if _host_end.commands.problem(&"rabbit_start", bad) == "":
			return "Accepted a bad page or sender."
	_walk(who, at + Vector2.RIGHT * 12)
	if _ask(guest, &"rabbit_start", [0, 7, 0, -14]).ok:
		return "Guest played from far away."
	farm.walkers_node._go_in(who)
	if _ask(guest, &"rabbit_start", [0, 7, 0, -14]).ok:
		return "Guest played after leaving the scene."
	for id: String in [ME, who]:
		_walk(id, at)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"rabbit_start", [0, 7, 0, -14]).ok or who not in farm._rabbit_turns:
		return "Start answer did not drop."
	for bad: Array in [[0, 6, 0, -14], [0, 8, 0, -14], [-1, 7, 0, -14], [RabbitCrossing.COUNT, 7, 0, -14], [0, 7, 9, -14]]:
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"rabbit_start", bad).ok:
			return "Host started %s." % [bad]
	var held: Dictionary = farm._rabbit_turns[who]
	var turn: Dictionary = _ask(guest, &"rabbit_start", [0, 7, 0, -14])
	if not turn.ok or turn.ticket != held.ticket:
		return "Start did not resume."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen: Array = []
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, _piece: String, phase: String, _mode: int) -> void:
		if room == "rabbit" and _piece == RabbitCrossing.pose_id(at):
			seen.append([id, phase]))
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.has([who, "flip"])):
		return "Late join missed the turn."
	var args := [turn.ticket, _answer(RabbitBridges.deal(384, 7, 0, turn.level))]
	held.from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	if _ask(guest, &"rabbit_finish", [turn.ticket, args[1] ^ 1]).ok or who not in farm._rabbit_turns or farm.skill_xp("husbandry", who):
		return "Host accepted a guest miss."
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"rabbit_finish", args).ok or who not in farm._rabbit_turns:
		return "Lost request opened the crossing."
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var host := farm.rabbit_start(0, 7, 3)
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"rabbit_finish", args).ok or who in farm._rabbit_turns:
		return "Lost answer did not pay."
	guest.answer_timeout_ms = 3000
	var xp := farm.skill_xp("husbandry", who)
	if not _ask(guest, &"rabbit_finish", args).ok or xp == 0 or xp != farm.skill_xp("husbandry", who):
		return "Replay paid twice."
	if not host.ok or not farm.rabbit_finish(host.ticket, 0).ok or farm.skill_xp("husbandry", ME) != xp:
		return "Wrong crossings or XP."
	if not _both(func() -> bool: return seen.has([ME, "cheer"]) and seen.has([who, "cheer"])):
		return "Missing results %s." % [seen]
	var second := RabbitCrossing.place(farm, 1, 7)
	_walk(who, second)
	if not farm.rabbit_start(1, 7, 0, who).ok or farm.rabbit_finish(turn.ticket, _answer(RabbitBridges.deal(384, 7, 0, turn.level)), who).ok:
		return "Another ticket reused the old answer."
	for bad: String in ["-1", str(Forage.WIDTH * Forage.WIDTH), "99999", "rabbit", "1a", "", "01", "1.5"]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "rabbit", bad, "flip", 0])):
			return "Guest took the rabbit pose '%s'." % bad
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.walkers_node.hands_busy(who):
		return "Guest left with a rabbit."
	var again := _session()
	again.profile._key = guest.profile._key
	var back := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return back.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	CoopSession.players.assign(_host_end.players)
	var copy: GameStateScript = again.commands.state
	if copy.rabbit_crossings != farm.rabbit_crossings or copy.skill_xp("husbandry", who) != xp:
		return "Came back to other crossings or XP."
	_walk(who, at)
	if _ask(again, &"rabbit_start", [0, 7, 0, -20]).ok:
		return "Leaving and coming back opened the crossing again."
	_walk(who, second)
	if not _ask(again, &"rabbit_start", [1, 7, 3, -21]).ok:
		return "The next crossing stayed shut after coming back."
	return ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1]}}
	GameState.rabbit_crossings = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.rabbit_crossings != book:
		return "Lost crossings."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), RabbitCrossing.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": 1, "done": {ME: [0, 1, 2, 3, 4]}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": [], "extra": 0},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.rabbit_crossings = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.rabbit_crossings = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.rabbit_crossings.done.is_empty():
		return "Tomorrow counted today."
	data.erase("rabbit_crossings")
	if GameState.farm_from_dict(data) != "" or not GameState.rabbit_crossings.is_empty():
		return "Old save."
	GameState.rabbit_crossings = book
	GameState.guest_ids["key"] = "player_2"
	GameState.rabbit_crossings.done["player_2"] = [1]
	var signals: Array = []
	GameState.rabbit_crossings_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.rabbit_crossings.done:
		return "Forgotten friend kept a rabbit."
	GameState.new_farm()
	return "" if GameState.rabbit_crossings.is_empty() else "Rabbits carried across farms."

func test_page() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, MinigameSettings.mode(), GameSettings.reduced_effects(),
		GameSettings.text_size(), GameSettings.sound_volume(), GameClock.elapsed_days, GameClock.paused]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.set_world_seed(384)
	FarmBorders.open_ground(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 12)
	GameSettings.set_sound_volume(0)
	GameSettings.set_text_size(1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	var problem := await _pages(root)
	FarmCommands.guest = false
	FarmCommands.remote = Callable()
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	MinigameSettings.set_mode(old[2])
	GameSettings.set_reduced_effects(old[3])
	GameSettings.set_text_size(old[4])
	GameSettings.set_sound_volume(old[5])
	GameClock.elapsed_days = old[6]
	GameClock.paused = old[7]
	return problem

func _pages(root: Window) -> String:
	var input := Buttons.new()
	var host := {"hold": false, "sent": [], "lost": true, "answers": []}
	# A host clock left by an earlier test would turn the day under a new page.
	GameClock._host_days = GameClock.elapsed_days
	GameClock._host_limit = GameClock.elapsed_days
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		while host.hold and action != &"rabbit_cancel":
			await root.get_tree().process_frame
		if action == &"rabbit_start":
			return null if host.lost else {"ok": true, "ticket": 77, "mode": args[2], "level": 25}
		return host.answers.pop_front() if action == &"rabbit_finish" else ""
	for how: String in ["play", "quiet", "sharp", "off", "flip", "esc", "pad", "close", "load"]:
		var mode := 3 if how == "pad" else maxi(0, ["play", "quiet", "sharp", "off"].find(how))
		MinigameSettings.set_mode(mode)
		GameSettings.set_reduced_effects(mode == 1)
		host.sent.clear()
		host.hold = how in ["esc", "close", "load"]
		host.answers = [null, {"ok": false, "reason": "Give them a moment."}, {"ok": true, "ticket": 77, "xp": 10}]
		CoopWalkers.stand(ME, ForageView._ground(RabbitCrossing.place(GameState, 0, 5)))
		var before := Button.new()
		root.add_child(before)
		before.grab_focus()
		var blocked := RoverController.input_blocked
		var page := RabbitCrossingUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 5)
		for frame: int in 4:
			await root.get_tree().process_frame
		var problem := ""
		if how == "pad":
			host.hold = true
			page._process(0.1)
			input._press(page._go, "mouse")
		if how == "flip":
			page._process(0.1)
			input._press(page._flips.get_child(0) as Button, "key")
			if page._bridges == page._row.start or not RoverController.input_blocked:
				problem = "No flip before closing."
			input._press(page._back, "mouse")
			if not page._closed or host.sent.count([&"rabbit_cancel", [77]]) != 1:
				problem = "Closing after a flip kept the ticket."
			elif RoverController.input_blocked != blocked or not before.has_focus():
				problem = "Closing after a flip did not restore controls and focus."
		elif host.hold:
			page._process(0.1)
			if how == "esc":
				var esc := InputEventAction.new()
				esc.action = &"ui_cancel"
				input._key(root, esc)
			elif how == "pad":
				var pad := InputEventJoypadButton.new()
				pad.button_index = JOY_BUTTON_B
				input._key(root, pad)
			elif how == "close":
				input._press(page._back, "mouse")
			else:
				GameState.farm_loaded.emit()
			host.hold = false
			var expected := 77 if how == "pad" else page._page_id
			if not page._closed or [&"rabbit_cancel", [expected]] not in host.sent:
				problem = "Pending %s kept the page." % how
		else:
			problem = await _buttons(page, mode, host)
		page.close()
		before.free()
		await root.get_tree().process_frame
		if problem != "":
			return problem
	return ""

func _twice(page: RabbitCrossingUI, host: Dictionary, kind: String) -> String:
	var input := Buttons.new()
	var root := page.get_tree().root
	var rect := page._go.get_global_rect()
	input._press(page._go, kind)
	var sent: int = host.sent.size()
	for frame: int in 3:
		await root.get_tree().process_frame
	# _press clicks the center. Check it is still the same spot after layout.
	if page._go.get_global_rect() != rect:
		return "Moved the button on %s." % kind
	input._press(page._go, kind)
	if page._closed or host.sent.size() != sent or [&"rabbit_cancel", [77]] in host.sent:
		return "Second %s press closed the page or sent another command." % kind
	if not page._go.has_focus():
		return "Lost focus on %s." % kind
	return ""

func _buttons(page: RabbitCrossingUI, mode: int, host: Dictionary) -> String:
	var input := Buttons.new()
	var root := page.get_tree().root
	if host.lost:
		if not page._lost or not page._go.has_focus():
			return "No lost start."
		input._press(page._go, "key")
		if host.sent.size() != 1:
			return "Opening press acted."
		host.lost = false
		page._process(0.1)
		input._press(page._go, "key")
	page._process(0.1)
	await root.get_tree().process_frame
	if not page._ticket or not page.get_rect().encloses(page._panel.get_global_rect()) or page._row.family != 0:
		return "Wrong page or too big at maximum text size."
	if mode == 3:
		if not page._back.has_focus() or page._flips.visible:
			return "Off asked for a route."
		page._go.grab_focus()
		input._press(page._go, "key")
	else:
		for run: int in 4:
			if not (page._flips.get_child(0) as Button).has_focus() or page._flips.get_child_count() != 4:
				return "No safe focus after a hop."
			var down := InputEventAction.new()
			down.action = &"ui_down"
			input._key(root, down)
			if not page._go.has_focus():
				return "Could not reach Hop."
			input._press(page._go, "pad")
			if page._hop >= 0 or (mode != 2 and not page._hint.text.contains("Check bridge")):
				return "Wrong route crossed or got no clue."
			for i: int in 4:
				if (page._bridges ^ int(page._row.routes[run])) & (1 << i):
					var key := page._flips.get_child(i) as Button
					key.grab_focus()
					input._press(key, ["mouse", "pad", "key"][run % 3])
					if (page._swing[i] == 0) != GameSettings.reduced_effects():
						return "Wrong movement."
			page._go.grab_focus()
			var problem := await _twice(page, host, ["key", "pad", "mouse"][run % 3])
			if problem != "":
				return problem
			if page._hop < 0 or page._sound.playing:
				return "No hop or made noise."
			page._process(2.5)
			for frame: int in 3:
				await root.get_tree().process_frame
	var args := [77, 0 if mode == 3 else _answer(page._row)]
	if not page._lost or page._go.text != "Ask again":
		return "Lost finish looked like a refusal."
	if mode == 3:
		GameState.rabbit_crossings = {"day": 5, "done": {ME: [0]}}
		page._process(0.1)
		GameState.rabbit_crossings = {}
		return "Missed the synced crossing." if page._pending else ""
	var kind: String = ["mouse", "key", "pad"][mode]
	var rect := page._go.get_global_rect()
	for retry: int in 2:
		host.hold = true
		var problem := await _twice(page, host, kind)
		host.hold = false
		if problem != "":
			return problem
		for frame: int in 3:
			await root.get_tree().process_frame
		if retry == 0 and (not page._pending or page._go.text != "Try again" or page._hint.text != "Give them a moment."):
			return "Refusal lost the route."
	# A quick reply can also beat the second press.
	if not page._go.visible or page._go.get_global_rect() != rect:
		return "Moved the button after the reply."
	input._press(page._go, kind)
	if page._closed or page._pending or not page._hint.text.contains("10 Husbandry XP") or host.sent.count([&"rabbit_finish", args]) != 3:
		return "Changed an answer or missed the prize."
	return ""
