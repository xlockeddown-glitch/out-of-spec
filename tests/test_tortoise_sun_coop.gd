extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Mode := MinigameSettings.Mode
const Eggs := preload("res://tests/test_egg_runs.gd")

func _new_session() -> Node:
	return Eggs.Lossy.new()

func test_tickets() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_tickets)

func _tickets(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := TortoiseSpots.place(farm, 0, 3)
	if not at.is_finite() or farm.tortoise_start(0, 3, 0).ok:
		return "Missing stand or played without a walker."
	w.stand(ME, ForageView._ground(at))
	for edit: String in ["dig", "shed", "next door", "west", "north", "walk", "cancel", "yesterday"]:
		var turn := farm.tortoise_start(0, 3, Mode.OFF)
		if not turn.ok or not w.hands_busy(ME) or farm.tortoise_finish(turn.ticket, 4096).ok:
			return "No turn or Off took a puzzle."
		match edit:
			"dig":
				farm.dug[Terrain.cell_at(at)] = 1
				farm.terrain_changed.emit()
			"shed": farm.structures[Terrain.cell_at(at)] = {"kind": "shed", "rot": 0}
			"next door": farm.structures[Terrain.cell_at(at) + Vector2i.RIGHT] = {"kind": "shed", "rot": 0}
			"west": farm.structures[Terrain.cell_at(at) + Vector2i.LEFT * 2] = {"kind": "shed", "rot": 0}
			"north": farm.structures[Terrain.cell_at(at) + Vector2i.UP * 2] = {"kind": "shed", "rot": 0}
			"walk": w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 6))
			"cancel": farm.tortoise_cancel(turn.ticket)
			"yesterday": GameClock.elapsed_days += 1
		var reply := farm.tortoise_finish(turn.ticket, 0)
		if reply.ok or reply.reason == "" or w.hands_busy(ME) or farm.skill_xp("husbandry", ME):
			return "Paid or stuck after " + edit
		if edit in ["dig", "shed", "next door", "west", "north"]:
			var spare := TortoiseSpots.place(farm, 0, 3)
			if reply.reason != TortoiseSun.MOVED or not spare.is_finite() or spare == at:
				return "Lost spare or missing reason."
		farm.dug.clear()
		farm.structures.clear()
		w.stand(ME, ForageView._ground(at))
	var here := TortoiseSpots.place(farm, 0, 4)
	w.stand(ME, ForageView._ground(here))
	var old := farm.tortoise_start(0, 4, Mode.OFF, ME, -17)
	farm.tortoise_cancel(-17)
	var next := farm.tortoise_start(0, 4, Mode.OFF)
	if not next.ok or farm.tortoise_finish(old.ticket, 0).ok or farm.skill_xp("husbandry", ME):
		return "Old ticket paid."
	var result := farm.tortoise_finish(next.ticket, 0)
	if not result.ok or result != farm.tortoise_finish(next.ticket, 0) or farm.tortoise_start(0, 4, 0).ok:
		return "Lost or repeated visit."
	GameClock.elapsed_days += 1
	w.stand(ME, ForageView._ground(TortoiseSpots.place(farm, 0, 5)))
	return "" if farm.tortoise_start(0, 5, 0).ok else "No fresh visit."

func test_friends() -> String:
	return _play(_friends)

func _friends(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := TortoiseSpots.place(farm, 0, 7)
	for player: String in [who, ME]:
		_walk(player, at)
	var host := farm.tortoise_start(0, 7, Mode.OFF)
	var started := Time.get_ticks_msec()
	var turn: Dictionary = _ask(guest, &"tortoise_start", [0, 7, Mode.SHARP, -7])
	if not host.ok or not turn.ok or ME in farm.walkers_node.gathering:
		return "Could not share the lid or Off knelt."
	var row := TortoiseSun.deal(384, 7, 0, turn.level)
	var picks := 1
	for target: int in row.targets:
		picks = (picks << 4) | target
	var args := [turn.ticket, picks]
	if farm._tortoise_turns[who].from < started + 6000 or _ask(guest, &"tortoise_finish", args).ok:
		return "Warmed too soon."
	var watcher := _session()
	var sync := _watch(watcher)
	var w: Node = watcher.commands.walkers
	watcher.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm() and who in w.gathering):
		return "Late joiner missed the lid."
	w.out.erase(who)
	w.tick(Time.get_ticks_msec())
	if ME in w.gathering or who not in w.gathering or w.gathering[who].find.at != at or w.gathering[who].phase != "aim":
		return "Lost the pose before the first walk or shared Off."
	farm._tortoise_turns[who].from = 0
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	var miss := (picks & ~15) | ((int(row.targets[2]) + 6) % 13)
	if _ask(guest, &"tortoise_finish", [turn.ticket, miss]).ok or farm.skill_xp("husbandry", who):
		return "A wrong notch paid."
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _ask(guest, &"tortoise_finish", args).ok or who in farm._tortoise_turns:
		return "Lost reply did not finish."
	var xp: int = farm.skill_xp("husbandry", who)
	guest.answer_timeout_ms = 3000
	if not _ask(guest, &"tortoise_finish", args).ok or farm.skill_xp("husbandry", who) != xp or xp <= 0:
		return "Lost or doubled the reward."
	if not farm.tortoise_finish(host.ticket, 0).ok or farm.skill_xp("husbandry", ME) != xp or ME in farm.walkers_node.gathering:
		return "Off did not pay independently."
	if farm.tortoise_start(0, 7, 0, who).ok or farm.tortoise_days.done != {ME: [0], who: [0]}:
		return "Guest could play twice."
	_host_sync.send_farm()
	if not _both(func() -> bool: return watcher.commands.state.tortoise_days == farm.tortoise_days and w.gathering.get(who, {}).get("phase") == "cheer"):
		return "Friend missed the wake-up."
	var loaded: GameStateScript = GameStateScript.new()
	loaded.build_registry()
	var saved := loaded.farm_from_dict(farm.farm_to_dict()) == "" and loaded.tortoise_days == farm.tortoise_days
	loaded.free()
	return "" if saved else "Reload lost a player's turn."

# The aim pose lasts a day, so a friend's screen has to be told when it ends.
func test_kneel_clears() -> String:
	return _play(_kneel_clears)

func _kneel_clears(farm: GameStateScript, guest: Node) -> String:
	var at := TortoiseSpots.place(farm, 0, 7)
	var w: Node = guest.commands.walkers
	for how: String in ["cancel", "walk"]:
		_walk(ME, at)
		var turn := farm.tortoise_start(0, 7, Mode.STANDARD)
		if not turn.ok or not _both(func() -> bool:
				w.tick(Time.get_ticks_msec())
				return w.gathering.get(ME, {}).get("phase") == "aim"):
			return "The guest saw no kneel before the %s." % how
		if how == "cancel":
			farm.tortoise_cancel(turn.ticket)
		else:
			_walk(ME, at + Vector2.RIGHT * 6)
			farm.walkers_node.tick(Time.get_ticks_msec())
		if not _both(func() -> bool:
				w.tick(Time.get_ticks_msec())
				return ME not in w.gathering):
			return "The kneel stuck after the %s." % how
	return ""
