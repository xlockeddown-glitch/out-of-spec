extends RefCounted
## Slice 565: co-op at the Umbra Society's standing stones.

const Net: GDScript = preload("res://tests/test_claim_coop.gd")
const BedsScript: GDScript = preload("res://scripts/autoload/CoopBeds.gd")
const ClockScript: GDScript = preload("res://scripts/autoload/GameClock.gd")

var net: Net = Net.new()


func _blink(farm: Node) -> void:
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = "blinked"
	farm.umbra_state = state
	farm.umbra_changed.emit()


func _pose(area_id: String, cell: Vector2i) -> Array:
	var at: Vector3 = WalkArea.get_area(area_id).cell_to_world(cell)
	return [at.x, at.y, at.z, 0.0, 0.0, area_id]


func test_guest_rides_out_back_two_guests_and_visibility() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_blink(farm)
		var g1: String = guest.commands.state.local_player_id
		var late: Node = net._join()
		if late == null:
			return "Second guest failed to join."
		CoopSession.players.assign(net._host_end.players)
		var g2: String = late.commands.state.local_player_id
		net._now += 1000000
		net._host_sync.tick(net._now)
		var w: Node = farm._walkers()
		# The host measures the guest's own steps: from the other end of the farm there is no ride.
		net._walk(g1, UmbraStone.stand_spot() + Vector2(UmbraStone.REACH + 0.2, 0.0))
		var far: Variant = net._ask(guest, &"umbra_ride", [UmbraSky.EAST])
		if not far is Dictionary or far.ok or far.line != UmbraMeters.line("too_far") or not w._side_passes.is_empty():
			return "A guest rode from too far off: %s" % [far]
		w.area_walked(g1, _pose(UmbraStone.id_of(UmbraSky.EAST), UmbraStone.LAND), Time.get_ticks_msec())
		if w.is_in_area(g1):
			return "A guest got to a stone with no yes from the host."
		for who: String in [g1, g2]:
			net._walk(who, UmbraStone.stand_spot())
		for answer: Variant in net._race(guest, late, &"umbra_ride", [UmbraSky.EAST]):
			if not answer is Dictionary or not answer.ok:
				return "Simultaneous ride refused: %s" % [answer]
		var e_id: String = UmbraStone.id_of(UmbraSky.EAST)
		var n_id: String = UmbraStone.id_of(UmbraSky.NORTH)
		for who: String in [g1, g2]:
			w.area_walked(who, _pose(e_id, UmbraStone.LAND), Time.get_ticks_msec())
			if not w.is_in_area(who, e_id):
				return "Guest %s not in East Stone." % who
		# Host at North Stone, guest at East Stone: don't see each other.
		w.enter_area(farm.local_player_id, n_id, _pose(n_id, UmbraStone.LAND).slice(0, 5))
		if w.area_poses(n_id).has(g1) or w.area_poses(e_id).has(farm.local_player_id):
			return "Players at different stones must not see each other."
		# Both at East Stone: see each other.
		w.enter_area(farm.local_player_id, e_id, _pose(e_id, UmbraStone.LAND).slice(0, 5))
		if not w.area_poses(e_id).has(g1) or not w.area_poses(e_id).has(farm.local_player_id):
			return "Players at same stone must see each other."
		# Guest puts meter B out, host sees it at camp rack.
		w.area_walked(g1, _pose(e_id, UmbraStone.SHELF), Time.get_ticks_msec() + 5000)
		var set_res: Variant = net._ask(guest, &"umbra_set", [UmbraSky.EAST, true])
		if not set_res is Dictionary or not set_res.ok:
			return "Guest could not set meter B: %s" % [set_res]
		if int(farm.umbra_state["out"]) & (1 << UmbraSky.EAST) == 0:
			return "Host did not see meter B out."
		# Guest rides back to rover stand spot.
		w.area_walked(g1, _pose(e_id, UmbraStone.ROVER), Time.get_ticks_msec() + 10000)
		w.leave_area(g1)
		if not w.is_out_on_farm(g1) or ClaimCase.foot_of(farm, g1).distance_to(UmbraStone.stand_spot()) > 0.1:
			return "Guest did not land beside rover."
		return "")


func test_guest_at_stone_at_0200() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_blink(farm)
		var gid: String = guest.commands.state.local_player_id
		var w: Node = farm._walkers()
		var clock: Node = ClockScript.new()
		var beds: Node = BedsScript.new()
		beds.start(net._host_end, clock)
		net._walk(gid, UmbraStone.stand_spot())
		var res: Variant = net._ask(guest, &"umbra_ride", [UmbraSky.SOUTH])
		if not res is Dictionary or not res.ok:
			beds.free()
			clock.free()
			return "Guest ride failed: %s" % [res]
		var s_id: String = UmbraStone.id_of(UmbraSky.SOUTH)
		w.area_walked(gid, _pose(s_id, UmbraStone.LAND), Time.get_ticks_msec())
		var held_days: float = GameClock.elapsed_days
		GameClock.elapsed_days = TunnelRecall.at_hour(1, 2.0)
		farm._tick_recall()
		var still_up: Array[String] = beds.still_up()
		var in_stone: bool = w.is_in_area(gid, s_id)
		# Morning, with the host on the farm all night: the guest is not stuck out there.
		GameClock.elapsed_days = TunnelRecall.at_hour(2, 6.5)
		farm._tick_recall()
		w.area_walked(gid, _pose(s_id, UmbraStone.ROVER), Time.get_ticks_msec() + 10000)
		w.leave_area(gid)
		var home: bool = w.is_out_on_farm(gid) and ClaimCase.foot_of(farm, gid).distance_to(UmbraStone.stand_spot()) < 0.1
		var again: Variant = net._ask(guest, &"umbra_ride", [UmbraSky.SOUTH])
		if not again is Dictionary or not again.ok:
			home = false
		GameClock.elapsed_days = held_days
		beds.free()
		clock.free()
		if not home:
			return "The guest can't get home in the morning, or ride again: %s" % [again]
		if not (gid in still_up) or not in_stone:
			return "Guest at stone at 02:00 should stay out and awake like Airing Cupboard: up=%s in=%s" % [still_up, in_stone]
		return "")
