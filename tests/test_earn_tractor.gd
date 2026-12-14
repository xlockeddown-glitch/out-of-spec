extends "res://tests/coop_net.gd"
## Slice 336: earn the tractor. The host starts on foot, the host rover is
## locked until the drive coupling is fitted, and a guest keeps its own rover.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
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


func test_protocol_is_128_and_the_errand_route_is_real() -> String:
	if CoopSession.PROTOCOL != 128:
		return "CoopSession.PROTOCOL is %d, not 128." % CoopSession.PROTOCOL
	var gs: GameStateScript = _state()
	var route: Array[Vector2] = gs.tractor_route()
	if route.size() < 2:
		return _end_with("The errand route must not be empty: %s" % [route])
	var length: float = 0.0
	for i: int in range(route.size() - 1):
		length += route[i].distance_to(route[i + 1])
	var site: Vector2 = gs.tractor_errand_at()
	var nodes: Array[String] = PathNetwork.route_nodes("rover_start", GameState.TRACTOR_ERRAND_SITE)
	if length < 40.0 or length > 120.0:
		return _end_with("The errand route is %.1f m, not about 40-120 m." % length)
	if route.back().distance_to(site) > GameState.TRACTOR_REACH_M + 1.0:
		return _end_with("The route ends at %s, the site is at %s." % [route.back(), site])
	if nodes.front() != "farm" or nodes.back() != GameState.TRACTOR_ERRAND_SITE:
		return _end_with("The route nodes are %s." % [nodes])
	return _end_with("")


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
	# RUN: reaching the place without running is not enough.
	var site: Vector2 = gs.tractor_errand_at()
	var at_site := Vector3(site.x, 0.0, site.y)
	gs.tractor_note_move(HOST, Vector3(6, 0, 2), at_site, false)
	if gs.tractor_job != GameState.TRACTOR_JOB_RUN:
		return _end_with("Arriving without running must not finish RUN.")
	gs.tractor_note_move(HOST, at_site - Vector3(8, 0, 0), at_site, true)
	if gs.tractor_job != GameState.TRACTOR_JOB_PICK_UP:
		return _end_with("Running to the place must reach PICK UP, at %d." % gs.tractor_job)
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
