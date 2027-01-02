extends "res://tests/coop_farm.gd"

signal late_reply

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Buttons := preload("res://tests/test_mug_trays.gd")

func test_00_launches() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_launches_before_circus)


func _launches_before_circus() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var old := Eggs.new()
	var found := {}
	# Run the full layout sweep with PUFF_FULL_SWEEP=1 before merging.
	var worlds: Array = range(39) + [384] if OS.get_environment("PUFF_FULL_SWEEP") == "1" else [0, 1, 384]
	for world: int in worlds:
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
		Forage._sites.clear()
		old._layout(world, 0)
		var scatter := old._scatter(world)
		var marks := []
		for day: int in 20:
			var before := old._layout(world, day)
			var nests := range(3).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))
			var count := 0
			for slot: int in PuffBoat.COUNT:
				var at := PuffBoat.place(GameState, slot, day)
				if not at.is_finite():
					continue
				count += 1
				if at != PuffBoat.place(GameState, slot, day) or Terrain.cell_at(at) not in SurveyNails.paths(GameState):
					return "Unreachable or moving basket."
				if GameState.Castles.by_sand(at, 0.8) or Fishing.by_ford(at) or Fishing.by_river(at) or WestRiver.on_bridge(at, 2) or Terrain.water_depth_m(at) > 0:
					return "A launch took a fishing spot."
				for p: Vector2 in before[2] + before[3] + before[4] + before[5] + nests:
					if p.distance_to(at) < 2.8:
						return "Basket on an older prompt."
				found[slot] = true
			if count < 2 or before != old._layout(world, day) or nests != range(3).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day)):
				return "Check launches on seed %d day %d." % [world, day]
			marks.append(hash(before))
		marks.append(hash(scatter))
		if scatter != old._scatter(world) or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "The farm moved on seed %d." % world
	return "" if found.size() == 3 else "Missing a bay."

func test_vertices() -> String:
	for slot: int in PuffBoat.COUNT:
		if PuffBoat.banks(slot).is_empty():
			return "No clear bank."
		var run := PuffBoatView.Run.new()
		GameState.get_tree().root.add_child(run)
		run.build(slot, PuffBoat.banks(slot).front(), PuffRun.deal(384, 1, slot, 1, 0), false)
		run.sail(ME, 0, 0, 0, 0, false)
		var problem := ""
		for i: int in 21:
			run.sail(ME, -100 if i % 2 else 100, i * 50, 0, 0, false)
			for mesh: MeshInstance3D in run.get_children():
				if i and mesh != run.boats[ME]:
					continue
				var bank := mesh.name == &"Basket"
				var low := INF
				for v: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var q := mesh.global_transform * v
					var p := Vector2(q.x, q.z)
					var ground := CuteNearLook._ground_m(p)
					var surface := Terrain.WASH_LEVEL_M + CuteNearLook.WATER_LIFT_M if slot == 2 else WestRiver.level_m(p) + RiverLook.WATER_LIFT_M
					low = minf(low, q.y - (ground if bank else surface))
					if not bank and not PuffBoat.wet(slot, p):
						problem = "Out of water at %s." % p
					if not Terrain.is_deep(p) and q.y - ground >= 1:
						problem = "Head height at %s." % p
				if low > 0.005 or low < -0.27:
					problem = "Check the seat of %s at %s." % [mesh.name, low]
		run.free()
		if problem != "":
			return problem
	return ""

func _path(row: Dictionary, helped: bool = false) -> Array:
	var boat := PuffRun.launch()
	var path := ""
	while not boat.docked and path.length() < PuffRun.LIMIT:
		var move := 4 + signi(row.goal - boat.x) + (3 if helped and path.is_empty() else 0)
		PuffRun.step(row, boat, move)
		path += str(move)
	return PuffRun.chunks(path)

func test_every_course() -> String:
	var seen := {}
	for day: int in 80:
		for slot: int in 3:
			for level: int in [1, 10, 30]:
				for mode: int in 4:
					var row := PuffRun.deal(384, day, slot, level, mode)
					seen[row.source] = true
					var path := [] if mode == 3 else _path(row)
					if row != PuffRun.deal(384, day, slot, level, mode) or not CoopSession.plain_arguments([1, path]) or not PuffRun.replay(row, path, 0).get("docked", false):
						return "No route on %s." % [row]
	var boat := PuffRun.launch()
	var run := PuffRun.deal(384, 1, 0, 1, 0)
	run.lanes[0] = 0
	for i: int in 21:
		PuffRun.step(run, boat, 4)
	var y: int = boat.y
	PuffRun.step(run, boat, 2)
	return "" if boat.spin and boat.y > y and boat.x > 0 and seen.size() == 4 else "Check spin, drift, steering and rarity."

func test_solo() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_solo)

func _solo(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := PuffBoat.place(farm, 0, 3)
	w.stand(ME, Vector3(at.x, 0, at.y))
	w.riding[ME] = "rover_1"
	if farm.puff_start(0, 3, 0).ok:
		return "Playing from a seat."
	w.riding.clear()
	w.stand(ME, Vector3.ZERO)
	if farm.puff_start(0, 3, 0).ok:
		return "Played from far away."
	w.stand(ME, Vector3(at.x, 0, at.y))
	if farm.puff_start(3, 3, 0).ok or farm.puff_start(0, 2, 0).ok or farm.puff_start(0, 3, 4).ok:
		return "Invalid start."
	var a := farm.puff_start(0, 3, 0, ME, -5)
	if not a.ok or farm.puff_start(0, 3, 3, ME, -6) != a:
		return "Repeated start changed the boat."
	farm.puff_cancel(-5)
	var held: Dictionary = farm._puff_turns[ME]
	var path := _path(held.row)
	if not w.hands_busy(ME) or farm.puff_finish(a.ticket, path).ok:
		return "The ticket lost its wait."
	held.start -= 60000
	for bad: Array in [[], ["9"], ["x"], [0], ["4".repeat(65)], ["4"], ["4", "4", "4", "4", "4"], _path(held.row, true), path + ["4"]]:
		if farm.puff_finish(a.ticket, bad).ok:
			return "Paid a bad route."
	held.until = 0
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Expired ticket."
	var b := farm.puff_start(0, 3, 0)
	farm.puff_cancel(a.ticket)
	farm._puff_turns[ME].start -= 60000
	if farm.puff_finish(a.ticket, path).ok or not farm.puff_finish(b.ticket, path).ok or farm.puff_start(0, 3, 0).ok:
		return "Wrong ticket or second go."
	var xp := farm.skill_xp("navigation", ME)
	if xp <= 0 or farm.puff_finish(b.ticket, path).xp != xp or farm.skill_xp("navigation", ME) != xp:
		return "Wrong payment."
	farm.dug[Terrain.cell_at(at)] = 1
	return "" if PuffBoat.place(farm, 0, 3) != at else "Basket over a hole."

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_race() -> String:
	return _play(_race)

func _race(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := PuffBoat.place(farm, 0, 7)
	_walk(who, at)
	_walk(ME, at)
	guest.answer_timeout_ms = 120
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"puff_start", [0, 7, 0, -11]).ok or who not in farm._puff_turns:
		return "Lost start."
	var held: Dictionary = farm._puff_turns[who]
	var ticket: int = held.ticket
	if _ask(guest, &"puff_start", [0, 7, 0, -11]).ticket != ticket or _ask(guest, &"puff_help", [who, ticket, 1]) == "":
		return "New ticket or own helper."
	if farm.puff_help(who, ticket, 1) != "" or farm.puff_help(who, ticket, 1) == "":
		return "Missing or doubled gust."
	for bad: String in ["", "0", "0:0:0:1:0:0:0", "1:7000:6600:1:0:0:0", PuffBoat.pose_id(held) + ":0"]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "puff", bad, "sail", 0])):
			return "Malformed boat pose."
	var path := _path(held.row, true)
	held.start -= 60000
	var host := farm.puff_start(0, 7, 0)
	if not host.ok or not _ask(guest, &"puff_sail", [ticket, [path[0].left(4)]]).ok:
		return "Missing second boat or progress."
	var watcher := _session()
	var sync := _watch(watcher)
	var seen := {}
	watcher.commands.walkers.pick_shown.connect(func(id: String, room: String, piece: String, phase: String, _mode: int) -> void:
		if room == "puff" and phase == "sail":
			seen[id] = piece)
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and seen.size() == 2) or seen[who] != PuffBoat.pose_id(held):
		return "Late watcher missed a boat."
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	guest.drop = SessionScript.COMMAND
	if _ask(guest, &"puff_finish", [ticket, path]).ok or who not in farm._puff_turns:
		return "Lost request paid."
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"puff_finish", [ticket, path]).ok or who in farm._puff_turns:
		return "Lost reply did not pay."
	var xp := farm.skill_xp("navigation", who)
	if xp <= 0 or not _ask(guest, &"puff_finish", [ticket, path]).ok or xp != farm.skill_xp("navigation", who):
		return "Replay paid twice."
	farm._puff_turns[ME].start -= 60000
	if not farm.puff_finish(host.ticket, _path(held.row)).ok or not _same(guest) or not _both(func() -> bool: return guest.commands.state.puff_boats == farm.puff_boats):
		return "Guest missed the race result."
	_walk(who, PuffBoat.place(farm, 1, 7))
	farm.walkers_node._go_in(who)
	if _ask(guest, &"puff_start", [1, 7, 3, -12]).ok:
		return "Played after leaving."
	return ""

func test_save() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 2]}}
	GameState.puff_boats = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.puff_boats != book:
		return "Lost a delivery."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if PuffBoat.valid({"day": day, "done": many}, many.keys()):
		return "Too many friends."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": 1.0, "done": {}}, {"day": day, "done": {}, "extra": 1},
			{"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": day, "done": []}, {"day": day, "done": {"visitor": [0]}}]:
		data.puff_boats = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	for bad: Variant in [[1, 1], [3], [0.0], [-1], [0, 1, 2, 3], 1, ""]:
		data.puff_boats = {"day": day, "done": {ME: bad}}
		if GameState.farm_dict_problem(data) == "":
			return "Accepted slots %s." % [bad]
	data.puff_boats = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.puff_boats.done.is_empty():
		return "Tomorrow counted today."
	data.erase("puff_boats")
	if GameState.farm_from_dict(data) != "" or not GameState.puff_boats.is_empty():
		return "Old save."
	GameState.puff_boats = book
	GameState.guest_ids["key"] = "player_2"
	GameState.puff_boats.done["player_2"] = [1]
	var heard := []
	GameState.puff_boats_changed.connect(func() -> void: heard.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if heard.size() != 1 or "player_2" in GameState.puff_boats.done:
		return "Forgotten friend kept a boat."
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.puff_boats.is_empty() else "Boats carried across farms."

func _action(root: Window, action: StringName, down: bool) -> bool:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	root.push_input(event, true)
	return root.is_input_handled()

func _watch_page(root: Window, page: PuffBoatUI, phase: String) -> String:
	var sent := []
	var starts := [null, {"ok": true, "ticket": 42, "mode": 0, "level": 1}]
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"puff_start":
			return starts.pop_front()
		sent.append([action, args])
		return ""
	var pose := PuffBoat.pose_id({"slot": 0, "at": PuffBoat.place(GameState, 0, 7), "ticket": 31, "boat": PuffRun.launch(), "gusts": 2})
	PuffBoat.pose(CoopWalkers, "player_2", pose, "sail", 0)
	page.start(0, 7)
	page._process(PuffRun.WAIT + 1.0)
	if not page._help.has_focus() or page._puff.text != "Race" or page._ticket:
		return "Could not watch a friend."
	var handled := _action(root, &"ui_accept", true)
	_action(root, &"ui_accept", false)
	if not handled or sent != [[&"puff_help", ["player_2", 31, 3]]]:
		return "Side puff missed the boat or reached the farm."
	if phase != "sail":
		PuffBoat.pose(CoopWalkers, "player_2", pose, phase, 0)
		page._process(0.1)
		var words := "Your friend docked!" if phase == "cheer" else "Your friend has gone ashore."
		if page._help.visible or not page._puff.has_focus() or page._hint.text != words:
			return "Lost the news or focus when a friend stopped sailing."
		return ""
	page._puff.grab_focus()
	Buttons.new()._press(page._puff, "key")
	page._process(2.0)
	if page._closed or not page._lost:
		return "Watching used up the time to retry Race."
	Buttons.new()._press(page._puff, "key")
	page._process(PuffRun.WAIT - 1.0)
	if page._closed or page._ticket != 42 or page._help.visible or not page._puff.has_focus():
		return "Race did not get a full turn after watching."
	_action(root, &"ui_accept", true)
	page._process(0.2)
	page._back.grab_focus()
	if page._held:
		return "Puff stayed down after losing focus."
	_action(root, &"ui_accept", false)
	page._process(0.2)
	if page._path != "41":
		return "The boat did not drift after release on Close."
	handled = _action(root, &"interact", true)
	_action(root, &"interact", false)
	if not handled or page._closed:
		return "Interact reached the farm from Close."
	page._puff.grab_focus()
	_action(root, &"interact", true)
	if not page._held:
		return "Interact did not hold Puff."
	page.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if page._held:
		return "Puff stayed down outside the window."
	_action(root, &"interact", false)
	page._process(0.7)
	return "" if page._closed and sent.back() == [&"puff_cancel", [42]] else "Race never timed out."

func test_page() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameSettings.path, MinigameSettings.path,
		CoopWalkers.out.duplicate(true), GameClock.elapsed_days, GameClock.paused, FarmCommands.remote, FarmCommands.guest]
	GameSettings.path = "user://test_puff_screen.cfg"
	MinigameSettings.path = "user://test_puff_mode.cfg"
	GameSettings.set_text_size(1.25)
	GameSettings.set_reduced_effects(true)
	GameSettings.set_sound_volume(0)
	root.content_scale_size = Vector2i(640, 360)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	CoopWalkers.stand(ME, ForageView._ground(PuffBoat.place(GameState, 0, 7)))
	var problem := ""
	for kind: String in ["mouse", "key", "pad"]:
		MinigameSettings.set_mode(0)
		var page := PuffBoatUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, 7)
		for i: int in 4:
			await root.get_tree().process_frame
		page._process(0.05)
		if not page._puff.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
			problem = "Missing focus or oversized page."
		Buttons.new()._press(page._puff, kind)
		page._process(0.21)
		if not page._boat.y or page._held:
			problem = "Puff did not start and release with " + kind
		else:
			GameState._puff_turns[ME].start -= 60000
			for i: int in 130:
				if page._boat.docked:
					break
				var left: bool = page._boat.x > page._row.goal
				if kind == "mouse":
					Buttons.new()._press(page._left if left else page._right, kind)
				else:
					var event := InputEventAction.new()
					event.action = &"ui_left" if left else &"ui_right"
					event.pressed = true
					root.push_input(event, true)
				Buttons.new()._press(page._puff, kind)
				page._process(0.2)
			if page._pending or not page._hint.text.contains("Navigation XP"):
				problem = "Could not dock by " + kind
		page.close()
		GameState.puff_boats = {}
		CoopWalkers.gathering.erase(ME)
	var sent := []
	var replies := [null, {"ok": false, "reason": "Wait."}, {"ok": true, "xp": 5}]
	FarmCommands.guest = true
	for phase: String in ["cheer", "", "sail"]:
		var watching := PuffBoatUI.new()
		root.add_child(watching)
		var issue := _watch_page(root, watching, phase)
		watching.close()
		CoopWalkers.gathering.erase("player_2")
		if issue != "":
			problem = issue
			break
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"puff_start":
			return {"ok": true, "ticket": 77, "mode": 3, "level": 1}
		if action == &"puff_finish":
			sent.append(args)
			return replies.pop_front()
		return ""
	var page := PuffBoatUI.new()
	root.add_child(page)
	page.start(0, 7)
	await root.get_tree().process_frame
	page._process(0.1)
	for i: int in 3:
		Buttons.new()._press(page._puff, "key")
		if page._lost != (i == 0) or (i == 1 and page._hint.text != "Wait."):
			problem = "Lost and refused replies were mixed up."
	Buttons.new()._press(page._back, "key")
	if page._closed or not page._back.has_focus() or sent != [[77, []], [77, []], [77, []]]:
		problem = "Double press or changed retry."
	page.close()
	sent.clear()
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		if action == &"puff_start":
			await late_reply
			return {"ok": true, "ticket": 88, "mode": 0, "level": 1}
		sent.append([action, args])
		return ""
	page = PuffBoatUI.new()
	root.add_child(page)
	page.start(0, 7)
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	root.push_input(cancel, true)
	late_reply.emit()
	if not page._closed or page._ticket or sent != [[&"puff_cancel", [page._page_id]]]:
		problem = "A late answer reopened the page."
	page.close()
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameSettings.path = old[2]
	MinigameSettings.path = old[3]
	GameSettings.apply_sound_volume()
	CoopWalkers.out.assign(old[4])
	GameClock.elapsed_days = old[5]
	GameClock.paused = old[6]
	FarmCommands.remote = old[7]
	FarmCommands.guest = old[8]
	return problem


func test_basket_and_fishing_share_the_bank() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved := world._saved()
	var paused := GameClock.paused
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	GameState.fishing_poles[ME] = {"kind": "spare"}
	var farm: Node = await world._open_farm()
	var problem := _around_basket(farm, 7)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem


func _around_basket(farm: Node, day: int) -> String:
	var at := PuffBoat.place(GameState, 0, day)
	if not at.is_finite():
		return "Missing river basket."
	var overlap := Vector2.INF
	for side: int in 8:
		var foot := at + Vector2.from_angle(side * TAU / 8) * 0.8
		CoopWalkers.stand(ME, ForageView._ground(foot))
		var prompt: Dictionary = farm.verb_target()
		if prompt.get("puff") != 0 or prompt.get("action") != &"interact":
			return "Side %d offered %s." % [side, prompt]
		var reply := GameState.puff_start(0, day, MinigameSettings.Mode.OFF, ME)
		if not reply.ok:
			return "The host refused side %d: %s" % [side, reply]
		GameState.puff_cancel(reply.ticket, ME)
		if Fishing.by_river(foot):
			overlap = foot
	if not overlap.is_finite():
		return "No fishing side to challenge the basket."
	var bank := Vector2.INF
	for side: int in 32:
		var foot := at + Vector2.from_angle(side * TAU / 32) * 3.0
		if Fishing.by_river(foot) and WestRiver.shore_m(foot) >= 1.0:
			bank = foot
			break
	if not bank.is_finite():
		return "No dry bank 3 m along the river."
	CoopWalkers.stand(ME, ForageView._ground(bank))
	if farm.verb_target().get("spot") != Fishing.WEST_RIVER or GameState.puff_start(0, day, 0, ME).ok:
		return "The basket took a cast 3 m away."
	CoopWalkers.stand(ME, ForageView._ground(overlap))
	GameState._fish_bites[ME] = {"spot": Fishing.WEST_RIVER}
	var busy: Dictionary = farm.verb_target()
	var accepted: bool = GameState.puff_start(0, day, 0, ME).ok
	GameState._fish_bites.erase(ME)
	if accepted or busy.get("spot") != Fishing.WEST_RIVER:
		return "The basket interrupted a bite."
	for phase: String in ["cast", "strike", "hot_cast", "hot_strike"]:
		CoopWalkers.fishing_pose(ME, phase)
		if farm.verb_target().get("spot") != Fishing.WEST_RIVER or GameState.puff_start(0, day, 0, ME).ok:
			return "The basket interrupted a %s." % phase
	for phase: String in ["catch", "reel", "hot_prize"]:
		CoopWalkers.fishing_pose(ME, "cast")
		CoopWalkers.fishing_pose(ME, phase)
		if farm.verb_target().get("puff") != 0:
			return "No basket after a %s." % phase
		var reply := GameState.puff_start(0, day, MinigameSettings.Mode.OFF, ME)
		if not reply.ok or ME in CoopWalkers.lines:
			return "A %s still held the pole." % phase
		GameState.puff_cancel(reply.ticket, ME)
	GameState.puff_boats = {"day": day, "done": {ME: [0]}}
	GameState.puff_boats_changed.emit()
	return "" if farm.verb_target().get("spot") == Fishing.WEST_RIVER else "No cast after the race."
