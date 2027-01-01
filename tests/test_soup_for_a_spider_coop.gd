extends RefCounted

const Case := preload("res://tests/test_soup_for_a_spider.gd")
const CloudNet := preload("res://tests/test_small_cloud_coop.gd")
const ID: String = Case.ID
var cloud := CloudNet.new()
var net := cloud.net

func _book(farm: Node) -> Array:
	return [farm.side_state.duplicate(true), farm.quest_state.duplicate(true), GameClock.elapsed_days,
		farm.lab_xp, farm.credits, QuestEngine.points_of(farm, farm.local_player_id), farm.quest_points.duplicate(true)]

func _refused(farm: Node, guest: Node, task: Array) -> bool:
	var before: Array = _book(farm)
	var got: Variant = net._ask(guest, task[0], [ID, task[1]])
	return got is Dictionary and not got.ok and got.line != "" and before == _book(farm)

func test_guest_alone_and_split_play() -> String:
	for split: bool in [false, true]:
		var issue: String = net._play(_play.bind(split))
		if issue != "":
			return issue
	return ""

func _play(farm: Node, guest: Node, split: bool) -> String:
	Case.offer(farm)
	var who: String = net._id(guest)
	var first: Array = _book(farm)
	Case.Cloud.stand(farm, who, Case.SPOT)
	for early: Array in Case.TASKS.slice(1):
		if not _refused(farm, guest, early):
			return "Accepted %s too early." % [early]
	for task: Array in Case.TASKS:
		farm._walkers().in_area.erase(who)
		if not _refused(farm, guest, task):
			return "Reached from the farm at %s." % [task]
		Case.Cloud.stand(farm, who, task[2])
		farm._walkers().in_area[who].area = MaybeYard.ID if task[2] == "tibby" else MaybeShed.ID
		if not _refused(farm, guest, task):
			return "Wrong room at %s." % [task]
		Case.Cloud.stand(farm, who, task[2], WalkArea.REACH_M + 0.6)
		if not _refused(farm, guest, task):
			return "Too far at %s." % [task]
		Case.Cloud.stand(farm, who, task[2])
		if task[0] == &"side_answer":
			for value: float in [-1.0, SideCase.MAX_VALUE + 1.0]:
				if not _refused(farm, guest, [task[0], value]):
					return "Charged for %s." % value
			for value: float in [INF, -INF, NAN]:
				var before: Array = _book(farm)
				if CoopSession.plain_arguments([ID, value]) or farm.side_answer(ID, value, who).ok or before != _book(farm):
					return "Nonfinite answer got through."
		var host: bool = split and task[3] in ["asked", "read", "set"]
		var player: String = farm.local_player_id if host else who
		Case.Cloud.stand(farm, player, task[2])
		if host and task[3] == "set":
			OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		var reply: Variant = farm.call(task[0], ID, task[1], player) if host else net._ask(guest, task[0], [ID, task[1]])
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != task[3] or farm.side_state[ID].by != player:
			return "Split %s at %s: %s." % [split, task, reply]
		if not cloud._synced(farm, guest):
			return "Missed stage " + task[3]
	for task: Array in Case.TASKS:
		Case.Cloud.stand(farm, who, task[2])
		if not _refused(farm, guest, task):
			return "Accepted %s after serving." % [task]
	if not QuestEngine.is_done(guest.commands.state, ID):
		return "Guest missed completion."
	return "" if _book(farm).slice(2, 6) == [first[2], first[3] + 80, first[4], first[5] + 1] else "Wrong time or rewards."

func _late(farm: Node, yard: Case.Yard) -> String:
	var late: Node = net._join()
	if late == null or late.commands.state.side_state != farm.side_state or late.commands.state.lab_xp != farm.lab_xp:
		return "Late guest missed the book or reward."
	return cloud._as(late.commands.state, net._id(late), func() -> String:
		var scene: WalkAreaScene = yard._scene(MaybeYard.ID, MaybeYard.CELLS[Case.SPOT])
		var row: Dictionary = farm.side_state[ID]
		var issue: String = Case.check_room(scene, row.stage)
		if row.stage != "served":
			SoupQuest.use_spot(scene, Case.SPOT)
			var page: SideCardUI = Case.Cloud.new()._card_of(scene)
			if page == null or not page._said.has(PlayerText.glue(SoupQuest.hint(row.stage, row.value))):
				issue = "Late guest missed the hint."
		scene.free()
		return issue)

func test_races_on_both_questions_and_late_joins() -> String:
	var yard := Case.Yard.new()
	return await yard._held(func() -> String: return net._play(_race.bind(yard)))

func _race(farm: Node, guest: Node, yard: Case.Yard) -> String:
	Case.offer(farm)
	var me: String = farm.local_player_id
	var who: String = net._id(guest)
	for task: Array in Case.TASKS.slice(0, 3):
		Case.Cloud.stand(farm, me, task[2])
		if not farm.call(task[0], ID, task[1], me).ok:
			return "Could not reach the hook."
	Case.Cloud.stand(farm, who, Case.SPOT)
	var first: Array = _book(farm)
	for correct: float in [32, 28]:
		var stage: String = farm.side_state[ID].stage
		for pair: Array in [[30.0, 26.0], [30.0, correct], [correct, 30.0]]:
			var start: float = GameClock.elapsed_days
			var right: bool = pair[0] == correct
			var a: Dictionary = net._ask(guest, &"side_answer", [ID, pair[0]]) if right else farm.side_answer(ID, pair[0], me)
			var after: Array = _book(farm)
			var b: Dictionary = farm.side_answer(ID, pair[1], me) if right else net._ask(guest, &"side_answer", [ID, pair[1]])
			if a.ok != right or b.ok or b.line != YardQuests.line("together") or _book(farm) != after or farm.side_state[ID].value != pair[0]:
				return "Two replies at %s: %s, %s." % [pair, a, b]
			if absf((GameClock.elapsed_days - start) * 1440 - (0 if right else 60)) > 1e-6:
				return "Wrong charge at %s." % [pair]
			if not right and a.line != SoupQuest.hint(stage, pair[0]):
				return "Wrong player's hint."
			if stage == "read" and pair[1] == 26:
				var issue: String = _late(farm, yard)
				if issue != "":
					return issue
			if right or pair[1] == correct:
				OS.delay_msec(YardQuests.TOGETHER_MS + 20)
	if not farm.side_step(ID, "serve", me).ok or not _refused(farm, guest, Case.TASKS.back()):
		return "Could not serve exactly once."
	if _book(farm).slice(3, 6) != [first[3] + 80, first[4], first[5] + 1]:
		return "Expected one payout."
	return _late(farm, yard)

func test_two_guest_packets_in_flight() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if other == null:
			return "Missing second guest."
		CoopSession.players.assign(net._host_end.players)
		Case.offer(farm)
		for task: Array in Case.TASKS.slice(0, 3):
			Case.Cloud.stand(farm, farm.local_player_id, task[2])
			if not farm.call(task[0], ID, task[1], farm.local_player_id).ok:
				return "Could not read the hook."
		for end: Node in [guest, other]:
			Case.Cloud.stand(farm, net._id(end), Case.SPOT)
		for stage: String in ["read", "known"]:
			var before: Array = _book(farm)
			net._see([guest, other])
			FarmCommands.guest = true
			var first: Array = net._send(guest, &"side_answer", [ID, 30.0])
			var second: Array = net._send(other, &"side_answer", [ID, 26.0])
			FarmCommands.guest = false
			if not net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
				return "Missing reply."
			var value: float = farm.side_state[ID].value
			var lines: Array = [first[0].line, second[0].line]
			if value not in [30.0, 26.0] or SoupQuest.hint(stage, value) not in lines or YardQuests.line("together") not in lines:
				return "Wrong simultaneous replies: %s." % [lines]
			if absf((GameClock.elapsed_days - before[2]) * 1440 - 60) > 1e-6 or _book(farm).slice(3) != before.slice(3):
				return "Wrong cost or payout."
			if stage == "read":
				if not farm.side_answer(ID, 32, farm.side_state[ID].by).ok:
					return "Could not advance to the dial."
				OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		return "")
