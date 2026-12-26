extends "res://tests/coop_farm.gd"
## The host checks each player's own position, level and line.

const POOL: String = "seep_pool"
const FISH: String = "seep_minnow"


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	return super._ask(end, action, args)


func _stand_by_pool(who: String, area_id: String, distance: float = 0.0) -> void:
	var cell: Vector2i = Fishing.AREA_SPOT_CELLS[area_id][1]
	var at: Vector3 = WalkArea.get_area(area_id).cell_to_world(cell)
	_host_end.commands.walkers.enter_area(who, area_id, [at.x + distance, at.y, at.z, 0.0, 0.0])


func test_guest_must_reach_the_right_pool_and_meet_its_level() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_stand_by_pool(farm.local_player_id, "valles_crawl")
		_stand_by_pool(who, "valles_crawl")
		farm.add_skill_xp(who, Fishing.SKILL, farm.xp_for_level(14))
		var low: Variant = _ask(guest, &"fish_bite", [POOL])
		if not low is Dictionary or low.get("ok", true) or low.get("reason") != Fishing.gate_reason(POOL, 14):
			return "Expected the level gate at the seep, got %s." % [low]
		farm.add_skill_xp(who, Fishing.SKILL, farm.xp_for_level(38))
		for spot: String in ["invented_pool", "drill_well", "vent_pool"]:
			var forged: Variant = _ask(guest, &"fish_bite", [spot])
			if not forged is Dictionary or forged.get("ok", true) or farm._fish_bites.has(who):
				return "The guest could cast at " + spot
		_stand_by_pool(who, "polar_crawl")
		var away: Variant = _ask(guest, &"fish_bite", [POOL])
		if not away is Dictionary or away.get("ok", true) or farm._fish_bites.has(who):
			return "The guest used the host's pool from another area."
		_stand_by_pool(who, "valles_crawl", 12.0)
		var far: Variant = _ask(guest, &"fish_bite", [POOL])
		if not far is Dictionary or far.get("ok", true) or farm._fish_last_bite.has(who):
			return "A distant cast worked or a refused cast started a cooldown."
		for leave: bool in [false, true]:
			_stand_by_pool(who, "valles_crawl")
			farm._fish_last_bite.erase(who)
			if not _ask(guest, &"fish_bite", [POOL]).ok:
				return "No bite before leaving."
			farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC
			if leave:
				_host_end.commands.walkers.leave_area(who)
				_stand_by_pool(who, "valles_crawl")
			else:
				_stand_by_pool(who, "valles_crawl", 6.0)
			if _ask(guest, &"fish_reel", [900]).ok or farm._fish_bites.has(who):
				return "A guest kept a line after walking away."
		return ""
	)


func test_two_lines_at_one_pool_and_a_late_joiner() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var host: String = farm.local_player_id
		var start: int = farm.xp_for_level(15)
		for player: String in [host, who]:
			_stand_by_pool(player, "valles_crawl")
			farm.add_skill_xp(player, Fishing.SKILL, start)
		var bite: Variant = _ask(guest, &"fish_bite", [POOL])
		if not bite is Dictionary or not bite.get("ok", false) or bite.has("species") or bite.has("name"):
			return "Unexpected guest bite %s." % [bite]
		var second: Variant = _host_end.commands.execute(host, &"fish_bite", [POOL])
		if not second is Dictionary or not second.get("ok", false) or not farm._fish_bites.has_all([host, who]):
			return "Both lines should have a bite."
		farm._fish_bites[who]["t"] -= Fishing.MIN_REEL_MSEC
		var got: Variant = _ask(guest, &"fish_reel", [750])
		if not got is Dictionary or not got.get("ok", false) or got.get("species") != FISH or got.get("spot") != POOL:
			return "Wrong guest catch %s." % [got]
		Fishing.apply_reply(copy, who, got)
		if copy.fish_bags != farm.fish_bags or copy.fish_log != farm.fish_log or Fishing.fish_items(copy, who).size() != 1:
			return "The guest's catch did not match the host's records."
		var source: String = Fishing.spot(POOL)["xp_source"]
		if farm.skill_xp(Fishing.SKILL, who) != start + int(got.xp) or farm.action_xp(source, who) != 20:
			return "Missing guest Fishing XP."
		var retry: Variant = _ask(guest, &"fish_bite", [POOL])
		if not retry is Dictionary or not retry.get("retry", false) or farm._fish_bites.has(who):
			return "The guest skipped the cooldown."
		if not farm._fish_bites.has(host) or farm.fish_bags.has(host) or farm.skill_xp(Fishing.SKILL, host) != start:
			return "The guest changed the host's line, bag or XP."
		farm._fish_bites[host]["t"] -= Fishing.MIN_REEL_MSEC
		var landed: Variant = _host_end.commands.execute(host, &"fish_reel", [750])
		if not landed is Dictionary or landed.get("species") != FISH or Fishing.fish_items(farm, host).size() != 1:
			return "The host lost their own fish."
		var late: Node = _join()
		if late == null or late.commands.state.fish_bags != farm.fish_bags or late.commands.state.fish_log != farm.fish_log or late.commands.state.fish_paid != farm.fish_paid:
			return "The late joiner missed the two catches."
		return ""
	)
