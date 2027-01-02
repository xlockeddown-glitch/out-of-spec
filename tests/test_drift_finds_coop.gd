extends "res://tests/coop_farm.gd"
## Guests grab the drifting lumps, pop the ice bubbles and lift the top hats by the host's word: one from the farm, one
## of their own, one that is gone, and what somebody sees who joins late.

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, args: Array) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"grab_drifter", args)


func test_a_guest_grabs_them_by_the_hosts_word() -> String:
	return _play(_visit.bind(Shuttle.BELT))


func test_a_guest_pops_the_ice_bubbles_by_the_hosts_word() -> String:
	return _play(_visit.bind(Shuttle.OUTER_MOONS))


func test_a_guest_lifts_the_hats_by_the_hosts_word() -> String:
	return _play(_visit.bind(Shuttle.HULLABALOO))


func test_a_guest_scoops_the_dust_by_the_hosts_word() -> String:
	return _play(_visit.bind(Shuttle.OWN))


func _visit(farm: GameStateScript, guest: Node, place: String) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	var deal := DriftFinds.deal(farm.world_seed, place, day)
	if deal != DriftFinds.deal(copy.world_seed, place, day):
		return "Two different days."
	var first := DriftFinds.find_id(place, 0)
	var good: String = DriftFinds.spec(deal[0]).good
	var stock := TradeRules.stock(farm, good)
	var trip: Dictionary = { "moon": place, "ends_at": day + 3.0 }
	if Shuttle.is_long_haul(place): # Hullabaloo is a day trip.
		trip["expedition"] = true
	# Only the guest thinks that they went.
	copy.shuttle_trips[who] = trip.duplicate()
	copy.player_places[who] = [place, 0]
	farm.player_places[who] = ["farm", 0]
	var far := _send(guest, [first, day])
	if not _both(func() -> bool: return not far.is_empty()) or far[0] != DriftFinds.word("closer", place) or not farm.belt_finds_taken.is_empty():
		return "The guest's own word was enough: %s" % [far]
	for player: String in [HOST, who]:
		farm.shuttle_trips[player] = trip.duplicate()
		farm.player_places[player] = [place, 0]
	var shown: Array = []
	copy.belt_finds_changed.connect(func() -> void: shown.append(copy.belt_finds_taken.duplicate(true)))
	var pending := _send(guest, [first, day])
	if not pending.is_empty():
		return "The guest answered themselves."
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "":
		return "A grab: %s" % [pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.belt_finds_taken == farm.belt_finds_taken and TradeRules.stock(copy, good) == stock + 1) or shown.is_empty():
		return "The guest does not hear about it: %s" % [copy.belt_finds_taken]
	if DriftFinds.found(copy, place, who) != [deal[0]] or not DriftFinds.found(farm, place, HOST).is_empty():
		return "On the racks: %s and %s." % [DriftFinds.found(copy, place, who), DriftFinds.found(farm, place, HOST)]
	if _host_end.commands.execute(HOST, &"grab_drifter", [first, day]) != DriftFinds.word("gone", place):
		return "The host gets the same lump."
	var second := DriftFinds.find_id(place, 1)
	if _host_end.commands.execute(HOST, &"grab_drifter", [second, day]) != "":
		return "The host gets none."
	var late_grab := _send(guest, [second, day])
	if not _both(func() -> bool: return not late_grab.is_empty()) or late_grab[0] != DriftFinds.word("gone", place):
		return "The host's lump went twice: %s" % [late_grab]
	var late: Node = _join()
	if late == null or late.commands.state.belt_finds_taken != farm.belt_finds_taken or DriftFinds.left(late.commands.state, place) != DriftFinds.per_day(place) - 2:
		return "Whoever joins late does not know."
	return ""
