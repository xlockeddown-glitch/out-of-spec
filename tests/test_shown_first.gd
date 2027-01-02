extends "res://tests/coop_farm.gd"
## Somebody shows each small game before it is on the farm, and then the games take turns (ShownFirst).

const Guide: GDScript = preload("res://tests/test_quest_guide.gd")
const HOST := GameState.HOST_PLAYER_ID
const LAST_DAY: int = 45


## `body` on a new farm. Afterwards everything is as it was.
func _farm(body: Callable) -> String:
	return await Guide.new()._apart(func() -> String:
		var saved: Dictionary = SaveGame.snapshot()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 9.0)
		GameState.new_farm()
		# Always the same farm: on some there is no room right beside a spot, or hardly ever a river heap.
		GameState.set_world_seed(384)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 9.0)
		ShownFirst.begin(GameState)
		var out: Variant = await body.call()
		SaveGame.restore(saved)
		return out)


func _morning(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 9.0)
	ShownFirst.dawn(GameState, day)


func _play_round(farm: Node, game: String, who: String = HOST) -> void:
	farm.set(game, {"day": GameClock.get_day_index(), "done": {who: [0]}})
	ShownFirst.notice(farm)


## Every spot that can be seen today: [game, slot].
func _seen(farm: Node, day: int) -> Array:
	var out: Array = []
	for game: String in ShownFirst.COUNTED:
		for slot: int in TodaySpots.GAMES[game][0].COUNT:
			if TodaySpots.GAMES[game][0].place(farm, slot, day).is_finite():
				out.append([game, slot])
	return out


func _games(spots: Array) -> Dictionary:
	var games: Dictionary = {}
	for row: Array in spots:
		games[row[0]] = games.get(row[0], 0) + 1
	return games


func test_a_new_farm_learns_the_games_one_visit_at_a_time() -> String:
	# The plan asks for about 6 to 8 spots a day.
	if int(ShownFirst.data.spots_per_day) not in [6, 7, 8]:
		return "%d spots a day is not 6 to 8." % int(ShownFirst.data.spots_per_day)
	return await _farm(func() -> String:
		if not _seen(GameState, 1).is_empty():
			return "Day 1 already has %s." % [_seen(GameState, 1)]
		if TodaySpots.read(GameState, HOST, 1).finished:
			return "The map says all is done on day 1."
		var met: Array[String] = []
		var came: Array[int] = []
		var full: int = 0
		for day: int in range(2, LAST_DAY):
			_morning(day)
			var spots: Array = _seen(GameState, day)
			var games: Dictionary = _games(spots)
			if spots.size() > int(ShownFirst.data.spots_per_day):
				return "Day %d has %d spots." % [day, spots.size()]
			if day >= 15 and spots.size() < 6:
				return "Day %d has only %d spots." % [day, spots.size()]
			full += int(spots.size() == int(ShownFirst.data.spots_per_day))
			var now: Dictionary = ShownFirst.today(GameState)
			for game: String in games:
				if games[game] > int(ShownFirst.data.most_of_one):
					return "Day %d has %d of %s." % [day, games[game], game]
				if not ShownFirst.known(GameState, game) and (now.is_empty() or game not in ShownFirst.visit(now.id).kinds):
					return "%s is out on day %d and nobody is there to show it." % [game, day]
			if now.is_empty():
				continue
			if not came.is_empty() and day - came[-1] < int(ShownFirst.data.gap_days):
				return "%s came %d days after the one before." % [now.id, day - came[-1]]
			came.append(day)
			met.append(now.id)
			# With two games the visitor goes on to the second one.
			for game: String in ShownFirst.visit(now.id).kinds:
				if not games.has(game):
					return "%s has no %s on day %d." % [now.id, game, day]
				if ShownFirst.today(GameState).game != game or ShownFirst.today(GameState).learned:
					return "%s isn't showing %s." % [now.who, game]
				_play_round(GameState, game)
			if not ShownFirst.today(GameState).learned:
				return "%s didn't see the round." % now.who
		var order: Array = ShownFirst.data.visits.map(func(row: Dictionary) -> String: return row.id)
		if met != Array(order, TYPE_STRING, "", null):
			return "The visits came as %s." % [met]
		print("visits on days %s, full days %d" % [came, full])
		for game: String in ShownFirst.COUNTED:
			if not ShownFirst.known(GameState, game) or ShownFirst.entry(GameState).last.get(game, 0) < 30:
				return "%s is not taking its turn." % game
		return "")


func test_a_visitor_waits_until_somebody_plays() -> String:
	return await _farm(func() -> String:
		for day: int in range(2, 12):
			_morning(day)
			if _games(_seen(GameState, day)) != {"knock_stones": 1} or ShownFirst.today(GameState).who != "ilse":
				return "Day %d has %s." % [day, _seen(GameState, day)]
		return "")


func test_every_visit_has_its_words_and_its_quest() -> String:
	var games: Array[String] = []
	var heard: Array[String] = []
	for row: Dictionary in ShownFirst.data.visits:
		if not NpcFigure.NAMES.has(row.who):
			return "%s has no name." % row.who
		for game: String in row.kinds:
			games.append(game)
			heard.append(row.before[game])
		heard.append(row.after)
		var quest: Dictionary = {}
		for other: Dictionary in DataManager.get_records(&"quests", "quests"):
			if other.id == row.id:
				quest = other
		if quest.is_empty() or quest.giver != row.who or quest.offer.visit != row.id:
			return "%s has no quest." % row.id
		if quest.steps.map(func(step: Dictionary) -> String: return step.game) != row.kinds:
			return "The quest %s asks for other games." % row.id
		heard.append(quest.offer_line)
		heard.append(quest.rewards.phone)
	for line: String in heard:
		if heard.count(line) > 1:
			return "Said twice: " + line
	games.sort()
	var all: Array = TodaySpots.GAMES.keys().filter(func(game: String) -> bool: return ShownFirst.COUNTED.has(game))
	all.sort()
	return "" if games == Array(all, TYPE_STRING, "", null) and all.size() == 14 else "Shown: %s" % [games]


func test_the_quest_starts_points_the_way_and_ends() -> String:
	return await _farm(func() -> String:
		GameState.update_quests()
		if GameState.quest_state.has("ilses_stone"):
			return "The quest was there on day 1."
		_morning(2)
		GameState.update_quests()
		if not GameState.quest_state.has("ilses_stone") or QuestEngine.is_done(GameState, "ilses_stone"):
			return "The quest didn't start: %s" % [GameState.quest_state.get("ilses_stone")]
		var quest: Dictionary = {}
		for row: Dictionary in DataManager.get_records(&"quests", "quests"):
			if row.id == "ilses_stone":
				quest = row
		var credits: int = GameState.credits
		_play_round(GameState, "knock_stones")
		GameState.update_quests()
		if not QuestEngine.is_done(GameState, "ilses_stone"):
			return "After a round the quest is %s." % [GameState.quest_state.ilses_stone]
		return "" if GameState.credits == credits + int(quest.rewards.credits) else "The reward was %d." % (GameState.credits - credits))


func test_an_old_save_keeps_what_it_played() -> String:
	return await _farm(func() -> String:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(30, 9.0)
		GameState.gem_state.erase(ShownFirst.KEY)
		GameState.action_counts = {"GUEST_1": {"knock_rare": {"count": 1, "xp": 9}}, HOST: {"egg_common": {"count": 4, "xp": 9}}}
		GameState.mug_trays = {"day": 30, "done": {HOST: [1]}}
		var before: Array = _seen(GameState, 30)
		var whole: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		ShownFirst.mend(GameState)
		if _seen(GameState, 30) != before or before.size() < 30:
			return "Today's spots changed from %d to %d." % [before.size(), _seen(GameState, 30).size()]
		if var_to_bytes(GameState.farm_to_dict()) != whole:
			return "Opening the save changed it."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(31, 9.0)
		var held: Dictionary = GameState.farm_to_dict()
		_morning(31)
		var known: Array = ShownFirst.entry(GameState).known.keys()
		known.sort()
		if known != ["egg_runs", "knock_stones", "mug_trays"]:
			return "It knows %s." % [known]
		# Only the list itself is new, and nothing anybody owns is touched.
		var after: Dictionary = GameState.farm_to_dict()
		after.gem_state.erase(ShownFirst.KEY)
		if var_to_bytes(after) != var_to_bytes(held):
			return "The first morning changed something else: %s." % [after.keys().filter(func(key: Variant) -> bool: return var_to_bytes(after[key]) != var_to_bytes(held[key]))]
		var now: Dictionary = ShownFirst.today(GameState)
		if now.get("id") != "noors_boat" or _seen(GameState, 31).size() > int(ShownFirst.data.spots_per_day):
			return "Day 31 has %s and %s." % [now, _seen(GameState, 31)]
		# The rest still come, and each is played once.
		for day: int in range(32, 80):
			_morning(day)
			now = ShownFirst.today(GameState)
			if not now.is_empty():
				for game: String in ShownFirst.visit(now.id).kinds:
					_play_round(GameState, game)
		return "" if ShownFirst.entry(GameState).known.size() == 14 else "It only learned %s." % [ShownFirst.entry(GameState).known])


func test_a_round_played_today_in_an_old_save_teaches_it() -> String:
	return await _farm(func() -> String:
		GameState.gem_state.erase(ShownFirst.KEY)
		ShownFirst.mend(GameState)
		_play_round(GameState, "puff_boats")
		_morning(2)
		return "" if ShownFirst.known(GameState, "puff_boats") and not ShownFirst.known(GameState, "egg_runs") else "The boat was not learned.")


func test_damaged_entries_load() -> String:
	return await _farm(func() -> String:
		for bad: Variant in [null, 3, [], {}, {"known": 4}, {"known": {"nope": 1, "egg_runs": 2}}, {"known": {"egg_runs": "x"}, "open": [], "out": 7, "day": 2},
				{"known": {}, "open": {"who": 2}, "out": {"egg_runs": [99, "a"], "x": []}, "day": "2", "from": null, "next": {}}]:
			var data: Dictionary = GameState.farm_to_dict()
			data.gem_state = data.gem_state.duplicate(true)
			data.gem_state[ShownFirst.KEY] = bad
			if bad == null:
				data.gem_state.erase(ShownFirst.KEY)
			var problem: String = GameState.farm_from_dict(data)
			if problem != "":
				return "%s did not load: %s" % [bad, problem]
			GameState.update_quests_on_load()
			_morning(GameClock.get_day_index() + 1)
			if _seen(GameState, GameClock.get_day_index()).is_empty():
				return "After %s nothing is out." % [bad]
		return "" if not ShownFirst.known(GameState, "nope") else "It knows a game that doesn't exist.")


func test_a_save_keeps_the_day() -> String:
	return await _farm(func() -> String:
		_morning(2)
		_play_round(GameState, "knock_stones")
		var before: Dictionary = ShownFirst.entry(GameState).duplicate(true)
		var problem: String = GameState.farm_from_dict(GameState.farm_to_dict())
		if problem != "":
			return problem
		GameState.update_quests_on_load()
		return "" if ShownFirst.entry(GameState) == before else "%s became %s." % [before, ShownFirst.entry(GameState)])


func test_hints_wait_for_the_visit() -> String:
	return await _farm(func() -> String:
		for game: String in ShownFirst.COUNTED:
			if not ShownFirst.hides_source(GameState, ShownFirst.COUNTED[game] + "common"):
				return "%s is named as a way to train." % game
		var sources: Array = DataManager.get_records(GameState.SKILLS_TABLE, "xp_sources").map(func(row: Dictionary) -> String: return row.id)
		for game: String in ShownFirst.COUNTED:
			if ShownFirst.COUNTED[game] + "common" not in sources:
				return "%s has no source." % game
		_play_round(GameState, "knock_stones")
		if ShownFirst.hides_source(GameState, "knock_common"):
			return "A game they know is hidden."
		if ShownFirst.any_out(GameState, "mug_trays"):
			return "A mug stand is out on day 1."
		for part: String in ShownFirst.PART_GAMES:
			var said: String = BuiltWheels.hint(GameState, HOST, {"source": part, "count": 3})
			if not said.contains(ShownFirst.PART_HINTS[part]):
				return "The hint for %s is %s." % [part, said]
		# The caves have three of the games too, and their rounds count the same.
		for row: Array in [["earthworks", "core_halves"], ["earthworks", "grit_sieve"], ["scavenging", "frost_zippers"]]:
			if not GameState.skill_ways_text(row[0]).to_lower().contains(ShownFirst.data.cave_ways[row[1]].to_lower()):
				return "%s doesn't name the cave way." % row[0]
		if ShownFirst.cave_way("knock_common") != "" or ShownFirst.cave_way("frost_rare") != ShownFirst.data.cave_ways.frost_zippers:
			return "The wrong games have a cave way."
		GameState.quest_state["the_gate_key"] = {"done": 1}
		if not QuestEngine.is_done(GameState, "the_gate_key"):
			return "The mine isn't open."
		var cores: String = BuiltWheels.hint(GameState, HOST, {"source": "cores", "count": 3})
		if not cores.contains(ShownFirst.data.cave_part_hints.cores):
			return "With the mine open the motor hint is %s." % cores
		return "")


func test_a_wanted_part_brings_its_visitor_first() -> String:
	return await _farm(func() -> String:
		var now: Dictionary = ShownFirst.entry(GameState).duplicate(true)
		var places: Dictionary = {}
		for game: String in ShownFirst.COUNTED:
			places[game] = {0: Vector2.ZERO}
		ShownFirst._invite(GameState, now, places, ["core_halves"] as Array[String], 2)
		return "" if now.open.keys() == ["alfs_core"] else "First came %s." % [now.open])


func test_the_visitor_stands_beside_the_spot() -> String:
	return await _farm(func() -> String:
		_morning(2)
		var visitor := GameVisitor.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(visitor)
		var heard: Array[String] = []
		visitor.inspected.connect(func(text: String) -> void: heard.append(text))
		var problem := ""
		var at: Vector2 = ShownFirst.spot(GameState, "knock_stones", ShownFirst.today(GameState).slot, 2)
		if visitor.guest == null:
			problem = "Nobody is there."
		elif not is_equal_approx(at.distance_to(Vector2(visitor.position.x, visitor.position.z)), ShownFirst.data.stand_m):
			problem = "Ilse is %.1f m away." % at.distance_to(Vector2(visitor.position.x, visitor.position.z))
		else:
			visitor.guest.clicked.emit()
			_play_round(GameState, "knock_stones")
			visitor.guest.clicked.emit()
			var row: Dictionary = ShownFirst.visit("ilses_stone")
			if heard != (["Ilse Varga: " + row.before.knock_stones, "Ilse Varga: " + row.after] as Array[String]):
				problem = "Ilse said %s." % [heard]
			_morning(3)
			if visitor.guest != null:
				problem = "Ilse is still there the next day."
		visitor.free()
		return problem)


func test_a_guest_sees_the_same_spots_and_can_learn_for_all() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var day: int = GameClock.get_day_index()
		ShownFirst.begin(farm)
		farm.gem_state[ShownFirst.KEY].day = day - 1
		ShownFirst.dawn(farm, day)
		farm.gem_state[ShownFirst.KEY].open = {"ilses_stone": day}
		farm.gem_state[ShownFirst.KEY].out = {"knock_stones": [1]}
		farm.gem_pouch_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return ShownFirst.entry(copy) == ShownFirst.entry(farm)):
			return "The guest never heard of it."
		if _seen(copy, day) != _seen(farm, day) or ShownFirst.today(copy) != ShownFirst.today(farm):
			return "The guest sees %s." % [_seen(copy, day)]
		_play_round(farm, "knock_stones", farm.guest_ids.values()[0] if not farm.guest_ids.is_empty() else "GUEST_1")
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return ShownFirst.known(copy, "knock_stones")):
			return "The guest doesn't know the stones."
		var late: Node = _join()
		if late == null:
			return "Nobody else could join."
		return "" if ShownFirst.entry(late.commands.state) == ShownFirst.entry(farm) else "A late guest has other spots.")


func test_a_day_that_has_not_come_yet_is_mended() -> String:
	return await _farm(func() -> String:
		_morning(2)
		_play_round(GameState, "knock_stones")
		var now: Dictionary = ShownFirst.entry(GameState).duplicate(true)
		now.merge({"day": 900, "next": 900, "from": 900, "known": {"knock_stones": 900}, "out": {}}, true)
		GameState.gem_state[ShownFirst.KEY] = now
		ShownFirst.mend(GameState)
		now = ShownFirst.entry(GameState)
		if now.day != 2 or now.next > 2 + int(ShownFirst.data.gap_days) or now.from > 3 or now.known.knock_stones != 2:
			return "It stayed %s." % [now]
		return "" if not _seen(GameState, 2).is_empty() else "There are no games.")


func test_river_heaps_and_missing_mugs_are_out() -> String:
	return await _farm(func() -> String:
		var now: Dictionary = ShownFirst.entry(GameState).duplicate(true)
		for game: String in ShownFirst.COUNTED:
			now.known[game] = 1
		ShownFirst._keep(GameState, now)
		var river_days: int = 0
		for day: int in range(2, 32):
			ShownFirst._dealing = true
			var places: Dictionary = ShownFirst._places(GameState, day)
			ShownFirst._dealing = false
			_morning(day)
			var out: Dictionary = ShownFirst.entry(GameState).out
			if places.grit_sieve.values().any(GritSieve.by_river):
				river_days += 1
				if not out.get("grit_sieve", []).any(func(slot: int) -> bool: return GritSieve.by_river(places.grit_sieve[slot])):
					return "Day %d has a river heap and it isn't out." % day
			var missing: Array[String] = FinishedSets.missing_mugs(GameState)
			var puzzle: Callable = func(slot: int) -> String: return MugCall.deal(GameState.world_seed, day, slot).id
			if places.mug_trays.keys().any(func(slot: int) -> bool: return puzzle.call(slot) in missing) and not out.get("mug_trays", []).any(func(slot: int) -> bool: return puzzle.call(slot) in missing):
				return "Day %d has no mug stand the set needs." % day
			if _seen(GameState, day).size() > int(ShownFirst.data.spots_per_day):
				return "Day %d has too many spots." % day
			for game: String in out:
				for slot: int in out[game]:
					if out[game].count(slot) > 1:
						return "Day %d has %s %d twice." % [day, game, slot]
		return "" if river_days > 3 else "Only %d days had a river heap." % river_days)


func test_orders_wait_for_the_sieve() -> String:
	return await _farm(func() -> String:
		for seed_value: int in [1, 7, 42, 384, 983, 1953, 2026, 77777]:
			GameState.set_world_seed(seed_value)
			ShownFirst.begin(GameState)
			for day: int in range(1, 50):
				var notes: Array[Dictionary] = GemOrders.board_for(GameState, day)
				if notes.size() != GemOrders.board(seed_value, day).size():
					return "Day %d has %d notes." % [day, notes.size()]
				var seen: Dictionary = {}
				for note: Dictionary in notes:
					if not Gems.data().gems[note.gem].places.has(Gems.POCKET_PLACE):
						return "Day %d asks for %s." % [day, note.gem]
					if seen.has(note.person):
						return "%s has two notes on day %d." % [note.person, day]
					seen[note.person] = true
			# What is up stays as it is, and from then on the board is the usual one.
			var before: Array[Dictionary] = GemOrders.board_for(GameState, 20).duplicate(true)
			var now: Dictionary = ShownFirst.entry(GameState).duplicate(true)
			now.known.grit_sieve = 20
			ShownFirst._keep(GameState, now)
			if GemOrders.board_for(GameState, 20) != before:
				return "The notes changed when they learned it."
			var river: bool = false
			for day: int in range(28, 120):
				river = river or GemOrders.board_for(GameState, day).any(func(note: Dictionary) -> bool: return note.gem == "tidestone")
			if not river:
				return "Nobody ever asks for a river gem."
			# An old save keeps the board it has.
			now.from = 21
			now.known.erase("grit_sieve")
			ShownFirst._keep(GameState, now)
			if GemOrders.board_for(GameState, 20) != GemOrders.board(seed_value, 20):
				return "An old save's board changed."
		return "")


func test_nobody_stands_in_two_places() -> String:
	return await _farm(func() -> String:
		_morning(2)
		GameState.finished_sets = {"gems": {"stage": 2, "day": 2, "all": 14, "by": [HOST], "spot": "", "party": 2}}
		GameClock.elapsed_days = GameClock.elapsed_at_hour(2, 18.5)
		var party := SetsParty.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(party)
		var came: Array = party.guests.keys()
		party.free()
		if came.size() != 2 or "ilse" in came:
			return "At the party are %s." % [came]
		var now: Dictionary = ShownFirst.entry(GameState).duplicate(true)
		now.open = {"netties_egg_run": 2}
		for row: Dictionary in ShownFirst.data.visits:
			if row.who == TryoutCorner.NETTIE:
				now.open = {row.id: 2}
				now.out = {row.kinds[0]: [0]}
		ShownFirst._keep(GameState, now)
		var corner := TryoutCornerProps.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(corner)
		var gone: bool = not corner._stand.visible and corner._solids[0].collision_layer == 0
		now = now.duplicate(true)
		now.open = {}
		now.out = {}
		ShownFirst._keep(GameState, now)
		GameState.gem_pouch_changed.emit()
		var back: bool = corner._stand.visible
		corner.free()
		return "" if gone and back else "Nettie at her corner: gone %s, back %s." % [gone, back])


func test_a_visitor_without_room_is_not_drawn_into_something() -> String:
	return await _farm(func() -> String:
		var rock: Vector2 = Vector2.INF
		var open_ground: int = 0
		for x: int in range(-60, 61, 3):
			for y: int in range(-60, 61, 3):
				var at := Vector2(x, y)
				var stand: Vector2 = GameVisitor.spot_by(GameState, at)
				if not stand.is_finite():
					rock = at
				else:
					open_ground += 1
					if stand.distance_to(at) > float(ShownFirst.data.stand_m) * GameVisitor.FURTHER[-1] + 0.01:
						return "The visitor of %s stands at %s." % [at, stand]
		return "" if rock.is_finite() and open_ground > 50 else "Full places: %s, open ones: %d." % [rock, open_ground])


func test_every_visitor_shows_up() -> String:
	return await _farm(func() -> String:
		for world: int in [357, 384, 424242]:
			GameState.set_world_seed(world)
			for day: int in [2, 15, 40]:
				ShownFirst._dealing = true
				var places: Dictionary = ShownFirst._places(GameState, day)
				ShownFirst._dealing = false
				for row: Dictionary in ShownFirst.data.visits:
					for game: String in row.kinds:
						if not places[game].is_empty() and not places[game].values().any(func(at: Vector2) -> bool:
								return GameVisitor.spot_by(GameState, at, day).is_finite()):
							return "On farm %d, day %d, %s has nowhere to stand for %s." % [world, day, row.who, game]
		return "")
