extends RefCounted

const Solo := preload("res://tests/test_watches.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const G := preload("res://scripts/world/winter_garden.gd")
const ID: String = WatchesQuest.ID
const HOST: String = GameState.HOST_PLAYER_ID
var net := Net.new()

func _start(farm: Node, plan: String) -> void:
	Solo.Loads._before_watches(farm)
	farm.quiet_state.beds.plan = plan
	farm.side_quests()

func _flight(farm: Node, guest: Node, role: String, plan: String, pick: String) -> String:
	_start(farm, plan)
	var end: Node = guest if role == "guest" else net._host_end
	var who: String = net._id(end)
	var xp: int = farm.lab_xp
	var cr: int = farm.credits
	Solo.stand(farm, QuietHouse.CELLS.philippa, QuietHouse.ID, who)
	if not net._ask(end, &"side_step", [ID, "talk"]).ok:
		return "Talk refused."
	Solo.stand(farm, G.CLOCK, QuietHouse.ID, who)
	for i: int in 7:
		if not net._ask(end, &"side_read", [ID, i]).ok:
			return "Missing watch %d." % i
	for value: float in [3, 240]:
		if not net._ask(end, &"side_answer", [ID, value]).ok:
			return "Answer refused at %s." % value
	for task: Array in [["crank", 12, &"side_step", "open"], ["noon", 12, &"side_read", 7], ["radio", 14, &"side_step", "play"]]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, task[1])
		Solo.stand(farm, G.CELLS[task[0]], G.ID, who)
		if not net._ask(end, task[2], [ID, task[3]]).ok:
			return "Refused %s." % task[0]
	Solo.stand(farm, G.CLOCK, QuietHouse.ID, who)
	if not net._ask(end, &"side_choose", [ID, pick]).ok or farm.lab_xp != xp + 100 or farm.credits != cr or not QuestEngine.is_done(farm, ID):
		return "Wrong ending or reward."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(19, 14)
	net._host_sync.send_farm()
	if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
		return "Missing book."
	var late: Node = net._join()
	if late == null:
		return "Late join failed."
	var copy: Node = late.commands.state
	var row: Dictionary = copy.side_state[ID]
	return "" if G.green(row, 19) and G.is_open(copy) and row.found == 255 and row.pick == pick and row.by == who and row.wait_until == 9 and BedsCase.lived(copy.quiet_state) == plan else "Late guest missed board, door or choice."

func test_host_and_guest_each_play_both_plans_and_endings() -> String:
	for role: String in ["host", "guest"]:
		for plan: String in BedsCase.PLANS:
			for pick: String in WatchesQuest.OPTIONS:
				var why: String = net._play(_flight.bind(role, plan, pick))
				if why != "":
					return "%s %s %s. %s" % [role, plan, pick, why]
	return ""

func test_shared_watches_and_simultaneous_answers() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_start(farm, "one")
		var who: String = net._id(guest)
		Solo.stand(farm, QuietHouse.CELLS.philippa)
		farm.side_step(ID, "talk")
		Solo.stand(farm, G.CLOCK)
		var start: float = GameClock.elapsed_days
		for area: String in [G.ID, QuietHouse.ID]:
			Solo.stand(farm, G.CLOCK if area == G.ID else Vector2i(1, 1), area, who)
			if net._ask(guest, &"side_read", [ID, 0]).ok or GameClock.elapsed_days != start or farm.side_state[ID].found:
				return "Guest used wrong room or host's pose."
		Solo.stand(farm, G.CLOCK, QuietHouse.ID, who)
		for i: int in 5:
			if not net._ask(guest if i % 2 else net._host_end, &"side_read", [ID, i]).ok:
				return "Lost tag."
		for pair: Array in [[&"side_read", 5, 6], [&"side_answer", 7.0, 2.0]]:
			FarmCommands.guest = true
			var remote: Array = net._send(guest, pair[0], [ID, pair[1]])
			FarmCommands.guest = false
			var local: Array = net._send(net._host_end, pair[0], [ID, pair[2]])
			if not net._both(func() -> bool: return not remote.is_empty() and not local.is_empty()) or farm.side_state[ID].found != (127 if pair[0] == &"side_read" else 127 | WatchesQuest.HINT):
				return "Lost simultaneous requests."
			if pair[0] == &"side_answer" and (remote[0].line != WatchesQuest.line("together") or farm.side_state[ID].value != 2 or not is_equal_approx(GameClock.elapsed_days - start, 1.0 / 24)):
				return "Two charges or lost hint. %s %s" % [remote, local]
		return "")

func test_crossing_both_ways_and_leaving_together() -> String:
	var netroom := preload("res://tests/test_side_rooms_coop.gd").new()
	netroom._open(true)
	var host: Node = netroom._hw
	_start(host.farm, "one")
	host.farm.side_state[ID].stage = "timed"
	host.open_quiet_door(netroom._gid)
	netroom._walk(QuietHouse.ID, G.GLASS)
	for next: String in [G.ID, QuietHouse.ID, G.ID]:
		var other: String = QuietHouse.ID if next == G.ID else G.ID
		var here: Vector3 = WalkArea.get_area(next).cell_to_world(G.HOUSE if next == G.ID else G.GLASS)
		host.area_moved(next, here, 0, 0)
		netroom._gw.leave_area(netroom._gid)
		host.leave_area(HOST)
		netroom._deliver()
		host.area_moved(other, WalkArea.get_area(other).cell_to_world(SideRooms.end_in(SideRooms.door(G.DOOR), other).land), 0, 0)
		netroom._walk(next, SideRooms.end_in(SideRooms.door(G.DOOR), next).land)
		netroom._tell()
		if not netroom._in(next) or not host.is_in_area(HOST, other) or not netroom._gw.area_poses(other).has(HOST):
			return netroom._done("Crossing lost a walker at " + next)
	netroom._walk(G.ID, G.FRONT)
	host.area_moved(G.ID, WalkArea.get_area(G.ID).cell_to_world(G.FRONT), 0, 0)
	host.leave_area(HOST)
	netroom._leave()
	var at: Vector3 = SideRooms.farm_spot(G.STEP, host.farm)
	if not host.is_out_on_farm(netroom._gid) or host.spot(host.out[netroom._gid]) != at or host.is_in_area(HOST):
		return netroom._done("Front step missed.")
	host.open_side_door(netroom._gid, G.STEP)
	return netroom._done("" if host._side_passes.get(netroom._gid, []).is_empty() else "Entered through the step.")

func test_guest_leaves_after_the_proof() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_start(farm, "one")
		var who: String = net._id(guest)
		farm.side_state[ID].merge({"stage": "clear", "found": 127}, true)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(9, 12)
		Solo.stand(farm, G.CELLS.noon, G.ID, who)
		if not net._see([guest]) or not net._ask(guest, &"side_read", [ID, 7]).ok:
			return "The guest missed the noon line."
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID].stage == "proved"):
			return "The proof didn't reach the guest."
		for minute: int in [839, 840, 899, 900]:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, minute / 60.0)
			var away: bool = minute in [840, 899]
			if WatchesQuest.philippa_in_garden(guest.commands.state) != away or WatchesQuest.philippa_in_garden(farm) != away:
				return "The two farms disagree at minute %d." % minute
		guest.leave()
		if not net._both(func() -> bool: return net._host_end.players.size() == 1):
			return "The guest didn't leave."
		CoopSession.players.assign(net._host_end.players)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 14)
		Solo.stand(farm, G.CELLS.radio, G.ID)
		return "" if farm.side_step(ID, "play").ok and farm.side_state[ID].found == 255 else "The guest took the proof along.")
