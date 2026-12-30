extends RefCounted
## The motorcycle: five parts at Bram's bench, fast roads, and one friend in the sidecar.

const Stall := preload("res://tests/test_bram_stall.gd")
const Net := preload("res://tests/test_coop_walkers.gd")
const Electric := preload("res://tests/test_electric_wheels.gd")
const Saves := preload("res://tests/test_save_state.gd")
const Earn := preload("res://tests/test_earn_tractor.gd")
const HOST := "player_1"
const PAL := "player_2"
const T := BuiltWheels.TRAIL
const A := BuiltWheels.ATV
const M := BuiltWheels.MOTORCYCLE
const E := FirstWheels.ELECTRIC
const BIKE := Motorcycle.ID + PAL
const BUILD := &"build_ride"
const TUNE := &"calibrate_ride"
const AT := Vector3(15, 0, -8)


func _finish_quest(farm: Node, id: String) -> void:
	farm.quest_state[id] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 0}


func _parts(farm: Node, who: String) -> void:
	_finish_quest(farm, "the_gate_key")
	_finish_quest(farm, "old_props")
	var counts: Dictionary = farm.action_counts.get_or_add(who, {})
	counts["core_common"] = {"count": 12, "xp": 0}
	counts["core_rare"] = {"count": 3, "xp": 0}
	counts["wash_common"] = {"count": 6, "xp": 0}
	counts["wash_uncommon"] = {"count": 4, "xp": 0}
	counts["ride_distance"] = {"count": 100, "xp": 0}
	farm.gnat_books[who] = {"day": 0, "mask": 1, "seen": 1, "total": 25, "full": 0}
	farm.gnat_total = maxi(farm.gnat_total, 25 * farm.gnat_books.size())


func _own(farm: Node, who: String, last: String = M) -> void:
	for kind: String in [T, A, M]:
		if not FirstWheels.owns(farm.rides, who, kind):
			farm.built_rides.get_or_add(who, {})[kind] = [0, 0.0]
			farm._give_ride(who, kind)
		if kind == last:
			return


func test_parts_counts_and_hints() -> String:
	var farm := Saves.new()._make_state()
	var out: String = _counts_and_hints(farm)
	farm.free()
	return out


func _counts_and_hints(farm: Node) -> String:
	var parts: Array = BuiltWheels.RIDES[M].parts
	var fresh: Dictionary = BuiltWheels.progress(farm, HOST, M)
	if BuiltWheels.earned(fresh, M) != 0 or fresh.values().max() != 0:
		return "A new farm has parts: %s" % fresh
	var others: Array = BuiltWheels.RIDES[A].parts.map(func(part: Dictionary) -> String: return part.source)
	for part: Dictionary in parts:
		if BuiltWheels.hint(farm, HOST, part).strip_edges() == "" or part.source in others:
			return "No hint, or the ATV's own source: " + part.id
	# The locked quest says what comes first, one step at a time.
	if BuiltWheels.hint(farm, HOST, parts[0]) != "Reach lab level 10 for The Gate Key":
		return "First hint: " + BuiltWheels.hint(farm, HOST, parts[0])
	farm.lab_xp = farm.xp_for_level(10)
	if BuiltWheels.hint(farm, HOST, parts[0]) != "Finish The Gate Key for Bram first":
		return "Second hint: " + BuiltWheels.hint(farm, HOST, parts[0])
	_finish_quest(farm, "the_gate_key")
	if BuiltWheels.hint(farm, HOST, parts[0]) != "Reach lab level 12 for Old Props":
		return "Third hint: " + BuiltWheels.hint(farm, HOST, parts[0])
	farm.lab_xp = farm.xp_for_level(12)
	if BuiltWheels.hint(farm, HOST, parts[0]) != parts[0].hint:
		return "Last hint: " + BuiltWheels.hint(farm, HOST, parts[0])
	# The calls play itself makes, for the player who did the work.
	for rarity: String in ["common", "uncommon", "rare", "legendary"]:
		farm._award_xp("core_" + rarity, PAL)
		farm._award_xp("wash_" + rarity, PAL)
	farm._give_ride(PAL, "board")
	farm.add_ride_distance(1000.0, PAL)
	var have: Dictionary = BuiltWheels.progress(farm, PAL, M)
	if have.bike_motor != 4 or have.bike_sidecar != 4 or have.bike_tires <= 0:
		return "Play did not count: %s" % have
	if BuiltWheels.progress(farm, HOST, M) != fresh:
		return "One player's work counted for another."
	_parts(farm, HOST)
	if BuiltWheels.earned(BuiltWheels.progress(farm, HOST, M), M) != 5:
		return "Five parts expected: %s" % BuiltWheels.progress(farm, HOST, M)
	farm.action_counts[HOST].core_rare.count = 2
	var before: Dictionary = BuiltWheels.progress(farm, HOST, M)
	farm.action_counts[HOST].core_rare.count = 3
	var after: Dictionary = BuiltWheels.progress(farm, HOST, M)
	var news: Array[String] = BuiltWheels.news(before, after, M)
	return "" if news == ["Motor earned. 5 of 5 parts for the motorcycle."] else "News: %s" % [news]


func test_build_and_calibrate_solo_and_as_a_guest() -> String:
	return await Stall.new()._at_stall(func(ui: BramStallUI) -> String:
		var stall := Stall.new()
		var bay: Vector3 = BramBay.pose().origin
		CoopWalkers.out[PAL] = [bay.x, bay.y, bay.z, 0.0, 0.0]
		for who: String in [HOST, PAL]:
			_parts(GameState, who)
			_own(GameState, who, T)
			if FarmCommands.execute(who, BUILD, [M]) == "":
				return "Built before the ATV."
		if not stall._press(ui, "bench"):
			return "Could not open the bench."
		if ui._shown.any(func(row: Dictionary) -> bool: return "otorcycle" in row.text):
			return "The bench showed the motorcycle before the ATV."
		for who: String in [HOST, PAL]:
			_own(GameState, who, A)
			GameState.gnat_books[who].total = 24
			if FarmCommands.execute(who, BUILD, [M]) == "":
				return "Built one gnat short."
			GameState.gnat_books[who].total = 25
		CoopWalkers.out[PAL][0] += 60.0
		if FarmCommands.execute(PAL, BUILD, [M]) == "":
			return "Built away from the bench."
		CoopWalkers.out[PAL][0] = bay.x
		var credits: int = GameState.credits
		ui.refresh()
		if not stall._press(ui, M) or not FirstWheels.owns(GameState.rides, HOST, M):
			return "The host could not build at the bench."
		if FarmCommands.execute(HOST, BUILD, [M]) == "":
			return "Built it twice."
		if FarmCommands.execute(PAL, BUILD, [M]) != "" or not FirstWheels.owns(GameState.rides, PAL, M):
			return "The guest could not build."
		if GameState.credits != credits:
			return "The motorcycle cost credits."
		var mode: int = MinigameSettings.mode()
		MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
		var played: Array[String] = []
		ui.calibrate = func(kind: String) -> Array:
			played.append(kind)
			return [80]
		ui.turn()
		var tuned: bool = stall._press(ui, "calibrate_" + M)
		MinigameSettings.set_mode(mode)
		if not tuned or played != [M] or GameState.built_rides[HOST][M][0] != 2 or GameState.built_rides[HOST][A][0] != 0:
			return "The bench did not calibrate it alone: %s %s" % [played, GameState.built_rides[HOST]]
		GameState.built_rides[HOST][M] = [0, 0.0]
		var ranges: Array[float] = [3000.0, 3200.0, 3400.0, 3600.0]
		for grade: int in 4:
			GameState.built_rides[HOST][M] = [grade, 0.0]
			GameState.drain_ride(HOST, ranges[grade] - 1.0, M)
			if GameState.ride_charge(HOST, M) <= 0.0:
				return "Grade %d ran flat before %d m." % [grade, ranges[grade]]
			GameState.drain_ride(HOST, 1.0, M)
			if GameState.ride_charge(HOST, M) != 0.0:
				return "Grade %d still rides at %d m." % [grade, ranges[grade]]
		GameState.built_rides[HOST][M] = [0, 0.0]
		for who: String in [HOST, PAL]:
			GameState.drain_ride(who, 600.0, M)
			for grade: int in 4:
				if FarmCommands.execute(who, TUNE, [M, [0, 60, 80, 95][grade]]) != "" or GameState.built_rides[who][M] != [grade, 600.0]:
					return "Grade %d failed for %s." % [grade, who]
				if not is_equal_approx(GameState.ride_charge(who, M), 1.0 - 600.0 / ranges[grade]):
					return "Wrong range at grade %d." % grade
			if FarmCommands.execute(who, TUNE, [M, 60]) != "" or GameState.built_rides[who][M][0] != 3:
				return "A worse round lowered the grade."
		return "")


func test_speeds_against_the_other_rides() -> String:
	var path: float = FirstWheels.speed(M, true, 0.0)
	for kind: String in ["board", "scooter", E, T, A]:
		if path <= FirstWheels.speed(kind, true, 0.0):
			return "%s is as fast on a path." % kind
	if FirstWheels.speed(M, false, 0.0) >= FirstWheels.speed(A, false, 0.0):
		return "Open ground should be the ATV's."
	if FirstWheels.speed(M, false, 35.0) >= FirstWheels.speed(A, false, 35.0):
		return "Hills should be the ATV's."
	for smooth: bool in [true, false]:
		var alone: float = FirstWheels.speed(M, smooth, 0.0)
		var both: float = FirstWheels.speed(M, smooth, 0.0, false, true)
		if both >= alone or both < alone * 0.85:
			return "With a friend: %s against %s" % [both, alone]
	if FirstWheels.speed(M, true, 0.0, true) != FirstWheels.speed(A, true, 0.0, true):
		return "A flat one is pushed like the ATV."
	for grade: int in 4:
		if BuiltWheels.RIDES[M].ranges[grade] <= BuiltWheels.RIDES[A].ranges[grade]:
			return "The ATV goes farther at grade %d." % grade
	return ""


func test_host_checks_speed_charge_and_swaps() -> String:
	var net := Net.new()
	var helper := Electric.new()
	var w: Node = helper._rider(net)
	if helper._say(w, 1.0, 14.0, "@motorcycle", 10):
		return net._end_with("Rode a motorcycle nobody built.")
	_own(w.farm, PAL)
	if not helper._say(w, 1.2, 14.0, "@motorcycle", 100):
		return net._end_with("Refused an honest pose.")
	if helper._say(w, 2.5, 15.5, "@motorcycle", 200):
		return net._end_with("Accepted 15.5 m/s.")
	if helper._say(w, 60.0, 14.0, "@motorcycle", 210):
		return net._end_with("Accepted a leap.")
	var used: float = w.farm.built_rides[PAL][M][1]
	if used <= 0.0 or not helper._say(w, 2.1, 11.0, "@atv", 300):
		return net._end_with("Could not swap to the ATV, or no charge was used: %s" % used)
	if w.farm.built_rides[PAL][M][1] != used or w.farm.built_rides[PAL][A][1] <= 0.0:
		return net._end_with("The two batteries got mixed.")
	w.farm.drain_ride(PAL, 3000.0, M)
	if w.farm.ride_charge(PAL, M) != 0.0:
		return net._end_with("3000 m should empty it.")
	if helper._say(w, 3.4, 14.0, "@motorcycle", 400) or not helper._say(w, 2.5, 4.0, "@motorcycle", 410):
		return net._end_with("A flat motorcycle must be pushed.")
	w.farm._on_day_started(GameClock.get_day_index() + 1)
	return net._end_with("" if w.farm.ride_charge(PAL, M) == 1.0 else "It did not charge overnight.")


## PAL on a stopped motorcycle at AT, HOST on foot beside it.
func _parked(w: Node) -> void:
	w.farm.walkers_node = w
	_own(w.farm, PAL)
	w.riding.clear()
	w.in_zone.clear()
	w.farm.player_places.clear()
	w.farm.built_rides[PAL][M] = [0, 0.0]
	w.step_off(PAL)
	w.stand(PAL, AT, 0)
	w.stand(HOST, AT + Vector3.RIGHT * 2.0, 0)
	w.toggle_ride(PAL, M)


func test_who_may_climb_in() -> String:
	var net := Net.new()
	var w: Node = net._pair()[2]
	_parked(w)
	w.out[PAL][4] = 3.0
	if w.ride(HOST, BIKE) == "":
		return net._end_with("Climbed in on the move.")
	w.out[PAL][4] = 0.0
	w.stand(HOST, AT + Vector3.RIGHT * 9.0, 0)
	if w.ride(HOST, BIKE) == "":
		return net._end_with("Climbed in from 9 m.")
	w.stand(HOST, AT + Vector3.RIGHT * 2.0, 0)
	if w.ride(PAL, BIKE) == "":
		return net._end_with("The driver took the sidecar too.")
	w.stand("player_3", AT + Vector3.BACK * 2.0, 0)
	var why: String = w.ride("player_3", BIKE)
	if why != "" or w.free_seats(BIKE) != 0 or w.ride(HOST, BIKE) == "":
		return net._end_with("One seat, one friend: " + why)
	w.out[PAL][4] = 3.0
	if w.hop_off("player_3", 0, 0) == "":
		return net._end_with("Hopped out on the move.")
	w.out[PAL][4] = 0.0
	if w.hop_off("player_3", 0, 0) != "" or w.is_riding("player_3") or not w.is_out("player_3"):
		return net._end_with("Could not hop out when stopped.")
	why = _bad_spot(w, "player_3")
	if why != "":
		return net._end_with(why)
	# Nothing to climb into on any other ride, or once the charge is gone.
	w.farm.drain_ride(PAL, 3000.0, M)
	if w.ride(HOST, BIKE) == "":
		return net._end_with("Climbed into a flat motorcycle.")
	w._set_ride(PAL, A)
	return net._end_with("" if w.ride(HOST, BIKE) != "" else "An ATV has no sidecar.")


## Why the passenger's new spot is no good, or "".
func _bad_spot(w: Node, who: String) -> String:
	if w.is_riding(who) or not w.is_out(who):
		return "is not on foot"
	var at: Vector3 = w.spot(w.out[who])
	if GolfCart.flat(at).distance_to(GolfCart.flat(AT)) > GolfCart.REACH:
		return "was set down at %s" % at
	if GolfCart.flat(at).distance_to(GolfCart.flat(AT)) < 2.0 * Walker.RADIUS_M:
		return "stands on the driver"
	return "" if w._on_land(at) else "is in water"


func test_every_way_the_passenger_is_set_down() -> String:
	var net := Net.new()
	var all: Array = net._pair()
	var w: Node = all[2]
	var beds: Node = CoopBeds.session
	var ways: Dictionary[String, Callable] = {
		"step off": w.step_off.bind(PAL),
		"button": w.toggle_ride.bind(PAL, M),
		"swap": w._set_ride.bind(PAL, A),
		"finder": w.take_finder.bind(PAL),
		"flat": w.farm.drain_ride.bind(PAL, 3000.0, M),
		"gate": w._put_in_zone.bind(PAL, ZoneDepth.ZONE, 0, net._pose(0.0)),
		"dome": w._go_in.bind(PAL),
		"flight": func() -> void:
			w.farm._fly_party([PAL] as Array[String], Shuttle.PHOBOS, GameClock.elapsed_days + 0.5, false)
			w.farm.shuttle_trips.erase(PAL),
		"bed": func() -> void:
			CoopBeds.session = all[0]
			w.farm.go_to_bed(PAL)
			CoopBeds.in_bed.erase(PAL)
			CoopBeds.session = beds,
		"the driver's own word":func() -> void: w._on_walked(PAL, [AT.x, 0.0, AT.z, 0.0, 0.0], 5000),
		"gone": w._on_player_left.bind(PAL),
	}
	for way: String in ways:
		_parked(w)
		var why: String = w.ride(HOST, BIKE)
		if why != "" or not w.is_riding(HOST) or w.is_out(HOST):
			return net._end_with("Before %s, the seat refused: %s" % [way, why])
		ways[way].call()
		w.tick(Time.get_ticks_msec())
		why = _bad_spot(w, HOST)
		if why != "":
			return net._end_with("After %s the passenger %s." % [way, why])
	# A passenger who leaves frees the seat.
	_parked(w)
	w.stand("player_3", AT + Vector3.BACK * 2.0, 0)
	w.ride("player_3", BIKE)
	w._on_player_left("player_3")
	return net._end_with("" if w.free_seats(BIKE) == 1 else "The seat stayed taken.")


## A guest rides along with the host, and somebody who joins later sees them there.
func test_guest_passenger_and_late_joiner() -> String:
	var net := Net.new()
	var all: Array = net._pair()
	var mine: Node = all[2]
	var theirs: Node = all[3]
	var id: String = Motorcycle.ID + HOST
	mine.farm.walkers_node = mine
	for farm: Node in [mine.farm, theirs.farm]:
		_own(farm, HOST)
	mine.stand(HOST, AT)
	mine.stand(PAL, AT + Vector3.RIGHT * 2.0)
	mine.toggle_ride(HOST, M)
	if mine.ride(PAL, id) != "":
		return net._end_with("The guest could not climb in.")
	var tell := func(done: Callable) -> bool:
		return net._until(func() -> bool:
			mine.tick(Time.get_ticks_msec())
			return done.call())
	if not tell.call(func() -> bool: return theirs.riding.get(PAL) == id and theirs.rolling.get(HOST) == M):
		return net._end_with("The guest's screen does not show the seat.")
	var seat: Variant = theirs.rider_world_pos(PAL)
	if not seat is Vector3 or (seat as Vector3).distance_to(AT) > 2.0:
		return net._end_with("The passenger is shown at %s" % seat)
	var late: Node = net._session()
	var last: Node = net._walkers(late)
	_own(last.farm, HOST)
	late.join(net.LOCAL, all[0].port())
	if not tell.call(func() -> bool: return last.riding.get(PAL) == id and last.rolling.get(HOST) == M):
		return net._end_with("The late joiner sees %s, %s" % [last.riding, last.rolling])
	var moved := AT + Vector3.LEFT * 4.0
	mine.out[HOST] = [moved.x, moved.y, moved.z, 0.0, 0.0]
	if not tell.call(func() -> bool: return theirs.out.has(HOST) and theirs.spot(theirs.out[HOST]).distance_to(moved) < 0.1):
		return net._end_with("The guest never saw the ride move.")
	mine.toggle_ride(HOST, M)
	if not tell.call(func() -> bool: return not theirs.riding.has(PAL) and not last.riding.has(PAL) and theirs.out.has(PAL)):
		return net._end_with("Somebody still sees the passenger seated.")
	if not mine.is_out(PAL):
		return net._end_with("The guest was left nowhere.")
	var there: Vector3 = theirs.spot(theirs.out[PAL])
	if there.distance_to(mine.spot(mine.out[PAL])) > 0.1 or GolfCart.flat(there).distance_to(GolfCart.flat(moved)) > GolfCart.REACH:
		return net._end_with("The guest's screen put the passenger at %s" % there)
	return net._end_with("")


func test_passenger_is_not_set_down_in_shallow_water() -> String:
	var net := Net.new()
	var w: Node = net._pair()[2]
	# An east bank of any shallow water, facing north: a step west is in the water, a step east is open.
	var solids := GolfCart.solids_for(w.farm)
	var at := Vector2.INF
	for row: int in range(-Terrain.HALF_M * 2, Terrain.HALF_M * 2):
		for step: int in range(-Terrain.HALF_M * 2, Terrain.HALF_M * 2):
			var p := Vector2(step, row) * 0.5
			var wet := p + Vector2(-1.4, 0.0)
			if at.is_finite() or FirstWheels.wading(p) or not FirstWheels.wading(wet) or Terrain.is_deep(wet):
				continue
			var east := Transform3D(Basis.IDENTITY, GolfCart.ground(w.farm, p + Vector2(1.4, 0.0)))
			if GolfCart.clear(w.farm, "", east, solids, true):
				at = p
	if not at.is_finite():
		return net._end_with("No shore found.")
	var bike := Transform3D(Basis.IDENTITY, GolfCart.ground(w.farm, at))
	var spot: Vector3 = GolfCart.exit_beside(w.farm, bike)
	if not spot.is_finite() or FirstWheels.wading(GolfCart.flat(spot)):
		return net._end_with("Set down in the water at %s." % spot)
	return net._end_with("")


func test_passenger_is_not_set_down_inside_a_body_on_the_farm() -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		_own(GameState, PAL)
		var at := Vector3(-18, 0, -3)
		CoopWalkers.stand(PAL, at)
		CoopWalkers.toggle_ride(PAL, M)
		CoopWalkers.stand(HOST, at + Vector3.LEFT * 1.4)
		var why: String = CoopWalkers.ride(HOST, BIKE)
		if why != "":
			return "Could not climb in: " + why
		var bike := Transform3D(Basis.IDENTITY, GolfCart.ground(GameState, GolfCart.flat(at)))
		var posts: Array[Vector3] = []
		var free: Vector3 = GolfCart.exit_beside(GameState, bike)
		var post := func(p: Vector3) -> void:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(0.2, 2, 0.2)
			body.add_child(shape)
			body.position = p + Vector3.UP
			farm.add_child(body)
			posts.append(p)
		post.call(free)
		var other: Vector3 = GolfCart.exit_beside(GameState, bike)
		if not other.is_finite() or GolfCart.flat(other).distance_to(GolfCart.flat(free)) < 0.4:
			return "One blocked side: set down at %s." % other
		for offset: Vector3 in FarmWalkers.SPOTS:
			post.call(GolfCart.ground(GameState, GolfCart.flat(bike * (offset * Vector3(-0.7, 1, 0.7)))))
		if GolfCart.exit_beside(GameState, bike).is_finite() or CoopWalkers.hop_off(HOST, 0, 0) == "":
			return "Got out with every side blocked."
		# A forced exit looks further, so block the places it tries first too.
		var seat: Transform3D = CoopWalkers.vehicle(BIKE).at
		var slot: int = CoopWalkers.seat_index(HOST)
		for offset: Vector3 in FarmWalkers.seat_spots(slot) if slot >= 0 else FarmWalkers.spots_for(0):
			post.call(seat.origin + offset.rotated(Vector3.UP, seat.basis.get_euler().y))
		CoopWalkers.drop_passengers(BIKE)
		if not CoopWalkers.is_out(HOST):
			return "A forced exit left the passenger nowhere."
		var spot: Vector3 = CoopWalkers.spot(CoopWalkers.out[HOST])
		for p: Vector3 in posts:
			if GolfCart.flat(spot).distance_to(GolfCart.flat(p)) < Walker.RADIUS_M + 0.1:
				return "A forced exit set the passenger into a post at %s." % spot
		return "")


func test_passenger_gets_out_on_the_open_side() -> String:
	var net := Net.new()
	var w: Node = net._pair()[2]
	for yaw: float in [0.0, PI * 0.5, PI]:
		var bike := Transform3D(Basis(Vector3.UP, yaw), GolfCart.ground(w.farm, GolfCart.flat(AT)))
		var at := GolfCart.exit_beside(w.farm, bike)
		if not at.is_finite() or (bike.affine_inverse() * at).x > -1.0:
			return net._end_with("Set down at %s, on the sidecar's side." % (bike.affine_inverse() * at))
	return net._end_with("")


## The host drives with a passenger aboard. Leaves the bike's place.
func _take_pal_along(at: Vector3) -> String:
	_own(GameState, HOST)
	CoopWalkers.stand(HOST, at)
	CoopWalkers.toggle_ride(HOST, M)
	CoopWalkers.stand(PAL, at + Vector3.LEFT * 1.4)
	return CoopWalkers.ride(PAL, Motorcycle.ID + HOST)


func test_leaving_the_farm_sets_the_passenger_down_beside_the_bike() -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var at := Vector3(-18, 0, -3)
		var why := _take_pal_along(at)
		if why != "":
			return "Could not climb in: " + why
		var root := farm.get_parent()
		root.remove_child(farm)
		var riding: bool = CoopWalkers.is_riding(PAL)
		var spot: Vector3 = CoopWalkers.spot(CoopWalkers.out[PAL]) if CoopWalkers.out.has(PAL) else Vector3.INF
		root.add_child(farm)
		if riding or not spot.is_finite():
			return "The passenger was not set down."
		if GolfCart.flat(spot).distance_to(GolfCart.flat(at)) > GolfCart.REACH:
			return "Set down at %s, far from the bike." % spot
		return "")


func test_a_guest_leaving_the_farm_leaves_the_placing_to_the_host() -> String:
	var why: String = Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var no := _take_pal_along(Vector3(-18, 0, -3))
		if no != "":
			return "Could not climb in: " + no
		# The same screen as a guest's: it has no say over its passenger.
		FarmCommands.guest = true
		var root := farm.get_parent()
		root.remove_child(farm)
		var kept: bool = CoopWalkers.is_riding(PAL) and not CoopWalkers.out.has(PAL)
		root.add_child(farm)
		FarmCommands.guest = false
		return "" if kept else "The guest moved its own passenger.")
	if why != "":
		return why
	# The host's side, once the guest driver is heard from in another scene.
	var net := Net.new()
	var w: Node = net._pair()[2]
	_own(w.farm, PAL)
	w.stand(PAL, AT)
	w.toggle_ride(PAL, M)
	w.stand(HOST, AT + Vector3.LEFT * 1.4)
	why = w.ride(HOST, BIKE)
	if why != "":
		return net._end_with("Could not climb in: " + why)
	w.enter_area(PAL, BShift.ID)
	if w.is_riding(HOST) or not w.is_out(HOST):
		return net._end_with("The host did not set the passenger down.")
	var spot: Vector3 = w.spot(w.out[HOST])
	if GolfCart.flat(spot).distance_to(GolfCart.flat(AT)) > GolfCart.REACH:
		return net._end_with("Set down at %s, far from the bike." % spot)
	return net._end_with("")


func test_a_sidecar_with_no_pose_does_not_use_the_origin() -> String:
	var net := Net.new()
	var w: Node = net._pair()[2]
	w.riding[PAL] = Motorcycle.ID + HOST
	w.drop_passengers(Motorcycle.ID + HOST)
	var spot: Vector3 = w.spot(w.out[PAL])
	if GolfCart.flat(spot).distance_to(GolfCart.flat(w.farm._pad_spot())) > 5.0:
		return net._end_with("Set down at %s, not by the pad." % spot)
	return net._end_with("")


func test_a_host_passenger_hops_off_once() -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		var at := Vector3(-18, 0, -3)
		_own(GameState, PAL)
		CoopWalkers.stand(PAL, at)
		CoopWalkers.toggle_ride(PAL, M)
		CoopWalkers.stand(HOST, at + Vector3.LEFT * 1.4)
		var why: String = CoopWalkers.ride(HOST, BIKE)
		if why != "":
			return "Could not climb in: " + why
		var expected := GolfCart.exit_beside(GameState, CoopWalkers.vehicle(BIKE).at)
		farm._cart_key(PAL, BIKE)
		if CoopWalkers.is_riding(HOST) or not CoopWalkers.out.has(HOST):
			return "The host did not get out."
		var spot: Vector3 = CoopWalkers.spot(CoopWalkers.out[HOST])
		if GolfCart.flat(spot).distance_to(GolfCart.flat(expected)) > 0.05:
			return "Moved twice, to %s instead of %s." % [spot, expected]
		return "")


func test_sidecar_forgets_figures_that_are_done_with_it() -> String:
	var net := Net.new()
	var w: Node = net._pair()[2]
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var first := WalkerModel.new(PAL)
	var second := WalkerModel.new(PAL)
	root.add_child(first)
	root.add_child(second)
	var why := ""
	CoopWalkers.rolling[PAL] = M
	first.show_gear(PAL)
	CoopWalkers.rolling.erase(PAL)
	first.show_gear(PAL)
	if CoopWalkers.bike_nodes.has(PAL):
		why = "Kept a figure that got off."
	CoopWalkers.rolling[PAL] = M
	first.show_gear(PAL)
	second.show_gear(PAL)
	root.remove_child(first)
	if why == "" and CoopWalkers.bike_nodes.get(PAL) != second:
		why = "An old figure took the newer one's entry."
	root.remove_child(second)
	if why == "" and CoopWalkers.bike_nodes.has(PAL):
		why = "Kept a figure that left the tree."
	CoopWalkers.rolling.erase(PAL)
	for gone: Callable in [w._on_player_left.bind(PAL), w.forget]:
		w.bike_nodes[PAL] = first
		gone.call()
		if why == "" and w.bike_nodes.has(PAL):
			why = "Kept a figure after %s." % gone.get_method()
	first.free()
	second.free()
	return net._end_with(why)


func test_prompt_and_button_on_the_farm() -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		_own(GameState, HOST)
		CoopWalkers.toggle_ride(HOST, M)
		farm._walkers._physics_process(0.016)
		if not farm._walkers.cart_target().is_empty() or farm.verb_target().get("verb") == "Ride along":
			return "A prompt for an empty sidecar, playing alone."
		CoopWalkers.step_off(HOST)
		_own(GameState, PAL)
		var at := Vector3(-18, 0, -3)
		CoopWalkers.stand(PAL, at)
		CoopWalkers.toggle_ride(PAL, M)
		CoopWalkers.stand(HOST, at + Vector3.LEFT * 1.4)
		farm._walkers._physics_process(0.016)
		if farm.verb_target().get("verb") != "Ride along":
			return "No way to ride along: %s" % farm.verb_target()
		CoopWalkers.out[PAL][4] = 3.0
		if not farm._walkers.cart_target().is_empty():
			return "Offered a moving sidecar."
		CoopWalkers.out[PAL][4] = 0.0
		for on: bool in [true, false]:
			farm._cart_key(PAL, BIKE)
			if CoopWalkers.is_riding(HOST) != on or CoopWalkers.is_out(HOST) == on or CoopWalkers.asking:
				return "Seat %s." % on
			farm._walkers._process(0.016)
		return "" if CoopWalkers.spot(CoopWalkers.out[HOST]).distance_to(at) <= GolfCart.REACH else "Hopped out far away.")


func test_toolbar_and_seated_pose() -> String:
	return Earn.new()._on_the_farm(GameState.TRACTOR_JOB_DONE, func(farm: Node) -> String:
		_own(GameState, HOST)
		var bar: FarmToolbar = farm._toolbar
		bar.sync(false)
		bar.tools.pick(FarmTools.Tool.ATV)
		bar.tools.step(1)
		if bar.tools.picked() != FarmTools.Tool.MOTORCYCLE:
			return "The step past the ATV missed it."
		var area := Rect2(0, 0, 640, 576)
		var off: Dictionary[FarmTools.Tool, String] = {}
		bar.present(area, "", off)
		bar.tools.pick(FarmTools.Tool.HANDS)
		var keys := preload("res://tests/test_toolbar.gd").new()
		var at: Vector2 = bar.get_global_transform() * bar.slot_rect(bar._slots.find(FarmTools.Tool.MOTORCYCLE)).get_center()
		if not bar.switch(keys._wheel(MOUSE_BUTTON_LEFT, at), area, false) or bar.tools.picked() != FarmTools.Tool.MOTORCYCLE:
			return "A click did not pick it."
		# On by key, off by pad: the events the farm really reads.
		var spot := Vector3(4.0, 0.05, 2.0)
		CoopWalkers.stand(HOST, spot)
		farm._walkers._own.position = spot
		for kind: String in ["InputEventKey", "InputEventJoypadButton"]:
			var press: InputEvent = InputMap.action_get_events(&"interact").filter(func(event: InputEvent) -> bool: return event.is_class(kind))[0].duplicate()
			for down: bool in [true, false]:
				press.pressed = down
				(Engine.get_main_loop() as SceneTree).root.push_input(press.duplicate())
			if (CoopWalkers.rolling.get(HOST) == M) != (kind == "InputEventKey"):
				return "%s: riding is %s" % [kind, CoopWalkers.rolling]
		CoopWalkers.toggle_ride(HOST, M)
		var model: WalkerModel = farm._walkers._own.model
		model.show_gear(HOST)
		model._motion.ride(model, M, 0.05)
		if WalkerModel.RIDE_MODELS[M] != Motorcycle.MODEL or model._legs[0].rotation.x <= 0.5:
			return "No stand-in model, or the rider stands up."
		CoopWalkers.step_off(HOST)
		bar.sync(true)
		return "" if FarmTools.Tool.MOTORCYCLE not in bar.tools.slots else "It stayed on the bar in the rover.")


func test_save_old_save_and_bad_values() -> String:
	var farm := Saves.new()._make_state()
	var out: String = _saves(farm)
	farm.free()
	return out


func _saves(farm: Node) -> String:
	farm.guest_ids["guest"] = PAL
	farm.next_player_number = 3
	_parts(farm, PAL)
	_own(farm, PAL, A)
	farm.built_rides[PAL][A] = [2, 100.0]
	var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	_own(farm, PAL)
	farm.built_rides[PAL][M] = [3, 3599.5]
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var why: String = farm.farm_from_dict(old)
	if why != "" or FirstWheels.owns(farm.rides, PAL, M) or farm.built_rides[PAL][A] != [2, 100.0]:
		return "A save from before the motorcycle: " + why
	if BuiltWheels.earned(BuiltWheels.progress(farm, PAL, M), M) != 5:
		return "An old farm lost its credit: %s" % BuiltWheels.progress(farm, PAL, M)
	why = farm.farm_from_dict(saved)
	if why != "" or farm.built_rides[PAL][M] != [3, 3599.5] or not FirstWheels.owns(farm.rides, PAL, M):
		return "The round trip lost it: " + why
	for pair: Variant in [null, [], [4, 0.0], [-1, 0.0], [0, -1.0], [0, NAN], [0, INF], [0, 3000.1], [3, 3600.1]]:
		if farm.farm_dict_problem(saved.merged({"built_rides": {PAL: {T: [0, 0.0], A: [0, 0.0], M: pair}}}, true)) == "":
			return "Accepted %s." % [pair]
	var rides: Dictionary = saved.rides.duplicate(true)
	rides[PAL].owned = [T, M]
	if farm.farm_dict_problem(saved.merged({"rides": rides, "built_rides": {PAL: {T: [0, 0.0], M: [0, 0.0]}}}, true)) == "":
		return "Accepted a motorcycle without its ATV."
	return ""
