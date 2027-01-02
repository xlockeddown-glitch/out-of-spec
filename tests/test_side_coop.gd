extends RefCounted

const Net := preload("res://tests/test_burrow_coop.gd")
const Case := preload("res://tests/test_side_case.gd")
const Farm := Case.Farm
const ID: String = Case.ID
var net := Net.new()

func _play(body: Callable) -> String:
	return Case.fixture(net._play.bind(body))

func test_host_and_guest_on_each_deck() -> String:
	for place: String in ["host", "area", "moon"]:
		var issue: String = _play(func(farm: Farm, guest: Node) -> String:
			var end: Node = net._host_end if place == "host" else guest
			var who: String = net._id(end)
			var walkers: Node = net._host_walkers()
			walkers.stand(Case.HOST, Vector3.ZERO)
			if place != "host" and net._ask(guest, &"side_step", [ID, "talk"]).line != "Walk here.":
				return "The guest used the host's walker."
			if place == "area":
				walkers.enter_area(who, BurrowEnd.ID)
			if place == "moon":
				farm.player_places[who] = [Shuttle.PHOBOS, 0]
				walkers._moon_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, CoopWalkers.moon_tag(Shuttle.PHOBOS)], Time.get_ticks_msec())
			var xp: int = farm.lab_xp
			var cr: int = farm.credits
			for task: Array in [[&"side_step", "talk"], [&"side_read", 0], [&"side_read", 1], [&"side_read", 2],
					[&"side_answer", 6.0], [&"side_choose", "pea"], [&"side_choose", "bean"]]:
				var reply: Variant = net._ask(end, task[0], [ID, task[1]])
				if not reply is Dictionary or not reply.ok or farm.side_state[ID].by != who:
					return "%s failed at %s with %s." % [place, task, reply]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state and guest.commands.state.lab_xp == xp + 60):
				return "A guest missed a change."
			var late: Node = net._join()
			if late == null or late.commands.state.side_state != farm.side_state:
				return "A late guest missed the book."
			return "" if farm.lab_xp == xp + 60 and farm.credits == cr and QuestEngine.is_done(farm, ID) else "Wrong pay.")
		if issue != "":
			return issue
	return ""

func test_two_answers_in_flight() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		var other: Node = net._join()
		if other == null:
			return "Second guest missing."
		CoopSession.players.assign(net._host_end.players)
		for end: Node in [guest, other]:
			net._host_walkers().stand(net._id(end), Vector3.ZERO)
		farm.side_state[ID].stage = "ask"
		if not net._see([guest, other]):
			return "A guest doesn't see the question."
		var writes: Array = []
		farm.side_changed.connect(func() -> void: writes.append(farm.side_state[ID].by))
		for value: float in [4.0, 6.0]:
			var before: float = GameClock.elapsed_days
			FarmCommands.guest = true
			var a: Array = net._send(guest, &"side_answer", [ID, value])
			var b: Array = net._send(other, &"side_answer", [ID, value])
			FarmCommands.guest = false
			if not net._both(func() -> bool: return not a.is_empty() and not b.is_empty()):
				return "Missing reply."
			var lines: Array = [a[0].line, b[0].line]
			# Both wrong answers were judged. Each costs exactly 60 minutes.
			if value == 4.0:
				if lines.count("Try again. Add them.") != 2 or writes.size() != 2 or absf(GameClock.elapsed_days - before - 2.0 / 24.0) > 1e-9:
					return "Expected two hints and two hours."
			elif "Six!" not in lines or "It was six." not in lines or writes.size() != 3 or GameClock.elapsed_days != before:
				return "Two correct answers should count once."
		return "")

func test_bucket() -> String:
	return _play(func(farm: Farm, guest: Node) -> String:
		var host: Node = net._host_end
		var peer: int = host._links.keys().front()
		net._host_walkers().stand(net._id(guest), Vector3.ZERO)
		farm.side_state[ID].stage = "read"
		net._refill()
		var heard: Array = []
		farm.side_changed.connect(func() -> void: heard.append(true))
		var before: float = GameClock.elapsed_days
		for i: int in 25:
			# Only the overflow packets name the second reading.
			var packet: PackedByteArray = var_to_bytes([Net.SessionScript.COMMAND, i, "side_read", [ID, int(i >= 20)]])
			if host._host_read(peer, packet, host._links[peer].at, true) != (i < 20):
				return "Wrong bucket limit."
		return "" if farm.side_state[ID].found == 1 and heard.size() == 1 and GameClock.elapsed_days == before else "Overflow counted.")

func test_tunnel_tables_refuse_guests_at_home_in_transit_and_in_camp() -> String:
	return net._play(func(farm: Farm, guest: Node) -> String:
		var fixture := preload("res://tests/test_bait_siphon_quest.gd")
		var who: String = net._id(guest)
		for zone: String in TunnelBench.JOBS:
			var id: String = TunnelBench.JOBS[zone]
			fixture.offer(farm, zone, 20)
			farm.player_places[who] = [ZonePresence.FARM, 0]
			var home: Variant = net._ask(guest, &"side_step", [id, "talk"])
			fixture.arrive(farm, who, zone, id)
			farm._in_transit[who] = 1
			var transit: Variant = net._ask(guest, &"side_step", [id, "talk"])
			farm._in_transit.erase(who)
			farm._campers[who] = true
			farm._beds().in_bed.append(who)
			var camp := farm.side_step(id, "talk", who)
			farm._beds().in_bed.erase(who)
			farm._campers.erase(who)
			for reply: Variant in [home, transit, camp]:
				if not reply is Dictionary or reply.ok or farm.side_state[id] != SideCase.EMPTY:
					return id + " accepted an absent player."
			var here: Variant = net._ask(guest, &"side_step", [id, "talk"])
			if not here is Dictionary or not here.ok or farm.side_state[id].stage == "":
				return id + " refused a guest at the table."
		return "")
