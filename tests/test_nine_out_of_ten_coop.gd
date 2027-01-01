extends RefCounted

const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ID: String = FizzSurvey.ID
const ANSWER: StringName = &"side_answer"
const TASKS: Array[Array] = [
	[&"side_step", "talk", HullabalooHub.OTTO_AT, "asked"],
	[&"side_read", 0, FizzSurvey.WALL, "asked"],
	[ANSWER, 1.0, FizzSurvey.WALL, "seen"],
	[&"side_step", "open", FizzSurvey.TABLE, "shuffled"],
	[&"side_step", "serve", FizzSurvey.TABLE, "tasted"],
	[ANSWER, 2.0, FizzSurvey.TABLE, "judged"],
	[&"side_choose", "worse", FizzSurvey.WALL, "chosen"],
]
var net := Net.new()
var writes: int = 0

## What a town built from a state shows at a stage: the stand, the photographs or the new poster, the table's
## counters, and Fizz's hat.
static func look(hub: HullabalooHub, stage: String, pick: String) -> String:
	var stand := hub.survey
	var done := stage == "chosen"
	var hat: MeshInstance3D = hub.people.fizz.find_child("Bowler", true, false)
	if not stand.visible or not stand.wall.collision_layer or not stand.table.collision_layer or not stand.clicks[0].enabled:
		return "No stand at " + stage
	if stand.photos.visible == done or stand.counters.visible != (stage in ["tasted", "judged", "chosen"]):
		return "Wrong photographs or counters at " + stage
	if stand.poster.text != FizzSurvey.line(pick if done else "old") or hat.visible != done:
		return "Wrong poster or hat at " + stage
	return ""

func _offer(farm: Node) -> void:
	Town.Offers._before_survey(farm)
	farm.side_quests()
	farm.side_changed.connect(func() -> void: writes += 1)

func _rewards(farm: Node) -> Array:
	return [farm.credits, farm.lab_xp, farm.quest_points.duplicate(true)]

func _snapshot(farm: Node) -> Array:
	return [farm.side_state, farm.quest_state, GameClock.elapsed_days, writes, _rewards(farm)].duplicate(true)

func _refused(farm: Node, guest: Node, task: Array, arg: Variant, line: String = "") -> bool:
	var before: Array = _snapshot(farm)
	var reply: Variant = net._ask(guest, task[0], [ID, arg])
	return reply is Dictionary and not reply.ok and (line == "" or reply.line == line) and before == _snapshot(farm)

func _act(farm: Node, guest: Node, task: Array) -> bool:
	var who: String = net._id(guest)
	Town.stand(farm, who, task[2])
	var count: int = writes
	net._see([guest])
	var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
	var row: Dictionary = farm.side_state[ID]
	return reply is Dictionary and reply.ok and row.by == who and row.stage == task[3] and writes == count + 1

func test_guest_alone() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		var who: String = net._id(guest)
		var xp: int = farm.lab_xp
		var cr: int = farm.credits
		var points: int = QuestEngine.points_of(farm, who)
		var start: float = GameClock.elapsed_days
		for i: int in TASKS.size():
			var task: Array = TASKS[i]
			if i + 1 < TASKS.size():
				var early: Array = TASKS[i + 1]
				Town.stand(farm, who, early[2])
				if not _refused(farm, guest, early, early[1], FizzSurvey.line("first") if i == 3 else ""):
					return "Early request at %s." % [early]
			Town.stand(farm, who, task[2])
			farm.player_places[who] = [ZonePresence.FARM, 0]
			if not _refused(farm, guest, task, task[1]):
				return "Played from the farm at %s." % [task]
			Town.stand(farm, who, Vector2(100, 100))
			if not _refused(farm, guest, task, task[1]):
				return "Played from too far away at %s." % [task]
			Town.stand(farm, who, task[2])
			var bad: Array = [["play"], [1], [-1.0, 1.1, 11.0], ["play"], ["play"], [0.0, 2.1, 4.0], ["paint"]][i]
			for arg: Variant in bad:
				if not _refused(farm, guest, task, arg):
					return "Invalid %s at %s." % [arg, task]
			if task[0] == ANSWER:
				var before: Array = _snapshot(farm)
				for arg: Variant in [NAN, INF, -INF, 1e300, str(task[1]), [task[1]], null]:
					if SideCase.act(farm, who, ID, "answer", arg).ok or before != _snapshot(farm):
						return "Malformed answer at %s." % [task]
			if not _act(farm, guest, task):
				return "Guest stopped at %s." % [task]
		if farm.lab_xp != xp + 80 or farm.credits != cr or QuestEngine.points_of(farm, who) != points + 1 or GameClock.elapsed_days != start:
			return "Wrong time or reward."
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state and QuestEngine.is_done(guest.commands.state, ID)):
			return "Guest missed completion."
		GameClock.elapsed_days += 1
		for i: int in [2, 5]:
			Town.stand(farm, who, TASKS[i][2])
			if not _refused(farm, guest, TASKS[i], 3.0):
				return "Answered again after completion."
		Town.stand(farm, who, FizzSurvey.WALL)
		return "" if _refused(farm, guest, TASKS.back(), "four") else "Changed yesterday's choice.")

func test_split_and_races() -> String:
	for order: String in ["both_wrong", "wrong_first", "right_first"]:
		var issue: String = net._play(_split.bind(order))
		if issue != "":
			return issue
	return ""

func _race(farm: Node, a: Node, b: Node, task: Array, order: String) -> String:
	for end: Node in [a, b]:
		Town.stand(farm, net._id(end), task[2])
	net._see([a, b])
	var before: float = GameClock.elapsed_days
	var count: int = writes
	var rewards: Array = _rewards(farm)
	var right: bool = order == "right_first"
	var wrong: float = 3.0
	var first: Dictionary
	var second: Dictionary
	if order == "both_wrong":
		FarmCommands.guest = true
		var one: Array = net._send(a, ANSWER, [ID, wrong])
		var two: Array = net._send(b, ANSWER, [ID, 0.0 if task[1] == 1.0 else 1.0])
		FarmCommands.guest = false
		if not net._both(func() -> bool: return not one.is_empty() and not two.is_empty()):
			return "Missing simultaneous replies."
		var a_won: bool = farm.side_state[ID].by == net._id(a)
		first = one[0] if a_won else two[0]
		second = two[0] if a_won else one[0]
	else:
		first = net._ask(a, ANSWER, [ID, task[1] if right else wrong])
		second = net._ask(b, ANSWER, [ID, wrong if right else task[1]])
	var elapsed: float = GameClock.elapsed_days - before
	if writes != count + 1 or rewards != _rewards(farm) or absf(elapsed - (0.0 if right else SideCase.WRONG_DAYS)) > 1e-9:
		return "Extra write, charge or reward."
	if first.ok != right or second.ok or second.line != FizzSurvey.line("together"):
		return "Unexpected race replies %s and %s." % [first, second]
	var winner: Node = a if farm.side_state[ID].by == net._id(a) else b
	if order != "both_wrong" and (winner != a or farm.side_state[ID].value != (task[1] if right else wrong)):
		return "Later answer replaced the first."
	if order == "both_wrong":
		var late: Node = net._join()
		if late == null or late.commands.state.side_state != farm.side_state:
			return "Late guest missed the hint."
		var gone: String = net._id(late)
		late.leave()
		if not net._both(func() -> bool: return gone not in net._host_end.players):
			return "Late guest could not leave."
		CoopSession.players.assign(net._host_end.players)
	if not right and not _act(farm, winner, task):
		return "The first player could not retry."
	return "" if farm.side_state[ID].stage == task[3] else "Wrong stage."

func _split(farm: Node, guest: Node, order: String) -> String:
	_offer(farm)
	var friend: Node = net._join()
	if friend == null:
		return "Second guest missing."
	CoopSession.players.assign(net._host_end.players)
	var xp: int = farm.lab_xp
	var cr: int = farm.credits
	var points: int = QuestEngine.points_of(farm, net._id(friend))
	for i: int in TASKS.size():
		var task: Array = TASKS[i].duplicate()
		if task[0] == ANSWER:
			var issue: String = _race(farm, guest, friend, task, order)
			if issue != "":
				return "%s at %s with %s." % [issue, task, order]
			continue
		if i == 6:
			task[1] = "four"
		if not _act(farm, guest if i in [0, 3] else friend, task):
			return "Split play stopped at %s." % [task]
	if farm.lab_xp != xp + 80 or farm.credits != cr or QuestEngine.points_of(farm, net._id(friend)) != points + 1:
		return "Wrong shared payout."
	var late: Node = net._join()
	if late == null or late.commands.state.side_state != farm.side_state or not QuestEngine.is_done(late.commands.state, ID):
		return "Late guest missed completion."
	return ""

func _built(hub: HullabalooHub, _left: Array[String], view: Array) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var issue: String = GameState.farm_from_dict(view[2])
	if issue != "":
		return "Could not load %s: %s" % [view[0], issue]
	var me: String = view[4]
	if me == Town.TownTest.ME:
		return "The %s must be viewed as someone other than the host." % view[3]
	GameState.local_player_id = me
	GameState.shuttle_trips = { me: { "moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 6.0 * Town.TownTest.HOUR } }
	GameState.player_places[me] = [Shuttle.HULLABALOO, 0]
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var again := (load(SceneSwitcher.HULLABALOO_SCENE) as PackedScene).instantiate() as HullabalooHub
	again.change_scene = func(_path: String) -> void: pass
	tree.root.add_child(again)
	await tree.process_frame
	await tree.process_frame
	issue = look(again, view[0], view[1])
	again.free()
	FarmCommands.guest = was_guest
	GameState.player_places.erase(me)
	return "%s (%s)" % [issue, view[3]] if issue != "" else ""

func test_guest_and_late_joiner_see_the_right_town() -> String:
	var views: Array[Array] = []
	var issue: String = net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		for i: int in TASKS.size():
			var task: Array = TASKS[i].duplicate()
			var pick := "four" if i == 6 else ""
			if i == 6:
				task[1] = pick
			if not _act(farm, guest, task):
				return "Guest stopped at %s." % [task]
			net._host_sync.send_farm()
			if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
				return "Guest behind at %s." % [task]
			views.append([task[3], pick, bytes_to_var(var_to_bytes(guest.commands.state.farm_to_dict())), "guest", net._id(guest)])
			if i in [0, 3, 6]:
				var late: Node = net._join()
				if late == null or late.commands.state.side_state != farm.side_state:
					return "Late joiner behind at %s." % [task]
				views.append([task[3], pick, bytes_to_var(var_to_bytes(late.commands.state.farm_to_dict())), "late joiner", net._id(late)])
				var gone: String = net._id(late)
				late.leave()
				if not net._both(func() -> bool: return gone not in net._host_end.players):
					return "Late joiner stayed."
				CoopSession.players.assign(net._host_end.players)
		return "")
	if issue != "":
		return issue
	var was_id: String = GameState.local_player_id
	for view: Array in views:
		issue = await Town.TownTest.new()._on(_built.bind(view))
		GameState.local_player_id = was_id
		if issue != "":
			return issue
	return "" if views.size() == TASKS.size() + 3 else "Missing views."
