extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, m: Dictionary) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"meet_animal", [m.id, GameClock.get_day_index()])


func test_guest_position_one_gift_and_return() -> String:
	return _play(_share)


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	var today := Meetings.for_day(farm.world_seed, day)
	if today.size() != 9 or today != Meetings.for_day(copy.world_seed, day):
		return "Different places on the two farms."
	var m: Dictionary = today.filter(func(entry: Dictionary) -> bool: return entry.gift != "").front()
	if Meetings.KINDS[m.kind].night:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 22)
	var item: String = "stone" if m.gift == "stone" else FabRules.COLLECTIBLE_INPUT + m.gift
	var start := TradeRules.stock(farm, item)
	_walk(HOST, m.at)
	_walk(who, Vector2.ZERO)
	var far := _send(guest, m)
	if not _both(func() -> bool: return not far.is_empty()) or far[0] != "Walk a little closer." or not farm.animals_met.is_empty():
		return "The guest used the host's position."
	_walk(who, m.at)
	var pending := _send(guest, m)
	if not pending.is_empty():
		return "The guest was not in flight."
	var answer: String = _host_end.commands.execute(HOST, &"meet_animal", [m.id, day])
	var line: String = DataManager.get_value(&"animals", "meetings/" + m.kind).lines[0]
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != line or answer != line + " There's something by its feet: %s." % TradeRules.good_name(item):
		return "Expected two visits and one gift. Got %s and %s." % [answer, pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.met_today(m.id, who) and copy.met_today(m.id, HOST)):
		return "Missing visits on the guest."
	var late: Node = _join()
	if late == null:
		return "No late join."
	var xp: int = DataManager.get_record(&"skills", "meet_" + m.kind, "xp_sources").xp
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.animals_met != farm.animals_met or TradeRules.stock(state, item) != start + 1:
			return "Wrong shared record or duplicate gift."
		for player: String in [who, HOST]:
			if state.skill_xp("taming", player) != xp:
				return "Wrong personal XP."
	_walk(HOST, Vector2.ZERO)
	_walk(late.commands.state.local_player_id, m.at)
	var last := _send(late, m)
	if not _both(func() -> bool: return not last.is_empty()) or last[0] != line or TradeRules.stock(farm, item) != start + 1:
		return "Late guest could not visit or got another gift."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players):
		return "Guest did not leave."
	guest.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return who in _host_end.players and copy.local_player_id == who and _syncs[1].has_farm()):
		return "Guest could not return."
	_walk(who, m.at)
	var again := _send(guest, m)
	if not _both(func() -> bool: return not again.is_empty()) or again[0] != "You've already stopped here today." or not copy.met_today(m.id, who):
		return "The returning player lost the meeting."
	return ""
