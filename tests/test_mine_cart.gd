extends RefCounted
## Mine carts use the farm's old quest and mining books, and the trip's shared ore.

const Stall := preload("res://tests/test_bram_stall.gd")
const Trip := preload("res://tests/test_mines_on_foot.gd")
const Net := preload("res://tests/test_tunnel_walkers.gd")
const Bike := preload("res://tests/test_motorcycle.gd")
const Sync := preload("res://scripts/autoload/CoopSync.gd")
const HOST := "player_1"
const PAL := "player_2"
const CART := BuiltWheels.MINE_CART
const MINE := MineDepth.ZONE
const TRAIL := BuiltWheels.TRAIL
const UNLOAD := &"unload_mine_cart"


func _own(farm: Node, who: String) -> void:
	Bike.new()._own(farm, who, TRAIL)
	farm.built_rides[who][CART] = [0, 0.0]
	farm._give_ride(who, CART)


func _parts(farm: Node, who: String) -> void:
	for id: String in ["the_gate_key", "night_shift_in_the_mine"]:
		Bike.new()._finish_quest(farm, id)
	var counts: Dictionary = farm.action_counts.get_or_add(who, {})
	counts[GameState.MINE_FIND_COUNT] = {"count": 20, "xp": 0}
	counts[GameState.SHORE_COUNT] = {"count": 8, "xp": 0}


func test_hints_and_credit_for_what_the_farm_already_did() -> String:
	var t := Trip.new()
	t._start()
	var farm := t.farm
	var parts: Array = BuiltWheels.RIDES[CART].parts
	if BuiltWheels.progress(farm, HOST, CART).values().max() != 0 or parts.size() != 4:
		return t._end("Expected four missing parts.")
	for part: Dictionary in parts:
		if BuiltWheels.hint(farm, HOST, part) != "Reach lab level 10 for The Gate Key":
			return t._end("Missing first step for " + part.id)
	farm.lab_xp = farm.xp_for_level(10)
	if BuiltWheels.hint(farm, HOST, parts[1]) != "Finish The Gate Key for Bram first":
		return t._end("Finds need the gate.")
	Bike.new()._finish_quest(farm, "the_gate_key")
	if not BuiltWheels.hint(farm, HOST, parts[3]).begins_with("Visit the Colony Mine"):
		return t._end("Night Shift needs a visit.")
	farm._count_quest_action(HOST, "reached_colony_mine")
	for i: int in parts.size():
		if not ["fissures", "finds", "rockfalls", "Camp"][i] in BuiltWheels.hint(farm, HOST, parts[i]):
			return t._end("No directions for " + parts[i].id)
	_parts(farm, PAL)
	if BuiltWheels.progress(farm, PAL, CART) != {"cart_tub": 1, "cart_wheels": 20, "cart_brake": 8, "cart_bars": 1}:
		return t._end("Prior mining did not count.")
	return t._end("" if BuiltWheels.earned(BuiltWheels.progress(farm, HOST, CART), CART) == 2 else "Only the quests are shared.")


func test_build_and_calibrate_solo_and_as_a_guest() -> String:
	var stall := Stall.new()
	return await stall._at_stall(func(ui: BramStallUI) -> String:
		var bay := BramBay.pose().origin
		CoopWalkers.out[PAL] = [bay.x, bay.y, bay.z, 0.0, 0.0]
		var credits: int = GameState.credits
		for who: String in [HOST, PAL]:
			_parts(GameState, who)
			if FarmCommands.execute(who, &"build_ride", [CART]) == "":
				return "Built before the Trail board."
			Bike.new()._own(GameState, who, TRAIL)
			for key: String in [GameState.MINE_FIND_COUNT, GameState.SHORE_COUNT]:
				GameState.action_counts[who][key].count -= 1
				if FarmCommands.execute(who, &"build_ride", [CART]) == "":
					return "Built one short of " + key
				GameState.action_counts[who][key].count += 1
		if not stall._press(ui, "bench") or not stall._press(ui, CART) or not FirstWheels.owns(GameState.rides, HOST, CART):
			return "Bram could not build it."
		if FarmCommands.execute(PAL, &"build_ride", [CART]) != "" or GameState.credits != credits:
			return "Both builds should be free."
		for who: String in [HOST, PAL]:
			if FarmCommands.execute(who, &"build_ride", [CART]) == "" or FarmCommands.execute(who, &"calibrate_ride", [CART, 101]) == "":
				return "Duplicate build or impossible grade."
			for grade: int in 4:
				if FarmCommands.execute(who, &"calibrate_ride", [CART, [0, 60, 80, 95][grade]]) != "":
					return "Could not calibrate for " + who
				GameState.drain_ride(who, 9000.0, CART)
				if GameState.built_rides[who][CART] != [grade, 0.0] or MineCart.top_mps(GameState, who) != [10.0, 10.3, 10.6, 11.0][grade]:
					return "Wrong grade, speed or charge."
			FarmCommands.execute(who, &"calibrate_ride", [CART, 60])
			if MineCart.top_mps(GameState, who) != 11.0 or GameState.built_rides[who][TRAIL] != [0, 0.0]:
				return "A worse score changed the cart or board."
		return "")


func _below(t: Trip, who: String, depth: int, at: Vector3, zone: String = MINE) -> void:
	t.farm.rover_zone = zone
	t.farm.rover_depth = depth
	t.farm.player_places[who] = [zone, depth]
	t.farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at + Vector3.RIGHT)
	t.crew._put_in_zone(who, zone, depth, [at.x, 0.0, at.z, 0.0, 0.0])


func _ride(t: Trip, who: String, depth: int, at: Vector3) -> bool:
	_below(t, who, depth, at)
	t.crew.toggle_ride(who, CART)
	return MineCart.riding(t.crew, who)


func test_where_and_every_depth() -> String:
	var t := Trip.new()
	t._start()
	Bike.new()._own(t.farm, HOST)
	_own(t.farm, HOST)
	t.crew.stand(HOST, GameState.TUNNEL_PAD)
	t.crew.toggle_ride(HOST, CART)
	if t.crew.rolling.has(HOST) or t.crew.ride_problem(HOST, CART) == "":
		return t._end("Rode on the farm.")
	for zone: String in CoopWalkers.WALK_ZONES:
		if zone == MINE:
			continue
		_below(t, HOST, 0, Vector3.ZERO, zone)
		t.crew.toggle_ride(HOST, CART)
		if t.crew.rolling.has(HOST) or t.crew.ride_problem(HOST, CART) == "":
			return t._end("Rode in " + zone)
	for depth: int in MineDepth.MAX_DEPTH + 1:
		_below(t, HOST, depth, MineCart.unload_position())
		for kind: String in [TRAIL, BuiltWheels.ATV, BuiltWheels.MOTORCYCLE]:
			t.crew.toggle_ride(HOST, kind)
			if t.crew.rolling.has(HOST):
				return t._end("Rode below on " + kind)
		t.crew.toggle_ride(HOST, CART)
		if not MineCart.riding(t.crew, HOST) or t.crew.ride(PAL, Motorcycle.ID + HOST) == "":
			return t._end("Wrong driver or passenger at depth %d." % depth)
	return t._end()


func test_real_mining_shoring_and_a_crawl_job() -> String:
	var t := Trip.new()
	t._start()
	_own(t.farm, HOST)
	var day := GameClock.get_day_index()
	var layout := MineDepth.layout(0, 1, day)
	var fall: Dictionary = layout.rockfalls[0]
	t.farm.mine_props = 1
	if not _ride(t, HOST, 1, MineDepth.rockfall_position(fall)) or t.commands.execute(HOST, &"shore_room", [fall.id, day]) != "" or t.crew.rolling.has(HOST):
		return t._end("Did not get off to shore the room.")
	var find: Dictionary = layout.finds[-1]
	if not _ride(t, HOST, 1, TunnelRock.at_in(layout.grid, find.cell)) or t.commands.execute(HOST, &"take_find", [find.id, day]) != "" or t.crew.rolling.has(HOST):
		return t._end("Did not get off for a find.")
	var have := BuiltWheels.progress(t.farm, HOST, CART)
	if have.cart_wheels != 1 or have.cart_brake != 1:
		return t._end("Actual finds and props did not count.")
	if not _ride(t, HOST, 0, MineCrawl.hub_position()):
		return t._end("No cart by the hatch.")
	var at := CaveCores.center(CaveCores.place(t.farm, 0, day))
	t.crew.enter_area(HOST, MineCrawl.ID, [at.x, at.y, at.z, 0.0, 0.0])
	if t.crew.rolling.has(HOST) or t.crew.ride_problem(HOST, CART) == "":
		return t._end("Rode into a crawl.")
	t.crew.toggle_ride(HOST, CART)
	var job: Dictionary = t.commands.execute(HOST, &"cave_core_start", [0, day, MinigameSettings.Mode.STANDARD, -21])
	return t._end("" if job.ok and not t.crew.rolling.has(HOST) else "Cave job: %s" % job)


func test_rover_depth_bed_departure_and_disconnect() -> String:
	var t := Trip.new()
	t._start()
	_own(t.farm, HOST)
	if not _ride(t, HOST, 0, MineCart.unload_position()) or t.commands.execute(HOST, &"get_into_rover", []) != "" or t.crew.rolling.has(HOST):
		return t._end("Boarding kept the cart.")
	if not _ride(t, HOST, 0, MineDepth.hatch_position()) or t.commands.execute(HOST, &"change_depth", [1]) != "" or t.crew.rolling.has(HOST):
		return t._end("Changed depth riding.")
	t.farm.camps_open.append(MINE)
	t.farm.camp_supplies = 1
	if not _ride(t, HOST, 0, Camp.position(MINE)):
		return t._end("No cart near camp.")
	var clock := preload("res://scripts/autoload/GameClock.gd").new()
	var beds := preload("res://scripts/autoload/CoopBeds.gd").new()
	beds.start(t._sessions[0], clock)
	t.farm.recall_beds = beds
	var paused := GameClock.paused
	GameClock.paused = false
	var answer: String = t.commands.execute(HOST, &"go_to_bed", [])
	GameClock.paused = paused
	t.farm.recall_beds = null
	beds.free()
	clock.free()
	if answer != "" or t.crew.rolling.has(HOST):
		return t._end("Camp bed: " + answer)
	if not _ride(t, HOST, 0, GameState.TUNNEL_EXIT):
		return t._end("No cart at the gate.")
	t.commands.execute(HOST, &"leave_zone", [])
	if t.crew.rolling.has(HOST):
		return t._end("Kept riding at the gate.")
	_own(t.farm, PAL)
	if not _ride(t, PAL, 1, MineCart.unload_position()):
		return t._end("No guest cart.")
	t.crew._on_player_left(PAL)
	return t._end("" if t.crew.rolling.is_empty() else "Riding after disconnect.")


func test_unload_and_rescue_only_bill_the_ore_since() -> String:
	for unload: bool in [false, true]:
		var t := Trip.new()
		t._start()
		_own(t.farm, HOST)
		var day := GameClock.get_day_index()
		t.farm._ore_at_entry = 50
		t.farm.crystal_ore = 62
		_below(t, HOST, 1, MineCart.unload_position() + Vector3.LEFT * 5.0)
		if t.commands.execute(HOST, UNLOAD, [day]) == "":
			return t._end("Unloaded away from the landing.")
		if not _ride(t, HOST, 1, MineCart.unload_position()) or t.commands.execute(HOST, UNLOAD, [day - 1]) == "":
			return t._end("Accepted a stale day.")
		t.crew.finders[HOST] = true
		if t.commands.execute(HOST, UNLOAD, [day]) == "":
			return t._end("Unloaded with busy hands.")
		t.crew.finders.erase(HOST)
		if unload:
			if t.commands.execute(HOST, UNLOAD, [day]) != "" or t.farm.crystal_ore != 62 or t.farm.ore_carried_in() != 0:
				return t._end("Saving twelve changed the count.")
			if t.commands.execute(HOST, UNLOAD, [day]) == "" or t.farm.crystal_ore != 62:
				return t._end("Unloaded the same ore twice.")
		t.farm.crystal_ore += 6
		var bill := t.farm.rescue_from_tunnels(HOST)
		if bill != TunnelRecall.cost(100000, 6 if unload else 18) or t.crew.rolling.has(HOST) or t.farm.crystal_ore != 68 - bill.ore:
			return t._end("Wrong rescue bill or still aboard: %s" % bill)
		t._end()
	return ""


func test_guest_rescue_before_and_after_unloading() -> String:
	for unload: bool in [false, true]:
		var net := Net.new()
		var session := net._host()
		var host := net._walkers(session)
		var farm: Node = host.farm
		farm.walkers_node = host
		session.commands.walkers = host
		var at := MineCart.unload_position()
		farm.rover_zone = MINE
		farm.rover_depth = 1
		farm.player_places[PAL] = [MINE, 1]
		farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
		_own(farm, PAL)
		host._put_in_zone(PAL, MINE, 1, [at.x, 0.0, at.z, 0.0, 0.0])
		farm._ore_at_entry = 50
		farm.crystal_ore = 62
		# The host's farm reaches the guest's copy as it does in a game.
		var host_sync: Node = Sync.new()
		host_sync.start(session, farm)
		var joined: Node = net._session()
		var guest_sync: Node = Sync.new()
		guest_sync.start(joined, joined.commands.state)
		FarmCommands.guest = true
		joined.join(Net.LOCAL, session.port())
		var guest: Node = joined.commands.state
		var sees := func() -> bool:
			host_sync.send_farm("")
			return net._until(func() -> bool: return guest.crystal_ore == farm.crystal_ore and guest.ore_carried_in() == farm.ore_carried_in())
		var problem: String = ""
		if not net._until(func() -> bool: return guest.ore_carried_in() == 12):
			problem = "The guest never saw the trip's ore."
		if problem == "" and unload:
			# One process plays both ends, so the host answers before it sends the farm.
			session.command_done.disconnect(host_sync.send_farm)
			FarmCommands.guest = false  # the host runs the request
			var answer := net._request(joined, UNLOAD, [GameClock.get_day_index()])
			net._until(func() -> bool: return not answer.is_empty())
			FarmCommands.guest = true
			if answer != [""] or farm.ore_carried_in() != 0:
				problem = "Guest unload: %s" % [answer]
			elif not sees.call() or guest.ore_carried_in() != 0:
				problem = "The guest still counts %d ore as carried." % guest.ore_carried_in()
		if problem == "":
			farm.crystal_ore += 6
			var credits: int = farm.credits
			FarmCommands.guest = false  # the host's own rescue
			var bill: Dictionary = farm.rescue_from_tunnels(PAL)
			FarmCommands.guest = true
			if bill != TunnelRecall.cost(credits, 6 if unload else 18) or farm.crystal_ore != 68 - int(bill.ore):
				problem = "Guest rescue billed %s (unloaded: %s)" % [bill, unload]
			elif not sees.call():
				problem = "The guest's count differs after the rescue."
		net._end_with("")
		FarmCommands.guest = false
		host_sync.free()
		guest_sync.free()
		if problem != "":
			return problem
	return ""


## A finger down and up through the engine, which also makes a mouse click of it.
func _finger_tap(at: Vector2) -> void:
	for pressed: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.pressed = pressed
		touch.position = (Engine.get_main_loop() as SceneTree).root.get_final_transform() * at
		Input.parse_input_event(touch)
		Input.flush_buffered_events()


## The cart is driven into each solid thing in the built hub and one depth.
func test_the_cart_stops_at_solid_props_and_backs_out() -> String:
	var errors := PackedStringArray()
	for depth: int in [0, 1]:
		var saved := SaveGame.snapshot()
		var old := [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
		var scene: ColonyMine = await _built_mine(depth)
		_own(GameState, HOST)
		CoopWalkers.toggle_ride(HOST, CART)
		var rider: TunnelWalker = scene._walkers._own
		scene._walkers.set_physics_process(false)
		scene._walkers.set_process(false)
		rider.set_physics_process(false)
		rider.set_process(false)
		# [what, middle of its footprint, half width and depth]
		var targets: Array = []
		var hatch: Vector3 = MineDepth.hatch_position() if depth == 0 else ZoneDepth.descent_position(depth, MINE)
		for side: float in [-1.5, 1.5]:
			targets.append(["arch leg %.1f" % side, hatch + Vector3(side, 0.0, -1.25), Vector2(0.21, 0.21)])
		var hull: CollisionShape3D = scene._rover.get_node("CollisionShape3D")
		var box: AABB = hull.global_transform * hull.shape.get_debug_mesh().get_aabb()
		targets.append(["rover", Vector3(box.get_center().x, 0.0, box.get_center().z), Vector2(box.size.x, box.size.z) * 0.5])
		if depth == 0:
			targets.append(["notice board", MineDepth.sign_position(), Vector2(0.97, 0.14)])
			targets.append(["prop crate", MineDepth.crate_position(), Vector2(0.71, 0.7)])
			targets.append(["fan crate", MineDepth.fan_crate_position(), Vector2(0.4, 0.33)])
			targets.append(["timber", ColonyMine.DECOR_TIMBER_AT + Vector3.RIGHT * 3.9, Vector2(0.21, 0.21)])
			targets.append(["lift beacon", ZoneDepth.lift_position(0) + LiftBeacon.LIFT_OFFSET, Vector2(0.1, 0.1)])
		else:
			var beacon: Vector3 = scene._exit_pad.global_position + WayUpBeacon.PAD_OFFSET
			targets.append(["way-up beacon", Vector3(beacon.x, 0.0, beacon.z), Vector2(0.3, 0.3)])
			var fall: Dictionary = (ZoneDepth.local_layout["rockfalls"][0] as Dictionary).duplicate()
			var fall_at: Vector3 = MineDepth.rockfall_position(fall)
			for shored: bool in [false, true]:
				for node: Node in scene._rockfalls.get_children():
					node.free()
				fall["shored"] = shored
				scene._draw_rockfall(fall)
				if not shored:
					await _drive_at(scene, ["rockfall", fall_at, Vector2(1.32, 1.21)], errors)
					continue
				var arch: Node3D = scene._rockfalls.get_node("SupportArch")
				var leg: Vector3 = arch.global_position + arch.global_basis.x * ColonyMine.ARCH_SPAN_M * 0.5
				await _drive_at(scene, ["shored arch", leg, Vector2(0.21, 0.21)], errors)
		if depth == 0:
			# The tent and the rock leave no straight run at the stove, so ask for room beside it.
			var by_stove: Vector3 = Camp.position(MINE) + Vector3(-1.8, 0.0, 0.75)
			var space := rider.get_world_3d().direct_space_state
			if TunnelWalker.clear_on_floor(space, rider.grid, by_stove, true, false, true) \
					or not TunnelWalker.clear_on_floor(space, rider.grid, by_stove, true):
				errors.append("The camp stove should stop a cart, not a walker")
		for target: Array in targets:
			await _drive_at(scene, target, errors)
		scene.free()
		ZoneDepth.local_depth = old[0]
		ZoneDepth.local_layout = old[1]
		ZoneDepth.local_zone = old[2]
		CoopWalkers.forget()
		SaveGame.restore(saved)
	return ", ".join(errors)


## Drives at `target` from the first side with a clear run-up, then away again.
func _drive_at(scene: ColonyMine, target: Array, errors: PackedStringArray) -> void:
	var tree: SceneTree = Engine.get_main_loop()
	await tree.physics_frame
	var rider: TunnelWalker = scene._walkers._own
	var space := rider.get_world_3d().direct_space_state
	var middle: Vector3 = target[1]
	var half: Vector2 = target[2]
	var what: String = "%s at depth %d" % [target[0], ZoneDepth.local_depth]
	for dir: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var reach: float = (half.x if dir.x != 0.0 else half.y) + MineCart.RADIUS_M
		var start: Vector3 = middle - dir * (reach + 1.2)
		var near: Vector3 = middle - dir * (reach + 0.1)
		if not TunnelWalker.clear_on_floor(space, rider.grid, start, rider.hub, false, true) \
				or not TunnelWalker.clear_on_floor(space, rider.grid, near, rider.hub, false, true):
			continue
		rider.global_position = start
		rider.rotation.y = atan2(-dir.x, -dir.z)
		rider._pace = 0.0
		rider._last_good = start
		for frame: int in 240:
			if frame % 8 == 0:
				await tree.physics_frame
			rider.walk(dir, rider.get_physics_process_delta_time())
		var short: float = (middle - rider.global_position).dot(dir)
		var stopped: Vector3 = rider.global_position
		if absf(short - reach) > 0.12:
			errors.append("%s: stopped %.2f from the middle, not %.2f" % [what, short, reach])
		rider._pace = 0.0
		for frame: int in 120:
			if frame % 8 == 0:
				await tree.physics_frame
			rider.walk(-dir, rider.get_physics_process_delta_time())
		if (stopped - rider.global_position).dot(dir) < 0.5:
			errors.append("%s: could not back out" % what)
		return
	errors.append("%s: no clear run-up round %s (stand %s)" % [what, middle, rider.global_position])


## The local player at the landing of a built Colony Mine, the camp open. The caller
## snapshots and restores the game.
func _built_mine(depth: int, worked: bool = false) -> ColonyMine:
	GameState.new_farm()
	GameState.rover_zone = MINE
	GameState.rover_depth = depth
	GameState.player_places[HOST] = [MINE, depth]
	GameState.camps_open.append(MINE)
	if worked:  # the lifts repaired, the rooms shored and the air cleared
		var day: int = GameClock.get_day_index()
		var rooms: Array = MineDepth.ROCKFALL_IDS.map(func(id: String) -> String: return MineDepth.storage_id(depth, id))
		var pockets: Array = MineDepth.BAD_AIR_IDS.map(func(id: String) -> String: return MineDepth.storage_id(depth, id))
		GameState.lifts_repaired[MINE] = [depth if depth > 0 else 3]  # the hub has no lift depth of its own
		GameState.rooms_shored[MINE] = {"day": day, "ids": rooms}
		GameState.air_cleared[MINE] = {"day": day, "ids": pockets}
	ZoneDepth.follow(depth, GameState.world_seed, GameClock.get_day_index(), MINE)
	var at := MineCart.unload_position() + Vector3.LEFT * 2.0
	CoopWalkers._put_in_zone(HOST, MINE, depth, [at.x, 0.0, at.z, 0.0, 0.0])
	var tree: SceneTree = Engine.get_main_loop()
	var scene: ColonyMine = preload("res://scenes/colony_mine.tscn").instantiate()
	tree.root.add_child(scene)
	await tree.physics_frame
	await tree.physics_frame
	return scene


func test_guest_movement_late_join_and_unloading() -> String:
	var net := Net.new()
	var session := net._host()
	var host := net._walkers(session)
	var farm: Node = host.farm
	farm.walkers_node = host
	session.commands.walkers = host
	var at := MineCart.unload_position()
	farm.rover_zone = MINE
	farm.rover_depth = 1
	farm.player_places[HOST] = [MINE, 1]
	farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at + Vector3.BACK * 2.0)  # beside them, not on them
	_own(farm, HOST)
	host._put_in_zone(HOST, MINE, 1, [at.x, 0.0, at.z, 0.0, 0.0])
	host.toggle_ride(HOST, CART)
	var joined := net._guest(session)
	var guest := net._walkers(joined)
	guest.farm.rover_zone = MINE
	guest.farm.rover_depth = 1
	for state: Node in [farm, guest.farm]:
		state.player_places[PAL] = [MINE, 1]
	var now := Time.get_ticks_msec()
	if host.get_out(PAL, at.x, at.z, now) != "":
		return net._end_with("Guest could not get out.")
	var tag := CoopWalkers.zone_tag(MINE, 1)
	var pose := [at.x + 0.5, 0.0, at.z, 0.0, 4.0, tag + MineCart.TAG]
	host._on_walked(PAL, pose, now + 100)
	if host.rolling.has(PAL) or net._at(host, PAL) != at:
		return net._end_with("Unowned cart moved.")
	_own(farm, PAL)
	pose[4] = 11.0
	host._on_walked(PAL, pose, now + 200)
	if net._at(host, PAL) != at:
		return net._end_with("Used a better grade's speed.")
	pose[4] = 10.0
	host._on_walked(PAL, pose, now + 300)
	if not MineCart.riding(host, PAL) or host._zone_tag_for(PAL) != pose[5]:
		return net._end_with("Honest cart refused.")
	host._reach[PAL] = [0.0, now + 300]
	host._on_walked(PAL, [at.x + 2.0, 0.0, at.z, 0.0, 10.0, pose[5]], now + 310)
	if net._at(host, PAL).x != pose[0]:
		return net._end_with("The guest outran the distance budget.")
	host.tick(now + 400)
	if not net._until(func() -> bool: return MineCart.riding(guest, HOST) and guest.is_in_zone(HOST, MINE)):
		return net._end_with("First roster missed the rider.")
	farm._ore_at_entry = 10
	farm.crystal_ore = 22
	var answer := net._request(joined, UNLOAD, [GameClock.get_day_index()])
	net._until(func() -> bool: return not answer.is_empty())
	if answer != [""] or farm.crystal_ore != 22 or farm.ore_carried_in() != 0:
		return net._end_with("Guest unload: %s" % [answer])
	host._on_walked(PAL, [at.x, 0.0, at.z, 0.0, 4.0, tag], now + 500)
	return net._end_with("" if not host.rolling.has(PAL) and net._at(host, PAL) == at else "Plain walking did not resume.")


func test_save_reload_old_save_and_bad_values() -> String:
	var t := Trip.new()
	t._start()
	var farm := t.farm
	_parts(farm, HOST)
	Bike.new()._own(farm, HOST)
	var old := bytes_to_var(var_to_bytes(farm.farm_to_dict())) as Dictionary
	_own(farm, HOST)
	farm.built_rides[HOST][CART] = [3, 0.0]
	var saved := bytes_to_var(var_to_bytes(farm.farm_to_dict())) as Dictionary
	var why := farm.farm_from_dict(old)
	if why != "" or FirstWheels.owns(farm.rides, HOST, CART) or BuiltWheels.earned(BuiltWheels.progress(farm, HOST, CART), CART) != 4:
		return t._end("Old farm: " + why)
	why = farm.farm_from_dict(saved)
	if why != "" or farm.built_rides[HOST][CART] != [3, 0.0] or not BuiltWheels.valid(farm.rides, farm.built_rides):
		return t._end("Cart round trip: " + why)
	for bad: Variant in [null, [], [4, 0.0], [-1, 0.0], [1, 1.0], [0, NAN], [0, INF], [0, 0]]:
		var broken: Dictionary = saved.duplicate(true)
		broken.built_rides[HOST][CART] = bad
		if farm.farm_dict_problem(broken) == "":
			return t._end("Accepted %s." % [bad])
	return t._end()


class Walls extends TunnelRock:
	func _ready() -> void:
		_build_colliders()


func test_driving_into_and_out_of_corners_on_every_plan() -> String:
	var saved := SaveGame.snapshot()
	var old := [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	GameState.new_farm()
	_own(GameState, HOST)
	GameState.rover_zone = MINE
	GameState.rover_depth = 2
	GameState.player_places[HOST] = [MINE, 2]
	ZoneDepth.local_zone = MINE
	ZoneDepth.local_depth = 2
	var problem := ""
	for plan: Dictionary in [{}] + MinePlans.PLANS:
		ZoneDepth.local_layout = MineDepth.old_floor(1) if plan.is_empty() else MinePlans.build(plan, 1, 2)
		var rock := Walls.new()
		var tree: SceneTree = Engine.get_main_loop()
		tree.root.add_child(rock)
		problem = await _drive(rock)
		rock.free()
		if problem != "":
			problem += " on " + str(plan.get("id", "original"))
			break
	ZoneDepth.local_depth = old[0]
	ZoneDepth.local_layout = old[1]
	ZoneDepth.local_zone = old[2]
	CoopWalkers.forget()
	SaveGame.restore(saved)
	return problem


func _drive(rock: TunnelRock) -> String:
	var at := Vector3.INF
	for cell: Vector2i in ZoneDepth._floor_cells(TunnelRock.grid(), Rect2i(1, 1, ZoneDepth.WIDTH - 2, ZoneDepth.HEIGHT - 2)):
		if not TunnelRock.is_floor(cell + Vector2i.RIGHT) and not TunnelRock.is_floor(cell + Vector2i.DOWN) and TunnelRock.is_floor(cell + Vector2i.LEFT):
			at = TunnelRock.at(cell)
			break
	if not at.is_finite():
		return "Missing test corner"
	var rider := TunnelWalker.new()
	rider.grid = TunnelRock.grid()
	rider.position = at + Vector3.LEFT * 2.0
	rider.fallback = func() -> Vector3: return at
	rock.add_child(rider)
	rider.set_physics_process(false)
	CoopWalkers._put_in_zone(HOST, MINE, 2, [at.x, 0.0, at.z, 0.0, 0.0])
	CoopWalkers.toggle_ride(HOST, CART)
	await rock.get_tree().physics_frame
	var dt := rider.get_physics_process_delta_time()
	rider.rotation.y = -PI * 0.5
	rider.walk(Vector3.RIGHT, 0.5)
	if rider.velocity.length() <= Walker.speed_for(true):
		return "No faster than running"
	rider.walk(Vector3.ZERO, dt)
	if rider.velocity.length() <= 0.0 or rider.velocity.length() >= MineCart.top_mps(GameState, HOST):
		return "No coasting"
	for i: int in 60:
		rider.walk(Vector3.RIGHT if i < 25 else Vector3(1, 0, 1).normalized(), dt)
	var offset := rider.position - at
	var limit := TunnelRock.CELL_M * 0.5 - MineCart.RADIUS_M
	if absf(offset.x - limit) > 0.05 or absf(offset.z - limit) > 0.05 or rider._pace > MineCart.NUDGE_MPS:
		return "Did not slide to a soft stop at the corner %s" % offset
	for i: int in 30:
		rider.walk(Vector3.LEFT, dt)
	if rider.position.x >= at.x:
		return "Stuck in corner"
	var safe := rider.position
	rider.position = at + Vector3.RIGHT * TunnelRock.CELL_M
	rider.walk(Vector3.ZERO, dt)
	if not rider.position.is_equal_approx(safe):
		return "Did not recover"
	CoopWalkers.step_off(HOST)
	rider.walk(Vector3.LEFT, dt)
	return "" if rider.collision_mask == TunnelWalker.TUNNEL_MASK and is_equal_approx(rider.velocity.length(), Walker.speed_for(false)) else "Changed ordinary walking"


func test_farm_toolbar_leaves_the_cart_below() -> String:
	var saved := SaveGame.snapshot()
	GameState.new_farm()
	CoopWalkers.forget()
	Bike.new()._own(GameState, HOST)
	_own(GameState, HOST)
	CoopWalkers.stand(HOST, GameState.TUNNEL_PAD)
	var tools := FarmTools.new()
	tools.refresh(false)
	var problem := ""
	if tools.slots.has(FarmTools.Tool.MINE_CART) or not tools.slots.has(FarmTools.Tool.TRAIL):
		problem = "Farm slots: %s" % [tools.slots]
	CoopWalkers.forget()
	SaveGame.restore(saved)
	return problem


func test_host_geometry_matches_the_built_mine() -> String:
	var errors := PackedStringArray()
	for row: Array in [[0, false], [1, false], [2, false], [3, false], [1, true], [2, true], [3, true], [0, true], [6, true]]:
		var depth: int = row[0]
		var saved := SaveGame.snapshot()
		var old := [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
		var scene: ColonyMine = await _built_mine(depth, row[1])
		var built: Array[Rect2] = []
		for body: StaticBody3D in scene.find_children("*", "StaticBody3D", true, false):
			if body.collision_layer & (MineCart.PROP_LAYER | TunnelWalker.PROP_LAYER) == 0 or body.is_queued_for_deletion():
				continue
			var hit: CollisionShape3D = body.find_children("*", "CollisionShape3D", false, false)[0]
			var box: AABB = hit.global_transform * AABB(-(hit.shape as BoxShape3D).size * 0.5, (hit.shape as BoxShape3D).size)
			built.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
		var told: Array[Rect2] = CoopWalkers._mine_blocks()
		var hull: CollisionShape3D = scene._rover.get_node("CollisionShape3D")
		var size: Vector3 = (hull.shape as BoxShape3D).size
		if not Vector2(size.x, size.z).is_equal_approx(MineCart.ROVER_HULL.size):
			errors.append("depth %d: the host's rover hull is not %s" % [depth, size])
		for pair: Array in [["the host is missing", built, told], ["the host invents", told, built]]:
			for rect: Rect2 in pair[1]:
				if not (pair[2] as Array).any(func(other: Rect2) -> bool: return rect.position.distance_to(other.position) < 0.05 and rect.size.distance_to(other.size) < 0.05):
					errors.append("depth %d: %s %s" % [depth, pair[0], rect])
		scene.free()
		ZoneDepth.local_depth = old[0]
		ZoneDepth.local_layout = old[1]
		ZoneDepth.local_zone = old[2]
		CoopWalkers.forget()
		SaveGame.restore(saved)
	return ", ".join(errors)


func test_guest_cart_cannot_drive_through_a_post() -> String:
	var net := Net.new()
	var session := net._host()
	var host := net._walkers(session)
	var farm: Node = host.farm
	farm.walkers_node = host
	session.commands.walkers = host
	farm.rover_zone = MINE
	farm.rover_depth = 1
	farm.player_places[PAL] = [MINE, 1]
	farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, MineCart.unload_position())
	_own(farm, PAL)
	var post: Vector3 = GameState.TUNNEL_EXIT + WayUpBeacon.PAD_OFFSET
	post.y = 0.0
	var tag := CoopWalkers.zone_tag(MINE, 1) + MineCart.TAG
	var now := Time.get_ticks_msec()
	var problem := ""
	# Through the post, beside it, and hard against it.
	for row: Array in [[Vector3(-1.1, 0, 0), Vector3(1.1, 0, 0), false], [Vector3(-1.1, 0, -0.9), Vector3(1.1, 0, -0.9), true], [Vector3(-1.2, 0, 0), Vector3(-0.85, 0, 0), true]]:
		var from: Vector3 = post + row[0]
		var to: Vector3 = post + row[1]
		host._put_in_zone(PAL, MINE, 1, [from.x, 0.0, from.z, 0.0, 0.0])
		host._set_ride(PAL, CART)
		host._reach[PAL] = [20.0, now]
		now += 100
		host._on_walked(PAL, [to.x, 0.0, to.z, 0.0, 4.0, tag], now)
		var moved: bool = net._at(host, PAL).is_equal_approx(to)
		if moved != row[2]:
			problem = "Cart from %s to %s: moved %s" % [row[0], row[1], moved]
			break
	return net._end_with(problem)


func test_guest_cart_cannot_drive_through_a_parked_rover() -> String:
	var net := Net.new()
	var session := net._host()
	var host := net._walkers(session)
	var farm: Node = host.farm
	farm.walkers_node = host
	session.commands.walkers = host
	farm.rover_zone = MINE
	farm.rover_depth = 1
	farm.player_places[PAL] = [MINE, 1]
	var at := MineCart.unload_position()
	# Turned a quarter, so its length lies along x.
	farm.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis(Vector3.UP, PI * 0.5), at)
	_own(farm, PAL)
	var tag := CoopWalkers.zone_tag(MINE, 1) + MineCart.TAG
	var now := Time.get_ticks_msec()
	var problem := ""
	var far: Vector3 = at + Vector3.LEFT * 2.2
	var close: Vector3 = at + Vector3.LEFT * 1.5
	# [from, to, driven, moves]: into it parked, into it driven, away from an overlap.
	for row: Array in [[far, close, false, false], [far, close, true, true], [close, far, false, true]]:
		var from: Vector3 = row[0]
		var to: Vector3 = row[1]
		host._put_in_zone(PAL, MINE, 1, [from.x, 0.0, from.z, 0.0, 0.0])
		host._set_ride(PAL, CART)
		host.rovers._drivers.erase(GameState.TUNNEL_ROVER)
		if row[2]:
			host.rovers._drivers[GameState.TUNNEL_ROVER] = [HOST, now + 100000]
		host._reach[PAL] = [20.0, now]
		now += 100
		host._on_walked(PAL, [to.x, 0.0, to.z, 0.0, 4.0, tag], now)
		var moved: bool = net._at(host, PAL).is_equal_approx(to)
		if moved != row[3]:
			problem = "Cart from %s to %s, driven %s: moved %s" % [from, to, row[2], moved]
			break
	return net._end_with(problem)


func test_mine_toolbar_and_landing_prompt() -> String:
	var saved := SaveGame.snapshot()
	var old := [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	GameState.new_farm()
	GameState.rover_zone = MINE
	GameState.rover_depth = 0
	GameState.player_places[HOST] = [MINE, 0]
	ZoneDepth.follow(0, GameState.world_seed, GameClock.get_day_index(), MINE)
	var at := MineCart.unload_position() + Vector3.LEFT * 2.0
	CoopWalkers._put_in_zone(HOST, MINE, 0, [at.x, 0.0, at.z, 0.0, 0.0])
	var tree: SceneTree = Engine.get_main_loop()
	var scene: ColonyMine = preload("res://scenes/colony_mine.tscn").instantiate()
	tree.root.add_child(scene)
	await tree.physics_frame
	await tree.physics_frame
	var errors := PackedStringArray()
	scene._step_bar()
	if scene._bar.tools != null:
		errors.append("Toolbar before ownership")
	_own(GameState, HOST)
	scene._step_bar()
	if scene._bar.tools == null or scene._bar.tools.slots != [FarmTools.Tool.HANDS, FarmTools.Tool.MINE_CART]:
		errors.append("Missing cart slot")
	else:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_2
		key.pressed = true
		scene._unhandled_input(key)
		if scene._bar.tools.picked() != FarmTools.Tool.MINE_CART:
			errors.append("Keyboard slot")
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = true
		scene._unhandled_input(pad)
		if not MineCart.riding(CoopWalkers, HOST):
			errors.append("Controller ride")
		else:
			var model: WalkerModel = scene._walkers._own.model
			model.show_gear(HOST)
			model._motion.ride(model, CART, 0.05)
			if model._ride_slot.model_scale != MineCart.MODEL_SCALE or model._legs[0].rotation.x <= 0.5:
				errors.append("Cart seat")
		var space := scene._walkers.get_world_3d().direct_space_state
		for obstacle: Vector3 in [MineDepth.crate_position(), ColonyMine.DECOR_TIMBER_AT + Vector3.RIGHT * 3.9, scene._rover.global_position]:
			if TunnelWalker.clear_on_floor(space, MineDepth.hub_grid(), obstacle, false, false, true):
				errors.append("No collision at %s" % obstacle)
		var tap := InputEventScreenTouch.new()
		tap.pressed = true
		tap.position = scene._bar.get_global_transform() * scene._bar.slot_rect(1).get_center()
		scene._input(tap)
		if MineCart.riding(CoopWalkers, HOST):
			errors.append("Tap to step off")
		# One finger: the touch, and the mouse click the engine makes from it, toggle once.
		_finger_tap(tap.position)
		if not MineCart.riding(CoopWalkers, HOST):
			errors.append("One tap should mount")
		_finger_tap(tap.position)
		if MineCart.riding(CoopWalkers, HOST):
			errors.append("The next tap should step off")
		GameState._ore_at_entry = GameState.crystal_ore
		if not scene._unload_near(at).is_empty():
			errors.append("Nothing to unload")
		GameState.crystal_ore += 7
		var target := scene._mine_near()
		if target.is_empty() or scene._hub_verb(target) != "Unload 7 ore":
			errors.append("No amount at landing")
		else:
			var ore: int = GameState.crystal_ore
			for frame: int in 4:
				await tree.process_frame
			RenderingServer.frame_pre_draw.emit()  # headless draws nothing, so it never says this itself
			if not scene._verb_prompt.visible:
				errors.append("No unload prompt to tap")
			_finger_tap(scene._verb_prompt.get_global_rect().get_center())
			for frame: int in 4:
				await tree.process_frame
			if GameState.ore_carried_in() != 0 or GameState.crystal_ore != ore or MineCart.riding(CoopWalkers, HOST):
				errors.append("Tapping the prompt should save the ore")
	scene.free()
	ZoneDepth.local_depth = old[0]
	ZoneDepth.local_layout = old[1]
	ZoneDepth.local_zone = old[2]
	CoopWalkers.forget()
	SaveGame.restore(saved)
	return ", ".join(errors)
