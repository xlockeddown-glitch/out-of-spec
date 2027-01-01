extends "res://tests/coop_farm.gd"
## A guest meets the moon animals by the host's word: a try from the farm, a wrong one, a right one, one gift.

const HOST: String = GameState.HOST_PLAYER_ID


func _send(guest: Node, args: Array) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"meet_moon_animal", args)


func test_a_guest_meets_them_by_the_hosts_word() -> String:
	return _play(_visit)


func _visit(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	for kind: String in MoonMeetings.KINDS:
		var area: String = MoonMeetings.KINDS[kind].get("area", "")
		var place: String = MoonMeetings.KINDS[kind].get("place", "farm")
		var trip: Dictionary = { "moon": place, "ends_at": day + 3.0 }
		if Shuttle.is_long_haul(place):
			trip.expedition = true
		var made := MoonMeetings.plan(farm.world_seed, kind, day, 0)
		if made != MoonMeetings.plan(copy.world_seed, kind, day, 0):
			return "Two different animals."
		var right: Array = [kind, day, 0, made.answer]
		var wrong: Array = [kind, day, 0, made.answer + 900 if kind == "moon_mouse" else made.answer + 1]
		var gift := MoonMeetings.gift(farm.world_seed, kind, day)
		var good: String = "" if gift == "" else ("stone" if gift == "stone" else FabRules.COLLECTIBLE_INPUT + gift)
		var stock: int = 0 if good == "" else TradeRules.stock(farm, good)
		# Only the guest thinks that they went.
		if area == "":
			copy.shuttle_trips[who] = trip.duplicate()
		copy.player_places[who] = [place, 0]
		farm.player_places[who] = ["farm", 0]
		_host_end.commands.walkers.in_area.erase(who)
		var far := _send(guest, right)
		if not _both(func() -> bool: return not far.is_empty()) or far[0] != "Walk a little closer.":
			return "The guest's own word was enough for the %s: %s" % [kind, far]
		for player: String in [HOST, who]:
			farm.player_places[player] = [place, 0]
			if area == "":
				farm.shuttle_trips[player] = trip.duplicate()
			else:
				farm.shuttle_trips.erase(player)
				_host_end.commands.walkers.in_area[player] = {"area": area, "pose": [0.0, 0.0, 0.0, 0.0, 0.0]}
		var miss := _send(guest, wrong)
		if not _both(func() -> bool: return not miss.is_empty()) or miss[0] != MoonMeetings.reply(made, wrong[3]).line or farm.met_today(kind, who):
			return "A wrong answer: %s" % [miss]
		var pending := _send(guest, right)
		if not pending.is_empty():
			return "The guest answered themselves."
		var line: String = MoonMeetings.reply(made, made.answer).line
		if not _both(func() -> bool: return not pending.is_empty()) or not pending[0].begins_with(line) or (good != "") != (pending[0] != line):
			return "A right answer for the %s: %s" % [kind, pending]
		if _host_end.commands.execute(HOST, &"meet_moon_animal", right) != line:
			return "The host gets no meeting of their own, or a second gift."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.met_today(kind, who) and copy.met_today(kind, HOST)):
			return "The guest does not hear about it."
		if good != "" and (TradeRules.stock(farm, good) != stock + 1 or TradeRules.stock(copy, good) != stock + 1):
			return "There is one gift a day."
		farm.player_places[who] = [place, 0]
		var again := _send(guest, right)
		if not _both(func() -> bool: return not again.is_empty()) or again[0] != "You've already stopped here today.":
			return "Twice in a day: %s" % [again]
	var late: Node = _join()
	if late == null or not late.commands.state.met_today("snow_weasel", who) or late.commands.state.animals_met != farm.animals_met:
		return "Whoever joins late does not know."
	return ""
