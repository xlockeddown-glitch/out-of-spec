extends RefCounted

const Case := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ID: String = Case.ID
var net := Net.new()

func test_guest_at_every_stop() -> String:
	for edition: String in KnobCase.EDITIONS:
		for pick: String in Case.Tall.OPTIONS:
			var result: String = net._play(_guest.bind(edition, pick))
			if result != "":
				return result
	return ""

func _guest(farm: Node, guest: Node, edition: String, pick: String) -> String:
	Case.offer(farm, edition)
	var who: String = net._id(guest)
	var tasks: Array = Case.TASKS.duplicate(true)
	tasks.back()[1] = pick
	var changes: Array[String] = []
	farm.side_changed.connect(func() -> void: changes.append(farm.side_state[ID].stage))
	for task: Array in tasks:
		var old: Dictionary = farm.side_state.duplicate(true)
		var before: float = GameClock.elapsed_days
		var count: int = changes.size()
		var refused: Array = []
		Case.stand(farm, who, Vector2.ZERO)
		refused.append(net._ask(guest, task[0], [ID, task[1]]))
		Case.stand(farm, who, task[2])
		farm.player_places.erase(who)
		refused.append(net._ask(guest, task[0], [ID, task[1]]))
		Case.stand(farm, farm.MANAGER_ID, task[2])
		CoopSession.players.append(farm.MANAGER_ID)
		refused.append(farm.call(task[0], ID, task[1], farm.MANAGER_ID))
		CoopSession.players.erase(farm.MANAGER_ID)
		Case.stand(farm, who, task[2])
		farm.robots[who] = {}
		refused.append(farm.call(task[0], ID, task[1], who))
		farm.robots.erase(who)
		if task[0] == &"side_answer":
			for bad: Variant in [NAN, INF, 1e300, "12", [12]]:
				refused.append(SideCase.act(farm, who, ID, "answer", bad))
		for answer: Variant in refused:
			if not answer is Dictionary or answer.ok:
				return "Missing refusal at %s with %s." % [task, refused]
		if old != farm.side_state or before != GameClock.elapsed_days or changes.size() != count:
			return "Free refusal wrote at %s." % [task]
		var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].by != who or changes.size() != count + 1:
			return "Guest failed at %s with %s." % [task, reply]
	net._host_sync.send_farm()
	if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
		return "Guest missed the book."
	return "" if QuestEngine.is_done(guest.commands.state, ID) and farm.side_state[ID].pick == pick else "Missing choice."

func test_two_guests_answer_together() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if other == null:
			return "Second guest missing."
		CoopSession.players.assign(net._host_end.players)
		Case.offer(farm, "festival")
		farm.side_state[ID].merge({"stage": "asked", "found": 7}, true)
		for end: Node in [guest, other]:
			Case.stand(farm, net._id(end), Footnotes.TOWER)
		var writes: Array = []
		farm.side_changed.connect(func() -> void: writes.append(farm.side_state[ID].value))
		var before: float = GameClock.elapsed_days
		for guesses: Vector2 in [Vector2(10, 1200), Vector2(12, 12)]:
			net._see([guest, other])
			FarmCommands.guest = true
			var a: Array = net._send(guest, &"side_answer", [ID, guesses.x])
			var b: Array = net._send(other, &"side_answer", [ID, guesses.y])
			FarmCommands.guest = false
			if not net._both(func() -> bool: return not a.is_empty() and not b.is_empty()):
				return "Missing reply."
			var expected: int = 2 if guesses.x == 12 else 1
			if writes.size() != expected or absf(GameClock.elapsed_days - before - 1.0 / 24) > 1e-9:
				return "Two charges or writes for simultaneous guesses."
		return "" if farm.side_state[ID].stage == "solved" else "No solution.")

# The second guess lands frames later, still before its player could have read the hint.
func test_a_guess_just_behind_is_free() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm, "festival")
		farm.side_state[ID].merge({"stage": "asked", "found": 7}, true)
		var friend: String = net._id(guest)
		for who: String in [farm.local_player_id, friend]:
			Case.stand(farm, who, Footnotes.TOWER)
		farm.side_answer(ID, 10.0, friend)
		var after: float = GameClock.elapsed_days
		OS.delay_msec(200)
		var reply: Dictionary = farm.side_answer(ID, 11.0)
		if reply.ok or not reply.line.contains("A friend just tried") or GameClock.elapsed_days != after or farm.side_state[ID].value != 10.0:
			return "The guess just behind was charged: %s." % reply
		OS.delay_msec(Case.Tall.TOGETHER_MS)
		farm.side_answer(ID, 11.0)
		return "" if GameClock.elapsed_days > after and farm.side_state[ID].value == 11.0 else "A later guess is still held back.")

func test_friend_sees_paint_in_place() -> String:
	return await Case.TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return net._play(func(farm: Node, guest: Node) -> String:
			Case.offer(farm, "festival")
			farm.side_state[ID].merge({"stage": "found", "found": 15}, true)
			var copy: Node = guest.commands.state
			copy.side_changed.connect(hub.zip_line.refresh.bind(copy))
			Case.stand(farm, farm.local_player_id, Footnotes.TOWER)
			if not farm.side_choose(ID, "paint").ok:
				return "Host could not paint."
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return hub.zip_line._labels.size() == 2):
				return "No live stamp."
			return "" if hub.zip_line._labels[1].text.contains("CENTIMETERS") else "Wrong lettering."))
