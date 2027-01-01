extends "res://tests/coop_farm.gd"
## A guest at the long jump and on the seesaw: the host's word, one record for the farm, and two on one seesaw.

const HOST: String = GameState.HOST_PLAYER_ID


func _put(farm: GameStateScript, copy: GameStateScript, who: String, moon: String) -> void:
	for player: String in [HOST, who]:
		for state: GameStateScript in [farm, copy]:
			state.shuttle_trips[player] = {"moon": moon, "ends_at": GameClock.elapsed_days + 0.5}
			state.player_places[player] = [moon, 0]


func _stand(farm: GameStateScript, who: String, moon: String, at: Vector3) -> void:
	var walkers: Node = farm.walkers_node
	if who == HOST:
		walkers.moon_moved(moon, at, 0.0, 0.0)
	else:
		walkers.on_moon.erase(who)
		walkers._moon_walked(who, [at.x, at.y, at.z, 0.0, 0.0, walkers.moon_tag(moon)], _now)


func _send(end: Node, action: StringName, args: Array = []) -> String:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var said: Variant = _ask(end, action, args)
	_now += 1000000
	_host_sync.tick(_now)
	return str(said)


func test_a_guest_jumps_for_the_farms_record() -> String:
	return _play(_jump)


func _jump(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day := GameClock.get_day_index()
	var ring := MoonPlay.ring_m(copy.world_seed, day)
	var cm := roundi(ring * 100.0)
	if ring != MoonPlay.ring_m(farm.world_seed, day):
		return "Two rings."
	_put(farm, copy, who, Shuttle.DEIMOS)
	_stand(farm, HOST, Shuttle.DEIMOS, MoonPlay.lane_point(ring))
	if _send(guest, &"land_long_jump", [day, cm, true]) == "" or not farm.moon_play.is_empty():
		return "A guest jumps with the host's feet."
	_stand(farm, who, Shuttle.DEIMOS, MoonPlay.lane_point(ring))
	if _send(guest, &"land_long_jump", [day, cm, true]) != "":
		return "The guest's jump is refused."
	if not _both(func() -> bool: return copy.moon_play.get("record", {}).get("who") == who) or copy.moon_play.ring != [who] \
			or copy.skill_xp("stamina", who) <= 0 or farm.skill_xp("stamina", HOST) != 0:
		return "The guest does not see it: %s." % copy.moon_play
	if _host_end.commands.execute(HOST, &"land_long_jump", [day, cm + 60, false]) != "":
		return "The host's jump is refused."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.moon_play.record.who == HOST and copy.moon_play.jumps.size() == 2):
		return "The guest misses the host's record."
	# From home it is nobody's jump.
	farm.player_places[who] = ["farm", 0]
	if _send(guest, &"land_long_jump", [day, cm + 90, false]) == "":
		return "One can jump from the farm."
	var late := _join()
	if late == null or late.commands.state.moon_play != farm.moon_play:
		return "Whoever joins late does not see the flags."
	return ""


func test_two_on_one_seesaw() -> String:
	return _play(_seesaw)


func _seesaw(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var at := MoonPlay.spot("seesaw", "at")
	var by := Vector3(at.x, 0.0, at.y)
	_put(farm, copy, who, Shuttle.OWN)
	_stand(farm, HOST, Shuttle.OWN, by)
	if _send(guest, &"sit_seesaw", [0]) == "":
		return "A guest sits down from far away."
	_stand(farm, who, Shuttle.OWN, by)
	if _send(guest, &"sit_seesaw", [0]) != "" or not _both(func() -> bool: return copy.seesaw.get("riders") == [who, ""]):
		return "The guest cannot sit down: %s." % copy.seesaw
	if _host_end.commands.execute(HOST, &"sit_seesaw", [0]) == "" or _host_end.commands.execute(HOST, &"sit_seesaw", [1]) != "":
		return "The host cannot sit down on the other end."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.seesaw.riders == [who, HOST] and copy.seesaw.flyer == 1):
		return "The guest does not see the host: %s." % copy.seesaw
	for i: int in 5:
		farm.seesaw.at -= 10000
		var n: int = farm.seesaw.n
		if farm.seesaw.flyer == 1:
			if _send(guest, &"push_seesaw", [n, true]) == "" or _host_end.commands.execute(HOST, &"push_seesaw", [n, true]) != "":
				return "Whose push is it?"
			_now += 1000000
			_host_sync.tick(_now)
		elif _send(guest, &"push_seesaw", [n, true]) != "":
			return "The guest cannot push."
		if not _both(func() -> bool: return copy.seesaw.n == farm.seesaw.n) or copy.seesaw.level != i + 1:
			return "Hop %d: %s." % [i, copy.seesaw]
	if not _both(func() -> bool: return copy.moon_play.get("bell", []).size() == 2) or copy.skill_xp("stamina", who) != copy.skill_xp("stamina", HOST):
		return "The bells ring for both: %s." % copy.moon_play
	var late := _join()
	if late == null or late.commands.state.seesaw != farm.seesaw:
		return "Whoever joins late does not see them on it."
	if _send(guest, &"leave_seesaw") != "" or not _both(func() -> bool: return copy.seesaw.riders == ["", HOST]):
		return "The guest cannot get off."
	_stand(farm, who, Shuttle.OWN, by)
	if _send(guest, &"sit_seesaw", [0]) != "":
		return "The guest cannot sit down again."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players):
		return "The guest does not leave."
	_host_end.commands.walkers.tick(_now) if _host_end.commands.walkers.has_method(&"tick") else MoonPlay.tidy(farm)
	return "" if farm.seesaw.get("riders") == ["", HOST] else "A guest who left still sits there: %s." % farm.seesaw
