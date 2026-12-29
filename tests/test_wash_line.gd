extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const InputHelper := preload("res://tests/test_mug_trays.gd")

func test_00_ground() -> String:
	LayoutSweep._fixed_cells = {}
	SurveyNails._fixed = {}
	SurveyNails._last = []
	GameState.new_farm()
	var old := Eggs.new()
	var lanes := WashLine._routes()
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
		Forage._sites.clear()
		var marks := []
		old._layout(world, 0)
		var scatter := hash(old._scatter(world))
		for day: int in 20:
			var before := hash(old._layout(world, day))
			var nests := range(3).map(func(i: int) -> Vector2: return EggRuns.place(GameState, i, day))
			var seen: Array[Vector2] = []
			for slot: int in WashLine.COUNT:
				var at := WashLine.place(GameState, slot, day)
				if at != WashLine.place(GameState, slot, day) or at in seen:
					return "Unstable or duplicate line."
				if not at.is_finite():
					continue
				seen.append(at)
				if Terrain.cell_at(at) not in SurveyNails.paths(GameState) or DrawnPaths.on_drawn_path(at, 1.2) or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
					return "Bad ground at %s." % at
				if not StationLayout.plazas().any(func(p: Dictionary) -> bool: return at.distance_to(StationLayout.point(p.at)) <= StationLayout.plaza_radius(p) + 7):
					return "Too far from the plaza."
				for lane: Array in lanes:
					if at.distance_to(Geometry2D.get_closest_point_to_segment(at, lane[0], lane[1])) < lane[2]:
						return "On a route."
				for other: Vector2 in MugTrays._sites(world, day) + SurveyNails.spots(GameState, day):
					if at.distance_to(other) < 4:
						return "Crowded another find."
			if seen.size() < 2 or before != hash(old._layout(world, day)):
				return "Missing lines or moved a find on %d day %d." % [world, day]
			for i: int in 3:
				if nests[i] != EggRuns.place(GameState, i, day):
					return "Moved an egg catcher."
			marks.append(before)
		marks.append(hash(old._scatter(world)))
		if marks.back() != scatter or hash(marks) != Eggs.BEFORE[mini(world, 39)]:
			return "The layout before the lines changed on %d." % world
	return ""

func _verts(part: MeshInstance3D) -> PackedVector3Array:
	return part.global_transform * part.mesh.get_faces()

func test_drawn_clearance_and_seating() -> String:
	GameState.new_farm()
	GameState.set_world_seed(384)
	var scene := Node3D.new()
	GameState.get_tree().root.add_child(scene)
	var posts := StationPlazas.new()
	scene.add_child(posts)
	for id: String in StationGifts.ids():
		for part: Dictionary in StationGifts.parts(id):
			var model := StationGiftModel.of(part, false, "Peas")
			scene.add_child(model)
			model.position = ForageView._ground(part.at)
			model.rotation.y = part.yaw
	var neighbors: Array[Rect2] = []
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh:
			continue
		var points := _verts(part)
		if points.is_empty():
			continue
		var foot := Rect2(Vector2(points[0].x, points[0].z), Vector2.ZERO)
		for v: Vector3 in points:
			foot = foot.expand(Vector2(v.x, v.z))
		neighbors.append(foot)
	var rack := WashLineView.Rack.new()
	scene.add_child(rack)
	rack.build(WashLine.deal(384, 3, 0))
	rack.rotation.y = PI / 4
	var problem := ""
	for slot: int in 3:
		var at := WashLine.place(GameState, slot, 3)
		if not at.is_finite():
			continue
		rack.position = ForageView._ground(at)
		for time: float in [0.0, 1.45]:
			rack.flutter(time, 2)
			var frame := _verts(rack.rail)
			for part: MeshInstance3D in rack.find_children("*", "MeshInstance3D", true, false):
				var low := INF
				var top := -INF
				var tip := Vector3.ZERO
				for v: Vector3 in _verts(part):
					var point := Vector2(v.x, v.z)
					var height := v.y - Terrain.height(point, GameState.dug)
					low = minf(low, height)
					if height >= 1 or Terrain.cell_at(point) != Terrain.cell_at(at):
						problem = "At head height or outside the cell."
					if top < v.y:
						top = v.y
						tip = v
					for box: Rect2 in neighbors:
						if box.grow(0.1).has_point(point):
							problem = "Clips a lamp, sign or gift."
				if part == rack.baskets and low > 0:
					problem = "Baskets in the air."
				if part in rack.pieces:
					var hung := false
					for j: int in frame.size():
						var end := j - 2 if j % 3 == 2 else j + 1
						if frame[j].distance_to(frame[end]) > 1.8 and Geometry3D.get_closest_point_to_segment(tip, frame[j], frame[end]).distance_to(tip) < 0.08:
							hung = true
							break
					if not hung:
						problem = "Laundry off the rope."
		CoopWalkers.stand(ME, ForageView._ground(at))
		rack.flutter(1.45, 2)
		for cloth: MeshInstance3D in rack.pieces:
			for v: Vector3 in _verts(cloth):
				if v.y > rack.position.y + 0.23:
					problem = "Walked through a loose shirt."
		CoopWalkers.out.erase(ME)
	scene.free()
	return problem

func test_deals() -> String:
	var tiers := {}
	for world: int in 40:
		for day: int in 20:
			for slot: int in 3:
				var row := WashLine.deal(world, day, slot)
				tiers[row.rarity] = true
				if row != WashLine.deal(world, day, slot) or row.items.size() not in [6, 7, 8]:
					return "Changed load."
				for mode: int in 3:
					for level: int in [1, 25, 50]:
						for i: int in row.items.size():
							var beat := WashLine.swing(row, i, level, mode)
							if beat.mid <= beat.width or beat.width < 350 or not WashLine.caught(beat, beat.mid):
								return "No time to peg."
							for side: int in [-1, 1]:
								if not WashLine.caught(beat, beat.mid + side * beat.width) or WashLine.caught(beat, beat.mid + side * (beat.width + 1)):
									return "Wrong edge."
	return "" if tiers.size() == 4 else "Missing rarity."

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := WashLine.place(farm, 0, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 8))
	if farm.wash_start(0, 3, 0).ok:
		return "Too far away."
	w.stand(ME, ForageView._ground(at))
	for table: Dictionary in [w.driving, w.rolling, w.riding, farm._fish_bites]:
		table[ME] = true if is_same(table, w.driving) else "rover_1"
		if farm.wash_start(0, 3, 0).ok:
			return "Busy hands or riding."
		table.erase(ME)
	if farm.wash_start(3, 3, 0).ok or farm.wash_start(0, 4, 0).ok or farm.wash_start(0, 3, -1).ok or farm.wash_start(0, 3, 0, "ghost").ok:
		return "Invalid turn."
	var a := farm.wash_start(0, 3, 0, ME, -14)
	if not a.ok or a != farm.wash_start(0, 3, 3, ME, -15) or not w.hands_busy(ME):
		return "Changed the turn."
	farm.wash_cancel(-14)
	var row := WashLine.deal(384, 3, 0)
	var ms: int = WashLine.swing(row, 0, a.level, a.mode).mid
	if ME not in farm._wash_turns or farm.wash_finish(a.ticket, 0, ms).ok or farm.wash_finish(a.ticket, 0, -1).ok:
		return "Late cancel or impossible press."
	farm.wash_cancel(-15)
	var b := farm.wash_start(0, 3, 0)
	if not b.ok or farm.wash_finish(a.ticket, 0, 0).ok or farm.wash_finish(b.ticket, 1, 0).ok:
		return "Stale or skipped press."
	var miss := farm.wash_finish(b.ticket, 0, 0)
	if miss.hat != ME or miss.pinned or farm.wash_finish(b.ticket, 1, 0).hat != "":
		return "No helmet catch or removal."
	farm._wash_turns[ME].until = -1
	farm.prune_shapes()
	if w.hands_busy(ME):
		return "Expired hands."
	var c := farm.wash_start(0, 3, 3)
	farm.dug[Terrain.cell_at(at)] = 1
	if WashLine.place(farm, 0, 3) == at or farm.wash_finish(c.ticket, 0, 0).ok:
		return "Stayed on dug ground."
	farm.dug.clear()
	c = farm.wash_start(0, 3, 3)
	if not c.ok or not farm.wash_finish(c.ticket, 0, 0).paid or farm.wash_start(0, 3, 0).ok:
		return "Off mode or daily limit."
	return ""

func test_save() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 1]}}
	GameState.wash_lines = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.wash_lines != book:
		return "Lost returns."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), WashLine.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": SurveyNails.LIMIT + 1, "done": {}}, {"day": 1, "done": {ME: [0, 1, 2, 3]}}, {"day": -1, "done": {}}, {"day": 0.0, "done": {}}, {"day": 1, "done": [], "extra": 0},
			{"day": 0, "done": {}, "extra": 1}, {"day": day, "done": []}, {"day": day, "done": {"nobody": [1]}},
			{"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}}, {"day": day, "done": {ME: [-1]}},
			{"day": day, "done": {ME: [3]}}, {"day": day, "done": {ME: [1, 1]}}]:
		data.wash_lines = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.wash_lines = {"day": day + 1, "done": {ME: [2]}}
	if GameState.farm_from_dict(data) != "" or not GameState.wash_lines.done.is_empty():
		return "Tomorrow counted today."
	data.erase("wash_lines")
	if GameState.farm_from_dict(data) != "" or not GameState.wash_lines.is_empty():
		return "Old save."
	GameState.wash_lines = book
	GameState.guest_ids["key"] = "player_2"
	GameState.wash_lines.done["player_2"] = [1]
	var signals: Array = []
	GameState.wash_lines_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.wash_lines.done:
		return "Forgotten friend kept a line."
	GameState.new_farm()
	return "" if GameState.wash_lines.is_empty() else "Laundry carried across farms."

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_friends() -> String:
	return _play(_friends)

func _send_press(guest: Node, action: StringName, args: Array) -> Dictionary:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _ask(guest, action, args)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := WashLine.place(farm, 0, 7)
	var args := [0, 7, 0, -14]
	_walk(who, at + Vector2.RIGHT * 12)
	if _send_press(guest, &"wash_start", args).ok:
		return "Guest pegged from far away."
	_walk(ME, at + Vector2.LEFT)
	_walk(who, at + Vector2.RIGHT)
	var host := farm.wash_start(0, 7, 0)
	guest.answer_timeout_ms = 150
	_host_end.drop = SessionScript.ANSWER
	if _send_press(guest, &"wash_start", args).ok or who not in farm._wash_turns:
		return "Start answer did not drop."
	var turn := _send_press(guest, &"wash_start", args)
	if not host.ok or not turn.ok or not turn.reverse or turn.ticket != farm._wash_turns[who].ticket:
		return "Guest missed the far end."
	for bad: Array in [[host.ticket, 0, 0], [turn.ticket, 0, 999999], [turn.ticket, -1, 0]]:
		if _send_press(guest, &"wash_finish", bad).ok:
			return "Bad ticket or timing."
	if _send_press(guest, &"wash_finish", [turn.ticket, 0, 0]).hat != ME:
		return "Friend missed the flying sock."
	var watcher := _join()
	if watcher == null or not _both(func() -> bool: return watcher.commands.walkers.gathering.has(who) and watcher.commands.walkers.gathering.has(ME)):
		return "Late watcher missed a pose."
	var pose: Dictionary = watcher.commands.walkers.gathering[who].find
	if pose.at != at or pose.hat != ME or not pose.reverse:
		return "Watcher missed the helmet."
	turn = _send_press(guest, &"wash_finish", [turn.ticket, 1, 0])
	var row := WashLine.deal(384, 7, 0)
	for i: int in row.items.size():
		farm._wash_turns[who].from -= 10000
		args = [turn.ticket, turn.step, WashLine.swing(row, i, turn.level, turn.mode).mid]
		if i == 0:
			guest.drop = SessionScript.COMMAND
			if _send_press(guest, &"wash_finish", args).ok or farm._wash_turns[who].answer.pinned:
				return "Dropped request counted."
		if i == row.items.size() - 1:
			_host_end.drop = SessionScript.ANSWER
			if _send_press(guest, &"wash_finish", args).ok or who in farm._wash_turns:
				return "Lost payment reply."
		turn = _send_press(guest, &"wash_finish", args)
		if not turn.ok or turn.pinned != i + 1 or turn != _send_press(guest, &"wash_finish", args):
			return "Replay changed a peg."
	if not turn.paid or farm.skill_xp("field_ops", who) != turn.xp or farm.skill_xp("field_ops", ME) or farm.skill_xp("field_ops", watcher.commands.state.local_player_id):
		return "Wrong player paid."
	farm.walkers_node._go_in(who)
	if _send_press(guest, &"wash_start", [1, 7, 0, -16]).ok:
		return "Guest started after going in."
	guest.leave()
	return "" if _both(func() -> bool: return who not in _host_end.players and who not in farm._wash_answers) else "Kept an old answer."

func test_page() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameClock.paused, CoopWalkers.out.duplicate(true)]
	var config := GameSettings._config()
	var mini := MinigameSettings._config()
	GameSettings._file = ConfigFile.new()
	MinigameSettings._file = ConfigFile.new()
	GameSettings._file.set_value("sound", "volume", 0)
	GameSettings._file.set_value("screen", "text_size", 1.25)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	GameState.new_farm()
	GameState.set_world_seed(384)
	GameClock.paused = true
	var problem := ""
	for mode: int in 4:
		MinigameSettings._file.set_value(MinigameSettings.SECTION, "mode", mode)
		GameSettings._file.set_value(GameSettings.SECTION, GameSettings.KEY_REDUCED_EFFECTS, mode == 1)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(mode + 2, 12)
		var day := GameClock.get_day_index()
		CoopWalkers.stand(ME, ForageView._ground(WashLine.place(GameState, 0, day)))
		var page := WashLineUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day)
		for frame: int in 4:
			await root.get_tree().process_frame
		problem = await _buttons(page)
		page.close()
		if problem != "":
			break
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameClock.paused = old[2]
	CoopWalkers.out.assign(old[3])
	GameSettings._file = config
	MinigameSettings._file = mini
	return problem

func _buttons(page: WashLineUI) -> String:
	var input := InputHelper.new()
	if not page._peg.has_focus() or page._turn.is_empty() or not page.get_rect().encloses(page._panel.get_global_rect()):
		return "No turn, bad focus or oversize panel."
	input._press(page._peg, "key")
	if page._turn.step:
		return "Opening key acted."
	page._process(0.1)
	var off: bool = page._turn.mode == MinigameSettings.Mode.OFF
	if not off:
		page._start_ms -= 600
		GameState._wash_turns[ME].from -= 1000
		input._press(page._peg, "mouse")
		if page._turn.hat != ME:
			return "No hat."
		page._start_ms -= 600
		input._press(page._peg, "pad")
		if page._turn.hat != "":
			return "Hat stuck."
	for i: int in (1 if off else page._row.items.size()):
		page._start_ms = Time.get_ticks_msec() - page._beat.mid
		GameState._wash_turns[ME].from -= 10000
		input._press(page._peg, ["mouse", "key", "pad"][i % 3])
		if not off and page._turn.pinned != i + 1:
			return "Missed peg %d." % i
	var old_spot := page._peg.get_global_rect().get_center()
	await page.get_tree().process_frame
	if page._back.get_global_rect().has_point(old_spot):
		return "Close moved under the mouse."
	input._press(page._peg, "mouse")
	input._press(page._back, "key")
	if page._pending or page._closed or not page._track.has_focus() or page._sound.playing or "XP" not in page._hint.text:
		return "Double press, sound or missing reward."
	return ""

func test_refused_lost_then_reload() -> String:
	GameState.new_farm()
	var day := GameClock.get_day_index()
	GameState.set_world_seed(384)
	CoopWalkers.stand(ME, ForageView._ground(WashLine.place(GameState, 0, day)))
	var root := GameState.get_tree().root
	var page := WashLineUI.new()
	var held := RoverController.input_blocked
	var old := [FarmCommands.guest, FarmCommands.remote]
	var sent := []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		sent.append([action, args])
		if action == &"wash_start":
			return {"ok": true, "ticket": 17, "reverse": false, "mode": 0, "step": 2, "pinned": 2, "hat": "", "paid": false, "level": 1}
		if action == &"wash_cancel":
			return ""
		if sent.size() == 2:
			return {"ok": false, "reason": "Wait here."}
		if sent.size() == 3:
			return null
		await root.get_tree().process_frame
		return {"ok": true, "paid": true, "pinned": 8, "xp": 7}
	root.add_child(page)
	page.start(0, day)
	page._process(0.1)
	var problem := ""
	for i: int in 3:
		page._start_ms -= 1000
		page._press()
		if i == 0 and (page._hint.text != "Wait here." or page._turn.pinned != 2 or not page._peg.has_focus()):
			problem = "Refusal lost the player's work."
		if i == 1 and (not page._lost or sent[1] != sent[2]):
			problem = "Lost reply changed the press."
	GameState.farm_loaded.emit()
	if not page._closed or RoverController.input_blocked != held or [&"wash_cancel", [17]] not in sent:
		problem = "Reload left a pending page."
	page.close()
	await root.get_tree().process_frame
	FarmCommands.guest = old[0]
	FarmCommands.remote = old[1]
	return problem
