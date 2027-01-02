extends "res://tests/coop_farm.gd"
## Guests open the finds of the far caves by the host's word: one from the hub, one of their own, one that is gone, and
## what somebody sees who joins late.

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, args: Array) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"grab_drifter", args)


func test_a_guest_opens_them_by_the_hosts_word() -> String:
	return _play(_visit)


func _visit(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	for place: String in DataManager.get_value(CaveFinds.TABLE, "places"):
		var area := WalkArea.get_area(place)
		var deal := CaveFinds.deal(farm.world_seed, place, day)
		if deal != CaveFinds.deal(copy.world_seed, place, day):
			return "Two different days."
		var pose := func(at: Vector3) -> Array: return [at.x, at.y, at.z, 0.0, 0.0]
		var good: String = CaveFinds.spec(deal[0].kind).good
		var stock := TradeRules.stock(farm, good)
		for player: String in [HOST, who]:
			farm.player_places[player] = [area.hub_place, 0]
		# Only the guest thinks that they went in.
		copy.walkers_node.enter_area(who, place, pose.call(deal[0].at))
		var far := _send(guest, [deal[0].id, day])
		if not _both(func() -> bool: return not far.is_empty()) or far[0] != CaveFinds.word("closer"):
			return "The guest's own word was enough in %s: %s" % [place, far]
		farm.walkers_node.enter_area(who, place, pose.call(deal[0].at))
		farm.walkers_node.enter_area(HOST, place, pose.call(deal[0].at))
		var pending := _send(guest, [deal[0].id, day])
		if not pending.is_empty():
			return "The guest answered themselves."
		if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "":
			return "Opening one in %s: %s" % [place, pending]
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.belt_finds_taken == farm.belt_finds_taken and TradeRules.stock(copy, good) == stock + 1):
			return "The guest does not hear about it in %s." % place
		if not CaveFinds.has_found(copy, deal[0].kind, who) or CaveFinds.has_found(farm, deal[0].kind, HOST):
			return "The wrong one has found it in %s." % place
		if _host_end.commands.execute(HOST, &"grab_drifter", [deal[0].id, day]) != CaveFinds.word("gone"):
			return "The host gets the same one."
	var late: Node = _join()
	if late == null or late.commands.state.belt_finds_taken != farm.belt_finds_taken:
		return "Whoever joins late does not know."
	for place: String in [PolarCrawl.ID, AquiferCrawl.ID, IceCrawl.ID]:
		if CaveFinds.left(late.commands.state, place).size() != 4:
			return "Whoever joins late has the wrong number in %s." % place
	return ""
