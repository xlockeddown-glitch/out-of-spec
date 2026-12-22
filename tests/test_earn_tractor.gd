extends "res://tests/coop_net.gd"
## Slice 336: earn the tractor. The host starts on foot, the host rover is
## locked until the drive coupling is fitted, and a guest keeps its own rover.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const PATH: String = "user://test_earn_tractor.save"
const HOST: String = "player_1"
const GUEST: String = "player_2"
const GUEST_ROVER: String = "rover_player_2"

var _made: Array[Node] = []


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	_made.append(gs)
	return gs


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


## [host session, its state, its walkers] with both rovers parked at the start.
func _host_walkers(job: int) -> Array:
	var host: Node = _host()
	var state: Node = host.commands.state
	state.build_registry()
	state.tractor_job = job
	state.ensure_player_rover(HOST)
	state.ensure_player_rover(GUEST)
	var rovers: Node = RoversScript.new()
	rovers.start(host, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(host, state, rovers)
	host.commands.walkers = walkers
	host.commands.rovers = rovers
	_made.append_array([walkers, rovers])
	return [host, state, walkers]


## A place as the [x, y, z] list the farm commands take.
func _at(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	_clean_files()
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early."
	_clean_files()
	SaveGame.farm_open = false
	var back: String = SaveGame.restore(held)
	CoopWalkers.forget()
	return problem if problem != "" else back


func _clean_files() -> void:
	for suffix: String in ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]:
		if FileAccess.file_exists(PATH + suffix) or DirAccess.dir_exists_absolute(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func test_the_protocol_is_the_pinned_one() -> String:
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "CoopSession.PROTOCOL is %d, not %d." % [CoopSession.PROTOCOL, ProtocolPin.EXPECTED]
	return ""


func _length(route: Array[Vector2]) -> float:
	return NpcDetours.length_of(PackedVector2Array(route))


## The discs start at the walker's feet and take the shortest way a person can walk, so the
## hint's straight distance is theirs too (the road was about 60 m for a pad 20 m away).
func test_the_errand_route_starts_at_the_feet_and_is_the_short_way() -> String:
	return _with_live(func() -> String:
		var site: Vector2 = GameState.tractor_errand_at()
		var saved_seed: int = GameState.world_seed
		var problem: String = ""
		for world: int in [0, 7, 424242, 99]:
			GameState._set_up_farm(world)
			var solids: Array[Rect2] = Structures.fixed_solids(world)
			for from: Vector2 in [Vector2(2, 2), Vector2(-2, 2), Vector2(0, -8), Vector2(-9, 9), Vector2(30, 6)]:
				CoopWalkers.out[HOST] = [from.x, 0.0, from.y, 0.0, 0.0]
				var route: Array[Vector2] = GameState.tractor_route()
				var straight: float = from.distance_to(site)
				if route.size() < 2 or route[0] != from or route[-1] != site:
					problem = "From %s the route is %s." % [from, route]
				elif _length(route) > straight * 1.35:
					problem = "From %s the route is %.1f m for %.1f m straight." % [from, _length(route), straight]
				for i: int in range(route.size() - 1):
					for solid: Rect2 in solids:
						if not solid.grow(NpcDetours.BODY_M).has_point(from) and not solid.grow(NpcDetours.BODY_M).has_point(site) and NpcDetours.hits_any(route[i], route[i + 1], [solid] as Array[Rect2]):
							problem = "From %s the route goes through %s: %s" % [from, solid, route]
		CoopWalkers.forget()
		GameState._set_up_farm(saved_seed)
		if problem != "":
			return problem
		# A farm loaded before anyone is out: from beside the tractor.
		var rover_at: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
		return "" if GameState.tractor_route()[0] == Vector2(rover_at.x, rover_at.z) else "With nobody out it starts at the tractor.")


## A wall across the way: the route goes round it.
func test_the_errand_route_goes_round_a_wall() -> String:
	return _with_live(func() -> String:
		var before: Dictionary = GameState.stone_pieces.duplicate()
		CoopWalkers.out[HOST] = [2.0, 0.0, 2.0, 0.0, 0.0]
		var open: float = _length(GameState.tractor_route())
		for x: int in range(2, 6):
			GameState.stone_pieces[Vector2i(x, 4)] = StonePieces.WALL
		var walls: Array[Rect2] = NpcDetours.built_rects({}, GameState.stone_pieces)
		var route: Array[Vector2] = GameState.tractor_route()
		GameState.stone_pieces.assign(before)
		CoopWalkers.forget()
		for i: int in range(route.size() - 1):
			if NpcDetours.hits_any(route[i], route[i + 1], walls):
				return "The route goes through the wall: %s" % [route]
		return "" if route.size() > 2 and _length(route) > open else "The wall made no difference: %s" % [route])


## Walks the errand in `parts` ([metres, running]) from beside the tractor, a step at a time,
## as CoopWalkers does. Returns the job's step at the end.
func _go(gs: GameStateScript, parts: Array) -> int:
	var at := Vector3(2.0, 0.0, 2.0)
	var site: Vector2 = gs.tractor_errand_at()
	for part: Array in parts:
		var left: float = part[0]
		while left > 0.0:
			var to: Vector3 = at.move_toward(Vector3(site.x, 0.0, site.y), 0.25)
			gs.tractor_note_move(HOST, at, to, part[1])
			at = to
			left -= 0.25
	return gs.tractor_job


## Someone who never holds the run key got no part and no prompt at the pad.
func test_walking_running_or_half_of_each_all_reach_the_part() -> String:
	var ways: Dictionary = { "walked": [[40.0, false]], "ran": [[40.0, true]], "walked then ran": [[9.0, false], [30.0, true]],
		"ran then walked": [[9.0, true], [30.0, false]], "ran a little": [[6.0, false], [2.0, true], [30.0, false]] }
	for way: String in ways:
		var gs: GameStateScript = _state()
		gs._set_up_farm(424242)
		gs.begin_tractor_job()
		if _go(gs, ways[way]) != GameState.TRACTOR_JOB_PICK_UP:
			return _end_with("Someone who %s the way is at step %d, not PICK UP." % [way, gs.tractor_job])
		var site: Vector2 = gs.tractor_errand_at()
		if gs.tractor_pick_up(site.x, site.y, HOST) != "" or not gs.tractor_has_part(HOST):
			return _end_with("Someone who %s the way must get the part." % way)
	return _end_with("")


func test_the_running_tip_goes_once_they_have_run() -> String:
	var gs: GameStateScript = _state()
	gs._set_up_farm(424242)
	gs.begin_tractor_job()
	_go(gs, [[6.0, false]])
	var tip: String = "Hold %s to run" % Controls.prompt(&"walk_run")
	var first: String = gs.tractor_hint(HOST)
	if not first.contains(tip) or not first.contains(GameState.TRACTOR_ERRAND_NAME):
		return _end_with("The first hint is '%s'." % first)
	gs.tractor_note_move(HOST, Vector3(4, 0, 2), Vector3(4, 0, 8), true)
	var after: String = gs.tractor_hint(HOST)
	if gs.tractor_job != GameState.TRACTOR_JOB_RUN or after.contains(tip) or not after.contains(GameState.TRACTOR_ERRAND_NAME):
		return _end_with("After running the hint is '%s' at step %d." % [after, gs.tractor_job])
	return _end_with("")


## A save made at each step loads there, on foot, and the job can be finished by walking.
func test_a_save_at_every_step_can_be_finished_without_running() -> String:
	return _with_live(func() -> String:
		var site: Vector2 = GameState.tractor_errand_at()
		var there := Vector3(site.x, 0.0, site.y)
		for step: int in range(GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_DONE):
			GameState.tractor_job = step
			GameState.ensure_player_rover(HOST)
			GameState.walk_collectibles.erase(GameState.TRACTOR_PART_ID)
			if step in [GameState.TRACTOR_JOB_INVENTORY, GameState.TRACTOR_JOB_FIT]:
				GameState.walk_collectibles[GameState.TRACTOR_PART_ID] = 1
			var data: Dictionary = bytes_to_var(var_to_bytes(GameState.farm_to_dict()))
			CoopWalkers.forget()
			var problem: String = GameState.farm_from_dict(data)
			if problem != "":
				return problem
			if GameState.tractor_job != step or not CoopWalkers.is_out(HOST):
				return "Step %d loads at %d, on foot %s." % [step, GameState.tractor_job, CoopWalkers.is_out(HOST)]
			var rover_at: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
			GameState.tractor_note_move(HOST, rover_at, rover_at + Vector3(6, 0, 0))
			GameState.tractor_note_move(HOST, rover_at + Vector3(6, 0, 0), there)
			GameState.tractor_pick_up(site.x, site.y, HOST)
			GameState.tractor_inventory_opened(HOST)
			GameState.tractor_fit(rover_at.x, rover_at.z, HOST)
			problem = GameState.get_into_rover(HOST)
			if problem != "" or GameState.tractor_job != GameState.TRACTOR_JOB_DONE:
				return "From a save at step %d the job ends at %d: %s" % [step, GameState.tractor_job, problem]
		return "")


func test_new_game_starts_on_foot_with_a_locked_tractor() -> String:
	return _with_live(func() -> String:
		var problem: String = SaveGame.start_new(PATH)
		SaveGame.farm_open = false
		if problem != "":
			return problem
		if GameState.tractor_job != GameState.TRACTOR_JOB_WALK:
			return "A new farm is at step %d, not WALK." % GameState.tractor_job
		if not CoopWalkers.is_out(HOST):
			return "A new game must start on foot beside the rover."
		var at: Vector3 = CoopWalkers.spot(CoopWalkers.out[HOST])
		if at.distance_to(GameState.parked_rover_transform(GameState.ROVER).origin) > CoopWalkers.REACH_M:
			return "On foot at %s, too far from the rover." % at
		if GameState.get_into_rover(HOST) != GameState.TRACTOR_LOCK_TEXT:
			return "Getting in must be refused while locked."
		if GameState.ride_rover(GameState.ROVER, HOST) != GameState.TRACTOR_LOCK_TEXT:
			return "Riding the host rover must be refused while locked."
		if GameState.tractor_hint(HOST) != "Use W/A/S/D (or the stick) to walk":
			return "The first hint is wrong: %s" % GameState.tractor_hint(HOST)
		return ""
	)


func test_each_step_advances_in_order_and_boarding_finishes() -> String:
	var gs: GameStateScript = _state()
	gs._set_up_farm(424242)
	if gs.tractor_job != GameState.TRACTOR_JOB_DONE:
		return _end_with("A bare new farm must keep a working tractor (DONE).")
	gs.begin_tractor_job()
	if gs.tractor_job != GameState.TRACTOR_JOB_WALK or not gs.tractor_locked():
		return _end_with("A new farm must start at WALK with a locked tractor.")
	# Out of order first: nothing to pick up, nothing to fit.
	if gs.tractor_pick_up(0.0, 0.0, HOST) == "" or gs.tractor_fit(0.0, 0.0, HOST) == "":
		return _end_with("Later steps must not run first.")
	# WALK: about 5 m from the start spot.
	gs.tractor_note_move(HOST, Vector3(0, 0, 2), Vector3(2, 0, 2))
	if gs.tractor_job != GameState.TRACTOR_JOB_WALK:
		return _end_with("2 m must not finish the walk step.")
	gs.tractor_note_move(HOST, Vector3(2, 0, 2), Vector3(6, 0, 2))
	if gs.tractor_job != GameState.TRACTOR_JOB_RUN:
		return _end_with("6 m of walking must reach RUN, at %d." % gs.tractor_job)
	# RUN: reaching the place is enough, walking or running.
	var site: Vector2 = gs.tractor_errand_at()
	var at_site := Vector3(site.x, 0.0, site.y)
	gs.tractor_note_move(HOST, Vector3(6, 0, 2), Vector3(6, 0, 3), true)
	if gs.tractor_job != GameState.TRACTOR_JOB_RUN:
		return _end_with("Far from the place the job must stay at RUN.")
	gs.tractor_note_move(HOST, Vector3(6, 0, 3), at_site, false)
	if gs.tractor_job != GameState.TRACTOR_JOB_PICK_UP:
		return _end_with("Walking to the place must reach PICK UP, at %d." % gs.tractor_job)
	# PICK UP: only at the place, and the part goes into the inventory.
	if gs.tractor_pick_up(0.0, 0.0, HOST) == "" or gs.tractor_has_part(HOST):
		return _end_with("The part is not at the start.")
	if gs.tractor_pick_up(at_site.x, at_site.z, HOST) != "" or not gs.tractor_has_part(HOST):
		return _end_with("Picking the part up must put it in the inventory.")
	if gs.tractor_job != GameState.TRACTOR_JOB_INVENTORY:
		return _end_with("Pick up must reach INVENTORY.")
	# INVENTORY: a guest opening the roll does not count; the host's does.
	if gs.tractor_inventory_opened(GUEST) == "" or gs.tractor_job != GameState.TRACTOR_JOB_INVENTORY:
		return _end_with("A guest must not advance the job.")
	if gs.tractor_inventory_opened(HOST) != "" or gs.tractor_job != GameState.TRACTOR_JOB_FIT:
		return _end_with("Opening the inventory must reach FIT.")
	# FIT: only at the tractor; it consumes the part and unlocks.
	var rover_at: Vector3 = gs.parked_rover_transform(GameState.ROVER).origin
	if gs.tractor_fit(100.0, 100.0, HOST) == "" or not gs.tractor_has_part(HOST):
		return _end_with("Fitting away from the tractor must not work.")
	if gs.tractor_fit(rover_at.x, rover_at.z, HOST) != "" or gs.tractor_has_part(HOST):
		return _end_with("Fitting at the tractor must consume the part.")
	if gs.tractor_job != GameState.TRACTOR_JOB_BOARD or gs.tractor_locked():
		return _end_with("Fitting must unlock the tractor and reach BOARD.")
	if not gs.phone_log.any(func(line: String) -> bool: return line.contains("Drive coupling fitted")):
		return _end_with("Fitting must post a phone line.")
	# BOARD: the first boarding finishes the job and says the controls once.
	if not gs.tractor_boarded(HOST) or gs.tractor_job != GameState.TRACTOR_JOB_DONE:
		return _end_with("The first boarding must finish the job.")
	if gs.tractor_boarded(HOST):
		return _end_with("Boarding again must not say the controls again.")
	return _end_with("")


func test_old_save_keeps_the_tractor_and_loads_in_the_rover() -> String:
	return _with_live(func() -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_FIT
		var farm_data: Dictionary = GameState.farm_to_dict()
		farm_data.erase("tractor_job")
		CoopWalkers.forget()
		var problem: String = GameState.farm_from_dict(farm_data)
		if problem != "":
			return problem
		if GameState.tractor_job != GameState.TRACTOR_JOB_DONE:
			return "An old save loads at step %d, not DONE." % GameState.tractor_job
		if GameState.tractor_locked() or GameState.tractor_lock_for(HOST) != "":
			return "An old save must keep its tractor unlocked."
		if CoopWalkers.is_out(HOST):
			return "An old save must load in the rover, not on foot."
		return ""
	)


func test_save_load_mid_job_keeps_the_step_and_the_host_on_foot() -> String:
	return _with_live(func() -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		GameState.ensure_player_rover(HOST)
		var farm_data: Dictionary = GameState.farm_to_dict()
		CoopWalkers.forget()
		var problem: String = GameState.farm_from_dict(farm_data)
		if problem != "":
			return problem
		if GameState.tractor_job != GameState.TRACTOR_JOB_RUN:
			return "A mid-job load is at step %d, not RUN." % GameState.tractor_job
		if not CoopWalkers.is_out(HOST):
			return "A mid-job load must put the host back on foot."
		if GameState.get_into_rover(HOST) != GameState.TRACTOR_LOCK_TEXT:
			return "A mid-job load must keep the tractor locked."
		return ""
	)


func test_a_guest_gets_its_own_unlocked_rover_and_cannot_advance_the_job() -> String:
	var all: Array = _host_walkers(GameState.TRACTOR_JOB_RUN)
	var host: Node = all[0]
	var state: Node = all[1]
	var walkers: Node = all[2]
	# The guest is on foot beside the rovers (both are parked at the start).
	if walkers.get_out(GUEST, 2.0, 0.0) != "":
		return _end_with("The guest must be able to get out of its own rover.")
	# It cannot ride the locked host rover, and hears why.
	var ride_problem: String = walkers.ride(GUEST, GameState.ROVER)
	if ride_problem != GameState.TRACTOR_GUEST_TEXT or walkers.is_riding(GUEST):
		return _end_with("Riding the locked host rover gave '%s'." % ride_problem)
	if state.ride_rover(GameState.ROVER, GUEST) != GameState.TRACTOR_GUEST_TEXT:
		return _end_with("GameState must refuse a guest ride on the host rover.")
	# Its own rover is unlocked: getting in works.
	if walkers.get_in(GUEST) != "" or walkers.is_out(GUEST):
		return _end_with("The guest's own rover must stay unlocked.")
	# No guest request advances the host's job.
	var site: Vector2 = state.tractor_errand_at()
	state.tractor_note_move(GUEST, Vector3.ZERO, Vector3(50, 0, 50), true)
	if state.tractor_pick_up(site.x, site.y, GUEST) == "":
		return _end_with("A guest pick-up must be refused.")
	if state.tractor_inventory_opened(GUEST) == "" or state.tractor_fit(0.0, 0.0, GUEST) == "":
		return _end_with("A guest inventory or fit must be refused.")
	if state.tractor_job != GameState.TRACTOR_JOB_RUN:
		return _end_with("Guest requests changed the host's step to %d." % state.tractor_job)
	if state.tractor_hint(GUEST) != GameState.TRACTOR_GUEST_TEXT + ".":
		return _end_with("The guest hint is '%s'." % state.tractor_hint(GUEST))
	# Rover farm commands do not run for the locked host rover.
	host.commands.state = state
	var refused: Variant = host.commands.execute(HOST, &"dig", [Vector3i(0, 0, 0)])
	if refused != GameState.TRACTOR_LOCK_TEXT:
		return _end_with("A locked rover command gave '%s'." % [refused])
	return _end_with("")


func test_the_farm_walker_runs_faster_with_walk_run_held() -> String:
	if not is_equal_approx(Walker.speed_for(false), Walker.SPEED_MPS):
		return "Walking speed changed."
	if not is_equal_approx(Walker.speed_for(true), Walker.SPEED_MPS * 1.8):
		return "Running must be about 1.8x walking: %s" % Walker.speed_for(true)
	var walker := Walker.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(walker)
	walker.global_position = Vector3(0, Terrain.height(Vector2.ZERO, GameState.dug), 0)
	Input.action_release(&"walk_run")
	walker.walk(Vector3(0, 0, -1), 0.016)
	var walked: float = walker.velocity.length()
	Input.action_press(&"walk_run")
	walker.walk(Vector3(0, 0, -1), 0.016)
	var ran: float = walker.velocity.length()
	Input.action_release(&"walk_run")
	tree.root.remove_child(walker)
	walker.free()
	if ran <= walked * 1.5:
		return "With walk_run held the walker goes %s, walking %s." % [ran, walked]
	return ""


## RUN places a disc about every 2.5 m, so the marker node has more children than corners.
func test_run_markers_outnumber_the_route_points() -> String:
	var saved_local: String = GameState.local_player_id
	var saved_job: int = GameState.tractor_job
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	GameState.tractor_job = GameState.TRACTOR_JOB_RUN
	var farm: Node = (load("res://scripts/main_farm.gd") as GDScript).new()
	var markers := Node3D.new()
	farm.set(&"_tractor_markers", markers)
	farm.call(&"_refresh_tractor_markers")
	var route: Array = GameState.tractor_route()
	var count: int = markers.get_child_count()
	markers.free()
	farm.free()
	GameState.local_player_id = saved_local
	GameState.tractor_job = saved_job
	if count <= route.size():
		return "RUN built %d markers for %d route points." % [count, route.size()]
	return ""


## Fix round 3: a guest's zone change, a depth change or a field rover's scoped
## emit must not put a host who is out on the errand back beside the tractor.
func test_rover_place_changed_leaves_an_on_foot_host_where_they_stand() -> String:
	var all: Array = _host_walkers(GameState.TRACTOR_JOB_RUN)
	var state: Node = all[1]
	var walkers: Node = all[2]
	var far := Vector3(41.0, 0.0, -37.0)
	walkers.stand(HOST, far)
	state.rover_place_changed.emit()
	if not walkers.is_out(HOST):
		return _end_with("An unscoped rover_place_changed put the host back in the seat.")
	if walkers.spot(walkers.out[HOST]).distance_to(far) > 0.01:
		return _end_with("An unscoped rover_place_changed moved the host to %s." % walkers.spot(walkers.out[HOST]))
	state.rover_place_scope = GameState.TUNNEL_ROVER
	state.rover_place_changed.emit()
	state.rover_place_scope = ""
	if not walkers.is_out(HOST) or walkers.spot(walkers.out[HOST]).distance_to(far) > 0.01:
		return _end_with("A scoped rover_place_changed moved the host.")
	# A host who is not on foot (as after a load) is still stood beside the tractor.
	walkers.out.erase(HOST)
	state.rover_place_changed.emit()
	if not walkers.is_out(HOST):
		return _end_with("A seated host mid-job must be stood beside the tractor.")
	# A finished job keeps the old rule: the walkers are cleared.
	state.tractor_job = GameState.TRACTOR_JOB_DONE
	state.rover_place_changed.emit()
	if walkers.is_out(HOST):
		return _end_with("With the job done, rover_place_changed must clear the walkers as before.")
	return _end_with("")


## A save with the part fitted but the tractor not yet boarded loads on foot,
## so getting in still finishes the job and posts the controls line.
func test_save_load_at_board_keeps_the_host_on_foot_and_boarding_finishes() -> String:
	return _with_live(func() -> String:
		GameState.tractor_job = GameState.TRACTOR_JOB_BOARD
		GameState.ensure_player_rover(HOST)
		var farm_data: Dictionary = GameState.farm_to_dict()
		CoopWalkers.forget()
		var problem: String = GameState.farm_from_dict(farm_data)
		if problem != "":
			return problem
		GameState.rover_place_changed.emit()  # as SaveGame does after a load
		if GameState.tractor_job != GameState.TRACTOR_JOB_BOARD:
			return "A BOARD load is at step %d." % GameState.tractor_job
		if not CoopWalkers.is_out(HOST):
			return "A BOARD load must put the host on foot beside the tractor."
		var said_before: int = GameState.phone_log.count(GameState.tractor_controls_line())
		var boarding: String = GameState.get_into_rover(HOST)
		if boarding != "":
			return "Boarding after a BOARD load gave '%s'." % boarding
		if GameState.tractor_job != GameState.TRACTOR_JOB_DONE or CoopWalkers.is_out(HOST):
			return "Boarding after a BOARD load must finish the job, at %d." % GameState.tractor_job
		if GameState.phone_log.count(GameState.tractor_controls_line()) != said_before + 1:
			return "Boarding must post the controls line once."
		return ""
	)


## How many markers main_farm shows for `step` to `player`; the globals are put back.
func _marker_count(step: int, player: String) -> int:
	var saved_local: String = GameState.local_player_id
	var saved_job: int = GameState.tractor_job
	GameState.local_player_id = player
	GameState.tractor_job = step
	var farm: Node = (load("res://scripts/main_farm.gd") as GDScript).new()
	var markers := Node3D.new()
	farm.set(&"_tractor_markers", markers)
	farm.call(&"_refresh_tractor_markers")
	var count: int = markers.get_child_count()
	markers.free()
	farm.free()
	GameState.local_player_id = saved_local
	GameState.tractor_job = saved_job
	return count


func test_the_markers_follow_the_step_and_clear_when_done() -> String:
	for step: int in [GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_PICK_UP, GameState.TRACTOR_JOB_FIT]:
		if _marker_count(step, HOST) == 0:
			return "Step %d must show markers to the host." % step
	for step: int in [GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_INVENTORY, GameState.TRACTOR_JOB_BOARD, GameState.TRACTOR_JOB_DONE]:
		var count: int = _marker_count(step, HOST)
		if count != 0:
			return "Step %d must show no markers, not %d." % [step, count]
	# The same node, rebuilt as the job moves: DONE leaves nothing behind.
	var saved_local: String = GameState.local_player_id
	var saved_job: int = GameState.tractor_job
	GameState.local_player_id = HOST
	var farm: Node = (load("res://scripts/main_farm.gd") as GDScript).new()
	var markers := Node3D.new()
	farm.set(&"_tractor_markers", markers)
	var seen: Array[int] = []
	for step: int in [GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_PICK_UP, GameState.TRACTOR_JOB_FIT, GameState.TRACTOR_JOB_BOARD, GameState.TRACTOR_JOB_DONE]:
		GameState.tractor_job = step
		farm.call(&"_refresh_tractor_markers")
		# Freed children leave the node at once (remove_child), so this is the live count.
		seen.append(markers.get_child_count())
	markers.free()
	farm.free()
	GameState.local_player_id = saved_local
	GameState.tractor_job = saved_job
	if seen[0] == 0 or seen[1] == 0 or seen[2] == 0 or seen[3] != 0 or seen[4] != 0:
		return "The markers by step were %s: they must show for RUN, PICK_UP and FIT, then none." % [seen]
	return ""


## Today's behaviour: only the host is shown the way.
func test_a_guest_sees_no_markers_on_the_errand_steps() -> String:
	for step: int in [GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_PICK_UP, GameState.TRACTOR_JOB_FIT]:
		var count: int = _marker_count(step, GUEST)
		if count != 0:
			return "A guest at step %d sees %d markers." % [step, count]
	return ""


func _check_spacing(samples: Array[Vector2], route: Array[Vector2], step_m: float, label: String) -> String:
	if samples.size() < 2 or samples[0] != route[0]:
		return "%s: the samples must start at the route's start: %s" % [label, samples]
	var length: float = 0.0
	for i: int in range(route.size() - 1):
		length += route[i].distance_to(route[i + 1])
	for i: int in range(samples.size() - 1):
		var gap: float = samples[i].distance_to(samples[i + 1])
		if gap > step_m + 0.01:
			return "%s: a gap of %.2f m between discs %d and %d (step %.2f)." % [label, gap, i, i + 1, step_m]
		# A bend shortens the straight line, never below 0.7 of the step.
		if gap < step_m * 0.5:
			return "%s: discs %d and %d are %.2f m apart, stacked (step %.2f)." % [label, i, i + 1, gap, step_m]
	if samples.back().distance_to(route.back()) > step_m + 0.01:
		return "%s: the last disc is %.2f m short of the route's end." % [label, samples.back().distance_to(route.back())]
	var want: int = int(floor(length / step_m)) + 1
	if absi(samples.size() - want) > 1:
		return "%s: %d discs for %.1f m, about %d expected." % [label, samples.size(), length, want]
	return ""


func test_route_discs_are_evenly_spaced_and_reach_the_errand() -> String:
	var script: GDScript = load("res://scripts/main_farm.gd") as GDScript
	var step_m: float = float(script.get_script_constant_map()["TRACTOR_MARK_STEP_M"])
	var farm: Node = script.new()
	var real: Array[Vector2] = GameState.tractor_route()
	var bent: Array[Vector2] = [Vector2(0, 0), Vector2(11.3, 0), Vector2(11.3, 7.9), Vector2(4.0, 7.9), Vector2(4.0, 25.0)]
	var problem: String = ""
	for case: Array in [["real route", real], ["bent route", bent]]:
		var route: Array[Vector2] = case[1]
		var samples: Array[Vector2] = farm.call(&"_tractor_route_samples", route, step_m)
		problem = _check_spacing(samples, route, step_m, str(case[0]))
		if problem != "":
			break
	if problem == "":
		var site: Vector2 = GameState.tractor_errand_at()
		var samples: Array[Vector2] = farm.call(&"_tractor_route_samples", real, step_m)
		# The route ends within a reach of the place (checked above); the last disc is at most a step short of that.
		if samples.back().distance_to(site) > GameState.TRACTOR_REACH_M + step_m:
			problem = "The last disc is %.1f m from the errand place." % samples.back().distance_to(site)
	farm.free()
	return problem


## A guest that joins mid-job gets the step, sees the host's changes, and keeps its rover.
func test_a_guest_joining_mid_job_follows_the_step_to_done() -> String:
	var elapsed: float = GameClock.elapsed_days
	var speed: float = GameClock.seconds_per_day
	var paused: bool = GameClock.paused
	var host_days: float = GameClock._host_days
	var host_limit: float = GameClock._host_limit
	var was_guest: bool = FarmCommands.guest
	var saved_local: String = GameState.local_player_id
	var open: bool = SaveGame.farm_open
	SaveGame.farm_open = false
	var events: Array = []
	var host: Node = _host()
	var host_sync: Node = SyncScript.new()
	host_sync.start(host, host.commands.state)
	var state: Node = host.commands.state
	state.set_world_seed(99)
	state.ensure_player_rover(HOST)
	state.ensure_player_rover(GUEST)
	state.tractor_job = GameState.TRACTOR_JOB_PICK_UP
	FarmCommands.guest = true
	var guest: Node = _session()
	var guest_sync: Node = SyncScript.new()
	guest_sync.start(guest, guest.commands.state)
	guest_sync.farm_ready.connect(func() -> void: events.append("ready"))
	var why: String = guest.join(LOCAL, host.port())
	var gstate: Node = guest.commands.state
	var problem: String = "The farm must come after joining."
	if why != "":
		problem = "Joining was refused: %s" % why
	elif _until(func() -> bool: return events.has("ready")):
		problem = ""
		var heard: Array[int] = []
		gstate.tractor_job_changed.connect(func() -> void: heard.append(gstate.tractor_job))
		if gstate.tractor_job != GameState.TRACTOR_JOB_PICK_UP:
			problem = "The guest joined at step %d, not PICK_UP." % gstate.tractor_job
		elif QuestLog.tractor_job_card(gstate, GUEST).get("step", "") != QuestLog.JOB_GUEST_LINE + "\n" + QuestLog.JOB_GUEST_STEPS[GameState.TRACTOR_JOB_PICK_UP]:
			problem = "The guest's card says %s." % [QuestLog.tractor_job_card(gstate, GUEST)]
		elif gstate.rover_for(GUEST) != GUEST_ROVER or gstate.tractor_lock_for(GUEST) != "":
			problem = "The guest must keep its own unlocked rover (%s, '%s')." % [gstate.rover_for(GUEST), gstate.tractor_lock_for(GUEST)]
		else:
			state.tractor_job = GameState.TRACTOR_JOB_FIT
			host_sync.send_farm()
			_until(func() -> bool: return gstate.tractor_job == GameState.TRACTOR_JOB_FIT)
			if gstate.tractor_job != GameState.TRACTOR_JOB_FIT or QuestLog.tractor_job_card(gstate, GUEST).get("step", "") != QuestLog.JOB_GUEST_LINE + "\n" + QuestLog.JOB_GUEST_STEPS[GameState.TRACTOR_JOB_FIT]:
				problem = "The guest did not get FIT (step %d)." % gstate.tractor_job
			elif not GameState.TRACTOR_JOB_FIT in heard:
				problem = "The guest's tractor_job_changed was not emitted: %s." % [heard]
		if problem == "":
			state.tractor_job = GameState.TRACTOR_JOB_DONE
			host_sync.send_farm()
			_until(func() -> bool: return gstate.tractor_job == GameState.TRACTOR_JOB_DONE)
			if gstate.tractor_job != GameState.TRACTOR_JOB_DONE or not QuestLog.tractor_job_card(gstate, GUEST).is_empty():
				problem = "DONE must reach the guest and clear its card (step %d)." % gstate.tractor_job
			elif gstate.rover_for(GUEST) != GUEST_ROVER or gstate.tractor_lock_for(GUEST) != "":
				problem = "The guest lost its own rover at DONE."
	problem = _finish(problem)
	host_sync.free()
	guest_sync.free()
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	GameClock.seconds_per_day = speed
	GameClock.paused = paused
	GameClock._host_days = host_days
	GameClock._host_limit = host_limit
	GameState.local_player_id = saved_local
	SaveGame.farm_open = open
	return problem


func test_burst_speed_covers_a_buffed_run() -> String:
	var fastest: float = Walker.speed_for(true) * (1.0 + MealBuffs.MAX_MAGNITUDE)
	if MealBuffs.MAX_MAGNITUDE < 0.15 or WalkersScript.BURST_MPS <= Walker.speed_for(true) * 1.15:
		return "BURST_MPS %s does not cover a 1.15x run." % WalkersScript.BURST_MPS
	if WalkersScript.BURST_MPS <= fastest:
		return "BURST_MPS %s must be above the fastest run %s." % [WalkersScript.BURST_MPS, fastest]
	var walkers: Node = WalkersScript.new()
	var sane: bool = walkers.is_sane([0.0, 0.0, 0.0, 0.0, fastest])
	walkers.free()
	if not sane:
		return "A pose at the buffed run speed %s must be sane." % fastest
	return ""


func test_farm_dict_problem_rejects_a_bad_tractor_job() -> String:
	var gs: GameStateScript = _state()
	gs._set_up_farm(424242)
	var data: Dictionary = gs.farm_to_dict()
	if gs.farm_dict_problem(data) != "":
		return _end_with("A fresh farm must be valid: %s" % gs.farm_dict_problem(data))
	for bad: Variant in [-1, 7, "3", 2.0, null]:
		var copy: Dictionary = data.duplicate(true)
		copy["tractor_job"] = bad
		if gs.farm_dict_problem(copy) == "":
			return _end_with("tractor_job %s must be rejected." % [bad])
	for good: int in [GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_DONE]:
		var copy: Dictionary = data.duplicate(true)
		copy["tractor_job"] = good
		if gs.farm_dict_problem(copy) != "":
			return _end_with("tractor_job %d must be accepted." % good)
	return _end_with("")


func test_the_step_is_sent_to_guests_when_it_changes() -> String:
	if FarmSync.SHOWN_BY.get(&"tractor_job_changed") != ["tractor_job"]:
		return "FarmSync.SHOWN_BY must map tractor_job_changed to tractor_job."
	var gs: GameStateScript = _state()
	gs._set_up_farm(424242)
	var heard: Array[int] = []
	gs.tractor_job_changed.connect(func() -> void: heard.append(gs.tractor_job))
	gs.begin_tractor_job()
	gs.tractor_note_move(HOST, Vector3(0, 0, 2), Vector3(6, 0, 2))
	if heard != [GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_RUN]:
		return _end_with("tractor_job_changed was heard at %s." % [heard])
	return _end_with("")


## The guest's requests go through FarmCommands.execute as they do over the wire.
func test_execute_refuses_a_guest_on_every_job_step() -> String:
	var all: Array = _host_walkers(GameState.TRACTOR_JOB_PICK_UP)
	var host: Node = all[0]
	var state: Node = all[1]
	var walkers: Node = all[2]
	host.commands.state = state
	var site: Vector2 = state.tractor_errand_at()
	var rover_at: Vector3 = state.parked_rover_transform(GameState.ROVER).origin
	# The guest stands where the host's request would work.
	walkers.stand(GUEST, Vector3(site.x, 0.0, site.y))
	var picked: Variant = host.commands.execute(GUEST, &"tractor_pick_up", [site.x, site.y])
	if not picked is String or picked == "" or state.tractor_job != GameState.TRACTOR_JOB_PICK_UP:
		return _end_with("A guest tractor_pick_up gave '%s', step %d." % [picked, state.tractor_job])
	if int(state.walk_collectibles.get(GameState.TRACTOR_PART_ID, 0)) != 0:
		return _end_with("A guest pick-up must not give the part.")
	state.walk_collectibles[GameState.TRACTOR_PART_ID] = 1
	state.tractor_job = GameState.TRACTOR_JOB_INVENTORY
	var opened: Variant = host.commands.execute(GUEST, &"tractor_inventory_opened", [])
	if not opened is String or opened == "" or state.tractor_job != GameState.TRACTOR_JOB_INVENTORY:
		return _end_with("A guest tractor_inventory_opened gave '%s', step %d." % [opened, state.tractor_job])
	state.tractor_job = GameState.TRACTOR_JOB_FIT
	walkers.stand(GUEST, rover_at + Vector3(1.5, 0.0, 0.0))
	var fitted: Variant = host.commands.execute(GUEST, &"tractor_fit", [rover_at.x, rover_at.z])
	if not fitted is String or fitted == "" or state.tractor_job != GameState.TRACTOR_JOB_FIT:
		return _end_with("A guest tractor_fit gave '%s', step %d." % [fitted, state.tractor_job])
	if int(state.walk_collectibles.get(GameState.TRACTOR_PART_ID, 0)) != 1 or not state.tractor_locked():
		return _end_with("A guest fit must not consume the part or unlock the tractor.")
	return _end_with("")


func test_execute_refuses_move_rover_from_the_host_in_the_locked_rover() -> String:
	var all: Array = _host_walkers(GameState.TRACTOR_JOB_RUN)
	var host: Node = all[0]
	var state: Node = all[1]
	var walkers: Node = all[2]
	host.commands.state = state
	if walkers.is_out(HOST) or walkers.is_riding(HOST):
		return _end_with("The host must be seated for this check.")
	var zone_before: String = state.rover_zone
	for action: StringName in [&"move_rover", &"move_rover_aquifer", &"move_rover_ice"]:
		var refused: Variant = host.commands.execute(HOST, action, [true])
		if refused != GameState.TRACTOR_LOCK_TEXT:
			return _end_with("%s in the locked rover gave '%s'." % [action, refused])
	if state.rover_zone != zone_before:
		return _end_with("A refused move_rover changed the rover's zone.")
	return _end_with("")


## Playtest F1-graphics-10: on the errand's pick-up, fit and get-in steps the floating label and
## the bottom hint named the same key. One prompt for one action, on the keyboard and on a pad.
func test_each_errand_step_shows_one_key_prompt() -> String:
	return _with_live(func() -> String:
		var saved: Array = [GameState.local_player_id, FarmCommands.guest, Controls.last_device, Controls.pad_present_override]
		GameState.local_player_id = HOST
		FarmCommands.guest = false
		GameState.ensure_player_rover(HOST)
		GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.05, 0.0)))
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(farm)
		var problem: String = ""
		for device: Controls.Device in [Controls.Device.KEY, Controls.Device.PAD]:
			Controls.last_device = device
			Controls.pad_present_override = device == Controls.Device.PAD
			for step: int in [GameState.TRACTOR_JOB_PICK_UP, GameState.TRACTOR_JOB_FIT, GameState.TRACTOR_JOB_BOARD]:
				if problem == "":
					problem = _one_prompt_problem(farm, step)
		(Engine.get_main_loop() as SceneTree).root.remove_child(farm)
		farm.free()
		CoopWalkers.forget()
		GameState.local_player_id = saved[0]
		FarmCommands.guest = saved[1]
		Controls.last_device = saved[2]
		Controls.pad_present_override = saved[3]
		return problem)


func _one_prompt_problem(farm: Node, step: int) -> String:
	GameState.tractor_job = step
	var action: StringName = &"get_out_in" if step == GameState.TRACTOR_JOB_BOARD else &"interact"
	var key: String = Controls.prompt(action)
	var walkers: FarmWalkers = farm.get(&"_walkers") as FarmWalkers
	var prompt: VerbPrompt = farm.get(&"_verb_prompt") as VerbPrompt
	var line: Label = farm.get(&"_hover_hint") as Label
	var site: Vector2 = GameState.tractor_errand_at()
	var beside := Vector3(-19.0, 0.05, 0.0)
	var there: Vector3 = Vector3(site.x, 0.05, site.y) if step == GameState.TRACTOR_JOB_PICK_UP else beside
	CoopWalkers.out[HOST] = [there.x, there.y, there.z, 0.0, 0.0]
	walkers._physics_process(0.016)
	var target: Dictionary = farm.call(&"verb_target")
	if target.get("action", &"") != action:
		return "Step %d in reach should offer %s, got %s." % [step, action, target]
	prompt.point_at(Vector2(400.0, 300.0), str(target["verb"]), action)
	farm.set(&"_inspect_left", 0.0)
	farm.call(&"_process", 0.0)
	var shown: String = prompt.text + "\n" + line.text
	var with_label: String = line.text
	prompt.hide()
	farm.call(&"_process", 0.0)
	var without: String = line.text
	if not "[%s]" % key in prompt.text:
		return "Step %d: the floating label should name %s, got '%s'." % [step, key, prompt.text]
	if with_label.contains("Press %s " % key) or with_label.contains("%s: " % key):
		return "Step %d on %s: one action should have one prompt, got '%s'." % [step, key, shown]
	if without.count("Press %s " % key) + without.count("%s: " % key) != 1:
		return "Step %d: with no floating label the hint must say once what to press, got '%s'." % [step, without]
	return ""


## The line names tilling, and a key the player changed.
func test_the_controls_line_reads_the_keys_as_they_are_set() -> String:
	var saved: Array = [Controls.last_device, Controls.pad_present_override]
	Controls.last_device = Controls.Device.KEY
	Controls.pad_present_override = false
	var gs: GameStateScript = _state()
	var plain: String = gs.tractor_controls_line()
	var events: Array[InputEvent] = InputMap.action_get_events(&"rover_till")
	var own := InputEventKey.new()
	own.physical_keycode = KEY_J
	InputMap.action_erase_events(&"rover_till")
	InputMap.action_add_event(&"rover_till", own)
	var changed: String = gs.tractor_controls_line()
	InputMap.action_erase_events(&"rover_till")
	for event: InputEvent in events:
		InputMap.action_add_event(&"rover_till", event)
	Controls.last_device = saved[0]
	Controls.pad_present_override = saved[1]
	if not plain.contains("W drive, S reverse, A and D steer, Space till, F get out. I is the tool roll."):
		return _end_with("With the usual keys the line is '%s'." % plain)
	if not changed.contains("J till") or changed.contains("Space"):
		return _end_with("With tilling on J the line is '%s'." % changed)
	return _end_with("" if GameState.is_quest_or_job_notice(changed) else "The line must count as a job notice.")


## Runs `body` on the farm scene, with the host on foot beside the tractor at step `job`.
func _on_the_farm(job: int, body: Callable) -> String:
	return _with_live(func() -> String:
		var saved: Array = [GameState.local_player_id, FarmCommands.guest, Controls.last_device, Controls.pad_present_override]
		GameState.local_player_id = HOST
		FarmCommands.guest = false
		Controls.last_device = Controls.Device.KEY
		Controls.pad_present_override = false
		GameState.ensure_player_rover(HOST)
		GameState.park_rover(GameState.ROVER, Transform3D(Basis.IDENTITY, Vector3(-20.0, 0.05, 0.0)))
		GameState.tractor_job = job
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		(Engine.get_main_loop() as SceneTree).root.add_child(farm)
		_stand(farm, Vector3(-18.0, 0.05, 0.0))
		var out: Variant = body.call(farm)
		(Engine.get_main_loop() as SceneTree).root.remove_child(farm)
		farm.free()
		CoopWalkers.forget()
		GameState.local_player_id = saved[0]
		FarmCommands.guest = saved[1]
		Controls.last_device = saved[2]
		Controls.pad_present_override = saved[3]
		return out if out is String else "The test stopped early.")


func _stand(farm: Node, at: Vector3) -> void:
	CoopWalkers.out[HOST] = [at.x, at.y, at.z, 0.0, 0.0]
	(farm.get(&"_walkers") as FarmWalkers)._physics_process(0.016)


## What the phone's log says after pressing `code`.
func _said_after(farm: Node, code: Key) -> String:
	var hud: FieldPhoneHUD = farm.get(&"_hud")
	hud._log_lines.clear()
	hud._last_log_msec = 0
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	farm._unhandled_input(event)
	return "\n".join(hud._log_lines)


## Tab says what the dome needs; E with nothing in reach needs no tractor; tilling does.
func test_on_foot_each_key_says_what_it_needs() -> String:
	return _on_the_farm(GameState.TRACTOR_JOB_RUN, func(farm: Node) -> String:
		var part: String = GameState.TRACTOR_PART_NAME
		var beside: String = _said_after(farm, KEY_E)
		_stand(farm, Vector3(-19.0, 0.05, -11.0))
		var tab: String = _said_after(farm, KEY_TAB)
		var use: String = _said_after(farm, KEY_E)
		var till: String = _said_after(farm, KEY_SPACE)
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		var later: String = _said_after(farm, KEY_TAB)
		GameState.tractor_job = GameState.TRACTOR_JOB_RUN
		var door: Vector2 = StationLayout.site_at("cal_lab")
		_stand(farm, Vector3(door.x + 1.0, 0.05, door.y + 1.5))
		if _said_after(farm, KEY_E) != tab:
			return "E at the dome's door said '%s'." % "\n".join((farm.get(&"_hud") as FieldPhoneHUD)._log_lines)
		if not tab.contains("dome") or not tab.contains(part):
			return "Tab for the dome said '%s'." % tab
		if use == "" or use.contains(part):
			return "E with nothing in reach said '%s'." % use
		if not beside.contains(part) or not till.contains(part):
			return "E at the tractor said '%s' and tilling '%s'." % [beside, till]
		return "" if later.contains("dome") and later.contains("rover") and not later.contains(part) else "With the tractor earned Tab said '%s'." % later)


## "Dip the tank" and "Take can" showed at the dead tractor from the first second.
func test_no_fuel_prompt_until_the_tractor_starts() -> String:
	return _on_the_farm(GameState.TRACTOR_JOB_WALK, func(farm: Node) -> String:
		GameState.rover_cans[GameState.ROVER] = RoverFuel.CAN_L
		(farm.get(&"_world_camera") as Camera3D).look_at_from_position(Vector3(-10, 14, 10), Vector3(-19, 0, 0))
		for job: int in range(GameState.TRACTOR_JOB_WALK, GameState.TRACTOR_JOB_DONE + 1):
			GameState.tractor_job = job
			farm._update_verb_prompt()
			var shown: Array[bool] = [farm._fuel_prompt.visible, farm._dip_prompt.visible]
			var want: bool = job >= GameState.TRACTOR_JOB_BOARD
			if shown != ([want, want] as Array[bool]):
				return "At step %d the can and tank prompts are %s." % [job, shown]
		return "")


## Walking off without the part: "Press E to pick it up" is only true at the pad.
func test_the_pick_up_hint_sends_back_to_the_pad_when_out_of_reach() -> String:
	return _on_the_farm(GameState.TRACTOR_JOB_PICK_UP, func(farm: Node) -> String:
		var off: String = farm.tractor_hint_line()
		var site: Vector2 = GameState.tractor_errand_at()
		_stand(farm, Vector3(site.x + 1.0, 0.05, site.y))
		var there: String = farm.tractor_hint_line()
		if off.contains("Press") or not off.contains(GameState.TRACTOR_ERRAND_NAME) or not off.contains(GameState.TRACTOR_PART_NAME):
			return "Away from the pad the hint is '%s'." % off
		return "" if there == GameState.tractor_hint(HOST) else "At the pad the hint is '%s'." % there)


## E takes the part first, though the pad's jig is nearer than it.
func test_e_takes_the_part_before_the_jig_beside_it() -> String:
	return _on_the_farm(GameState.TRACTOR_JOB_PICK_UP, func(farm: Node) -> String:
		for prop: Inspectable in farm.get_tree().get_nodes_in_group(Inspectable.GROUP):
			if prop.prop_id != "steering_encoder_jig":
				continue
			_stand(farm, Vector3(prop.global_position.x, 0.05, prop.global_position.z))
			var verb: String = str(farm.verb_target().get("verb", ""))
			_said_after(farm, KEY_E)
			return "" if verb == "Pick up the %s" % GameState.TRACTOR_PART_NAME and GameState.tractor_has_part(HOST) else "At the jig E is '%s'." % verb
		return "There is no jig on the pad.")


## The roll opened on Tools, and the coupling is on Supplies.
func test_the_inventory_step_opens_the_supplies() -> String:
	return _with_live(func() -> String:
		var saved: Array = [GameState.local_player_id, RoverController.input_blocked]
		GameState.local_player_id = HOST
		var roll := ToolRollUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(roll)
		GameState.tractor_job = GameState.TRACTOR_JOB_DONE
		roll.open()
		var usual: StringName = roll.current_tab()
		roll.close()
		GameState.walk_collectibles[GameState.TRACTOR_PART_ID] = 1
		GameState.tractor_job = GameState.TRACTOR_JOB_INVENTORY
		roll.open()
		var tab: StringName = roll.current_tab()
		roll.close()
		roll.free()
		GameState.local_player_id = saved[0]
		RoverController.input_blocked = saved[1]
		if usual != ToolRollUI.TAB_TOOLS or tab != ToolRollUI.TAB_SUPPLIES:
			return "The roll opens on %s, and with the part on %s." % [usual, tab]
		return "" if ToolRollUI.slots(tab).any(func(slot: Dictionary) -> bool: return slot["id"] == "tractor_part") or GameState.tractor_job == GameState.TRACTOR_JOB_FIT else "The part is not on that tab.")


## Bram has a word on the dead tractor until the part is fetched.
func test_bram_knows_about_the_dead_tractor() -> String:
	return _on_the_farm(GameState.TRACTOR_JOB_RUN, func(farm: Node) -> String:
		var hud: FieldPhoneHUD = farm.get(&"_hud")
		var line: String = "BRAM: " + PlayerText.clean(GameState.bram_line("tractor_waits"))
		if line == "BRAM: ":
			return "Bram has no line."
		var heard: Array[bool] = []
		for job: int in [GameState.TRACTOR_JOB_RUN, GameState.TRACTOR_JOB_FIT, GameState.TRACTOR_JOB_DONE]:
			GameState.tractor_job = job
			hud._log_lines.clear()
			farm._hints_said.clear()
			farm._talk_to_npc("bram")
			heard.append(line in hud._log_lines)
			for child: Node in farm.get_tree().root.find_children("*", "ConversationUI", true, false):
				child.free()
		return "" if heard == ([true, false, false] as Array[bool]) else "Heard at fetch, fit and done: %s" % [heard])


## Words written for the data file were read out at lab level 3.
func test_what_a_lab_gate_also_needs_is_in_plain_words() -> String:
	var gs: GameStateScript = _state()
	for row: Dictionary in DataManager.get_records(&"skills", "lab_gates"):
		var needs: String = str(row.get("needs", ""))
		for bad: String in [".json", "/", "_", "data"]:
			if needs.contains(bad):
				return _end_with("'%s' also needs: %s" % [row["id"], needs])
	return _end_with("" if gs.lab_gates_opened_text(2, 3) == "Daily asks on the Kestrel" else "Level 3 says '%s'." % gs.lab_gates_opened_text(2, 3))


## Both day 2 lines come by the day alone: to a player who never read a probe or grew a turnip.
func test_the_day_two_lines_are_true_for_anyone() -> String:
	var lin: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/lin/quests/thirsty_probe_offer", ""))
	if not lin.contains("turnip") or lin.contains("Your turnip"):
		return "Lin says '%s'." % lin
	var line: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/masa/quests/masa_as_found_offer", ""))
	return "" if line.contains("soil probe") and not line.contains("Saw your") else "MASA says '%s'." % line
