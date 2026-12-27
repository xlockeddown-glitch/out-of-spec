extends "res://tests/coop_farm.gd"

const Rules := preload("res://scripts/world/horseshoes.gd")
const View := preload("res://scripts/world/horseshoe_view.gd")
const World := preload("res://tests/test_claim_world.gd")
const ME := GameState.HOST_PLAYER_ID
const LINE := Vector2(13, 50.3)


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(823)
	farm.walkers_node = WalkersScript.new()
	var before := GameClock.elapsed_days
	GameClock.elapsed_days = 0
	farm.walkers_node.stand(ME, Vector3(LINE.x, 0, LINE.y))
	var answer: Variant = check.call(farm)
	GameClock.elapsed_days = before
	farm.walkers_node.free()
	farm.free()
	return answer if answer is String else "Stopped early."


func test_lanes() -> String:
	var posts: Array[Vector2] = []
	for id: StringName in RoadLamps.lamp_ids():
		posts.append_array(DrawnPosts.lamps(id))
	for plaza: Dictionary in StationLayout.plazas():
		posts.append_array(DrawnPosts.plaza_lamps(plaza))
		posts.append(DrawnPosts.plaza_sign(plaza))
	for sign: Dictionary in ExitSignposts.signs():
		posts.append(DrawnPosts.exit_sign(sign))
	for at: Vector2 in Rules.SITES:
		var box := Rules.lane(at)
		for post: Vector2 in posts:
			if box.grow(0.8).has_point(post):
				return "Post at %s." % post
		for id: String in NpcRounds.ids():
			var route := NpcRounds.route_points(id)
			for i: int in route.size():
				if route[i].zone == "farm" and route[i-1].zone == "farm" and NpcDetours.hits_any(route[i-1].at, route[i].at, [box.grow(0.3)]):
					return "Across %s's walk." % id
		var heights := Vector2(INF, -INF)
		var sand := heights
		for x: int in 25:
			for y: int in 72:
				var p := box.position + Vector2(x, y) * 0.1
				var h := Terrain.height(p, GameState.dug, true)
				heights = Vector2(minf(h, heights.x), maxf(h, heights.y))
				if absf(p.x - at.x) <= 1 and absf(p.y - at.y) <= 1:
					sand = Vector2(minf(h, sand.x), maxf(h, sand.y))
				if DrawnPaths.on_drawn_path(p, 1) or BiomeData.on_road(p):
					return "On a road or path at %s." % p
		if heights.y - heights.x > 0.65 or sand.y - sand.x > (0.06 if at == Rules.SITES[0] else 0.22):
			return "Too steep at %s." % at
	return _farm(func(farm: Node) -> String:
		for world: int in [823, 384, 818, 1, 42]:
			farm.set_world_seed(world)
			for at: Vector2 in Rules.SITES:
				if Rules.site(farm) != at:
					return "Wrong site for seed %d." % world
				var box := Rules.lane(at)
				for prop: Dictionary in EnvScatter.permanent_props(world):
					if box.grow(0.8 * prop.scale).has_point(prop.at):
						return "Fixed prop in lane."
				for piece: Dictionary in MapFillNear.layout(world):
					if "orchard" in str(piece.place) and box.grow(piece.radius).has_point(piece.at):
						return "Orchard in lane."
				farm.dug[Terrain.cell_at(at)] = 1
			if Rules.site(farm).is_finite() or farm.dug.size() != 3:
				return "Covered old digging."
			farm.dug.clear()
		farm.structures[Terrain.cell_at(Rules.SITES[0])] = {"kind": "tool_barn", "rot": 0}
		return "" if Rules.site(farm) == Rules.SITES[1] and farm.structures.size() == 1 else "Built save.")


func _pitch(farm: Node, n: int, aim: float = 0, power: float = 0.6, line: int = 0, mode: int = 0) -> String:
	var day := GameClock.get_day_index()
	Rules.advance(farm, 1)
	return farm.swing_shoe(n, day, line, mode, ME) + farm.pitch_shoe(n, day, aim, power, line, mode, ME)


func test_duplicate_release() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 5):
			if _pitch(farm, n) != "":
				return "No throw."
			var before: Dictionary = farm.pitch_runs.duplicate(true)
			# The reply was lost. Repeat both packets, including the paying fourth.
			var repeated: String = farm.pitch_shoe(n, 1, 0.0, 0.6, 0, 0, ME)
			Rules.advance(farm, 1)
			if repeated == "" or farm.swing_shoe(n, 1, 0, 0, ME) == "" or farm.pitch_runs[ME].shots != before[ME].shots:
				return "Repeated throw counted twice."
		return "" if farm.skill_xp("stamina", ME) == 1 else "Repeated pay.")


func test_daily_limit() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 21):
			if n == 17:
				GameClock.elapsed_days = 1
			if _pitch(farm, n, 1, 0) != "" or farm.skill_xp("stamina", ME) != mini(3, n / 4) + int(n == 20):
				return "Wrong daily XP at shoe %d." % n
		return "")


func test_rover_and_leaving() -> String:
	return _farm(func(farm: Node) -> String:
		var w: Node = farm.walkers_node
		if farm.swing_shoe(1, 1, 0, 0, ME) != "":
			return "No swing."
		for bad: float in [NAN, INF, -1.1, 1.2]:
			if farm.pitch_shoe(1, 1, bad, 0.6, 0, 0, ME) == "" or farm.pitch_shoe(1, 1, 0, bad, 0, 0, ME) == "":
				return "Invalid throw."
		w.riding[ME] = "rover_1"
		if farm.pitch_shoe(1, 1, 0, 0.6, 0, 0, ME) == "":
			return "Accepted a release from a rover."
		Rules.advance(farm, 1)
		w.riding.clear()
		if farm.pitch_runs[ME].has("shots") or _pitch(farm, 2) != "":
			return "Kept the round in the rover."
		w.stand(ME, Vector3.ZERO)
		Rules.advance(farm, 1)
		return "" if not farm.pitch_runs[ME].has("shots") and farm.swing_shoe(3, 1, 0, 0, ME) != "" else "Threw from home.")


func test_results_and_firsts() -> String:
	return _farm(func(farm: Node) -> String:
		var leaners := 0
		var close := 0
		for n: int in range(1, 129):
			if _pitch(farm, n, 0.4) != "":
				return "Short round."
			var r: Dictionary = farm.pitch_runs[ME]
			if r.shots[-1].z == 2:
				if r.first != (leaners == 0):
					return "Wrong leaner cheer."
				leaners += 1
			elif r.shots[-1].z == 1:
				close += 1
		if leaners < 6 or leaners > 28 or close + leaners != 128:
			return "Near misses gave %d leaners." % leaners
		for i: int in 4:
			if _pitch(farm, 129 + i, 0, 0 if i == 3 else 0.6) != "":
				return "No ring."
			var r: Dictionary = farm.pitch_runs[ME]
			if r.shots[-1].z != [3, 4, 4, 0][i] or r.first != (i == 1):
				return "Wrong result or double cheer."
		return "")


func test_twists() -> String:
	return _farm(func(farm: Node) -> String:
		if Rules.band(1) <= Rules.band(0) or Rules.wind(823, 1, 3, 1) != 0 or Rules.wind(823, 1, 3, 0) == 0:
			return "Easy or breeze."
		if farm.swing_shoe(1, 1, 1, 0, ME) == "":
			return "Far too soon."
		for i: int in 4:
			farm.player_skill_xp[ME] = {"stamina": farm.xp_for_level([3, 6, 10, 10][i])}
			if i == 1:
				farm.walkers_node.stand(ME, Vector3(13, 0, 51.3))
			if _pitch(farm, i + 1, -Rules.wind(823, 1, 3, 0), 0.6, int(i > 0)) != "" or farm.pitch_runs[ME].news != [0, 1, 2, -1][i]:
				return "Missing or repeated twist %d." % i
		return "")


func test_book_and_sync() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 6):
			if _pitch(farm, n) != "":
				return "No shoe."
		var saved: Dictionary = farm.farm_to_dict()
		if saved.has("pitch_runs") or farm.farm_from_dict(saved) != "" or not farm.pitch_runs.is_empty() or farm.pitch_book[ME] != PackedInt32Array([1, 1, 2]):
			return "Saved a round or lost pay."
		for bad: Variant in [[1, 0, 0], PackedInt32Array([0]), PackedInt32Array([2, 0, 0]), PackedInt32Array([1, 4, 0]), PackedInt32Array([-1, 1, 0]), PackedInt32Array([0, 0, 32])]:
			saved.pitch_book[ME] = bad
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a broken tally."
		saved.pitch_book = {"player_5": PackedInt32Array([0, 1, 2])}
		if farm.farm_dict_problem(saved) == "" or not Rules.valid({ME: PackedInt32Array([0, 1, 2])}, {}, [], 0):
			return "Unknown guest or day zero."
		saved.erase("pitch_book")
		return "" if farm.farm_from_dict(saved) == "" and farm.pitch_book.is_empty() else "Old save.")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_two_players_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other := _join()
		if other == null:
			return "Missing friend."
		CoopSession.players.assign(_host_end.players)
		for end: Node in [guest, other]:
			_walk(end.commands.state.local_player_id, LINE)
			var reply: Variant = _ask(end, &"swing_shoe", [1, 7, 0, 0])
			if reply != "":
				return "No shared swing. %s" % reply
		for end: Node in [guest, other]:
			if _ask(end, &"pitch_shoe", [1, 7, 0.1, 0.6, 0, 0]) != "" or _ask(end, &"pitch_shoe", [1, 7, 0.1, 0.6, 0, 0]) == "":
				return "Bad guest release."
		var late := _join()
		if not late or farm.pitch_runs.size() != 2 or late.commands.state.pitch_runs != farm.pitch_runs:
			return "Lost a flight on joining."
		var bad: Dictionary = farm.pitch_runs.duplicate(true)
		bad.values()[0].shots.append(Vector3.INF)
		return "" if not Rules.valid(farm.pitch_book, bad, farm.guest_ids.values(), 7) else "Broken sync.")


func test_bram() -> String:
	var stop := NpcRounds.pose({}, "bram", 20)
	var turn := View.bram_turn(823, 7, 20.3)
	if stop.at != View.BRAM or stop.walking or turn.is_empty() or turn.shots.is_empty() or turn != View.bram_turn(823, 7, 20.3):
		return "Bram missed his turn."
	return "" if View.bram_turn(823, 7, 21).is_empty() else "Stayed after closing."


func test_walk_controls() -> String:
	var world := World.new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	var effects := GameSettings.reduced_effects()
	var paused := GameClock.paused
	GameClock.paused = true
	GameState.set_world_seed(823)
	GameState.pitch_book.clear()
	GameState.pitch_runs.clear()
	var scene: Node = await world._open_farm()
	await world._stand(LINE)
	var answer: Variant = await _buttons(world, scene._pitch)
	world._end_farm(scene)
	world._put_back(saved)
	GameSettings.set_reduced_effects(effects)
	MinigameSettings.set_mode(mode)
	GameClock.paused = paused
	return answer if answer is String else "Buttons stopped early."


func _buttons(world: World, panel: Control) -> String:
	var root := world._tree().root
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	for i: int in 4:
		MinigameSettings.set_mode([0, 0, 1, 3][i])
		panel._process(0)
		if not panel.visible:
			return "No pitch prompt."
		mouse.position = panel.get_global_rect().get_center()
		var press: InputEvent = [world._press(KEY_SPACE), mouse, pad, world._press(KEY_SPACE)][i]
		press.pressed = true
		root.push_input(press, true)
		panel._process(1.44)
		if i != 3 and (not panel.held or not is_equal_approx(panel.power, 0.42 if i == 2 else 0.6)):
			return "Wrong swing %d." % i
		if i == 3 and GameState.pitch_runs[ME].shots.size() != 4:
			return "Off needed a release."
		press.pressed = false
		root.push_input(press, true)
		GameSettings.set_reduced_effects(i == 1)
		Rules.advance(GameState, 1)
		panel.pit._process(0)
		panel._process(0)
		if GameState.pitch_runs[ME].shots.size() != i + 1 or panel.last == "":
			return "Lost throw %d." % i
		if i == 1 and (panel.pit.cap.rotation.y != 0 or panel.pit.sets[ME].get_child(8).visible):
			return "Effects stayed on."
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant: return null
	root.push_input(world._press(KEY_SPACE), true)
	var lost: bool = panel.note == FarmCommands.MAYBE_DONE_TEXT
	panel._process(0)
	FarmCommands.remote = func(_action: StringName, _args: Array) -> String:
		await world._frames()
		return "Late refusal"
	root.push_input(world._press(KEY_SPACE), true)
	var waiting: bool = panel.waiting and FarmCommands._waiting
	root.push_input(world._press(KEY_ESCAPE), true)
	FarmCommands.remote = remote
	FarmCommands.guest = false
	await world._frames(3)
	if not lost or not waiting or FarmCommands._waiting or panel.note != "" or panel.visible:
		return "A lost or late reply kept the wait."
	panel.reset()
	panel._process(0)
	MinigameSettings.set_mode(0)
	panel._process(0)
	root.push_input(world._press(KEY_SPACE), true)
	if not panel.held:
		return "No hold before load."
	GameState.farm_loaded.emit()
	return "" if not panel.held and not panel.waiting else "Held through load."
