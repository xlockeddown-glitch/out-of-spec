extends "res://tests/coop_net.gd"
## Slice 320: a friend in an on-foot area is shown there, not on the farm.

const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const GUEST_ID: String = "player_2"

# Use the in-memory transport with the production session encoder, decoder and rate limiter.
const PeerSession = preload("res://tests/test_coop_any_peer.gd").FakeSession

func _new_session() -> Node:
	return PeerSession.new()


func _guest(host: Node) -> Node:
	var session := _session()
	session.to = host
	session.id = 100 + _sessions.size()
	session.join("walk area")
	_until(func() -> bool: return _got(session, "joined"))
	return session


var _made: Array[Node] = []


func _walkers(session: Node) -> Node:
	var state: Node = session.commands.state
	var rovers: Node = RoversScript.new()
	rovers.start(session, state)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, state, rovers)
	session.commands.walkers = walkers
	_made.append_array([walkers, rovers])
	return walkers


func _end_with(problem: String) -> String:
	for node: Node in _made:
		node.free()
	_made.clear()
	CoopWalkers.forget()
	return _finish(problem)


func test_a_player_in_an_area_has_a_pose_there_only() -> String:
	var walkers: Node = _walkers(_session())
	walkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.5, 2.0])
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("enter_area must mark the player.")
	if not walkers.area_poses(MineCrawl.ID).has(GUEST_ID) or walkers.area_poses("elsewhere").has(GUEST_ID):
		return _end_with("The pose belongs to its own area.")
	walkers._on_rover_place()
	if not walkers.is_in_area(GUEST_ID):
		return _end_with("A rover move must not pull a friend out of an area.")
	walkers.leave_area(GUEST_ID)
	if walkers.is_in_area(GUEST_ID) or not walkers.area_poses(MineCrawl.ID).is_empty():
		return _end_with("leave_area must clear it.")
	return _end_with("")


func test_the_host_hears_a_guest_walking_in_an_area() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	var theirs: Node = _walkers(guest)
	var observer := _walkers(_guest(host))
	var area := WalkArea.get_area(MineCrawl.ID)
	var cache := area.cell_to_world(area.caches[0].cell)
	var lever := area.cell_to_world(area.levers[0].cell)
	var commands: Node = host.commands
	for action: StringName in [&"pull_walk_lever", &"loot_walk_cache"]:
		var target := "l0" if action == &"pull_walk_lever" else "c0"
		if commands.execute(GUEST_ID, action, [area.id, target]) != "You are outside that area.":
			return _end_with("A guest outside the area used " + target)
	var now := Time.get_ticks_msec()
	var spawn := area.cell_to_world(area.spawn_cell)
	theirs.area_moved("unregistered", cache, 0.0, 0.0, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host accepted an unknown area.")
	# Not at the mine, or entering away from the start: refused.
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest not at the mine hatch into the area.")
	mine.farm.player_places[GUEST_ID] = ["colony_mine", 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest with the rover far from the hatch in.")
	var hatch := MineCrawl.hub_position()
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 25)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("The host let a guest enter the area at the cache.")
	theirs.area_moved(area.id, spawn, 0.0, 6.4, now + 50)
	host.poll()
	if not mine.is_in_area(GUEST_ID, area.id):
		return _end_with("The host missed a running guest entering the area.")
	if commands.execute(GUEST_ID, &"loot_walk_cache", [area.id, "c0"]) != "The path is blocked.":
		return _end_with("The guest looted a fresh cache through the closed door.")
	if commands.execute(GUEST_ID, &"pull_walk_lever", [area.id, "l0"]) != "Too far.":
		return _end_with("The guest pulled a distant lever.")
	# The host counts real time between packets: a jump to the cache at once is refused.
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 100)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose) != spawn:
		return _end_with("The host took an area jump faster than the limit.")
	mine._area_at[GUEST_ID] -= 10000
	theirs.area_moved(area.id, lever, 0.0, 6.4, now + 150)
	host.poll()
	if commands.execute(GUEST_ID, &"pull_walk_lever", [area.id, "l0"]) != "":
		return _end_with("The guest could not pull the nearby lever.")
	mine._area_at[GUEST_ID] -= 10000
	theirs.area_moved(area.id, cache, 0.0, 6.4, now + 200)
	host.poll()
	if commands.execute(GUEST_ID, &"loot_walk_cache", [area.id, "c0"]) != "":
		return _end_with("The guest could not loot the accessible cache.")
	mine.area_moved(area.id, lever, 0.0, 0.0)
	mine.tick(now + 150)
	if not _until(func() -> bool: return observer.is_in_area(GUEST_ID) and observer.is_in_area(mine.farm.local_player_id)):
		return _end_with("Another guest missed the host or guest area pose.")
	if observer.spot(observer.area_poses(area.id)[GUEST_ID]) != cache or observer.is_out(GUEST_ID):
		return _end_with("The observer put the guest in the wrong place.")
	var before: int = guest._peer.sent_modes.size()
	for frame: int in 600:
		theirs.area_moved(area.id, cache + Vector3.RIGHT * sin(frame * 0.01), 0.0, 1.0, now + 200 + frame * 5)
	var count: int = guest._peer.sent_modes.size() - before
	if count != 59:
		return _end_with("Expected 59 movement packets in three seconds, got %d." % count)
	host.poll()
	theirs.leave_area(theirs.farm.local_player_id)
	host.poll()
	mine.tick(now + 3200)
	if not _until(func() -> bool: return not observer.is_in_area(GUEST_ID) and not mine.is_in_area(GUEST_ID)):
		return _end_with("The exit did not propagate.")
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 3300)
	host.poll()
	if not mine.is_in_area(GUEST_ID):
		return _end_with("The guest could not re-enter.")
	mine.tick(Time.get_ticks_msec() + mine.SILENT_MS + 1)
	return _end_with("" if not mine.is_in_area(GUEST_ID) else "A silent guest stayed in the area.")


## The area pose (six values) must not open a way around the farm's own checks.
func test_farm_ground_and_distance_checks_still_hold() -> String:
	var host: Node = _host()
	var mine: Node = _walkers(host)
	var guest: Node = _guest(host)
	_walkers(guest)
	var dug: Dictionary = mine.farm.dug
	var at := Vector2(4.0, 4.0)
	var start: Array = [at.x, Terrain.height(at, dug), at.y, 0.0, 0.0]
	mine.out[GUEST_ID] = start
	var now: int = Time.get_ticks_msec()
	var far := Vector2(at.x + CoopWalkers.BURST_M + 10.0, at.y)
	mine._on_walked(GUEST_ID, [far.x, Terrain.height(far, dug), far.y, 0.0, 1.0], now)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose past the burst distance must be refused.")
	var near := Vector2(at.x + 1.0, at.y)
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug) + CoopWalkers.HEIGHT_M + 1.0, near.y, 0.0, 1.0], now + 100)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose off the ground must be refused.")
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, CoopWalkers.BURST_MPS + 1.0], now + 200)
	if mine.out[GUEST_ID] != start:
		return _end_with("A farm pose faster than the farm limit must be refused.")
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, 1.0], now + 300)
	if mine.spot(mine.out[GUEST_ID]).distance_to(Vector3(near.x, Terrain.height(near, dug), near.y)) > 0.01:
		return _end_with("A good farm pose must still be taken.")
	if mine.is_sane(mine.out[GUEST_ID] + [MineCrawl.ID]):
		return _end_with("is_sane must not pass an area pose as a farm pose.")
	mine._on_walked(GUEST_ID, [1.0, 0.0, 1.0, 0.0, CoopWalkers.AREA_MAX_MPS + 1.0, MineCrawl.ID], now + 400)
	if mine.is_in_area(GUEST_ID):
		return _end_with("An area pose faster than the area limit must be refused.")
	var spawn: Vector3 = WalkArea.get_area(MineCrawl.ID).cell_to_world(WalkArea.get_area(MineCrawl.ID).spawn_cell)
	var before: Array = mine.out[GUEST_ID]
	mine._on_walked(GUEST_ID, [spawn.x, spawn.y, spawn.z, 0.0, 1.0, MineCrawl.ID], now + 450)
	if mine.is_in_area(GUEST_ID) or not mine.is_out(GUEST_ID) or mine.out[GUEST_ID] != before:
		return _end_with("A farm walker's area pose far from the hatch must not clear its on-foot state.")
	mine.out.erase(GUEST_ID)
	mine._on_walked(GUEST_ID, [near.x, Terrain.height(near, dug), near.y, 0.0, 1.0], now + 500)
	if mine.is_out(GUEST_ID):
		return _end_with("A farm pose from a guest that is not out must be ignored.")
	return _end_with("")


func test_the_scene_shows_a_friend_in_the_area() -> String:
	WalkAreaScene.begin(MineCrawl.ID, Transform3D.IDENTITY)
	var scene: WalkAreaScene = (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	CoopWalkers.enter_area(GUEST_ID, MineCrawl.ID, [3.0, 0.0, 4.0, 0.0, 0.0])
	scene._show_friends(0.1)
	var problem: String = ""
	if not scene.friends.has(GUEST_ID):
		problem = "A friend in the area must be shown."
	elif (scene.friends[GUEST_ID] as Node3D).position.distance_to(Vector3(3.0, 0.0, 4.0)) > 0.1:
		problem = "The friend must stand at their pose."
	if problem == "":
		CoopWalkers.leave_area(GUEST_ID)
		scene._show_friends(0.1)
		if not scene.friends.is_empty():
			problem = "A friend who left must go."
	scene.free()
	CoopWalkers.forget()
	return problem


func test_guest_enters_both_service_hatches_and_operates_nearby_pieces() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var guest := _guest(host)
	var theirs := _walkers(guest)
	var now := Time.get_ticks_msec()
	for factory in [LavaCrawl, AquiferCrawl]:
		var area: WalkArea = factory.build()
		var hatch: Vector3 = factory.hub_position()
		mine.farm.player_places[GUEST_ID] = [area.hub_zone, 0]
		mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]
		theirs.area_moved(area.id, area.cell_to_world(area.spawn_cell), 0.0, 0.0, now)
		host.poll()
		if not mine.is_in_area(GUEST_ID, area.id):
			return _end_with("Host refused the guest at " + area.hub_zone)
		if host.commands.execute(GUEST_ID, &"use_walk_piece", [area.id, area.pieces[0].id, ""]) != "Too far.":
			return _end_with("Guest operated a distant mechanism.")
		if area.id == AquiferCrawl.ID:
			mine._area_at[GUEST_ID] -= 10000
			theirs.area_moved(area.id, area.cell_to_world(area.pieces[0].cell), 0, 0, now + 100)
			host.poll()
			if host.commands.execute(GUEST_ID, &"use_walk_piece", [area.id, "inlet", ""]) != "":
				return _end_with("Guest could not turn the nearby inlet.")
		theirs.leave_area(theirs.farm.local_player_id)
		host.poll()
		now += 1000
	return _end_with("")


func _hatch_ready(mine: Node, area: WalkArea, now: int) -> void:
	var hatch: Vector3 = AquiferCrawl.hub_position() if area.id == AquiferCrawl.ID else LavaCrawl.hub_position()
	mine.farm.player_places[GUEST_ID] = [area.hub_zone, 0]
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[hatch.x, hatch.y, hatch.z, 0.0, 0.0, true], now]


func test_guest_entry_is_refused_unless_every_condition_holds() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var theirs := _walkers(_guest(host))
	var area: WalkArea = AquiferCrawl.build()
	var spawn := area.cell_to_world(area.spawn_cell)
	var now := Time.get_ticks_msec()
	_hatch_ready(mine, area, now)
	mine.farm.player_places[GUEST_ID] = ["colony_mine", 0]  # wrong zone
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest in the wrong zone got in.")
	mine.farm.player_places[GUEST_ID] = [area.hub_zone, 1]  # below the hub
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 200)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest below the hub got in.")
	_hatch_ready(mine, area, now)
	mine.rovers._poses[GameState.TUNNEL_ROVER] = [[0.0, 0.0, 0.0, 0.0, 0.0, true], now]  # rover away
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 400)
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest with the rover away from the hatch got in.")
	_hatch_ready(mine, area, now)
	theirs._sent_at = -100000
	theirs.area_moved(area.id, area.cell_to_world(Vector2i(10, 3)), 0.0, 0.0, now + 600)  # not at the spawn
	host.poll()
	if mine.is_in_area(GUEST_ID):
		return _end_with("A guest entering away from the spawn got in.")
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 800)
	host.poll()
	return _end_with("" if mine.is_in_area(GUEST_ID, area.id) else "A guest meeting every condition was refused.")


func test_the_falls_exemption_holds_only_near_the_spawn() -> String:
	var host: Node = _host()
	var mine := _walkers(host)
	var theirs := _walkers(_guest(host))
	var area: WalkArea = AquiferCrawl.build()
	var spawn := area.cell_to_world(area.spawn_cell)
	var ledge := area.cell_to_world(Vector2i(6, 2))
	var now := Time.get_ticks_msec()
	_hatch_ready(mine, area, now)
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now)
	host.poll()
	if not mine.is_in_area(GUEST_ID, area.id):
		return _end_with("The guest could not enter.")
	mine.in_area[GUEST_ID].pose = [ledge.x, ledge.y, ledge.z, 0.0, 0.0]
	mine._area_at[GUEST_ID] = now + 200
	theirs._sent_at = -100000
	theirs.area_moved(area.id, spawn, 0.0, 0.0, now + 250)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose).distance_to(spawn) > 0.01:
		return _end_with("A fall from the ledge back to the spawn was refused.")
	mine.in_area[GUEST_ID].pose = [ledge.x, ledge.y, ledge.z, 0.0, 0.0]
	mine._area_at[GUEST_ID] = now + 400
	theirs._sent_at = -100000
	theirs.area_moved(area.id, area.cell_to_world(Vector2i(10, 3)), 0.0, 0.0, now + 450)
	host.poll()
	if mine.spot(mine.in_area[GUEST_ID].pose).distance_to(ledge) > 0.01:
		return _end_with("A jump from the ledge to somewhere else was taken.")
	return _end_with("")
