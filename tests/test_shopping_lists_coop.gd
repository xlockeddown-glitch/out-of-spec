extends "res://tests/coop_farm.gd"

const HOST: String = GameState.HOST_PLAYER_ID


func test_guest_race_last_list_and_forgery() -> String:
	return _play(_share)


func _send(guest: Node, day: int, id: String = "list_0") -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, &"take_forage", [id, day])


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day: int = GameClock.get_day_index()
	var today := Forage.for_day(farm.world_seed, day)
	for id: String in ["star_0", "list_0"]:
		_walk(who, ZoneDepth.find_in({"finds": today}, id).at)
		var bad := _send(guest, day if id == "star_0" else day - 1, id)
		var reason: String = "It has gone out." if id == "star_0" else "The ground has changed."
		if not _both(func() -> bool: return not bad.is_empty()) or bad[0] != reason or not farm.forage_taken.is_empty():
			return "Guest took a daytime star or yesterday's paper."
	var expected := Forage.next_list(farm.world_seed, [])
	var got := _send(guest, day)
	if not _both(func() -> bool: return not got.is_empty()) or got[0] != "" or copy.shopping_lists != [expected]:
		return "The guest did not get the paper before the answer."
	for state: GameStateScript in [farm, copy]:
		if state.shopping_lists != [expected] or state.skill_xp("scavenging", who) != 9 or state.skill_xp("scavenging", HOST) != 0:
			return "Wrong guest reward."
	while farm.shopping_lists.size() < 15:
		farm.shopping_lists.append(Forage.next_list(farm.world_seed, farm.shopping_lists))
	GameClock.elapsed_days += 1.0
	day += 1
	var last: Dictionary = ZoneDepth.find_in({"finds": Forage.for_day(farm.world_seed, day)}, "list_0")
	_walk(who, last.at)
	_walk(HOST, last.at)
	var pending := _send(guest, day)
	if not pending.is_empty() or _host_end.commands.execute(HOST, &"take_forage", [last.id, day]) != "":
		return "Host did not win the race."
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "Someone already picked it up.":
		return "The second player did not hear it was gone."
	var late := _join()
	if late == null:
		return "Late join failed."
	for state: GameStateScript in [farm, copy, late.commands.state]:
		if state.shopping_lists != farm.shopping_lists or state.shopping_lists.back() != "last_word" or state.decor_stock(Forage.FRIDGE) != 1:
			return "A paper or the fridge was missing or doubled."
		if state.skill_xp("scavenging", who) != 9 or state.skill_xp("scavenging", HOST) != 9:
			return "Both players earned XP for the last list."
	GameClock.elapsed_days += 1.0
	_walk(who, ZoneDepth.find_in({"finds": Forage.for_day(farm.world_seed, day + 1)}, "list_0").at)
	var forged := _send(guest, day + 1)
	if not _both(func() -> bool: return not forged.is_empty()) or forged[0] != "There is nothing there.":
		return "Accepted a forged list."
	if not farm.forage_taken_today().is_empty() or farm.shopping_lists.size() != 16 or farm.decor_stock(Forage.FRIDGE) != 1 or farm.skill_xp("scavenging", who) != 9:
		return "Forgery changed the farm."
	return ""
