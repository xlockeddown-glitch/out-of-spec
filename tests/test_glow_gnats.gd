extends "res://tests/coop_farm.gd"

const G: GDScript = preload("res://scripts/world/glow_gnats.gd")
const ME: String = GameState.HOST_PLAYER_ID
const World: GDScript = preload("res://tests/test_claim_world.gd")

func _night(day: int = 7, hour: float = 22.0) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
	_walk(ME, G.TREE)

func _fill(farm: Node, mask: int) -> bool:
	var day: int = GameClock.get_day_index()
	_walk(ME, G.TREE)
	if farm.gnat_jar(day, G.TAKE, ME) != "":
		return false
	var spots: Array[Vector2] = G.spots(farm, day)
	for i: int in spots.size():
		if mask & (1 << i):
			_walk(ME, spots[i])
			if farm.gnat_jar(day, i, ME) != "":
				return false
	_walk(ME, G.TREE)
	return farm.gnat_jars[ME].mask == mask

func test_tree_and_shelf() -> String:
	var map: Dictionary = LayoutSweep.lane_context()
	var cell: Vector2i = Terrain.cell_at(G.TREE)
	if cell in map.lane or cell not in LayoutSweep._reachable(map.fixed) or DrawnPaths.on_drawn_path(G.TREE, 1.3):
		return "No clear approach."
	for seed_id: int in [0, 384, 1234, 424242]:
		if Terrain.can_dig(cell) or Structures.bare_ground_problem(cell, seed_id) == "":
			return "Can build over the shelf."
		for foot: Rect2 in Structures.fixed_solids(seed_id):
			if foot.grow(0.9).has_point(G.TREE):
				return "Shelf overlaps %s." % foot
		for prop: Dictionary in SurfaceScatter.props(seed_id) + BigScatter.props(seed_id) + EnvScatter.permanent_props(seed_id):
			if prop.at.distance_to(G.TREE) < 1.2:
				return "Scatter over the shelf."
	return ""

func test_five_each_night() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: Node = guest.commands.state
		var blocked: Dictionary[Vector2i, String] = LayoutSweep.lane_context().fixed
		for rock: Dictionary in BigScatter.props(farm.world_seed):
			LayoutSweep._box(blocked, rock.at, Vector2(rock.size.x, rock.size.z) * 0.5, "rock")
		for crowded: bool in [false, true]:
			if crowded:
				for day: int in 60:
					for p: Vector2 in G.spots(farm, day + 1):
						var c := Terrain.cell_at(p)
						blocked[c] = "fence"
				for c: Vector2i in blocked:
					if blocked[c] == "fence":
						farm.structures[c] = {"kind": "fence", "rot": 0}
				copy.structures = farm.structures.duplicate(true)
			var walk := LayoutSweep._reachable(blocked)
			for d: int in range(1, 61):
				_night(d, 23.99)
				var places: Array[Vector2] = G.spots(farm, GameClock.get_day_index())
				_night(d, 0.01)
				if places.size() != 5 or places != G.spots(copy, GameClock.get_day_index()):
					return "Expected five shared spots on night %d. Got %s." % [d, places]
				for p: Vector2 in places:
					if Terrain.cell_at(p) not in walk or farm.forage_covered(p) or Terrain.water_depth_m(p) > 0 or DrawnPaths.on_drawn_path(p, 0.65):
						return "Bad footing at %s." % p
					if not Forage._free(p, FarmBorders.open_ground(farm.world_seed), Forage.for_day(farm.world_seed, d), Meetings.for_day(farm.world_seed, d)):
						return "Crowded at %s." % p
					for foot: Rect2 in SurveyPins.landmark_footprints().values():
						if foot.grow(1).has_point(p):
							return "On a survey mark."
					for other: Vector2 in places:
						if p != other and p.distance_to(other) < 12:
							return "Two gnats together."
		return "")

func test_built_over_moves_on() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var before: Array[Vector2] = G.spots(farm, 7)
		var cell := Terrain.cell_at(before[0])
		farm.structures[cell] = {"kind": "path", "rot": 0}
		var after: Array[Vector2] = G.spots(farm, 7)
		if after.size() != 5 or before[0] in after or after != G.spots(farm, 7):
			return "Built-over gnat did not move."
		farm.structures.clear()
		farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
		return "" if G.spots(farm, 7) == after else "Crop changed the fallback order.")

func test_take_reach_and_all_returns() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_night(7, 12)
		if farm.gnat_jar(7, G.TAKE, ME) == "":
			return "Daytime jar."
		_night()
		var at: Vector2 = G.spots(farm, 7)[0]
		_walk(ME, at)
		if farm.gnat_jar(7, 0, ME) == "":
			return "Bare hands."
		for mask: int in [0, 31]:
			for why: String in ["return", "rover", "inside", "away", "bed", "dawn", "turn", "absent"]:
				_night()
				if not _fill(farm, mask):
					return "Could not fill."
				match why:
					"return": farm.gnat_jar(7, G.RETURN, ME)
					"rover":
						farm.walkers_node._go_in(ME)
						if farm.gnat_jar(7, 0, ME) == "":
							return "Caught from the rover."
					"inside": farm.walkers_node.in_area[ME] = {"area": ColonyRuin.ID, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
					"away": farm.player_places[ME] = [ZonePresence.DOME, 0]
					"bed": CoopBeds.in_bed.append(ME)
					"dawn": _night(7, 5)
					"turn": _night(8, 6)
					"absent": farm.walkers_node._on_player_left(ME)
				farm.walkers_node.tick(Time.get_ticks_msec())
				farm.player_places.clear()
				farm.walkers_node.in_area.clear()
				CoopBeds.in_bed.erase(ME)
				if not farm.gnat_jars.is_empty() or farm.gnat_total or farm.skill_xp("husbandry", ME):
					return "Jar or pay after " + why
		_night()
		farm.gnat_jar(7, G.TAKE, ME)
		_walk(ME, at + Vector2.RIGHT * 1.61)
		if farm.gnat_jar(7, 0, ME) == "":
			return "Caught too far."
		_walk(ME, at + Vector2.RIGHT * 1.59)
		return farm.gnat_jar(7, 0, ME))

func test_host_place_and_atomic_refusal() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_night()
		if not _fill(farm, 3):
			return "Missing pair."
		var cmd: Node = _host_end.commands
		var held: Dictionary = farm.gnat_jars.duplicate(true)
		var before: Dictionary = farm.farm_to_dict()
		farm.player_places[ME] = [ZonePresence.DOME, 0]
		if cmd.execute(ME, &"let_gnats_go", [7, 3]) == "":
			return "Host paid in the dome."
		farm.player_places.clear()
		for p: Vector2 in [G.TREE + Vector2.LEFT * 2.51, Vector2(NAN, 0)]:
			_walk(ME, p)
			if farm.let_gnats_go(7, 3, ME) == "":
				return "Invalid position paid."
		_walk(ME, G.TREE)
		for args: Array in [[], [7], [7, 0], [7, 1], [7, 4], [7, 32], [7, -1], [6, 3], [NAN, 3], [7, NAN], [7, {}], [7, "1".repeat(500)], [7, 3, 4]]:
			if cmd.execute(ME, &"let_gnats_go", args) == "" or farm.gnat_jars != held or farm.farm_to_dict() != before:
				return "Bad claim changed state. %s" % [args]
		return "" if farm.let_gnats_go(7, 3, "nobody") != "" else "Unknown player paid.")

func test_two_releases_retry_sixth_and_forage() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_night()
		for mask: int in [9, 22]:
			if not _fill(farm, mask) or farm.let_gnats_go(7, mask, ME) != "":
				return "Partial jar failed."
			if farm.let_gnats_go(7, mask, ME) != G.ALREADY or farm.let_gnats_go(7, 31, ME) == "":
				return "Retry or overlap paid."
		var xp: int = farm.skill_xp("husbandry", ME)
		if xp != 5 or xp > 2 * Forage.KINDS.stone.xp or farm.gnat_total != 5 or farm.gnat_books[ME].full != 1:
			return "Wrong night pay."
		_walk(ME, G.spots(farm, 7)[0])
		if farm.gnat_jar(7, 0, ME) == "" or farm.gnat_jar(7, 5, ME) == "":
			return "Sixth gnat."
		for section: Dictionary in Notebook.sections(Notebook.ANIMALS, farm, ME):
			if section.title == "GLOW GNATS" and section.rows[0].text.contains("5 of 12"):
				return ""
		return "Missing notebook line.")

func test_kinds_and_boughs() -> String:
	for i: int in 5:
		if G.stage(G.STEPS[i] - 1) != i or G.stage(G.STEPS[i]) != i + 1:
			return "Wrong bough."
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var met: Array[int] = []
		for i: int in 12:
			_night(i + 1)
			var id: int = G.next_kind(farm, ME, 0)
			if id in met or id != G.kind(farm.world_seed, i) or G.KINDS[id].length() > 90:
				return "Repeat or long line."
			met.append(id)
			if not _fill(farm, 1) or farm.let_gnats_go(i + 1, 1, ME) != "":
				return "Missed kind."
			farm.return_jar(ME)
		return "" if G.kind(farm.world_seed, 12) == met[0] else "Deck changed.")

func _bytes(farm: Node) -> Dictionary:
	var data: Dictionary = {"farm": farm.farm_to_dict(), "clock": {"elapsed_days": GameClock.elapsed_days}}
	return SaveGame.from_file_bytes(SaveGame.to_file_bytes(data), "gnats")

func test_clock_back_bytes_bad_books_old_farm() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		for d: int in [7, 8, 9, 3, 7, 8, 9, 10]:
			_night(d)
			if d > farm.gnat_books.get(ME, {}).get("day", 0):
				if not _fill(farm, 31) or farm.let_gnats_go(d, 31, ME) != "":
					return "Could not pay."
			elif farm.let_gnats_go(d, 31, ME) == "":
				return "Rewound clock paid twice."
			var got: Dictionary = _bytes(farm)
			if got.has("problem") or got.data.farm.has("gnat_jars") or farm.farm_from_dict(got.data.farm) != "" or not farm.gnat_jars.is_empty():
				return "Bad round trip. %s" % got.get("problem", "")
		if farm.gnat_total != 20:
			return "Bad count after rollback."
		var data: Dictionary = farm.farm_to_dict()
		for bad: Variant in [NAN, false, null, [], "a".repeat(200), -1, G.LIMIT + 1, {}]:
			for field: String in ["day", "mask", "full", "seen", "total", "gnat_total", "row"]:
				var broken: Dictionary = data.duplicate(true)
				if field == "gnat_total":
					broken.gnat_total = bad
				elif field == "row":
					broken.gnat_books[ME] = bad
				else:
					broken.gnat_books[ME][field] = bad
				if farm.farm_from_dict(broken) == "" or farm.gnat_books != data.gnat_books:
					return "Accepted %s in %s." % [bad, field]
		data.gnat_books[ME].day = 0
		if farm.farm_from_dict(data) != "":
			return "Day zero."
		data.erase("gnat_books")
		data.erase("gnat_total")
		return "" if farm.farm_from_dict(data) == "" and farm.gnat_books.is_empty() and farm.gnat_total == 0 else "Old farm.")

func _send(guest: Node, action: StringName, value: int) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _ask(guest, action, [7, value])

func test_guests_retry_late_join_forget_and_sync() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_night()
		if not _fill(farm, 1) or _send(guest, &"gnat_jar", G.TAKE) == "":
			return "Guest used host feet."
		_walk(who, G.TREE)
		if _send(guest, &"gnat_jar", G.TAKE) != "":
			return "No second jar."
		_walk(who, G.spots(farm, 7)[0])
		if _send(guest, &"gnat_jar", 0) != "" or farm.let_gnats_go(7, 1, ME) != "":
			return "Two players lost a catch."
		var late: Node = _join()
		if late == null or late.commands.state.gnat_jars != farm.gnat_jars or late.commands.state.gnat_total != 1:
			return "Late join missed the jar."
		_walk(who, G.TREE + Vector2.RIGHT * 3.6)
		if _send(guest, &"let_gnats_go", 1) == "":
			return "Too much slack."
		_walk(who, G.TREE + Vector2.RIGHT * 3)
		if _send(guest, &"let_gnats_go", 1) != "" or _send(guest, &"let_gnats_go", 1) != G.ALREADY:
			return "Lost answer became a failure."
		if farm.skill_xp("husbandry", who) != 1 or farm.gnat_total != 2:
			return "Wrong guest pay."
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players) or who in farm.gnat_jars:
			return "Absent guest kept jar."
		farm._forget_a_guest(_host_end.players)
		if who in farm.gnat_books or farm.gnat_total != 2 or _bytes(farm).has("problem"):
			return "Forget damaged the book."
		_host_sync.send_farm()
		return "" if _both(func() -> bool: return late.commands.state.gnat_total == 2 and late.commands.state.gnat_books == farm.gnat_books) else "Sync failed.")

func test_camera_prompts_answers_and_budget() -> String:
	var world: World = World.new()
	var save: Dictionary = world._saved()
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	var farm: Node = await world._open_farm()
	var problem: String = await _exercise(world, farm, farm._gnats)
	world._end_farm(farm)
	world._put_back(save)
	GameClock.paused = paused
	return problem

func _exercise(world: World, farm: Node, view: Node) -> String:
	await world._stand(G.TREE + Vector2.RIGHT)
	var solid: CollisionShape3D = view.tree.get_node("Shelf").get_child(0)
	if solid.global_position != Vector3(25, 0.7, 7) or solid.shape.size != Vector3(1.35, 1.4, 0.74):
		return "Wrong tree footprint."
	if not view.spots.is_empty() or not world._verb(farm).contains("after dark"):
		return "Wrong day prompt. %s" % farm.verb_target()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 23)
	await world._frames()
	if world._verb(farm) != "Take a jar":
		return "No shelf."
	var camera: Camera3D = farm._world_camera
	camera.global_position = camera._desired_position()
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = farm._world_view.position + camera.unproject_position(view.tree.position + Vector3.UP)
	world._tree().root.push_input(mouse, true)
	await world._frames()
	if world._verb(farm) != "Put the jar back" or ME not in view.jars:
		return "No jar in hand. %s %s %s" % [mouse.position, view.clicked(camera, mouse.position - farm._world_view.position, G.TAKE), world._verb(farm)]
	await world._stand(view.spots[0])
	if world._verb(farm) != "Catch the gnat":
		return "No catch. %s" % farm.verb_target()
	var button := InputEventJoypadButton.new()
	button.pressed = true
	button.button_index = JOY_BUTTON_A
	world._tree().root.push_input(button)
	await world._frames()
	await world._stand(G.TREE + Vector2.RIGHT)
	if world._verb(farm) != "Let them go":
		return "No release."
	for line: String in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT]:
		if not view.reply(4, 1, line).contains("again") or view.pending != 1:
			return "Lost work."
	if not view.reply(4, 1, "Too far").contains("wasn't saved"):
		return "Refusal sounded paid."
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	if GameState.gnat_total != 1 or view.reply(4, 1, G.ALREADY).contains("wasn't"):
		return "Retry failed."
	GameState.gnat_total = 100
	view.refresh()
	camera.global_position = camera._desired_position()
	if not camera.is_position_in_frustum(view.sign.global_position) or not view.names.visible:
		return "Hidden sign."
	var faces: int = 0
	var surfaces: int = 0
	for mesh: ArrayMesh in [view.tree.mesh, view.jar_mesh(5), view.fly_mesh(3, true), view.halo.mesh]:
		var copies: int = 1 if mesh == view.tree.mesh else (4 if mesh == view.jar_mesh(5) else 5)
		faces += copies * mesh.get_faces().size() / 3
		surfaces += copies * mesh.get_surface_count()
	print("Gnat budget %d triangles and %d surfaces." % [faces, surfaces])
	if faces > 5000 or surfaces > 25:
		return "Over budget."
	for hour: float in [5.0, 6.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4 if hour < 6 else 5, hour)
		await world._frames()
		if not view.spots.is_empty() or not view.reply(4, 1, FarmCommands.MAYBE_DONE_TEXT).contains("ended") or view.pending:
			return "Pending at the turn."
	return ""
