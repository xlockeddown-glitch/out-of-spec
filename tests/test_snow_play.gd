extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const P := SnowPlay.CENTER
const STYLE := "Tall/Bucket/Smile/Twigs"

func _make(farm: GameStateScript, who: String, slot: int, hits: int = 0) -> Dictionary:
	var turn := farm.snow_start(slot, GameClock.get_day_index(), "" if slot == -1 else STYLE, 0, who)
	if not turn.ok:
		return turn
	farm._snow_turns[who].from = 0
	return farm.snow_finish(turn.ticket, hits, who)

func test_limits_and_reload() -> String:
	return _play(_limits)

func _limits(farm: GameStateScript, guest: Node) -> String:
	var day := GameClock.get_day_index()
	var walkers: Node = farm.walkers_node
	_walk(ME, Vector2.ZERO)
	if farm.snow_start(0, day, STYLE, 0).ok or farm.snow_start(-1, day, "", 0).ok:
		return "Accepted a distant walker."
	_walk(ME, P)
	walkers.riding[ME] = GameState.ROVER
	if farm.snow_start(-1, day, "", 0).ok:
		return "Still riding."
	walkers.riding.clear()
	if guest.commands.problem(&"snow_start", ["0", day, STYLE, 0]) == "" or farm.snow_start(0, day, "boots", 0).ok:
		return "Bad request."
	farm.dug[Terrain.cell_at(P)] = 1
	if farm.snow_start(-1, day, "", 0).ok:
		return "Dug cell."
	farm.dug.clear()
	var xp := farm.skill_xp("stamina", ME)
	for i: int in 3:
		_walk(ME, P + Vector2((i - 1) * 2, 0))
		if not _make(farm, ME, -1).ok or farm.snow_start(-1, day, "", 0).ok:
			return "Overlapping marks."
	_walk(ME, P + Vector2.DOWN * 2)
	if farm.snow_start(-1, day, "", 0).ok:
		return "Fourth angel."
	for slot: int in 3:
		_walk(ME, SnowPlay.STANDS[slot])
		if not _make(farm, ME, slot).ok:
			return "Stand refused."
	if farm.snow_start(2, day, STYLE, 0).ok or farm.skill_xp("stamina", ME) != xp + 3:
		return "Double pay or occupied stand."
	var saved := farm.farm_to_dict()
	if farm.farm_from_dict(saved) != "" or farm.snow_play != saved.snow_play:
		return "Reload."
	_walk(ME, SnowPlay.STANDS[0])
	if not farm.snow_remove(0, day, 1).ok or not _make(farm, ME, 0, 3).ok or farm.snow_remove(0, day, 1).ok or farm.skill_xp("stamina", ME) != xp + 3:
		return "Stale removal or paid again."
	for bad: Variant in [null, 3, {"day": day + 1}, {"built": -1}, {"found": ["Boot"]}, {"angels": [false]}, {"friends": ["hat"]}]:
		saved.snow_play = {ME: farm.snow_play[ME].merged(bad, true) if bad is Dictionary else bad}
		if farm.farm_from_dict(saved) == "":
			return "Accepted broken snow."
	for value: Variant in [P + Vector2(8, 0), Vector2.INF, "bad", Vector2(NAN, 0)]:
		saved.snow_play = farm.snow_play.duplicate(true)
		saved.snow_play[ME].angels[0].at = value
		if farm.farm_from_dict(saved) == "":
			return "Invalid position."
	saved.erase("snow_play")
	return "" if farm.farm_from_dict(saved) == "" and farm.snow_play.is_empty() else "Old farm."

func test_shared_marks_and_late_answers() -> String:
	return _play(_share)

func _sync_snow(farm: GameStateScript, copy: GameStateScript) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.snow_play == farm.snow_play)

func _share(farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var who := copy.local_player_id
	var day := GameClock.get_day_index()
	var xp := farm.skill_xp("stamina", who)
	_walk(ME, P)
	_walk(who, P + Vector2.RIGHT * 1.96)
	var told: Array = []
	guest.late_answer.connect(func(action: StringName, args: Array, answer: Variant) -> void: told.append([action, args, answer]))
	for slot: int in [-1, 0]:
		if slot == 0:
			_walk(who, SnowPlay.STANDS[0])
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		var turn: Dictionary = _ask(guest, &"snow_start", [slot, day, "" if slot == -1 else STYLE, 0])
		if not turn.ok or (slot == -1 and not _make(farm, ME, -1).ok):
			return "No shared start."
		farm._snow_turns[who].from = 0
		guest.answer_timeout_ms = -1
		told.clear()
		var lost := _request(guest, &"snow_finish", [turn.ticket, 0])
		if not _both(func() -> bool: return not told.is_empty()) or lost[0].reason != FarmCommands.MAYBE_DONE_TEXT or told[0] != [&"snow_finish", [turn.ticket, 0], {"ok": true}]:
			return "No late finish."
		guest.answer_timeout_ms = 3000
		_walk(who, P + Vector2.DOWN * 2)
		if _ask(guest, &"snow_finish", [turn.ticket, 0]).ok:
			return "Repeated ticket."
	if not _sync_snow(farm, copy) or "Hands" not in copy.snow_play[ME].found or "Hands" not in copy.snow_play[who].found:
		return "Missing heart."
	if farm.skill_xp("stamina", who) != xp + 3 or farm.snow_play[who].angels.size() != 1:
		return "Repeat paid twice."
	guest.leave()
	if not _both(func() -> bool: return not farm.walkers_node.is_out(who)):
		return "Still present."
	var again := _session()
	again.profile._key = guest.profile._key
	var sync := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm()) or again.commands.state.local_player_id != who:
		return "Could not rejoin."
	copy = again.commands.state
	_walk(who, P + Vector2.DOWN * 2)
	if not _make(farm, who, -1).ok or farm.skill_xp("stamina", who) != xp + 3:
		return "Rejoin paid twice."
	for offset: int in [1, 4, 5]:
		GameClock.elapsed_days = day - 1 + offset
		farm._on_day_started(day + offset)
		if not _sync_snow(farm, copy) or not copy.snow_play[who].angels.is_empty() or copy.snow_play[who].friends.size() != int(offset < 5):
			return "Wrong thaw on day %d." % offset
	return ""
