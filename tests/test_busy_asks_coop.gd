extends "res://tests/coop_farm.gd"

const Busy: GDScript = preload("res://tests/test_busy_asks.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_two_asks_and_one_friend_doing_the_work() -> String:
	return _play(_friends)


func _friends(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var both: Array[String] = [HOST, who]
	farm.lab_xp = farm.xp_for_level(3)
	for id: String in Busy.IDS:
		Busy.morning(farm, id, GameClock.get_day_index() + 14)
		Busy.finish_gates(farm, id)
		Busy.prepare(farm, id)
		var ask: Dictionary = Busy.quest(id)
		var choices: Array[Dictionary] = [ask]
		QuestEngine._update_dailies(farm, choices, both, true)
		for player: String in both:
			if QuestEngine.daily_ask(farm, player) != ask or QuestEngine.daily_done(farm, player):
				return "%s never received %s." % [player, id]
		if not _synced(farm, copy, who):
			return "The guest missed %s." % id
		if QuestEngine.daily_ask(copy, HOST) != ask or QuestEngine.daily_ask(copy, who) != ask:
			return "The guest's copy does not hold the host's %s." % id
		var rows: Array = QuestLog.build(QuestEngine.daily_quests(), copy.quest_state, copy.player_quest_state.get(HOST, {})).open
		if not rows.any(func(row: Dictionary) -> bool: return row.id == id):
			return "The guest cannot read the host's %s in the list." % id
		Busy.do_ask(farm, id, HOST)
		QuestEngine._update_dailies(farm, choices, both, false)
		if not QuestEngine.daily_done(farm, HOST):
			return "Host did not finish %s." % id
		if id in Busy.OWN:
			if QuestEngine.daily_done(farm, who) or not farm.player_quest_state[who][id].shown.is_empty():
				return "The host's visit moved the guest's %s." % id
			Busy.do_ask(farm, id, who)
			QuestEngine._update_dailies(farm, choices, both, false)
		if not QuestEngine.daily_done(farm, who) or not _synced(farm, copy, who):
			return "Guest did not see %s finished." % id
	return ""


func _synced(farm: GameStateScript, copy: GameStateScript, who: String) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool:
		return copy.player_quest_state == farm.player_quest_state and QuestEngine.daily_ask(copy, who) == QuestEngine.daily_ask(farm, who))


func test_a_guest_does_the_pockets_and_the_frost() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var both: Array[String] = [HOST, who]
		farm.lab_xp = farm.xp_for_level(3)
		for id: String in [Busy.POCKETS, Busy.FROST]:
			Busy.morning(farm, id, GameClock.get_day_index() + 14)
			Busy.finish_gates(farm, id)
			var ask: Dictionary = Busy.quest(id)
			var choices: Array[Dictionary] = [ask]
			QuestEngine._update_dailies(farm, choices, both, true)
			var before: int = farm.credits
			Busy.do_ask(farm, id, who)
			QuestEngine._update_dailies(farm, choices, both, false)
			for player: String in both:
				if not QuestEngine.daily_done(farm, player):
					return "%s did not see the guest finish %s." % [player, id]
			if farm.credits != before + 2 * ask.rewards.credits or not _synced(farm, copy, who):
				return "Wrong payment or sync for %s." % id
		return "")


func test_two_players_reach_for_the_same_pebbles() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day: int = GameClock.get_day_index()
		farm.lab_xp = farm.xp_for_level(3)
		QuestEngine._update_dailies(farm, [Busy.quest(Busy.PEBBLE)], [HOST, who], true)
		var start: int = Busy.left(farm, Busy.PEBBLE)
		var picked: int = 0
		for find: Dictionary in Forage.for_day(farm.world_seed, day):
			if find.kind != "pebble":
				continue
			for link: Dictionary in _host_end._links.values():
				link.tokens = float(CoopSession.BURST)
			_walk(HOST, find.at)
			_walk(who, find.at)
			var pending: Array = _request(guest, &"take_forage", [find.id, day])
			if picked == 0 and _host_end.commands.execute(HOST, &"take_forage", [find.id, day]) != "":
				return "Host missed the first pebble."
			if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != ("Someone already picked it up." if picked == 0 else ""):
				return "Wrong guest answer %s." % [pending]
			picked += 1
			if Busy.left(farm, Busy.PEBBLE) != start - picked or QuestEngine.daily_done(farm, HOST) != (picked == 2):
				return "The same pebble counted twice or the friend's did not count."
			if picked == 2:
				return "" if QuestEngine.daily_done(farm, who) else "Guest missed the shared payment."
		return "Missing pebbles.")
