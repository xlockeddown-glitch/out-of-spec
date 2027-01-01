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
		farm.rover_transforms.erase(GameState.ROVER)
		farm.dug[Vector2i(0, 15)] = 1
		var pit := PetFetch.landing(farm, START, Vector2.UP, 12)
		farm.dug.clear()
		var kind := Structures.kinds().filter(Structures.blocks)[0] as String
		farm.structures[Vector2i(0, 15)] = {"kind": kind, "rot": 0}
		var built := PetFetch.landing(farm, START, Vector2.UP, 12)
		farm.structures.clear()
		if pit.y <= 32 or pit.y >= 33 or built.y <= 32 or built.y >= 33 or PetFetch.landing(farm, START, Vector2.UP, 12) != goal:
			return "Wrong pit %s or %s %s." % [pit, kind, built]
		return "")


const World := preload("res://tests/test_claim_world.gd")


func test_farm_buttons() -> String:
	return await _on_farm(_buttons)


func test_room_on_screen() -> String:
	return await _on_farm(_room)


func _on_farm(check: Callable) -> String:
	var world: World = World.new()
	var saved := world._saved()
	var mode := MinigameSettings.mode()
	var paused := GameClock.paused
	GameClock.paused = true
	GameState.set_world_seed(819)
	GameState.fetch_books.clear()
	_pet(GameState, ME)
	var scene: Node = await world._open_farm()
	var result: Variant = await check.call(world, scene, scene._hud.get_parent().get_node("FetchRound"))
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
	if panel._held != null:
		return "Still charging after load."
	return await _broken_off(world, panel)


## A panel, a pause or a lost window ends a hold, but not the wait for an answer.
func _broken_off(world: World, panel: Control) -> String:
	await world._stand(START)  # A load clears the places.
	var root := world._tree().root
	var release := world._press(KEY_SPACE)
	release.pressed = false
	var stops: Array[Callable] = [func() -> void: RoverController.input_blocked = true; panel._process(0),
		func() -> void: panel.notification(Node.NOTIFICATION_PAUSED),
		func() -> void: panel.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)]
	var blocked := RoverController.input_blocked
	var remote := FarmCommands.remote
	var said: Array[String] = []
	var hear := func(text: String) -> void: said.append(text)
	GameState.phone_message.connect(hear)
	var problem := ""
	for n: int in stops.size():
		panel._process(0)
		root.push_input(world._press(KEY_SPACE))
		var held: bool = panel._held != null
		stops[n].call()
		root.push_input(release)
		RoverController.input_blocked = blocked
		if not held or panel._held != null or panel.is_in_group(FarmToolbar.BUSY_GROUP) or not GameState.fetch_runs.is_empty():
			problem = "Hold %d went on." % n
			break
		var gate := Node.new()
		gate.add_user_signal(&"answer")
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			await Signal(gate, &"answer")
			return "Answer %d." % n
		panel._process(0)
		root.push_input(world._press(KEY_SPACE))
		root.push_input(release)
		var sent: bool = panel._waiting
		stops[n].call()
		gate.emit_signal(&"answer")
		gate.free()
		RoverController.input_blocked = blocked
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if not sent or panel._waiting or said != ["Answer %d." % n]:
			problem = "Answer %d got lost: %s, %s." % [n, sent, said]
			break
		said.clear()
	GameState.phone_message.disconnect(hear)
	return problem


## The panel stays clear of a two-line hint and of the lake's caption.
func _room(world: World, scene: Node, panel: Control) -> String:
	await world._stand(START)
	await world._park(scene, START + Vector2.RIGHT * 12)
	await world._stand(START)
	scene._show_inspect("A long line of news for the foot of the screen. ".repeat(4))
	await world._frames(4)
	var chip: Control = panel.get_parent().get_node("HintChip")
	if not panel.visible or not chip.visible or chip.size.y < 60 or chip.get_global_rect().intersects(panel.get_global_rect()):
		return "Over the hint: %s, %s." % [chip.get_global_rect(), panel.get_global_rect()]
	scene._inspect_left = 0.0
	var lake: Dictionary = GameState.pucker_state
	await world._stand(Vector2(94, -80.5))
	for state: Dictionary in [{"mark": "stocked", "day": 0}, {"mark": "q7", "day": 0, "refuge": "cove"}]:
		GameState.pucker_state = state
		GameState.pucker_changed.emit()
		await world._frames(3)
	var picture: Node = scene._pucker_lake.opening()
	var problem := "No opening."
	if picture != null:
		picture._process(18.5)
		await world._frames(4)
		var top: float = panel.world.clear_rect().size.y - picture.caption_height()
		problem = "" if panel.visible and picture.caption_height() > scene._hint_clear() and panel.position.y + panel.size.y < top \
			else "Over the caption: %s, %s, %s." % [panel.visible, picture.caption_height(), panel.get_rect()]
		picture.finish()
	GameState.pucker_state = lake
	GameState.pucker_changed.emit()
	return problem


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


## The guest's bar is behind the host's clock, so a press in time can come in late.
func test_a_late_guest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_pet(farm, ME)
		_pet(farm, who, "goat")
		var n := 0
		# Seconds past the band, who presses, and whether it counts.
		for turn: Array in [[PetFetch.LATE_S - 0.05, who, true], [PetFetch.LATE_S + 0.05, who, false], [0.05, ME, false], [-0.05, ME, true]]:
			n += 1
			farm.fetch_throw("hen", n, 0.5, 0, ME)
			var run: Dictionary = farm.fetch_runs[ME]
			run.age = PetFetch.toss(run) + PetFetch.width(run) + turn[0]
			for again: bool in [false, true]:
				var said: Variant = farm.fetch_catch(ME, n, ME) if turn[1] == ME else _ask(guest, &"fetch_catch", [ME, n])
				if (said == "") != (turn[2] and not again):
					return "Turn %d, again %s: %s" % [n, again, said]
			PetFetch.cancel(farm, ME)
		farm.fetch_throw("hen", 5, 0.5, 0, ME)
		var early: Dictionary = farm.fetch_runs[ME]
		early.age = PetFetch.toss(early) - PetFetch.width(early) - 0.05
		return "" if _ask(guest, &"fetch_catch", [ME, 5]) != "" and early.caught == "" else "No slack before the band.")


func test_the_clock_alone_is_no_news() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		_pet(farm, ME)
		farm.fetch_throw("hen", 1, 0.5, 0, ME)
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.fetch_runs == farm.fetch_runs):
			return "No run came."
		var told: Array[int] = [0]
		copy.fetch_changed.connect(func() -> void: told[0] += 1)
		for n: int in 3:
			PetFetch.advance(farm, 0.5)
			_now += 1000000
			_host_sync.tick(_now)
			if not _both(func() -> bool: return copy.fetch_runs == farm.fetch_runs):
				return "The clock stood still."
		if told[0] != 0:
			return "Told %d times of the clock." % told[0]
		PetFetch.take(farm, ME, ME, 1)
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return copy.fetch_runs == farm.fetch_runs) and told[0] == 1 else "Told %d times of a try." % told[0])


func test_xp_after_coming_back() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_pet(farm, who, "goat")
		for n: int in range(1, 5):
			if _ask(guest, &"fetch_throw", ["goat", n, 0.5, 0]) != "":
				return "Throw %d refused." % n
			PetFetch.cancel(farm, who)
		if farm.skill_xp("taming", who) != 3:
			return "Three a day, got %s." % farm.skill_xp("taming", who)
		var key: Variant = guest.profile.card()["key"]
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "Never left."
		var back: Node = _session()
		back.profile._key = key
		var sync: Node = _watch(back)
		back.join(LOCAL, _host_end.port())
		if not _both(func() -> bool: return sync.has_farm()) or back.commands.state.local_player_id != who:
			return "Never came back."
		CoopSession.players.assign(_host_end.players)
		_pet(farm, who, "goat")
		if _ask(back, &"fetch_throw", ["goat", 4, 0.5, 0]) == "" or _ask(back, &"fetch_throw", ["goat", 5, 0.5, 0]) != "" or farm.skill_xp("taming", who) != 3:
			return "Paid again after a reconnect: %s." % farm.skill_xp("taming", who)
		PetFetch.cancel(farm, who)
		GameClock.elapsed_days += 1.0
		if farm.fetch_throw("goat", 5, 0.5, 0, who) == "" or farm.fetch_throw("goat", 6, 0.5, 0, who) != "":
			return "Old throw replayed on a new day."
		return "" if farm.skill_xp("taming", who) == 4 else "New day paid %s." % farm.skill_xp("taming", who))


func test_follows_again() -> String:
	return _farm(func(farm: Node) -> String:
		farm.fetch_throw("hen", 1, 0.5, 0, ME)
		var held: Dictionary = GameState.fetch_runs
		GameState.fetch_runs = farm.fetch_runs
		var root := GameState.get_tree().root
		var pet := PetFollower.new()
		pet.species_id = "hen"
		root.add_child(pet)
		var target := Node3D.new()
		root.add_child(target)
		target.position = GolfCart.ground(farm, START)
		PetFetch.advance(farm, PetFetch.toss(farm.fetch_runs[ME]) * 0.45)
		pet.follow(target, null, 0.05, ME)
		var out: bool = pet._toy.visible and pet.global_position.distance_to(target.position) > 4
		PetFetch.cancel(farm, ME)
		pet.follow(target, null, 0.05, ME)
		var good: bool = not pet._toy.visible and not pet._cheer.visible and not pet._reacting \
			and pet._visual.rotation == Vector3.ZERO and pet.global_position.distance_to(target.position) < 4
		pet.free()
		target.free()
		GameState.fetch_runs = held
		return "" if out and good else "Out %s, back %s." % [out, good])


func test_cancel_and_bad_sync() -> String:
	return _farm(func(farm: Node) -> String:
		for n: int in range(1, 4):
			_pet(farm, ME)
			farm.fetch_throw("hen", n, 0.5, 0, ME)
			var bad: Dictionary = farm.fetch_runs.duplicate(true)
			if not PetFetch.valid_runs(bad, farm.fetch_books):
				return "Good run refused."
			for pair: Array in [["age", NAN], ["toy", Vector2.INF], ["find", "bad"], ["kind", "bad"], ["mode", true],
					["tried", []], ["tried", PackedStringArray(["bad"])], ["tried", PackedStringArray([ME, ME])],
					["tried", PackedStringArray(["player_1", "player_2", "player_3", "player_4", "player_5"])],
					["caught", "bad"], ["caught", 1], ["streak", -1], ["streak", n + 1], ["streak", 0.0],
					["home", Vector2(NAN, 0)], ["home", Vector2(Terrain.HALF_M + 1, 0)], ["home", START + Vector2.DOWN * 13], ["home", null]]:
				var broken: Dictionary = bad.duplicate(true)
				broken[ME][pair[0]] = pair[1]
				if PetFetch.valid_runs(broken, farm.fetch_books):
					return "Bad sync %s" % [pair]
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
		var own: int = DataManager.get_ids(Pets.TABLE, "species").size() - SpecialPets.companions().size()
		var page: Dictionary = Notebook.sections(Notebook.ANIMALS, farm, ME).back()
		var other: Dictionary = Notebook.sections(Notebook.ANIMALS, farm, "player_2").back()
		if page.title != "FETCH" or not page.whose.ends_with("1") or page.rows.size() != own + PetFetch.FINDS.size():
			return "Missing best or rows."
		for row: Dictionary in other.rows:
			if row.found or row.text == "":
				return "Shared a private sticker or lost a hint."
		return "" if _found(page, "hen") and page.rows[own].found else "Missing stickers.")


func _found(page: Dictionary, kind: String) -> Variant:
	for row: Dictionary in page.rows:
		if row.id == "fetch_" + kind:
			return row.found
	return null


## Pets for sale are no find. They get a row once owned, and keep it once they have played.
func test_bought_pets_ask_for_nothing() -> String:
	return _farm(func(farm: Node) -> String:
		var kind := String(SpecialPets.companions()[0])
		if _found(Notebook.sections(Notebook.ANIMALS, farm, ME).back(), kind) != null:
			return "Asks for a pet from the shop."
		_pet(farm, ME, kind)
		if _found(Notebook.sections(Notebook.ANIMALS, farm, ME).back(), kind) != false:
			return "No row for your own pet."
		farm.fetch_throw(kind, 1, 0.5, 0, ME)
		return "" if _found(Notebook.sections(Notebook.ANIMALS, farm, ME).back(), kind) == true else "No sticker.")
