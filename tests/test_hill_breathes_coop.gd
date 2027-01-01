extends RefCounted
## The Hill Breathes with friends (slice 607): the host decides, and everybody's readings count.

const Net := preload("res://tests/test_claim_coop.gd")
const Vote := preload("res://tests/test_vote_case.gd")
const Solo := preload("res://tests/test_hill_breathes.gd")
const ID: String = HillQuests.ID
var net: Net = Net.new()


func _play(body: Callable) -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		var why: String = Vote.new()._settled(farm, farm._walkers(), "down")
		farm.side_quests()
		if why != "" or not HillQuests.offered(farm):
			return "No offer: " + why
		return body.call(farm, guest))


static func _id(end: Node) -> String:
	return end.commands.state.local_player_id


## Everything the host has reaches `end`.
func _synced(farm: Node, end: Node) -> bool:
	farm.side_changed.emit()
	net._now += 1000000
	net._host_sync.tick(net._now)
	return net._both(func() -> bool: return end.commands.state.side_state == farm.side_state)


func test_a_guest_plays_it_alone_and_a_late_one_sees_it() -> String:
	return _play(func(farm: Node, guest: Node) -> String:
		var who: String = _id(guest)
		var walkers: Node = farm._walkers()
		var before: Array = [farm.credits, farm.lab_xp]
		for deed: Array in [["ferro", &"side_step", "talk"], ["crack", &"side_step", "open"], ["room", &"side_read", 1],
				["room", &"side_read", 3], ["room", &"side_read", 5], ["barometer", &"side_read", 6], ["barometer", &"side_read", 7],
				["room", &"side_answer", 144000.0], ["dov", &"side_step", "talk"]]:
			# The host's own place is no help to a guest who stands somewhere else.
			Solo._go(walkers, farm.HOST_PLAYER_ID, deed[0])
			Solo._go(walkers, who, "crack" if deed[0] != "crack" else "dov")
			var far: Variant = net._ask(guest, deed[1], [ID, deed[2]])
			if not far is Dictionary or far.ok:
				return "%s worked from elsewhere: %s" % [deed, far]
			Solo._go(walkers, who, deed[0])
			var answer: Variant = net._ask(guest, deed[1], [ID, deed[2]])
			if not answer is Dictionary or not answer.ok or farm.side_state[ID].by != who:
				return "%s: %s" % [deed, answer]
			if not _synced(farm, guest):
				return "The guest missed %s." % [deed]
			if AiringCupboard.is_open(guest.commands.state) != (farm.side_state[ID].stage != "asked"):
				return "The guest sees the wrong crack after %s." % [deed]
			if deed[0] == "crack":
				# Still in front of it, the guest can walk straight in.
				if ClaimCase.foot_of(farm, who) != CupboardCrack.MOUTH:
					return "Opening the crack moved the guest."
				var entered: Variant = net._ask(guest, &"cupboard_enter")
				if not entered is Dictionary or not entered.ok:
					return "The open crack refused the guest: %s" % [entered]
		if not QuestEngine.is_done(farm, ID) or farm.credits != before[0] or farm.lab_xp != before[1] + 80:
			return "Wrong pay."
		var late: Node = net._join()
		if late == null or late.commands.state.side_state != farm.side_state or not AiringCupboard.is_open(late.commands.state):
			return "The late guest missed the open crack."
		return "" if QuestEngine.is_done(late.commands.state, ID) else "The late guest gets the quest again.")


func test_two_friends_share_the_readings_and_one_miss() -> String:
	return _play(func(farm: Node, guest: Node) -> String:
		var other: Node = net._join()
		if other == null:
			return "The second guest is missing."
		CoopSession.players.assign(net._host_end.players)
		var walkers: Node = farm._walkers()
		Solo._put(farm, "found", 1 << HillQuests.LUNG)
		Solo._go(walkers, _id(guest), "room")
		Solo._go(walkers, _id(other), "barometer")
		for ask: Array in [[guest, 5], [other, 6], [other, 7]]:
			net._see([ask[0]])
			var answer: Variant = net._ask(ask[0], &"side_read", [ID, ask[1]])
			if not answer is Dictionary or not answer.ok:
				return "Reading %d: %s" % [ask[1], answer]
		if (farm.side_state[ID].found & HillQuests.ALL_READ) != HillQuests.ALL_READ:
			return "Both friends' readings should count."
		Solo._go(walkers, _id(other), "room")
		var before: float = GameClock.elapsed_days
		var lines: Array = []
		net._see([guest, other])
		for answer: Variant in net._race(guest, other, &"side_answer", [ID, 7200.0]):
			if not answer is Dictionary or answer.ok:
				return "7,200 was taken: %s" % [answer]
			lines.append(answer.line)
		if lines.size() != 2 or HillQuests.line("breath") not in lines or HillQuests.line("together") not in lines:
			return "One friend gets the hint and one is told to wait: %s" % [lines]
		if absf((GameClock.elapsed_days - before) * 1440.0 - 60.0) > 1e-6:
			return "Two answers at once took %s minutes." % ((GameClock.elapsed_days - before) * 1440.0)
		var first: Node = guest if farm.side_state[ID].by == _id(guest) else other
		var right: Variant = net._ask(first, &"side_answer", [ID, 144000.0])
		return "" if right is Dictionary and right.ok and farm.side_state[ID].stage == "measured" else "Then the right one: %s" % [right])
