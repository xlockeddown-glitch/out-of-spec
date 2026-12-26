extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, id: String) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"meet_animal", [id, GameClock.get_day_index()])


func test_two_visitors_one_gift_and_late_join() -> String:
	return _play(_race)


func _race(farm: GameStateScript, guest: Node) -> String:
	var day := GameClock.get_day_index()
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var today := Meetings.cave_for_day(farm.world_seed, day)
	if today != Meetings.cave_for_day(copy.world_seed, day):
		return "Different cave meetings."
	var m: Dictionary = today.filter(func(row: Dictionary) -> bool: return row.gift != "").front()
	var area := WalkArea.get_area(m.area)
	var pose := [m.at.x, m.at.y, m.at.z, 0.0, 0.0]
	var good: String = "stone" if m.gift == "stone" else FabRules.COLLECTIBLE_INPUT + m.gift
	var stock := TradeRules.stock(farm, good)
	for player: String in [HOST, who]:
		farm.player_places[player] = [area.hub_place, 0]
	farm.walkers_node.enter_area(HOST, area.id, pose)
	# Only the guest thinks they got through the hatch.
	copy.walkers_node.enter_area(who, area.id, pose)
	var refused := _send(guest, m.id)
	if not _both(func() -> bool: return not refused.is_empty()) or refused[0] != "Walk a little closer." or not farm.animals_met.is_empty():
		return "The guest's own pose was enough."
	farm.walkers_node.enter_area(who, area.id, pose)
	var pending := _send(guest, m.id)
	if not pending.is_empty():
		return "Guest did not send a request."
	var answer: String = _host_end.commands.execute(HOST, &"meet_animal", [m.id, day])
	var line: String = DataManager.get_value(&"animals", "meetings/" + m.kind).lines[(day - 1) % 3]
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != line or answer != line + " There's something by its feet: %s." % TradeRules.good_name(good):
		return "Expected two visits and one gift. Got %s and %s." % [answer, pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.met_today(m.id, HOST) and copy.met_today(m.id, who)):
		return "The guest did not see both visits."
	var late := _join()
	if late == null:
		return "Late join failed."
	var xp: int = DataManager.get_record(&"skills", "meet_" + m.kind, "xp_sources").xp
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.animals_met != farm.animals_met or TradeRules.stock(state, good) != stock + 1:
			return "The shared visit or gift did not travel."
		for player: String in [HOST, who]:
			if state.skill_xp("taming", player) != xp:
				return "Wrong personal XP."
	var last: String = late.commands.state.local_player_id
	farm.player_places[last] = [area.hub_place, 0]
	farm.walkers_node.enter_area(last, area.id, pose)
	var reply := _send(late, m.id)
	if not _both(func() -> bool: return not reply.is_empty()) or reply[0] != line or TradeRules.stock(farm, good) != stock + 1 or farm.skill_xp("taming", last) != xp:
		return "Late visitor missed XP or got the gift again."
	return ""
