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


func test_lake_jobs_take_guest_commands_at_their_actual_stops() -> String:
	const Offers := preload("res://tests/test_load_offers.gd")
	const Lamp := preload("res://scripts/quest/lake_overflow_quest.gd")
	const Nap := preload("res://scripts/quest/umbra_blanket_quest.gd")
	const Paint := preload("res://scripts/quest/umbra_crescent_quest.gd")
	var overflow: Array = []
	for i: int in Lamp.FLOATS.size():
		overflow.append_array([Lamp.FILL, Lamp.SELECT + i, [&"side_read", Lamp.HOLD_READ], Lamp.JUG])
	overflow.append(Lamp.THROW)
	var jobs: Array = [
		[Lamp.ID, Offers._before_sunken_lamp, PuckerCase.ODILE_AT, overflow, "lit"],
		[Nap.ID, Offers._before_noon_nap, UmbraQuests.spot(UmbraQuests.HESTER),
			[Nap.HANG, Nap.HANG + 1, Nap.HANG + 2, 10.0, 6.0, Nap.HANG + 3, Nap.HANG + 4, Nap.HANG + 5, Nap.LOOK, Nap.PEG], "done"],
		[Paint.ID, Offers._before_moon_paint, Paint.spot(),
			[Paint.TRACE, Paint.THIN_SQUARE, Paint.CUT, Paint.estimate(false)], "done"],
	]
	for job: Array in jobs:
		var issue: String = net._play(_lake_job.bind(job))
		if issue != "":
			return "%s: %s" % [job[0], issue]
	return ""


func _lake_job(farm: Node, guest: Node, job: Array) -> String:
	var id: String = job[0]
	job[1].call(farm)
	farm.side_quests()
	var who: String = net._id(guest)
	var start: float = GameClock.elapsed_days
	net._walk(Case.HOST, job[2])
	net._walk(who, Vector2.ZERO)
	var too_far: Variant = net._ask(guest, &"side_step", [id, "talk"])
	if not too_far is Dictionary or too_far.ok or SideCase.stage_of(farm, id) != "":
		return "The guest used the host's reach."
	net._walk(who, job[2])
	farm._in_transit[who] = [ZonePresence.FARM, 0]
	var traveling: Dictionary = farm.side_step(id, "talk", who)
	farm._in_transit.erase(who)
	var beds: Object = farm._beds()
	var held_bed: Array[String] = beds.in_bed.duplicate()
	beds.in_bed.append(who)
	farm._campers[who] = {}
	var camping: Dictionary = farm.side_step(id, "talk", who)
	farm._campers.erase(who)
	beds.in_bed.assign(held_bed)
	if traveling.ok or camping.ok or GameClock.elapsed_days != start:
		return "A player could start in transit or while camping."
	var begin: Variant = net._ask(guest, &"side_step", [id, "talk"])
	if not begin is Dictionary or not begin.ok or not net._see([guest]):
		return "The guest could not open the job."
	for value: Variant in job[3]:
		var command: Array = value if value is Array else [&"side_answer", float(value)]
		# The host can take a jug reading or cut the square while the guest does the other part.
		var host_part: bool = not value is Array and ((id == LakeOverflowQuest.ID and value == LakeOverflowQuest.JUG) \
			or (id == UmbraCrescentQuest.ID and value == UmbraCrescentQuest.THIN_SQUARE))
		var end: Node = net._host_end if host_part else guest
		var reply: Variant = net._ask(end, command[0], [id, command[1]])
		if not reply is Dictionary or not reply.ok or farm.side_state[id].by != net._id(end) or not net._see([guest]):
			return "The shared job stopped at %s with %s." % [command, reply]
	var late: Node = net._join()
	if late == null or late.commands.state.side_state[id] != farm.side_state[id]:
		return "A late guest missed the ending."
	return "" if SideCase.stage_of(farm, id) == job[4] and QuestEngine.is_done(guest.commands.state, id) else "The guest missed the finish."
