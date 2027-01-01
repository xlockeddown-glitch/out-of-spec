extends RefCounted

const Solo := preload("res://tests/test_well_wandered.gd")
const N := Solo.N
const P := Solo.P
const ID: String = P.ID
var net := preload("res://tests/test_claim_coop.gd").new()

func _start(farm: Node) -> void:
	Solo.Offers._before_patch(farm)
	farm.side_quests()
	net._host_sync.send_farm()

func _same(farm: Node, guest: Node) -> bool:
	net._host_sync.send_farm()
	return net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state)

func test_guest_and_late_join() -> String:
	for pick: String in ["share", "back"]:
		var why: String = net._play(_guest.bind(pick))
		if why != "": return why
	return ""

func _guest(farm: Node, guest: Node, pick: String) -> String:
	_start(farm)
	var who: String = guest.commands.state.local_player_id
	var xp: int = farm.lab_xp
	for deed: Array in Solo.deeds(pick):
		var action := StringName("side_" + deed[1])
		var args: Array = [ID, deed[2]]
		farm._walkers().in_area.erase(who)
		net._park(who, P.stake_at(farm))
		if net._ask(guest, action, args).ok: return "Worked from a rover %s" % [deed]
		Solo.stand(farm, who, "stake" if deed[0] != "stake" else "hatch")
		if net._ask(guest, action, args).ok: return "Worked from elsewhere %s" % [deed]
		Solo.stand(farm, who, deed[0])
		var reply: Variant = net._ask(guest, action, args)
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != deed[3] or not _same(farm, guest): return "%s got %s" % [deed, reply]
		if deed[0] == "hatch" and not net._ask(guest, &"nought_enter").ok: return "Guest locked out."
	var late: Node = net._join()
	if late == null: return "No late join."
	var copy: Node = late.commands.state
	if not N.is_open(copy) or copy.side_state[ID].pick != pick or P.stake_at(copy) != P.stake_at(farm): return "Late join missed the ending."
	return "" if QuestEngine.is_done(copy, ID) and copy.lab_xp == xp + 80 else "Wrong pay."

func test_build_over_stake_and_leave_mid_reading() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		var copy: Node = guest.commands.state
		var who: String = copy.local_player_id
		var old := Vector2.INF
		for pair: Array in ClaimCase.draw_secret(farm.world_seed).seams:
			farm.claim_state.stake = {"good": true, "seam": pair}
			var pad: Dictionary = WellRig.pad_for(farm)
			farm.well_state.site = [pad.site.x, pad.site.y]
			farm.well_state.cell0 = [pad.cell0.x, pad.cell0.y]
			var spot: Vector2 = P.stake_at(farm)
			if StonePieces.problem(Terrain.cell_at(spot), StonePieces.WALL, farm.stone_pieces, [], farm.dug, farm.world_seed) == "":
				old = spot
				break
		if not old.is_finite(): return "Need buildable ground."
		farm.claim_state.stake = {}
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return copy.well_state == farm.well_state and P.stake_at(copy) == old):
			return "Wrong starting stake %s" % [net._stopped]
		farm.stone_pieces[Terrain.cell_at(old)] = StonePieces.WALL
		var at: Vector2 = P.stake_at(farm)
		net._host_sync.send_farm()
		if at == old or not net._both(func() -> bool: return copy.stone_pieces == farm.stone_pieces and P.stake_at(copy) == at):
			return "The guest lost the moved stake. %s %s %s" % [old, at, net._stopped]
		Solo.stand(farm, who, "stake")
		if not net._ask(guest, &"side_step", [ID, "talk"]).ok: return "Can't use moved stake."
		Solo.stand(farm, who, "gauge")
		if not net._ask(guest, &"side_read", [ID, 0]).ok: return "Guest missed the first reading."
		guest.leave()
		if not net._both(func() -> bool: return net._host_end.players.size() == 1): return "Guest did not leave."
		Solo.stand(farm, Solo.Host, "gauge")
		for i: int in range(1, 4): farm.side_read(ID, i)
		return "" if farm.side_answer(ID, 7.7).ok else "Lost the guest's reading.")

func test_shared_depths_and_races() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		var who: String = guest.commands.state.local_player_id
		farm.side_state[ID].stage = "asked"
		for id: String in [who, Solo.Host]: Solo.stand(farm, id, "gauge")
		net._see([guest])
		for i: int in 4:
			var answer: Dictionary = farm.side_read(ID, i) if i < 2 else net._ask(guest, &"side_read", [ID, i])
			if not answer.ok: return "Missing depth."
		var start: float = GameClock.elapsed_days
		net._see([guest])
		var pending: Array = net._request(guest, &"side_answer", [ID, 15.0])
		var first: Dictionary = farm.side_answer(ID, 15.0)
		if not net._both(func() -> bool: return not pending.is_empty()) or pending[0].line != P.line("together") or not first.line.contains(P.line("end")):
			return "Two guesses counted."
		if absf((GameClock.elapsed_days - start) * 1440 - 60) > 1e-6 or not farm.side_answer(ID, 7.7).ok: return "Wrong cost or retry."
		for id: String in [who, Solo.Host]: Solo.stand(farm, id, "stake")
		farm.side_state[ID].stage = "told"
		net._see([guest])
		var choice: Array = net._request(guest, &"side_choose", [ID, "share"])
		if not farm.side_choose(ID, "back").ok or not net._both(func() -> bool: return not choice.is_empty()) or choice[0].ok: return "Two choices."
		return "" if _same(farm, guest) and farm.side_state[ID].pick == "back" else "Different signs.")

func _pose(w: Node, who: String, cell: Vector2i, now: int) -> void:
	var at: Vector3 = WalkArea.get_area(N.ID).cell_to_world(cell)
	w.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, N.ID], now)

func test_both_exits_together_and_guest_alone() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_start(farm)
		var w: Node = farm._walkers()
		var who: String = guest.commands.state.local_player_id
		net._walk(who, N.FRONT)
		guest.commands.state.side_state[ID].stage = "open"
		var start: float = GameClock.elapsed_days
		if net._ask(guest, &"nought_enter").ok or w._side_passes.has(who) or GameClock.elapsed_days != start:
			return "A stale screen opened the hatch."
		farm.side_state[ID].stage = "open"
		net._walk(who, N.BACK)
		w.open_side_door(who, N.ROPE)
		_pose(w, who, N.HOIST, Time.get_ticks_msec())
		if w.is_in_area(who) or net._ask(guest, &"nought_enter").ok: return "Entered by rope."
		net._park(who, N.FRONT)
		if net._ask(guest, &"nought_enter").ok: return "Rover went down."
		for together: bool in [false, true]:
			for door: String in [N.DOOR, N.ROPE]:
				net._walk(who, N.FRONT)
				net._walk(Solo.Host, N.FRONT)
				var request: Array = net._request(guest, &"nought_enter")
				if together and not farm.nought_enter(Solo.Host).ok: return "Host locked out."
				if not net._both(func() -> bool: return not request.is_empty()) or not request[0].ok: return "Guest locked out."
				var now: int = Time.get_ticks_msec()
				_pose(w, who, N.LADDER, now)
				if not w.is_in_area(who, N.ID) or net._ask(guest, &"side_read", [ID, 4]).ok: return "Wrong landing or remote mark."
				var cell: Vector2i = N.LADDER if door == N.DOOR else N.HOIST
				if together:
					_pose(w, Solo.Host, N.LADDER, now)
					_pose(w, Solo.Host, cell, now + 5000)
					if not w.is_in_area(Solo.Host, N.ID): return "Host missed the ladder."
					w.leave_area(Solo.Host)
					SideRooms.set_arrival(door)
					if SideRooms.take_arrival(farm).spot != SideRooms.farm_spot(door, farm): return "Host exit."
				_pose(w, who, cell, now + 5000)
				w.leave_area(who)
				if ClaimCase.foot_of(farm, who) != (N.FRONT if door == N.DOOR else N.BACK): return "Guest exit " + door
		return "")
