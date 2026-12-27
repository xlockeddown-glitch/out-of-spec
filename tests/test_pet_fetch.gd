extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const START := Vector2(0, 38)


func _pet(farm: Node, who: String, kind: String = "hen") -> void:
	farm.grant_pet(kind, "gift", who)
	farm.set_active_pet(kind, who)
	farm._walkers().stand(who, Vector3(START.x, 0, START.y))


func _farm(check: Callable) -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(819)
	farm.walkers_node = WalkersScript.new()
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, 12)
	_pet(farm, ME)
	var result: Variant = check.call(farm)
	GameClock.elapsed_days = held
	farm.walkers_node.free()
	farm.free()
	return result if result is String else "Stopped early."


func test_paid_once() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 6):
			if PetFetch.start(farm, ME, "hen", n, 0.5, 0) != "":
				return "Missing throw."
			PetFetch.advance(farm, 12)
			var before: Dictionary = farm.fetch_books.duplicate(true)
			PetFetch.start(farm, ME, "hen", n, 0.5, 0)
			if farm.skill_xp("taming", ME) != mini(n, 3) or before != farm.fetch_books or not farm.fetch_runs.is_empty():
				return "Replay paid twice or changed the book."
		GameClock.elapsed_days = 1.0
		PetFetch.start(farm, ME, "hen", 6, 0.5, 0)
		return "" if farm.skill_xp("taming", ME) == 4 and farm.player_pets[ME].days.is_empty() else "Day or outing credit.")


func test_book() -> String:
	return _farm(func(farm: Node) -> String:
		PetFetch.start(farm, ME, "hen", 1, 0.5, 0)
		var saved: Dictionary = farm.farm_to_dict()
		if saved.has("fetch_runs") or farm.farm_from_dict(saved) != "" or not farm.fetch_runs.is_empty() or not farm.fetch_books[ME].pets.hen:
			return "Lost a sticker or kept a run."
		for bad: Variant in [NAN, INF, -1, 1.5, "1", true, PetFetch.LIMIT + 1]:
			saved.fetch_books[ME].best = bad
			if farm.farm_dict_problem(saved) == "":
				return "Bad best accepted."
		saved.fetch_books[ME].best = 0
		for key: String in ["pets", "finds"]:
			saved.fetch_books[ME][key].bogus = true
			if farm.farm_dict_problem(saved) == "":
				return "Unknown sticker."
			saved.fetch_books[ME][key].erase("bogus")
		saved.erase("fetch_books")
		return "" if farm.farm_from_dict(saved) == "" and farm.fetch_books.is_empty() else "Old save.")


func test_seed() -> String:
	var seen: Dictionary = {}
	var count := 0
	for n: int in 4096:
		var found := PetFetch.find_for(819, 0, ME, n)
		if found != PetFetch.find_for(819, 0, ME, n):
			return "Find changed."
		if found != "":
			count += 1
			seen[found] = true
	return "" if seen.size() == 6 and abs(count - 512) < 90 else "Find odds."


func test_water() -> String:
	return _farm(func(farm: Node) -> String:
		# Clear sight across the bank. A wall before the water would hide a wet landing.
		var at := PetFetch.landing(farm, Vector2(92, -82), Vector2.UP, 10)
		return "" if not FirstWheels.wading(at) and at.y < -82 and at.y > -85 else "Wet toy at %s." % at)


func test_deadline() -> String:
	return _farm(func(farm: Node) -> String:
		PetFetch.start(farm, ME, "hen", 1, 1.0, 0)
		# Simulate a stalled return beyond even the longest normal path.
		farm.fetch_runs[ME].toy += Vector2.UP * 40
		PetFetch.advance(farm, 12.0)
		return "" if farm.fetch_runs.is_empty() else "Still running after 12 s.")


func test_obstacles() -> String:
	return _farm(func(farm: Node) -> String:
		var goal := START + Vector2.UP * 12
		if PetFetch.landing(farm, START, Vector2.UP, 12) != goal:
			return "Test lane blocked at %s." % PetFetch.landing(farm, START, Vector2.UP, 12)
		farm.stone_pieces[Vector2i(0, 15)] = StonePieces.WALL
		var wall := PetFetch.landing(farm, START, Vector2.UP, 12)
		farm.stone_pieces.clear()
		farm.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(0, 0, 32)))
		var rover := PetFetch.landing(farm, START, Vector2.UP, 12)
		var edge := PetFetch.landing(farm, Vector2(115, 0), Vector2.RIGHT, 12)
		if edge.x >= 120 or edge.x <= 115 or wall.y <= 32 or wall.y >= 33 or rover.y <= 33 or rover.y >= 35:
			return "Wrong landings %s, %s, %s." % [edge, wall, rover]
		return "")


const World := preload("res://tests/test_claim_world.gd")


func test_farm_buttons() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	var paused := GameClock.paused
	GameClock.paused = true
	GameState.set_world_seed(819)
	GameState.fetch_books.clear()
	_pet(GameState, ME)
	var scene: Node = await world._open_farm()
	var result: Variant = await _buttons(world, scene, scene._hud.get_parent().get_node("FetchRound"))
	world._end_farm(scene)
	world._put_back(saved)
	MinigameSettings.set_mode(mode)
	GameClock.paused = paused
	return result if result is String else "Controls stopped early."


func _buttons(world: World, scene: Node, panel: Control) -> String:
	await world._stand(START)
	await world._park(scene, START + Vector2.RIGHT * 2.5)
	await world._stand(START)
	var root := world._tree().root
	if world._verb(scene) != scene.VERB_ROVER or not panel.visible:
		return "Lost rover prompt or throw button: %s, %s." % [scene.verb_target(), panel.visible]
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_RIGHT_STICK
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	var key := world._press(KEY_SPACE)
	for mode: int in [0, 0, MinigameSettings.Mode.RELAXED, PetFetch.OFF]:
		MinigameSettings.set_mode(mode)
		panel._process(0)
		var n: int = GameState.fetch_books.get(ME, {}).get("total", 0)
		var press: InputEvent = [key, mouse, pad, key][n]
		mouse.position = panel.get_global_rect().get_center()
		press.pressed = true
		root.push_input(press, true)
		panel._process(0.625)
		if GameState.fetch_runs.has(ME) != (mode == PetFetch.OFF):
			return "Wrong hold for %d." % n
		press.pressed = false
		root.push_input(press, true)
		var run: Dictionary = GameState.fetch_runs.get(ME, {})
		if run.is_empty() or not is_equal_approx(PetFetch.toss(run), 6):
			return "No middle throw %d: %s." % [n, run]
		PetFetch.advance(GameState, 5.32 if n in [1, 2] else 6.0)
		panel._process(0)
		if mode != PetFetch.OFF:
			mouse.position = panel.get_global_rect().get_center()
			press.pressed = true
			root.push_input(press, true)
			press.pressed = false
			root.push_input(press, true)
		if (run.caught == ME) != (n != 1) or GameState.fetch_books[ME].best != 1:
			return "Wrong catch or record %d: %s." % [n, run]
		if n == 1:
			PetFetch.advance(GameState, 0.68)
			if GameState.fetch_catch(ME, run.number, ME) == "":
				return "Replayed an early press."
		PetFetch.advance(GameState, 4)
	var gate := Node.new()
	gate.add_user_signal(&"answer")
	var remote := FarmCommands.remote
	FarmCommands.guest = true
	FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
		await Signal(gate, &"answer")
		return null
	panel._process(0)
	root.push_input(world._press(KEY_SPACE))
	var sent: bool = panel._waiting
	CoopWalkers.forgotten.emit()
	gate.emit_signal(&"answer")
	gate.free()
	FarmCommands.guest = false
	FarmCommands.remote = remote
	if not sent or panel._waiting or FarmCommands._waiting or GameState.fetch_books[ME].total != 4:
		return "Lost reply left a wait or threw twice."
	MinigameSettings.set_mode(0)
	panel._process(0)
	root.push_input(world._press(KEY_SPACE))
	GameState.farm_loaded.emit()
	return "" if panel._held == null else "Still charging after load."


func test_all_kinds() -> String:
	return _farm(func(farm: Node) -> String:
		var n := 0
		for id: StringName in DataManager.get_ids(Pets.TABLE, "species"):
			_pet(farm, ME, id)
			n += 1
			if not PetFollower.FETCH_LINES.has(String(id)) or farm.fetch_throw(id, n, 1.0, 0, ME) != "":
				return "No run for " + id
			var run: Dictionary = farm.fetch_runs[ME]
			if run.home.distance_to(run.toy) > (4.0 if id == &"tortoise" else 12.0):
				return "Too far."
			var pet := PetFollower.new()
			pet.species_id = id
			GameState.get_tree().root.add_child(pet)
			var target := Node3D.new()
			GameState.get_tree().root.add_child(target)
			target.position = GolfCart.ground(farm, run.home)
			var center := PetFetch.toss(run)
			PetFetch.advance(farm, (center - 0.9) * 0.5)
			pet._fetch(target, ME, run, 0.05)
			var pickup := GolfCart.flat(pet.global_position)
			PetFetch.advance(farm, center - run.age)
			pet._fetch(target, ME, run, 0.05)
			var returned := GolfCart.flat(pet.global_position)
			pet.free()
			target.free()
			if not pickup.is_equal_approx(run.toy) or returned.distance_to(run.home) > 1.36 or center > 12:
				return "Missed a leg for " + id
			if farm.fetch_catch(ME, n, ME) != "" or farm.fetch_catch(ME, n, ME) == "":
				return "Missed toss or repeated catch."
			PetFetch.advance(farm, 12 - run.age)
			if farm.fetch_runs.has(ME):
				return "Pet still out."
		return "" if farm.fetch_books[ME].pets.size() == n else "Missing pet stickers.")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_together() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		_pet(farm, ME)
		_pet(farm, who, "goat")
		if _ask(guest, &"fetch_throw", ["hen", 1, 0.5, 0]) == "":
			return "Borrowed the host's hen."
		if farm.fetch_throw("hen", 1, 0.5, 0, ME) != "" or _ask(guest, &"fetch_throw", ["goat", 1, 0.5, 0]) != "":
			return "Two throws refused."
		if not _both(func() -> bool: return copy.fetch_runs == farm.fetch_runs and copy.fetch_books == farm.fetch_books):
			return "Missing path."
		PetFetch.advance(farm, PetFetch.toss(farm.fetch_runs[ME]))
		_walk(who, START + Vector2.RIGHT * 5)
		if _ask(guest, &"fetch_catch", [ME, 1]) == "":
			return "Caught from too far away."
		_walk(who, START + Vector2.UP)
		if _ask(guest, &"fetch_catch", [ME, 1]) != "" or _ask(guest, &"fetch_catch", [ME, 1]) == "":
			return "A friend must catch exactly once."
		if farm.fetch_runs[ME].caught != who or farm.fetch_books[ME].best != 1 or farm.fetch_books[who].best != 0:
			return "Wrong streak."
		guest.leave()
		if not _both(func() -> bool: return not farm.fetch_runs.has(who)):
			return "Still fetching after leaving."
		return "" if farm.fetch_books[who].pets.goat else "Guest lost a sticker.")


func test_cancel_and_bad_sync() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 4):
			_pet(farm, ME)
			farm.fetch_throw("hen", n, 0.5, 0, ME)
			var bad: Dictionary = farm.fetch_runs.duplicate(true)
			for key: String in ["age", "toy", "find", "kind", "mode"]:
				var broken: Dictionary = bad.duplicate(true)
				broken[ME][key] = {"age": NAN, "toy": Vector2.INF, "find": "bad", "kind": "bad", "mode": true}[key]
				if PetFetch.valid_runs(broken, farm.fetch_books):
					return "Bad sync " + key
			match n:
				1: farm.set_active_pet("", ME)
				2: farm.walkers_node.out.clear()
				3: farm.player_places[ME] = [ZonePresence.DOME, 0]
			PetFetch.advance(farm, 0.01)
			if farm.fetch_runs.has(ME):
				return "Still out after leaving %d." % n
		return "")


func test_stickers() -> String:
	return _farm(func(farm: Node) -> String:
		farm.fetch_throw("hen", 1, 0.5, 0, ME)
		var run: Dictionary = farm.fetch_runs[ME]
		PetFetch.advance(farm, PetFetch.toss(run))
		farm.fetch_catch(ME, 1, ME)
		farm.fetch_books[ME].finds[PetFetch.FINDS[0]] = true
		var page: Dictionary = Notebook.sections(Notebook.ANIMALS, farm, ME).back()
		var other: Dictionary = Notebook.sections(Notebook.ANIMALS, farm, "player_2").back()
		if page.title != "FETCH" or not page.whose.ends_with("1") or page.rows.size() != 15:
			return "Missing best or rows."
		for row: Dictionary in other.rows:
			if row.found or row.text == "":
				return "Shared a private sticker or lost a hint."
		return "" if page.rows[0].found and page.rows[9].found else "Missing stickers.")
