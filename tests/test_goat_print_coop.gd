extends RefCounted

const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ID: String = GoatPrint.ID
const ANSWER: StringName = &"side_answer"
const STEP: StringName = &"side_step"
const RIGHT: Array[float] = [11.0, 22.0, 31.0, 41.0, 52.0, 63.0]
const STAGES: Array[String] = ["loose", "closer", "turning", "home", "first_back", "second_back", "mended"]
var net := Net.new()
var writes: Array[String] = []
var quest_signals: int = 0

func _offer(farm: Node) -> void:
	Town.Offers._before_goat(farm)
	farm.side_quests()
	writes.clear()
	farm.quests_changed.connect(func() -> void: quest_signals += 1)
	farm.side_changed.connect(func() -> void: writes.append(farm.side_state[ID].stage))

func _at(code: float) -> Vector2:
	var index: int = floori(code / 10.0) % 10 - 1
	return GoatPrint.PADS[index][int(code) % 10 - 1] if index < 3 else GoatPrint.STAND

func _snapshot(farm: Node) -> Array:
	return [farm.side_state, farm.quest_state, farm.credits, farm.lab_xp, farm.quest_points, writes.size(), quest_signals, GameClock.elapsed_days].duplicate(true)

func _refusals(farm: Node, guest: Node, action: StringName, arg: Variant, at: Vector2) -> String:
	var who: String = net._id(guest)
	var before: Array = _snapshot(farm)
	var replies: Array = []
	for place: String in [ZonePresence.FARM, Shuttle.DEIMOS]:
		Town.stand(farm, who, at)
		farm.player_places[who] = [place, 0]
		replies.append(net._ask(guest, action, [ID, arg]))
	Town.stand(farm, who, Vector2(100, 100))
	replies.append(net._ask(guest, action, [ID, arg]))
	Town.stand(farm, who, at)
	farm._walkers().on_moon.erase(who)
	replies.append(net._ask(guest, action, [ID, arg]))
	Town.stand(farm, farm.MANAGER_ID, at)
	CoopSession.players.append(farm.MANAGER_ID)
	replies.append(farm.call(action, ID, arg, farm.MANAGER_ID))
	CoopSession.players.erase(farm.MANAGER_ID)
	Town.stand(farm, who, at)
	farm.robots[who] = {}
	replies.append(farm.call(action, ID, arg, who))
	farm.robots.erase(who)
	if action == ANSWER:
		for bad: Variant in [NAN, INF, -INF, 1e300, str(arg), [arg], null]:
			replies.append(SideCase.act(farm, who, ID, "answer", bad))
		for bad: float in [arg + 0.1, 71.0, arg + 100.0]:
			replies.append(net._ask(guest, ANSWER, [ID, bad]))
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 0.99
		var late: Array = _snapshot(farm)
		replies.append(net._ask(guest, ANSWER, [ID, arg]))
		if _snapshot(farm) != late:
			return "Late answer changed the farm."
		GameClock.elapsed_days = before.back()
		GameClock.morning_waits = false
	for reply: Variant in replies:
		if not reply is Dictionary or reply.ok:
			return "Expected refusal for %s, got %s." % [arg, reply]
	return "" if _snapshot(farm) == before else "Refusal wrote at %s." % arg

func test_guest_alone() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		Town.stand(farm, who, _at(11))
		var old: Array = _snapshot(farm)
		net._ask(guest, ANSWER, [ID, 11.0])
		if _snapshot(farm) != old:
			return "Rolled before meeting Pru."
		for i: int in STAGES.size():
			var action: StringName = STEP if i == 0 else ANSWER
			var arg: Variant = "talk"
			if i != 0:
				arg = RIGHT[i - 1]
			var at: Vector2 = HullabalooHub.PRU_AT if i == 0 else _at(arg)
			var why: String = _refusals(farm, guest, action, arg, at)
			if why != "":
				return why
			if i in [1, 2, 3]:
				Town.stand(farm, who, _at([0, 12, 21, 32][i]))
				old = _snapshot(farm)
				net._ask(guest, ANSWER, [ID, arg])
				if _snapshot(farm) != old:
					return "Rolled from another mark."
				Town.stand(farm, who, at)
			var reply: Variant = net._ask(guest, action, [ID, arg])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].by != who or writes != STAGES.slice(0, i + 1):
				return "Guest failed at %s with %s." % [arg, reply]
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
			return "Guest missed the book."
		return "" if QuestEngine.is_done(guest.commands.state, ID) and farm.lab_xp == xp + 80 and GameClock.elapsed_days == start else "Wrong completion.")

func test_split_and_races() -> String:
	for pair: Array in [[12.0, 12.0], [12.0, 11.0], [11.0, 12.0]]:
		var issue: String = net._play(_split.bind(pair))
		if issue != "":
			return issue
	return ""

func _race(farm: Node, a: Node, b: Node, action: StringName, pair: Array, xp: int) -> bool:
	var count: int = writes.size()
	var before: float = GameClock.elapsed_days
	var earned: int = farm.lab_xp
	if not net._see([a, b]):
		return false
	FarmCommands.guest = true
	var first: Array = net._send(a, action, [ID, pair[0]])
	var second: Array = net._send(b, action, [ID, pair[1]])
	FarmCommands.guest = false
	if not net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
		return false
	var row: Dictionary = farm.side_state[ID]
	if row.by not in [net._id(a), net._id(b)]:
		return false
	var won: Variant = pair[0] if row.by == net._id(a) else pair[1]
	if action == ANSWER and row.value != won:
		return false
	var hours: int = int(action == ANSWER and won in [12.0, 42.0, 43.0])
	return writes.size() == count + 1 and absf((GameClock.elapsed_days - before) * 24 - hours) < 1e-7 \
		and farm.lab_xp == earned + xp and int(first[0].ok) + int(second[0].ok) == int(hours == 0)

func _split(farm: Node, guest: Node, pair: Array) -> String:
	_offer(farm)
	Town.stand(farm, net._id(guest), HullabalooHub.PRU_AT)
	net._ask(guest, STEP, [ID, "talk"])
	var friend: Node = net._join()
	if friend == null:
		return "Second guest missing."
	CoopSession.players.assign(net._host_end.players)
	Town.stand(farm, net._id(guest), _at(pair[0]))
	Town.stand(farm, net._id(friend), _at(pair[1]))
	if not _race(farm, guest, friend, ANSWER, pair, 0):
		return "Roll race failed for %s." % [pair]
	if farm.side_state[ID].value == 12:
		var late: Node = net._join()
		if late == null or late.commands.state.side_state != farm.side_state:
			return "Late guest missed the mistake."
		CoopSession.players.assign(net._host_end.players)
		var why: String = _refusals(farm, late, STEP, "open", _at(12))
		if why != "":
			return why
		Town.stand(farm, net._id(friend), _at(12))
		if not _race(farm, friend, late, STEP, ["open", "open"], 0) or farm.side_state[ID].value != -12:
			return "Two undos should clear one miss."
		var old: Array = _snapshot(farm)
		net._see([guest, friend])
		net._ask(guest, ANSWER, [ID, 12.0])
		if old != _snapshot(farm):
			return "Stale roll after undo."
		Town.stand(farm, net._id(friend), _at(11))
		net._ask(friend, ANSWER, [ID, 111.0])
	for code: float in [22.0, 31.0, 41.0, 52.0]:
		var actor: Node = guest if code in [22.0, 41.0] else friend
		Town.stand(farm, net._id(actor), _at(code))
		if farm.side_state[ID].stage == "loose" or not net._see([actor]) or not net._ask(actor, ANSWER, [ID, code]).ok:
			return "Split play stopped at %s." % code
	if not _race(farm, guest, friend, ANSWER, [63.0, 63.0], 80) or not QuestEngine.is_done(farm, ID):
		return "Two last repairs should pay once."
	var gone: String = net._id(guest)
	guest.leave()
	if not net._both(func() -> bool: return gone not in net._host_end.players):
		return "First guest did not leave."
	CoopSession.players.assign(net._host_end.players)
	var last: Node = net._join()
	if last == null or last.commands.state.side_state != farm.side_state or not QuestEngine.is_done(last.commands.state, ID):
		return "Late guest missed completion."
	GameClock.elapsed_days += 1
	var done: Array = _snapshot(farm)
	var reply: Variant = net._ask(friend, ANSWER, [ID, 63.0])
	return "" if reply is Dictionary and not reply.ok and _snapshot(farm) == done else "Repeated repair next day."

func test_friend_rolls_back_after_the_sender_leaves() -> String:
	return await Town.TownTest.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return net._play(func(farm: Node, guest: Node) -> String:
			_offer(farm)
			var who: String = net._id(guest)
			Town.stand(farm, who, HullabalooHub.PRU_AT)
			net._ask(guest, STEP, [ID, "talk"])
			Town.stand(farm, who, _at(12))
			net._ask(guest, ANSWER, [ID, 12.0])
			var friend: Node = net._join()
			if friend == null:
				return "No friend."
			var copy: Node = friend.commands.state
			var field := hub.goat_boards
			copy.side_changed.connect(field.refresh.bind(copy))
			field.refresh(copy)
			guest.leave()
			if not net._both(func() -> bool: return who not in net._host_end.players) or not field.bite.visible:
				return "Lost the mistake."
			CoopSession.players.assign(net._host_end.players)
			GameClock.elapsed_days += 1
			Town.stand(farm, net._id(friend), _at(12))
			if not net._ask(friend, STEP, [ID, "open"]).ok:
				return "Friend could not roll it back."
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return not field.bite.visible and copy.side_state[ID].value == -12):
				return "The guest still sees a bite."
			Town.stand(farm, net._id(friend), _at(11))
			return "" if net._ask(friend, ANSWER, [ID, 111.0]).ok else "Friend could not retry."))

func test_two_guests_fit_different_slips() -> String:
	for pair: Array in [[43.0, 41.0], [41.0, 43.0], [42.0, 43.0]]:
		var issue: String = net._play(_slips.bind(pair))
		if issue != "":
			return issue
	return ""

func _slips(farm: Node, guest: Node, pair: Array) -> String:
	_offer(farm)
	var who: String = net._id(guest)
	Town.stand(farm, who, HullabalooHub.PRU_AT)
	net._ask(guest, STEP, [ID, "talk"])
	for code: float in [11, 22, 31]:
		Town.stand(farm, who, _at(code))
		if not net._ask(guest, ANSWER, [ID, code]).ok:
			return "Could not reach the stand."
	var friend: Node = net._join()
	if friend == null:
		return "Second repairer missing."
	CoopSession.players.assign(net._host_end.players)
	Town.stand(farm, who, GoatPrint.STAND + Vector2.UP)
	Town.stand(farm, net._id(friend), GoatPrint.STAND + Vector2.DOWN)
	if not _race(farm, guest, friend, ANSWER, pair, 0):
		return "More than one slip changed the farm for %s." % [pair]
	net._host_sync.send_farm()
	if not net._both(func() -> bool:
		return guest.commands.state.side_state == farm.side_state and friend.commands.state.side_state == farm.side_state):
		return "The two repairers saw different slips."
	var row: Dictionary = farm.side_state[ID]
	if row.value == 41:
		return "" if row.stage == "first_back" else "The portrait did not stick."
	var first: Node = guest if row.by == who else friend
	var other: Node = friend if first == guest else guest
	first.leave()
	if not net._both(func() -> bool: return row.by not in net._host_end.players):
		return "The first repairer did not leave."
	CoopSession.players.assign(net._host_end.players)
	GameClock.elapsed_days += 1
	var now := GameClock.elapsed_days
	if not net._ask(other, STEP, [ID, "open"]).ok or farm.side_state[ID].value != -row.value:
		return "The remaining repairer could not lift yesterday's slip."
	var old := _snapshot(farm)
	net._ask(other, ANSWER, [ID, 41.0])
	if _snapshot(farm) != old or not net._ask(other, ANSWER, [ID, 141.0]).ok or GameClock.elapsed_days != now:
		return "A stale repair won or a fresh repair cost time."
	return ""
