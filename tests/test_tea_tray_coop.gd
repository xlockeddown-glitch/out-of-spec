extends RefCounted

const Case := preload("res://tests/test_tea_tray.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ID: String = Case.ID
var net := Net.new()

func _book(farm: Node) -> Array:
	return [farm.side_state.duplicate(true), farm.quest_state.duplicate(true), GameClock.elapsed_days,
		farm.lab_xp, farm.credits, QuestEngine.points_of(farm, farm.local_player_id)]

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
	Case.Cloud.stand(farm, who, "tea_tray")
	if not _refused(farm, guest, Case.TASKS[4]):
		return "Accepted a speed before the throw."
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
		var host: bool = split and task[3] in ["asked", "still", "braked"]
		var player: String = farm.local_player_id if host else who
		Case.Cloud.stand(farm, player, task[2])
		if host and task[3] == "braked":
			OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		var reply: Variant = farm.call(task[0], ID, task[1], player) if host else net._ask(guest, task[0], [ID, task[1]])
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != task[3] or farm.side_state[ID].by != player:
			return "Split %s at %s: %s." % [split, task, reply]
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state):
			return "Missed stage " + task[3]
	if not _refused(farm, guest, Case.TASKS.back()) or not QuestEngine.is_done(guest.commands.state, ID):
		return "Brake paid twice or guest missed completion."
	var last: Array = _book(farm)
	return "" if last.slice(2) == [first[2], first[3] + 80, first[4], first[5] + 1] else "Wrong time or rewards."

func test_two_wrong_and_both_orders_of_right_and_wrong() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		Case.offer(farm)
		var me: String = farm.local_player_id
		var who: String = net._id(guest)
		for task: Array in Case.TASKS.slice(0, 4):
			Case.Cloud.stand(farm, me, task[2])
			if not farm.call(task[0], ID, task[1], me).ok:
				return "Could not take photographs."
		for player: String in [me, who]:
			Case.Cloud.stand(farm, player, "tea_tray")
		var first: Array = _book(farm)
		for pair: Array in [[4.0, 12.0], [4.0, 8.0], [8.0, 4.0], [400.0, Case.RPM], [Case.RPM, 400.0]]:
			var start: float = GameClock.elapsed_days
			var guest_first: bool = pair[0] in [8.0, Case.RPM]
			var a: Dictionary = net._ask(guest, &"side_answer", [ID, pair[0]]) if guest_first else farm.side_answer(ID, pair[0], me)
			var after: Array = _book(farm)
			var b: Dictionary = farm.side_answer(ID, pair[1], me) if guest_first else net._ask(guest, &"side_answer", [ID, pair[1]])
			if pair[0] == Case.RPM and b.line != YardQuests.line("together"):
				return "A friend's late reply at the brake got: %s." % [b]
			if a.ok != guest_first or b.ok or _book(farm) != after or farm.side_state[ID].value != pair[0]:
				return "Two replies at %s: %s, %s." % [pair, a, b]
			if absf((GameClock.elapsed_days - start) * 1440.0 - (0.0 if a.ok else 60.0)) > 1e-6:
				return "Charged twice at %s." % [pair]
			if pair[1] == 12.0 or pair[0] == Case.RPM:
				var late: Node = net._join()
				if late == null or late.commands.state.side_state != farm.side_state or late.commands.state.lab_xp != farm.lab_xp:
					return "Late join at %s lost the book." % [pair]
				if TrayQuest.card(late.commands.state.side_state[ID]) != TrayQuest.card(farm.side_state[ID]):
					return "Late join missed the hint."
			if pair[0] == 8.0 or pair[1] in [8.0, Case.RPM]:
				OS.delay_msec(YardQuests.TOGETHER_MS + 20)
		return "" if QuestEngine.is_done(farm, ID) and _book(farm).slice(3) == [first[3] + 80, first[4], first[5] + 1] else "Expected one payout.")

func test_two_guest_packets_in_flight() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if other == null:
			return "Missing second guest."
		CoopSession.players.assign(net._host_end.players)
		Case.offer(farm)
		for task: Array in Case.TASKS.slice(0, 4):
			Case.Cloud.stand(farm, farm.local_player_id, task[2])
			if not farm.call(task[0], ID, task[1], farm.local_player_id).ok:
				return "Could not reach the speed question."
		for end: Node in [guest, other]:
			Case.Cloud.stand(farm, net._id(end), "tea_tray")
		var before: Array = _book(farm)
		net._see([guest, other])
		FarmCommands.guest = true
		var first: Array = net._send(guest, &"side_answer", [ID, 4.0])
		var second: Array = net._send(other, &"side_answer", [ID, 12.0])
		FarmCommands.guest = false
		if not net._both(func() -> bool: return not first.is_empty() and not second.is_empty()):
			return "Missing reply."
		var value: float = farm.side_state[ID].value
		var lines: Array = [first[0].line, second[0].line]
		if value not in [4.0, 12.0] or TrayQuest.hint("doubled", value) not in lines or YardQuests.line("together") not in lines:
			return "Wrong simultaneous replies: %s." % [lines]
		return "" if absf((GameClock.elapsed_days - before[2]) * 1440.0 - 60.0) < 1e-6 and _book(farm).slice(3) == before.slice(3) else "Wrong cost or payout.")
