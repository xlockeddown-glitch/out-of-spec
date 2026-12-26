extends "res://tests/coop_farm.gd"

const CHART: StringName = &"chart_echo"


func test_chart_together_then_forget_a_guest() -> String:
	return _play(_share)


func _stand(who: String, distance: float) -> void:
	var at: Vector3 = EchoHoles.site() + Vector3(-0.6, 0, 0.8) * distance
	_host_end.commands.walkers.enter_area(who, LavaCrawl.ID, [at.x, at.y, at.z, 0.0, 0.0])


func _send(guest: Node, args: Array) -> Array:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _request(guest, CHART, args)


func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who: String = copy.local_player_id
	var host: String = farm.local_player_id
	var day: int = GameClock.get_day_index()
	var args: Array = [day, 0, EchoHoles.new(copy.world_seed, day, 0).right]
	var edge: float = WalkArea.REACH_M + WalkersScript.AREA_SLACK_M
	for player: String in [host, who]:
		farm.player_places[player] = [LavaHub.ZONE, 0]
	_stand(host, 0.0)
	_stand(who, edge + 0.05)
	var areas: Dictionary = farm.walk_areas.duplicate(true)
	var finds: Dictionary = farm.walk_collectibles.duplicate()
	var far: Array = _send(guest, args)
	if not _both(func() -> bool: return not far.is_empty()) or not far[0] is String or far[0] == "":
		return "The host should refuse a guest beyond reach."
	if farm.echo_total != 0 or not farm.echo_charts.is_empty():
		return "The distant guest left a chart."
	_stand(who, edge - 0.05)
	var updates: Array[int] = [0]
	copy.echo_changed.connect(func() -> void: updates[0] += 1)
	var pending: Array = _send(guest, args)
	if not pending.is_empty() or _host_end.commands.execute(host, CHART, args) != "":
		return "The host could not chart while the guest's request was in flight."
	if not _both(func() -> bool: return not pending.is_empty()) or pending[0] != "":
		return "The guest within reach lost the race. %s" % [pending]
	var retry: Array = _send(guest, args)
	if not _both(func() -> bool: return not retry.is_empty()) or not retry[0] is String or retry[0] == "":
		return "The host should refuse the same chart twice."
	if farm.walk_areas != areas or farm.walk_collectibles != finds:
		return "Charting changed the saved crawl progress."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return copy.echo_total == 2) or updates[0] == 0:
		return "The guest missed the live chart update."
	var late: Node = _join()
	if late == null:
		return "No late join."
	var other: GameStateScript = late.commands.state
	for state: GameStateScript in [farm, copy, other]:
		if state.echo_total != 2 or state.echo_charts != farm.echo_charts:
			return "The two charts did not reach everyone."
		for player: String in [host, who]:
			var row: Dictionary = state.echo_charts.get(player, {})
			if row.get("day") != day or row.get("mask") != 1 or row.get("total") != 1:
				return "Wrong personal chart for %s. %s" % [player, row]
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or who not in farm.echo_charts:
		return "The guest lost a chart on disconnect."
	farm._forget_a_guest([host, other.local_player_id])
	if farm.echo_total != 2 or farm.echo_charts.keys() != [host]:
		return "Forgetting a guest should remove only their personal chart."
	_now += 1000000
	_host_sync.tick(_now)
	if not _both(func() -> bool: return other.echo_charts == farm.echo_charts and other.echo_total == 2):
		return "The late joiner missed the removal."
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var problem: String = farm.farm_from_dict(saved)
	if problem != "":
		return problem
	if farm.echo_total != 2 or farm.echo_charts != other.echo_charts:
		return "The saved farm lost the shared total or restored a forgotten chart."
	return ""
