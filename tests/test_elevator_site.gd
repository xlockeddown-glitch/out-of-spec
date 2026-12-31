extends RefCounted
## Slice 531: The Slowest Elevator, the place. The door in the canyon hub, the eight rooms, the suit
## air inside them and who the host lets in. Every node made is freed.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const VALLES: String = "valles_marineris"
const HOUR: float = 1.0 / 24.0
const FAR_OFF := Vector3(500.0, 0.0, 500.0)

var _net: Net = Net.new()


func _ground(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _door_at(world_seed: int) -> Vector3:
	return TunnelRock.at_in(VallesDepth.hub_grid_for(world_seed), ElevatorDoor.cell_for(VallesDepth.plan_for(world_seed)))


func _scene(area_id: String) -> WalkAreaScene:
	WalkAreaScene.begin(area_id, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


# --- The door ---------------------------------------------------------------------------

func test_the_door_stands_clear_against_the_north_wall_in_every_plan() -> String:
	ZoneScatter.reset()
	var seen: Dictionary = {}
	for world_seed: int in 50:
		seen[ZoneDepth.hub_variant(VALLES, world_seed)] = true
		var spec: Dictionary = VallesDepth.plan_for(world_seed)
		var grid: PackedStringArray = VallesDepth.hub_grid_for(world_seed)
		var cell: Vector2i = ElevatorDoor.cell_for(spec)
		var step: Vector2i = cell + Vector2i.DOWN
		if not grid[cell.y][cell.x] in ".AB" or not grid[step.y][step.x] in ".AB" or grid[cell.y - 1][cell.x] != "#":
			return "seed %d: the door %s is not on open floor against the north wall" % [world_seed, cell]
		var at: Vector3 = _door_at(world_seed)
		for spot: Array in VallesHub.talus_spots(spec):
			var heap: Vector3 = spot[0]
			if heap.z < at.z + 3.0 and absf(heap.x - at.x) < ElevatorDoor.WIDE_M / 2.0 + float(spot[1]) / 2.0:
				return "seed %d: a talus heap at %s runs into the door" % [world_seed, heap]
		for other: Vector2i in [spec["sign"], spec["hatch"], VallesCrawl.HUB_HATCH_CELL, Camp.cell(VALLES)]:
			for mine: Vector2i in [cell, step]:
				if maxi(absi(other.x - mine.x), absi(other.y - mine.y)) < 1:
					return "seed %d: %s is on the door's cells" % [world_seed, other]
			if maxi(absi(other.x - cell.x), absi(other.y - cell.y)) < 2:
				return "seed %d: %s is beside the door" % [world_seed, other]
		var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(VALLES, 0, {}, world_seed, 0)
		var allows: Callable = VallesHub.wall_foot_allows(world_seed)
		for mine: Vector2i in [cell, step]:
			var there: Vector3 = TunnelRock.at_in(grid, mine)
			if not keep.has(mine) or allows.call(Vector2(there.x, there.z)):
				return "seed %d: %s is not kept clear" % [world_seed, mine]
		for day: int in [1, 2, 9]:
			for prop: Dictionary in ZoneScatter.zone_props(VALLES, 0, world_seed, day):
				if prop["cell"] == cell or prop["cell"] == step:
					return "seed %d day %d: a %s lies at the door" % [world_seed, day, prop["kind"]]
	return "" if seen.size() == VallesDepth.HUB_PLANS.size() else "Fifty seeds did not give every plan: %s" % [seen.keys()]


func test_no_rock_stands_in_front_of_the_door() -> String:
	for variant: int in VallesDepth.HUB_PLANS.size():
		var problem: String = _in_hub(variant, _rock_problem)
		if problem != "":
			return "Plan %d: %s" % [variant, problem]
	return ""


func _rock_problem() -> String:
	var door: Vector3 = ElevatorDoor.hub_position()
	var north: float = door.z - TunnelRock.CELL_M / 2.0
	var leaf: float = north + ElevatorDoor.DEEP_M / 2.0 + ElevatorDoor.LEAF_Z_M - 0.05
	if leaf <= north + VallesLook.WALL_OFFSET_M:
		return "The canyon wall steps out in front of the leaves."
	var wide := Basis.from_scale(Vector3(3.4, 4.0, 1.9))
	var behind := Transform3D(wide, Vector3(door.x + 2.5, 1.0, north - 0.75))
	if not is_equal_approx(ElevatorDoor.rock_behind(behind).origin.z, behind.origin.z - ElevatorDoor.ROCK_BACK_M):
		return "The rock behind the door stands back."
	for at: Vector3 in [Vector3(door.x + 6.0, 1.0, north - 0.75), Vector3(door.x, 0.0, north + 0.75)]:
		if ElevatorDoor.rock_behind(Transform3D(wide, at)).origin != at:
			return "The rock beside the door and the floor stay where they were."
	return ""


func test_the_nearer_prompt_wins_between_the_sign_and_the_door() -> String:
	return _in_hub(2, func() -> String:
		var hub: Node = _hub_scene()
		var problem: String = _prompt_problem(hub)
		hub.free()
		return problem
	)


func test_in_at_the_door_and_out_again_with_the_rover_as_it_was() -> String:
	for variant: int in VallesDepth.HUB_PLANS.size():
		var problem: String = _in_hub(variant, _trip_problem)
		if problem != "":
			return "Plan %d: %s" % [variant, problem]
	return ""


func _trip_problem() -> String:
	var me: String = GameState.local_player_id
	GameState.player_places[me] = [VALLES, 0]
	GameState.cold_since[me] = GameClock.elapsed_days - 2.5 * HOUR
	var hub: Node = _hub_scene()
	var parked := Transform3D(Basis(Vector3.UP, 0.4), ElevatorDoor.hub_position())
	hub._rover.global_transform = parked
	hub._tell_air()
	var told: int = hub._told_air_step
	var warned: bool = hub._told_warn
	var target: Dictionary = { "kind": "elevator", "id": "" }
	WalkAreaScene.area_id = ""
	hub._rover._speed_mps = 2.0
	hub._use_hub(target)
	var problem: String = ""
	if WalkAreaScene.area_id != "" or hub._hub_verb(target) != "" or not str(hub._hud._log_lines[-1]).contains("Park the rover first"):
		problem = "A rolling rover must be parked first."
	hub._rover._speed_mps = 0.0
	hub._prepare_elevator()
	if WalkAreaScene.area_id != ElevatorRooms.LOBBY_ID or not hub._rover.keep_parked_on_exit:
		problem = "The door leads into the lobby and the rover stays parked."
	hub.free()
	if problem != "" or told <= 0:
		return problem if problem != "" else "Setup: some air is used."
	# The lobby's way out loads this scene again.
	hub = _hub_scene()
	if not hub._air_due or hub._told_air_step != told or hub._told_warn != warned or ZoneDepth.arrive_from != "":
		problem = "The hub must restore the suit warnings before clearing the lobby arrival."
	var lines: int = hub._hud._log_lines.size()
	hub._tell_air()
	if not hub._rover.global_transform.is_equal_approx(parked):
		problem = "Out of the door the rover is where it was left."
	elif hub._told_air_step != told or hub._hud._log_lines.size() != lines:
		problem = "The air already told is not told again."
	hub.free()
	return problem


func _hub_scene() -> Node:
	var scene: Node = (load(SceneSwitcher.VALLES_SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


## Runs `check` in a world whose canyon has the outline `variant`, then puts everything back.
func _in_hub(variant: int, check: Callable) -> String:
	var held: Dictionary = {}
	for key: String in ["camps_open", "world_seed", "rover_zone", "rover_depth", "player_places", "rover_transforms", "cold_since"]:
		var value: Variant = GameState.get(key)
		held[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	var held_local: Array = [ZoneDepth.local_zone, ZoneDepth.local_depth, ZoneDepth.local_layout.duplicate(true),
		ZoneDepth.arrive_pending, ZoneDepth.arrive_at, ZoneDepth.arrive_from, WalkAreaScene.area_id, WalkAreaScene.arrive_cell, WalkAreaScene.parked_on_entry]
	var world_seed: int = 0
	while ZoneDepth.hub_variant(VALLES, world_seed) != variant:
		world_seed += 1
	GameState.world_seed = world_seed
	GameState.rover_zone = VALLES
	GameState.rover_depth = 0
	GameState.camps_open.assign([VALLES])
	ZoneDepth.arrive_pending = false
	ZoneDepth.local_zone = VALLES
	ZoneDepth.local_depth = 0
	ZoneDepth.local_layout = {}
	var problem: String = check.call()
	for key: String in held:
		var now: Variant = GameState.get(key)
		if now is Array or now is Dictionary:
			now.assign(held[key])
		else:
			GameState.set(key, held[key])
	ZoneDepth.local_zone = held_local[0]
	ZoneDepth.local_depth = held_local[1]
	ZoneDepth.local_layout = held_local[2]
	ZoneDepth.arrive_pending = held_local[3]
	ZoneDepth.arrive_at = held_local[4]
	ZoneDepth.arrive_from = held_local[5]
	WalkAreaScene.area_id = held_local[6]
	WalkAreaScene.arrive_cell = held_local[7]
	WalkAreaScene.parked_on_entry = held_local[8]
	return problem


func _kind_at(scene: Node, at: Vector3) -> String:
	scene._rover.global_position = at
	return str(scene._valles_near().get("kind", ""))


func _prompt_problem(scene: Node) -> String:
	if scene.find_children("Door", "Node3D", true, false).size() != 1:
		return "The hub draws one door."
	var sign_at: Vector3 = VallesDepth.sign_position()
	var door: Vector3 = ElevatorDoor.hub_position()
	var told: Array[String] = []
	var steps: int = int(ceil(_ground(sign_at, door) / 0.5))
	for i: int in steps + 1:
		var at: Vector3 = sign_at.lerp(door, float(i) / float(steps))
		var want: String = "sign" if _ground(at, sign_at) <= _ground(at, door) else "elevator"
		var got: String = _kind_at(scene, at)
		if got != want:
			return "At %s the hub offers '%s', not the nearer '%s'." % [at, got, want]
		if told.is_empty() or told.back() != got:
			told.append(got)
	if told != ["sign", "elevator"]:
		return "The prompt should change once: %s" % [told]
	var spots: Dictionary[String, Vector3] = {
		"camp": Camp.position(VALLES), "hatch": VallesDepth.hatch_position(),
		"crawl_hatch": VallesCrawl.hub_position(), "sign": sign_at, "elevator": door,
	}
	for kind: String in spots:
		var got: String = _kind_at(scene, spots[kind])
		if got != kind:
			return "At the %s's own spot the hub offers '%s'." % [kind, got]
	var verb: String = scene._hub_verb({ "kind": "elevator", "id": "" })
	return "" if verb != "" else "A parked rover can go in at the door."


# --- The rooms --------------------------------------------------------------------------

func test_every_room_is_sound_and_everything_can_be_walked_to() -> String:
	for area_id: String in ElevatorRooms.IDS:
		var area: WalkArea = WalkArea.get_area(area_id)
		if area == null or not WalkArea.ids().has(area_id):
			return "%s is not registered." % area_id
		if area.problem() != "":
			return "%s is bad: %s" % [area_id, area.problem()]
		if not CrawlGround.OWN_WALLS.has(area_id):
			return "%s draws its own walls." % area_id
		var cells: Dictionary = ElevatorRooms.CELLS[area_id]
		var open: Dictionary = WalkAreaState.new(area).reachable(area.spawn_cell)
		for station: String in cells:
			if not open.has(cells[station]) or ElevatorRoom.say(station) == "":
				return "%s: the %s cannot be reached, or says nothing." % [area_id, station]
		for stair: Dictionary in area.stairs:
			var before: Vector2i = (stair["cell"] as Vector2i) + Vector2i.RIGHT
			if not open.has(stair["cell"]) or not open.has(before) or cells.values().has(before):
				return "%s: the stairs door needs its free floor." % area_id
		if area_id == ElevatorRooms.LOBBY_ID or area_id == ElevatorRooms.CAR_ID:
			continue
		# The hotel has its front desk besides, two floors their tube, one Mrs. Bell's case and the top its seat.
		# Floor 1 has Ansel's trunk as well.
		var want: int = 6 if area_id in ["elevator_f1", "elevator_f2", "elevator_f3", "elevator_f4", "elevator_top"] else 5
		if area_id == "elevator_f1":
			want = 7
		if cells.size() + area.stairs.size() != want:
			return "%s has %d stations, not %d." % [area_id, cells.size() + area.stairs.size(), want]
		for station: String in cells:
			var before: Vector2i = (cells[station] as Vector2i) + Vector2i.DOWN
			if not open.has(before) or cells.values().has(before):
				return "%s: no free floor before the %s." % [area_id, station]
	return ""


func test_no_dead_end_and_nothing_leads_up() -> String:
	for area_id: String in WalkArea.ids():
		var area: WalkArea = WalkArea.get_area(area_id)
		for stair: Dictionary in area.stairs:
			var to: String = str(stair["to_area"])
			if ElevatorRooms.has(to) and (not ElevatorRooms.has(area_id) or to != ElevatorRooms.LOBBY_ID):
				return "%s leads up, or into the elevator, by %s." % [area_id, to]
		if not ElevatorRooms.has(area_id):
			continue
		if area_id == ElevatorRooms.LOBBY_ID:
			if not area.stairs.is_empty() or area.exit_scene != SceneSwitcher.VALLES_SCENE or area.hub_place != VALLES:
				return "Only the lobby leads out, to the canyon, and has no stairs."
		elif area.exit_scene != "" or area.stairs.size() != 1:
			return "%s has one way out, by its stairs." % area_id
	return ""


func test_the_rooms_build_say_their_line_and_lead_back() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	GameState.walk_areas = {}
	FarmCommands.guest = false
	var texts: Array[String] = []
	var problem: String = ""
	for area_id: String in ElevatorRooms.IDS:
		var scene: WalkAreaScene = _scene(area_id)
		problem = _room_problem(scene, texts)
		scene.free()
		if problem != "":
			break
	CoopWalkers.forget()
	GameState.walk_areas = held_areas
	FarmCommands.guest = held_guest
	return problem if problem != "" else _height_problem(texts)


## Walks up to everything in the room and uses it; adds what the room shows to `texts`.
func _room_problem(scene: WalkAreaScene, texts: Array[String]) -> String:
	var area: WalkArea = scene.area
	var lobby: bool = area.id == ElevatorRooms.LOBBY_ID
	var wanted: Array = ["Car", "DrumHouse", "Card", "Port", "Tubes"] if lobby \
		else (["Stairs", "Bell", "KeyBoard", "Port", "Lever", "Stool"] if area.id == ElevatorRooms.CAR_ID
		else ["Stairs", "Landing", "Tube", "Port", "Gauge", "Plate", "Call"])
	for node_name: String in wanted:
		if scene.find_children(node_name, "Node3D", true, false).size() != 1:
			return "%s draws one %s." % [area.id, node_name]
	texts.append(area.title)
	texts.append(area.exit_text)
	for label: Node in scene.find_children("*", "Label3D", true, false):
		texts.append((label as Label3D).text)
	for plate: Node in scene.find_children("Plate", "Node3D", true, false):
		var labels: Array[Node] = plate.find_children("*", "Label3D", true, false)
		if labels.size() != 1 or (labels[0] as Label3D).text != "TOP":
			return "%s: the plate says TOP." % area.id
	var stations: Dictionary = ElevatorRooms.CELLS[area.id]
	for station: String in stations:
		scene.walker.position = area.cell_to_world(stations[station])
		scene.use_nearest()
		if station == ElevatorLasts.TRUNK:
			# Not there before the last stop: neither to a click nor to E (test_elevator_lasts has it after).
			if scene._interactions["elevator:trunk"][1].enabled or scene._elevator.has_node(^"SeedTrunk") or scene._hint.text == ElevatorRoom.say(station):
				return "%s: the trunk is there too soon." % area.id
			texts.append(ElevatorRoom.say(station))
			texts.append(ElevatorRoom.hint(station))
			continue
		if scene._hint.text != ElevatorRoom.say(station):
			return "%s: E at the %s says '%s'." % [area.id, station, scene._hint.text]
		texts.append(scene._hint.text)
		texts.append(ElevatorRoom.hint(station))
		if station == "gate" and not scene._hint.text.contains("OUT OF ORDER SINCE THURSDAY"):
			return "The gate says the card's words."
		if station == "gauge" and not scene._hint.text.contains("TOP"):
			return "The needle is all the way over at TOP."
	var paths: Array[String] = []
	scene.change_scene = func(path: String) -> void: paths.append(path)
	if lobby:
		scene.walker.position = area.cell_to_world(area.hatch_cell)
		scene.use_nearest()
		return "" if paths == [SceneSwitcher.VALLES_SCENE] else "The lobby's way out goes to the canyon: %s" % [paths]
	texts.append(ElevatorRoom.stairs_hint(area.id))
	scene.walker.position = area.cell_to_world(area.stairs[0]["cell"])
	scene.use_nearest()
	if paths != [WalkAreaScene.SCENE_PATH] or WalkAreaScene.area_id != ElevatorRooms.LOBBY_ID:
		return "%s: the stairs lead to the lobby." % area.id
	return ""


func _height_problem(texts: Array[String]) -> String:
	_gather(DataManager.get_value(ElevatorCase.TABLE, "site", {}), texts)
	var meters := RegEx.create_from_string("(?i)\\d\\s*(m|km|meters?|metres?)\\b")
	for text: String in texts:
		if meters.search(text) != null:
			return "A room's text holds a length: %s" % text
		for place: String in ElevatorCase.PLACES:
			var height: int = int(ElevatorCase.height_of(place))
			if height > 0 and text.contains(str(height)):
				return "A room's text holds a height: %s" % text
	return ""


func _gather(value: Variant, texts: Array[String]) -> void:
	if value is Dictionary:
		for entry: Variant in (value as Dictionary).values():
			_gather(entry, texts)
	else:
		texts.append(str(value))


# --- Suit air and co-op -----------------------------------------------------------------

func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


## What the host makes of a pose sent from `cell` of `area_id` ("" = the walker has left).
func _say(who: String, area_id: String, cell: Vector2i = Vector2i.ZERO, later_ms: int = 0) -> void:
	var at: Vector3 = Vector3.ZERO if area_id == "" else WalkArea.get_area(area_id).cell_to_world(cell)
	_net._host_end.commands.walkers.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, area_id], Time.get_ticks_msec() + later_ms)


func _spawn(area_id: String) -> Vector2i:
	return WalkArea.get_area(area_id).spawn_cell


func _to_canyon(farm: GameStateScript, who: String) -> void:
	farm._set_place(who, VALLES, 0)
	_net._host_end.commands.walkers.out.erase(who)


func test_the_elevator_has_air_of_its_own() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var walkers: Node = _net._host_end.commands.walkers
		for who: String in [farm.local_player_id, _id(guest)]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
			farm._set_place(who, ZonePresence.FARM, 0)
			_to_canyon(farm, who)
			GameClock.elapsed_days += 2.0 * HOUR
			var used: float = farm.cold_of(who)
			if used <= 0.0:
				return "The canyon's air runs in the hub."
			walkers.enter_area(who, ElevatorRooms.LOBBY_ID)
			GameClock.elapsed_days += 0.25 * HOUR
			walkers.enter_area(who, ElevatorRooms.LOBBY_ID, [1.0, 0.0, 1.0, 0.0, 0.0])
			GameClock.elapsed_days += 0.25 * HOUR
			if farm.cold_of(who) != 0.0 or farm.cold_since.has(who):
				return "The suit clock stops in the lobby."
			walkers.leave_area(who)
			if not is_equal_approx(farm.cold_of(who), used):
				return "Out of the lobby the air should be %f, not %f." % [used, farm.cold_of(who)]
			for room: String in [ElevatorRooms.LOBBY_ID, ElevatorRooms.CAR_ID, "elevator_f4"]:
				walkers.enter_area(who, room)
				GameClock.elapsed_days += 0.1 * HOUR
				walkers.leave_area(who)
			walkers.enter_area(who, "elevator_f4")
			walkers.enter_area(who, ElevatorRooms.LOBBY_ID)
			walkers.leave_area(who)
			if not is_equal_approx(farm.cold_of(who), used):
				return "Room to room should keep the air at %f, not %f." % [used, farm.cold_of(who)]
			walkers.enter_area(who, VallesCrawl.ID)
			GameClock.elapsed_days += 0.5 * HOUR
			if farm.cold_of(who) <= used:
				return "In the cleft the suit clock still runs."
			walkers.leave_area(who)
			walkers.enter_area(who, ElevatorRooms.LOBBY_ID)
			GameClock.elapsed_days += 1.5 * HOUR
			walkers.leave_area(who)
			if farm.cold_of(who) != 0.0:
				return "After the grace the suit is fresh: %f" % farm.cold_of(who)
		return ""
	)


func test_a_save_in_the_elevator_opens_in_the_canyon_with_the_air_used() -> String:
	for room: String in [ElevatorRooms.LOBBY_ID, ElevatorRooms.CAR_ID, "elevator_f4"]:
		var got: Array = _saved_in(room, 0.75)
		if got[0] != "" or got[2] <= 0.0 or not is_equal_approx(got[1], got[2]):
			return "Saved in %s: %s" % [room, got]
	return ""


func test_a_save_in_the_elevator_after_the_grace_opens_with_a_fresh_suit() -> String:
	var got: Array = _saved_in(ElevatorRooms.LOBBY_ID, 1.5)
	return "" if got[0] == "" and got[1] == 0.0 and got[2] > 0.0 else "Saved after the grace: %s" % [got]


## The game's own farm, two hours into the canyon and `hours` in `room`, saved and opened again:
## [problem, the air used as it opens, the air used before the elevator].
func _saved_in(room: String, hours: float) -> Array:
	var tree: SceneTree = Engine.get_main_loop()
	var held: Dictionary = SaveGame.snapshot()
	var held_scenes: Array = [tree.current_scene, SaveGame.open_scene, ZoneDepth.local_depth]
	var me: String = GameState.local_player_id
	var day: float = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.elapsed_days = day
	GameState.rover_zone = VALLES
	GameState.rover_depth = 0
	GameState._set_place(me, ZonePresence.FARM, 0)
	GameState._cold_kept.erase(me)
	GameState._set_place(me, VALLES, 0)
	GameClock.elapsed_days = day + 2.0 * HOUR
	var used: float = GameState.cold_of(me)
	CoopWalkers.enter_area(me, room)
	GameClock.elapsed_days += hours * HOUR
	var scene := Node.new()
	scene.scene_file_path = WalkAreaScene.SCENE_PATH
	tree.root.add_child(scene)
	tree.current_scene = scene
	var saved: Dictionary = SaveGame.snapshot()
	tree.current_scene = held_scenes[0]
	scene.free()
	CoopWalkers.leave_area(me)
	GameState._set_place(me, ZonePresence.FARM, 0)
	GameState._cold_kept.erase(me)
	var problem: String = SaveGame.restore(bytes_to_var(var_to_bytes(saved)))
	if problem == "" and SaveGame.open_scene != SceneSwitcher.VALLES_SCENE:
		problem = "It opened %s." % SaveGame.open_scene
	ZoneDepth.local_depth = 0
	var opened: Array = ZonePresence.for_scene(SaveGame.open_scene)
	if not opened.is_empty():
		GameState._set_place(me, opened[0], opened[1])
	var after: float = GameState.cold_of(me)
	GameState._set_place(me, ZonePresence.FARM, 0)
	problem += SaveGame.restore(held)
	SaveGame.open_scene = held_scenes[1]
	ZoneDepth.local_depth = held_scenes[2]
	return [problem, after, used]


func test_a_guest_is_told_of_no_air_running_in_the_lobby() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var host: String = farm.local_player_id
		var both: Array[String] = [host, _id(guest)]
		for who: String in both:
			_to_canyon(farm, who)
		GameClock.elapsed_days += 2.0 * HOUR
		var told := func(running: bool) -> bool:
			_net._now += 1000000
			_net._host_sync.tick(_net._now)
			return _net._both(func() -> bool: return both.all(func(who: String) -> bool: return copy.cold_since.has(who) == running))
		if not told.call(true):
			return "Out in the canyon the guest is told of both stamps."
		for who: String in both:
			_net._host_end.commands.walkers.enter_area(who, ElevatorRooms.LOBBY_ID)
		GameClock.elapsed_days += 0.25 * HOUR
		if not told.call(false):
			return "In the lobby the guest still has stamps: %s" % [copy.cold_since]
		for who: String in both:
			if copy.cold_of(who) != 0.0:
				return "The guest sees air used in the lobby."
		if (FarmSync.snapshot(farm)["cold_since"] as Dictionary).size() != 0:
			return "Someone who joins now would see air running in the lobby."
		return "" if (farm.farm_to_dict()["cold_since"] as Dictionary).has(host) else "The save has the host's stamp."
	)


func test_who_the_host_lets_in() -> String:
	return _net._play(func(farm: GameStateScript, guest: Node) -> String:
		var walkers: Node = _net._host_end.commands.walkers
		var rovers: Node = RoversScript.new()
		rovers.start(_net._host_end, farm)
		walkers.rovers = rovers
		var problem: String = _entry_problem(farm, walkers, _id(guest))
		walkers.rovers = null
		rovers.free()
		return problem
	)


func _entry_problem(farm: GameStateScript, walkers: Node, who: String) -> String:
	var lobby: String = ElevatorRooms.LOBBY_ID
	var car: String = ElevatorRooms.CAR_ID
	var door := Transform3D(Basis.IDENTITY, ElevatorDoor.hub_position())
	_to_canyon(farm, who)
	farm.rover_transforms[GameState.TUNNEL_ROVER] = door
	_say(who, lobby, _spawn(lobby))
	if not walkers.is_in_area(who, lobby):
		return "The host lets a guest into the lobby from the parked rover."
	for room: String in [car, "elevator_f2"]:
		_say(who, room, _spawn(room))
		if not walkers.is_in_area(who, lobby):
			return "Nothing leads from the lobby into %s." % room
	_say(who, "")
	for room: String in ["elevator_f2", car, "elevator_top"]:
		_say(who, room, _spawn(room))
		if walkers.in_area.has(who):
			return "A guest is let into %s from the hub." % room
	farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, FAR_OFF)
	for cell: Vector2i in [_spawn(lobby), ElevatorRooms.FROM_FLOOR]:
		_say(who, lobby, cell)
		if walkers.in_area.has(who):
			return "With no rover at the door the lobby is shut."
	walkers.enter_area(who, "elevator_f3")
	_say(who, "")
	var refused: Array = [[_spawn(lobby), 0], [ElevatorRooms.FROM_CAR, 0], [ElevatorRooms.FROM_FLOOR, WalkersScript.ARRIVAL_MS + 1000]]
	for ask: Array in refused:
		_say(who, lobby, ask[0], ask[1])
		if walkers.in_area.has(who):
			return "A floor's stairs let a guest in at %s, %d ms on." % [ask[0], ask[1]]
	_say(who, lobby, ElevatorRooms.FROM_FLOOR)
	if not walkers.is_in_area(who, lobby):
		return "Down a floor's stairs into the lobby, with the rover gone."
	_say(who, "")
	walkers.enter_area(who, car)
	_say(who, "")
	_say(who, lobby, ElevatorRooms.FROM_CAR)
	if not walkers.is_in_area(who, lobby):
		return "Out of the car into the lobby, with the rover gone."
	walkers.enter_area(who, "elevator_f5")
	_say(who, lobby, ElevatorRooms.FROM_FLOOR)
	if not walkers.is_in_area(who, lobby):
		return "Straight from a floor to the lobby."
	walkers.enter_area(who, "elevator_f1")
	_say(who, "")
	farm._set_place(who, ZonePresence.FARM, 0)
	_to_canyon(farm, who)
	_say(who, lobby, ElevatorRooms.FROM_FLOOR)
	if walkers.in_area.has(who):
		return "A change of place forgets the room that was left."
	walkers.enter_area(who, "elevator_f1")
	walkers._on_player_left(who)
	return "" if not walkers._left_room.has(who) else "A player who leaves the game is forgotten."
