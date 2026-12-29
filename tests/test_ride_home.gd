extends RefCounted
## Driving the farm's rover out of a cave takes everyone aboard home (GameState._riders_out, and
## each screen's own basalt_tunnels._ride_home): a friend on another floor is never left recorded
## below. One on foot in a crawlspace or asleep at the camp stays, is warned at 00:00 and is
## carried out free at 02:00.

const GameStateScript := preload("res://scripts/autoload/GameState.gd")
const HOME: Vector3 = Vector3(3.0, 0.0, 3.0)
const ZONES: Array[String] = ["lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves", "valles_marineris", "olympus_caves", "polar_caps"]

const CRAWLS: Dictionary = {
	"lava_tubes": LavaCrawl.ID, "flooded_aquifer": AquiferCrawl.ID, "colony_mine": MineCrawl.ID, "ice_caves": IceCrawl.ID,
	"valles_marineris": VallesCrawl.ID, "olympus_caves": OlympusCrawl.ID, "polar_caps": PolarCrawl.ID,
}


class _NoBeds:
	extends RefCounted
	var in_bed: Array[String] = []

	func recall_to_bed(player_id: String) -> void:
		in_bed.append(player_id)

	func get_up(player_id: String) -> void:
		in_bed.erase(player_id)


class _Walkers:
	extends "res://scripts/autoload/CoopWalkers.gd"

	func _init() -> void:
		set_process(false)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## `driver` has the farm's rover on the way out of `zone`; the players in `at` are recorded where it says.
func _below(zone: String, driver: String, at: Dictionary) -> GameStateScript:
	var gs := GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.credits = 500
	gs.crystal_ore = 9
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, HOME)
	gs.zones_unlocked.append(zone)
	gs.rover_zone = zone
	gs.rover_lent = true
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, gs.TUNNEL_EXIT)
	gs._ore_at_entry = 0
	gs.walkers_node = _Walkers.new()
	gs.recall_beds = _NoBeds.new()
	gs.recall_in_tunnels = func() -> bool: return false
	gs.player_places[driver] = [zone, 0]
	gs._trip_players[driver] = true
	for who: String in at:
		gs.player_places[who] = at[who]
		if at[who][0] == zone:
			gs._trip_players[who] = true
	return gs


func _free(gs: GameStateScript, problems: Array[String]) -> String:
	gs.walkers_node.free()
	gs.free()
	return "\n".join(problems)


func _at(hour: float, body: Callable) -> void:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = TunnelRecall.at_hour(1, hour)
	body.call()
	GameClock.elapsed_days = held


func _drive_out(gs: GameStateScript, zone: String, driver: String) -> String:
	var answer: Array[String] = [""]
	_at(20.0, func() -> void: answer[0] = gs._move_rover(zone, false, driver))
	return answer[0]


func _lines(gs: GameStateScript) -> Array:
	return (gs.phone_log as Array).filter(func(line: String) -> bool: return line.contains("rode home"))


func test_a_friend_a_floor_below_rides_home_in_every_cave() -> String:
	var problems: Array[String] = []
	for zone: String in ZONES:
		for driver: String in ["player_1", "player_2"]:
			var friend: String = "player_2" if driver == "player_1" else "player_1"
			var gs: GameStateScript = _below(zone, driver, { friend: [zone, 1], "player_3": [zone, 0] })
			var refused: String = _drive_out(gs, zone, driver)
			if refused != "":
				problems.append("%s: %s could not drive out: %s" % [zone, driver, refused])
			for who: String in [driver, friend, "player_3"]:
				if gs.place_of(who) != ZonePresence.FARM or gs.depth_of(who) != 0:
					problems.append("%s: %s is recorded at %s %d after %s drove out" % [zone, who, gs.place_of(who), gs.depth_of(who), driver])
			if not gs._guests_below().is_empty() or not gs._trip_players.is_empty():
				problems.append("%s: still below %s, still on the trip %s" % [zone, gs._guests_below(), gs._trip_players])
			if _lines(gs).size() != 2:
				problems.append("%s: one line for each who rode along: %s" % [zone, gs.phone_log])
			_free(gs, [])
	return "\n".join(problems)


func test_nobody_pays_for_the_ride_and_the_night_leaves_them_alone() -> String:
	var gs: GameStateScript = _below("lava_tubes", "player_1", { "player_2": ["lava_tubes", 1] })
	var told: Array = []
	gs.recall_told = func(who: String, step: String) -> void: told.append([who, step])
	_drive_out(gs, "lava_tubes", "player_1")
	_at(0.5, gs._tick_recall)
	_at(2.0, gs._tick_recall)
	var problems: Array[String] = []
	if gs.credits != 500 or gs.crystal_ore != 9:
		problems.append("The ride is free: %d CR of 500, %d ore of 9" % [gs.credits, gs.crystal_ore])
	if not told.is_empty() or not gs.recall_beds.in_bed.is_empty():
		problems.append("Home already: no warning and no recall: %s, %s" % [told, gs.recall_beds.in_bed])
	return _free(gs, problems)


func test_one_on_the_way_in_is_not_left_there() -> String:
	var gs: GameStateScript = _below("ice_caves", "player_1", { "player_2": [ZonePresence.DOME, 0], "player_3": [ZonePresence.DOME, 0], "player_4": [Shuttle.PHOBOS, 0] })
	gs._trip_players["player_3"] = true
	gs._in_transit["player_2"] = ["ice_caves", 0]
	gs._in_transit["player_5"] = ["ice_caves", 0]  # joined a moment ago: no place yet
	_drive_out(gs, "ice_caves", "player_1")
	var problems: Array[String] = []
	if not gs._in_transit.is_empty() or gs.place_of("player_2") != ZonePresence.FARM:
		problems.append("In the fade when the rover left: %s, %s" % [gs._in_transit, gs.place_of("player_2")])
	if gs.place_of("player_3") != ZonePresence.DOME or _lines(gs).size() != 2:
		problems.append("A friend in the dome stays there, unsaid: %s, %s" % [gs.place_of("player_3"), _lines(gs)])
	if gs.place_of("player_4") != Shuttle.PHOBOS or gs._left_below.has("player_4"):
		problems.append("A friend on a moon came by shuttle and is not touched: %s, %s" % [gs.place_of("player_4"), gs._left_below])
	return _free(gs, problems)


func test_the_cold_and_the_bad_air_end_with_the_ride() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _below("ice_caves", "player_1", { "player_2": ["ice_caves", 1] })
	gs.cold_since["player_2"] = TunnelRecall.at_hour(1, 19.0)
	_drive_out(gs, "ice_caves", "player_1")
	if gs.cold_since.has("player_2"):
		problems.append("The cold clock runs on at home: %s" % gs.cold_since)
	_free(gs, [])
	gs = _below("colony_mine", "player_1", { "player_2": ["colony_mine", 1] })
	gs.bad_air_until["player_2"] = 5.0
	_drive_out(gs, "colony_mine", "player_1")
	if gs.bad_air_until.has("player_2"):
		problems.append("The mine's bad air follows them home: %s" % gs.bad_air_until)
	return _free(gs, problems)


func test_one_in_a_crawlspace_or_asleep_at_the_camp_stays_and_pays_nothing() -> String:
	var zone: String = "lava_tubes"
	var gs: GameStateScript = _below(zone, "player_1", { "player_2": [zone, 0], "player_3": [zone, 0] })
	var told: Array = []
	gs.recall_told = func(who: String, step: String) -> void: told.append([who, step])
	gs.walkers_node.in_area["player_2"] = { "area": LavaCrawl.ID, "pose": [0.0, 0.0, 0.0, 0.0, 0.0] }
	gs._campers["player_3"] = true
	gs.recall_beds.in_bed.append("player_3")
	_drive_out(gs, zone, "player_1")
	var problems: Array[String] = []
	if gs.place_of("player_2") != zone or gs.place_of("player_3") != zone or not _lines(gs).is_empty():
		problems.append("Both stay below: %s, %s, %s" % [gs.place_of("player_2"), gs.place_of("player_3"), _lines(gs)])
	_at(0.5, gs._tick_recall)
	if told != [["player_2", TunnelRecall.WARN]]:
		problems.append("The one awake is warned at 00:00, the sleeper is not: %s" % [told])
	_at(2.0, gs._tick_recall)
	if gs.place_of("player_2") != ZonePresence.FARM or not "player_2" in gs.recall_beds.in_bed:
		problems.append("At 02:00 they are carried home to bed: %s, %s" % [gs.place_of("player_2"), gs.recall_beds.in_bed])
	if gs.credits != 500 or gs.crystal_ore != 9:
		problems.append("Their rover was driven off, so it is free: %d CR of 500, %d ore of 9" % [gs.credits, gs.crystal_ore])
	return _free(gs, problems)


func test_the_free_recall_ends_when_a_rover_comes_or_they_leave() -> String:
	var zone: String = "lava_tubes"
	var problems: Array[String] = []
	for case: String in ["a rover comes", "home and back"]:
		var gs: GameStateScript = _below(zone, "player_1", { "player_2": [zone, 0] })
		gs.walkers_node.in_area["player_2"] = { "area": LavaCrawl.ID, "pose": [0.0, 0.0, 0.0, 0.0, 0.0] }
		_drive_out(gs, zone, "player_1")
		if case == "home and back":
			gs._set_place("player_2", ZonePresence.FARM, 0)
			gs._set_place("player_2", zone, 0)
		else:
			gs.rover_zone = zone
			gs.rover_lent = true
		_at(2.0, gs._tick_recall)
		if gs.credits != 450:
			problems.append("%s: an ordinary recall costs 50 CR: %d of 500 left" % [case, gs.credits])
		_free(gs, [])
	return "\n".join(problems)


func test_a_recall_with_the_rover_still_below_costs_as_before() -> String:
	var gs: GameStateScript = _below("lava_tubes", "player_2", { "player_3": ["lava_tubes", 0] })
	_at(2.0, gs._tick_recall)
	return _free(gs, [] as Array[String] if gs.credits == 400 else ["Two carried out pay 100 CR: %d of 500 left" % gs.credits] as Array[String])


# --- The friend's own screen ------------------------------------------------------------

var _held: Dictionary = {}
var _went: Array[String] = []


## A guest's screen in `zone` at `depth`, with the rover there.
func _open(zone: String, depth: int) -> Node:
	_held = {
		"save": SaveGame.snapshot(), "paused": GameClock.paused, "outside": SceneSwitcher.outside, "guest": FarmCommands.guest,
		"layout": [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone],
		"arrival": [ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from], "hook": SceneSwitcher.swap_hook, "scene": _tree().current_scene,
		"walk": [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, WalkAreaScene.parked_on_entry], "player": GameState.local_player_id,
		"bed": CoopBeds.in_bed.duplicate(),
	}
	_went.clear()
	SceneSwitcher.swap_hook = func(path: String) -> void: _went.append(path)
	GameClock.paused = true
	GameClock.elapsed_days = 0.0
	ZoneDepth.arrive_pending = false
	GameState.new_farm()
	GameState.set_world_seed(0)
	GameState.rover_zone = zone
	GameState.rover_lent = true
	GameState.rover_depth = depth
	GameState.player_places[GameState.local_player_id] = [zone, depth]
	return await _scene(zone, depth)


func _scene(zone: String, depth: int) -> Node:
	GameState.rover_transforms[GameState.TUNNEL_ROVER] = ZoneDepth.rebuild_pose(null, depth, GameState.world_seed, GameClock.get_day_index(), zone)
	var scene: Node = _mount(zone)
	await _tree().physics_frame
	await _tree().process_frame
	return scene


## Inspect the landing before a frame of following or parking can hide a bad pose.
func _mount(zone: String) -> Node:
	ZoneDepth.follow(GameState.rover_depth, GameState.world_seed, GameClock.get_day_index(), zone, GameState.basalt_cleared)
	var scene: Node = (load(SceneSwitcher.scene_for_zone(zone)) as PackedScene).instantiate()
	_tree().root.add_child(scene)
	_tree().current_scene = scene
	return scene


func _close(scene: Node) -> void:
	if is_instance_valid(scene):
		scene.free()
	_tree().current_scene = _held["scene"]
	FarmCommands.guest = _held["guest"]
	GameState.local_player_id = _held["player"]
	CoopWalkers.forget()
	SaveGame.restore(_held["save"])
	GameClock.paused = _held["paused"]
	SceneSwitcher.outside = _held["outside"]
	SceneSwitcher.swap_hook = _held["hook"]
	WalkAreaScene.area_id = _held["walk"][0]
	WalkAreaScene.arrive_cell = _held["walk"][1]
	WalkAreaScene.parked_on_entry = _held["walk"][2]
	CoopBeds.in_bed.assign(_held["bed"])
	ZoneDepth.set_local(_held["layout"][0], _held["layout"][1], _held["layout"][2])
	ZoneDepth.arrive_at = _held["arrival"][0]
	ZoneDepth.arrive_pending = _held["arrival"][1]
	ZoneDepth.arrive_from = _held["arrival"][2]


## What a friend's screen hears when the farm's rover drives out.
func _rover_leaves() -> void:
	GameState.rover_depth = 0
	GameState.rover_zone = ""
	GameState.rover_place_changed.emit()


func _frames(count: int = 3) -> void:
	for index: int in count:
		await _tree().process_frame


func _crawl_in(mine: ColonyMine) -> WalkAreaScene:
	mine._rover.global_position = MineCrawl.hub_position()
	mine._prepare_crawl()
	mine.free()
	var crawl := WalkAreaScene.new()
	crawl.area = WalkArea.get_area(MineCrawl.ID)
	crawl.change_scene = func(path: String) -> void: _went.append(path)
	return crawl


func test_a_friend_joins_mid_crawl_and_finds_the_rover_at_the_hatch() -> String:
	return await _host_crawl("joins")


func test_the_rover_stays_beside_a_friend_when_nobody_drives() -> String:
	return await _host_crawl("stands beside it")


func test_a_friend_drives_then_leaves_before_the_host_climbs_out() -> String:
	return await _host_crawl("drives then leaves")


func _host_crawl(visit: String) -> String:
	var mine: ColonyMine = await _open(MineDepth.ZONE, 0)
	var held_session: Node = CoopRovers.session
	var host := preload("res://scripts/autoload/CoopSession.gd").new()
	host._hosting = true
	host.players.append(GameState.local_player_id)
	CoopRovers.session = host
	var id: String = GameState.TUNNEL_ROVER
	var friend: String = "player_2"
	var hatch := Transform3D(Basis(Vector3.UP, 0.5), MineCrawl.hub_position())
	var expected: Transform3D = hatch
	var now: int = Time.get_ticks_msec()
	var problem: String = ""
	if visit != "joins":
		host.players.append(friend)
		GameState.player_places[friend] = [MineDepth.ZONE, 0]
	mine._rover.global_transform = hatch
	CoopRovers.moved(id, hatch, 0.0, true, now)
	if visit == "stands beside it":
		problem = CoopWalkers._get_out_in_zone(friend, MineDepth.ZONE, hatch.origin.x + 1.0, hatch.origin.z, now)
	var crawl: WalkAreaScene = _crawl_in(mine)
	if visit == "joins":
		host.players.append(friend)
	elif visit == "drives then leaves":
		expected.origin.x += 1.0
		CoopRovers._on_driven(friend, id, [expected.origin.x, expected.origin.y, expected.origin.z, 0.5, 0.0, true, GameState.rover_epoch], now)
		CoopRovers._on_left(friend)
		host.players.erase(friend)
	# Long enough since the last local drive to seed a joining friend's pose from parking.
	CoopRovers.tick(now + CoopRovers.STILL_MS)
	if visit == "joins" and CoopRovers.told_pose(id) == null:
		problem = "The host must have a pose to send the joining friend."
	if not CoopRovers.place(id).is_equal_approx(expected) or not GameState.parked_rover_transform(id).is_equal_approx(expected):
		problem = "The shared and parked rover must agree during the crawl."
	crawl.leave()
	crawl.free()
	mine = _mount(MineDepth.ZONE) as ColonyMine
	if not mine._rover.global_transform.is_equal_approx(expected) or not CoopRovers.place(id).is_equal_approx(expected):
		problem = "Climbing out moved the rover."
	if visit == "stands beside it" and not CoopWalkers.beside_rover(friend):
		problem = "The friend must still be on foot beside the rover."
	var saved: Transform3D = SaveGame.snapshot()["farm"]["rover_transforms"][id]
	if not saved.is_equal_approx(expected):
		problem = "Saving moved the rover."
	CoopRovers.session = held_session
	host.free()
	_close(mine)
	return problem


func test_a_trip_on_foot_parks_nothing_at_the_crawl() -> String:
	var hub: Node = await _open(ZoneDepth.ZONE, 0)
	GameState.rover_lent = false
	GameState.trip_on_foot = true
	var before: Dictionary = GameState.rover_transforms.duplicate()
	var hatch: Vector3 = LavaCrawl.hub_position()
	CoopWalkers.went_out(hatch.x, hatch.z)
	hub._rover.global_position = GameState.TUNNEL_EXIT
	hub._begin_crawl(LavaCrawl.ID)
	hub.free()
	var ok: bool = GameState.rover_transforms == before and ZoneDepth.arrive_at.origin == hatch
	_close(null)
	return "" if ok else "A walking trip must remember the walker and park nothing."


func test_a_drive_during_the_crawl_wins_on_both_screens_and_in_the_save() -> String:
	var problems: Array[String] = []
	var id: String = GameState.TUNNEL_ROVER
	var moved := Transform3D(Basis(Vector3.UP, 0.5), GameState.TUNNEL_EXIT)
	for guest: bool in [false, true]:
		var mine: ColonyMine = await _open(MineDepth.ZONE, 0)
		FarmCommands.guest = guest
		var crawl: WalkAreaScene = _crawl_in(mine)
		if guest:
			# The pose can arrive before the next farm snapshot.
			CoopRovers._on_told(id, "", [moved.origin.x, moved.origin.y, moved.origin.z, 0.5, 0.0, true, GameState.rover_epoch])
		else:
			GameState.park_rover(id, moved)
		crawl.leave()
		crawl.free()
		mine = _mount(MineDepth.ZONE) as ColonyMine
		if _went != [SceneSwitcher.MINE_SCENE] or not mine._rover.global_transform.is_equal_approx(moved):
			problems.append("Guest %s: the hatch undid the drive to the exit." % guest)
		if not guest and SaveGame.snapshot()["farm"]["rover_transforms"][id] != moved:
			problems.append("Saving parked the rover back at the hatch.")
		_close(mine)
	return "\n".join(problems)


func test_a_hatch_return_uses_the_new_depths_floor() -> String:
	var mine: ColonyMine = await _open(MineDepth.ZONE, 0)
	var crawl: WalkAreaScene = _crawl_in(mine)
	GameState._move_rover_to(1, ZoneDepth.start_transform())
	FarmCommands.guest = true
	crawl.leave()
	crawl.free()
	mine = _mount(MineDepth.ZONE) as ColonyMine
	var grid: PackedStringArray = TunnelRock.grid()
	var ok: bool = mine._built_depth == 1 and not TunnelRock.holds_in(grid, MineCrawl.hub_position()) and TunnelRock.holds_in(grid, mine._rover.global_position)
	_close(mine)
	return "" if ok else "The mine hatch put the rover in depth 1 rock."


func test_a_second_trip_before_climbing_out_sends_either_player_home() -> String:
	var problems: Array[String] = []
	for driver: String in ["player_1", "player_2"]:
		var friend: String = "player_2" if driver == "player_1" else "player_1"
		var mine: ColonyMine = await _open(MineDepth.ZONE, 0)
		GameState.player_places[driver] = [MineDepth.ZONE, 0]
		GameState.player_places[friend] = [MineDepth.ZONE, 0]
		GameState.local_player_id = friend
		FarmCommands.guest = friend != GameState.HOST_PLAYER_ID
		var hatch: Vector3 = MineCrawl.hub_position()
		CoopWalkers.went_out(hatch.x, hatch.z)
		if not CoopWalkers.beside_rover(friend):
			problems.append("%s must enter the crawl on foot." % friend)
		var crawl: WalkAreaScene = _crawl_in(mine)
		CoopWalkers.enter_area(friend, MineCrawl.ID)
		GameState.local_player_id = GameState.HOST_PLAYER_ID
		FarmCommands.guest = false
		GameState.park_rover(GameState.TUNNEL_ROVER, Transform3D(Basis.IDENTITY, GameState.TUNNEL_EXIT))
		var refused: String = _drive_out(GameState, MineDepth.ZONE, driver)
		GameState.park_rover(GameState.lender_rover_of(driver), Transform3D(Basis.IDENTITY, GameState.AQUIFER_PAD))
		GameState.zones_unlocked.append(AquiferDepth.ZONE)
		if refused != "" or GameState._move_rover(AquiferDepth.ZONE, true, driver) != "":
			problems.append("%s could not start the second trip." % driver)
		GameState.local_player_id = friend
		FarmCommands.guest = friend != GameState.HOST_PLAYER_ID
		crawl.leave()
		if _went != [SceneSwitcher.FARM_SCENE] or ZoneDepth.arrive_pending or ZoneDepth.arrive_from != "":
			problems.append("%s left the old crawl for %s with a pending hatch: %s" % [friend, _went, ZoneDepth.arrive_pending])
		CoopWalkers.leave_area(friend)
		crawl.free()
		# A later ride back to the same hub must not restore the old walk.
		GameState.rover_zone = MineDepth.ZONE
		GameState.player_places[friend] = [MineDepth.ZONE, 0]
		mine = _mount(MineDepth.ZONE) as ColonyMine
		if mine._on_foot():
			problems.append("%s rode back aboard but appeared at the old hatch." % friend)
		_close(mine)
	return "\n".join(problems)


func test_a_rover_in_the_ice_caves_stays_out_of_the_empty_mine() -> String:
	var mine: ColonyMine = await _open(MineDepth.ZONE, 0)
	var crawl: WalkAreaScene = _crawl_in(mine)
	_rover_leaves()
	crawl.leave()
	crawl.free()
	mine = _mount(MineDepth.ZONE) as ColonyMine
	var id: String = GameState.TUNNEL_ROVER
	GameState.rover_zone = IceDepth.ZONE
	GameState.player_places["player_2"] = [IceDepth.ZONE, 0]
	GameState.park_rover(id, GameState.TUNNEL_START)
	GameState.rover_place_changed.emit()
	var rover: RoverController = mine._rover
	rover.global_position = MineCrawl.hub_position()
	var problems: Array[String] = []
	if rover.visible or rover.away_text() == "" or mine.verb_target().get("verb") != "Go to the farm":
		problems.append("The Ice Caves rover appeared in the mine.")
	if rover.is_local_rover() or rover.live_transform() != null or CoopRovers.moves_here(id, true) or not GameState.can_drive_rover("player_2", id):
		problems.append("Only the friend in the Ice Caves may drive.")
	if SaveGame.snapshot()["farm"]["rover_transforms"][id] != GameState.TUNNEL_START:
		problems.append("The mine parked the Ice Caves rover.")
	_close(mine)
	return "\n".join(problems)


func test_the_friends_screen_follows_the_rover_home_from_every_cave() -> String:
	var problems: Array[String] = []
	for zone: String in ZONES:
		var scene: Node = await _open(zone, 1)
		var before: Array[String] = _went.duplicate()
		_rover_leaves()
		await _frames(5)
		if not before.is_empty() or _went != [SceneSwitcher.FARM_SCENE]:
			problems.append("%s: before %s, after %s" % [zone, before, _went])
		_close(scene)
	return "\n".join(problems)


func test_a_friend_on_foot_in_the_cave_rides_home_too() -> String:
	var scene: Node = await _open("lava_tubes", 0)
	CoopWalkers.went_out(0.0, 4.0)
	await _frames()
	var on_foot: bool = CoopWalkers.is_in_zone(GameState.local_player_id, "lava_tubes")
	_rover_leaves()
	await _frames()
	var problem: String = "" if on_foot and _went == [SceneSwitcher.FARM_SCENE] and not CoopWalkers.is_in_zone(GameState.local_player_id) else "On foot %s, went %s" % [on_foot, _went]
	_close(scene)
	return problem


func test_a_screen_that_opens_after_the_rover_left_goes_home() -> String:
	var scene: Node = await _open("lava_tubes", 1)
	scene.free()
	_rover_leaves()
	scene = await _scene("lava_tubes", 0)
	await _frames()
	var problem: String = "" if _went == [SceneSwitcher.FARM_SCENE] else "A fade was running when the rover left: went %s" % [_went]
	_close(scene)
	return problem


func test_a_sleeper_and_one_from_a_crawlspace_are_not_pulled_home() -> String:
	var problems: Array[String] = []
	var scene: Node = await _open("lava_tubes", 0)
	CoopBeds.set_process(false)  # with no session it empties the beds
	CoopBeds.in_bed.append(GameState.local_player_id)
	_rover_leaves()
	await _frames()
	if not _went.is_empty():
		problems.append("Asleep at the camp: went %s" % [_went])
	CoopBeds.in_bed.erase(GameState.local_player_id)
	await _frames()
	if _went != [SceneSwitcher.FARM_SCENE]:
		problems.append("Up again with no rover there: went %s" % [_went])
	_close(scene)
	CoopBeds.set_process(true)
	# Every cave has a crawlspace; the Polar Caps' is the drill hut, two floors down.
	for zone: String in CRAWLS:
		scene = await _open(zone, 0)
		scene.free()
		_rover_leaves()
		ZoneDepth.arrive_pending = true
		ZoneDepth.arrive_from = CRAWLS[zone]
		scene = await _scene(zone, 0)
		await _frames()
		var verb: Dictionary = scene.call("verb_target")
		if not _went.is_empty() or verb.get("verb") != "Go to the farm":
			problems.append("%s: up from the crawlspace it is their own press: went %s, offered %s" % [zone, _went, verb])
		GameState.rover_zone = zone  # a rover comes for them, and goes again
		GameState.rover_place_changed.emit()
		await _frames()
		_rover_leaves()
		await _frames()
		if _went != [SceneSwitcher.FARM_SCENE]:
			problems.append("%s: aboard the next rover they ride home: went %s" % [zone, _went])
		_close(scene)
	return "\n".join(problems)


func test_a_way_out_of_their_own_is_not_overtaken() -> String:
	var scene: Node = await _open("lava_tubes", 0)
	scene.set("_moving", true)  # the console's way home, to the dome, is being asked
	_rover_leaves()
	await _frames()
	var problem: String = "" if _went.is_empty() else "The dome was asked for, not %s" % [_went]
	scene.set("_moving", false)  # refused: the rover had gone
	await _frames()
	if _went != [SceneSwitcher.FARM_SCENE]:
		problem += " After a refusal: %s" % [_went]
	_close(scene)
	return problem
