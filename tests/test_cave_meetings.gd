extends RefCounted

const Deposits: GDScript = preload("res://tests/test_crawl_deposits.gd")
# Hash of all sixty daily farm layouts per seed, recorded on fc49c114.
# Batch 66 moved some animals: slice 761's walks and turned bay for Bram (with the Badlands sign past
# its drive) and slice 765's two house lots take ground. With those undone, the older hashes come back.
# Batch 68: the same for slice 808's snow patch, which keeps the ground at the snow angels clear.
# Slice 818 moved these twice: its finds keep off the sand shelves and homes keep clear of finds,
# then the homes keep off the sand too. With both undone, the older hashes come back.
const FARM: Dictionary[int, int] = {0: 2077443288, 7: 196556319, 99: 3359460117, 384: 2858105241, 424242: 1088957679}


func test_sixty_days() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_sixty_days_before_circus)


func _sixty_days_before_circus() -> String:
	var seen: Dictionary = {}
	for world_seed: int in FARM:
		var days: Array[int] = []
		var empty: Dictionary = {}
		var previous: Array[String] = []
		for day: int in 60:
			days.append(hash(Meetings.for_day(world_seed, day)))
			var today := Meetings.cave_for_day(world_seed, day)
			if today.size() != 4 or today != Meetings.cave_for_day(world_seed, day):
				return "Expected four repeatable meetings on day %d." % day
			var caves: Array[String] = []
			var gifts := 0
			for m: Dictionary in today:
				if m.area in caves or m.id != m.kind or m.area != Meetings.CAVES[m.kind].area:
					return "Repeated or misplaced animal %s." % m
				caves.append(m.area)
				if m.gift in ["stone", "seed_stock"]:
					gifts += 1
				elif m.gift != "":
					return "Unknown gift."
				var area := WalkArea.get_area(m.area)
				var cell: Vector2i = m.cell
				if m.at != area.cell_to_world(cell):
					return "Off center."
				if cell not in seen.get_or_add(m.id, []):
					seen[m.id].append(cell)
					var why := _site(area, cell)
					if why != "":
						return "%s %s %s" % [area.id, cell, why]
			caves.sort()
			if caves == previous:
				return "Same four caves two days running."
			previous = caves
			if gifts != 1:
				return "Expected one gift."
			for spec: Dictionary in Meetings.CAVES.values():
				var id: String = spec.area
				empty[id] = 0 if id in caves else int(empty.get(id, 0)) + 1
				if empty[id] > 10:
					return id + " stayed empty."
		if hash(days) != FARM[world_seed]:
			return "Changed the farm draw for %d." % world_seed
	for kind: String in Meetings.CAVES:
		if seen.get(kind, []).size() != Meetings.CAVES[kind].cells.size():
			return "Not all sites came up for " + kind
	return ""


func test_no_open_site() -> String:
	var today := Meetings.cave_for_day(384, 0)
	var m: Dictionary = today.front()
	var area := WalkArea.get_area(m.area)
	var kept := area.air_refills.duplicate()
	area.air_refills.append_array(Meetings.CAVES[m.kind].cells)
	var fewer := Meetings.cave_for_day(384, 0)
	area.air_refills = kept
	if fewer.size() != 3 or fewer.any(func(row: Dictionary) -> bool: return row.area == area.id):
		return "Used an occupied cave."
	return "" if fewer.filter(func(row: Dictionary) -> bool: return row.gift != "").size() == 1 else "Lost the gift."


func _site(area: WalkArea, cell: Vector2i) -> String:
	if area.char_at(cell) != "." or cell.distance_to(area.hatch_cell) < 2 or cell in Deposits.new()._used(area):
		return "Occupied floor."
	if cell in area.thin_air or cell in area.blast.get("cells", []) or area.nodes.any(func(n: Dictionary) -> bool: return n.cell == cell):
		return "Hazard or deposit."
	var before := WalkAreaState.new(area).reachable(area.spawn_cell)
	if not before.erase(cell):
		return "Behind a puzzle."
	var blocked := Deposits.Blocked.new(area)
	blocked.excluded = cell
	return "" if blocked.reachable(area.spawn_cell) == before else "No way past."


const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_cave_checks_and_book() -> String:
	var held := GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22)
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	var problem := _visit(farm)
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


func _visit(farm: State) -> String:
	var old := farm.farm_to_dict()
	old.animals_met = {"day": 1, "players": {HOST: ["chicks_0", "pair_1"]}}
	var today := Meetings.cave_for_day(farm.world_seed, 1)
	var m: Dictionary = today.filter(func(row: Dictionary) -> bool: return row.gift != "").front()
	var area := WalkArea.get_area(m.area)
	var calls: Array[bool] = []
	farm.meetings_changed.connect(func() -> void: calls.append(true))
	var moved := "It has moved on."
	var closer := "Walk a little closer."
	var at: Vector3 = m.at
	var pose := [at.x, at.y, at.z, 0.0, 0.0]
	var walkers: Node = farm.walkers_node
	farm.player_places[HOST] = [area.hub_place, 0]
	if farm.meet_animal(m.id, 1) != closer:
		return "Met from the hub."
	walkers.in_area[HOST] = {"area": "other_cave", "pose": pose}
	if farm.meet_animal(m.id, 1) != closer:
		return "Met in the wrong cave at matching coordinates."
	walkers.in_area[HOST].area = area.id
	farm.player_places.clear()
	if farm.meet_animal(m.id, 1) != closer:
		return "A stale cave pose on the farm counted."
	farm.player_places[HOST] = [area.hub_place, 0]
	pose[0] = at.x + WalkArea.REACH_M + 0.1
	if farm.meet_animal(m.id, 1) != closer:
		return "Met from too far away."
	pose[0] = at.x
	if farm.meet_animal("not_real", 1) != moved or farm.meet_animal(m.id, 2) != moved:
		return "Accepted a made-up or stale meeting."
	for kind: String in Meetings.CAVES:
		if not today.any(func(row: Dictionary) -> bool: return row.id == kind) and farm.meet_animal(kind, 1) != moved:
			return "Accepted an absent kind."
	var good := "stone" if m.gift == "stone" else FabRules.COLLECTIBLE_INPUT + "seed_stock"
	farm.stone = StonePieces.MAX_STONE
	farm.walk_collectibles["seed_stock"] = WalkAreaState.COUNT_MAX
	var full := TradeRules.room_problem(farm, good, 1)
	if full == "" or farm.meet_animal(m.id, 1) != full or not calls.is_empty() or not farm.animals_met.is_empty() or farm.skill_xp("taming", HOST) != 0:
		return "Refusals must be free and keep the meeting open."
	farm.stone = 0
	farm.walk_collectibles.clear()
	var line: String = DataManager.get_value(&"animals", "meetings/" + m.kind).lines[0]
	line += " There's something by its feet: %s." % TradeRules.good_name(good)
	if farm.meet_animal(m.id, 1) != line or farm.meet_animal(m.id, 1) != "You've already stopped here today.":
		return "Wrong first or second greeting."
	if calls.size() != 1 or TradeRules.stock(farm, good) != 1 or farm.skill_xp("taming", HOST) != 6 + Meetings.CAVES.keys().find(m.id):
		return "Expected one signal, one gift and personal XP."
	var book := farm.farm_to_dict()
	if farm.farm_from_dict(old) != "" or farm.animals_met != old.animals_met:
		return "Lost a slice 703 record."
	old.animals_met.players[HOST].append_array([m.id, m.id])
	if not farm.farm_from_dict(old).contains("animals_met"):
		return "Accepted duplicate cave ids."
	if farm.farm_from_dict(book) != "" or not farm.met_today(m.id, HOST) or TradeRules.stock(farm, good) != 1:
		return "Lost a cave visit on load."
	GameClock.elapsed_days += 1
	return "" if farm.farm_to_dict().animals_met.is_empty() and not farm.met_today(m.id, HOST) else "Yesterday survived."


func test_cave_and_room_notebook_rows() -> String:
	var farm: State = State.new()
	farm.build_registry()
	var hidden := Notebook._animals(farm).slice(10)
	var kinds := Meetings.CAVES.keys() + Meetings.ROOMS.keys() + MoonMeetings.KINDS.keys()
	for kind: String in kinds:
		farm._award_xp("meet_" + kind, "player_2")
	var found := Notebook._animals(farm).slice(10)
	farm.free()
	if hidden.size() != 20 or found.size() != 20:
		return "Expected seven cave rows, six room rows and seven rows for the friends with a game after the farm."
	for i: int in 20:
		var kind: String = kinds[i]
		var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + kind)
		if hidden[i].id != kind or hidden[i].found or hidden[i].name != "???" or hidden[i].text != ("Somewhere under the ground." if i < 7 else "Somewhere through a door." if i < 13 else str(words.get("hint", "Somewhere on a moon."))):
			return "A cave row gave the game away."
		if not found[i].found or found[i].name != words.name or found[i].text != words.verb:
			return "Forgot a friend's cave visit."
	return ""


const World: GDScript = preload("res://tests/test_claim_world.gd")


func _scene(id: String, cell: Vector2i = Vector2i.ZERO) -> WalkAreaScene:
	for day: int in range(1, 61):
		for m: Dictionary in Meetings.cave_for_day(GameState.world_seed, day) + Meetings.rooms_for_day(GameState.world_seed, day):
			if m.area != id or (cell != Vector2i.ZERO and cell != m.cell):
				continue
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
			GameState.player_places[HOST] = [ZonePresence.FARM if m.id in Meetings.ROOMS else WalkArea.get_area(id).hub_place, 0]
			WalkAreaScene.area_id = id
			var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
			(Engine.get_main_loop() as SceneTree).root.add_child(scene)
			scene.camera.follow_smoothing = 0
			return scene
	return null


func test_real_key_priority_and_walk() -> String:
	var world: World = World.new()
	var held := world._saved()
	var old := WalkAreaScene.area_id
	var reduced := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	GameState.local_player_id = HOST
	GameState.animals_met = {}
	var scene := _scene(MineCrawl.ID, Vector2i(1, 3))
	var problem := await _press_and_pass(world, scene)
	scene.free()
	if problem == "":
		scene = _scene(OlympusCrawl.ID)
		scene.walker.position = scene.cave_meeting.position
		if scene.cave_meeting.target().is_empty() or not str(scene.nearest_target().get("hint", "")).begins_with("Mine "):
			problem = "The meeting took a deposit's prompt."
		scene.free()
	WalkAreaScene.area_id = old
	GameSettings.set_reduced_effects(reduced)
	world._put_back(held)
	return problem


func _press_and_pass(world: World, scene: WalkAreaScene) -> String:
	var view := scene.cave_meeting
	var m := view.meeting
	var player := scene.walker
	player.position = view.position + Vector3.FORWARD * 2
	if view.target().is_empty() or scene.nearest_target().get("hint") != scene.hatch_click.hint:
		return "The meeting took the hatch prompt."
	player.position = view.position + Vector3.BACK * 1.5
	scene._toast_left = 0
	view._process(1.0)
	if not (-view.poses[0].basis.z.normalized()).is_equal_approx(Vector3.BACK):
		return "The hen did not turn to look."
	await world._frames(3)
	if not scene._hint.text.contains("Hen at the seam  Ask what it found") or not scene.camera.is_position_in_frustum(view.position):
		return "Missing hen or E prompt. " + scene._hint.text
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(2)
	var words: Dictionary = DataManager.get_value(&"animals", "meetings/mine_hen")
	if not scene._hint.text.begins_with(words.lines[(view.day - 1) % 3]) or not GameState.met_today(m.id, HOST):
		return "E did not leave the day's line. " + scene._hint.text
	if not scene.nearest_target().is_empty() or not view.has_node("Puff"):
		return "Expected a puff and no second prompt."
	player.set_physics_process(false)
	player.position = view.position + Vector3.FORWARD * 1.5
	var tree := world._tree()
	var step := 1.0 / Engine.physics_ticks_per_second
	var hopped := false
	for frame: int in Engine.physics_ticks_per_second:
		await tree.physics_frame
		player.walk(Vector3.BACK, step)
		if frame > 3 and player.model.speed_mps < MoonGravity.speed_mps(player.moon) - 0.05:
			return "Slowed down walking through the meeting."
		if view.poses[0].origin.x > 0.2:
			hopped = true
	view._process(0.25)
	if not hopped or not is_zero_approx(view.poses[0].origin.x) or player.position.z < view.position.z + 1.5 or view.has_node("Puff"):
		return "Missing sidestep, blocked walker or lingering puff."
	GameSettings.set_reduced_effects(true)
	view._process(0.25)
	var still := view.poses.duplicate()
	player.position = view.position
	view._process(1.0)
	if still != view.poses:
		return "Reduced effects moved."
	GameSettings.set_reduced_effects(false)
	var day := view.day
	GameClock.elapsed_days += 1
	GameClock.day_started.emit(day + 1)
	view._process(19.9)
	if view.day != day or view.meeting != m or not view.target().is_empty():
		return "A close change popped or yesterday could still be met."
	view._process(0.4)
	if view.day != day or view.poses[0].basis.x.length() >= still[0].basis.x.length():
		return "No soft shrink."
	view._process(0.5)
	return "" if view.day == day + 1 else "Yesterday stayed."


func test_all_poses_and_budget() -> String:
	var world: World = World.new()
	var held := world._saved()
	var old := WalkAreaScene.area_id
	var problem := ""
	for spec: Dictionary in Meetings.CAVES.values() + Meetings.ROOMS.values():
		var scene := _scene(spec.area)
		problem = _check_art(scene)
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = old
	world._put_back(held)
	return problem


func _check_art(scene: WalkAreaScene) -> String:
	var view := scene.cave_meeting
	var kind: String = view.meeting.kind
	var count := 2 if kind in ["aquifer_rabbits", "ice_rabbits", "snow_rabbits"] else 1
	if view.drawings.size() != count or not view.is_processing():
		return "Wrong number of animals in " + kind
	var puff := RoundKit.made("meeting_puff", MeetingsView._puff)
	var draws := puff.get_surface_count()
	var tris := puff.get_faces().size() / 3
	for i: int in count:
		var node: MultiMeshInstance3D = view.drawings[i]
		var mesh := node.multimesh.mesh
		draws += mesh.get_surface_count()
		tris += mesh.get_faces().size() / 3 * node.multimesh.instance_count
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return "Animal shadow."
		var floor_y := INF
		for vertex: Vector3 in mesh.get_faces():
			var at: Vector3 = view.poses[i] * vertex
			floor_y = minf(floor_y, at.y)
			if Vector2(at.x, at.z).length() + 0.29 > WalkArea.CELL_M / 2:
				return "%s could jump through a wall at %s." % [kind, at]
		if absf(floor_y) > CrawlGround.RELIEF_M:
			return kind + " is off the floor."
	print("%s with puff costs %d draws and %d triangles." % [kind, draws, tris])
	if draws > 4 or tris > 12000:
		return "Over budget."
	for day: int in range(1, 61):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		GameClock.guest_time_shown.emit()
		scene.walker.position = view.position + Vector3.LEFT * 7
		view._process(0.1)
		if view.meeting.is_empty():
			if view.is_processing() or not view.drawings.is_empty():
				return "An empty cave is still drawing or processing."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(view.day + 1, 12)
			GameClock.guest_time_shown.emit()
			return "" if view.day == GameClock.get_day_index() else "Guest missed the next day."
	return "Never saw an empty room."
