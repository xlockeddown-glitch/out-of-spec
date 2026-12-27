extends "res://tests/coop_farm.gd"

const ME: String = GameState.HOST_PLAYER_ID
const Ground: GDScript = preload("res://tests/test_forage.gd")
const LEVELS: Array[int] = [5, 20, 40]


func test_calendar_and_mastery() -> String:
	var days: int = 0
	var met: int = 0
	var lucky: int = 0
	var buried: int = 0
	var value: int = 0
	var games: Array[int] = [0, 0, 0]
	var bonus: Array[int] = [0, 0, 0]
	var ids: Array[String] = []
	for kind: String in Forage.KINDS:
		for i: int in Forage.KINDS[kind].spots:
			ids.append("%s_%d" % [kind, i])
	for world_seed: int in [0, 1, 7, 384, 793, 424242]:
		for day: int in range(1, 301):
			days += 1
			var before: int = lucky
			for id: String in ids:
				var kind: String = id.get_slice("_", 0)
				var odd: bool = ForageBar.lucky(world_seed, day, id)
				if odd:
					if kind in ["list", "print"] or ForageBar.choose(world_seed, day, id, 99) != "lucky":
						return "A lucky draw changed with the player."
					lucky += 1
					value += TradeRules.value_of(Forage.good(kind))
				elif ForageBar.choose(world_seed, day, id, 1) == "brush":
					buried += 1
				for i: int in LEVELS.size():
					if ForageBar.choose(world_seed, day, id, LEVELS[i]) != "pick":
						games[i] += 1
						bonus[i] += ceili(Forage.KINDS[kind].xp * 0.1)
			met += int(lucky > before)
			if lucky - before > 2:
				return "Too many lucky finds."
	var scale: float = 1.0 / days
	print("Forage per day: ", met * scale, " lucky days, ", lucky * scale, " items, ", value * scale,
		" CR, brush share ", buried * scale / 17, " games ", Vector3(games[0], games[1], games[2]) * scale,
		" XP ", Vector3(bonus[0], bonus[1], bonus[2]) * scale)
	if met * scale < 0.5 or absf(lucky * scale / 29 - 0.05) > 0.005 or absf(buried * scale / 17 - 0.25) > 0.035:
		return "The farm draw drifted."
	for id: String in ["stone_0", "salt_0", "ore_0", "star_0"]:
		var style: String = {"stone_0": "brush", "salt_0": "lift", "ore_0": "dig", "star_0": "glow"}[id]
		var need: int = {"brush": 1, "lift": 8, "dig": 18, "glow": 30}[style]
		var day: int = 1
		while day < 100 and ForageBar.choose(384, day, id, need) != style:
			day += 1
		if day == 100 or ForageBar.choose(384, day, id, need - 1) != "pick" or ForageBar.choose(384, day, id, need + 9) != style \
				or ForageBar.choose(384, day, id, need + 10) != "pick" or ForageBar.choose(384, day, id, need + 10, true) != style:
			return "Wrong levels for " + style
	var seen: Dictionary = {}
	var bag: Dictionary = {}
	for i: int in ForageBar.SURPRISES.size():
		seen[MiningBar.surprise(bag, ForageBar.SURPRISES)] = true
	return "" if seen.size() >= 8 else "A surprise repeated."


func _open(farm: GameStateScript, id: String, mode: int = 0) -> Dictionary:
	var find: Dictionary = ZoneDepth.find_in(Forage.current(farm.world_seed), id)
	Ground.new()._stand(farm, find.at)
	return farm.forage_start(id, GameClock.get_day_index(), mode, true, ME)


func _finish_find(farm: GameStateScript, score: int, offset: int = 0) -> Dictionary:
	var play: Dictionary = farm._foraging[ME]
	play.started -= ForageBar.length_ms(play.style, play.mode) + offset
	return farm.forage_finish(play.ticket, score, ME)


func _stone(odd: bool) -> String:
	for day: int in range(1, 500):
		if ForageBar.choose(384, day, "stone_0", 1) == ("lucky" if odd else "brush"):
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
			return "stone_0"
	return ""


func test_payments_and_capacity() -> String:
	return Ground.new()._with_farm(_pay)


func _pay(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	for odd: bool in [false, true]:
		var id: String = _stone(odd)
		var day: int = GameClock.get_day_index()
		farm.stone = StonePieces.MAX_STONE - int(odd)
		if _open(farm, id).ok:
			return "Started without room."
		farm.stone = 0
		var start: Dictionary = _open(farm, id)
		if not start.ok or start.size() != 3:
			return "Bad opening %s" % [start]
		farm.stone = StonePieces.MAX_STONE - int(odd)
		if _finish_find(farm, 850).ok or not farm.forage_taken.is_empty():
			return "Finished without room."
		farm.stone = 0
		var base: int = farm.skill_xp("scavenging", ME)
		if farm.take_forage(id, day, ME) != "" or farm.stone != 1 or farm.skill_xp("scavenging", ME) != base + 4:
			return "Wrong one-press reward."
		farm.forage_taken = {}
		for quality: int in [0, 699, 700, 849, 850, 1000]:
			base = farm.skill_xp("scavenging", ME)
			farm.stone = 0
			if _open(farm, id).get("style") != start.style or not _finish_find(farm, quality).ok:
				return "Draw changed or finish refused."
			if farm.stone != 1 + int(odd and quality >= 700) or farm.skill_xp("scavenging", ME) != base + 4 + int(quality >= 850):
				return "Wrong payment at %d." % quality
			farm.forage_taken = {}
	return ""


func test_reservations_and_forgeries() -> String:
	return Ground.new()._with_farm(_race)


func _race(farm: GameStateScript, _today: Array[Dictionary]) -> String:
	var id: String = _stone(true)
	var day: int = GameClock.get_day_index()
	if farm.forage_start("bogus", day, 0, false, ME).ok or farm.forage_finish(1, 850, ME).ok:
		return "Unknown find or missing round."
	if FarmCommands.problem(&"forage_start", [id, day, "lucky", true]) == "" or FarmCommands.problem(&"forage_finish", [0, []]) == "":
		return "Wrong types accepted."
	var first: Dictionary = _open(farm, id)
	var other: String = "player_2"
	farm.walkers_node.stand(other, farm.walkers_node.spot(farm.walkers_node.out[ME]))
	if farm.forage_start(id, day, 0, false, other).get("reason") != "Your friend is on it." \
			or farm.take_forage(id, day, ME) == "" or farm.take_forage(id, day, other) == "":
		return "Reservation bypassed."
	if not _open(farm, id).ok or farm.forage_finish(first.ticket, 900, ME).ok or _finish_find(farm, 900, -500).ok:
		return "Old ticket or early finish accepted."
	for score: int in [-1, 1001, 900]:
		if not _open(farm, id).ok or _finish_find(farm, score, 2600 if score == 900 else 0).ok:
			return "Late or forged finish."
	_open(farm, id)
	farm._foraging[ME].style = "unknown"
	if _finish_find(farm, 900).ok or _open(farm, id, 9).ok:
		return "Bad style or mode."
	_open(farm, id, 3)
	if _finish_find(farm, 850).ok:
		return "Off claimed a great score."
	var off: Dictionary = _open(farm, id, 3)
	if not _finish_find(farm, 750).ok or farm.forage_finish(off.ticket, 750, ME).ok or farm.stone != 2:
		return "Off paid incorrectly."
	return ""


func test_disappearing_finds_and_trail() -> String:
	return Ground.new()._with_farm(_changes)


func _changes(farm: GameStateScript, today: Array[Dictionary]) -> String:
	farm.give_skill_xp("scavenging", farm.xp_for_level(20), ME)
	for id: String in Forage.TRAIL.slice(0, 3):
		if _open(farm, id).ok or farm.take_forage(id, 3, ME) != "":
			return "The prints need one press."
	if not _open(farm, "heap_0").ok or not _finish_find(farm, 0).ok:
		return "No heap after the prints."
	for change: String in ["cover", "day", "dawn", "dry"]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0 if change == "dry" else 22.0)
		var id: String = {"cover": "ore_0", "day": "ore_0", "dawn": "salt_0", "dry": "dew_0"}[change]
		if not _open(farm, id).ok:
			return "Could not start " + change
		match change:
			"cover": farm.structures[Terrain.cell_at(ZoneDepth.find_in({"finds": today}, id).at)] = {"kind": "shed", "rot": 0}
			"day": GameClock.elapsed_days += 1
			"dawn": GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 4.5)
			"dry": GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 8.0)
		if _finish_find(farm, 900).ok or id in farm.forage_taken_today():
			return "Ignored " + change
		farm.structures.clear()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 5.0)
	if not _open(farm, "dew_0").ok or not _finish_find(farm, 0).ok or "early_dew_0" not in farm.forage_taken.ids:
		return "Lost the early pearl."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 7.0)
	return "" if not _open(farm, "dew_0").ok else "Paid twice for a pearl."


func test_live_guest_holds_until_leaving() -> String:
	return _play(_together)


func _together(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	for find: Dictionary in Forage.current(farm.world_seed).finds:
		if ForageBar.choose(farm.world_seed, day, find.id, 1) != "brush":
			continue
		_walk(ME, find.at)
		_walk(who, find.at)
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		var sent: Array = _request(guest, &"forage_start", [find.id, day, 0, false])
		if not _both(func() -> bool: return not sent.is_empty()) or not sent[0].get("ok", false):
			return "Guest could not start %s." % [sent]
		if farm.take_forage(find.id, day, ME) != "Your friend is on it.":
			return "Host stole a find."
		guest.leave()
		if not _both(func() -> bool: return not farm._foraging.has(who)):
			return "Leaving kept the find busy."
		return farm.take_forage(find.id, day, ME)
	return "No buried find."
