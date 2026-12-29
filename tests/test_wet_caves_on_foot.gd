extends "res://tests/coop_net.gd"
## The two wet zones share the trip tractor. Exercise guest requests on the host,
## then the actual scenes, including floor contact and prompts.

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const WATER: String = AquiferDepth.ZONE
const ICE: String = IceDepth.ZONE
const FAR := Vector3(40.0, 0.0, 0.0)
const SceneTest: GDScript = preload("res://tests/test_tunnel_walk_scene.gd")
const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
var farm: GameStateScript
var crew: Node
var commands: Node
var clock: float
var day: int


func _start() -> void:
	clock = GameClock.elapsed_days
	GameClock.elapsed_days = 4.25
	day = GameClock.get_day_index()
	var host: Node = _host()
	commands = host.commands
	farm = commands.state
	farm.set_world_seed(0)
	farm.lab_xp = farm.xp_for_level(40)
	farm.credits = 100000
	farm.crystal_ore = 100
	farm.rover_transforms[farm.ROVER] = Transform3D.IDENTITY
	farm.rover_owners[farm.ROVER] = HOST
	farm.rovers_node = preload("res://scripts/autoload/CoopRovers.gd").new()
	farm.rovers_node.start(host, farm)
	crew = preload("res://scripts/autoload/CoopWalkers.gd").new()
	crew.start(host, farm, farm.rovers_node)
	farm.walkers_node = crew
	commands.walkers = crew
	commands.rovers = farm.rovers_node
	_guest(host)


func _end(problem: String = "") -> String:
	GameClock.elapsed_days = clock
	crew.free()
	farm.rovers_node.free()
	return _finish(problem)


func _park(zone: String, depth: int, at: Vector3) -> void:
	farm.rover_zone = zone
	farm.rover_depth = depth
	for who: String in [HOST, FRIEND]:
		farm.player_places[who] = [zone, depth]
	farm.rover_transforms[farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)


func _stand(at: Vector3, who: String = FRIEND) -> void:
	crew._put_in_zone(who, farm.rover_zone, farm.rover_depth, [at.x, 0.0, at.z, 0.0, 0.0])


func _jobs(zone: String) -> Array:
	var wet: bool = zone == WATER
	var today: Dictionary = AquiferDepth.layout(0, 1, day) if wet else IceDepth.layout(0, 1, day)
	var lift: int = ZoneDepth.LIFT_EVERY
	var jobs: Array = [
		[&"buy_camp_supplies", [], 0, Camp.position(zone)],
		[&"repair_lift", [], lift, ZoneDepth.lift_position(lift)],
		[&"use_lift", [0], lift, ZoneDepth.lift_position(lift)],
		[&"change_depth", [1], 0, AquiferDepth.hatch_position() if wet else IceDepth.hatch_position()],
		[&"change_depth", [0], 1, ZoneDepth.ascent_position()],
	]
	for find: Dictionary in today.finds:
		if wet and (find.room != -1 or AquiferDepth.seal_problem(today, find.id) != ""):
			continue
		for action: StringName in [&"take_find", &"take_find_result"]:
			jobs.append([action, [find.id, day], 1, TunnelRock.at_in(today.grid, find.cell)])
		break
	if wet:
		var valve: Dictionary = today.seals[0]
		jobs.append([&"buy_pump", [], 0, AquiferDepth.crate_position()])
		jobs.append([&"use_pump", ["p0", day], 1, TunnelRock.at_in(today.grid, Vector2i(11, 8))])
		jobs.append([&"shut_valve", [valve.id, day], 1, AquiferDepth.seal_position(valve)])
	else:
		jobs.append([&"buy_heater", [], 0, IceDepth.crate_position()])
		jobs.append([&"open_test_pod", [], 0, IceDepth.pod_position()])
		jobs.append([&"read_cave_probe", [], lift, ZoneDepth.lift_position(lift)])
	return jobs


func _prepare(zone: String, action: StringName, who: String) -> void:
	crew._go_in(who)
	farm.pump_owned = action != &"buy_pump"
	farm.pools_drained = {}
	farm.valves_shut = {}
	farm.finds_taken = {}
	farm.camp_supplies = 0
	farm.test_pod = {}
	farm.cold_since[who] = GameClock.elapsed_days - 0.1
	farm.lifts_repaired = {}
	if action in [&"use_lift", &"read_cave_probe"]:
		farm.lifts_repaired[zone] = [ZoneDepth.LIFT_EVERY]


func _numbers() -> String:
	return var_to_str([farm.credits, farm.crystal_ore, farm.pump_owned, farm.pools_drained,
		farm.valves_shut, farm.finds_taken, farm.camp_supplies, farm.lifts_repaired,
		farm.test_pod, farm.rover_depth, farm.cold_since])


func _done(action: StringName, args: Array, who: String) -> bool:
	match action:
		&"buy_camp_supplies":
			return farm.camp_supplies == 1
		&"repair_lift":
			return farm.is_lift_repaired(farm.rover_zone, ZoneDepth.LIFT_EVERY)
		&"use_lift", &"change_depth":
			crew.prune_zone()
			return farm.rover_depth == args[0] and not crew.is_out(who)
		&"take_find", &"take_find_result":
			return args[0] in ZoneDepth.taken_today(farm.finds_taken, farm.rover_zone, day)
		&"buy_pump":
			return farm.pump_owned
		&"use_pump":
			return args[0] in AquiferDepth.drained_today(farm.pools_drained, day)
		&"shut_valve":
			return args[0] in AquiferDepth.shut_today(farm.valves_shut, day)
		&"buy_heater":
			return farm.cold_of(who) == 0.0
		&"open_test_pod":
			return farm.test_pod_opened_today()
	return false


func _try_job(zone: String, job: Array, who: String, walking: bool) -> String:
	var action: StringName = job[0]
	var at: Vector3 = job[3]
	for near: bool in [false, true]:
		_prepare(zone, action, who)
		# On foot, park at the opposite end of the test from the person.
		var park_near: bool = not near if walking else near
		_park(zone, job[2], at if park_near else at + FAR)
		if walking:
			_stand(at if near else at + FAR, who)
		var before: String = _numbers()
		var result: Variant = commands.execute(who, action, job[1])
		if action == &"read_cave_probe":
			# The survey works anywhere. Only the repaired lift reading requires reach.
			if not result is Dictionary or not result.get("ok", false) or result.get("at_lift") != near:
				return "probe near=%s: %s" % [near, result]
			continue
		var text: String = str(result.get("text", "")) if result is Dictionary else str(result)
		if not near:
			if _numbers() != before or not ("too far" in text or "Walk closer" in text):
				return "from far away: %s" % [result]
			if walking and "rover" in text:
				return "walker told about a rover: %s" % text
		elif not _done(action, job[1], who) or (result is Dictionary and not result.get("ok", false)):
			return "at the spot: %s" % [result]
	return ""


func test_each_job_through_the_host_on_foot_and_aboard() -> String:
	_start()
	for zone: String in [WATER, ICE]:
		farm.camps_open.append(zone)
		var jobs: Array = _jobs(zone)
		if jobs.size() != 10:
			return _end("Missing job in %s" % zone)
		for job: Array in jobs:
			for who: String in [HOST, FRIEND]:
				for walking: bool in [true, false]:
					var why: String = _try_job(zone, job, who, walking)
					if why != "":
						return _end("%s %s %s walking=%s: %s" % [zone, job[0], who, walking, why])
	return _end()


func test_only_an_accepted_walk_out_of_camp_wakes_the_sleeper() -> String:
	_start()
	var beds: Node = preload("res://scripts/autoload/CoopBeds.gd").new()
	var clock: Node = preload("res://scripts/autoload/GameClock.gd").new()
	beds.start(crew.session, clock)
	farm.recall_beds = beds
	_park(WATER, 0, FAR)
	farm.camps_open.append(WATER)
	farm.camp_supplies = 2
	var at: Vector3 = Camp.position(WATER)
	var away: Vector3 = at + Vector3.LEFT * (Camp.REACH_M + 0.5)
	var tag: String = crew.zone_tag(WATER, 0)
	var problem: String = ""
	for who: String in [HOST, FRIEND]:
		_stand(at, who)
		if farm.go_to_bed(who) != "" or not farm.is_camping(who):
			problem = "Could not sleep at the camp."
			break
		var held: int = farm.camp_supplies
		if who == HOST:
			crew.moved(away, 0.0, 4.0)
		else:
			crew._on_walked(who, [away.x, 5.0, away.z, 0.0, 4.0, tag])
			if not farm.is_camping(who):
				problem = "A rejected pose got the guest up."
				break
			crew._on_walked(who, [away.x, 0.0, away.z, 0.0, 4.0, tag])
		if farm.is_camping(who) or not who in beds.still_up():
			problem = "The day must wait for %s after walking away." % who
			break
		_stand(at, who)
		if farm.go_to_bed(who) != "" or farm.camp_supplies != held or not farm.is_camping(who):
			problem = "Walking back to bed must be free."
			break
		farm.get_up(who)
	farm.recall_beds = null
	beds.free()
	clock.free()
	return _end(problem)


func test_ice_entry_carries_the_lost_last_step_and_allows_a_room_action() -> String:
	_start()
	_park(ICE, 0, FAR)
	var hatch: Vector3 = IceCrawl.hub_position()
	var outside: Vector3 = hatch + Vector3.LEFT * (ZoneDepth.REACH_M + 0.5)
	_stand(outside)
	var area: WalkArea = WalkArea.get_area(IceCrawl.ID)
	var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
	crew._on_walked(FRIEND, [outside.x, 0.0, outside.z, 0.0, 0.0, crew.ICE_ENTRY], 1000)
	if crew.is_in_area(FRIEND):
		return _end("A request from too far away entered the maze.")
	var guest: Node = _sessions[1]
	var copy: Node = guest.commands.state
	copy.rover_zone = ICE
	copy.player_places[FRIEND] = [ICE, 0]
	var walkers: Node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	walkers.start(guest, copy, farm.rovers_node)
	walkers.went_out(hatch.x, hatch.z)
	walkers.asking = true
	walkers.ask_ice_entry()
	var entered: bool = _until(func() -> bool: return crew.is_in_area(FRIEND, area.id))
	var now: int = Time.get_ticks_msec()
	crew.tick(now)
	var confirmed: bool = _until(func() -> bool: return walkers.ice_admitted)
	walkers.free()
	if not entered or not confirmed or crew.spot(crew.in_area[FRIEND].pose) != spawn:
		return _end("The hatch step must put the guest at the maze entrance.")
	var heater: Vector3 = area.cell_to_world(area.piece_in("heater").cell)
	crew._on_walked(FRIEND, [heater.x, heater.y, heater.z, 0.0, 0.0, area.id], now + 4000)
	return _end(commands.execute(FRIEND, &"use_walk_piece", [area.id, "heater", ""]))


## Hold the guest's words until the hub has given up waiting for the host.
class HatchSession extends "res://scripts/autoload/CoopSession.gd":
	var sent: Array[Array] = []

	func walk(pose: Array) -> void:
		sent.append(pose)


func test_ice_hatch_timeout_undoes_a_late_admission() -> String:
	var view: RefCounted = SceneTest.new()
	var scene: Node = await view._open(0, ICE)
	var hatch: Vector3 = IceCrawl.hub_position()
	view._walkers().set_physics_process(false)
	CoopWalkers.went_out(hatch.x, hatch.z)
	var guest := HatchSession.new()
	var session: Node = CoopWalkers.session
	var running: bool = CoopWalkers.is_processing()
	CoopWalkers.set_process(false)
	CoopWalkers.session = guest
	FarmCommands.guest = true
	var swaps: Array[String] = []
	var hook: Callable = SceneSwitcher.swap_hook
	SceneSwitcher.swap_hook = func(path: String) -> void: swaps.append(path)
	var start: int = Time.get_ticks_msec()
	await scene._go_crawl()
	var problem: String = ""
	if Time.get_ticks_msec() - start < CoopWalkers.SILENT_MS or CoopWalkers.asking or not swaps.is_empty():
		problem = "The guest must wait for admission, then stay in the hub with the key free."
	elif not view._said("CRAWLSPACE: Step up to the hatch and try again."):
		problem = "The hatch timeout gave no reason."
	var sent: Array[Array] = guest.sent.duplicate()
	# The host acknowledges the exit. Close the hub during the next attempt.
	var who: String = GameState.local_player_id
	CoopWalkers._on_told({who: CoopWalkers.pose_of(who) + [CoopWalkers.zone_tag(ICE, 0)]})
	scene._go_crawl()
	var waiting: bool = CoopWalkers.asking
	scene.free()
	if problem == "" and (not waiting or CoopWalkers.asking):
		problem = "Closing the hub mid-request must release the hatch key."
	SceneSwitcher.swap_hook = hook
	CoopWalkers.session = session
	CoopWalkers.set_process(running)
	guest.free()
	view._finish("")
	if problem != "":
		return problem
	var requests: Array = sent.filter(func(pose: Array) -> bool: return pose.back() == CoopWalkers.ICE_ENTRY)
	if requests.size() < 2 or sent.back().back() != CoopWalkers.SIDE_LEFT_TAG + IceCrawl.ID:
		return "The guest must retry the hatch and cancel entry on timeout."
	_start()
	_park(ICE, 0, FAR)
	_stand(hatch)
	crew._on_walked(FRIEND, requests.back())
	if not crew.is_in_area(FRIEND, IceCrawl.ID):
		return _end("The late hatch request did not admit the guest.")
	crew._on_walked(FRIEND, sent.back())
	return _end("" if crew.is_in_zone(FRIEND, ICE) else "The timeout left the guest in the maze.")


func test_guest_crawl_poses_and_return() -> String:
	_start()
	for zone: String in [WATER, ICE]:
		var area: WalkArea = WalkArea.get_area(AquiferCrawl.ID if zone == WATER else IceCrawl.ID)
		var hatch: Vector3 = AquiferCrawl.hub_position() if zone == WATER else IceCrawl.hub_position()
		var spawn: Vector3 = area.cell_to_world(area.spawn_cell)
		_park(zone, 0, hatch)
		_stand(hatch + FAR)
		if crew._may_enter_area(FRIEND, area, spawn):
			return _end("The tractor entered for a far walker")
		for walking: bool in [true, false]:
			_park(zone, 0, hatch + FAR if walking else hatch)
			if walking:
				_stand(hatch)
			else:
				crew._go_in(FRIEND)
			crew._on_walked(FRIEND, [spawn.x, spawn.y, spawn.z, 0.0, 0.0, area.id])
			if not crew.is_in_area(FRIEND, area.id):
				return _end("Could not enter %s" % area.id)
			crew._on_walked(FRIEND, [spawn.x, spawn.y, spawn.z, 0.0, 0.0, ""])
			if crew.is_in_area(FRIEND) or crew.beside_rover(FRIEND) != walking:
				return _end("Wrong ride back from %s" % area.id)
			if walking and crew.spot(crew.pose_of(FRIEND)) != hatch:
				return _end("Climbed out away from the hatch")
	return _end()


func test_a_friend_cannot_leave_a_walker_behind() -> String:
	_start()
	for zone: String in [WATER, ICE]:
		for how: String in ["level", "lift", "drive out", "rescue", "day", "drop"]:
			var hatch: Vector3 = AquiferDepth.hatch_position() if zone == WATER else IceDepth.hatch_position()
			_park(zone, 0, GameState.TUNNEL_EXIT if how == "drive out" else hatch)
			farm.rover_lent = true
			if how == "lift":
				_park(zone, ZoneDepth.LIFT_EVERY, hatch)
				farm.lifts_repaired[zone] = [ZoneDepth.LIFT_EVERY]
			_stand(ZoneDepth.lift_position(ZoneDepth.LIFT_EVERY) if how == "lift" else hatch)
			var reply: Variant = ""
			match how:
				"level":
					reply = commands.execute(HOST, &"change_depth", [1])
				"lift":
					reply = commands.execute(HOST, &"use_lift", [0])
				"drive out":
					var action: StringName = &"move_rover_aquifer" if zone == WATER else &"move_rover_ice"
					reply = commands.execute(HOST, action, [false])
				"rescue":
					farm.rescue_from_tunnels(FRIEND)
				"day":
					GameClock.elapsed_days += 1.0
				"drop":
					crew._on_player_left(FRIEND)
			if how == "day":
				crew.tick(Time.get_ticks_msec())  # the game's own frame, not a direct prune
			else:
				crew.prune_zone()
			if crew.is_out(FRIEND) or reply != "":
				return _end("%s after %s: %s" % [zone, how, reply])
	return _end()


func test_host_floor_and_drain_with_two_walkers() -> String:
	_start()
	for zone: String in [WATER, ICE]:
		for depth: int in [0, 1]:
			var at: Vector3 = ZoneDepth.start_transform().origin
			at.y = 0.0
			_park(zone, depth, at)
			if crew.get_out(FRIEND, at.x, at.z) != "":
				return _end("Could not get out in %s at %d" % [zone, depth])
			var tag: String = CoopWalkers.zone_tag(zone, depth)
			crew._on_walked(FRIEND, [at.x + 0.5, 0.0, at.z, 0.0, 4.0, tag])
			if crew.spot(crew.pose_of(FRIEND)) != at + Vector3.RIGHT * 0.5:
				return _end("A clear step was refused")
			if crew._zone_step_clear(at, FAR) or crew.get_in(FRIEND) != "":
				return _end("A wall let a walker through or boarding failed")
	var today: Dictionary = AquiferDepth.layout(0, 1, day)
	var bank: Vector3 = TunnelRock.at_in(today.grid, Vector2i(11, 8))
	var wet: Vector3 = TunnelRock.at_in(today.grid, Vector2i(11, 7))
	_park(WATER, 1, bank + Vector3.BACK * 9.0)
	_stand(bank)
	_stand(bank + Vector3.RIGHT, HOST)
	var before: Dictionary = crew.in_zone.duplicate(true)
	if crew._zone_floor(wet, Walker.RADIUS_M) or crew._zone_step_clear(bank, wet):
		return _end("Deep water is not floor")
	farm.pump_owned = true
	if commands.execute(FRIEND, &"use_pump", ["p0", day]) != "":
		return _end("The guest could not drain p0 from its bank")
	crew.prune_zone()
	if crew.in_zone != before or not crew._zone_step_clear(bank, wet):
		return _end("A drain moved someone or the host still sees water")
	return _end()


## Makes `view`'s scene the running one, so SceneSwitcher can swap it. Hand the answer to _let_go.
func _take_over(view: RefCounted) -> Array:
	var held: Array = [view._tree().current_scene, SaveGame.farm_open]
	SaveGame.farm_open = false
	view._tree().current_scene = view._scene
	return held


func _let_go(view: RefCounted, held: Array, problem: String) -> String:
	var tree: SceneTree = view._tree()
	var deadline: int = Time.get_ticks_msec() + 60000
	while SceneSwitcher.is_busy() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	if SceneSwitcher.is_busy():
		# Putting the old scene back now would land in the middle of the swap, and going on would hand
		# the next test a half-swapped tree. A swap this stuck ends the whole run.
		printerr("SceneSwitcher was still swapping after 60 s; stopping the run")
		tree.quit(1)
		await tree.process_frame
		return "%sSceneSwitcher was still swapping after 60 s" % ["" if problem == "" else problem + "; "]
	if tree.current_scene != null and tree.current_scene != held[0]:
		view._scene = tree.current_scene
	tree.current_scene = held[0]
	SaveGame.farm_open = held[1]
	return view._finish(problem)


## The floor SceneSwitcher built in place of scene `old_id`, or null.
func _rebuilt(view: RefCounted, old_id: int) -> Node:
	var tree: SceneTree = view._tree()
	var deadline: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		var now: Node = tree.current_scene
		if now != null and now.get_instance_id() != old_id and not SceneSwitcher.is_busy():
			view._scene = now
			await tree.physics_frame
			await tree.physics_frame
			return now
	return null


func test_same_floor_teardown_keeps_only_the_drain_walk() -> String:
	var view: RefCounted = SceneTest.new()
	var scene: Node = await view._open(1, WATER)
	var held: Array = _take_over(view)
	view._key(KEY_F)
	await view._settle()
	var who: String = GameState.local_player_id
	if view._walkers()._own == null:
		return await _let_go(view, held, "No walker before the drain")
	var bank: Vector3 = TunnelRock.at_in(ZoneDepth.local_layout.grid, Vector2i(11, 8))
	view._walkers()._own.global_position = bank
	CoopWalkers.moved(bank, 0.0, 0.0)
	GameState.pump_owned = true
	scene._process(0.0)
	var old_id: int = scene.get_instance_id()
	view._key(KEY_E)  # the pump, through FarmCommands
	scene = await _rebuilt(view, old_id)
	if scene == null or AquiferDepth.drained_today(GameState.pools_drained, GameClock.get_day_index()).is_empty():
		return await _let_go(view, held, "The drain did not rebuild the floor")
	var walkers: TunnelWalkers = view._walkers()
	if walkers._own == null or walkers._own.global_position.distance_to(bank) > 0.05 or not CoopWalkers.is_out(who):
		return await _let_go(view, held, "The walker moved on the rebuilt floor")
	# A swap that never happens: the flags the drain set are put back.
	walkers.keep_on_floor = true
	scene._moving = true
	ZoneDepth.arrive_pending = true
	scene._drain_swap_failed()
	if walkers.keep_on_floor or scene._moving or ZoneDepth.arrive_pending:
		return await _let_go(view, held, "A failed swap left the drain's flags up")
	view._tree().current_scene = held[0]
	scene.free()
	return await _let_go(view, held, "Walker survived a normal exit" if CoopWalkers.is_out(who) else "")


func test_ice_grips_cold_and_suit_lamp() -> String:
	_start()
	var slick: Array[Vector2i] = IceSlick.slick_cells(0, 1, day)
	if slick.is_empty():
		return _end("No slick cell to try")
	var cell: Vector2i = slick[0]
	var ice: Dictionary = IceDepth.layout(0, 1, day)
	var here: Vector3 = TunnelRock.at_in(ice.grid, cell)
	_park(ICE, 1, here + FAR)
	_stand(here)
	farm.cold_since[FRIEND] = GameClock.elapsed_days
	GameClock.elapsed_days += 1.0 / 24.0
	if not is_equal_approx(farm.cold_of(FRIEND), IceDepth.COLD_PER_HOUR):
		return _end("Cold did not count on foot")
	if farm.ice_rolled(FRIEND, cell + Vector2i.LEFT, cell):
		return _end("Boots skidded")
	var lights: bool = farm.rover_lights
	if commands.execute(FRIEND, &"set_rover_lights", [true]) != "" or not crew.suit_lamps.get(FRIEND, false) or lights != farm.rover_lights:
		return _end("Only the guest's lamp should light")
	return _end()


func test_hub_and_depth_walk_camera_and_gate() -> String:
	var view: RefCounted = SceneTest.new()
	for zone: String in [WATER, ICE]:
		for depth: int in [0, 1]:
			var scene: Node = await view._open(depth, zone)
			if depth == 0:
				view._rover().global_transform = GameState.TUNNEL_START
				GameState.rover_transforms[GameState.TUNNEL_ROVER] = GameState.TUNNEL_START
			if not &"get_out_in" in scene._menu_actions():
				return view._finish("No menu row")
			view._key(KEY_F)
			await view._settle()
			var walkers: TunnelWalkers = view._walkers()
			if walkers == null or walkers._own == null or walkers.camera.target != walkers._own:
				return view._finish("F or camera failed in %s at %d" % [zone, depth])
			scene._process(0.0)
			if depth == 0 and scene.verb_target().get("action") != &"get_out_in":
				return view._finish("Boarding prompt hidden at the start: %s" % [scene.verb_target()])
			view._key(KEY_F)
			await view._settle()
			if CoopWalkers.is_out(GameState.local_player_id):
				return view._finish("F did not board")
			if depth == 0:
				view._key(KEY_F)
				await view._settle()
				var crate: Vector3 = AquiferDepth.crate_position() if zone == WATER else IceDepth.crate_position()
				CoopWalkers.moved(crate, 0.0, 0.0)
				scene._process(0.0)
				if scene._hub_near.get("kind") != "crate" or scene.verb_target().get("at") != crate or scene.verb_target().get("action") != &"interact":
					return view._finish("The crate prompt did not follow the walker")
				CoopWalkers.moved(GameState.TUNNEL_EXIT, 0.0, 0.0)
				view._hud()._log_lines.clear()
				scene._process(0.0)
				scene._process(0.0)
				var gate: String = "SINKHOLE" if zone == WATER else "ICE RAMP"
				var count: int = 0
				for line: String in view._hud()._log_lines:
					if gate in line and "get back in" in line:
						count += 1
				if count != 1 or not scene.verb_target().is_empty():
					return view._finish("Expected one warning and no verb at %s" % gate)
			elif zone == ICE:
				view._key(KEY_F)
				await view._settle()
				var find: Dictionary = ZoneDepth.local_layout.finds[0]
				var node: Node3D = scene._depth_props.find_node(find.id)
				CoopWalkers.moved(node.global_position, 0.0, 0.0)
				scene._hide_far_finds()
				if not node.visible:
					return view._finish("White-out hid the walker's nearby find")
				CoopWalkers.moved(node.global_position + FAR, 0.0, 0.0)
				scene._hide_far_finds()
				if node.visible:
					return view._finish("White-out left a distant find visible")
			else:
				view._key(KEY_F)
				await view._settle()
				GameState.pump_owned = true
				CoopWalkers.moved(TunnelRock.at_in(ZoneDepth.local_layout.grid, Vector2i(11, 8)), 0.0, 0.0)
				scene._process(0.0)
				if scene._hub_near.get("kind") != "pool" or scene.verb_target().get("action") != &"interact":
					return view._finish("No pump verb on foot: %s %s" % [scene._hub_near, scene.verb_target()])
			view._finish("")
	return ""


## The deep pool has to make a real slide contact. A last-good-position recovery
## would leave a gap, or allow a step through the edge before snapping back.
func test_walk_into_the_water_edge_and_away() -> String:
	var view: RefCounted = SceneTest.new()
	for depth: int in [0, 1]:
		await view._open(depth, WATER)
		view._key(KEY_F)
		await view._settle()
		var walkers: TunnelWalkers = view._walkers()
		var walker: TunnelWalker = walkers._own as TunnelWalker
		if walker == null:
			return view._finish("No walker for water contact")
		walkers.set_physics_process(false)
		walker.set_physics_process(false)
		var bank := Vector2i(11, 11 if depth == 0 else 8)
		var start: Vector3 = TunnelRock.at_in(walker.grid, bank)
		walker.global_position = start
		var contact: bool = false
		for step: int in 40:
			var was: float = walker.global_position.z
			walker.walk(Vector3.FORWARD, 1.0 / 60.0)
			if walker.global_position.z > was + 0.001:
				return view._finish("Snapped back at the deep edge")
			for hit: int in walker.get_slide_collision_count():
				if walker.get_slide_collision(hit).get_normal().z > 0.9:
					contact = true
		var stopped: float = walker.global_position.z
		if not contact or absf(stopped - (start.z - TunnelRock.CELL_M * 0.5 + Walker.RADIUS_M)) > 0.03:
			return view._finish("No solid water edge at depth %d" % depth)
		walker.walk(Vector3.BACK, 1.0 / 60.0)
		if walker.global_position.z <= stopped:
			return view._finish("Stuck at the edge")
		view._finish("")
	return ""


## The first generated shallow pool with a floor cell, on the open depths of a few worlds and days.
func _find_shallow() -> Dictionary:
	var was: float = GameClock.elapsed_days
	var found: Dictionary = {}
	for world: int in 20:
		for days: int in 5:
			GameClock.elapsed_days = float(days)
			for depth: int in [1, 2]:
				var layout: Dictionary = AquiferDepth.layout(world, depth, GameClock.get_day_index())
				for pool: Dictionary in layout.pools:
					var rect: Rect2i = pool.rect
					for x: int in range(rect.position.x, rect.end.x):
						for y: int in range(rect.position.y, rect.end.y):
							if found.is_empty() and AquiferDepth.is_shallow(pool) and layout.grid[y][x] == ".":
								found = { "world": world, "days": float(days), "depth": depth, "id": str(pool.id), "cell": Vector2i(x, y) }
	GameClock.elapsed_days = was
	return found


## One step east or west from `at`: the speed the walker set out at.
func _pace(walker: TunnelWalker, at: Vector3) -> float:
	walker.set_physics_process(false)
	var fastest: float = 0.0
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		walker.global_position = at
		walker.walk(way, 1.0 / 60.0)
		fastest = maxf(fastest, absf(walker.velocity.x))
	walker.global_position = at
	return fastest


func test_shallow_pool_slows_a_walker_until_drained() -> String:
	var spot: Dictionary = _find_shallow()
	if spot.is_empty():
		return "Could not find a shallow pool"
	var view: RefCounted = SceneTest.new()
	var scene: Node = await view._open(spot.depth, WATER, spot.world, spot.days)
	var held: Array = _take_over(view)
	view._key(KEY_F)
	await view._settle()
	var walker: TunnelWalker = view._walkers()._own as TunnelWalker
	if walker == null:
		return await _let_go(view, held, "No walker for wading")
	var here: Vector3 = TunnelRock.at_in(walker.grid, spot.cell)
	view._walkers().set_physics_process(false)
	var wet: float = _pace(walker, here)
	CoopWalkers.moved(here, 0.0, 0.0)
	GameState.pump_owned = true
	var old_id: int = scene.get_instance_id()
	var reply: Variant = FarmCommands.execute(GameState.local_player_id, &"use_pump", [spot.id, GameClock.get_day_index()])
	if reply != "":
		return await _let_go(view, held, "Could not drain %s: %s" % [spot, reply])
	if await _rebuilt(view, old_id) == null:
		return await _let_go(view, held, "The drain did not rebuild the floor")
	walker = view._walkers()._own as TunnelWalker
	if walker == null or walker.global_position.distance_to(here) > 0.05:
		return await _let_go(view, held, "The walker left the drained pool")
	var dry: float = _pace(walker, here)
	if wet <= 0.0 or not is_equal_approx(wet, dry * TunnelWalker.WADE_FACTOR) or not is_equal_approx(TunnelWalker.WADE_FACTOR, 0.6):
		return await _let_go(view, held, "Wading and dry speeds at %s: %s, %s" % [spot, wet, dry])
	return await _let_go(view, held, "")


func test_walker_cannot_leave_without_the_tractor() -> String:
	_start()
	for zone: String in [WATER, ICE, MineDepth.ZONE]:
		for lent: bool in [false, true]:
			_park(zone, 0, GameState.TUNNEL_EXIT)
			farm.rover_lent = lent
			_stand(GameState.TUNNEL_EXIT)
			var reply: Variant = commands.execute(FRIEND, &"leave_zone", [])
			if reply != CoopWalkers.REFUSAL or farm.place_of(FRIEND) != zone or not crew.is_out(FRIEND):
				return _end("Walker left %s lent=%s: %s" % [zone, lent, reply])
		# The one aboard may go; the walker stays where they are.
		farm.rover_lent = false
		if commands.execute(HOST, &"leave_zone", []) != "" or not crew.is_out(FRIEND):
			return _end("Aboard player or walker wrong in %s" % zone)
		crew._go_in(FRIEND)
		if commands.execute(FRIEND, &"leave_zone", []) != "":
			return _end("Could not leave %s aboard" % zone)
	# The Lava Tubes keep their own exit: a walker may leave a console trip.
	_park(ZoneDepth.ZONE, 0, GameState.TUNNEL_EXIT)
	farm.rover_lent = false
	_stand(GameState.TUNNEL_EXIT)
	if commands.execute(FRIEND, &"leave_zone", []) != "":
		return _end("Lava Tubes walker could not leave")
	return _end()


func test_pod_needs_the_tractor_in_the_hub() -> String:
	_start()
	_park(ICE, 1, IceDepth.pod_position())
	farm.player_places[FRIEND] = [ICE, 0]
	farm.test_pod = {}
	var reply: String = farm.open_test_pod(FRIEND)
	if reply != "The test pod is in the hub." or not farm.test_pod.is_empty():
		return _end("Pod opened with the tractor below: %s" % reply)
	return _end()


func test_pump_calls_without_an_id_mean_this_player() -> String:
	_start()
	farm.pump_owned = false
	_park(WATER, 0, AquiferDepth.crate_position())
	var why: String = farm.buy_pump()
	if why != "":
		return _end("buy_pump: " + why)
	var today: Dictionary = AquiferDepth.layout(0, 1, day)
	_park(WATER, 1, TunnelRock.at_in(today.grid, Vector2i(11, 8)))
	why = farm.use_pump("p0", day)
	return _end("" if why == "" else "use_pump: " + why)


func test_walkers_get_no_extra_reach_at_pools_and_valves() -> String:
	_start()
	var today: Dictionary = AquiferDepth.layout(0, 1, day)
	var box: Rect2 = AquiferDepth.pool_metres(today.pools[0])
	var valve: Dictionary = today.seals[0]
	var jobs: Array = [
		[&"use_pump", "p0", Vector3(box.get_center().x, 0.0, box.end.y), Vector3.BACK, AquiferDepth.PUMP_REACH_M],
		[&"shut_valve", valve.id, AquiferDepth.seal_position(valve), Vector3.RIGHT, AquiferDepth.VALVE_REACH_M],
	]
	for job: Array in jobs:
		for walking: bool in [true, false]:
			farm.pump_owned = true
			farm.pools_drained = {}
			farm.valves_shut = {}
			var at: Vector3 = job[2] + job[3] * (job[4] + 0.5)
			crew._go_in(FRIEND)
			_park(WATER, 1, at)
			if walking:
				_stand(at)
			var reply: String = commands.execute(FRIEND, job[0], [job[1], day])
			if (reply == "") == walking:
				return _end("%s walking=%s past reach: %s" % [job[0], walking, reply])
			if walking:
				_stand(job[2] + job[3] * (job[4] - 0.01))
				reply = commands.execute(FRIEND, job[0], [job[1], day])
				if reply != "":
					return _end("%s walker inside reach: %s" % [job[0], reply])
	return _end()


func test_late_guest_sees_a_walker_and_acts_on_foot() -> String:
	for zone: String in [WATER, ICE]:
		_start()
		var today: Dictionary = AquiferDepth.layout(0, 1, day) if zone == WATER else IceDepth.layout(0, 1, day)
		# The tractor by one find, and the guest's find out of its reach with a way on foot.
		_park(zone, 1, ZoneDepth.start_transform().origin)
		var find: Dictionary = {}
		var bank := Vector3.ZERO
		var route: Array[Vector3] = []
		for from: Dictionary in today.finds:
			var start: Vector3 = TunnelRock.at_in(today.grid, from.cell)
			for each: Dictionary in today.finds:
				var there: Vector3 = TunnelRock.at_in(today.grid, each.cell)
				if farm.within_reach(start, there) or (zone == WATER and AquiferDepth.seal_problem(today, each.id) != ""):
					continue
				var way: Array[Vector3] = _way(today.grid, from.cell, each.cell)
				if not way.is_empty() and (route.is_empty() or way.size() < route.size()):
					route = way
					find = each
					bank = start
		if route.is_empty():
			return _end("%s: no find beyond the tractor has a way to it" % zone)
		_park(zone, 1, bank)
		_stand(bank, HOST)
		var guest: Node = _guest(_sessions[0])
		var state: GameStateScript = guest.commands.state
		var id: String = state.local_player_id
		var guest_rovers: Node = preload("res://scripts/autoload/CoopRovers.gd").new()
		guest_rovers.start(guest, state)
		var seen: Node = WalkersScript.new()
		# A guest knows its own place from the scene on its screen.
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		var shown: Node = tree.current_scene
		var depth_was: int = ZoneDepth.local_depth
		var screen := Node.new()
		screen.scene_file_path = ZoneData.hub_scene(StringName(zone))
		ZoneDepth.local_depth = 1
		tree.root.add_child(screen)
		tree.root.add_child(seen)  # its _ready starts it on the game's own autoloads
		seen.start(guest, state, guest_rovers)  # so the guest's ends go in after
		tree.current_scene = screen
		# The farm reaches the guest as in a game, through CoopSync.
		var host_sync: Node = SyncScript.new()
		host_sync.start(_sessions[0], farm)
		var guest_sync: Node = SyncScript.new()
		guest_sync.start(guest, state)
		host_sync.send_farm(id)
		var deadline: int = Time.get_ticks_msec() + 3000
		while not guest_sync.has_farm() and Time.get_ticks_msec() < deadline:
			_sessions[0].poll()
			# Only a guest takes the host's farm.
			FarmCommands.guest = true
			guest.poll()
			FarmCommands.guest = false
			OS.delay_msec(1)
		# Both ends run in this one program, so later farms would reach a "host".
		host_sync.free()
		guest_sync.free()
		var why: String = ""
		# The host checks a report against the running game's player list.
		var on_farm: Array = CoopSession.players.duplicate()
		CoopSession.players.assign([HOST, id])
		var moved: Array = _request(guest, &"report_place", [zone, 1])
		_until(func() -> bool: return not moved.is_empty())
		var told: Callable = func(who: String) -> bool:
			return _until(func() -> bool:
				crew._sent_at = -CoopWalkers.STILL_MS  # send at this tick
				crew.tick(Time.get_ticks_msec())
				return seen.zone_poses(zone, 1).has(who))
		if state.rover_zone != zone or state.rover_depth != 1:
			why = "The farm never reached the late guest"
		elif moved != [""]:
			why = "Late guest could not report its place: %s" % [moved]
		elif not told.call(HOST):
			why = "The late guest never saw the host on foot"
		else:
			why = crew.get_out(id, bank.x, bank.z)
		if why == "":
			var early: Array = _request(guest, &"take_find", [find.id, day])
			_until(func() -> bool: return not early.is_empty())
			if early != ["Walk closer to the find."] or find.id in ZoneDepth.taken_today(farm.finds_taken, zone, day):
				why = "The far find was not refused from beside the tractor: %s" % [early]
			else:
				why = _walk_over_link(guest, id, route)
		if why == "":
			var answer: Array = _request(guest, &"take_find", [find.id, day])
			_until(func() -> bool: return not answer.is_empty())
			if answer.is_empty() or not find.id in ZoneDepth.taken_today(farm.finds_taken, zone, day):
				why = "Late guest could not take the find on foot: %s" % [answer]
			elif not told.call(id):
				why = "The guest's own walker was not told back"
		CoopSession.players.assign(on_farm)
		tree.current_scene = shown
		ZoneDepth.local_depth = depth_was
		screen.free()
		seen.free()
		guest_rovers.free()
		why = _end("" if why == "" else "%s: %s" % [zone, why])
		if why != "":
			return why
	return ""


## The floor cells' middles from `start` to `goal` by steps the host allows, or [].
func _way(grid: PackedStringArray, start: Vector2i, goal: Vector2i) -> Array[Vector3]:
	var back: Dictionary = {start: start}
	var queue: Array[Vector2i] = [start]
	var was: Array = [farm.rover_zone, farm.rover_depth]
	while not queue.is_empty() and not back.has(goal):
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if back.has(next) or next.y < 0 or next.y >= grid.size() or next.x < 0 or next.x >= grid[next.y].length():
				continue
			var to: Vector3 = TunnelRock.at_in(grid, next)
			if crew._zone_floor(to, Walker.RADIUS_M) and crew._zone_step_clear(TunnelRock.at_in(grid, cell), to):
				back[next] = cell
				queue.append(next)
	var way: Array[Vector3] = []
	var at: Vector2i = goal
	while back.has(at) and at != start:
		way.push_front(TunnelRock.at_in(grid, at))
		at = back[at]
	return way


## The guest says each step of `route` over the link, no faster than a walk, and
## the host takes it. "" or where it stopped.
func _walk_over_link(guest: Node, id: String, route: Array[Vector3]) -> String:
	var tag: String = CoopWalkers.zone_tag(farm.rover_zone, farm.rover_depth)
	for to: Vector3 in route:
		OS.delay_msec(ceili(crew.spot(crew.pose_of(id)).distance_to(to) * 1000.0 / 8.0))
		# A step may be lost on the way, so it is said until the host has it.
		var there: bool = _until(func() -> bool:
			guest.walk([to.x, 0.0, to.z, 0.0, 4.0, tag])
			return crew.spot(crew.pose_of(id)).is_equal_approx(to))
		if not there:
			return "The host did not take the guest's walk to %s" % to
	return ""


## A guest's pose from `from` to `to`: true if the host took it.
func _walked(from: Vector3, to: Vector3) -> bool:
	_stand(from)
	crew._reach.erase(FRIEND)
	var tag: String = CoopWalkers.zone_tag(farm.rover_zone, farm.rover_depth)
	crew._on_walked(FRIEND, [to.x, 0.0, to.z, 0.0, 4.0, tag])
	return crew.spot(crew.pose_of(FRIEND)).is_equal_approx(to)


func test_host_refuses_deep_water_and_takes_shallow() -> String:
	_start()
	var hub: PackedStringArray = AquiferDepth.hub_grid()
	_park(WATER, 0, AquiferDepth.crate_position())
	if _walked(TunnelRock.at_in(hub, Vector2i(11, 11)), TunnelRock.at_in(hub, Vector2i(11, 10))):
		return _end("The hub pool took a walker")
	var basin_tried: bool = false
	var shallow_tried: bool = false
	for depth: int in range(1, AquiferDepth.MAX_DEPTH + 1):
		var today: Dictionary = AquiferDepth.layout(0, depth, day)
		_park(WATER, depth, ZoneDepth.start_transform().origin)
		var waters: Array = []
		if not basin_tried:
			for basin: Rect2i in today.get("basins", []):
				waters.append([basin, false])
		for pool: Dictionary in today.pools:
			if AquiferDepth.is_shallow(pool) and not shallow_tried:
				waters.append([pool.rect, true])
		for water: Array in waters:
			var rect: Rect2i = water[0]
			var floor_ok: bool = water[1]
			if (floor_ok and shallow_tried) or (not floor_ok and basin_tried):
				continue
			for x: int in range(rect.position.x, rect.end.x):
				var cell := Vector2i(x, rect.position.y)
				var bank: Vector2i = cell + Vector2i.UP
				if (floor_ok and shallow_tried) or (not floor_ok and basin_tried) or today.grid[bank.y][bank.x] != ".":
					continue
				if _walked(TunnelRock.at_in(today.grid, bank), TunnelRock.at_in(today.grid, cell)) != floor_ok:
					return _end("Depth %d water %s: shallow=%s" % [depth, cell, floor_ok])
				if floor_ok:
					shallow_tried = true
				else:
					basin_tried = true
	return _end("" if basin_tried and shallow_tried else "No basin (%s) or shallow pool (%s) to try" % [basin_tried, shallow_tried])


func test_hatch_is_remembered_only_beside_a_tractor() -> String:
	_start()
	var hatch: Vector3 = LavaCrawl.hub_position()
	_park(ZoneDepth.ZONE, 0, hatch)
	_stand(hatch)
	farm.trip_on_foot = false
	crew.enter_area(FRIEND, LavaCrawl.ID)
	if crew.is_out(FRIEND) or not crew.is_in_area(FRIEND, LavaCrawl.ID):
		return _end("The walker did not climb in")
	crew.leave_area(FRIEND)
	if not crew.is_out(FRIEND) or not crew.spot(crew.pose_of(FRIEND)).is_equal_approx(hatch):
		return _end("A tractor trip did not climb out on foot at the hatch")
	farm.trip_on_foot = true
	crew.enter_area(FRIEND, LavaCrawl.ID)
	var kept: bool = crew._by_hatch.has(FRIEND)
	crew.leave_area(FRIEND)
	var out: bool = crew.is_out(FRIEND)
	farm.trip_on_foot = false
	if kept or not out:
		return _end("A walk trip: kept=%s, out after=%s" % [kept, out])
	return _end()


func test_a_save_with_the_rover_in_a_wet_cave_still_loads() -> String:
	var original: Dictionary = SaveGame.snapshot()
	var problem: String = ""
	for zone: String in [WATER, ICE]:
		GameState.new_farm()
		GameState.rover_zone = zone
		GameState.rover_lent = true
		GameState.rover_lent_from = GameState.ROVER
		var book: Dictionary = SaveGame.snapshot()
		book.scene = SceneSwitcher.scene_for_zone(zone)
		book.farm.erase("trip_on_foot")
		book.farm.erase("_ore_at_entry")
		GameState.new_farm()
		var reason: String = SaveGame.restore(book)
		if reason != "" or SaveGame.open_scene != SceneSwitcher.scene_for_zone(zone) or GameState.rover_zone != zone or GameState.trip_on_foot or CoopWalkers.is_out(GameState.local_player_id):
			problem = "%s: %s, scene %s, rover %s" % [zone, reason, SaveGame.open_scene, GameState.rover_zone]
			break
	SaveGame.restore(original)
	return problem


func test_pod_valve_and_crawl_hatch_prompts_on_foot() -> String:
	var view: RefCounted = SceneTest.new()
	for case: Array in [[ICE, 0, "Open the pod"], [WATER, 1, "Shut the valve"], [WATER, 0, "Climb into the crawlspace"], [ICE, 0, "Climb into the crawlspace"]]:
		var zone: String = case[0]
		var scene: Node = await view._open(case[1], zone)
		view._key(KEY_F)
		await view._settle()
		if view._walkers()._own == null:
			return view._finish("No walker in %s" % zone)
		var at: Vector3 = IceDepth.pod_position()
		if case[2] == "Shut the valve":
			at = AquiferDepth.seal_position(ZoneDepth.local_layout.seals[0])
		elif case[2] == "Climb into the crawlspace":
			at = AquiferCrawl.hub_position() if zone == WATER else IceCrawl.hub_position()
		CoopWalkers.moved(at, 0.0, 0.0)
		scene._process(0.0)
		var verb: Dictionary = scene.verb_target()
		if verb.get("verb") != case[2] or verb.get("action") != &"interact" or verb.get("at") != at:
			return view._finish("%s prompt on foot in %s: %s %s" % [case[2], zone, scene._hub_near, verb])
		view._finish("")
	return ""
