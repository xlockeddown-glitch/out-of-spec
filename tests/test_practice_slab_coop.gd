extends "res://tests/coop_farm.gd"

func test_two_climbers_late_join_and_disconnect() -> String:
	return _play(_climb)

func _climb(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var day: int = GameClock.get_day_index()
	var host: String = farm.local_player_id
	for player: String in [host, who]:
		farm.shuttle_trips[player] = {"moon": Shuttle.PHOBOS, "ends_at": GameClock.elapsed_days + 0.2}
		farm.player_places[player] = [Shuttle.PHOBOS, 0]
	var at := PracticeSlab.SITE + Vector3.BACK * 2
	var walkers: Node = farm.walkers_node
	walkers.moon_moved(Shuttle.PHOBOS, at, 0, 0)
	var path := PracticeSlab.route(copy.world_seed, day, 0).shortest
	var args: Array = [day, 0, PracticeSlab.pack(path)]
	if _ask(guest, &"climb_slab", args) == "" or farm.slab_total:
		return "Guest used host's position."
	walkers._moon_walked(who, [at.x, at.y, at.z, 0.0, 0.0, walkers.moon_tag(Shuttle.PHOBOS)], _now)
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var pending := _request(guest, &"climb_slab", args)
	if not pending.is_empty() or _host_end.commands.execute(host, &"climb_slab", args) != "":
		return "Host lost the race."
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "":
		return "Guest refused %s" % [pending]
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.slab_total == 2):
		return "No live update."
	# The same climb sent again, as a double press or a retry would, pays nothing more.
	if _ask(guest, &"climb_slab", args) != PracticeSlab.ALREADY or farm.slab_total != 2 or farm.skill_xp("climbing", who) != 3:
		return "A second claim was not refused."
	var late := _join()
	if late == null:
		return "No late join."
	for f: GameStateScript in [farm, copy, late.commands.state]:
		if PracticeSlab.flags(f.slab_total) != 1 or f.skill_xp("climbing", who) != 3 or f.skill_xp("climbing", host) != 3:
			return "Wrong flags or personal XP."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or farm.slab_total != 2:
		return "Guest left and took a climb."
	return ""
