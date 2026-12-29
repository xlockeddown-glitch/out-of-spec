extends RefCounted
## The golf cart where things go wrong: a slow link, refusals, tight spots and flat batteries.

const Network := preload("res://tests/test_coop_walkers.gd")
const Earn := preload("res://tests/test_earn_tractor.gd")
const Sync := preload("res://tests/test_coop_sync.gd")
const HOST := "player_1"
const PAL := "player_2"
const ID := "cart_player_2"
const AT := Vector3(15, 0, -8)


func _seat(w: Node, at: Vector3 = AT) -> String:
	w.farm.walkers_node = w
	w.farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, at), "used": 0.0}
	w.stand(PAL, at + Vector3.LEFT, 0)
	return w.drive_cart(PAL, ID, true)


func _cart_pose(x: float, z: float, speed: float = 0.0, yaw: float = 0.0) -> Array:
	return [x, 0.0, z, yaw, speed, "@cart"]


func _on_farm(body: Callable) -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, body)


## Sits the local player in their own cart.
func _sit(farm: Node, at: Vector3) -> bool:
	GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, at), "used": 0.0}
	CoopWalkers.stand(HOST, at)
	farm._walkers._physics_process(0.016)
	farm._cart_key(HOST)
	return CoopWalkers.driving.has(HOST)


## Six seconds of refused steps: nothing is accepted, the driver is not taken for gone, and
## is told to go back about once a second. Their screen then takes the host's place.
func test_refused_driver_stays_and_is_sent_back() -> String:
	var net := Network.new()
	var all: Array = net._pair()
	var w: Node = all[2]
	if _seat(w) != "":
		return net._end_with("Could not sit.")
	var start: int = Time.get_ticks_msec()
	w._on_walked(PAL, _cart_pose(15, 5), start)
	w._to_correct.clear()
	var told: int = 0
	for i: int in range(1, 61):
		var now: int = start + i * 100
		w._on_walked(PAL, _cart_pose(15, 5), now)
		told += w._to_correct.size()
		w._to_correct.clear()
		w.tick(now)
		if not w.driving.has(PAL) or not w.out.has(PAL):
			return net._end_with("Taken for gone after %d ms" % (now - start))
	if told < 5 or told > 7:
		return net._end_with("Sent back %d times in 6 s" % told)
	if w.farm.carts[PAL].at.origin != AT or w.farm.carts[PAL].used != 0.0 or w.out[PAL][2] != -8.0:
		return net._end_with("A refused step moved the cart.")
	var g: Node = all[3]
	g.farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, AT), "used": 0.0}
	FarmCommands.guest = true
	g.driving[PAL] = true
	g.out[PAL] = [15.0, 0.0, 5.0, 0.0, 7.0]
	var end: int = start + 9000
	w._on_walked(PAL, _cart_pose(15, 5), end)
	w.tick(end)
	var back: bool = net._until(func() -> bool: return g.out.has(PAL) and g.out[PAL][2] == -8.0)
	FarmCommands.guest = false
	return net._end_with("" if back and g.driving.has(PAL) and w._to_correct.is_empty() else "The driver's screen did not go back.")


## A guest's screen: the host is behind by the link's delay, and says so with every pose.
func test_late_word_leaves_the_driver_alone() -> String:
	var net := Network.new()
	var g: Node = net._pair()[3]
	g.farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, AT), "used": 0.0}
	var problem: String = _late_word(g)
	return net._end_with(problem)


func _late_word(g: Node) -> String:
	var now: int = Time.get_ticks_msec()
	g.session._farm_commands().guest = true
	g.driving[PAL] = true
	g._own_changed_at = now - 60000
	for behind: float in [0.6, 5.0, 12.0]:
		g.out[PAL] = [15.0, 0.0, -30.0, 0.0, 11.0]
		g._on_told({PAL: _cart_pose(15, -30 + behind, 11)}, now)
		if g.out[PAL] != [15.0, 0.0, -30.0, 0.0, 11.0] or not g.driving.has(PAL):
			return "Snapped back over %.1f m" % behind
	g._on_told({PAL: _cart_pose(15, -8)}, now)
	if g.out[PAL][2] != -8.0:
		return "Two places at once."
	g.out[PAL] = [15.0, 0.0, -9.0, 0.0, 7.0]
	g._on_told({PAL: [15.0, 0.0, -8.0, 0.0, 7.0, g.CART_BACK]}, now)
	if g.out[PAL] != [15.0, 0.0, -8.0, 0.0, 0.0] or not g.driving.has(PAL):
		return "A refusal did not send the driver back."
	# Word sent before the host heard about sitting down, then about getting out.
	g._own_changed_at = now
	g.out[PAL] = [15.0, 0.0, -8.0, 0.0, 0.0]
	g._on_told({PAL: [14.0, 0.0, -8.0, 0.0, 0.0]}, now + 100)
	if not g.driving.has(PAL) or g.out[PAL][0] != 15.0:
		return "Old word took the driver out of the seat."
	g.got_out_of_cart()
	if g.driving.has(PAL):
		return "Still in the seat."
	var side: float = g.out[PAL][0]
	g._on_told({PAL: _cart_pose(15, -8)}, Time.get_ticks_msec())
	if g.driving.has(PAL) or g.out[PAL][0] != side:
		return "Old word put the driver back in the seat."
	# After a while the host's word stands.
	g._on_told({PAL: _cart_pose(15, -8)}, now + 60000)
	return "" if g.driving.has(PAL) else "The host's word must stand."


func test_host_limits() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	if _seat(w) != "":
		return net._end_with("Could not sit.")
	w._reach[PAL] = [0.8, 0]
	if not "12.5 m allowed" in w._cart_problem(PAL, _cart_pose(15, -20.6), 60000):
		return net._end_with("Saved up more than the burst.")
	if w._cart_problem(PAL, _cart_pose(15, -9, 2, 0.6), 60000) == "" or w._cart_problem(PAL, _cart_pose(15, -8, 0, 0.1), 60000) == "":
		return net._end_with("Turned on the spot.")
	if w._cart_problem(PAL, _cart_pose(15, -9, 2, 0.3), 60000) != "" or w._cart_problem(PAL, _cart_pose(15, -8.0, 2, 0.0), 61000) != "":
		return net._end_with("Refused an honest turn.")
	if w._cart_problem(PAL, _cart_pose(15, -8, 0, 0.025), 61500) != "" or w._cart_problem(PAL, _cart_pose(15, -8, 0, 0.0), 62000) != "":
		return net._end_with("Refused the last bit of a turn.")
	# Runs flat at speed: a short while to slow down, once.
	w.farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, AT), "used": GolfCart.RANGE_M - 0.5}
	if w._cart_problem(PAL, _cart_pose(15, -9, 11), 70000) != "" or w._cart_problem(PAL, _cart_pose(15, -8, -11), 71000) != "":
		return net._end_with("No time to slow down.")
	w.out[PAL][4] = 0.0
	if w.drive_cart(PAL, ID, false) != "" or w.drive_cart(PAL, ID, true) != "":
		return net._end_with("Could not get out and in.")
	w._reach[PAL] = [12.0, 75000]
	if w._cart_problem(PAL, _cart_pose(15, -9, 11), 75000) == "":
		return net._end_with("Getting off and on gave a flat cart speed.")
	return net._end_with(w._cart_problem(PAL, _cart_pose(15, -9, 4), 75000))


## Drives `step` at a time from `from` and returns where it got to.
func _push(farm: Node, from: Transform3D, step: Vector3, solids: Array[Rect2], count: int = 60) -> Transform3D:
	for i: int in count:
		var next := from.translated(step)
		if not GolfCart.clear(farm, PAL, next, solids, false, from):
			return from
		from = next
	return from


func test_solids_let_a_cart_out_but_never_in() -> String:
	var net := Network.new()
	var farm: Node = net._walkers(net._session()).farm
	farm.rover_transforms.clear()
	var none: Array[Rect2] = []
	var post: Array[Rect2] = [Rect2(14.8, -10.2, 0.4, 0.4)]
	var wall: Array[Rect2] = [Rect2(11.0, -10.2, 8.0, 0.4)]
	for yaw: float in [0.0, 0.4, PI / 4, PI / 2]:
		var turned := Basis(Vector3.UP, yaw)
		for solids: Array[Rect2] in [post, wall]:
			var stop := _push(farm, Transform3D(turned, Vector3(15, 0, -7)), Vector3(0, 0, -0.05), solids)
			if stop.origin.z < -10.0 + 0.2 + 0.69 or stop.origin.z == -7.0:
				return net._end_with("Drove into a solid at yaw %.1f: %s" % [yaw, stop.origin])
			# A little inside it, as when the host's place and this screen's differ.
			var stuck := stop.translated(Vector3(0, 0, -0.2))
			if GolfCart.clear(farm, PAL, stuck.translated(Vector3(0, 0, -0.05)), solids, false, stuck):
				return net._end_with("Went deeper at yaw %.1f" % yaw)
			var across := _push(farm, stuck, Vector3(0, 0, -0.05), solids)
			if across != stuck:
				return net._end_with("Drove through at yaw %.1f" % yaw)
			var away := _push(farm, stuck, Vector3(0, 0, 0.05), solids, 20)
			if away.origin.z < stuck.origin.z + 0.9 or not GolfCart.clear(farm, PAL, away, solids):
				return net._end_with("Stuck in a solid at yaw %.1f" % yaw)
	# Another cart, and a wall of stone.
	farm.carts[HOST] = {"at": Transform3D(Basis(Vector3.UP, 0.5), Vector3(15, 0, -11)), "used": 0.0}
	if _push(farm, Transform3D(Basis.IDENTITY, Vector3(15, 0, -7)), Vector3(0, 0, -0.05), none).origin.z < -11.0 + 1.8:
		return net._end_with("Drove into a cart.")
	farm.carts.clear()
	farm.stone_pieces[Terrain.cell_at(Vector2(15, -11))] = StonePieces.WALL
	if _push(farm, Transform3D(Basis.IDENTITY, Vector3(15, 0, -7)), Vector3(0, 0, -0.05), none).origin.z < -8.9 - 0.06:
		return net._end_with("Drove into a wall.")
	farm.stone_pieces.clear()
	# Beside a rover parked at an angle: the box round it would touch, the rover does not.
	farm.rover_transforms["rover_1"] = Transform3D(Basis(Vector3.UP, PI / 4), Vector3(15, 0, -8))
	var beside := Transform3D(Basis(Vector3.UP, PI / 4), Vector3(15, 0, -8) + Basis(Vector3.UP, PI / 4) * Vector3(2.0, 0, 0))
	if not GolfCart.clear(farm, PAL, beside, none):
		return net._end_with("No room beside a rover at an angle.")
	if GolfCart.clear(farm, PAL, beside.translated_local(Vector3(-0.2, 0, 0)), none):
		return net._end_with("Overlapped a rover.")
	return net._end_with("")


## With the host away from the farm scene a structure is as wide as its body there, and a path is no wall.
func test_structures_off_the_scene() -> String:
	var net := Network.new()
	var farm: Node = net._walkers(net._session()).farm
	farm.rover_transforms.clear()
	var solids: Array[Rect2] = [Rect2(80, 80, 1, 1)]
	var start := Transform3D(Basis.IDENTITY, Vector3(15, 0, -7))
	var cell := Terrain.cell_at(Vector2(15, -11))
	farm.structures[cell] = {"kind": "fence", "rot": 0}
	var near: float = (cell.y + 0.5 + 0.46) * Terrain.CELL_M + GolfCart.SIZE.z * 0.5
	var stop: float = _push(farm, start, Vector3(0, 0, -0.02), solids, 150).origin.z
	if stop < near - 0.002 or stop > near + 0.021:
		return net._end_with("Stopped at %s, not %s." % [stop, near])
	farm.structures[cell] = {"kind": "path", "rot": 0}
	stop = _push(farm, start, Vector3(0, 0, -0.02), solids, 150).origin.z
	return net._end_with("" if stop < -9.9 else "A path stopped it at %s." % stop)


## Bodies on the farm scene: a cart that stands in one may come out of it, not go in deeper or into the next.
func test_a_cart_comes_out_of_a_body() -> String:
	return _on_farm(func(farm: Node) -> String:
		if not _sit(farm, Vector3(-18, 0, -3)):
			return "Could not sit."
		farm._walkers._physics_process(0.016)
		var cart: GolfCart = CoopWalkers.cart_nodes[HOST]
		var stuck := Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, Vector2(-18, -3)))
		if cart.blocked(stuck):
			return "The place was not free."
		var posts: Array[StaticBody3D] = []
		for z: float in [-1.0, 1.4]:
			var post := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.4, 2, 0.4)
			shape.shape = box
			post.add_child(shape)
			post.position = stuck.origin + Vector3(0, 1.2, z)
			farm.add_child(post)
			posts.append(post)
		var out: Transform3D = stuck.translated(Vector3(0, 0, 0.05))
		if not cart.blocked(out):
			return "The post is not in the way."
		if cart.blocked(out, false, stuck):
			return "Could not come out."
		if not cart.blocked(stuck.translated(Vector3(0, 0, -0.05)), false, stuck):
			return "Went in deeper."
		if not cart.blocked(stuck.translated(Vector3(0, 0, 0.2)), false, stuck):
			return "Came out into the other post."
		posts[1].free()
		return "" if not cart.blocked(stuck.translated(Vector3(0, 0, 0.4)), false, stuck) else "Stuck.")


func test_parking_with_a_wall_leaves_two_clear_spots() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	if _seat(w) != "":
		return net._end_with("Could not drive the cart.")
	w.stand(HOST, AT + Vector3.LEFT)
	if w.ride(HOST, ID) != "":
		return net._end_with("Could not ride along.")
	w.farm.stone_pieces[Terrain.cell_at(GolfCart.flat(AT) + Vector2.RIGHT * 1.4)] = StonePieces.WALL
	if w.drive_cart(PAL, ID, false) != "" or w.is_riding(HOST):
		return net._end_with("Could not park beside the wall.")
	var driver: Vector3 = w.spot(w.out[PAL])
	var rider: Vector3 = w.spot(w.out[HOST])
	return net._end_with("Both got out on the same spot." if driver.distance_to(rider) < 2.0 * Walker.RADIUS_M else "")


func test_hopping_off_a_parked_cart_avoids_the_owner() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	if _seat(w) != "" or w.drive_cart(PAL, ID, false) != "":
		return net._end_with("Could not park the cart.")
	w.stand(HOST, AT + Vector3.LEFT)
	if w.ride(HOST, ID) != "":
		return net._end_with("Could not ride in the parked cart.")
	var side := GolfCart.exit_at(w.farm, PAL, true)
	if not side.is_finite():
		return net._end_with("No passenger exit.")
	w.stand(PAL, side)
	if w.hop_off(HOST, side.x, side.z) != "" or not w.out.has(HOST):
		return net._end_with("The friend could not get out on the other side.")
	var rider: Vector3 = w.spot(w.out[HOST])
	return net._end_with("Landed on the owner." if GolfCart.flat(rider - side).length() < 2.0 * Walker.RADIUS_M else "")


func test_parking_with_one_clear_exit_leaves_it_for_the_driver() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	if _seat(w) != "":
		return net._end_with("Could not drive the cart.")
	w.stand(HOST, AT + Vector3.LEFT)
	if w.ride(HOST, ID) != "":
		return net._end_with("Could not ride along.")
	for side: float in [-1.4, 1.4]:
		w.farm.stone_pieces[Terrain.cell_at(GolfCart.flat(AT) + Vector2.RIGHT * side)] = StonePieces.WALL
	w.stand("player_3", AT + Vector3.FORWARD * 1.82)
	w.stand("player_4", AT + FarmWalkers.seat_spots(0)[0])
	var only := GolfCart.exit_at(w.farm, PAL)
	if not only.is_finite() or only != GolfCart.exit_at(w.farm, PAL, true):
		return net._end_with("Expected one shared exit behind the cart.")
	if w.drive_cart(PAL, ID, false) != "" or w.driving.has(PAL) or w.is_riding(HOST) or not w.out.has(HOST):
		return net._end_with("Both players should get out.")
	if not w.out.has(PAL) or w.spot(w.out[PAL]) != only:
		return net._end_with("The driver lost the only exit.")
	var rider: Vector3 = w.spot(w.out[HOST])
	if not GolfCart.clear(w.farm, "", Transform3D(Basis.IDENTITY, rider), GolfCart.solids_for(w.farm), true):
		return net._end_with("The passenger landed in the cart or a solid.")
	for who: String in [PAL, "player_3", "player_4"]:
		if GolfCart.flat(rider - w.spot(w.out[who])).length() < 2.0 * Walker.RADIUS_M:
			return net._end_with("The passenger landed on " + who)
	return net._end_with("")


## The owner is on foot, or gone, and a friend sits in the parked cart.
func test_owner_leaves_a_friend_in_the_parked_cart() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	if _seat(w) != "" or w.drive_cart(PAL, ID, false) != "":
		return net._end_with("Could not get in and out.")
	w.stand(HOST, AT + Vector3.RIGHT)
	if w.ride(HOST, ID) != "" or not w.is_riding(HOST) or w.driving.has(PAL):
		return net._end_with("Could not ride in the parked cart.")
	w._on_player_left(PAL)
	if w.is_riding(HOST) or not w.out.has(HOST):
		return net._end_with("The friend was left in the seat.")
	var at: Vector3 = w.spot(w.out[HOST])
	if w.farm.carts[PAL].at.origin != AT or at.distance_to(AT) > 2.8 or GolfCart.bounds(w.farm.carts[PAL].at).has_point(GolfCart.flat(at)):
		return net._end_with("Put down at %s." % at)
	return net._end_with("")


## A driven rover blocks where it is, not where it was parked.
func test_rover_blocks_where_it_is() -> String:
	var net := Network.new()
	var w: Node = net._pair()[2]
	w.farm.rovers_node = w.rovers
	w.farm.rover_transforms.clear()
	w.farm.rover_transforms["rover_1"] = Transform3D(Basis.IDENTITY, AT)
	w.rovers.moves_here("rover_1", true)
	w.rovers.moved("rover_1", Transform3D(Basis.IDENTITY, AT + Vector3(-5, 0, 0)), 3.0, true)
	var none: Array[Rect2] = []
	var old: bool = GolfCart.clear(w.farm, PAL, Transform3D(Basis.IDENTITY, AT), none)
	var live: bool = GolfCart.clear(w.farm, PAL, Transform3D(Basis.IDENTITY, AT + Vector3(-5, 0, 0)), none)
	w.farm.rovers_node = null
	return net._end_with("" if old and not live else "Old place free %s, live place free %s" % [old, live])


func test_nothing_is_built_on_a_cart() -> String:
	var net := Network.new()
	var w: Node = net._walkers(net._session())
	var farm: Node = w.farm
	farm.walkers_node = w
	farm.rover_transforms.clear()
	farm.stone = 50
	farm.credits = 9999
	var at := Vector3i.MAX
	for x: int in range(8, 30):
		if at == Vector3i.MAX and farm.preview_structure(Vector3i(x, 0, -8), "fence", 0) == "" and farm.place_stone(Vector3i(x, 0, -8), StonePieces.PAD) == "":
			at = Vector3i(x, 0, -8)
			farm.place_stone(at, StonePieces.TAKE_UP)
	if at == Vector3i.MAX:
		return net._end_with("Nowhere to build.")
	var spot := GolfCart.ground(farm, Vector2(at.x + 0.5, at.z + 0.5) * Terrain.CELL_M)
	for driven: bool in [false, true]:
		if driven:
			_seat(w, spot)
		else:
			farm.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, spot), "used": 0.0}
		for kind: int in 3:
			if farm.place_stone(at, kind) != GolfCart.IN_THE_WAY:
				return net._end_with("Stone %d on a cart, driven %s: %s" % [kind, driven, farm.place_stone(at, kind)])
		for why: String in [farm.preview_structure(at, "fence", 0), farm.place_structure(at, "fence", 0)]:
			if why != GolfCart.IN_THE_WAY:
				return net._end_with("Fence on a cart, driven %s: %s" % [driven, why])
	if farm.stone != 50 or not farm.structures.is_empty():
		return net._end_with("A refused piece was paid for.")
	w.park_cart(PAL)
	farm.carts.clear()
	w.out.clear()
	return net._end_with(farm.preview_structure(at, "fence", 0))


## The friend's seat keeps the same notes as a rover's, so late word does not undo it.
func test_friend_gets_on_and_off_with_the_key() -> String:
	return _on_farm(func(farm: Node) -> String:
		var at := Vector3(-18, 0, -3)
		GameState.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, at), "used": 0.0}
		CoopWalkers.stand(HOST, at + Vector3.LEFT * 1.5)
		farm._walkers._physics_process(0.016)
		if farm.verb_target().get("verb") != "Ride along":
			return "No way to ride along."
		for on: bool in [true, false]:
			CoopWalkers._own_changed_at = -100000
			CoopWalkers._own_crew_changed_at = -100000
			CoopWalkers._told_riding_own = true
			farm._cart_key(PAL)
			if CoopWalkers.is_riding(HOST) != on or CoopWalkers.is_out(HOST) == on or CoopWalkers.asking:
				return "Seat %s." % on
			if CoopWalkers._own_changed_at < 0 or CoopWalkers._own_crew_changed_at < 0 or CoopWalkers._told_riding_own:
				return "No note of getting %s." % ("on" if on else "off")
		return "" if CoopWalkers.spot(CoopWalkers.out[HOST]).distance_to(at) <= GolfCart.REACH else "Hopped off far away.")


func test_ride_along_uses_only_the_live_stopped_cart() -> String:
	return _on_farm(func(farm: Node) -> String:
		var here: Vector3 = farm._walkers._own.global_position + Vector3.RIGHT
		GameState.carts[PAL] = {"at": Transform3D(Basis.IDENTITY, here), "used": 0.0}
		CoopWalkers.driving[PAL] = true
		CoopWalkers.out[PAL] = _cart_pose(here.x + 15, here.z)
		if not farm._walkers.cart_target().is_empty():
			return "Offered the old parking spot."
		GameState.carts[PAL].at.origin.x += 15
		CoopWalkers.out[PAL] = _cart_pose(here.x, here.z, -0.5)
		if not farm._walkers.cart_target().is_empty():
			return "Offered a moving cart."
		CoopWalkers.out[PAL][4] = 0.0
		return "" if farm._walkers.cart_target().get("cart") == PAL else "Missed the stopped cart.")


func test_tool_key_in_the_seat() -> String:
	return _on_farm(func(farm: Node) -> String:
		if not _sit(farm, Vector3(-18, 0, -3)):
			return "Could not sit."
		farm._show_tools({})
		var tools: FarmTools = farm._toolbar.tools
		var number: int = tools.slots[-1]
		var hud: FieldPhoneHUD = farm._hud
		CoopWalkers.out[HOST][4] = 3.0
		hud._log_lines.clear()
		if tools.pick(number) or not CoopWalkers.driving.has(HOST) or CoopWalkers.asking:
			return "A refusal must keep the seat."
		if not "Stop the cart first." in "\n".join(hud._log_lines):
			return "The refusal was not said: %s" % [hud._log_lines]
		CoopWalkers.out[HOST][4] = 0.0
		tools.pick(number)
		return "" if not CoopWalkers.driving.has(HOST) and CoopWalkers.is_out(HOST) and not CoopWalkers.asking else "Still in the seat.")


## The prompt in the seat is what E and F do there.
func test_prompts_in_the_seat() -> String:
	return _on_farm(func(farm: Node) -> String:
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.stand(HOST, bay)
		farm._walkers._physics_process(0.016)
		if farm.verb_target().get("verb") == "Park the cart" or not farm._stall.can_open():
			return "The stall must open on foot."
		if not _sit(farm, Vector3(-26, 0, -12)):
			return "Could not sit."
		if farm.verb_target().get("verb") != "Park the cart":
			return "Seat prompt: %s" % farm.verb_target()
		if farm._animal_in_reach() or farm._larder_crate_in_reach() or not farm._tractor_target().is_empty():
			return "Work from the seat."
		var t := Shuttle.TERMINAL_AT
		CoopWalkers.out[HOST] = [t.x, 0.0, t.y, 0.0, 0.0]
		farm._walkers._physics_process(0.016)
		if farm._terminal_in_reach() and farm.verb_target() != farm._terminal_target():
			return "The terminal opens from the seat, so it must be shown."
		return "" if farm._terminal_in_reach() else "The terminal was not in reach.")


func test_seat_ends_through_the_real_ways_out() -> String:
	var left: Array = []
	var problem: String = _on_farm(func(farm: Node) -> String:
		if not _sit(farm, Vector3(-18, 0, -3)):
			return "Could not sit."
		farm._cart_key(HOST)
		if CoopWalkers.driving.has(HOST) or not CoopWalkers.is_out(HOST):
			return "The key did not let the driver out."
		farm._cart_key(HOST)
		CoopWalkers.out[HOST][2] = -4.0
		CoopWalkers._save_cart(HOST, GolfCart.transform_of(CoopWalkers.out[HOST]), 0.0, 0)
		farm.tree_exited.connect(func() -> void: left.append_array([CoopWalkers.driving.has(HOST), GameState.carts[HOST].at.origin.z]))
		return "" if CoopWalkers.driving.has(HOST) else "Could not sit again.")
	if problem != "":
		return problem
	if left != [false, -4.0]:
		return "Leaving the scene: %s" % [left]
	var net := Network.new()
	var all: Array = net._pair()
	var w: Node = all[2]
	_seat(w)
	w._on_walked(PAL, _cart_pose(15, -8.5), Time.get_ticks_msec() + 100)
	var saved: Node = CoopBeds.session
	CoopBeds.session = all[0]
	var why: String = w.farm.go_to_bed(PAL)
	CoopBeds.in_bed.erase(PAL)
	CoopBeds.session = saved
	if why != "" or w.driving.has(PAL) or w.farm.carts[PAL].at.origin.z != -8.5:
		return net._end_with("Going to bed: %s %s" % [why, w.farm.carts[PAL].at.origin])
	return net._end_with("")


## A routed rover waits for a cart, then gives up and says so once.
func test_autopilot_behind_a_cart() -> String:
	return _with_routes(_behind_a_cart)


## A cart right beside the rover does not hold it when its way leads off.
func test_autopilot_drives_away_from_a_cart() -> String:
	return _with_routes(_away_from_a_cart)


func test_a_new_route_starts_a_new_wait() -> String:
	return _with_routes(_new_route)


func _with_routes(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	var day: float = GameClock.elapsed_days
	var drivers: Dictionary = CoopRovers._drivers.duplicate()
	CoopRovers._drivers.clear()
	GameClock.elapsed_days = 0.5
	var problem: String = body.call()
	GameState._route_waits.clear()
	CoopRovers._drivers = drivers
	GameClock.elapsed_days = day
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _behind_a_cart() -> String:
	var rid: String = GameState.rover_for(HOST)
	GameState.park_rover(rid, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields")))
	if GameState.set_rover_route(rid, ["bram_bay", "crop_fields"], HOST) != "":
		return "No route."
	GameState.step_autopilot(0.5)
	var here: Transform3D = GameState.parked_rover_transform(rid)
	var ahead := here.origin + (RoverAutopilot.waypoint(here.origin, RoverAutopilot.stop_position("bram_bay")) - here.origin).normalized() * 2.0
	GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, ahead), "used": 0.0}
	var said: int = GameState.phone_count
	for i: int in 4:
		GameState.step_autopilot(1.0)
	if GameState.parked_rover_transform(rid) != here or not GameState.rover_routes.has(rid) or GameState.phone_count != said:
		return "It must wait a moment first."
	# The cart moves off: the wait starts again.
	var row: Dictionary = GameState.carts[HOST]
	GameState.carts.clear()
	GameState.step_autopilot(0.1)
	here = GameState.parked_rover_transform(rid)
	GameState.carts[HOST] = row
	GameState.step_autopilot(1.0)
	if not GameState.rover_routes.has(rid):
		return "The wait must start again."
	for i: int in 10:
		GameState.step_autopilot(1.0)
	if GameState.rover_routes.has(rid) or GameState.parked_rover_transform(rid) != here:
		return "The route must stop."
	return "" if GameState.phone_count == said + 1 and "cart is in the way" in GameState.phone_log[-1] else "Said %d times." % (GameState.phone_count - said)


## Starts a route and puts a cart `ahead` metres before the rover. Returns the rover's id.
func _route_with_cart(ahead: float) -> String:
	var rid: String = GameState.rover_for(HOST)
	GameState.park_rover(rid, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("crop_fields")))
	GameState.carts.clear()
	if GameState.set_rover_route(rid, ["bram_bay", "crop_fields"], HOST) != "":
		return ""
	GameState.step_autopilot(0.5)
	var here: Vector3 = GameState.parked_rover_transform(rid).origin
	var way := (RoverAutopilot.waypoint(here, RoverAutopilot.stop_position("bram_bay")) - here).normalized()
	GameState.carts[HOST] = {"at": Transform3D(Basis.IDENTITY, here + way * ahead), "used": 0.0}
	return rid


func _away_from_a_cart() -> String:
	var rid: String = _route_with_cart(-1.5)
	if rid == "":
		return "No route."
	var here: Vector3 = GameState.parked_rover_transform(rid).origin
	GameState.step_autopilot(0.1)
	return "" if GameState.parked_rover_transform(rid).origin != here and not GameState._route_waits.has(rid) else "Held by a cart behind it."


func _new_route() -> String:
	var rid: String = _route_with_cart(2.0)
	if rid == "":
		return "No route."
	GameState.step_autopilot(GameState.ROUTE_WAIT_S - 0.5)
	if not GameState._route_waits.has(rid) or GameState.set_rover_route(rid, ["bram_bay", "crop_fields"], HOST) != "":
		return "No wait, or no second route."
	GameState.step_autopilot(1.0)
	return "" if GameState.rover_routes.has(rid) else "The new route took over the old one's wait."


func test_hum_follows_and_fades() -> String:
	return _on_farm(func(farm: Node) -> String:
		if not _sit(farm, Vector3(-18, 0, -3)):
			return "Could not sit."
		var sounds: FarmSounds = farm.find_children("*", "FarmSounds", true, false)[0]
		var ear := Vector3(-18, 0, -3)
		sounds._hum_share = 0.0
		CoopWalkers.out[HOST][4] = 6.0
		sounds._step_wheels(ear, 0.1)
		var first: float = sounds._hum_share
		for i: int in 60:
			sounds._step_wheels(ear, 0.1)
		var full: float = sounds._hum_share
		if first <= 0.0 or full <= first or not is_equal_approx(sounds._hum.pitch_scale, 0.8):
			return "The hum must rise: %s %s" % [first, full]
		CoopWalkers.out[HOST][4] = 0.0
		sounds._step_wheels(ear, 0.05)
		if sounds._hum_share <= 0.0 or sounds._hum_share >= full:
			return "The hum must fade, not stop."
		for i: int in 60:
			sounds._step_wheels(ear, 0.1)
		if sounds._hum_share != 0.0:
			return "The hum must end."
		CoopWalkers.out[HOST][4] = 6.0
		for i: int in 60:
			sounds._step_wheels(ear + Vector3.RIGHT * 500, 0.1)
		return "" if sounds._hum_share == 0.0 else "Heard from across the farm.")


## A driven cart is sent with the farm about once a second, not with every step, and
## the place it is parked at arrives.
func test_a_driven_cart_is_not_sent_every_step() -> String:
	var play := Sync.new()
	return play._play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		var net := Network.new()
		var w: Node = net._walkers(host)
		var problem: String = _seat(w)
		var got: Array = [0, 0, 0]
		guest.state_received.connect(func(message: Dictionary) -> void:
			if message.has("part"):
				got[0] += 1
				got[1] += message.part.size())
		guest.commands.state.carts_changed.connect(func() -> void: got[2] += 1)
		var emitted: Array = [0]
		w.farm.carts_changed.connect(func() -> void: emitted[0] += 1)
		var z: float = -8.0
		var start: int = Time.get_ticks_msec() + 100000
		w._reach[PAL] = [0.8, start]
		for i: int in range(1, 201):
			z += 0.4 if i / 5 % 2 else -0.4
			w._on_walked(PAL, _cart_pose(15, z, 8), start + i * 50)
			host_sync.tick(start + i * 50)
			play._until(func() -> bool: return true)
		w.park_cart(PAL)
		host_sync.tick(start + 12000)
		var arrived: bool = play._until(func() -> bool: return guest.commands.state.carts.has(PAL) and guest.commands.state.carts[PAL].at.is_equal_approx(w.farm.carts[PAL].at) and is_equal_approx(guest.commands.state.carts[PAL].used, w.farm.carts[PAL].used))
		for node: Node in net._made:
			node.free()
		if problem != "" or emitted[0] < 150:
			return "The cart did not drive: %s %d" % [problem, emitted[0]]
		if not arrived:
			return "The parked cart did not arrive."
		return "" if got[2] <= 12 else "Sent %d times in 10 s" % got[2])
