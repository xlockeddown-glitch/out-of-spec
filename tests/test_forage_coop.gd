extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, find: Dictionary) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"take_forage", [find.id, GameClock.get_day_index()])


func test_guest_reach_race_and_late_join() -> String:
	return _play(_share)


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day: int = GameClock.get_day_index()
	var today := Forage.for_day(farm.world_seed, day)
	if today.size() != 26 or today != Forage.for_day(copy.world_seed, day):
		return "The guest got a different list."
	var packet: Dictionary = ZoneDepth.find_in({"finds": today}, "packet_0")
	var start: int = TradeRules.stock(farm, Forage.good(packet.kind))
	_walk(HOST, packet.at)
	_walk(who, Vector2.ZERO)
	var far := _send(guest, packet)
	if not _both(func() -> bool: return not far.is_empty()) or far[0] != "Walk a little closer." or not farm.forage_taken.is_empty():
		return "The guest used the host's position."
	_walk(HOST, Vector2.ZERO)
	_walk(who, packet.at)
	# What the guest's farm view redraws on.
	var redraws: Array[int] = [0]
	copy.forage_changed.connect(func() -> void: redraws[0] += 1)
	var got := _send(guest, packet)
	if not _both(func() -> bool: return not got.is_empty()) or got[0] != "":
		return "A guest beside the packet could not take it. %s" % [got]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.forage_taken_today() == [packet.id]):
		return "The packet remained on the guest's screen."
	if redraws[0] == 0:
		return "Nothing told the guest's farm to redraw."
	for state: GameStateScript in [farm, copy]:
		if state.skill_xp("scavenging", who) != 5 or state.skill_xp("scavenging", HOST) != 0:
			return "Wrong player earned Scavenging XP."
		if TradeRules.stock(state, Forage.good(packet.kind)) != start + 1:
			return "The packet was not in the shared bag."
	# Both requests are live. The host acts before polling the guest's packet.
	var stone: Dictionary = today.front()
	var before: int = farm.stone
	_walk(HOST, stone.at)
	_walk(who, stone.at)
	var pending := _send(guest, stone)
	if not pending.is_empty() or _host_end.commands.execute(HOST, &"take_forage", [stone.id, day]) != "":
		return "The host did not take the stone first."
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "Someone already picked it up.":
		return "The second player did not hear it was gone. %s" % [pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.forage_taken_today() == [packet.id, stone.id]):
		return "The guest kept the stone on the ground."
	var late: Node = _join()
	if late == null:
		return "No late join."
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.forage_taken_today() != [packet.id, stone.id] or state.stone != before + 1:
			return "Missing or double pickup."
		if state.skill_xp("scavenging", HOST) != 4 or state.skill_xp("scavenging", who) != 5:
			return "Both players got paid for the stone."
	# A guest hears no day_started. The host's clock going past 06:00 has to say it.
	redraws[0] = 0
	var now: float = GameClock.elapsed_days
	var clock: Dictionary = FarmSync.clock(farm)
	clock["elapsed_days"] = now + 1.0
	var was_guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var refused: String = FarmSync.follow_clock(clock, copy)
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = now
	return "" if refused == "" and redraws[0] == 1 else "The new day drew the guest's finds %d times. %s" % [redraws[0], refused]
