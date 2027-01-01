extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID
const Ground: GDScript = preload("res://tests/test_forage.gd")
# Slot names and coordinates in draw order, days 0 through 39.
# Batch 66 closed or opened the ground under some of them: the footpaths, the two house lots, Bram's
# turned bay with its fuel stand, and the Badlands sign. With those undone, the old places all return.
# Batch 68: slice 808's snow patch moved some; with it undone, the older hashes come back.
const BASE: Dictionary[int, String] = {
	0: "67017c18502af0de69e4cf019bafe5acd517564f2259f853455b6d0496494783",
	7: "f1a245aeb0d3e18810b62a0af63893af4988a3e491065c977272badac5fde954",
	99: "e523cb9934749081f09727bc7c2fa1da2c68df288492c4a085c86f4997118c95",
	384: "6fe973441fedcb89af77d5dd116d242a6c39ac114d4d8d74e473124b4b4cdf79",
	424242: "4b4b2819a810f5d76503489f9900c1bff37f462713a75a7cd05c8550b31e57a3",
}


func test_old_places_and_whole_trails() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_old_places_and_whole_trails_before_circus)


func _old_places_and_whole_trails_before_circus() -> String:
	for world_seed: int in BASE:
		var rows: Array[String] = []
		var ground := FarmBorders.open_ground(world_seed)
		for day: int in 40:
			var draw := Forage.layout(world_seed, day)
			for site: Dictionary in draw.finds.slice(0, 26) + draw.homes:
				rows.append("%s/%d/%d" % [site.id, site.at.x, site.at.y])
			var previous: Dictionary = {}
			var taken: Array[String] = []
			for id: String in Forage.TRAIL:
				var spot := ZoneDepth.find_in(draw, id)
				if spot.is_empty() or Forage.next_track(GameState, draw.finds, taken) != id:
					return "Missing or misplaced %s for seed %d day %d." % [id, world_seed, day]
				var at: Vector2 = spot.at
				if maxf(absf(at.x), absf(at.y)) < 80 or not ground.is_free(at, 0.65, FarmBorders._cells(at, 0.65, 0)):
					return "Off the ring or on busy ground at %s." % at
				if not previous.is_empty():
					var gap: float = at.distance_to(previous.at)
					if gap < 9 or gap > 16 or previous.at + previous.stride * gap != at:
						return "Bad step from %s to %s." % [previous, spot]
				previous = spot
				taken.append(id)
		if ",".join(rows).sha256_text() != BASE[world_seed]:
			return "An old find or home moved on seed %d." % world_seed
	return ""


func test_host_order_reach_and_full_bag() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var draw := {"finds": finds}
		var first := ZoneDepth.find_in(draw, "print_0")
		for id: String in ["print_1", "print_2", "heap_0"]:
			Ground.new()._stand(farm, ZoneDepth.find_in(draw, id).at)
			if farm.take_forage(id, 3, HOST) != "Follow the paw prints first.":
				return "The host let us jump ahead to %s." % id
		if farm.take_forage(first.id, 3, HOST) != "Walk a little closer.":
			return "Reached the first print from the heap."
		Ground.new()._stand(farm, first.at)
		if farm.take_forage(first.id, 2, HOST) == "" or farm.take_forage("print_3", 3, HOST) == "":
			return "Accepted a stale or invented print."
		if not farm.forage_taken.is_empty() or farm.skill_xp("scavenging", HOST) != 0:
			return "A refusal changed the trail or gave XP."
		var bag := farm.walk_collectibles.duplicate()
		for i: int in 3:
			var id: String = Forage.TRAIL[i]
			Ground.new()._stand(farm, ZoneDepth.find_in(draw, id).at)
			if farm.take_forage(id, 3, HOST) != "" or farm.take_forage(id, 3, HOST) == "":
				return "Could not follow %s exactly once." % id
			if farm.walk_collectibles != bag or farm.skill_xp("scavenging", HOST) != (i + 1) * 2:
				return "A print gave loot or wrong XP."
		Ground.new()._stand(farm, ZoneDepth.find_in(draw, "heap_0").at)
		for i: int in WalkAreaState.COLLECTIBLES_MAX:
			farm.walk_collectibles[str(i)] = 1
		if farm.take_forage("heap_0", 3, HOST) == "" or farm.forage_taken_today() != Forage.TRAIL.slice(0, 3) or farm.skill_xp("scavenging", HOST) != 6:
			return "A full pack lost the prize."
		farm.walk_collectibles.clear()
		if farm.take_forage("heap_0", 3, HOST) != "" or farm.walk_collectibles.get("hydro_berries") != 1:
			return "No berries after making room."
		return "" if farm.skill_xp("scavenging", HOST) == 20 else "Wrong XP at the heap.")


func test_covered_prints_stay_passed_without_pay() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		for i: int in Forage.TRAIL.size():
			var spot := ZoneDepth.find_in({"finds": finds}, Forage.TRAIL[i])
			var cell := Terrain.cell_at(spot.at)
			match i:
				0: farm.structures[cell] = {"kind": "fence", "rot": 0}
				1: farm.stone_pieces[cell] = 1
				2: farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
				3: farm.stone_pieces[cell] = 1
			Ground.new()._stand(farm, spot.at)
			if farm.take_forage(spot.id, 3, HOST) != "It is covered up." or not farm.forage_taken.is_empty():
				return "Picked up %s through cover." % spot.id
			if i == 3:
				farm.stone_pieces.erase(cell)
		if Forage.next_track(farm, finds, []) != "heap_0" or farm.take_forage("heap_0", 3, HOST) != "":
			return "Cover broke the trail."
		farm.structures.clear()
		farm.stone_pieces.clear()
		farm.plantings.clear()
		if farm.skill_xp("scavenging", HOST) != 14 or Forage.next_track(farm, finds, farm.forage_taken_today()) != "":
			return "Skipped prints came back or paid XP."
		return "")


func _ring(farm: GameStateScript, at: Vector2, kind: String) -> void:
	var cell := Terrain.cell_at(at)
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			if maxi(absi(x), absi(z)) == 2:
				farm.structures[cell + Vector2i(x, z)] = {"kind": kind, "rot": 0}


func test_a_ring_of_paths_leaves_the_print_open() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var first: Vector2 = ZoneDepth.find_in({"finds": finds}, "print_0").at
		_ring(farm, first, "path")
		if Forage.next_track(farm, finds, []) != "print_0":
			return "The path ring hid the first print."
		Ground.new()._stand(farm, first)
		return farm.take_forage("print_0", 3, HOST))


func test_only_stone_walls_close_off_a_print() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var cell := Terrain.cell_at(ZoneDepth.find_in({"finds": finds}, "print_0").at)
		for kind: int in [StonePieces.PAD, StonePieces.CHANNEL, StonePieces.WALL]:
			for x: int in range(-2, 3):
				for z: int in range(-2, 3):
					if maxi(absi(x), absi(z)) == 2:
						farm.stone_pieces[cell + Vector2i(x, z)] = kind
			var open: bool = Forage.next_track(farm, finds, []) == "print_0"
			if open == (kind == StonePieces.WALL):
				return "Stone piece %d: the first print is %s." % [kind, "open" if open else "shut"]
		farm.stone_pieces.clear()
		for x: int in range(-2, 3):
			for z: int in range(-2, 3):
				if maxi(absi(x), absi(z)) == 2:
					farm.dug[cell + Vector2i(x, z)] = 1
		# Any building makes the farm check its routes.
		farm.structures[cell + Vector2i(6, 6)] = {"kind": "path", "rot": 0}
		return "" if Forage.next_track(farm, finds, []) == "print_0" else "A trench hid the first print.")


func test_a_fenced_in_print_does_not_stop_the_trail() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var first: Vector2 = ZoneDepth.find_in({"finds": finds}, "print_0").at
		_ring(farm, first, "fence")
		if Forage.next_track(farm, finds, []) != "print_1":
			return "The ring of fences stopped the trail."
		Ground.new()._stand(farm, ZoneDepth.find_in({"finds": finds}, "print_1").at)
		if farm.take_forage("print_1", 3, HOST) != "" or farm.skill_xp("scavenging", HOST) != 2:
			return "Only the print we reached should pay."
		farm.structures.clear()
		return "" if Forage.next_track(farm, finds, farm.forage_taken_today()) == "print_2" else "The skipped print came back.")


func test_mid_trail_book_and_new_day() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		var old := farm.farm_to_dict()
		old.forage_taken = {"day": 3, "ids": ["stone_0"]}
		if farm.farm_from_dict(old) != "" or farm.forage_taken != old.forage_taken:
			return "An old book changed."
		Ground.new()._stand(farm, ZoneDepth.find_in({"finds": finds}, "print_0").at)
		if farm.take_forage("print_0", 3, HOST) != "":
			return "No first print."
		var book: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		farm.forage_taken.clear()
		if farm.farm_from_dict(book) != "" or Forage.next_track(farm, finds, farm.forage_taken_today()) != "print_1":
			return "Reload forgot the next print."
		for ids: Array in [["print_1"], ["heap_0"], ["print_0", "print_0"], ["print_3"], ["heap_1"], ["dew_3"], ["early_dew_3"], ["dew_1", "dew_1"], [0]]:
			old.forage_taken = {"day": 3, "ids": ids}
			if not farm.farm_from_dict(old).contains("forage_taken"):
				return "Loaded bad tracks %s." % [ids]
		GameClock.elapsed_days += 1.0
		var fresh := Forage.for_day(farm.world_seed, 4)
		return "" if Forage.next_track(farm, fresh, farm.forage_taken_today()) == "print_0" else "No new trail.")


func test_friends_share_the_trail_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var draw := Forage.layout(farm.world_seed, 7)
		var first := ZoneDepth.find_in(draw, "print_0")
		_walk(HOST, first.at)
		_walk(who, first.at)
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		var pending := _request(guest, &"take_forage", [first.id, 7])
		if _host_end.commands.execute(HOST, &"take_forage", [first.id, 7]) != "":
			return "Host missed the first print."
		if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "Someone already picked it up.":
			return "Both took the same print."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.forage_taken_today() == [first.id]):
			return "Guest missed the first print."
		_walk(who, ZoneDepth.find_in(draw, "print_1").at)
		if _ask(guest, &"take_forage", ["print_1", 7]) != "":
			return "Guest could not follow the host."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.forage_taken_today().size() == 2):
			return "The second print did not sync."
		var late := _join()
		if late == null:
			return "Late join failed."
		for state: GameStateScript in [farm, copy, late.commands.state]:
			if Forage.next_track(state, Forage.for_day(state.world_seed, 7), state.forage_taken_today()) != "print_2":
				return "Friends disagree where the trail goes."
			if state.skill_xp("scavenging", HOST) != 2 or state.skill_xp("scavenging", who) != 2:
				return "Wrong tracker got XP."
		return "")


func test_dew_window_on_screen_and_host() -> String:
	var saved := GameState.forage_taken.duplicate(true)
	var hour: float = GameClock.elapsed_days
	var view := ForageView.new()
	GameState.forage_taken = {}
	var why: String = Ground.new()._with_farm(_window.bind(view))
	view.free()
	GameClock.elapsed_days = hour
	GameState.forage_taken = saved
	return why


func _window(farm: GameStateScript, _finds: Array[Dictionary], view: ForageView) -> String:
	farm.set_world_seed(GameState.world_seed)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 4.0)
	GameState.get_tree().root.add_child(view)
	for minute: int in [269, 270, 479, 480]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, minute / 60.0)
		if minute == 480:
			GameClock.guest_time_shown.emit()
		else:
			view._clock()
		var open: bool = minute in [270, 479]
		var pearls := view.left.filter(func(f: Dictionary) -> bool: return f.kind == "dew")
		if pearls.size() != (3 if open else 0):
			return "Dew on screen at minute %d was %s." % [minute, pearls]
		var spot := ZoneDepth.find_in(Forage.current(farm.world_seed), "dew_0")
		Ground.new()._stand(farm, spot.at)
		var line: String = farm.take_forage("dew_0", 3, HOST)
		if (line == "") != open or (minute == 480 and line != "The dew has dried."):
			return "Host dew window wrong at minute %d. Got '%s'." % [minute, line]
		if open:
			if not pearls.has(spot) or farm.take_forage(spot.id, 3, HOST) == "" or farm.walk_collectibles.get("hydro_greens") != 1:
				return "The view, host or reward disagrees at %d." % minute
		elif not farm.forage_taken.is_empty():
			return "A closed window cost a pearl."
		farm.forage_taken = {}
		farm.walk_collectibles.clear()
	return ""


func test_lifting_a_pearl_across_dawn() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
		farm.give_skill_xp("scavenging", farm.xp_for_level(8), HOST)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.99)
		var pearl := ZoneDepth.find_in(Forage.current(farm.world_seed), "dew_0")
		Ground.new()._stand(farm, pearl.at)
		var turn := farm.forage_start(pearl.id, 3, MinigameSettings.Mode.RELAXED, true, HOST)
		if not turn.ok:
			return "Could not start the lift."
		GameClock.elapsed_days = 3.0
		farm._foraging[HOST].started -= ForageBar.length_ms(turn.style, MinigameSettings.Mode.RELAXED)
		if not farm.forage_finish(turn.ticket, 700, HOST).ok or farm.forage_taken_today() != [pearl.id]:
			return "Dawn lost the pearl in hand."
		if farm.take_forage("dew_1", 3, HOST) != "The ground has changed.":
			return "A stale pickup started after dawn."
		return "")


func test_one_morning_across_the_turn() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.0)
		Ground.new()._stand(farm, ZoneDepth.find_in({"finds": finds}, "dew_0").at)
		if farm.take_forage("dew_0", 3, HOST) != "":
			return "Missed the first morning."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 4.5)
		var early := Forage.current(farm.world_seed)
		var pearl := ZoneDepth.find_in(early, "dew_0")
		Ground.new()._stand(farm, pearl.at)
		if farm.take_forage("dew_0", 3, HOST) != "" or farm.forage_taken.ids != ["dew_0", "early_dew_0"]:
			return "Yesterday's dew hid a fresh pearl."
		var book := farm.farm_to_dict()
		if farm.farm_from_dict(book) != "" or farm.take_forage(pearl.id, 3, HOST) == "":
			return "An early reload grew a fourth pearl."
		GameClock.elapsed_days = 3.0
		if farm.forage_taken_today() != ["dew_0"] or farm.farm_to_dict().forage_taken != {"day": 4, "ids": ["dew_0"]}:
			return "The turn forgot which pearl was picked."
		var after := Forage.current(farm.world_seed)
		for i: int in 3:
			var id := "dew_%d" % i
			var spot := ZoneDepth.find_in(after, id)
			Ground.new()._stand(farm, spot.at)
			if spot != ZoneDepth.find_in(early, id) or (farm.take_forage(id, 4, HOST) == "") != (i > 0):
				return "Moved or refilled %s at the turn." % id
		return "" if farm.walk_collectibles.hydro_greens == 4 else "Wrong yield over the turn.")


func test_drawings_and_xp_rows() -> String:
	var xp := {"print": 2, "heap": 14, "dew": 4}
	var view := ForageView.new()
	GameState.get_tree().root.add_child(view)
	for kind: String in xp:
		var source := "forage_" + kind
		var pay := DataManager.get_record(&"skills", source, "xp_sources")
		if pay.skill != "scavenging" or pay.xp != xp[kind] or Forage.KINDS[kind].xp != xp[kind]:
			view.free()
			return "Bad source for %s." % kind
		var group: MultiMesh = view._make_group(kind)
		var faces: int = group.mesh.get_faces().size() / 3
		print("  %s uses %d triangles." % [kind, faces])
		if faces < 1 or faces > 250:
			view.free()
			return "Wrong triangle count on %s." % kind
	view.free()
	return Ground.new().test_scavenging_training_matches_the_finds()


func test_no_complete_row_no_trail() -> String:
	var ground := FarmBorders.open_ground(384)
	var held := ground.open
	ground.open = {}
	for edge: int in 4:
		for i: int in Forage.WIDTH * Forage.BAND:
			ground.open[Terrain.cell_at(Forage._candidate(i, edge, true))] = false
	var finds: Array[Dictionary] = []
	Forage._place_trail(0, ground, finds, [])
	ground.open = held
	return "" if finds.is_empty() else "Left a broken trail."


func test_asks_have_time_room_and_a_finish() -> String:
	for id: String in ["daily_lin_tracks", "daily_rill_dew"]:
		var why: String = Ground.new()._with_farm(_ask_day.bind(id))
		if why != "":
			return "%s. %s" % [id, why]
	return ""


func _ask_day(farm: GameStateScript, finds: Array[Dictionary], id: String) -> String:
	var ask := DataManager.get_record(&"quests", id, "quests")
	var trail: bool = id == "daily_lin_tracks"
	if ask.is_empty() or QuestEngine.data_problem(ask) != "" or ask.gates.size() != 1 or ask.gates.lab_level != 3 or ask.steps[0].whose != "farm":
		return "Missing or invalid farm ask %s. %s" % [ask, QuestEngine.data_problem(ask)]
	if ask.rewards.size() != 3 or ask.rewards.credits != (50 if trail else 40) or ask.rewards.xp_certificate != 25:
		return "Wrong daily pay."
	for path: String in [ask.offer_line, ask.rewards.phone]:
		if QuestEngine.phone_line(path) in ["", path]:
			return "No line at %s." % path
	var choices: Array[Dictionary] = [ask]
	var alone: Array[String] = [HOST]
	farm.lab_xp = farm.xp_for_level(3)
	for hour: float in [4.0, 4.5, 5.9, 6.0, 7.99, 8.0, 12.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour)
		var expected: bool = hour != 5.9 if trail else hour in [4.5, 6.0]
		if (QuestEngine.pick_daily(farm, choices, HOST, 3) == ask) != expected:
			return "Wrong offer at %s." % GameClock.format_now()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 6.0)
	var item: String = "hydro_berries" if trail else "hydro_greens"
	farm.walk_collectibles[item] = WalkAreaState.COUNT_MAX - (0 if trail else 1)
	if QuestEngine.is_offered(farm, ask, alone, HOST):
		return "Asked with no room."
	farm.walk_collectibles.clear()
	var draw := {"finds": finds}
	for slot: String in (["heap_0"] if trail else ["dew_0", "dew_1"]):
		farm.stone_pieces[Terrain.cell_at(ZoneDepth.find_in(draw, slot).at)] = 1
	if QuestEngine.is_offered(farm, ask, alone, HOST):
		return "Asked through paving."
	farm.stone_pieces.clear()
	QuestEngine._update_dailies(farm, choices, alone, true)
	if QuestEngine.daily_ask(farm, HOST) != ask:
		return "No offer."
	var before: int = farm.credits
	for slot: String in (Forage.TRAIL if trail else ["dew_0", "dew_1"]):
		Ground.new()._stand(farm, ZoneDepth.find_in(draw, slot).at)
		if farm.take_forage(slot, 3, HOST) != "":
			return "Missed %s." % slot
		QuestEngine._update_dailies(farm, choices, alone, false)
		if QuestEngine.daily_done(farm, HOST) != (slot in ["heap_0", "dew_1"]):
			return "Wrong progress after %s." % slot
	QuestEngine._update_dailies(farm, choices, alone, false)
	if farm.credits != before + ask.rewards.credits or farm.held_xp_certificates(HOST).values() != [25]:
		return "Expected payment once."
	if not QuestEngine.pick_daily(farm, choices, "player_2", 3).is_empty():
		return "Offered used ground to a late guest."
	return ""


func test_general_count_sees_only_the_next_step_and_remaining_papers() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, finds: Array[Dictionary]) -> String:
		if DailyOffers.finds_lying(farm, "") != 20:
			return "Expected 18 goods, one paper and one print."
		for i: int in Forage.LIST_COUNT:
			farm.shopping_lists.append(Forage.next_list(farm.world_seed, farm.shopping_lists))
		for hour: float in [4.0, 4.5, 6.0, 7.99, 8.0]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, hour)
			if DailyOffers.finds_lying(farm, "") != (22 if hour in [4.5, 6.0] else 19):
				return "Wrong count without papers at %s." % GameClock.format_now()
		for id: String in Forage.TRAIL:
			Ground.new()._stand(farm, ZoneDepth.find_in({"finds": finds}, id).at)
			if farm.take_forage(id, 3, HOST) != "" or DailyOffers.finds_lying(farm, "") != (18 if id == "heap_0" else 19):
				return "Count jumped after %s." % id
		return "")


const World: GDScript = preload("res://tests/test_claim_world.gd")


func test_trail_on_camera() -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 6.5)
	GameState.forage_taken = {}
	var farm: Node = await world._open_farm()
	farm._world_camera.follow_smoothing = 0.0
	var why: String = await _follow(world, farm, farm._forage)
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return why


func _follow(world: World, farm: Node, view: ForageView) -> String:
	var camera := view.get_viewport().get_camera_3d()
	for id: String in ["print_0", "print_1", "print_2", "heap_0", "dew_0"]:
		var spot := ZoneDepth.find_in({"finds": view.left}, id)
		var trail := view.left.filter(func(f: Dictionary) -> bool: return f.id in Forage.TRAIL)
		if spot.is_empty() or trail.size() != int(id in Forage.TRAIL):
			return "Wrong visible step at %s." % id
		await world._stand(spot.at + Vector2.ONE * 0.4)
		# The walker moves on physics frames, and the camera follows on the next drawn one.
		for i: int in 4: await world._tree().physics_frame
		await world._frames(3)
		if not camera.is_position_in_frustum(ForageView._ground(spot.at)) or farm.verb_target().get("forage") != spot:
			return "No view or prompt at %s. Got %s." % [spot, farm.verb_target()]
		if spot.kind == "print":
			var facing: Vector3 = -view._groups["print"].get_instance_transform(0).basis.z
			if not Vector2(facing.x, facing.z).is_equal_approx(spot.stride):
				return "The toes point away from the next print."
		var verb: String = {"heap": "Search burrow heap", "dew": "Pick up dew pearl"}.get(spot.kind, "Follow paw prints")
		if farm.verb_target().verb != verb:
			return "%s asks for %s." % [id, farm.verb_target().verb]
		world._tree().root.push_input(world._press(KEY_E))
		await world._frames(3)
		if view.left.has(spot):
			return "E left %s in place." % id
	return ""


func test_the_last_hour_is_kept_for_every_count() -> String:
	return Ground.new()._with_farm(func(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
		var after: float = 1.0e-6
		# Dew dries at 08:00 and the day turns at 06:00; the hour before each is kept back.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
		var dew: int = DailyOffers.finds_lying(farm, "dew")
		var pockets: int = DailyOffers.finds_lying(farm, "")
		if dew != 3 or pockets != 23:
			return "Wrong counts at exactly 07:00: %d, %d." % [dew, pockets]
		GameClock.elapsed_days += after
		if DailyOffers.finds_lying(farm, "dew") != 0 or DailyOffers.finds_lying(farm, "") != 20:
			return "Counted dew just after 07:00."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.0)
		if DailyOffers.finds_lying(farm, "heap") != 1:
			return "No heap at exactly 05:00."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.0) + after
		if DailyOffers.finds_lying(farm, "heap") != 0 or DailyOffers.finds_lying(farm, "dew") != 0 or DailyOffers.finds_lying(farm, "") != 20:
			return "Counted a heap or dew just after 05:00."
		return "")


func test_layout_by_the_early_dew_and_a_prune_of_bad_or_mixed_ids() -> String:
	var plain := Forage.layout(3002290, 7)
	var early := Forage.layout(3002290, 7, true)
	for draw: Dictionary in [plain, early]:
		var pearls: Array = draw.finds.filter(func(row: Dictionary) -> bool: return row.kind == "dew")
		if pearls.size() != 3 or draw.finds.size() != plain.finds.size():
			return "Wrong number of pearls."
	if early.finds.slice(0, plain.finds.size() - 3) != plain.finds.slice(0, plain.finds.size() - 3):
		return "Early dew moved the old finds."
	var got: Dictionary = Forage.prune({"day": 3, "ids": ["stone_0", "print_0", "early_dew_0", "dew_1"]}, 4)
	if got != {"day": 4, "ids": ["dew_0"]}:
		return "Wrong carry across the turn: %s." % got
	if not Forage.prune({"day": 3, "ids": ["early_dew_0"]}, 5).is_empty():
		return "Kept a pick over a skipped day."
	for bad: Dictionary in [{"day": 3}, {"day": 3, "ids": "early_dew_0"}, {"day": 3, "ids": null}]:
		if not Forage.prune(bad, 4).is_empty():
			return "Kept a malformed record %s." % bad
	if Forage.prune({"day": 3, "ids": [7, null, "early_dew_2"]}, 4) != {"day": 4, "ids": ["dew_2"]}:
		return "Dropped a good id beside a bad one."
	return ""
