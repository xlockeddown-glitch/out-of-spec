extends "res://tests/coop_net.gd"

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const ZONE: String = ZoneDepth.ZONE
var farm: GameStateScript
var crew: Node
var commands: Node
var previous: float


func _start(network: bool = false) -> void:
	previous = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var session: Node = _host() if network else _session()
	commands = session.commands
	farm = commands.state
	farm.set_world_seed(0)
	farm.credits = 100000
	farm.crystal_ore = 50
	farm.tractor_job = GameState.TRACTOR_JOB_DONE
	farm.rover_transforms[farm.ROVER] = Transform3D(Basis.IDENTITY, farm.TUNNEL_PAD)
	farm.rovers_node = preload("res://scripts/autoload/CoopRovers.gd").new()
	farm.rovers_node.start(session, farm)
	crew = preload("res://scripts/autoload/CoopWalkers.gd").new()
	crew.start(session, farm, farm.rovers_node)
	farm.walkers_node = crew
	commands.walkers = crew


func _end(problem: String = "") -> String:
	GameClock.elapsed_days = previous
	crew.free()
	farm.rovers_node.free()
	return _finish(problem)


func _stand(at: Vector3, who: String = HOST, speed: float = 0.0) -> void:
	crew._put_in_zone(who, ZONE, farm.rover_depth, [at.x, 0.0, at.z, 0.0, speed])


func test_park_borrow_join_and_leave() -> String:
	_start()
	var parked: Transform3D = farm.parked_rover_transform(farm.ROVER)
	if commands.execute(HOST, &"walk_tubes", []) != "" or not farm.trip_on_foot or farm.rover_lent:
		return _end("Aboard starts a walk")
	if farm.parked_rover_transform(farm.ROVER) != parked or crew.get_in(HOST) == "" or farm.can_drive_rover(HOST, farm.TUNNEL_ROVER):
		return _end("The tractor stays put and the anchor cannot be driven")
	crew.stand(FRIEND, parked.origin + Vector3.LEFT)
	if commands.execute(FRIEND, &"borrow_tractor", [farm.ROVER]) != "" or not farm.can_drive_rover(FRIEND, farm.ROVER):
		return _end("A friend can drive it")
	if crew.get_out(FRIEND, parked.origin.x + 2.0, parked.origin.z) != "" or commands.execute(FRIEND, &"walk_tubes", []) != "":
		return _end("A friend can walk in")
	for who: String in [FRIEND, HOST]:
		_stand(farm.TUNNEL_EXIT + Vector3.RIGHT * 4.1, who)
		if farm.leave_zone(who) == "":
			return _end("Too far from exit")
		_stand(farm.TUNNEL_EXIT + Vector3.RIGHT * 4.0, who)
		if commands.execute(who, &"leave_zone", []) != "" or not crew.is_out_on_farm(who) or farm.trip_on_foot != (who == FRIEND):
			return _end("Only the last walker ends the trip")
	return _end("" if farm.credits == 100000 else "No tow")


func test_walk_recall_charges_only_new_ore() -> String:
	_start()
	crew.stand(HOST, farm.TUNNEL_PAD)
	if commands.execute(HOST, &"walk_tubes", []) != "":
		return _end("Walk in")
	farm.crystal_ore += 12
	if farm.rescue_from_tunnels(HOST) != TunnelRecall.cost(100000, 12):
		return _end("Recall must remember the 50 ore at entry")
	GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0)
	return _end("" if farm.walk_tubes(HOST) != "" else "Closed after recall")


func test_console_and_old_books() -> String:
	_start()
	farm.zones_unlocked.append(ZONE)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	if farm.fast_travel(ZONE, HOST) != "" or farm.report_place(ZONE, 0, HOST) != "" or not crew.is_in_zone(HOST) or not farm.trip_on_foot:
		return _end("Console trip on foot")
	farm.rover_depth = 2
	farm.crystal_ore += 6
	var data: Dictionary = farm.farm_to_dict()
	if farm.farm_from_dict(data) != "" or not farm.trip_on_foot or farm.ore_carried_in() != 6 or farm.rover_depth != 2:
		return _end("Walking trip at depth 2 survives reload")
	data.trip_on_foot = 1
	if farm.farm_dict_problem(data) == "":
		return _end("Bad flag accepted")
	data.erase("trip_on_foot")
	data.erase("_ore_at_entry")
	for depth: int in [2, 0, -1]:
		data.rover_depth = maxi(depth, 0)
		data.rover_zone = ZONE if depth >= 0 else ""
		data.rover_lent = depth >= 0
		data.rover_lent_from = farm.ROVER if depth >= 0 else ""
		if farm.farm_from_dict(data) != "" or farm.trip_on_foot or farm.rover_lent != (depth >= 0):
			return _end("Old tractor save at %d" % depth)
	return _end()


func _edge(at: Vector3, action: StringName, args: Array, who: String = HOST) -> String:
	_stand(at + Vector3.RIGHT * 4.01, who)
	if commands.execute(who, action, args) == "":
		return "%s worked beyond reach" % action
	_stand(at + Vector3.RIGHT * 4.0, who)
	var reason: String = commands.execute(who, action, args)
	return "" if reason == "" else "%s refused at 4 meters. %s" % [action, reason]


func test_repeated_exit_checks_build_no_more_grids() -> String:
	var expected := TunnelRock.at_in(ZoneDepth._blank(), ZoneDepth.UP_CELL)
	var edge := expected + Vector3.RIGHT * ZoneDepth.REACH_M
	if ZoneDepth.ascent_position() != expected:
		return "The way up moved."
	var before: int = ZoneDepth.blank_grids
	for i: int in 10:
		if ZoneDepth.ascent_position() != expected or not ZoneDepth.near_ascent(edge) or ZoneDepth.near_ascent(edge + Vector3.RIGHT):
			return "The exit must keep its reach."
	return "" if ZoneDepth.blank_grids == before else "Looking for the exit built another blank grid."


func test_hatches_lift_and_tomorrow_move_both_walkers() -> String:
	_start()
	farm.walk_tubes(HOST)
	crew.stand(FRIEND, farm.TUNNEL_PAD)
	farm.walk_tubes(FRIEND)
	for depth: int in 3:
		var reason: String = _edge(ZoneDepth.descent_position(depth), &"change_depth", [depth + 1], FRIEND)
		if reason != "" or crew.zone_poses(ZONE, depth + 1).size() != 2:
			return _end("Hatch %d. %s" % [depth, reason])
	_stand(ZoneDepth.lift_position(3))
	GameClock.elapsed_days += 1.0
	farm.settle_rover_depth()
	for who: String in [HOST, FRIEND]:
		var at: Vector3 = farm.tunnel_actor(who)
		if not at.is_equal_approx(ZoneDepth.start_transform().origin * Vector3(1, 0, 1)) or not crew._zone_floor(at, Walker.RADIUS_M):
			return _end("Both start on clear ground")
	for ask: Array in [[3, &"repair_lift", []], [3, &"use_lift", [0]], [0, &"use_lift", [3]]]:
		var why: String = _edge(ZoneDepth.lift_position(ask[0]), ask[1], ask[2])
		if why != "" or crew.zone_poses(ZONE, farm.rover_depth).size() != 2:
			return _end("Lift. " + why)
	return _end(_edge(ZoneDepth.ascent_position(), &"change_depth", [2]))


func test_late_guest_takes_the_find_once_from_their_own_feet() -> String:
	_start(true)
	farm.walk_tubes(HOST)
	_stand(ZoneDepth.descent_position())
	farm.change_depth(1, HOST)
	var guest: Node = _guest(_sessions[0])
	var id: String = guest.commands.state.local_player_id
	farm.player_places[id] = [ZonePresence.DOME, 0]
	var held := CoopSession.players.duplicate()
	CoopSession.players.assign([HOST, id])
	var arrived := farm.fast_travel(ZONE, id) == "" and farm.report_place(ZONE, 1, id) == ""
	CoopSession.players.assign(held)
	if not arrived or crew.zone_poses(ZONE, 1).size() != 2:
		return _end("Late arrival at depth 1. " + id)
	var layout: Dictionary = ZoneDepth.layout(0, ZONE, 1, 1)
	var find: Dictionary = layout.finds[0]
	var at: Vector3 = TunnelRock.at_in(layout.grid, find.cell)
	_stand(at + Vector3.RIGHT * 4.01, id)
	if farm.take_find(find.id, 1, id) == "":
		return _end("Out of reach")
	_stand(at + Vector3.RIGHT * 4.0, id)
	_stand(at)
	var answer: Array = _request(guest, &"take_find", [find.id, 1])
	_until(func() -> bool: return not answer.is_empty())
	var paid: Array = [farm.credits, farm.crystal_ore]
	if answer != [""] or farm.take_find(find.id, 1, HOST) == "" or paid != [farm.credits, farm.crystal_ore]:
		return _end("A guest beside the find wins once, away from the anchor. %s" % [answer])
	var vent: Dictionary = ZoneHazards.vents_for(0, ZONE, 1, 1)[0]
	return _end(_edge(TunnelRock.at_in(layout.grid, vent.cell), &"take_find", [ZoneHazards.sample_id(1, vent.id), 1]))


func test_ice_allows_finds_but_not_lava_jobs() -> String:
	_start()
	farm.rover_zone = IceDepth.ZONE
	farm.rover_depth = 1
	farm.player_places[HOST] = [IceDepth.ZONE, 1]
	var ice: Dictionary = IceDepth.layout(0, 1, 1)
	var at: Vector3 = TunnelRock.at_in(ice.grid, ice.finds[0].cell)
	farm.park_rover(farm.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, at))
	crew._put_in_zone(HOST, IceDepth.ZONE, 1, [at.x, 0.0, at.z, 0.0, 0.0])
	commands.execute(HOST, &"take_find", [ice.finds[0].id, 1])
	if not ice.finds[0].id in ZoneDepth.taken_today(farm.finds_taken, IceDepth.ZONE, 1):
		return _end("A walker beside an ice find can take it")
	for ask: Array in [[&"place_beacon", ["spot_west"]], [&"clear_loose_basalt", [1]], [&"enter_vent", ["vent", 1]], [&"catch_sentinel", [50.0]], [&"catch_vent_spider", [25.0]]]:
		if commands.execute(HOST, ask[0], ask[1]) != CoopWalkers.REFUSAL:
			return _end("Ice let a walker ask for %s" % ask[0])
	return _end()


func test_beacon_camp_crawl_and_basalt() -> String:
	_start()
	farm.walk_tubes(HOST)
	farm.quest_state.beacon_run = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST], "done": -1}
	farm.camps_open.append(ZONE)
	for ask: Array in [[LavaHub.spot_position("spot_west"), &"place_beacon", ["spot_west"]], [Camp.position(ZONE), &"buy_camp_supplies", []]]:
		var why: String = _edge(ask[0], ask[1], ask[2])
		if why != "":
			return _end(why)
	var area: WalkArea = WalkArea.get_area(LavaCrawl.ID)
	for distance: float in [4.01, 4.0]:
		_stand(LavaCrawl.hub_position() + Vector3.RIGHT * distance)
		if crew._may_enter_area(HOST, area, area.cell_to_world(area.spawn_cell)) != (distance == 4.0):
			return _end("Crawl mouth")
	farm.lab_xp = farm.xp_for_level(10)
	farm.lifts_repaired[ZONE] = [3]
	farm._move_rover_to(4, ZoneDepth.start_transform(), HOST)
	var layout: Dictionary = ZoneDepth.layout(0, ZONE, 4, 1)
	return _end(_edge(TunnelRock.at_in(layout.grid, layout.fall.beside), &"clear_loose_basalt", [1]))


func test_sentinel_walking_running_lamp_and_a_friend_crowding() -> String:
	_start()
	farm.walk_tubes(HOST)
	farm.sentinel_out = true
	var beside: Vector3 = farm.SENTINEL_AT + Vector3.RIGHT * 3.0
	crew.moved(beside, 0.0, Walker.SPEED_MPS)
	if not farm.sentinel_out:
		return _end("A normal walk is quiet")
	crew.moved(beside, 0.0, Walker.speed_for(true))
	if farm.sentinel_out:
		return _end("Running scares it")
	farm.sentinel_out = true
	if commands.execute(HOST, &"set_rover_lights", [true]) != "" or farm.sentinel_out:
		return _end("The suit lamp scares it")
	commands.execute(HOST, &"set_rover_lights", [false])
	crew.moved(beside, 0.0, 0.0)
	crew.stand(FRIEND, farm.TUNNEL_PAD)
	farm.walk_tubes(FRIEND)
	farm.sentinel_out = true
	_stand(farm.SENTINEL_AT + Vector3.LEFT, FRIEND)
	farm.watch_tube_walker(FRIEND)
	if farm.sentinel_out:
		return _end("A second walker got too close")
	_stand(farm.TUNNEL_START.origin, FRIEND)
	farm.sentinel_out = true
	farm.hygrometer.error = 0.0
	return _end(_edge(farm.SENTINEL_AT, &"catch_sentinel", [farm._species_number(farm.SENTINEL, "ideal_humidity_pct")]))


func test_vent_spider_from_the_walkers_position() -> String:
	_start()
	farm.walk_tubes(HOST)
	farm.lab_gates_kept.append(VentSpider.GATE)
	farm.owned_standards[farm.get_sensor(farm.THERMOMETER_ID).calibrated_by] = 0
	farm.get_sensor(farm.THERMOMETER_ID).error = 0.0
	while farm.vent_spider_vent().is_empty():
		GameClock.elapsed_days += 1.0
	var vent: Dictionary = farm.vent_spider_vent()
	while farm.vent_spider_minutes() == 0:
		GameClock.elapsed_days += 1.0 / 1440.0
	farm._move_rover_to(VentSpider.DEPTH, ZoneDepth.start_transform(), HOST)
	return _end(_edge(vent.at, &"catch_vent_spider", [farm._species_number(VentSpider.SPECIES, "ideal_temp_c")]))


func test_cool_hand_and_a_hot_step() -> String:
	_start()
	farm.walk_tubes(HOST)
	farm.lab_xp = farm.xp_for_level(5)
	for id: String in LavaHub.SPOTS:
		farm.beacons_placed.append(id)
	farm.quest_state.beacon_run = {"accepted": 1, "steps_done": ["place"], "base": {}, "shown": {}, "players": [HOST], "done": 1}
	farm.update_quests()
	farm._move_rover_to(1, ZoneDepth.start_transform(), HOST)
	var vent: Dictionary = ZoneHazards.vents_for(0, ZONE, 1, 1)[0]
	var grid: PackedStringArray = ZoneDepth.grid_for(1, 0, 1)
	var at: Vector3 = TunnelRock.at_in(grid, vent.cell)
	while ZoneHazards.is_hot(vent, GameClock.elapsed_days):
		GameClock.elapsed_days += 1.0 / 1440.0
	for dz: int in [-1, 0, 1, 0, -1]:
		crew.moved(at + Vector3.BACK * TunnelRock.CELL_M * dz, 0.0, 4.0)
	if farm.action_count(farm.COOL_PASS_COUNT, HOST) != 2 or farm.player_quest_state.get(HOST, {}).get("cool_hand", {}).get("done", -1) < 0:
		return _end("Two clean walks finish Cool Hand")
	while not ZoneHazards.is_hot(vent, GameClock.elapsed_days):
		GameClock.elapsed_days += 1.0 / 1440.0
	var stock: Array = [farm.crystal_ore, farm.rover_condition.duplicate(true), farm.rover_fuel.duplicate()]
	crew.moved(at, 0.0, 4.0)
	if commands.execute(HOST, &"enter_vent", [vent.id, 1]) != "" or not farm.zone_heat_trip:
		return _end("Hot step sets trip heat")
	var safe: Vector3 = farm.tunnel_actor(HOST)
	if safe.distance_to(at) < 2.0 or not TunnelRock.holds_in(grid, safe) or stock != [farm.crystal_ore, farm.rover_condition, farm.rover_fuel]:
		return _end("Step back to safety without damage")
	return _end()


func test_vent_command_before_the_guest_step_retries_while_still_hot() -> String:
	var scene_test := preload("res://tests/test_tunnel_walk_scene.gd").new()
	var screen: Node = await scene_test._open(1)
	screen.set_process(false)
	_start()
	farm.rover_zone = ZONE
	farm.rover_depth = 1
	farm.player_places[FRIEND] = [ZONE, 1]
	var vent: Dictionary = screen._vents[0]
	var at: Vector3 = TunnelRock.at(vent.cell)
	while not ZoneHazards.is_hot(vent, GameClock.elapsed_days):
		GameClock.elapsed_days += 1.0 / 1440.0
	_stand(at + Vector3.BACK * TunnelRock.CELL_M, FRIEND)
	var answers: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> String:
		FarmCommands.guest = false
		var reply: String = commands.execute(FRIEND, action, args)
		FarmCommands.guest = true
		answers.append(reply)
		return reply
	var pose: Array = [at.x, 0.0, at.z, 0.0, 0.0]
	CoopWalkers._put_in_zone(HOST, ZONE, 1, pose)
	screen._watch_vents(true)
	crew._on_walked(FRIEND, pose + [crew.zone_tag(ZONE, 1)])
	await scene_test._tree().create_timer(0.25).timeout
	CoopWalkers._put_in_zone(HOST, ZONE, 1, pose)
	screen._watch_vents(true)
	var hit: bool = farm.zone_heat_trip and farm.tunnel_actor(FRIEND) != at
	FarmCommands.guest = false
	var problem: String = "" if hit and answers == ["You are clear of that vent.", ""] else "Missed the delayed vent step: %s" % [answers]
	return scene_test._finish(_end(problem))


func test_real_walking_scene_and_controller() -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var tree: SceneTree = Engine.get_main_loop()
	var paused: bool = GameClock.paused
	var old: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	GameClock.paused = true
	GameClock.elapsed_days = 0.0
	GameState.new_farm()
	GameState.set_world_seed(0)
	CoopWalkers.stand(HOST, GameState.TUNNEL_PAD)
	var why: String = GameState.walk_tubes(HOST)
	var problems: PackedStringArray = []
	GameState._move_rover_to(2, ZoneDepth.start_transform(), HOST)
	var book: Dictionary = SaveGame.snapshot()
	book.scene = SceneSwitcher.TUNNELS_SCENE
	if SaveGame.restore(book) != "" or not CoopWalkers.zone_poses(ZONE, 2).has(HOST):
		problems.append("Depth 2 should load standing")
	GameState._move_rover_to(0, GameState.TUNNEL_START, HOST)
	for depth: int in [0, 1, 3, 4]:
		if depth != 0:
			GameState._move_rover_to(depth, ZoneDepth.start_transform(), HOST)
		ZoneDepth.follow(depth, GameState.world_seed, 1, ZONE)
		var screen: Node = preload("res://scenes/basalt_tunnels.tscn").instantiate()
		tree.root.add_child(screen)
		await tree.physics_frame
		await tree.physics_frame
		if screen._rover.visible or screen._walkers._own == null or screen._walkers.camera.target != screen._walkers._own:
			problems.append("Camera or visible tractor at depth %d" % depth)
		var targets: Array = [[ZoneDepth.descent_position(depth), "_station_near", "hatch"]]
		if depth == 0:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_DPAD_UP
			pad.pressed = true
			screen._unhandled_input(pad)
			if not screen._lamp_on() or not screen._on_foot():
				problems.append("D-pad should light the suit")
			GameState.camps_open.append(ZONE)
			targets.append([Camp.position(ZONE), "_camp_near", "camp"])
		else:
			var find: Dictionary = ZoneDepth.local_layout.finds[0]
			# Approach from the left so another find cannot win the prompt.
			for other: Dictionary in ZoneDepth.local_layout.finds:
				if other.cell.x < find.cell.x:
					find = other
			targets.append([TunnelRock.at(find.cell), "_nearest_find", "find", find.id])
			if depth == 1:
				targets.append([TunnelRock.at(screen._vents[0].cell), "_sample_near", "vent_sample"])
			if depth == 3:
				targets.append([ZoneDepth.lift_position(3), "_station_near", "lift"])
			if depth == 4:
				targets.append([TunnelRock.at(ZoneDepth.local_layout.fall.beside), "_basalt_near", "basalt"])
		for distance: float in [4.0, 4.01]:
			var offset: Vector3 = Vector3.LEFT * distance
			CoopWalkers.moved((GameState.TUNNEL_EXIT if depth == 0 else ZoneDepth.ascent_position()) + offset, 0.0, 0.0)
			if screen._at_exit() != (distance == 4.0):
				problems.append("Exit reach")
			for target: Array in targets:
				CoopWalkers.moved(target[0] + offset, 0.0, 0.0)
				var near: Dictionary = screen.callv(target[1], [4.0] if target[1] == "_sample_near" else [])
				var matches: bool = near.get("kind") == target[2] and (target.size() < 4 or near.id == target[3])
				if matches != (distance == 4.0):
					problems.append("%s at %s meters, got %s" % [target[1], distance, near])
			if depth > 0:
				var seam: Dictionary = screen._seams[0]
				CoopWalkers.moved(TunnelRock.at(seam.cell), 0.0, 0.0)
				if screen._hub_verb(screen._nearest_find()) != "Mine the seam":
					problems.append("Missing seam prompt")
		screen.free()
	ZoneDepth.set_local(old[0], old[1], old[2])
	SaveGame.restore(saved)
	GameClock.paused = paused
	return why + " ".join(problems)


func test_seams_on_clear_ground_across_200_seeds() -> String:
	for seed_id: int in 200:
		for depth: int in range(1, ZoneDepth.MAX_DEPTH + 1):
			var layout: Dictionary = ZoneDepth.layout(seed_id, ZONE, depth, 1)
			var blocked: Dictionary = ZoneDepth.ring_cells(depth, 0)
			for item: Dictionary in layout.finds + ZoneHazards.vents_for(seed_id, ZONE, depth, 1):
				blocked[item.cell] = true
			var seams: Array[Dictionary] = HandMining.tube_seams(seed_id, depth, 1)
			if seams.size() != 3:
				return "Missing seam at %d, %d" % [seed_id, depth]
			for seam: Dictionary in seams:
				if blocked.has(seam.cell) or layout.grid[seam.cell.y][seam.cell.x] != ".":
					return "Overlap at %d, %d" % [seed_id, depth]
				blocked[seam.cell] = true
	return ""


func test_the_gate_key_by_hand() -> String:
	_start()
	farm.walk_tubes(HOST)
	farm.lab_xp = farm.xp_for_level(10)
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	farm.update_quests()
	preload("res://tests/helpers/no_first_week.gd").back(week)
	farm._move_rover_to(1, ZoneDepth.start_transform(), HOST)
	var grid: PackedStringArray = ZoneDepth.grid_for(1, 0, 1)
	var before: int = farm.stone
	var ask: Dictionary = DataManager.get_record(&"quests", "daily_bram_ore", "quests")
	var entry: Dictionary = QuestEngine._accepted(farm, ask, [HOST], HOST)
	var seams: Array[Dictionary] = HandMining.tube_seams(0, 1, 1)
	for seam: Dictionary in seams.slice(0, 2):
		var reason: String = _edge(TunnelRock.at_in(grid, seam.cell), &"take_find", [seam.id, 1])
		if reason != "" or farm.take_find(seam.id, 1, HOST) == "":
			return _end("Each seam pays once. " + reason)
	if not farm.mine_gate_open or farm.stone != before + 4:
		return _end("Two seams should open the gate")
	if QuestEngine.step_count(farm, ask.steps[0], entry, [HOST], HOST) != 2 or "stone" not in ask.steps[0].text.to_lower():
		return _end("Bram's ask should name and count both stone seams.")
	_stand(TunnelRock.at_in(grid, seams[2].cell))
	if farm.take_find(seams[2].id, 1, HOST) == "":
		return _end("Quartz needs skill and a pickaxe")
	return _end(farm.farm_dict_problem(farm.farm_to_dict()))


func test_old_crawl_save_opens_in_hub_with_tractor() -> String:
	var original: Dictionary = SaveGame.snapshot()
	var tree: SceneTree = Engine.get_main_loop()
	var previous_scene: Node = tree.current_scene
	var previous_area: String = WalkAreaScene.area_id
	GameState.new_farm()
	GameState.rover_zone = ZONE
	GameState.rover_lent = true
	GameState.rover_lent_from = GameState.ROVER
	var room := Node.new()
	room.scene_file_path = WalkAreaScene.SCENE_PATH
	tree.root.add_child(room)
	tree.current_scene = room
	WalkAreaScene.area_id = LavaCrawl.ID
	var book: Dictionary = SaveGame.snapshot()
	book.farm.erase("trip_on_foot")
	book.farm.erase("_ore_at_entry")
	tree.current_scene = previous_scene
	WalkAreaScene.area_id = previous_area
	room.free()
	var reason: String = SaveGame.restore(book)
	var hub: bool = SaveGame.open_scene == SceneSwitcher.TUNNELS_SCENE and GameState.rover_lent and not GameState.trip_on_foot
	SaveGame.restore(original)
	return "" if hub and reason == "" else "Old crawl should open in the hub. " + reason


## At the tube mouth on foot the prompt shows with E, and E is the key that goes in.
func test_mouth_prompt_shows_the_key_that_enters() -> String:
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(live: Node) -> String:
		live._world_camera.look_at_from_position(GameState.TUNNEL_PAD + Vector3(10, 14, 10), GameState.TUNNEL_PAD)
		errand._stand(live, GameState.TUNNEL_PAD + Vector3(1.5, 0.0, 1.5))
		var target: Dictionary = live.verb_target()
		if target.get("verb") != live.VERB_TUNNEL or target.get("action") != &"interact":
			return "The mouth offers %s." % target
		live._update_verb_prompt()
		if not live._verb_prompt.visible or not live.VERB_TUNNEL in live._verb_prompt.text:
			return "The mouth's prompt is missing."
		errand._stand(live, GameState.TUNNEL_PAD + Vector3(20.0, 0.0, 20.0))
		return "" if live.verb_target().get("verb") != live.VERB_TUNNEL else "Offered far from the mouth.")


## A guest's press whose reply is late: they hear it may have worked, the same press again waits for the
## first answer, and a new press after that changes nothing more on the host.
func _lost_reply(guest: Node, action: StringName, args: Array) -> String:
	var tried: Array = _pressed_twice(guest, action, args)
	if tried[0] != "":
		return tried[0]
	var after: String = var_to_str([farm.farm_to_dict(), farm.player_places, crew.borrowed])
	var more: Array = _request(guest, action, args)
	_until(func() -> bool: return not more.is_empty())
	if var_to_str([farm.farm_to_dict(), farm.player_places, crew.borrowed]) != after:
		return "%s was done twice" % action
	if more.is_empty() or (more[0] is String and more[0] == "" and action != &"set_rover_lights"):
		return "%s should be refused when it is done already. %s" % [action, more]
	return ""


## ["" or what went wrong].
func _pressed_twice(guest: Node, action: StringName, args: Array) -> Array:
	guest.answer_timeout_ms = -1
	var first: Array = _request(guest, action, args)
	guest.poll()
	guest.answer_timeout_ms = 3000
	var said: Variant = first[0] if not first.is_empty() else null
	if (said.get("reason", "") if said is Dictionary else said) != FarmCommands.MAYBE_DONE_TEXT:
		return ["%s must say it may have worked. %s" % [action, first]]
	var again: Array = _request(guest, action, args)
	_until(func() -> bool: return not again.is_empty())
	var got: Variant = again[0] if not again.is_empty() else null
	if (got.get("reason", "") if got is Dictionary else got) != "":
		return ["%s: the first answer must do for both. %s" % [action, again]]
	return [""]


func test_lost_replies_in_the_hub_and_no_second_supplies() -> String:
	_start(true)
	var guest: Node = _guest(_sessions[0])
	var id: String = guest.commands.state.local_player_id
	farm.walk_tubes(HOST)
	crew.stand(id, farm.TUNNEL_PAD)
	var why: String = _lost_reply(guest, &"walk_tubes", [])
	if why != "":
		return _end(why)
	farm.quest_state.beacon_run = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [HOST, id], "done": -1}
	_stand(LavaHub.spot_position("spot_west"), id)
	why = _lost_reply(guest, &"place_beacon", ["spot_west"])
	if why != "":
		return _end(why)
	why = _lost_reply(guest, &"set_rover_lights", [true])
	if why != "":
		return _end(why)
	crew.suit_lamps.clear()
	farm.sentinel_out = true
	farm.hygrometer.error = 0.0
	_stand(farm.SENTINEL_AT + Vector3.RIGHT * 3.0, id)
	why = _lost_reply(guest, &"catch_sentinel", [farm._species_number(farm.SENTINEL, "ideal_humidity_pct")])
	if why != "":
		return _end(why)
	farm.camps_open.append(ZONE)
	_stand(Camp.position(ZONE), id)
	var credits: int = farm.credits
	why = _pressed_twice(guest, &"buy_camp_supplies", [])[0]
	if why != "" or farm.camp_supplies != 1 or farm.credits != credits - Camp.SUPPLY_COST_CREDITS:
		return _end("A lost reply buys one box. %s, %d, %d" % [why, farm.camp_supplies, credits - farm.credits])
	# The wait cut off (a farm load) after the press went out: the same, and never "press again".
	var cut: Array = _request(guest, &"buy_camp_supplies")
	guest.commands.cancel_wait()
	_until(func() -> bool: return not cut.is_empty())
	if cut != [FarmCommands.MAYBE_DONE_TEXT] or farm.camp_supplies != 2:
		return _end("A cut wait must say the box may be bought. %s, %d" % [cut, farm.camp_supplies])
	_stand(farm.TUNNEL_EXIT, id)
	why = _lost_reply(guest, &"leave_zone", [])
	return _end(why if why != "" or crew.is_out_on_farm(id) else "The guest is out on the farm")


func test_lost_replies_below_the_hub() -> String:
	_start(true)
	var guest: Node = _guest(_sessions[0])
	var id: String = guest.commands.state.local_player_id
	farm.lab_xp = farm.xp_for_level(10)
	farm.walk_tubes(HOST)
	crew.stand(id, farm.TUNNEL_PAD)
	farm.walk_tubes(id)
	_stand(ZoneDepth.descent_position(), id)
	var why: String = _lost_reply(guest, &"change_depth", [1])
	if why != "" or farm.rover_depth != 1:
		return _end("One hatch, one level. %s, %d" % [why, farm.rover_depth])
	var layout: Dictionary = ZoneDepth.layout(0, ZONE, 1, 1)
	var vent: Dictionary = ZoneHazards.vents_for(0, ZONE, 1, 1)[0]
	var at: Vector3 = TunnelRock.at_in(layout.grid, vent.cell)
	_stand(TunnelRock.at_in(layout.grid, layout.finds[0].cell), id)
	why = _lost_reply(guest, &"take_find", [layout.finds[0].id, 1])
	if why != "":
		return _end(why)
	_stand(TunnelRock.at_in(layout.grid, layout.finds[1].cell), id)
	why = _lost_reply(guest, &"take_find_result", [layout.finds[1].id, 1])
	if why != "":
		return _end(why)
	_stand(at + Vector3.RIGHT * 4.0, id)
	why = _lost_reply(guest, &"take_find", [ZoneHazards.sample_id(1, vent.id), 1])
	if why != "":
		return _end(why)
	while not ZoneHazards.is_hot(vent, GameClock.elapsed_days):
		GameClock.elapsed_days += 1.0 / 1440.0
	_stand(at, id)
	why = _lost_reply(guest, &"enter_vent", [vent.id, 1])
	if why != "":
		return _end(why)
	farm._move_rover_to(3, ZoneDepth.start_transform(), HOST)
	_stand(ZoneDepth.lift_position(3), id)
	why = _lost_reply(guest, &"repair_lift", [])
	if why == "":
		why = _lost_reply(guest, &"use_lift", [0])
	if why != "" or farm.rover_depth != 0:
		return _end("The lift goes up once. %s, %d" % [why, farm.rover_depth])
	farm._move_rover_to(4, ZoneDepth.start_transform(), HOST)
	layout = ZoneDepth.layout(0, ZONE, 4, 1)
	_stand(TunnelRock.at_in(layout.grid, layout.fall.beside), id)
	why = _lost_reply(guest, &"clear_loose_basalt", [1])
	if why != "":
		return _end(why)
	farm.lab_gates_kept.append(VentSpider.GATE)
	farm.owned_standards[farm.get_sensor(farm.THERMOMETER_ID).calibrated_by] = 0
	farm.get_sensor(farm.THERMOMETER_ID).error = 0.0
	while farm.vent_spider_vent().is_empty():
		GameClock.elapsed_days += 1.0
	while farm.vent_spider_minutes() == 0:
		GameClock.elapsed_days += 1.0 / 1440.0
	farm._move_rover_to(VentSpider.DEPTH, ZoneDepth.start_transform(), HOST)
	_stand(farm.vent_spider_vent().at + Vector3.RIGHT * 4.0, id)
	return _end(_lost_reply(guest, &"catch_vent_spider", [farm._species_number(VentSpider.SPECIES, "ideal_temp_c")]))


func _lend(who: String) -> String:
	crew.stand(who, farm.parked_rover_transform(farm.ROVER).origin + Vector3.LEFT)
	return commands.execute(who, &"borrow_tractor", [farm.ROVER])


func test_guest_tills_from_the_loan_but_a_loan_has_no_digger() -> String:
	_start()
	var own := farm.ensure_player_rover(FRIEND)
	if farm.walk_tubes(HOST) != "" or _lend(FRIEND) != "":
		return _end("The guest needs the host's tractor.")
	farm.park_rover(own, Transform3D(Basis.IDENTITY, Vector3(-7.0, 0.0, -7.0)))
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, Vector3(7.0, 0.0, 7.0)))
	var far := Vector3i(-4, 0, -4)
	if commands.execute(FRIEND, &"till", [far]) or farm.tilled_cells.has(far):
		return _end("The empty tractor tilled a cell.")
	if not commands.execute(FRIEND, &"till", [Vector3i(3, 0, 3)]):
		return _end("The guest could not till beside the loan.")
	var clear := OrePocket.cells(farm.world_seed).filter(func(at: Vector2i) -> bool: return farm.dig_problem(at) == "")
	if clear.is_empty():
		return _end("No clear ore pocket for the dig.")
	var cell: Vector2i = clear[0]
	var middle := (Vector2(cell) + Vector2.ONE * 0.5) * Terrain.CELL_M
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, Vector3(middle.x + 2.0, 0.0, middle.y + 2.0)))
	var parked := MechRules.condition(farm, "rover", own)
	var driven := MechRules.condition(farm, "rover", farm.ROVER)
	var why: String = commands.execute(FRIEND, &"dig", [Vector3i(cell.x, 0, cell.y)])
	if why != BuiltWheels.NO_DIGGER or farm.dug.has(cell):
		return _end("A borrowed tractor must refuse to dig: '%s'." % why)
	return _end("" if MechRules.condition(farm, "rover", own) == parked and MechRules.condition(farm, "rover", farm.ROVER) == driven else "A refused dig wore a tractor.")


func test_bram_shows_the_loan_grade_but_needs_our_own_wheels() -> String:
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(live: Node) -> String:
		var loan := GameState.ensure_player_rover(FRIEND)
		GameState.park_rover(loan, BramBay.pose())
		GameState.rover_grades[loan] = {"first_grade": MinigameScore.RARE}
		GameState.rover_grades.erase(GameState.ROVER)
		GameState.wheel_meters = GameState.wheel_service_due_m()
		CoopWalkers.went_in()
		CoopWalkers.borrowed[HOST] = loan
		live._bind_driven_rover()
		live._refresh_bram()
		var button: Button = live._hud._wheels_button
		if not MinigameScore.RARE in button.text or not GameState.BRAM_PARK in button.text or not button.disabled:
			return "The phone must show the driven grade and explain why service is closed. " + button.text
		if not GameState.fuel_at_bram_bay(HOST) or live.verb_target().get("sheet") != live._stall:
			return "The borrower should still be able to shop."
		return "")


func test_owner_comes_back_while_a_friend_drives() -> String:
	_start()
	farm.walk_tubes(HOST)
	if _lend(FRIEND) != "":
		return _end("A friend can borrow it")
	_stand(farm.TUNNEL_EXIT)
	if commands.execute(HOST, &"leave_zone", []) != "" or farm.trip_on_foot or not crew.is_out_on_farm(HOST):
		return _end("The owner walks out")
	var parked: Vector3 = farm.parked_rover_transform(farm.ROVER).origin
	crew.stand(HOST, parked + Vector3.LEFT)
	if crew.get_in(HOST) == "" or farm.can_drive_rover(HOST, farm.ROVER) or not farm.can_drive_rover(FRIEND, farm.ROVER):
		return _end("One driver at a time")
	if crew.get_out(FRIEND, parked.x + 2.0, parked.z) != "" or crew.borrowed.has(FRIEND):
		return _end("Getting out gives it back")
	var why: String = crew.get_in(HOST)
	return _end("" if why == "" and farm.can_drive_rover(HOST, farm.ROVER) and not farm.can_drive_rover(FRIEND, farm.ROVER) else "The owner drives again. " + why)


func test_late_loan_then_walk_in_from_the_seat_and_drive_home() -> String:
	return _loan_trip(false)


func test_cancelled_wait_keeps_the_loan_and_tube_answers() -> String:
	return _loan_trip(true)


func _loan_trip(cancel: bool) -> String:
	_start(true)
	farm.rovers_node.walkers = crew
	var guest: Node = _guest(_sessions[0])
	var copy: Node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	copy.start(guest, guest.commands.state, null)
	guest.commands.state.walkers_node = copy
	guest.commands.walkers = copy
	var problem := _late_loan_trip(guest, copy, cancel)
	copy.free()
	return _end(problem)


## Either the Ask expires first, or the UI stops waiting with the Ask still live.
func _cut_wait(guest: Node, action: StringName, args: Array, cancel: bool) -> Array:
	if not cancel:
		guest.answer_timeout_ms = -1
	var reply := _request(guest, action, args)
	if cancel:
		guest.commands.cancel_wait()
	else:
		guest.poll()
		guest.answer_timeout_ms = 3000
	return reply


func _late_loan_trip(guest: Node, copy: Node, cancel: bool) -> String:
	var id: String = guest.commands.state.local_player_id
	var own: String = farm.ensure_player_rover(id)
	guest.commands.state.ensure_player_rover(id)
	var at := farm.TUNNEL_PAD + Vector3.RIGHT * 2.0
	farm.park_rover(own, Transform3D(Basis.IDENTITY, at))
	farm.walk_tubes(HOST)
	crew.stand(id, farm.TUNNEL_PAD + Vector3.LEFT)
	copy.stand(id, farm.TUNNEL_PAD + Vector3.LEFT)
	var first := _cut_wait(guest, &"borrow_tractor", [farm.ROVER], cancel)
	if first != ([] if cancel else [FarmCommands.MAYBE_DONE_TEXT]) or copy.borrowed.has(id):
		return "A cut wait cannot grant a loan."
	if not _until(func() -> bool: return copy.borrowed.has(id)) or copy.is_out(id) or copy.borrowed != crew.borrowed:
		return "The late yes must seat the guest without another press."
	farm.park_rover(farm.ROVER, Transform3D.IDENTITY)
	var refused := _request(guest, &"walk_tubes")
	if not _until(func() -> bool: return not refused.is_empty()) or refused == [""] or not copy.borrowed.has(id):
		return "A refusal must leave the guest in the loan."
	farm.park_rover(farm.ROVER, Transform3D(Basis.IDENTITY, farm.TUNNEL_PAD))
	var walked := _cut_wait(guest, &"walk_tubes", [], cancel)
	if not _until(func() -> bool: return not copy.borrowed.has(id)) or crew.borrowed.has(id) or not crew.is_in_zone(id):
		return "Entering from the seat must end the loan on both screens."
	if walked != ([""] if cancel else [FarmCommands.MAYBE_DONE_TEXT]):
		return "The live Ask must deliver the accepted entry to the farm."
	_stand(farm.TUNNEL_EXIT, id)
	var left := _request(guest, &"leave_zone")
	if not _until(func() -> bool: return not left.is_empty()) or left != [""] or not crew.is_out_on_farm(id):
		return "The borrower could not walk out."
	copy.at_mouth(id)
	var boarded := _request(guest, &"get_into_rover")
	if not _until(func() -> bool: return not boarded.is_empty()) or boarded != [""] or not guest.commands.state.can_drive_rover(id, own):
		return "The guest could not drive their own tractor again."
	copy.went_in()
	var moved := at + Vector3.RIGHT
	guest.drive(own, [moved.x, moved.y, moved.z, 0.0, 1.0, true])
	if not _until(func() -> bool: return farm.rovers_node.driver(own) == id and farm.parked_rover_transform(own).origin.is_equal_approx(moved)):
		return "The host did not take the guest's drive after boarding."
	return ""


func test_late_borrow_reply_binds_only_on_success() -> String:
	var errand: RefCounted = preload("res://tests/test_earn_tractor.gd").new()
	return errand._on_the_farm(GameState.TRACTOR_JOB_DONE, func(live: Node) -> String:
		var id := GameState.ensure_player_rover(FRIEND)
		FarmCommands.guest = true
		CoopSession.late_answer.emit(&"borrow_tractor", [id], "Stand beside the tractor.")
		if live._rover.rover_id != GameState.ROVER or not CoopWalkers.is_out(HOST):
			return "A late refusal moved the walker."
		CoopSession.late_answer.emit(&"borrow_tractor", [id], "")
		if live._rover.rover_id != id or CoopWalkers.is_out(HOST) or not GameState.can_drive_rover(HOST, id):
			return "The late loan did not reach the controls."
		CoopSession.late_answer.emit(&"get_out_of_rover", [0.0, 0.0], "")
		return "" if live._rover.rover_id == GameState.ROVER else "The late exit left the loan bound.")


func test_borrower_who_disconnects_gives_the_tractor_back() -> String:
	_start(true)
	var guest: Node = _guest(_sessions[0])
	var id: String = guest.commands.state.local_player_id
	farm.walk_tubes(HOST)
	crew.stand(id, farm.parked_rover_transform(farm.ROVER).origin + Vector3.LEFT)
	var why: String = _lost_reply(guest, &"borrow_tractor", [farm.ROVER])
	if why != "" or crew.borrowed != {id: farm.ROVER}:
		return _end("The guest has the tractor once. " + why)
	guest.leave()
	_until(func() -> bool: return _got(_sessions[0], "player_left", id))
	if not crew.borrowed.is_empty():
		return _end("A gone friend drives nothing")
	_stand(farm.TUNNEL_EXIT)
	commands.execute(HOST, &"leave_zone", [])
	crew.stand(HOST, farm.parked_rover_transform(farm.ROVER).origin + Vector3.LEFT)
	why = crew.get_in(HOST)
	return _end("" if why == "" and farm.can_drive_rover(HOST, farm.ROVER) else "The owner drives again. " + why)


func test_farm_load_ends_the_loan() -> String:
	_start()
	farm.walk_tubes(HOST)
	if _lend(FRIEND) != "":
		return _end("A friend can borrow it")
	var why: String = farm.farm_from_dict(farm.farm_to_dict())
	if why != "" or not crew.borrowed.is_empty() or farm.can_drive_rover(FRIEND, farm.ROVER):
		return _end("A load ends the loan. " + why)
	_stand(farm.TUNNEL_START.origin)
	why = _lend(FRIEND)
	return _end("" if why == "" else "It can be lent again. " + why)


func test_bad_books_and_a_walker_nowhere_are_refused() -> String:
	_start()
	farm.walk_tubes(HOST)
	for bad: Variant in ["50", null, [], 50.0, -1]:
		var book: Dictionary = farm.farm_to_dict()
		book["_ore_at_entry"] = bad
		if farm.farm_dict_problem(book) == "":
			return _end("Ore at entry %s must be refused" % [bad])
	var nowhere: Vector3 = Vector3.INF
	if Camp.near(ZONE, nowhere, 0.0) or LavaCrawl.near_hub_hatch(nowhere) or ZoneDepth.near_ascent(nowhere) or ZoneDepth.near_descent(nowhere) or ZoneDepth.near_lift(nowhere, 3):
		return _end("Nobody nowhere is near anything")
	return _end()
