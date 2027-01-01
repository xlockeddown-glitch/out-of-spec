extends RefCounted

const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const CASES := [
	[Town.ID, "bunting", 11, HullabalooHub.BUNTING_AT],
	[Town.ID, "otto", 12, HullabalooHub.OTTO_AT],
	[GoatPrint.ID, "pru", 10, HullabalooHub.PRU_AT],
	[FizzSurvey.ID, "otto", 12, HullabalooHub.OTTO_AT],
]
var net := Net.new()

func test_host_and_guest_talk_on_the_round() -> String:
	for task: Array in CASES:
		var issue: String = net._play(_check.bind(task))
		if issue != "":
			return issue
	return ""

func _check(farm: Node, guest: Node, task: Array) -> String:
	var quest: String = task[0]
	var id: String = task[1]
	var start := GameClock.elapsed_at_hour(10, task[2])
	GameClock.elapsed_days = start
	match quest:
		Town.ID: Town.offer(farm, "festival")
		GoatPrint.ID: Town.Offers._before_goat(farm)
		FizzSurvey.ID: Town.Offers._before_survey(farm)
	farm.side_quests()
	var read := quest == Town.ID and id == "otto"
	if read:
		Town.stand(farm, farm.local_player_id, TownRounds.pose("bunting", start).at)
		if not farm.side_step(quest, "talk", farm.local_player_id).ok:
			return "Could not ask Bunting before Otto."
	var action: StringName = &"side_read" if read else &"side_step"
	var args: Array = [quest, 0] if read else [quest, "talk"]
	var quests: Dictionary = farm.quest_state.duplicate(true)
	var fresh: Dictionary = farm.side_state[quest].duplicate(true)
	var home: Vector2 = task[3]
	var away: Vector2 = TownRounds.pose(id, start + 0.75 / 24.0).at
	var behind := home - Vector2.from_angle(deg_to_rad(TownRounds.pose(id, start).deg)) * 5.45
	for end: Node in [net._host_end, guest]:
		var who: String = net._id(end)
		for check: Array in [[22.5, home, false], [3.0, behind, false], [22.5, away, true], [2.0, behind, true]]:
			farm.quest_state = quests.duplicate(true)
			farm.side_state[quest] = fresh.duplicate(true)
			GameClock.elapsed_days = start + check[0] / GameClock.seconds_per_day
			Town.stand(farm, who, check[1])
			net._see([guest])
			var saved: Dictionary = farm.farm_to_dict()
			var reply: Variant = net._ask(end, action, args)
			if not reply is Dictionary or reply.ok != check[2]:
				return "%s %s for %s at %s gave %s." % [quest, id, who, check, reply]
			if not reply.ok and saved != farm.farm_to_dict():
				var after: Dictionary = farm.farm_to_dict()
				for key: String in saved:
					if after[key] != saved[key]:
						return "%s %s refusal changed %s, %s to %s." % [quest, who, key, str(saved[key]).left(240), str(after[key]).left(240)]
				return "Refusing a distant talk changed the book."
			if reply.ok and farm.side_state[quest].by != who:
				return "The talk went to the wrong walker."
	# While the guest waits for the reply, the host starts the same conversation.
	farm.quest_state = quests.duplicate(true)
	farm.side_state[quest] = fresh.duplicate(true)
	GameClock.elapsed_days = start + 0.75 / 24.0
	Town.stand(farm, net._id(guest), away)
	Town.stand(farm, net._id(net._host_end), away)
	net._see([guest])
	FarmCommands.guest = true
	var changes: Array[bool] = []
	farm.side_changed.connect(func() -> void: changes.append(true))
	var pending: Array = net._send(guest, action, args)
	FarmCommands.guest = false
	var local: Dictionary = farm.call(action, quest, args[1], net._id(net._host_end))
	if not net._both(func() -> bool: return not pending.is_empty()) or not local.ok or pending[0].ok != read or changes.size() != 1:
		return "Two walkers advanced the same talk twice."
	return ""
