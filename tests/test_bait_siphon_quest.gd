extends RefCounted

const Q := preload("res://scripts/quest/bait_siphon_quest.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const HOST := GameState.HOST_PLAYER_ID
const STEP := &"side_step"
const ANSWER := &"side_answer"
var net := Net.new()

static func arrive(farm: Node, who: String, zone: String, id: String) -> void:
	var at := TunnelBench.stop(id)
	farm.rover_zone = zone
	farm.rover_depth = 0
	farm.player_places[who] = [zone, 0]
	farm._walkers()._put_in_zone(who, zone, 0, [at.x, 0.0, at.z, 0.0, 0.0])

static func offer(farm: Node, zone: String, level: int) -> void:
	farm.lab_xp = farm.xp_for_level(level)
	if zone not in farm.zones_unlocked:
		farm.zones_unlocked.append(zone)
	farm.side_quests()

static func reloaded(farm: Node, id: String) -> bool:
	var saved := JSON.parse_string(JSON.stringify(farm.side_state)) as Dictionary
	var clean := SideCase.filled(saved)
	# A loaded row has to pass the same check every later press goes through.
	if clean[id] != farm.side_state[id] or SideCase.problem(clean, null) != "":
		return false
	saved.erase(id)
	return SideCase.filled(saved)[id] == SideCase.EMPTY

static func paid(farm: Node, id: String, xp: int, credits: int, who: String) -> bool:
	return (QuestEngine.is_done(farm, id) and farm.lab_xp == xp and farm.credits == credits
		and farm.quest_points.get(who, {}).get(id, 0) == 1)

func test_equal_water_heights_and_initial_head() -> String:
	var d := Q.tune()
	var total: float = d.bait_l + d.spare_l
	for i: int in d.heights_cm.size():
		var drop: float = d.heights_cm[i]
		var bait := Q.liters_left(drop)
		var spare := total - bait
		if not is_equal_approx(bait / d.l_per_cm, drop + spare / d.l_per_cm):
			return "The water surfaces did not meet."
		if bait != [6.0, 8.0, 10.0][i]:
			return "The liters left in the bait tank changed."
	for i: int in d.heads_cm.size():
		if not is_equal_approx(Q.initial_head(d.heads_cm[i]), [30.0, 10.0, 0.0][i]):
			return "The demonstration does not start with the expected drop."
	return ""

func test_a_guest_can_prime_and_set_it_with_marit() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		offer(farm, AquiferDepth.ZONE, 15)
		var who: String = net._id(guest)
		var before: Variant = net._ask(guest, STEP, [Q.ID, "talk"])
		if not before is Dictionary or before.ok or farm.side_state[Q.ID] != SideCase.EMPTY:
			return "Marit took a command from home."
		arrive(farm, who, AquiferDepth.ZONE, Q.ID)
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var today := GameClock.elapsed_days
		for task: Array in [[STEP, "talk", "dry"], [STEP, "play", "fill"], [STEP, "play", "thumb"],
				[STEP, "play", "lower"], [STEP, "play", "release"], [STEP, "play", "flow"],
				[ANSWER, 0.0, "flow"], [ANSWER, 1.0, "flow"], [ANSWER, 0.0, "flow"], [ANSWER, 2.0, "set"]]:
			var got: Variant = net._ask(guest, task[0], [Q.ID, task[1]])
			if not got is Dictionary or not got.ok or SideCase.stage_of(farm, Q.ID) != task[2]:
				return "Marit stopped at " + str(task)
		if not reloaded(farm, Q.ID) or GameClock.elapsed_days != today:
			return "Priming did not round-trip or took time."
		for height: float in [0.0, 2.0, 1.0]:
			var tried: Variant = net._ask(guest, ANSWER, [Q.ID, height])
			if not tried is Dictionary or not tried.ok or farm.side_state[Q.ID].value != height:
				return "Trying a height failed."
			var expected := height == 1.0
			var got: Variant = net._ask(guest, ANSWER, [Q.ID, Q.CONFIRM + height])
			if not got is Dictionary or got.ok != expected:
				return "The wrong amount of bait water was accepted."
		if not is_equal_approx(GameClock.elapsed_days - today, 2.0 * SideCase.WRONG_DAYS):
			return "The two wrong settings should cost two hours."
		if not paid(farm, Q.ID, xp + 70, credits, who):
			return "The siphon did not pay once."
		var again: Variant = net._ask(guest, ANSWER, [Q.ID, 2.0])
		return "" if again is Dictionary and again.ok and paid(farm, Q.ID, xp + 70, credits, who) else "The tanks did not stay playable.")

func test_the_hub_stops_keep_clear_of_rover_routes_and_other_keys() -> String:
	var crawls := {
		AquiferDepth.ZONE: [AquiferCrawl.hub_position()],
		MineDepth.ZONE: [MineCrawl.hub_position(), VentMaze.hub_position()],
		IceDepth.ZONE: [IceCrawl.hub_position()],
	}
	for zone: String in TunnelBench.JOBS:
		var id: String = TunnelBench.JOBS[zone]
		var at := TunnelBench.stop(id)
		var reach: float = TunnelBench.tune(id).reach_m
		for world: int in [0, 1, 7, 42, 424242]:
			var grid := ZoneDepth.grid_for(0, world, 0, zone)
			var points: Array[Vector3] = ZoneTrails.avoid_points(zone, 0, world, 1)
			points.append(Camp.position(zone))
			points.append_array(crawls[zone])
			for spot: Vector3 in points:
				if at.distance_to(spot) <= reach + ZoneDepth.REACH_M:
					return id + " overlaps the reach of " + str(spot)
			for route: Array in ZoneTrails.routes(zone, 0, world, 1):
				for i: int in range(1, route.size()):
					if at.distance_to(Geometry3D.get_closest_point_to_segment(at, route[i - 1], route[i])) < reach + TunnelRock.ROVER_HALF_M.x:
						return id + " is in a rover lane."
			# A bench may lean on a wall, but there has to be room to walk up to it.
			if not TunnelRock.holds_in(grid, at):
				return id + " can't be reached on foot."
			var open := range(16).filter(func(i: int) -> bool:
				return TunnelRock.holds_in(grid, at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * reach))
			if open.size() < 9:
				return id + " has walls or water on most sides."
	return ""

func test_each_painted_station_opens_and_leaves_tow_available() -> String:
	var window := (Engine.get_main_loop() as SceneTree).root
	var old_zone := ZoneDepth.local_zone
	var old_depth := ZoneDepth.local_depth
	var old_layout := ZoneDepth.local_layout
	var old_walkers := CoopWalkers.in_zone.duplicate(true)
	var state := preload("res://tests/test_planboard_kestrel_ui.gd").new()
	var result: String = await state._with_state(func() -> String:
		var scenes := {AquiferDepth.ZONE: SceneSwitcher.AQUIFER_SCENE, MineDepth.ZONE: SceneSwitcher.MINE_SCENE,
			IceDepth.ZONE: SceneSwitcher.ICE_SCENE}
		CoopWalkers.in_zone.clear()
		for zone: String in scenes:
			var id: String = TunnelBench.JOBS[zone]
			offer(GameState, zone, 20)
			GameState.rover_zone = zone
			GameState.rover_depth = 0
			GameState.rover_lent = true
			GameState.player_places[GameState.local_player_id] = [zone, 0]
			ZoneDepth.set_local(0, {}, zone)
			var hub: Node = load(scenes[zone]).instantiate()
			window.add_child(hub)
			hub._rover.global_position = TunnelBench.stop(id)
			var tank: String = GameState._tank_id(hub._rover.rover_id)
			GameState.rover_fuel[tank] = 1.0
			for frame: int in 4:
				await window.get_tree().process_frame
			var problem := ""
			if hub.verb_target().get("verb", "") != TunnelBench.line(id, "talk"):
				problem = id + " has no talk prompt."
			else:
				var press := InputEventAction.new()
				press.action = &"interact"
				press.pressed = true
				hub._unhandled_input(press)
				var page := hub.get_child(-1) as SideCardUI
				if page == null or page.quest != id:
					problem = id + " did not open its side card from the prompt."
				else:
					page.free()
				GameState.rover_fuel[tank] = 0.0
				await window.get_tree().process_frame
				if not str(hub.verb_target().get("verb", "")).begins_with(hub.VERB_TOW):
					problem = id + " covered the tow."
			hub.free()
			if problem != "":
				return problem
		return "")
	CoopWalkers.in_zone = old_walkers
	ZoneDepth.set_local(old_depth, old_layout, old_zone)
	return result
