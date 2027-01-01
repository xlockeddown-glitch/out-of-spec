extends RefCounted

const Solo := preload("res://tests/test_honest_dipstick.gd")
const D := Solo.D
const ID: String = Solo.ID
var net := preload("res://tests/test_claim_coop.gd").new()
const TALK: Array = [&"side_step", "talk"]
const TASKS: Array = [
	[&"side_step", "talk", "asked"], [&"side_read", 1, "asked"], [&"side_read", 0, "looked"],
	[&"side_step", "talk", "caught"], [&"side_read", 2, "caught"], [&"side_read", 3, "caught"],
	[&"side_read", 4, "caught"], [&"side_read", 5, "caught"], [&"side_read", 6, "marked"],
	[&"side_answer", 391.5, "known"], [&"side_step", "talk", "given"]]

func _book(farm: Node) -> Array:
	return [farm.side_state, farm.quest_state, GameClock.elapsed_days, farm.credits, farm.lab_xp, farm.quest_points].duplicate(true)

func _free(farm: Node, guest: Node, task: Array, line: String = "") -> bool:
	var before: Array = _book(farm)
	var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
	return reply is Dictionary and not reply.ok and reply.line != "" and (line == "" or reply.line == line) and before == _book(farm)

func test_guest_alone_and_split() -> String:
	for split: bool in [false, true]:
		var why: String = net._play(_play.bind(split))
		if why != "": return why
	return ""

func _play(farm: Node, guest: Node, split: bool) -> String:
	Solo.offer(farm)
	var who: String = guest.commands.state.local_player_id
	var xp: int = farm.lab_xp
	var cr: int = farm.credits
	for i: int in TASKS.size():
		var task: Array = TASKS[i]
		if not split:
			var why: String = _reload(farm)
			if why != "": return why
		var by: String = Solo.HOST if split and i % 2 == 0 else who
		farm._walkers().in_area.erase(who)
		net._walk(who, PatchQuests.HATCH_AT)
		if not _free(farm, guest, task): return "Worked from the hatch at %d" % i
		Solo.tank(farm, who)
		farm._walkers().in_area[who].area = AiringCupboard.ID
		if not _free(farm, guest, task): return "Wrong room at %d" % i
		Solo.tank(farm, who, Solo.N.LADDER)
		if not _free(farm, guest, task): return "Too far at %d" % i
		if i == 0:
			farm._walkers().in_area.erase(who)
			net._walk(who, D.PATCH)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20)
			if not _free(farm, guest, task): return "Met Edda outside at night."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8)
			net._walk(by, D.PATCH)
		else:
			Solo.tank(farm, who)
			Solo.tank(farm, by)
		if i == 3:
			net._days[guest] = GameClock.elapsed_at_hour(7, 20)
			if not _free(farm, guest, task, D.line("day")): return "Daylight visitor."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 20)
		if i == 4: GameClock.elapsed_days = GameClock.elapsed_at_hour(8, 8)
		if i in range(4, 9):
			if not _free(farm, guest, [&"side_read", 3 if i == 4 else 2]) or not _free(farm, guest, TASKS[9]): return "Out of order."
		if i == 9:
			for value: float in [-1, 1e6, 1e30]:
				if not _free(farm, guest, [&"side_answer", value]): return "Charged for %s" % value
			for value: float in [NAN, INF, -INF]:
				var before: Array = _book(farm)
				if CoopSession.plain_arguments([ID, value]) or farm.side_answer(ID, value, who).ok or before != _book(farm): return "Nonfinite answer."
		var start: float = GameClock.elapsed_days
		var reply: Variant = net._ask(guest, task[0], [ID, task[1]]) if by == who else farm.call(task[0], ID, task[1], by)
		if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != task[2] or farm.side_state[ID].by != by or GameClock.elapsed_days != start:
			return "Split %s at %s got %s" % [split, task, reply]
		# A second greeting at the patch is answered by Edda's calm line (she has already been told);
		# every other shared reading or handover is told a friend just did it.
		var late_line: String = D.line("calm") if i == 0 else PatchQuests.line("together")
		if by == Solo.HOST and not _free(farm, guest, task, late_line):
			return "A friend missed the shared reading or handover at %d." % i
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state): return "Lost a reading."
	if not _free(farm, guest, TALK) or not QuestEngine.is_done(guest.commands.state, ID): return "Duplicate or missing finish."
	var issue: String = _reload(farm)
	if issue != "": return issue
	return "" if farm.lab_xp == xp + 80 and farm.credits == cr and farm.quest_points[who][ID] == 1 else "Wrong reward."

func _reload(farm: Node) -> String:
	var saves := Solo.Well.Offers.new()
	var copy: Node = saves._farm()
	var why: String = copy.farm_from_dict(saves._saved(farm))
	var row: Dictionary = farm.side_state[ID]
	if copy.side_state[ID] != row or D.location(copy) != D.location(farm) or QuestEngine.is_done(copy, ID) != QuestEngine.is_done(farm, ID):
		why += " Edda or her marks changed on load at " + row.stage
	copy.free()
	return why

func test_answer_races_and_late_joins() -> String:
	return await Solo.Yard.new()._held(func() -> String:
		for pair: Array in [[500.0, 109.0], [109.0, 391.0], [391.0, 500.0]]:
			var issue: String = net._play(_race.bind(pair))
			if issue != "": return issue
		return "")

func _race(farm: Node, guest: Node, pair: Array) -> String:
	Solo.offer(farm)
	var who: String = guest.commands.state.local_player_id
	for player: String in [Solo.HOST, who]: Solo.tank(farm, player)
	farm.side_state[ID].merge({"stage": "marked", "found": 127, "by": who}, true)
	farm.side_quests()
	net._host_sync.send_farm()
	if not net._both(func() -> bool: return guest.commands.state.side_state == farm.side_state): return "No question."
	var before: Array = _book(farm)
	for link: Dictionary in net._host_end._links.values(): link.tokens = float(CoopSession.BURST)
	var pending: Array = net._request(guest, &"side_answer", [ID, pair[1]])
	var first: Dictionary = farm.side_answer(ID, pair[0])
	var after: Array = _book(farm)
	if not net._both(func() -> bool: return not pending.is_empty()) or pending[0].ok or pending[0].line != PatchQuests.line("together") or after != _book(farm):
		return "Late reply at %s was %s." % [pair, pending]
	if first.ok != (pair[0] == 391.0) or absf((GameClock.elapsed_days - before[2]) * 1440 - (0 if first.ok else 60)) > 1e-6: return "Double cost."
	if not first.ok:
		var why: String = _late(farm, false)
		if why != "": return why
		if not farm.side_answer(ID, 391.0).ok: return "No retry."
	if not net._see([guest]) or not net._ask(guest, &"side_step", [ID, "talk"]).ok or not net._see([guest]) or not _free(farm, guest, TALK): return "Handover."
	if farm.lab_xp != before[4] + 80 or farm.credits != before[3] or farm.quest_points[who][ID] != 1: return "Double payment."
	return _late(farm, true)

func _late(farm: Node, done: bool) -> String:
	var late: Node = net._join()
	if late == null: return "No late join."
	var copy: Node = late.commands.state
	if copy.side_state != farm.side_state or copy.lab_xp != farm.lab_xp or QuestEngine.is_done(copy, ID) != done: return "Lost book or rewards."
	var patch := PatchQuestProps.new()
	patch.refresh(copy)
	var scene: WalkAreaScene = Solo.Cup.new()._visit(Solo.N.ID)
	var room: NumberNoughtRoom = scene._root.get_node("NumberNought")
	room.refresh(copy)
	var outside: Node = patch.find_child("Edda", true, false)
	var ok: bool = (outside != null) == done and room.has_node("Visitor/Edda") != done and room.has_node("Rule") != done
	if done: ok = ok and outside._poses.pose == "sit"
	else: ok = ok and D.card(copy.side_state[ID]).lines.has(D.hint(farm.side_state[ID].value))
	scene.free()
	patch.free()
	return "" if ok else "Late join missed Edda, the marks or the hint."
