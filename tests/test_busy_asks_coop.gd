extends "res://tests/coop_farm.gd"

const Busy: GDScript = preload("res://tests/test_busy_asks.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_the_live_ask_names_the_player_and_an_old_ask_stays_out_of_replay() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		farm.lab_xp = farm.xp_for_level(3)
		farm.player_loadouts[who] = farm.loadout_of(who)
		farm.player_loadouts[who].name = "Fern"
		var hello: Dictionary = Busy.quest("daily_tibby_hello")
		var hens: Dictionary = Busy.quest("daily_lin_hens")
		farm.feed_bin = {"turnip_tops": 3}
		var heard: Array[String] = []
		copy.phone_message.connect(func(line: String) -> void: heard.append(line))
		QuestEngine._update_dailies(farm, [hens], [HOST], true)
		QuestEngine._update_dailies(farm, [hello], [who], true)
		var mine: String = "Today's ask: %s, leave feed for the hens west of the plot." % CoopUI.player_name(HOST, farm)
		var theirs: String = "Today's ask: Fern, talk to two different people today."
		if not _synced(farm, copy, who):
			return "The asks did not sync."
		for log: Array in [farm.phone_log, heard]:
			if not "\n".join(log).contains(mine) or not "\n".join(log).contains(theirs):
				return "The two live asks need their owners: %s" % [log]
		for player: String in [HOST, who]:
			farm.talk_to_npc("bram", player)
			farm.talk_to_npc("lin", player)
			QuestEngine._update_dailies(farm, [hello], [who], false)
			if QuestEngine.daily_done(farm, who) != (player == who):
				return "Only Fern's greetings should count."
		var late: Node = _join()
		if late == null:
			return "Late join failed."
		var fresh: GameStateScript = late.commands.state
		var ask: String = "Today's ask: %s," % CoopUI.player_name(fresh.local_player_id, farm)
		if not "\n".join(fresh.phone_log).contains(ask) or "\n".join(fresh.phone_replay_lines(99)).contains(theirs):
			return "The late player should get a fresh ask and no replay of Fern's."
		return "")


func test_same_shared_chore_names_both_players() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var both: Array[String] = [HOST, copy.local_player_id]
		farm.lab_xp = farm.xp_for_level(3)
		farm.feed_bin = {"turnip_tops": 3}
		var asks: Array[Dictionary] = [Busy.quest("daily_lin_hens")]
		QuestEngine._update_dailies(farm, asks, both, true)
		if not _synced(farm, copy, both[1]):
			return "The two asks did not arrive."
		farm.feed_animals("dome_hen", HOST)
		QuestEngine._update_dailies(farm, asks, both, false)
		for player: String in both:
			var text: String = "Today's ask: %s, leave feed for the hens west of the plot." % CoopUI.player_name(player, farm)
			if not "\n".join(copy.phone_log).contains(text) or not QuestEngine.daily_done(farm, player):
				return "The shared chore missed " + player
		return "")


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
