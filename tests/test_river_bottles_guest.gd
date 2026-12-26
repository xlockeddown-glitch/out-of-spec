extends "res://tests/coop_farm.gd"

const Rules: GDScript = preload("res://scripts/world/river_bottles.gd")


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_two_readers_replay_and_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 11.0 + 10.0 / 60.0)
		var other: Node = _join()
		if other == null:
			return "Second reader could not join."
		var who: String = guest.commands.state.local_player_id
		var rival: String = other.commands.state.local_player_id
		_days[guest] = GameClock.elapsed_at_hour(7, 11.0)
		var seen: Vector2 = Rules.position_at(7, 0, _days[guest])
		var now: Vector2 = Rules.position_at(7, 0, GameClock.elapsed_days)
		var outward: Vector2 = Vector2(0.65, 0.76).normalized()
		# Stand a little upstream so only the guest's extra reach covers the drift.
		var drift: Vector2 = seen.direction_to(now)
		var foot: Vector2 = seen + Vector2(drift.y, -drift.x) * 2.2 - drift
		if WestRiver.shore_m(foot) < 0 or foot.distance_to(seen) > 2.5 or foot.distance_to(now) <= 2.5 or foot.distance_to(now) > 4.0:
			return "Bad slow reader position %s for %s drifting to %s." % [foot, seen, now]
		_walk(who, foot)
		var bank: Vector2 = now + outward * 2.3
		if WestRiver.shore_m(bank) < 0:
			return "Second reader is in the water."
		_walk(rival, bank)
		var args: Array = [7, 0, Rules.answer(7, 0, farm.world_seed)]
		var first: Variant = _ask(guest, &"read_bottle", args)
		if first != "":
			return "Ten minutes of drift cost the guest a bottle: %s." % first
		var replay: Variant = _ask(guest, &"read_bottle", args)
		if replay == "" or replay != Rules.ALREADY:
			return "Unexpected replay answer: %s." % replay
		if _ask(other, &"read_bottle", args) != "" or not _same(guest):
			return "Second guest could not read the same bottle."
		var post: Dictionary = farm.bottle_post
		if post.total != 2 or post.readers.size() != 2:
			return "Wrong count after replay: %s." % post
		for player: String in [who, rival]:
			if post.readers.get(player) != PackedInt32Array([21]) or farm.skill_xp("navigation", player) != 2:
				return "Wrong reading or pay for %s." % player
		var late: Node = _join()
		if late == null:
			return "Late join failed."
		for end: Node in [guest, other, late]:
			var copy: GameStateScript = end.commands.state
			if not _both(func() -> bool: return copy.bottle_post == post):
				return "Guest lost a reading."
			if copy.skill_xp("navigation", who) != 2 or copy.skill_xp("navigation", rival) != 2:
				return "Guest lost Navigation XP."
		guest.leave()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "First reader did not leave."
		_stopped.clear()
		farm._forget_a_guest(_host_end.players)
		var saved: Dictionary = farm.farm_to_dict()
		if farm.farm_from_dict(saved) != "" or farm.bottle_post.total != 2 or farm.bottle_post.readers.keys() != [rival]:
			return "Forgetting a guest broke the saved post."
		if not _same(other):
			return "Farm failed to sync after forgetting a guest."
		for end: Node in [other, late]:
			if not _both(func() -> bool: return end.commands.state.bottle_post == farm.bottle_post):
				return "A guest kept the forgotten reader."
		return "")


func _gap(foot: Vector2, now: float) -> float:
	var best: float = INF
	for back: int in Rules.GRACE_MIN + 1:
		best = minf(best, foot.distance_to(Rules.position_at(7, 1, now - back / 1440.0)))
	return best


func test_guest_just_beyond_the_slack() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12.0 + 20.0 / 60.0)
		_days[guest] = GameClock.elapsed_days
		var who: String = guest.commands.state.local_player_id
		var reach: float = Rules.REACH + CoopWalkers.AREA_SLACK_M
		var args: Array = [7, 1, Rules.answer(7, 1, farm.world_seed)]
		var now: Vector2 = Rules.position_at(7, 1, GameClock.elapsed_days)
		var out := Vector2.INF
		var near := Vector2.INF
		for step: int in 60:
			for angle: int in 72:
				var foot: Vector2 = now + Vector2.from_angle(angle * PI / 36) * (1.0 + step * 0.08)
				if not Rules.bank(foot) or WestRiver.shore_m(foot) < 0:
					continue
				var gap: float = _gap(foot, GameClock.elapsed_days)
				if not out.is_finite() and gap > reach + 0.1 and gap < reach + 0.4:
					out = foot
				if not near.is_finite() and gap < reach - 0.1 and gap > reach - 0.4:
					near = foot
		if not out.is_finite() or not near.is_finite():
			return "No spots on either side of the slack."
		_walk(who, out)
		var far: Variant = _ask(guest, &"read_bottle", args)
		if far == "" or not farm.bottle_post.is_empty():
			return "A guest beyond the slack read it: %s." % far
		_walk(who, near)
		var close: Variant = _ask(guest, &"read_bottle", args)
		if close != "" or farm.bottle_post.get("total", 0) != 1:
			return "A guest inside the slack was refused: %s." % close
		return "")
