extends RefCounted
## Slice 322: the Ice Caves and Valles Marineris crawlspaces. The data, each puzzle (heater and frozen
## door, mirror and beam, winch bridge and ladder), the saved state, the caches, the cold clock, the
## fall, the hatch and the co-op entry. Every node made is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _farm() -> Node:
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	return farm


func _ice() -> WalkArea:
	return WalkArea.get_area(IceCrawl.ID)


func _valles() -> WalkArea:
	return WalkArea.get_area(VallesCrawl.ID)


## Solves the ice puzzles in order on `state`.
func _solve_ice(state: WalkAreaState) -> void:
	state.carrying = true
	state.thaw("d_frost")
	for id: String in ["m1", "m1", "m2", "m2"]:
		state.use_piece(id)


func _scene(area_id: String) -> WalkAreaScene:
	WalkAreaScene.begin(area_id, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 3.0)))
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	return scene


func test_both_crawls_are_registered_and_sound() -> String:
	for area_id: String in [IceCrawl.ID, VallesCrawl.ID, MineCrawl.ID]:
		var area: WalkArea = WalkArea.get_area(area_id)
		if area == null or not WalkArea.ids().has(area_id):
			return "'%s' must be registered." % area_id
		if area.problem() != "":
			return "'%s' is bad: %s" % [area_id, area.problem()]
		if area.hub_place == "" or not area.near_hub.is_valid():
			return "'%s' needs its hub place and hatch check." % area_id
	if _ice().pets_allowed or _valles().pets_allowed or _ice().allows_pets() or _valles().allows_pets():
		return "Neither crawl lets pets follow."
	if not _ice().has_hazard("cold") or not _ice().needs_suit() or not _ice().slippery:
		return "The ice crawl is cold, needs a suit and is slippery."
	if not _valles().has_hazard("falls") or _valles().has_hazard("air") or _valles().has_hazard("cold") or _valles().needs_suit():
		return "The Valles crawl has falls only."
	return ""


func test_the_hatches_are_at_their_hubs() -> String:
	if not IceCrawl.near_hub_hatch(IceCrawl.hub_position()) or IceCrawl.near_hub_hatch(IceCrawl.hub_position() + Vector3(20.0, 0.0, 0.0)):
		return "The ice hatch check must hold at the hatch only."
	if not VallesCrawl.near_hub_hatch(VallesCrawl.hub_position()) or VallesCrawl.near_hub_hatch(VallesCrawl.hub_position() + Vector3(20.0, 0.0, 0.0)):
		return "The Valles hatch check must hold at the hatch only."
	if _ice().hub_place != IceDepth.ZONE or _valles().hub_place != VallesDepth.ZONE or _ice().exit_scene != SceneSwitcher.ICE_SCENE or _valles().exit_scene != SceneSwitcher.VALLES_SCENE:
		return "Each crawl hangs off its own zone and exits to its scene."
	return ""


func test_the_frozen_door_needs_the_heater_and_stays_open() -> String:
	var state := WalkAreaState.new(_ice())
	var door: Vector2i = _ice().doors[0]["cell"]
	if state.door_open("d_frost") or state.passable(door):
		return "The frozen door must block."
	if state.heat_door("d_frost", 100.0) or state.thaw_s.has("d_frost") and float(state.thaw_s["d_frost"]) > 0.0:
		return "Without the heater nothing warms."
	if state.thaw("d_frost") == "" or state.door_open("d_frost"):
		return "A thaw without the heater must be refused."
	state.carrying = true
	if state.heat_door("d_frost", WalkAreaState.THAW_S - 0.5):
		return "Too little heat must not thaw it."
	if not state.heat_door("d_frost", 1.0):
		return "A few seconds of heat must thaw it."
	if state.thaw("d_frost") != "" or not state.door_open("d_frost") or not state.passable(door):
		return "The thawed door must open."
	state.carrying = false
	if not state.door_open("d_frost"):
		return "A thawed door stays open."
	if state.thaw("d_frost") == "" or state.thaw("d_beam") == "":
		return "A thawed or unfrozen door cannot be thawed."
	return ""


func test_the_mirrors_bring_the_beam_to_the_receiver() -> String:
	var state := WalkAreaState.new(_ice())
	state.carrying = true
	state.thaw("d_frost")
	if not (state.trace_beam()["hits"] as Array).is_empty() or state.door_open("d_beam"):
		return "The beam starts off the receiver."
	state.use_piece("m1")
	state.use_piece("m1")
	if state.mirror_turn("m1") != 2 or state.door_open("d_beam"):
		return "One right mirror is not enough."
	state.use_piece("m2")
	if state.door_open("d_beam"):
		return "The second mirror is not right after one turn."
	state.use_piece("m2")
	if not "recv" in state.trace_beam()["hits"] or not "recv" in state.solved or not state.door_open("d_beam"):
		return "Both mirrors right must open the beam's door."
	state.use_piece("m2")
	if not state.door_open("d_beam"):
		return "A beam that has hit stays solved."
	if state.use_piece("nope") == "":
		return "An unknown piece is refused."
	return ""


func test_the_ice_caches_open_in_order() -> String:
	var area: WalkArea = _ice()
	var state := WalkAreaState.new(area)
	var reach: Dictionary = state.reachable(area.spawn_cell)
	if not reach.has(area.hatch_cell) or not reach.has(area.piece_in("heater")["cell"]):
		return "The hatch and the heater are reachable at the start."
	for cache: Dictionary in area.caches:
		if reach.has(cache["cell"]):
			return "No cache is reachable at the start."
	state.carrying = true
	state.thaw("d_frost")
	reach = state.reachable(area.spawn_cell)
	if not reach.has(area.cache_in("c0")["cell"]) or reach.has(area.cache_in("c1")["cell"]) or reach.has(area.cache_in("c2")["cell"]):
		return "The thaw reaches the gauge blocks only."
	if not reach.has(area.piece_in("m1")["cell"]) or not reach.has(area.piece_in("recv")["cell"]):
		return "The mirrors and the receiver lie behind the frozen door."
	_solve_ice(state)
	reach = state.reachable(area.spawn_cell)
	for cache: Dictionary in area.caches:
		if not reach.has(cache["cell"]):
			return "The beam's door must open every cache (%s)." % cache["id"]
	return ""


func test_the_valles_bridge_ladder_and_alcove_open_in_order() -> String:
	var area: WalkArea = _valles()
	var state := WalkAreaState.new(area)
	var reach: Dictionary = state.reachable(area.spawn_cell)
	if not reach.has(area.hatch_cell) or not reach.has(area.piece_in("winch")["cell"]):
		return "The hatch and the winch are reachable at the start."
	for cache: Dictionary in area.caches:
		if reach.has(cache["cell"]):
			return "No cache is reachable at the start."
	for turn: int in 4:
		if state.use_piece("winch") != "" or "winch" in state.solved:
			return "Four cranks must not finish a five-turn winch."
	if state.winch_turns_left("winch") != 1 or state.use_piece("winch") != "" or not "winch" in state.solved:
		return "The fifth crank runs the bridge out."
	if state.use_piece("winch") == "":
		return "A run-out bridge is not cranked again."
	reach = state.reachable(area.spawn_cell)
	if not reach.has(area.cache_in("c0")["cell"]) or not reach.has(area.piece_in("ladder")["cell"]):
		return "The bridge reaches the far side and the gauge blocks."
	if reach.has(area.cache_in("c1")["cell"]) or reach.has(area.cache_in("c2")["cell"]):
		return "The middle and the alcove need the ladder."
	if state.use_piece("ladder") != "":
		return "The ladder must come down."
	reach = state.reachable(area.spawn_cell)
	if not reach.has(area.cache_in("c1")["cell"]) or not reach.has(area.cache_in("c2")["cell"]):
		return "The ladder reaches the middle band and the high alcove."
	if not area.cache_in("c2")["cell"] in area.high_cells:
		return "The silk cache sits in the high alcove."
	return ""


func test_a_ladder_cannot_come_down_before_the_bridge_is_crossed() -> String:
	var area: WalkArea = _valles()
	var state := WalkAreaState.new(area)
	if state.reachable(area.spawn_cell).has(area.piece_in("ladder")["cell"]):
		return "The ladder's foot lies beyond the gap."
	if not state.is_fall(Vector2i(9, 7)) or state.is_fall(Vector2i(8, 7)):
		return "Only the ledge cells are falls."
	state.use_piece("ladder")
	if not state.is_fall(Vector2i(9, 7)):
		return "The ladder covers its own cells, not the gap."
	return ""


func test_puzzle_state_saves_loads_and_survives_json() -> String:
	var state := WalkAreaState.new(_ice())
	_solve_ice(state)
	state.loot("c0")
	var raw: Variant = JSON.parse_string(JSON.stringify({ IceCrawl.ID: state.to_dict() }))
	if WalkAreaState.saved_problem(raw) != "":
		return "The saved state must be valid: %s" % WalkAreaState.saved_problem(raw)
	var back := WalkAreaState.new(_ice(), (raw as Dictionary)[IceCrawl.ID])
	if not "d_frost" in back.solved or not "recv" in back.solved or back.mirror_turn("m1") != 2 or back.mirror_turn("m2") != 1:
		# m2 starts at 3 and is turned twice (3 to 0 to 1)
		return "Solved doors and mirror turns must survive a save."
	if not back.door_open("d_beam") or not back.is_looted("c0") or not "decor_gauge_block_set" in (back.area.cache_in("c0")["reward"]["decor"] as Array):
		return "Doors, loot and decor must survive a save."
	if back.carrying or not back.thaw_s.is_empty():
		return "A carried heater is this visit only."
	var valles := WalkAreaState.new(_valles())
	for turn: int in 5:
		valles.use_piece("winch")
	var again := WalkAreaState.new(_valles(), JSON.parse_string(JSON.stringify(valles.to_dict())))
	if not "winch" in again.solved or not again.passable(Vector2i(9, 7)):
		return "A run-out bridge must stay out after a reload."
	for bad: Variant in [{ "a": { "solved": "x" } }, { "a": { "counters": [] } }, { "a": { "counters": { "m": "x" } } }]:
		if WalkAreaState.saved_problem(bad) == "":
			return "A bad saved entry must be refused: %s" % [bad]
	return ""


func test_the_host_works_pieces_and_caches_pay_once() -> String:
	var farm: Node = _farm()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = ""
	if farm.pull_walk_lever(IceCrawl.ID, "m1") != "" or farm.walk_area_state(IceCrawl.ID).mirror_turn("m1") != 1:
		problem = "The host turns a mirror by id."
	if problem == "" and farm.loot_walk_cache(IceCrawl.ID, "c0") == "":
		problem = "A cache behind the frozen door must refuse."
	if problem == "" and farm.pull_walk_lever(IceCrawl.ID, "d_frost", "p1") == "":
		problem = "The host refuses a thaw before the heater is picked up."
	if problem == "" and farm.pull_walk_lever(IceCrawl.ID, "heater", "p1") != "":
		problem = "The host lets a player pick up the heater."
	if problem == "" and farm.pull_walk_lever(IceCrawl.ID, "d_frost", "p2") == "":
		problem = "Another player's thaw is refused: the heater is p1's."
	if problem == "" and (farm.pull_walk_lever(IceCrawl.ID, "d_frost", "p1") != "" or farm.pull_walk_lever(IceCrawl.ID, "d_frost", "p1") == ""):
		problem = "The host thaws a frozen door once."
	var before: int = farm.credits
	if problem == "" and (farm.loot_walk_cache(IceCrawl.ID, "c0") != "" or farm.credits != before + 30):
		problem = "The gauge blocks pay 30 CR."
	if problem == "" and (farm.loot_walk_cache(IceCrawl.ID, "c0") == "" or farm.credits != before + 30):
		problem = "A cache pays once."
	if problem == "" and int(farm.decor_found.get("decor_gauge_block_set", 0)) != 1:
		problem = "The cache's decor id is kept."
	FarmCommands.guest = true
	if problem == "" and farm.pull_walk_lever(IceCrawl.ID, "m2") == "":
		problem = "A guest cannot work a piece."
	FarmCommands.guest = held_guest
	farm.free()
	return problem


func test_every_cache_of_both_pays_once() -> String:
	var farm: Node = _farm()
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	var problem: String = ""
	var area: WalkArea = _valles()
	for turn: int in 5:
		if farm.pull_walk_lever(VallesCrawl.ID, "winch") != "" and problem == "":
			problem = "Setup: the winch must turn."
	if farm.pull_walk_lever(VallesCrawl.ID, "ladder") != "" and problem == "":
		problem = "Setup: the ladder must come down once the bridge is out."
	var before: int = farm.credits
	var total: int = 0
	for cache: Dictionary in area.caches:
		total += int(cache["reward"]["credits"])
		if farm.loot_walk_cache(VallesCrawl.ID, str(cache["id"])) != "":
			problem = "Valles cache %s must open." % cache["id"]
	if problem == "" and farm.credits != before + total:
		problem = "The three Valles caches pay %d CR." % total
	if problem == "" and farm.loot_walk_cache(VallesCrawl.ID, "c2") == "":
		problem = "A second loot pays nothing."
	farm.walk_areas = {}
	for id: String in ["heater", "d_frost", "m1", "m1", "m2", "m2"]:
		if farm.pull_walk_lever(IceCrawl.ID, id, "p1") != "" and problem == "":
			problem = "Setup: the host must take '%s'." % id
	before = farm.credits
	total = 0
	for cache: Dictionary in _ice().caches:
		total += int(cache["reward"]["credits"])
		if problem == "" and farm.loot_walk_cache(IceCrawl.ID, str(cache["id"])) != "":
			problem = "Ice cache %s must open." % cache["id"]
	if problem == "" and farm.credits != before + total:
		problem = "The three ice caches pay %d CR." % total
	FarmCommands.guest = held_guest
	farm.free()
	return problem


func test_the_cold_drains_and_sends_the_walker_up_at_zero() -> String:
	var state := WalkAreaState.new(_ice())
	state.tick_cold(WalkAreaState.COLD_LIMIT_S - 1.0)
	if state.cold_out() or state.cold_left_s() != 1.0:
		return "The cold clock counts down."
	state.tick_cold(1.0)
	if not state.cold_out():
		return "At zero the cold is out."
	if WalkAreaState.new(_valles()).cold_left_s() != -1.0:
		return "Valles has no cold clock."
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var scene: WalkAreaScene = _scene(IceCrawl.ID)
	var exits: Array[String] = []
	scene.change_scene = func(path: String) -> void: exits.append(path)
	var problem: String = ""
	if scene.readout_text().find("COLD") < 0:
		problem = "The cold readout is shown."
	scene.state.cold_used_s = WalkAreaState.COLD_LIMIT_S - 0.5
	scene.tick_hazards(1.0)
	if problem == "" and exits != [SceneSwitcher.ICE_SCENE]:
		problem = "At zero the walker exits safely to the ice hall: %s" % [exits]
	scene.free()
	GameState.walk_areas = held_areas
	return problem


func test_a_fall_in_valles_lands_back_at_the_start() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var scene: WalkAreaScene = _scene(VallesCrawl.ID)
	var problem: String = ""
	var last := scene.area.cell_to_world(Vector2i(7, 8))
	CoopWalkers.area_moved(scene.area.id, last, 0.0, 0.0)
	scene.walker.global_position = scene.area.cell_to_world(Vector2i(9, 7))
	scene.tick_hazards(0.0)
	if scene.area.world_to_cell(scene.walker.global_position) != scene.area.spawn_cell:
		problem = "A fall must put the walker back at the start."
	elif CoopWalkers.spot(CoopWalkers.area_poses(scene.area.id)[GameState.local_player_id]) != scene.walker.global_position:
		problem = "The fall must reset walking distance before the next movement."
	scene.free()
	GameState.walk_areas = held_areas
	return problem


func test_the_hatch_exits_to_each_zone_and_the_scene_builds_the_pieces() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	GameState.walk_areas = {}
	FarmCommands.guest = false
	var problem: String = ""
	for entry: Array in [[IceCrawl.ID, SceneSwitcher.ICE_SCENE], [VallesCrawl.ID, SceneSwitcher.VALLES_SCENE]]:
		var scene: WalkAreaScene = _scene(entry[0])
		var exits: Array[String] = []
		scene.change_scene = func(path: String) -> void: exits.append(path)
		if scene.area.id != entry[0] or scene.pieces == null or scene.pieces.nodes.size() != scene.area.pieces.size():
			problem = "The scene builds '%s' and every piece." % entry[0]
		if problem == "":
			scene.walker.position = scene.area.cell_to_world(scene.area.hatch_cell)
			scene.use_nearest()
			if exits != [entry[1]]:
				problem = "The hatch of '%s' exits to its zone: %s" % [entry[0], exits]
		scene.free()
		if problem != "":
			break
	GameState.walk_areas = held_areas
	FarmCommands.guest = held_guest
	return problem


func test_the_heater_is_carried_and_thaws_the_door_in_the_scene() -> String:
	var held_areas: Dictionary = GameState.walk_areas
	var held_guest: bool = FarmCommands.guest
	GameState.walk_areas = {}
	FarmCommands.guest = false
	var held_heaters: Dictionary = GameState.walk_heaters
	GameState.walk_heaters = {}
	var me: String = GameState.local_player_id
	var scene: WalkAreaScene = _scene(IceCrawl.ID)
	var problem: String = ""
	var door_at: Vector3 = scene.area.cell_to_world(scene.area.doors[0]["cell"]) + Vector3(-WalkArea.CELL_M, 0.0, 0.0)
	var far_at: Vector3 = scene.area.cell_to_world(scene.area.spawn_cell)
	scene.walker.position = scene.area.cell_to_world(scene.area.piece_in("heater")["cell"])
	CoopWalkers.enter_area(me, IceCrawl.ID, [scene.walker.position.x, 0.0, scene.walker.position.z, 0.0, 0.0])
	scene.use_nearest()
	if not scene.state.carrying or scene.readout_text().find("HEATER") < 0:
		problem = "E picks up the heater and the readout shows it."
	if problem == "" and GameState.walk_heaters.get(me, "") != IceCrawl.ID:
		problem = "The host records who carries the heater."
	scene.refresh()
	if problem == "" and not scene.state.carrying:
		problem = "The carried heater survives a refresh."
	if problem == "":
		# Heat, then walk away: the warmth is lost.
		scene.walker.position = door_at
		scene.pieces.tick(1.0)
		if float(scene.state.thaw_s.get("d_frost", 0.0)) <= 0.0:
			problem = "Standing by the door warms it."
		scene.walker.position = far_at
		scene.pieces.tick(0.1)
		if problem == "" and scene.state.thaw_s.has("d_frost"):
			problem = "Walking away resets the thaw clock."
	if problem == "":
		# A client that says it carries the heater when the host has no record of it is refused, once.
		GameState.walk_heaters = {}
		scene.walker.position = door_at
		CoopWalkers.in_area[me]["pose"] = [door_at.x, 0.0, door_at.z, 0.0, 0.0]
		scene.pieces.tick(WalkAreaState.THAW_S + 0.1)
		if scene.state.door_open("d_frost") or GameState.walk_area_state(IceCrawl.ID).solved.has("d_frost"):
			problem = "The host thawed a door for a walker it never saw take the heater."
		elif scene.state.thaw_s.has("d_frost") or not scene.pieces._thaw_refused.has("d_frost"):
			problem = "A refused thaw clears the clock and is not retried."
		scene.pieces.tick(1.0)
		if problem == "" and scene.state.thaw_s.has("d_frost"):
			problem = "A refused thaw does not start again while the walker stands there."
		scene.walker.position = far_at
		scene.pieces.tick(0.1)
		GameState.walk_heaters = { me: IceCrawl.ID }
	if problem == "":
		scene.walker.position = door_at
		CoopWalkers.in_area[me]["pose"] = [door_at.x, 0.0, door_at.z, 0.0, 0.0]
		scene.pieces.tick(WalkAreaState.THAW_S + 0.1)
		if not scene.state.door_open("d_frost") or (scene.door_bodies["d_frost"] as Node3D).visible:
			problem = "The thawed door opens in the scene right after the tick."
		elif scene.state.carrying or scene.readout_text().find("HEATER") >= 0:
			problem = "The heater is spent once the door thaws."
		elif GameState.walk_heaters.has(me):
			problem = "The host forgets a spent heater."
	CoopWalkers.leave_area(me)
	scene.free()
	GameState.walk_areas = held_areas
	GameState.walk_heaters = held_heaters
	FarmCommands.guest = held_guest
	return problem


func test_the_hub_hatch_cells_are_floor_and_clear_of_the_other_targets() -> String:
	for map: PackedStringArray in [IceDepth.hub_grid(), VallesDepth.hub_grid()]:
		var cell: Vector2i = IceCrawl.HUB_HATCH_CELL if map == IceDepth.hub_grid() else VallesCrawl.HUB_HATCH_CELL
		if not map[cell.y][cell.x] in ".AB":
			return "The crawl hatch cell %s must be a floor cell." % [cell]
	for world_seed: int in 8:
		var cell: Vector2i = VallesCrawl.HUB_HATCH_CELL
		if not VallesDepth.hub_grid_for(world_seed)[cell.y][cell.x] in ".AB":
			return "The Valles crawl hatch cell must be floor in every hub plan (seed %d)." % world_seed
	var ice: Vector3 = IceCrawl.hub_position()
	if not IceCrawl.near_hub_hatch(ice):
		return "The ice crawl hatch is reachable at its own spot."
	if IceDepth.near_hatch(ice) or ZoneDepth.near_lift(ice, 0) or IceDepth.near_crate(ice) or IceDepth.near_sign(ice) or IceDepth.near_pod(ice):
		return "An ice hub target sits on the crawl hatch, so the CRAWL use could never be chosen."
	var valles: Vector3 = VallesCrawl.hub_position()
	if not VallesCrawl.near_hub_hatch(valles):
		return "The Valles crawl hatch is reachable at its own spot."
	if VallesDepth.near_hatch(valles) or VallesDepth.near_sign(valles):
		return "A Valles hub target sits on the crawl hatch, so the CRAWL use could never be chosen."
	return ""


func test_an_old_save_with_only_levers_and_looted_loads() -> String:
	var raw: Dictionary = { IceCrawl.ID: { "levers": ["x"], "looted": ["c0"] } }
	if WalkAreaState.saved_problem(raw) != "":
		return "An old save must still be valid."
	var state := WalkAreaState.new(_ice(), raw[IceCrawl.ID])
	if not state.solved.is_empty() or not state.counters.is_empty() or not state.is_looted("c0"):
		return "An old save keeps its loot and starts the new parts empty."
	if state.mirror_turn("m2") != 3 or state.door_open("d_frost"):
		return "An old save starts the pieces at their own start."
	return ""


func test_an_out_of_range_mirror_counter_wraps() -> String:
	var area: WalkArea = _ice()
	var big := WalkAreaState.new(area, { "counters": { "m1": 7 } })
	var negative := WalkAreaState.new(area, { "counters": { "m1": -1 } })
	if big.mirror_turn("m1") != 3 or negative.mirror_turn("m1") != 3:
		return "A mirror counter wraps into 0..3 (7 and -1 are both 3)."
	big.use_piece("m1")
	negative.use_piece("m1")
	if big.mirror_turn("m1") != 0 or negative.mirror_turn("m1") != 0:
		return "Turning a wrapped mirror still works."
	big.trace_beam()
	return ""


func test_piece_ids_are_unique_across_levers_pieces_and_doors() -> String:
	var area: WalkArea = WalkArea.new()
	area.id = "dup"
	area.rows = PackedStringArray(["#####", "#...#", "#####"])
	area.spawn_cell = Vector2i(1, 1)
	area.hatch_cell = Vector2i(1, 1)
	area.doors = [{ "id": "a", "cell": Vector2i(3, 1) }]
	area.pieces = [{ "id": "a", "kind": "heater", "cell": Vector2i(2, 1) }]
	if area.problem() == "":
		return "A piece sharing a door's id must be refused."
	area.pieces = [{ "id": "p", "kind": "heater", "cell": Vector2i(2, 1) }]
	if area.problem() != "":
		return "Distinct ids are fine: %s" % area.problem()
	return ""


func test_ice_is_slick_and_a_ladder_climbs() -> String:
	var slid: Vector3 = PhobosWalker.slick_velocity(Vector3(3.0, 0.0, 0.0), Vector3.ZERO, 3.0, 0.1)
	if slid.x <= 0.0 or slid.x >= 3.0:
		return "On ice the speed eases down, it neither stops nor holds."
	if PhobosWalker.slick_velocity(Vector3.ZERO, Vector3(2.0, 0.0, 0.0), 3.0, 10.0) != Vector3(2.0, 0.0, 0.0):
		return "On ice the speed reaches the target in time."
	var held_areas: Dictionary = GameState.walk_areas
	GameState.walk_areas = {}
	var ice: WalkAreaScene = _scene(IceCrawl.ID)
	var valles: WalkAreaScene = _scene(VallesCrawl.ID)
	var problem: String = ""
	if ice.walker.slick_accel <= 0.0 or valles.walker.slick_accel != 0.0:
		problem = "Only the ice crawl is slick."
	valles.state.solved.append("ladder")
	valles.walker.global_position = valles.area.cell_to_world(Vector2i(16, 6))
	valles.pieces.tick(0.0)
	if problem == "" and not valles.walker.climbing:
		problem = "On the lowered ladder the walker climbs."
	ice.free()
	valles.free()
	GameState.walk_areas = held_areas
	return problem


## 319's hook: a crawl puzzle gives host XP in its skill.
func test_a_crawl_xp_hook_gives_skill_xp() -> String:
	var farm: Node = _farm()
	var before: int = farm.skill_xp("climbing")
	farm.add_skill_xp("", "climbing", 2, "crawl_climbing")
	var got: int = farm.skill_xp("climbing")
	farm.free()
	return "" if got == before + 2 else "Climbing XP went %d -> %d." % [before, got]
