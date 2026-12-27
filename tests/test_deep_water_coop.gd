extends "res://tests/coop_farm.gd"
## The host checks each player's own position, level and line.

const POOL: String = "seep_pool"
const FISH: String = "seep_minnow"


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	return super._ask(end, action, args)


func _stand_by_pool(who: String, area_id: String, distance: float = 0.0) -> void:
	_host_end.commands.state.fishing_poles[who] = {"kind": "spare"}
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


func test_guest_cast_just_past_reach_has_slack_but_not_beyond() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.add_skill_xp(who, Fishing.SKILL, farm.xp_for_level(38))
		var slack: float = _host_end.commands.walkers.AREA_SLACK_M
		for edge: Array in [[WalkArea.REACH_M + slack * 0.5, true], [WalkArea.REACH_M + slack + 0.5, false]]:
			farm._fish_bites.erase(who)
			farm._fish_last_bite.erase(who)
			_stand_by_pool(who, "valles_crawl", edge[0])
			var got: Variant = _ask(guest, &"fish_bite", [POOL])
			if not got is Dictionary or got.get("ok", false) != edge[1] or farm._fish_bites.has(who) != edge[1]:
				return "A cast %.1f m from the pool should %s: %s" % [edge[0], "work" if edge[1] else "be refused", got]
		return ""
	)


func test_guest_casts_at_the_well_and_the_vent_pool() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.add_skill_xp(who, Fishing.SKILL, farm.xp_for_level(38))
		for pair: Array in [["polar_crawl", "drill_well"], ["olympus_crawl", "vent_pool"]]:
			farm._fish_bites.erase(who)
			farm._fish_last_bite.erase(who)
			_stand_by_pool(who, pair[0], 1.0)
			var bite: Variant = _ask(guest, &"fish_bite", [pair[1]])
			if not bite is Dictionary or not bite.get("ok", false) or not farm._fish_bites.has(who):
				return "No bite at %s: %s" % [pair[1], bite]
			farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC
			var got: Variant = _ask(guest, &"fish_reel", [750])
			if not got is Dictionary or not got.get("ok", false) or got.get("spot") != pair[1] or farm._fish_bites.has(who):
				return "No catch at %s: %s" % [pair[1], got]
		return ""
	)


func test_a_guest_only_hears_deep_seen_from_the_host() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var host: String = farm.local_player_id
		var area: WalkArea = WalkArea.get_area("valles_crawl")
		var at: Vector3 = area.cell_to_world(Fishing.AREA_SPOT_CELLS["valles_crawl"][1])
		var pose: Array = [at.x, at.y, at.z, 0.0, 0.0]
		# On the guest's own screen, nothing is written: neither for itself nor for the host's walker.
		FarmCommands.guest = true
		guest.commands.walkers.enter_area(who, "valles_crawl", pose)
		guest.commands.walkers._on_told({ host: pose + ["valles_crawl"] })
		FarmCommands.guest = false
		if not copy.fish_paid.is_empty():
			return "The guest wrote its own visit: %s" % [copy.fish_paid]
		# The host takes the walk as it comes in, then sends the record.
		var walkers: Node = _host_end.commands.walkers
		_stand_by_pool(who, "valles_crawl", 12.0)
		var now: int = Time.get_ticks_msec()
		walkers.area_walked(who, [at.x + 12.0, at.y, at.z, 0.0, 0.0, "valles_crawl"], now)
		if farm.fish_paid.get(who, {}).has("deep_seen"):
			return "Far from the pool counted as a visit."
		walkers.area_walked(who, pose + ["valles_crawl"], now + 10000)
		if not farm.fish_paid.get(who, {}).has("deep_seen"):
			return "The host did not record the visit."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.fish_paid == farm.fish_paid) or not Fishing.knows_deep_water(copy, who):
			return "The guest never heard of its visit: %s" % [copy.fish_paid]
		return ""
	)


func test_gallery_host_refuses_without_changing_the_farm() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var limit: float = WalkArea.REACH_M + _host_end.commands.walkers.AREA_SLACK_M
		_stand_by_pool(farm.local_player_id, LowerGallery.ID)
		for attempt: Array in [[LowerGallery.ID, 0.0, 7], ["valles_crawl", 0.0, 8], [LowerGallery.ID, limit + 0.01, 8]]:
			farm.player_skill_xp[who] = {Fishing.SKILL: farm.xp_for_level(attempt[2])}
			_stand_by_pool(who, attempt[0], attempt[1])
			var before: Dictionary = farm.farm_to_dict().duplicate(true)
			var clock: float = GameClock.elapsed_days
			var answer: Variant = _ask(guest, &"fish_bite", ["gallery_pool"])
			if not answer is Dictionary or answer.get("ok", true):
				return "Host accepted a bad gallery cast %s." % [attempt]
			if attempt[2] == 7 and answer.get("reason") != Fishing.gate_reason("gallery_pool", 7):
				return "The level gate did not answer."
			if attempt[2] == 8 and answer.get("reason") != "You are not at that water.":
				return "Wrong reason for a cast from the wrong place %s: %s" % [attempt, answer.get("reason")]
			if farm.farm_to_dict() != before or GameClock.elapsed_days != clock or not farm._fish_bites.is_empty() or not farm._fish_last_bite.is_empty():
				return "A refusal changed the farm, line or clock at %s." % [attempt]
		return ""
	)


func test_gallery_two_lines_and_late_guest_at_level_eight() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var host: String = farm.local_player_id
		var level: int = farm.xp_for_level(8)
		var edge: float = WalkArea.REACH_M + _host_end.commands.walkers.AREA_SLACK_M
		_stand_by_pool(host, LowerGallery.ID)
		farm.add_skill_xp(host, Fishing.SKILL, level)
		if not _host_end.commands.execute(host, &"fish_bite", ["gallery_pool"]).ok:
			return "No host bite in the gallery."
		for joining: bool in [false, true]:
			var end: Node = _join() if joining else guest
			if end == null:
				return "The late guest could not join."
			var copy: GameStateScript = end.commands.state
			if joining and (copy.fish_log != farm.fish_log or copy.fish_paid != farm.fish_paid):
				return "The late guest missed the first catch or visit."
			var who: String = copy.local_player_id
			farm.add_skill_xp(who, Fishing.SKILL, level)
			_stand_by_pool(who, LowerGallery.ID, edge - 0.01)
			var bite: Variant = _ask(end, &"fish_bite", ["gallery_pool"])
			if not bite is Dictionary or not bite.get("ok", false) or not farm._fish_bites.has_all([host, who]):
				return "Missing one of two lines at the gallery pool."
			farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC
			var got: Variant = _ask(end, &"fish_reel", [750])
			if not got is Dictionary or got.get("spot") != "gallery_pool" or got.get("species") != "hush_minnow":
				return "Wrong gallery catch for " + who
			Fishing.apply_reply(copy, who, got)
			if copy.fish_log != farm.fish_log or copy.fish_bags != farm.fish_bags or farm.action_xp("fish_gallery_pool", who) != 16:
				return "Wrong gallery log, bag or XP for " + who
		farm._fish_bites[host].t -= Fishing.MIN_REEL_MSEC
		var landed: Variant = _host_end.commands.execute(host, &"fish_reel", [750])
		if not landed is Dictionary or landed.get("species") != "hush_minnow" or farm.fish_log.size() != 3:
			return "The host lost a fish while the guests cast."
		return ""
	)


func test_gallery_walking_off_between_bite_and_reel_changes_nothing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var limit: float = WalkArea.REACH_M + _host_end.commands.walkers.AREA_SLACK_M
		farm.player_skill_xp[who] = {Fishing.SKILL: farm.xp_for_level(8)}
		_stand_by_pool(who, LowerGallery.ID)
		var bite: Variant = _ask(guest, &"fish_bite", ["gallery_pool"])
		if not bite is Dictionary or not bite.get("ok", false) or not farm._fish_bites.has(who):
			return "No gallery bite to walk away from: %s" % [bite]
		_stand_by_pool(who, LowerGallery.ID, limit + 0.01)
		farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC
		var before: Dictionary = farm.farm_to_dict().duplicate(true)
		var got: Variant = _ask(guest, &"fish_reel", [750])
		if not got is Dictionary or got.get("ok", true) or got.get("reason") != "It got away.":
			return "The reel from too far away was not refused: %s" % [got]
		if farm.farm_to_dict() != before or farm._fish_bites.has(who):
			return "A refused reel changed the farm or kept the line."
		return ""
	)


func test_gallery_visit_is_marked_only_near_the_pool() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var walkers: Node = _host_end.commands.walkers
		var at: Vector3 = WalkArea.get_area(LowerGallery.ID).cell_to_world(Fishing.AREA_SPOT_CELLS[LowerGallery.ID][1])
		_stand_by_pool(who, LowerGallery.ID, 12.0)
		var now: int = Time.get_ticks_msec()
		walkers.area_walked(who, [at.x + 12.0, at.y, at.z, 0.0, 0.0, LowerGallery.ID], now)
		if farm.fish_paid.get(who, {}).has("deep_seen"):
			return "Far from the gallery pool counted as a visit."
		walkers.area_walked(who, [at.x, at.y, at.z, 0.0, 0.0, LowerGallery.ID], now + 10000)
		if not farm.fish_paid.get(who, {}).has("deep_seen"):
			return "The host did not record the gallery visit."
		return ""
	)
