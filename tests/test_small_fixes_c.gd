extends RefCounted

const GameStateScript = preload("res://scripts/autoload/GameState.gd")
const PuckerSoundsTest = preload("res://tests/test_pucker_sounds.gd")
const CavePropsTest = preload("res://tests/test_cave_props.gd")
const ElevatorSiteTest = preload("res://tests/test_elevator_site.gd")

const HOST: String = "player_1"
## How far the highest ground under a rover must stand above the middle's to count as a slope.
const SLOPE_M: float = 0.1
const TURN_RAD: float = 0.7


func _state() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = "player_1"
	return gs


## Runs `check` on a farm of its own, with no pads and no walkers, and puts both back.
func _on_bare_ground(check: Callable) -> String:
	var gs: Node = _state()
	var pads: Dictionary[Vector2i, float] = Terrain.level_points
	var walkers: Dictionary = CoopWalkers.out
	var none: Array[Vector2i] = []
	Terrain.use_pads(none, gs.dug)
	CoopWalkers.out = {}
	var problem: String = check.call(gs)
	Terrain.level_points = pads
	CoopWalkers.out = walkers
	gs.free()
	return problem


func _pose(at: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TURN_RAD), Vector3(at.x, y, at.y))


## How far the highest ground under a rover at `at` is above the ground at its middle.
func _rise(gs: Node, at: Vector2) -> float:
	return Terrain.highest_under(_pose(at, 0.0), gs.dug) - Terrain.height(at, gs.dug)


## "" when the rover's middle is clearly lower than the ground under it and yet it stands on top.
func _rests(gs: Node, what: String) -> String:
	var pose: Transform3D = gs.rover_transforms[gs.ROVER]
	var centre: float = Terrain.height(Vector2(pose.origin.x, pose.origin.z), gs.dug)
	var high: float = Terrain.highest_under(pose, gs.dug)
	if high - centre < SLOPE_M:
		return "%s: the ground there is no slope (%f against %f)." % [what, high, centre]
	return "" if pose.origin.y >= high - 0.001 else "%s: the rover is %f m into the slope." % [what, high - pose.origin.y]


func test_a_rover_moved_off_the_pump_rests_on_the_slope() -> String:
	return _on_bare_ground(_pump_problem)


## Where the ground it is sent to is level, a hole beside it makes the slope.
func _pump_problem(gs: Node) -> String:
	var area: Rect2 = RiverPumpSite.STATION.merge(RiverPumpSite.PLANT_PAD)
	for z: int in int(area.size.y):
		for x: int in int(area.size.x):
			var at: Vector2 = area.position + Vector2(x + 0.5, z + 0.5)
			if not RiverPumpSite.covers(at, Terrain.ROVER_REACH_M):
				continue
			for side: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				gs.dug.clear()
				if side != Vector2i.ZERO:
					gs.dug[Terrain.cell_at(RiverSave._clear_of_pump(at, gs.dug, gs.stone_pieces)) + side] = 2
				if _rise(gs, RiverSave._clear_of_pump(at, gs.dug, gs.stone_pieces)) < SLOPE_M + 0.05:
					continue
				gs.rover_transforms[gs.ROVER] = _pose(at, Terrain.height(at, gs.dug))
				if RiverSave._move_pump_rovers(gs) != 1:
					return "The rover by the pump was not moved."
				return _rests(gs, "Off the pump")
	return "No spot by the pump sends a rover onto a slope."


func test_a_pad_levelling_the_ground_lifts_a_rover_clear_of_the_slope() -> String:
	return _on_bare_ground(_pad_problem)


func _pad_problem(gs: Node) -> String:
	var none: Array[Vector2i] = []
	for z: int in range(-55, 55):
		for x: int in range(-55, 55):
			# Just past the north edge of two pads, so one end of the rover is over them.
			var at: Vector2 = Vector2(x, z) * Terrain.CELL_M + Vector2(1.0, -0.6)
			Terrain.use_pads(none, gs.dug)
			var before: float = Terrain.highest_under(_pose(at, 0.0), gs.dug)
			var pad: Array[Vector2i] = [Vector2i(x, z), Vector2i(x, z + 1)]
			Terrain.use_pads(pad, gs.dug)
			var after: float = Terrain.highest_under(_pose(at, 0.0), gs.dug)
			if after - maxf(before, Terrain.height(at, gs.dug)) < SLOPE_M + 0.05:
				continue
			gs.rover_transforms[gs.ROVER] = _pose(at, before)
			gs._lift_to_ground()
			return _rests(gs, "Beside a new pad")
	return "No pair of pads raises the ground under one side of a rover."


func test_a_rover_moved_out_of_deep_water_rests_on_the_bank() -> String:
	return _on_bare_ground(_river_problem)


func _river_problem(gs: Node) -> String:
	for z: int in range(WestRiver.AREA.position.y, WestRiver.AREA.end.y):
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			var at := Vector2(x + 0.5, z + 0.5)
			var clear: Vector2 = Terrain.clear_of_deep(at)
			if clear == at or WestRiver.shore_m(at) > WestRiver.REACH_M or _rise(gs, clear) < SLOPE_M + 0.05:
				continue
			gs.rover_transforms[gs.ROVER] = _pose(at, Terrain.height(at, gs.dug))
			if RiverSave._move_rovers(gs) != 1:
				return "The rover in the river was not moved."
			return _rests(gs, "Out of the river")
	return "No deep water sends a rover onto a sloping bank."


func test_the_drum_is_heard_as_soon_as_it_stands_there() -> String:
	var lake: PuckerSoundsTest = PuckerSoundsTest.new()
	# The farm opens at the stage that "why" and "drum" share.
	return await lake._on_farm(2, _drum_problem.bind(lake))


func _drum_problem(farm: Node, sounds: PuckerSounds, lake: PuckerSoundsTest) -> String:
	lake._put(farm, PuckerLook.DRUM_AT)
	for row: Array in [["why", false], ["drum", true], ["q3", true], ["why", false]]:
		_mark(row[0])
		lake._step(sounds, 3.0)
		if (&"drum" in lake._playing(sounds)) != row[1]:
			return "At \"%s\" the drum is %s." % [row[0], "silent" if row[1] else "heard"]
	GameState.pucker_state = { "mark": "drum", "day": 0 }
	var saved: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
	_mark("why")
	lake._step(sounds, 3.0)
	var loaded: Dictionary = SaveGame.from_bytes(saved, "Test")
	var problem: String = loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])
	if problem != "" or str(GameState.pucker_state.get("mark")) != "drum":
		return "The load did not work: %s" % problem
	lake._put(farm, PuckerLook.DRUM_AT)
	lake._step(sounds, 3.0)
	return "" if &"drum" in lake._playing(sounds) else "A farm loaded at \"drum\" has a silent drum."


func _mark(mark: String) -> void:
	GameState.pucker_state = { "mark": mark, "day": 0 }
	GameState.pucker_changed.emit()


func test_the_dropped_ladder_is_not_called_raised() -> String:
	var cave: CavePropsTest = CavePropsTest.new()
	return await cave._with_look(CuteLook._forced, cave._in_area.bind(VallesCrawl.ID, _ladder_problem))


func _ladder_problem(scene: WalkAreaScene) -> String:
	var before: Array[String] = _words_on(scene.pieces.nodes["ladder"])
	for turn: int in 5:
		scene.state.use_piece("winch")
	var problem: String = scene.state.use_piece("ladder")
	scene.pieces.refresh()
	if problem != "" or not "ladder" in scene.state.solved:
		return "The ladder did not drop: %s" % problem
	var after: Array[String] = _words_on(scene.pieces.nodes["ladder"])
	if before != after or before != (["LADDER"] as Array[String]):
		return "The ladder reads %s, then %s." % [before, after]
	return ""


func _words_on(prop: Node3D) -> Array[String]:
	var words: Array[String] = []
	for sign_: Label3D in prop.find_children("*", "Label3D", true, false):
		words.append(sign_.text)
	return words


func test_a_used_box_looks_used_in_the_plain_look() -> String:
	var cave: CavePropsTest = CavePropsTest.new()
	return await cave._with_look(0, _plate_problem.bind(cave))


func _plate_problem(cave: CavePropsTest) -> String:
	for id: String in ["plate", "switch", "keypad", "jack"]:
		var used: Node3D = CaveProps.build(id, Vector3.ZERO, Vector3(1.4, 0.06, 1.4), Color.GOLD)
		var idle: Node3D = CaveProps.build(id, Vector3.ZERO, Vector3(1.4, 0.06, 1.4), Color.GOLD)
		var rest: Array = _box_look(idle)
		CaveProps.set_state(idle, 0.0)
		CaveProps.set_state(used, 1.0)
		var pressed: Array = _box_look(used)
		var other: Array = _box_look(idle)
		CaveProps.set_state(used, 0.0)
		var back: Array = _box_look(used)
		used.free()
		idle.free()
		if pressed[0] > rest[0] - 0.01 or (pressed[1] as Color).get_luminance() > (rest[1] as Color).get_luminance() * 0.8:
			return "A used %s is not lower and darker: %s, at rest %s." % [id, pressed, rest]
		for look: Array in [other, back]:
			if not is_equal_approx(look[0], rest[0]) or not (look[1] as Color).is_equal_approx(rest[1]):
				return "An unused %s looks %s, not %s." % [id, look, rest]
	var opened := WalkAreaState.new(WalkArea.get_area(OlympusCrawl.ID))
	opened.solved.append("d_plate")
	GameState.walk_areas[OlympusCrawl.ID] = opened.to_dict()
	var problem: String = await cave._in_area(OlympusCrawl.ID, _saved_plates_problem)
	if problem != "":
		return problem
	# The aquifer's keypad hangs in a holder with its label, unlike the plates.
	var tops: Array[float] = []
	for solved: Array in [[], ["locker"]]:
		var saved := WalkAreaState.new(WalkArea.get_area(AquiferCrawl.ID))
		saved.solved.assign(solved)
		GameState.walk_areas[AquiferCrawl.ID] = saved.to_dict()
		problem = await cave._in_area(AquiferCrawl.ID, _locker_problem.bind(tops))
		if problem != "":
			return problem
	return "" if tops[1] < tops[0] - 0.01 else "The locker's used keypad stands %s m high, at rest %s." % [tops[1], tops[0]]


func _locker_problem(scene: WalkAreaScene, tops: Array[float]) -> String:
	for child: Node in scene.piece_nodes["panel"].get_children():
		if child.get_meta(CaveProps.KIND, "") == "keypad":
			tops.append(_box_look(child as Node3D)[0])
			return ""
	return "The aquifer's locker has no keypad."


## Every plate there stands 0.06 m high at rest.
func _saved_plates_problem(scene: WalkAreaScene) -> String:
	var found: int = 0
	for puzzle: Dictionary in scene.puzzle_nodes:
		if puzzle["node"].get_meta(CaveProps.KIND) != "plate":
			continue
		found += 1
		if _box_look(puzzle["node"])[0] > 0.05:
			return "A plate whose door is already open is drawn unused."
	return "" if found > 0 else "The area has no plates."


func test_a_save_in_a_zone_crawlspace_opens_its_hub() -> String:
	return _with_save(_crawl_save_problem)


func _crawl_save_problem() -> String:
	var parked := Transform3D(Basis(Vector3.UP, 0.5), Vector3(3.0, 0.05, 20.0))
	# The crawl, its zone, the depth it is entered from, the hub, and whether suit air runs there.
	for row: Array in [
		[VallesCrawl.ID, VallesDepth.ZONE, 0, SceneSwitcher.VALLES_SCENE, true],
		[IceCrawl.ID, IceDepth.ZONE, 0, SceneSwitcher.ICE_SCENE, true],
		[MineCrawl.ID, MineDepth.ZONE, 1, SceneSwitcher.MINE_SCENE, false],
	]:
		var zone: String = row[1]
		GameState.rover_zone = zone
		GameState.rover_depth = row[2]
		GameState.rover_transforms[GameState.TUNNEL_ROVER] = parked
		GameState._set_place(HOST, zone, row[2])
		GameClock.elapsed_days += 0.01
		var used: float = GameState.cold_of(HOST)
		var saved: Dictionary = _saved_in(row[0])
		GameState._set_place(HOST, ZonePresence.FARM, 0)
		GameState.rover_zone = ""
		GameState.rover_transforms.erase(GameState.TUNNEL_ROVER)
		var problem: String = SaveGame.restore(saved)
		if problem != "" or SaveGame.open_scene != row[3]:
			return "A save in %s opened %s. %s" % [row[0], SaveGame.open_scene, problem]
		var at: Transform3D = GameState.rover_transforms.get(GameState.TUNNEL_ROVER, Transform3D.IDENTITY)
		if GameState.rover_zone != zone or GameState.rover_depth != row[2] or not at.is_equal_approx(parked):
			return "After %s the rover is not parked where it was." % row[0]
		# What the hub's scene reports as it opens.
		GameState._set_place(HOST, zone, row[2])
		if row[4] and (used <= 0.0 or GameState.cold_of(HOST) < used - 0.001):
			return "%s: %f %% of the suit was used, %f after the load." % [row[0], used, GameState.cold_of(HOST)]
	return ""


func test_a_save_in_a_farm_room_still_opens_the_farm() -> String:
	return _with_save(_farm_room_save_problem)


func _farm_room_save_problem() -> String:
	GameState.rover_zone = ""
	GameState._set_place(HOST, ZonePresence.FARM, 0)
	var problem: String = SaveGame.restore(_saved_in(BurrowEnd.ID))
	if problem != "" or SaveGame.open_scene != SceneSwitcher.FARM_SCENE:
		return "A save in Burrow End opened %s. %s" % [SaveGame.open_scene, problem]
	return ""


func test_a_guest_goes_out_to_the_rover_and_back_into_the_lobby() -> String:
	var site: ElevatorSiteTest = ElevatorSiteTest.new()
	return site._net._play(func(farm: GameStateScript, guest: Node) -> String:
		var walkers: Node = site._net._host_end.commands.walkers
		var rovers: Node = ElevatorSiteTest.RoversScript.new()
		rovers.start(site._net._host_end, farm)
		walkers.rovers = rovers
		var problem: String = _back_in_problem(site, farm, walkers, site._id(guest))
		walkers.rovers = null
		rovers.free()
		return problem
	)


func _back_in_problem(site: ElevatorSiteTest, farm: GameStateScript, walkers: Node, who: String) -> String:
	var lobby: String = ElevatorRooms.LOBBY_ID
	var at: Vector2i = site._spawn(lobby)
	var door := Transform3D(Basis.IDENTITY, ElevatorDoor.hub_position())
	# Long enough that the door they last stepped through no longer counts.
	var step_ms: int = ElevatorSiteTest.WalkersScript.ARRIVAL_MS + 1000
	site._to_canyon(farm, who)
	farm.rover_transforms[GameState.TUNNEL_ROVER] = door
	for turn: int in 3:
		site._say(who, lobby, at, turn * step_ms)
		if not walkers.is_in_area(who, lobby):
			return "Turn %d: the guest is not let into the lobby from the parked rover." % turn
		site._say(who, "", Vector2i.ZERO, turn * step_ms)
		if walkers.in_area.has(who):
			return "Turn %d: the guest did not get out to the canyon." % turn
	farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, ElevatorSiteTest.FAR_OFF)
	site._say(who, lobby, at, 3 * step_ms)
	if walkers.in_area.has(who):
		return "With the rover gone the guest is let in."
	farm.rover_transforms[GameState.TUNNEL_ROVER] = door
	site._say(who, lobby, at, 3 * step_ms)
	return "" if walkers.is_in_area(who, lobby) else "With the rover back the guest is not let in."


## Runs `check` on the game's own farm, as the host one morning, and puts it back.
func _with_save(check: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var before: Array = [FarmCommands.guest, SaveGame.open_scene, WalkAreaScene.area_id, GameState.local_player_id]
	FarmCommands.guest = false
	GameState.local_player_id = HOST
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	var result: Variant = check.call()
	GameState._set_place(HOST, ZonePresence.FARM, 0)
	GameState.local_player_id = before[3]
	var restored: String = SaveGame.restore(held)
	FarmCommands.guest = before[0]
	SaveGame.open_scene = before[1]
	WalkAreaScene.area_id = before[2]
	return restored + (result if result is String else "The check stopped early.")


## The save made while the screen is the walk area `area_id`, as it comes back from a file.
func _saved_in(area_id: String) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop()
	var previous: Node = tree.current_scene
	var scene := Node.new()
	scene.scene_file_path = WalkAreaScene.SCENE_PATH
	tree.root.add_child(scene)
	tree.current_scene = scene
	WalkAreaScene.area_id = area_id
	var saved: Dictionary = SaveGame.snapshot()
	tree.current_scene = previous
	scene.free()
	return bytes_to_var(var_to_bytes(saved))


## The top of a plain prop's box, and its color.
func _box_look(prop: Node3D) -> Array:
	var slab := prop.get_child(0) as MeshInstance3D
	return [slab.position.y + (slab.mesh as BoxMesh).size.y / 2.0, (slab.material_override as StandardMaterial3D).albedo_color]
