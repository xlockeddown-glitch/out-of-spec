extends RefCounted

const Offers := preload("res://tests/test_load_offers.gd")
const ID := SupperQuest.ID
const ROAD := WhiteWalk.ROUTE
const MISS := Vector2i(2, 10)
const TASKS := [
	[0, &"side_step", "open", "called"], [0, &"side_choose", "bread", "packed"],
	[0, &"side_answer", 4.3, "planned"], [1, &"side_answer", 1.0, "first"],
	[2, &"side_answer", 2.0, "second"], [3, &"side_answer", 3.0, "arrived"],
	[-1, &"side_step", "serve", "eaten"], [0, &"side_step", "talk", "home"],
]
var net := preload("res://tests/test_burrow_coop.gd").new()

func _offer(farm: Node) -> void:
	Offers._before_supper(farm)
	farm.side_quests()

func _stand(end: Node, cell: Vector2i, room: String = WhiteWalk.ID) -> void:
	var at: Vector3 = WalkArea.get_area(room).cell_to_world(cell)
	net._host_walkers().out.erase(net._id(end))
	net._host_walkers().in_area[net._id(end)] = {"area": room, "pose": [at.x, at.y, at.z, 0.0, 0.0]}

func _do(farm: Node, end: Node, task: Array) -> bool:
	if task[0] == -1:
		_stand(end, RelayHut.CELLS.table, RelayHut.ID)
	else:
		_stand(end, ROAD[task[0]])
	net._see([end])
	var reply: Variant = net._ask(end, task[1], [ID, task[2]])
	var row: Dictionary = farm.side_state[ID]
	return reply is Dictionary and reply.ok and row.stage == task[3] and row.by == net._id(end)

func _late(farm: Node) -> bool:
	var late: Node = net._join()
	if late == null:
		return false
	CoopSession.players.assign(net._host_end.players)
	var copy: Node = late.commands.state
	return copy.side_state == farm.side_state and copy.lab_xp == farm.lab_xp \
		and WhiteWalk.air_is_clear(copy) == WhiteWalk.air_is_clear(farm) and QuestEngine.is_done(copy, ID) == QuestEngine.is_done(farm, ID)

func test_guest_host_and_shared_walk() -> String:
	for mode: String in ["guest", "host", "shared"]:
		var why: String = net._play(_walk.bind(mode))
		if why != "":
			return mode + " " + why
	return ""

func _walk(farm: Node, guest: Node, mode: String) -> String:
	_offer(farm)
	var xp: int = farm.lab_xp
	var credits: int = farm.credits
	var host: Node = net._host_end
	if mode == "host":
		_stand(guest, RelayHut.EXIT, RelayHut.ID)
	for task: Array in TASKS:
		var end: Node = host if mode == "host" or (mode == "shared" and task[0] == 2) else guest
		if not _do(farm, end, task):
			return "Failed at " + task[3]
		if task[3] == "planned" and mode == "host":
			var door: Dictionary = SideRooms.door(RelayHut.DOOR)
			if SideRooms.is_open_from(door, WhiteWalk.ID, farm) or not SideRooms.is_open_from(door, RelayHut.ID, farm):
				return "Wrong way through the hut door in white air."
			var w: Node = farm._walkers()
			w.leave_area(net._id(guest))
			preload("res://tests/test_white_walk_coop.gd").new()._say(w, net._id(guest), WhiteWalk.ID, ROAD[0])
			if not w.is_in_area(net._id(guest), WhiteWalk.ID):
				return "Wind trapped a friend inside."
		if mode == "shared" and task[3] in ["first", "home"] and (WhiteWalk.air_is_clear(farm) != (task[3] == "home") or not _late(farm)):
			return "Late guest lost " + task[3]
	_stand(host, ROAD[0])
	if not _refused(farm, host, &"side_step", "talk") or farm.lab_xp != xp + 100 or farm.credits != credits:
		return "Wrong payment on two homecomings."
	if farm.quest_points.get(net._id(guest), {}).get(ID) != 1:
		return "Missing guest point."
	net._host_sync.send_farm()
	var copy: Node = guest.commands.state
	return "" if net._both(func() -> bool: return QuestEngine.is_done(copy, ID) and copy.side_state == farm.side_state) else "Lost ending."

## Leg by leg, a guest who went home comes back in at the last light, and nowhere further on.
func test_guest_comes_back_mid_walk() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var w: Node = farm._walkers()
		var who: String = net._id(guest)
		var walk := preload("res://tests/test_white_walk_coop.gd").new()
		for task: Array in TASKS.slice(0, 5):
			if not _do(farm, net._host_end, task):
				return "Failed at " + task[3]
			var leg: int = SupperQuest.WALK.find(task[3])
			if leg < 0:
				continue
			for index: int in ROAD.size():
				var cell: Vector2i = ROAD[index]
				w.leave_area(who)
				w._side_left.erase(who)
				w.open_side_door(who, WhiteWalk.DOOR, Time.get_ticks_msec())
				walk._say(w, who, WhiteWalk.ID, cell)
				if w.is_in_area(who, WhiteWalk.ID) != (index <= leg):
					return "Wrong answer at %s in %s." % [cell, task[3]]
		# Through the door in one stage, on the snow in the next.
		w.leave_area(who)
		farm.side_state[ID].stage = "first"
		w.open_side_door(who, WhiteWalk.DOOR, Time.get_ticks_msec())
		farm.side_state[ID].stage = "second"
		walk._say(w, who, WhiteWalk.ID, ROAD[2])
		return "" if w.is_in_area(who, WhiteWalk.ID) else "A friend's find shut the guest out.")

## Joined in the storm, home with everyone: the point is theirs too.
func test_late_friend_shares_the_point() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		for task: Array in TASKS.slice(0, 4):
			if not _do(farm, guest, task):
				return "Failed at " + task[3]
		var late: Node = net._join()
		if late == null or WhiteWalk.air_is_clear(late.commands.state):
			return "The late friend missed the storm."
		CoopSession.players.assign(net._host_end.players)
		for task: Array in TASKS.slice(4):
			if not _do(farm, late if task[0] == 3 else guest, task):
				return "Failed at " + task[3]
		return "" if farm.quest_points.get(net._id(late), {}).get(ID) == 1 else "No point for the late friend.")

func _snapshot(farm: Node) -> Array:
	return [farm.side_state, farm.quest_state, farm.quest_points, farm.lab_xp, farm.credits, GameClock.elapsed_days].duplicate(true)

func _refused(farm: Node, end: Node, action: StringName, value: Variant) -> bool:
	var before: Array = _snapshot(farm)
	var reply: Variant = net._ask(end, action, [ID, value])
	return reply is Dictionary and not reply.ok and before == _snapshot(farm)

func test_free_refusals() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		_stand(net._host_end, ROAD[0])
		if not _refused(farm, guest, &"side_step", "open"):
			return "Borrowed the host's pose."
		net._walk(net._id(guest), SnowBank.FRONT)
		if not _refused(farm, guest, &"side_step", "open"):
			return "Opened from the farm."
		for place: Array in [[ROAD[0], RelayHut.ID], [ROAD[1], WhiteWalk.ID]]:
			_stand(guest, place[0], place[1])
			if not _refused(farm, guest, &"side_step", "open"):
				return "Opened from %s." % [place]
		_stand(guest, RelayHut.CELLS.table, RelayHut.ID)
		if not _refused(farm, guest, &"side_step", "serve"):
			return "Served too soon."
		for task: Array in TASKS.slice(0, 3):
			if not _do(farm, guest, task):
				return "Could not plan."
		_stand(guest, ROAD[1])
		net._host_walkers().in_area[net._id(guest)].pose[0] = NAN
		if not _refused(farm, guest, &"side_answer", 1.0):
			return "Found a light with an invalid pose."
		_stand(guest, MISS)
		for bad: float in [-1000001.0, 1000001.0, 1.5, 2.0, 0.0]:
			if not _refused(farm, guest, &"side_answer", bad):
				return "Charged for %s." % bad
		return "")

func test_two_answers_to_the_card() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		for task: Array in TASKS.slice(0, 2):
			if not _do(farm, guest, task):
				return "Could not open the question."
		_stand(net._host_end, ROAD[0])
		if not _refused(farm, guest, &"side_answer", 3.0):
			return "Accepted a guess outside the card."
		var now: float = GameClock.elapsed_days
		net._see([guest])
		FarmCommands.guest = true
		var queued: Array = net._send(guest, &"side_answer", [ID, 4.3])
		FarmCommands.guest = false
		var first: Array = net._send(net._host_end, &"side_answer", [ID, 2.0])
		if not net._both(func() -> bool: return not queued.is_empty() and not first.is_empty()):
			return "Missing card reply."
		var row: Dictionary = farm.side_state[ID]
		if first[0].ok or queued[0].ok or queued[0].line != SupperQuest.line("together") or row.stage != "packed" or row.value != 2.0:
			return "A second player replaced the paid hint."
		return "" if absf(GameClock.elapsed_days - now - SideCase.WRONG_DAYS) < 1e-9 else "Wrong card charge.")

func test_a_card_answer_right_behind_the_right_one() -> String:
	for late: float in SupperQuest.answers():
		var why: String = net._play(_behind.bind(late))
		if why != "":
			return "%s m: %s" % [late, why]
	return ""

func _behind(farm: Node, guest: Node, late: float) -> String:
	_offer(farm)
	for task: Array in TASKS.slice(0, 2):
		if not _do(farm, guest, task):
			return "Could not open the question."
	_stand(net._host_end, ROAD[0])
	var now: float = GameClock.elapsed_days
	net._see([guest])
	FarmCommands.guest = true
	var queued: Array = net._send(guest, &"side_answer", [ID, late])
	FarmCommands.guest = false
	var first: Array = net._send(net._host_end, &"side_answer", [ID, 4.3])
	if not net._both(func() -> bool: return not queued.is_empty() and not first.is_empty()):
		return "Missing card reply."
	if not first[0].ok or farm.side_state[ID].stage != "planned" or GameClock.elapsed_days != now:
		return "The right answer didn't settle it."
	return "" if not queued[0].ok and queued[0].line == SupperQuest.line("together") else "Told the friend %s" % [queued[0]]

func test_two_misses_and_a_find_in_either_order() -> String:
	for pair: Array in [[MISS, MISS], [MISS, ROAD[1]], [ROAD[1], MISS]]:
		var why: String = net._play(_race.bind(pair))
		if why != "":
			return why
	return ""

func _race(farm: Node, guest: Node, pair: Array) -> String:
	_offer(farm)
	for task: Array in TASKS.slice(0, 3):
		if not _do(farm, guest, task):
			return "Could not plan."
	_stand(net._host_end, pair[0])
	_stand(guest, pair[1])
	var now: float = GameClock.elapsed_days
	# Queue the guest, then resolve the host before polling the network.
	net._see([guest])
	FarmCommands.guest = true
	var queued: Array = net._send(guest, &"side_answer", [ID, 1.0])
	FarmCommands.guest = false
	var first: Array = net._send(net._host_end, &"side_answer", [ID, 1.0])
	if not net._both(func() -> bool: return not queued.is_empty() and not first.is_empty()):
		return "Missing answer."
	var cost: float = SideCase.WRONG_DAYS if pair[0] == MISS else 0.0
	if absf(GameClock.elapsed_days - now - cost) > 1e-9 or first[0].ok != (pair[0] != MISS) or queued[0].ok != (pair[1] != MISS):
		return "Wrong answers or time for %s." % [pair]
	var row: Dictionary = farm.side_state[ID]
	if ROAD[1] in pair:
		return "" if row.stage == "first" else "Lost the find."
	return "" if row.stage == "planned" and row.found != 0 and _late(farm) else "Lost the miss."
