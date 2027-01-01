extends "res://tests/coop_farm.gd"
## Slices 1185 and 1186: the station projects with a friend over a real connection.

const BRIDGE: String = StationProjects.FOOTBRIDGE
const KETTLE: String = StationProjects.KETTLE_ROOM
const BELT: String = "asteroid_belt"


func _same_projects(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.station_projects == farm.station_projects and copy.project_hold == farm.project_hold)


func _ready_stage(farm: GameStateScript, stage: int, id: String = BRIDGE) -> void:
	farm.station_projects = StationProjects.fresh()
	farm.station_projects.open = id
	farm.station_projects.stage = stage
	for need: Dictionary in StationProjects.needs(id, stage):
		farm.station_projects.brought[need.item] = int(need.n)
	farm.gem_pouch_changed.emit()


func test_both_bring_and_both_see_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var pal: String = guest.commands.state.local_player_id
		var me: String = farm.local_player_id
		if _ask(guest, &"start_station_project", [BRIDGE]) != StationProjects.word("far_board"):
			return "From far away nothing starts."
		_walk(pal, StationProjects.board_at())
		_walk(me, StationProjects.board_at())
		farm.stone = 6
		if _ask(guest, &"start_station_project", [BRIDGE]) != "" or not _same_projects(guest):
			return "The friend starts it and sees it."
		if _ask(guest, &"bring_station_project", [BRIDGE, 0, "stone", 0]) != "" or farm.stone != 0:
			return "The friend brings the farm's stone."
		farm.stone = 50
		if _host_end.commands.execute(me, &"bring_station_project", [BRIDGE, 0, "stone", 0]) != StationProjects.word("changed") or farm.stone != 50:
			return "My page was old: nothing may go."
		if _host_end.commands.execute(me, &"bring_station_project", [BRIDGE, 0, "stone", 6]) != "" or not _same_projects(guest):
			return "I bring the rest."
		var full: int = StationProjects.needs(BRIDGE, 0)[0].n
		var copy: GameStateScript = guest.commands.state
		return "" if StationProjects.brought(copy, "stone") == full and farm.stone == 50 - full + 6 else "Got %s." % copy.station_projects)


func test_a_friend_takes_the_other_end() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var pal: String = guest.commands.state.local_player_id
		var me: String = farm.local_player_id
		var copy: GameStateScript = guest.commands.state
		_ready_stage(farm, 0)
		_walk(pal, StationProjects.site_at(BRIDGE))
		_walk(me, StationProjects.site_at(BRIDGE))
		var told: Array[int] = [0]
		copy.project_hold_changed.connect(func() -> void: told[0] += 1)
		if _ask(guest, &"hold_station_project", [BRIDGE, 0]) != "" or not _same_projects(guest) or not StationProjects.holds(copy, pal, BRIDGE):
			return "The friend holds it and sees so: %s." % copy.project_hold
		if told[0] == 0:
			return "The friend's screen is told to draw it."
		if _host_end.commands.execute(me, &"hold_station_project", [BRIDGE, 0]) != "" or not _same_projects(guest):
			return "I take the other end."
		if StationProjects.built(copy, BRIDGE) != 1 or not copy.project_hold.is_empty():
			return "Both see stage one: %s." % copy.station_projects
		if _ask(guest, &"hold_station_project", [BRIDGE, 0]) != StationProjects.word("late") or StationProjects.built(farm, BRIDGE) != 1:
			return "A late press is harmless."
		return "")


func test_a_friend_who_leaves_in_the_middle_blocks_nothing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var pal: String = guest.commands.state.local_player_id
		var me: String = farm.local_player_id
		_ready_stage(farm, 1)
		_walk(pal, StationProjects.site_at(BRIDGE))
		_walk(me, StationProjects.site_at(BRIDGE))
		if _ask(guest, &"hold_station_project", [BRIDGE, 1]) != "":
			return "Precondition: the friend holds one end."
		guest.leave()
		if not _both(func() -> bool: return pal not in _host_end.players):
			return "Precondition: the friend is gone."
		_host_end.commands.walkers.tick(Time.get_ticks_msec())
		if not farm.project_hold.is_empty() or StationProjects.built(farm, BRIDGE) != 1:
			return "Nobody holds it now: %s." % farm.project_hold
		if _host_end.commands.execute(me, &"hold_station_project", [BRIDGE, 1]) != "":
			return "I can start over."
		farm.project_hold.at -= 60000
		_host_end.commands.walkers.tick(Time.get_ticks_msec())
		return "" if StationProjects.built(farm, BRIDGE) == 2 else "And finish it alone.")


## Both stand at the kettle room in the belt hub.
func _both_at_kettle(farm: GameStateScript, pal: String) -> void:
	var at: Vector2 = StationProjects.site_at(KETTLE)
	for who: String in [farm.local_player_id, pal]:
		farm.player_places[who] = [BELT, 0]
		farm.shuttle_trips[who] = {"moon": BELT, "ends_at": GameClock.elapsed_days + 2.0, "expedition": true}
	var walkers: Node = _host_end.commands.walkers
	walkers.moon_moved(BELT, Vector3(at.x, 0.0, at.y), 0.0, 0.0)
	walkers._moon_walked(pal, [at.x + 0.5, 0.0, at.y, 0.0, 0.0, walkers.moon_tag(BELT)], Time.get_ticks_msec())


func test_a_friend_holds_the_damper_and_keeps_the_fire() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var pal: String = guest.commands.state.local_player_id
		var me: String = farm.local_player_id
		var copy: GameStateScript = guest.commands.state
		_ready_stage(farm, 2, KETTLE)
		_both_at_kettle(farm, pal)
		var told: Variant = _host_end.commands.execute(me, &"hold_station_project", [KETTLE, 2])
		if told != "" or not _same_projects(guest) or not copy.project_hold.has("work"):
			return "The friend sees the fire (%s): %s, %s, %s." % [told, copy.project_hold, farm.project_hold, _stopped]
		told = _ask(guest, &"hold_station_project", [KETTLE, 2])
		if told != "" or not _same_projects(guest) or copy.project_hold.mate != pal:
			return "The friend takes the damper (%s): %s." % [told, copy.project_hold]
		_host_end.commands.walkers.moon_left()
		_host_end.commands.walkers.tick(farm.project_hold.at + 50)
		if farm.project_hold.get("by", "") != pal or not _same_projects(guest):
			return "I walk off, and the friend has the bellows: %s." % farm.project_hold
		guest.leave()
		if not _both(func() -> bool: return pal not in _host_end.players):
			return "Precondition: the friend is gone."
		_host_end.commands.walkers.tick(Time.get_ticks_msec())
		return "" if farm.project_hold.is_empty() and StationProjects.built(farm, KETTLE) == 2 else "Nobody is left at the fire: %s." % farm.project_hold)


func test_a_friend_who_joins_late_gets_it_all() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_ready_stage(farm, 2)
		_walk(farm.local_player_id, StationProjects.site_at(BRIDGE))
		_host_end.commands.execute(farm.local_player_id, &"hold_station_project", [BRIDGE, 2])
		var late: Node = _join()
		if late == null:
			return "The third player couldn't join."
		var copy: GameStateScript = late.commands.state
		if copy.station_projects != farm.station_projects or copy.project_hold != farm.project_hold:
			return "Got %s and %s." % [copy.station_projects, copy.project_hold]
		return "" if _same_projects(guest) else "The first friend missed it.")


func test_each_of_us_has_our_own_visit() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var pal: String = guest.commands.state.local_player_id
		var me: String = farm.local_player_id
		var day: int = GameClock.get_day_index()
		farm.station_projects = StationProjects.fresh()
		farm.station_projects.done[BRIDGE] = 2
		farm.gem_pouch_changed.emit()
		for who: String in [me, pal]:
			_walk(who, StationProjects.site_at(BRIDGE, true))
		if _ask(guest, &"visit_station_project", [BRIDGE, day]) != "" or _ask(guest, &"visit_station_project", [BRIDGE, day]) == "":
			return "The friend has one visit."
		if _host_end.commands.execute(me, &"visit_station_project", [BRIDGE, day]) != "" or not _same_projects(guest):
			return "And so have I."
		return "" if StationProjects.today(guest.commands.state, BRIDGE) == [pal, me] else "Got %s." % guest.commands.state.station_projects)
