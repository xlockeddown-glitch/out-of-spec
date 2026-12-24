extends "res://tests/coop_net.gd"
## Who Is Lost? (slice 453): the star scope's numbers and signs, the commands, saves, the
## quest, and what may be said before the answer is in.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 453
const BEFORE: String = "wrong_address"
const ALL: Array = [["ship", "east"], ["ship", "east"], ["ship", "west"], ["ship", "west"],
	["datum", "east"], ["datum", "east"], ["datum", "west"], ["datum", "west"]]
## What may not be said before the answer is in. The first rows are part 1's own list.
const SPOILERS: Array[String] = ["pins are right", "pins were right", "pins are where", "colony is off", "colony is wrong", "colony was built",
	"colony is in the wrong", "colony is lost", "colony moved", "built in the wrong", "wrong place", "Orin's clock", "his clock",
	"Orin was slow", "map is wrong", "map was wrong", "40 m west", "too far west", "you are lost", "you're lost", "we're lost",
	"ship is right", "ship was right", "ship is where", "datum is off", "datum is wrong", "datum is out", "colony is out", "papers are wrong",
	"you are here", " hat", "sorry", "40 m", "greenhouse"]


func _with_farm(body: Callable, asked: bool = true) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
	GameClock.elapsed_days = _night(farm)
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	if asked:
		_ask_for_it(farm)
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


## 21:00 on the first clear day from day 7, or with `storm` the first dusty one.
static func _night(farm: Node, storm: bool = false, hour: float = 21.0) -> float:
	for day: int in range(7, 400):
		if Weather.storm_on(int(farm.world_seed), day) == storm:
			return GameClock.elapsed_at_hour(day, hour)
	return -1.0


static func _part_one_done(farm: Node) -> void:
	farm.quest_state[BEFORE] = { "accepted": 5, "steps_done": ["meet", "ticks", "ping", "answer"], "base": {}, "shown": {}, "players": [], "done": 5 }


## The clock is checked, so Orin asks for the stars.
func _ask_for_it(farm: GameStateScript) -> void:
	_part_one_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, StarCase.QUESTS)


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _to(walkers: Node, spot: String, who: String = HOST) -> void:
	_walk(walkers, StarCase.stand(spot) + Vector2(0.6, 1.0), who)


## Takes these sights in this order, walking between the stands. "" or what was refused.
func _sights(farm: GameStateScript, walkers: Node, rows: Array = ALL) -> String:
	for row: Array in rows:
		_to(walkers, row[0])
		var said: Dictionary = farm.star_sight(row[1], HOST)
		if not said.ok:
			return "%s %s: %s" % [row[0], row[1], said.line]
	return ""


func _borrow(farm: GameStateScript, walkers: Node) -> String:
	_to(walkers, "ship")
	var said: Dictionary = farm.star_borrow(HOST)
	return "" if said.ok else str(said.line)


func _phoned(farm: GameStateScript, key: String) -> int:
	var count: int = 0
	var want: String = PlayerText.clean(StarCase.line(key)).get_slice("%s", 0)
	for entry: Variant in farm.phone_log:
		if str(entry).contains(want):
			count += 1
	return count


## A state with every sight a secret gives, in the rules' own order.
static func _state_of(secret: Dictionary, rows: Array = ALL) -> Dictionary:
	var state: Dictionary = StarCase.clean()
	state.lent = true
	var seen: Dictionary = {}
	for row: Array in rows:
		var slot: String = "%s %s" % row
		(state.sights as Array).append([row[0], row[1], StarCase.reading(secret, row[0], row[1], int(seen.get(slot, 0)))])
		seen[slot] = int(seen.get(slot, 0)) + 1
	return state


# --- The numbers and the signs ----------------------------------------------------

func test_one_second_of_arc_is_about_16_m_of_mars() -> String:
	if absf(StarCase.MARS_RADIUS_M - 3.39e6) > 1.0e4 or absf(StarCase.M_PER_ARCSEC - 16.4) > 0.1:
		return "One second of arc should be about 16 m: %.2f" % StarCase.M_PER_ARCSEC
	if not is_equal_approx(StarCase.expanded_m("pairs"), 5.0) or absf(StarCase.expanded_m("east") - 7.07) > 0.01:
		return "Two pairs should be good to 5 m and one side to 7 m at k = 2."
	if StarCase.DATUM_STAND != SecondCase.DATUM or not is_zero_approx(StarCase.truth_m("ship")):
		return "The stands are on the datum and at the published position's longitude."
	return "" if is_equal_approx(StarCase.truth_m("datum"), -SurveyCase.SHIFT.x) else "The datum should be the survey's shift west of its papers."


func test_the_forty_is_written_once() -> String:
	for path: String in ["res://scripts/quest/star_case.gd", "res://scripts/ui/star_ui.gd", "res://scripts/world/star_scope.gd", "res://data/who_is_lost.json"]:
		var text: String = FileAccess.get_file_as_string(path)
		if text == "" or RegEx.create_from_string("(?<![0-9.#a-f])40(?![0-9a-f])").search(text) != null:
			return "%s is missing, or writes the 40 out again." % path
	return ""


func test_a_level_that_reads_high_pushes_east_stars_east_and_west_stars_west() -> String:
	if StarCase.push_m(1.8, "east") <= 0.0 or StarCase.push_m(1.8, "west") >= 0.0:
		return "A level that reads high should push east sights east (+) and west sights west."
	if StarCase.push_m(-1.8, "east") >= 0.0 or StarCase.push_m(-1.8, "west") <= 0.0:
		return "A level that reads low should push them the other way."
	if not is_equal_approx(StarCase.push_m(1.8, "east"), -StarCase.push_m(1.8, "west")):
		return "East and west should be pushed by the same amount."
	for level: float in [1.8, -1.8]:
		var quiet: Dictionary = { "level": level, "noise": [0, 0, 0, 0, 0, 0, 0, 0] }
		var state: Dictionary = _state_of(quiet)
		var push: float = roundf(level * StarCase.M_PER_ARCSEC)
		if StarCase.worked(state, "east", "ship") != push or StarCase.worked(state, "west", "ship") != -push:
			return "With no scatter the ship's east stars should read %s m east and its west stars the same west." % push
		if not is_zero_approx(StarCase.worked(state, "pairs", "ship")) or StarCase.worked(state, "pairs", "datum") != -SurveyCase.SHIFT.x:
			return "The pairs should cancel the level: ship on the mark, datum the shift west (-)."
		if signf(StarCase.level_found_m(state)) != signf(level) or absf(StarCase.level_found_m(state) - level * StarCase.M_PER_ARCSEC) > 0.5:
			return "The sights should find the level's own error, sign and all."
		# Which way the colony is off: west of its papers, so every arrow to the papers points east.
		if StarCase.where(StarCase.worked(state, "pairs", "datum")) != StarCase.line("where") % [SP811.number(SurveyCase.SHIFT.x, 0), "west"]:
			return "The datum should read west: " + StarCase.where(StarCase.worked(state, "pairs", "datum"))
	return ""


func test_every_draw_gives_the_same_story() -> String:
	var highs: int = 0
	var levels: Dictionary = {}
	for seed_value: int in 3000:
		var secret: Dictionary = StarCase.draw_secret(seed_value)
		if StarCase.secret_problem(secret) != "":
			return "Seed %d draws a secret a save would refuse." % seed_value
		highs += 1 if float(secret.level) > 0.0 else 0
		levels[secret.level] = true
		var state: Dictionary = _state_of(secret)
		if StarCase.problem(state) != "":
			return "Seed %d reads sights a save would refuse: %s" % [seed_value, StarCase.problem(state)]
		for spot: String in StarCase.SPOTS:
			var off: float = StarCase.worked(state, "pairs", spot) - StarCase.truth_m(spot)
			if absf(off) > 2.5:
				return "Seed %d: the pairs put the %s %.2f m off, more than the stated 5 m should ever show." % [seed_value, spot, off]
			for side: String in StarCase.SIDES:
				var wrong: float = absf(StarCase.worked(state, side, spot) - StarCase.truth_m(spot))
				if wrong < 25.0 or wrong > 35.0:
					return "Seed %d: %s stars alone are %.1f m out at the %s, not 25 m to 35 m." % [seed_value, side, wrong, spot]
				var pair: Array[float] = StarCase.values(state, spot, side)
				if pair[0] == pair[1]:
					return "Seed %d: two sights of one star side should scatter." % seed_value
		var arrows: Array[Dictionary] = []
		arrows.assign([{ "east_m": -StarCase.worked(state, "pairs", "datum"), "give_m": StarCase.expanded_m("pairs") }])
		if absf(float(arrows[0].east_m) - SurveyCase.SHIFT.x) > float(arrows[0].give_m):
			return "Seed %d: the stars' arrow misses the survey's shift." % seed_value
	if highs < 1200 or highs > 1800 or levels.size() < 30:
		return "The level should be out either way, by many amounts: %d high of 3000, %d amounts." % [highs, levels.size()]
	return ""


func test_the_draw_is_salted_and_only_the_hosts() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why != "" or farm.second_secret.has(StarCase.KEY):
			return "Nothing should be drawn before a star is sighted. " + why
		var seen: Dictionary = {}
		for _i: int in 5:
			farm.second_secret = {}
			farm.second_state[StarCase.KEY].sights = []
			farm.star_sight("east", HOST)
			seen[str(farm.second_secret[StarCase.KEY])] = true
		if seen.size() < 4 or seen.has(str(StarCase.draw_secret(farm.world_seed))):
			return "The draw can be worked out from the farm's seed."
		farm.second_secret = {}
		farm.second_state[StarCase.KEY].sights = []
		FarmCommands.guest = true
		var guests: Dictionary = StarCase.ensure_secret(farm)
		var asked: Dictionary = farm.star_sight("east", HOST)
		FarmCommands.guest = false
		return "" if guests.is_empty() and farm.second_secret.is_empty() and not asked.ok else "A guest drew one."
	)


# --- Playing it -------------------------------------------------------------------

func test_the_quest_plays_through_and_pays_no_credits() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if not StarCase.open(farm) or farm.star_stage != "" or farm.second_state.has(StarCase.KEY):
			return "Orin should ask once the clock is checked, and nothing is kept until the scope is lent."
		var credits: int = farm.credits
		_to(walkers, "datum")
		if farm.star_borrow(HOST).ok or farm.star_sight("east", HOST).ok or not StarCase.use_at(farm.second_state, StarCase.DATUM_STAND).is_empty():
			return "The scope is asked for at the ship, and the datum has nothing to use until then."
		var why: String = _borrow(farm, walkers)
		if why != "" or farm.star_stage != "lent" or _phoned(farm, "ondine_lend") != 1 or _phoned(farm, "orin_there") != 1:
			return "Captain Quill should lend it and Orin should come on the line: " + why
		if farm.star_borrow(HOST).ok or "borrow" not in farm.quest_state[StarCase.QUEST_ID].steps_done:
			return "It is lent once, and that ends the first step."
		if farm.star_answer("pairs", HOST).ok or farm.star_answer("split", HOST).ok or farm.star_answer("east", HOST).ok:
			return "No sights should be no answer."
		var before: float = GameClock.elapsed_days
		why = _sights(farm, walkers, ALL.slice(0, 4))
		if why != "" or farm.star_stage != "ship" or _phoned(farm, "pim_sights") != 1 or _phoned(farm, "ballast_gap") != 1:
			return "Four sights by the ship: %s, stage '%s'." % [why, farm.star_stage]
		if farm.star_sight("east", HOST).ok or farm.star_sight("up", HOST).ok:
			return "A third east sight, or a star that is neither, was taken."
		if farm.star_answer("pairs", HOST).ok or farm.star_answer("east", HOST).ok:
			return "Both stands are needed before any working from the sights."
		why = _sights(farm, walkers, ALL.slice(4))
		if why != "" or farm.star_stage != "sighted" or _phoned(farm, "orin_still") != 1:
			return "Four sights on the datum: %s, stage '%s'." % [why, farm.star_stage]
		if not is_equal_approx(GameClock.elapsed_days, before):
			return "Sighting should cost no time."
		if farm.quest_state[StarCase.QUEST_ID].steps_done != ["borrow", "ship", "datum"]:
			return "Three steps should be done: %s" % [farm.quest_state[StarCase.QUEST_ID].steps_done]
		_walk(walkers, StarCase.DATUM_STAND + Vector2(0.0, StarCase.REACH_M + 1.0))
		if farm.star_answer("pairs", HOST).ok:
			return "The answer was told from nowhere near the scope."
		_to(walkers, "datum")
		var done: Dictionary = farm.star_answer("pairs", HOST)
		var state: Dictionary = farm.second_state[StarCase.KEY]
		if not done.ok or farm.star_stage != "done" or state.tries != 1 or done.line != StarCase.verdict(state):
			return "The mean of the pairs should be right: %s" % done.line
		if absf(StarCase.worked(state, "pairs", "ship")) > 5.0 or absf(StarCase.worked(state, "pairs", "datum") + SurveyCase.SHIFT.x) > 5.0:
			return "The answer should be (0 ± 5) m for the ship and the shift, ± 5 m, for the datum."
		if not str(done.line).contains("± %s) m" % SP811.number(5.0, 0)) or not str(done.line).contains("k = 2") or not str(done.line).contains(" west"):
			return "The answer should say ± 5 m, k = 2 and which way: " + str(done.line)
		for key: String in ["after_ondine_1", "after_ondine_2", "after_orin_hat", "after_pim", "after_ballast"]:
			if _phoned(farm, key) != 1:
				return "%s should be on the phone once." % key
		if int(farm.quest_state[StarCase.QUEST_ID].done) < 0 or farm.credits != credits:
			return "The quest should be done, for no credits: %s" % [farm.quest_state[StarCase.QUEST_ID]]
		if farm.star_answer("pairs", HOST).ok or farm.star_sight("east", HOST).ok or farm.star_borrow(HOST).ok:
			return "A told answer should stay told."
		var use: Dictionary = StarCase.use_at(farm.second_state, StarCase.SIGN_AT + Vector2(0.5, 0.5))
		if use.get("star") != "sign" or not StarCase.read_sign(farm.second_state).contains("Roughly"):
			return "Pim's sign should be there to read: %s" % [use]
		if not is_equal_approx(GameClock.elapsed_days, before):
			return "The right working should cost no time."
		return ""
	)


func test_wrong_workings_cost_half_an_hour_and_say_why() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why == "":
			why = _sights(farm, walkers)
		if why != "":
			return why
		_to(walkers, "ship")
		var tries: int = 0
		for pick: String in ["east", "west", "split", "east"]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.star_answer(pick, HOST)
			tries += 1
			var state: Dictionary = farm.second_state[StarCase.KEY]
			var cost: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if not said.ok or state.done or state.miss != pick or state.tries != tries or absf(cost - 0.5) > 0.001:
				return "%s should be heard, be wrong and cost half an hour: %s, %.3f h" % [pick, said.line, cost]
			if said.line != StarCase.miss_line(state, pick) or said.line != StarCase.verdict(state) or not str(said.line).begins_with("Not yet."):
				return "%s should get its own kind hint: %s" % [pick, said.line]
			for word: String in SPOILERS:
				if str(said.line).containsn(word):
					return "The hint for %s gives it away: %s" % [pick, said.line]
			if farm.star_stage != "sighted" or int(farm.quest_state[StarCase.QUEST_ID].done) >= 0:
				return "A wrong working should end nothing."
		if not StarCase.miss_line(farm.second_state[StarCase.KEY], "split").contains(SP811.number(SurveyCase.SHIFT.x / 2.0, 0) + " m"):
			return "Splitting it should name half the shift each."
		if farm.star_answer("luck", HOST).ok or farm.second_state[StarCase.KEY].tries != tries:
			return "A working that isn't one should cost nothing."
		GameClock.morning_waits = true
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.0 - GameClock.BEFORE_MORNING_DAYS - 0.005
		var late: Dictionary = farm.star_answer("east", HOST)
		if late.ok or late.line != GameState.NO_TIME_TONIGHT or not farm.star_answer("pairs", HOST).ok:
			return "With no half hour left a wrong working is refused, and the right one still ends it: %s" % late.line
		return ""
	)


func test_a_fresh_sight_clears_the_last_hint() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why == "":
			why = _sights(farm, walkers, [["ship", "east"], ["datum", "west"]])
		_to(walkers, "ship")
		if why != "" or not farm.star_answer("split", HOST).ok or farm.second_state[StarCase.KEY].miss != "split":
			return "One sight at each stand should be enough to split the difference, wrongly. " + why
		why = _sights(farm, walkers, [["ship", "west"]])
		return "" if why == "" and farm.second_state[StarCase.KEY].miss == "" and StarCase.problem(farm.second_state[StarCase.KEY]) == "" else "A new sight should clear the hint. " + why
	)


func test_the_pairs_can_be_taken_in_any_order() -> String:
	var answers: Dictionary = {}
	for order: Array in [ALL, [7, 6, 5, 4, 3, 2, 1, 0], [0, 4, 2, 6, 1, 5, 3, 7], [6, 0, 3, 5, 4, 1, 7, 2], [2, 3, 6, 7, 0, 1, 4, 5]]:
		var rows: Array = order if order[0] is Array else order.map(func(i: int) -> Array: return ALL[i])
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			farm.second_secret = { StarCase.KEY: StarCase.draw_secret(SEED) }.merged(SecondCase.draw_secret(SEED))
			var said: String = _borrow(farm, walkers)
			if said == "":
				said = _sights(farm, walkers, rows)
			if said != "" or farm.star_stage != "sighted":
				return "Order %s: %s, stage '%s'." % [order, said, farm.star_stage]
			if not farm.star_answer("pairs", HOST).ok:
				return "Order %s couldn't be answered." % [order]
			answers[StarCase.verdict(farm.second_state[StarCase.KEY])] = true
			return ""
		)
		if why != "":
			return why
	return "" if answers.size() == 1 else "The order of the sights changed the answer: %s" % [answers.keys()]


func test_stars_want_a_dark_clear_sky_and_say_so() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var night: float = GameClock.elapsed_days
		var why: String = _borrow(farm, walkers)
		if why != "":
			return why
		for hour: float in [6.0, 12.0, 19.25]:
			GameClock.elapsed_days = _night(farm, false, hour)
			var day: Dictionary = farm.star_sight("east", HOST)
			if day.ok or day.line != StarCase.line("daylight") % "19:30" or StarCase.view(farm).sky != day.line:
				return "At %s h there are no stars, and the scope says when: %s" % [hour, day.line]
		for hour: float in [19.5, 23.9]:
			GameClock.elapsed_days = _night(farm, false, hour)
			if not StarCase.dark(GameClock.get_hour()) or StarCase.sky_problem(farm) != "":
				return "At %s h the stars should be out." % hour
		if not StarCase.dark(3.0) or StarCase.dark(5.0) or StarCase.clock_text(4.5) != "04:30":
			return "The small hours are still dark, and morning is not."
		GameClock.elapsed_days = _night(farm, true)
		var dust: Dictionary = farm.star_sight("east", HOST)
		if GameClock.elapsed_days < 0.0 or dust.ok or dust.line != StarCase.line("storm") or not str(dust.line).contains("omorrow"):
			return "A dust storm hides the stars and says to come back: %s" % dust.line
		if not farm.second_state[StarCase.KEY].sights.is_empty():
			return "A refused sight was kept."
		GameClock.elapsed_days = night
		return "" if farm.star_sight("east", HOST).ok else "The next clear night should work."
	)


func test_wrong_places_and_people_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_to(walkers, "ship")
		if farm.star_borrow(HOST).line != StarCase.line("not_asked") or farm.star_sight("east", HOST).ok:
			return "Nothing should work before Orin asks."
		_ask_for_it(farm)
		if farm.star_sight("east", HOST).line != StarCase.line("borrow_first"):
			return "The scope has to be asked for first."
		_walk(walkers, StarCase.SHIP_STAND + Vector2(StarCase.REACH_M + 0.5, 0.0))
		if farm.star_borrow(HOST).line != StarCase.line("too_far"):
			return "The scope was lent to somebody out of reach."
		walkers.out.erase(HOST)
		if farm.star_borrow(HOST).line != StarCase.line("on_foot"):
			return "The scope was lent to somebody in a rover."
		_to(walkers, "ship")
		for who: String in [farm.MANAGER_ID, "nobody"]:
			if farm.star_borrow(who).ok:
				return "'%s' borrowed the scope." % who
		if not farm.star_borrow(HOST).ok:
			return "The host couldn't borrow it."
		_walk(walkers, (StarCase.SHIP_STAND + StarCase.DATUM_STAND) / 2.0)
		if farm.star_sight("east", HOST).line != StarCase.line("too_far") or StarCase.spot_at(Vector2.INF) != "":
			return "A sight was taken between the stands."
		return ""
	, false)


func test_what_e_does_where() -> String:
	var second: Dictionary = SecondCase.clean()
	var by_ship: Vector2 = StarCase.SHIP_STAND + Vector2(1.0, 1.0)
	var by_datum: Vector2 = StarCase.DATUM_STAND + Vector2(-1.0, 1.0)
	if StarCase.use_at(second, by_ship).get("star") != "borrow" or not StarCase.use_at(second, by_datum).is_empty():
		return "Before it is lent, E asks for the scope at the ship's stand only."
	second[StarCase.KEY] = StarCase.clean().merged({ "lent": true }, true)
	if StarCase.use_at(second, by_ship).get("star") != "scope" or StarCase.use_at(second, by_datum).get("star") != "scope":
		return "Once lent, E uses the scope at either stand."
	if StarCase.use_at(second, by_datum).at != StarCase.DATUM_STAND or StarCase.use_at(second, by_ship).verb != StarCase.line("verb_scope"):
		return "The prompt should sit on the stand and say what E does."
	if not StarCase.use_at(second, Vector2.INF).is_empty() or not StarCase.use_at(second, by_ship + Vector2(4, 0)).is_empty():
		return "Nothing to use out of reach or from a rover."
	if StarCase.next_spot(second, by_ship).at != StarCase.SHIP_STAND or StarCase.scope_spot(second) != "ship":
		return "The nearer stand that still wants sights is next."
	second[StarCase.KEY] = _state_of(StarCase.draw_secret(1), ALL.slice(0, 4))
	if StarCase.next_spot(second, by_ship).at != StarCase.DATUM_STAND or StarCase.next_spot(second, by_ship).name != StarCase.line("name_datum"):
		return "With the ship's sights in, the datum is next."
	second[StarCase.KEY] = _state_of(StarCase.draw_secret(1)).merged({ "done": true, "tries": 1 }, true)
	if StarCase.use_at(second, by_ship).get("star") != "scope" or not StarCase.use_at(second, by_datum + Vector2(0, 1.4)).is_empty():
		return "When it is over the scope is back by the ship and the datum's stand is gone."
	if StarCase.use_at(second, StarCase.SIGN_AT).get("star") != "sign" or not StarCase.next_spot(second, by_ship).is_empty():
		return "When it is over Pim's sign can be read, and no stand is next."
	if StarCase.SIGN_AT.distance_to(StarCase.DATUM_STAND) > 2.0:
		return "Pim's sign should stand on the datum."
	return ""


# --- Saves ------------------------------------------------------------------------

func test_save_and_load_at_every_stage() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var steps: Array[Callable] = [
			func() -> void: pass,
			func() -> void: _borrow(farm, walkers),
			func() -> void: _sights(farm, walkers, [["ship", "east"]]),
			func() -> void: _sights(farm, walkers, [["datum", "west"]]),
			func() -> void: farm.star_answer("split", HOST),
			func() -> void: _sights(farm, walkers, [["ship", "east"], ["ship", "west"], ["ship", "west"]]),
			func() -> void: _sights(farm, walkers, [["datum", "west"], ["datum", "east"], ["datum", "east"]]),
			func() -> void: farm.star_answer("west", HOST),
			func() -> void: farm.star_answer("pairs", HOST)]
		var stages: Array = []
		for step: Callable in steps:
			step.call()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var state: Dictionary = farm.second_state.duplicate(true)
			var secret: Dictionary = farm.second_secret.duplicate(true)
			var quest: Dictionary = farm.quest_state[StarCase.QUEST_ID].duplicate(true)
			stages.append(farm.star_stage)
			farm.second_state = SecondCase.clean()
			farm.second_secret = {}
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.second_state != state or farm.second_secret != secret or farm.quest_state[StarCase.QUEST_ID] != quest:
				return "Lost the star sights on reload at step %d ('%s'). %s" % [stages.size(), stages.back(), why]
			if farm.star_stage != stages.back() or StarCase.view(farm).stage != stages.back():
				return "The stage changed on reload at step %d." % stages.size()
		if not farm.second_secret.has(StarCase.KEY) or not farm.second_secret.has("error"):
			return "Both secrets should be kept by the host's save."
		return "" if stages == ["", "lent", "lent", "lent", "lent", "ship", "sighted", "sighted", "done"] else "Stages went %s." % [stages]
	)


func test_an_old_save_starts_clean_and_gets_the_quest() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_part_one_done(farm)
		var old: Dictionary = farm.farm_to_dict()
		if (old.second_state as Dictionary).has(StarCase.KEY) or (old.second_secret as Dictionary).has(StarCase.KEY):
			return "A farm that has not borrowed the scope should save nothing for it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != StarCase.QUEST_ID)
		farm.second_state = { "junk": 1 }
		var why: String = farm.farm_from_dict(old)
		if why != "" or farm.second_state != SecondCase.clean() or farm.star_stage != "" or StarCase.open(farm):
			return "An old save should load with no star sights and no quest yet. " + why
		farm.update_quests_on_load()
		if not StarCase.open(farm):
			return "An old save with the clock checked should get the quest."
		old.erase("second_state")
		old.erase("second_secret")
		why = farm.farm_from_dict(old)
		return "" if why == "" and farm.star_stage == "" else "A save from before the ship should still load. " + why
	, false)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why == "":
			why = _sights(farm, walkers)
		farm.star_answer("east", HOST)
		farm.star_answer("pairs", HOST)
		if why != "" or not farm.second_state[StarCase.KEY].done:
			return "Couldn't finish: " + why
		var saved: Dictionary = farm.farm_to_dict()
		var whole: Dictionary = saved.second_state
		var good: Dictionary = whole[StarCase.KEY]
		if StarCase.problem(good) != "" or farm.farm_dict_problem(saved) != "":
			return "A good save was refused: " + StarCase.problem(good)
		var sights: Array = good.sights
		var cases: Array = [null, [], {}, "done", good.merged({ "junk": 1 }, true)]
		for change: Dictionary in [{ "sights": sights.slice(0, 7) }, { "sights": sights + [sights[0]] }, { "sights": sights.slice(0, 7) + [["ship", "north", 3.0]] },
				{ "sights": sights.slice(0, 7) + [["moon", "east", 3.0]] }, { "sights": sights.slice(0, 7) + [["datum", "west", NAN]] },
				{ "sights": sights.slice(0, 7) + [["datum", "west", "3"]] }, { "sights": sights.slice(0, 7) + [["datum", "west", 400.0]] },
				{ "sights": sights.slice(0, 7) + [["datum", "west", -60.5]] }, { "sights": sights.slice(0, 7) + [["datum", "west"]] },
				{ "sights": sights.slice(0, 7) + [7] }, { "sights": "all" }, { "lent": false }, { "lent": 1 }, { "miss": "east" }, { "miss": "pairs" },
				{ "miss": "luck" }, { "miss": 3 }, { "tries": 0 }, { "tries": -1 }, { "tries": 1.5 }, { "tries": "2" }, { "done": 1 }]:
			cases.append(good.merged(change, true))
		var early: Dictionary = StarCase.clean()
		cases.append_array([early.merged({ "sights": [sights[0]] }, true), early.merged({ "tries": 1 }, true), early.merged({ "done": true }, true),
			early.merged({ "lent": true, "done": true, "tries": 1 }, true), early.merged({ "lent": true, "miss": "east", "tries": 1 }, true),
			early.merged({ "lent": true, "miss": "split", "tries": 1 }, true), early.merged({ "lent": true, "miss": "split", "sights": [sights[0], sights[4]] }, true)])
		for bad: Variant in cases:
			saved.second_state = whole.merged({ StarCase.KEY: bad }, true)
			if StarCase.problem(bad) == "" or SecondCase.problem(saved.second_state) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted bad star sights %s." % [bad]
		saved.second_state = whole.merged({ "more": StarCase.clean() }, true)
		if farm.farm_dict_problem(saved) == "":
			return "Accepted a second_state with a key nobody knows."
		saved.second_state = whole
		var all: Dictionary = saved.second_secret
		var secret: Dictionary = all[StarCase.KEY]
		for bad: Variant in [[], 2, secret.merged({ "junk": 1 }, true), secret.merged({ "noise": [] }, true), secret.merged({ "level": 0.0 }, true),
				secret.merged({ "level": NAN }, true), secret.merged({ "level": 9.0 }, true), secret.merged({ "level": "1.8" }, true),
				secret.merged({ "noise": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 50.0] }, true), secret.merged({ "noise": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, "x"] }, true),
				secret.merged({ "noise": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] }, true)]:
			saved.second_secret = all.merged({ StarCase.KEY: bad }, true)
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a bad star secret %s." % [bad]
		saved.second_secret = all.merged({ "more": secret }, true)
		if farm.farm_dict_problem(saved) == "":
			return "Accepted a second_secret with a key nobody knows."
		saved.second_secret = all
		return "" if farm.farm_dict_problem(saved) == "" else "The good save stopped loading."
	)


# --- What it says -----------------------------------------------------------------

## Every line the game can show before the answer is in: the table's own, the quest's offer
## and steps, and the places on the map. Lines whose key starts "after_" come only after.
func _early_lines() -> Array:
	var table: Dictionary = DataManager.get_raw(StarCase.TABLE)
	var said: Array = table.keys().filter(func(key: String) -> bool: return not key.begins_with("_") and not key.begins_with(StarCase.AFTER)) \
		.map(func(key: String) -> String: return str(table[key]))
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.id == StarCase.QUEST_ID:
			said.append(str(row.title))
			said.append_array(row.steps.map(func(step: Dictionary) -> String: return step.text))
	said.append(str(DataManager.get_value(&"dialogue_dispatches", "npcs/orin/quests/%s_offer" % StarCase.QUEST_ID, "")))
	for place: String in ["star_stand", "colony_datum"]:
		said.append(JSON.stringify(DataManager.get_value(&"quest_places", "places/" + place, {})))
	return said


func test_every_line_is_there() -> String:
	var asked := RegEx.create_from_string("line\\(\"([a-z_0-9]+)\"[,)]")
	for path: String in ["res://scripts/quest/star_case.gd", "res://scripts/ui/star_ui.gd", "res://scripts/world/star_scope.gd"]:
		for found: RegExMatch in asked.search_all(FileAccess.get_file_as_string(path)):
			if StarCase.line(found.get_string(1)) == "":
				return "No line for %s." % found.get_string(1)
	for name: String in ["ui_head_", "name_"]:
		for spot: String in StarCase.SPOTS:
			if StarCase.line(name + spot) == "":
				return "No line %s%s." % [name, spot]
	for side: String in StarCase.SIDES:
		if StarCase.line("side_" + side) == "" or StarCase.line("way_" + side) == "" or StarCase.line("ui_sight_" + side) == "":
			return "No lines for the %s." % side
	for pick: String in StarCase.PICKS:
		if StarCase.line("pick_" + pick) == "" or pick != StarCase.RIGHT_PICK and StarCase.line("miss_" + pick) == "":
			return "No line for the working %s." % pick
	var quest: Dictionary = {}
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.id == StarCase.QUEST_ID:
			quest = row
	if quest.is_empty() or quest.rewards.has("credits") or quest.gates != { "quest_done": BEFORE } or quest.giver != "orin":
		return "The quest is missing, pays credits, isn't Orin's or doesn't follow the clock."
	for step: Dictionary in quest.steps:
		if step.state != "star_stage" or "star_stage" not in QuestEngine.STATES:
			return "Every step should read star_stage."
		for stage: String in step.is:
			if stage not in StarCase.STAGES:
				return "The step %s waits for a stage nobody reaches: %s" % [step.id, stage]
	for name: String in ["offer", "done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", "npcs/orin/quests/%s_%s" % [StarCase.QUEST_ID, name], "")) == "":
			return "Orin has no %s line." % name
	return ""


func test_nothing_said_before_the_answer_gives_it_away() -> String:
	var said: Array = _early_lines()
	if said.size() < 50:
		return "Too few lines were read to mean anything: %d" % said.size()
	for text: String in said:
		if text == "":
			return "A line is empty."
		for word: String in SPOILERS:
			if text.containsn(word):
				return "\"%s\" gives the answer away before it is in ('%s')." % [text.left(120), word]
	# And what the rules put together from them, for every working, with the sights all in.
	for seed_value: int in 40:
		var state: Dictionary = _state_of(StarCase.draw_secret(seed_value))
		var shown: Array[String] = [StarCase.verdict(state)]
		for pick: String in ["east", "west", "split"]:
			shown.append(StarCase.miss_line(state, pick))
		for text: String in shown:
			for word: String in SPOILERS:
				if text.containsn(word):
					return "\"%s\" gives the answer away ('%s')." % [text.left(160), word]
	return ""


func test_the_last_lines_say_it_plainly() -> String:
	var plain: String = StarCase.line("after_plain")
	if not plain.containsn("the colony is in the wrong place") or plain.length() > 40:
		return "The reveal should be one plain line: " + plain
	if not StarCase.line("after_ballast").contains("smidge") or not StarCase.line("after_pim").contains("You are here. Roughly."):
		return "Ballast's smidge and Pim's sign should be said."
	if not StarCase.line("after_orin_hat").containsn("hat") or not StarCase.line("after_orin_hat").contains("%s m"):
		return "Orin should take his hat off and say the distance, from the sights."
	var state: Dictionary = _state_of({ "level": 1.8, "noise": [0, 0, 0, 0, 0, 0, 0, 0] }).merged({ "done": true, "tries": 1 }, true)
	var shift: String = SP811.number(SurveyCase.SHIFT.x, 0)
	if not StarCase.verdict(state).contains("(%s ± %s) m west" % [shift, SP811.number(5.0, 0)]) or not StarCase.verdict(state).contains("(0 ± %s) m" % SP811.number(5.0, 0)):
		return "The last screen should read (0 ± 5) m and the shift ± 5 m west: " + StarCase.verdict(state)
	var story: String = FileAccess.get_file_as_string("res://docs/story/story.md")
	if not story.contains("believed") or story.contains("that is why the water and the good crystal are deep and far"):
		return "The story file should say the deep water and far crystal are only what Orin believed."
	return ""


func test_three_arrows_agree_inside_their_give_or_takes() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why == "":
			why = _sights(farm, walkers)
		if why != "" or not farm.star_answer("pairs", HOST).ok:
			return "Couldn't finish: " + why
		var arrows: Array[Dictionary] = StarCase.arrows(farm)
		var view: Dictionary = StarCase.view(farm)
		if arrows.size() != 3 or view.arrows != arrows or not (view.picks as Array).is_empty() or view.after[0] != StarCase.line("after_plain"):
			return "The last screen should have three arrows, the plain line and nothing left to pick."
		var low: float = -INF
		var high: float = INF
		for arrow: Dictionary in arrows:
			if float(arrow.east_m) <= 0.0 or float(arrow.give_m) <= 0.0 or float(arrow.give_m) > 5.0:
				return "%s should point east, to 5 m or better: %s" % [arrow.name, arrow]
			if absf(float(arrow.east_m) - SurveyCase.SHIFT.x) > float(arrow.give_m):
				return "%s misses the survey's shift: %s" % [arrow.name, arrow]
			if not StarCase.arrow_line(arrow).ends_with(" east") or not StarCase.arrow_line(arrow).begins_with("("):
				return "An arrow should read (x ± y) m east: " + StarCase.arrow_line(arrow)
			low = maxf(low, float(arrow.east_m) - float(arrow.give_m))
			high = minf(high, float(arrow.east_m) + float(arrow.give_m))
		if low > high:
			return "The three arrows should overlap."
		if float(arrows[1].east_m) != SurveyCase.SHIFT.x or absf(float(arrows[1].give_m) - 2.0) > 0.5:
			return "The ship's arrow should be the survey's shift, good to the clock's 2 m: %s" % [arrows[1]]
		return ""
	)


# --- The ground -------------------------------------------------------------------

func test_nothing_new_is_solid_or_keeps_ground() -> String:
	var site: StarScope = StarScope.build()
	var bodies: int = site.find_children("*", "CollisionObject3D", true, false).size()
	var named: bool = site.find_child("PimSign", true, false) != null and site.find_child("DatumStand", true, false) != null \
		and site.find_child("ShipStand", true, false) != null and site.find_child("Scope", true, false) != null
	site.free()
	if bodies != 0 or not named:
		return "The stands, the scope and the sign should be there and none of them solid: %d bodies." % bodies
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var problem: String = ""
	for spot: Vector2 in [StarCase.DATUM_STAND, StarCase.SIGN_AT, StarCase.SHIP_STAND]:
		var cell: Vector2i = Terrain.cell_at(spot)
		if QuillShip.on_footprint(cell) or farm.dig_problem(cell) == QuillShip.dig_refusal():
			problem = "The ground at %s is kept: nothing new may be." % spot
	farm.free()
	return problem


## On foot from the ship's stand to the datum's, over ground nobody has changed.
func test_both_stands_can_be_walked_to() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var from: Vector2i = Terrain.cell_at(StarCase.SHIP_STAND)
	var goal: Vector2i = Terrain.cell_at(StarCase.DATUM_STAND)
	for cell: Vector2i in [from, goal, Terrain.cell_at(StarCase.SIGN_AT)]:
		if fixed.has(cell) or Terrain.is_near_water(cell):
			return "Something is in the way at %s: %s" % [cell, fixed.get(cell, "water")]
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.has(next) or Terrain.is_near_water(next) or not Rect2i(-70, -120, 160, 160).has_point(Vector2i(Vector2(next) * Terrain.CELL_M)):
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	return "No way on foot from the ship's stand to the datum."


func test_the_map_knows_both_stands() -> String:
	if StationLayout.site_at("star_stand") != StarCase.SHIP_STAND or StationLayout.site_at("colony_datum") != StarCase.DATUM_STAND:
		return "The quest's places should be the two stands."
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + StarCase.QUEST_ID, {})
	return "" if steps.get("ship") == "star_stand" and steps.get("datum") == "colony_datum" and steps.size() == 4 else "Each step should have its place: %s" % [steps]


## Gil lends the scope until the answer, not for one night: the words say so, and so does the next day.
func test_the_scope_is_lent_for_as_long_as_it_takes() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _borrow(farm, walkers)
		if why != "":
			return why
		GameClock.elapsed_days += 2.0
		if not bool(StarCase.view(farm).lent):
			return "Two days on, the scope is no longer lent."
		for text: Variant in DataManager.get_raw(&"who_is_lost").values():
			if "for the night" in str(text):
				return "A line lends it for one night: %s" % text
		return "")


# --- What stands on the ground, with the models and without them (slice 651) -----------------

## The models the sites by the captain's ship are made from.
const SITE_MODELS: Array[String] = ["quill_ship", "star_scope_stand", "star_scope", "pim_sign", "ping_case", "ping_post", "ping_flag", "supply_pod"]
## How far a piece may sink into its ground, or float over it, before it looks wrong.
const SINK_M: float = 0.25
const FLOAT_M: float = 0.06


## Runs `check` twice: with every model there, then with none of them, nor Pim's and Ballast's.
## An empty resource takes each file's place in the cache, so nothing on the disk is touched.
static func with_and_without_models(check: Callable) -> String:
	var why: String = check.call(true)
	if why != "":
		return "With the models: " + why
	var held: Array[Resource] = []
	var blanks: Array[Resource] = []
	for file: String in SITE_MODELS:
		var path: String = "res://assets/voxels_cute/%s.glb" % file
		held.append(load(path))
		blanks.append(Resource.new())
		blanks[-1].take_over_path(path)
	var crew: Dictionary = CastArt._parts.duplicate()
	for who: String in ["pim", "ballast"]:
		CastArt._parts[who] = {}
	why = check.call(false)
	CastArt._parts.assign(crew)
	for i: int in SITE_MODELS.size():
		held[i].take_over_path("res://assets/voxels_cute/%s.glb" % SITE_MODELS[i])
		if load("res://assets/voxels_cute/%s.glb" % SITE_MODELS[i]) != held[i]:
			return "%s should be back for the tests after this one." % SITE_MODELS[i]
	return "" if why == "" else "Without the models: " + why


## The shapes under `piece`, without its soft shadow.
static func shapes_of(piece: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for node: Node in piece.find_children("*", "MeshInstance3D", true, false):
		if node.get_parent().name != &"CuteBlobShadow" and (node as MeshInstance3D).mesh != null:
			out.append(node as MeshInstance3D)
	return out


static func place_of(node: Node3D) -> Transform3D:
	var out: Transform3D = node.transform
	var up: Node = node.get_parent()
	while up is Node3D:
		out = (up as Node3D).transform * out
		up = up.get_parent()
	return out


## The room the shapes under `piece` take, in world meters.
static func room_of(piece: Node) -> AABB:
	var out := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in shapes_of(piece):
		var box: AABB = place_of(mesh) * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


## Every node under `site`: what it is, where it is, its shape and whether it shows.
static func parts_of(site: Node3D) -> PackedStringArray:
	var out := PackedStringArray()
	for node: Node in site.find_children("*", "Node3D", true, false):
		var spot := node as Node3D
		var mesh := node as MeshInstance3D
		out.append("%s %s %s %s" % [node.get_class(), place_of(spot), spot.visible, mesh.get_aabb() if mesh != null else AABB()])
	return out


## Whether `piece` stands at `at`, is made of something, sits on the ground and has one soft
## shadow of its own, `half` as big each way. A thing that lies flat or is half in the ground says so.
static func stands_at(piece: Node3D, at: Vector2, half: Vector2, tall_m: float = 0.3, sink_m: float = SINK_M) -> String:
	if piece == null:
		return "Something is not there at all."
	if Vector2(piece.position.x, piece.position.z).distance_to(at) > 0.01:
		return "%s is not at its place %s: %s" % [piece.name, at, piece.position]
	if shapes_of(piece).is_empty():
		return "Nothing stands at %s." % piece.name
	var room: AABB = room_of(piece)
	var over_m: float = room.position.y - ClaimPatch.ground(at).y
	if over_m < -sink_m or over_m > FLOAT_M or room.size.y < tall_m:
		return "%s should stand on the ground: its foot is %.2f m over it, and it is %.2f m tall." % [piece.name, over_m, room.size.y]
	var shadows: Array[Node] = piece.get_children().filter(func(node: Node) -> bool: return str(node.name).contains("BlobShadow"))
	if shadows.size() != 1:
		return "%s should have one soft shadow, not %d." % [piece.name, shadows.size()]
	var quad: PlaneMesh = (shadows[0].get_node("Blob") as MeshInstance3D).mesh as PlaneMesh
	if not quad.size.is_equal_approx(half * 2.0) or absf(place_of(shadows[0]).origin.y - ClaimPatch.ground(at).y) > 0.1:
		return "%s has the wrong soft shadow: %s" % [piece.name, quad.size]
	return ""


## Two sites built one after the other, and one that is told the news twice, are the same.
static func same_again(first: Node3D, second: Node3D) -> String:
	first.call(&"refresh")
	second.call(&"refresh")
	var before: PackedStringArray = parts_of(first)
	if before != parts_of(second):
		return "%s should be built the same the second time: %d and %d parts." % [first.name, before.size(), parts_of(second).size()]
	first.call(&"refresh")
	return "" if before == parts_of(first) else "%s should not change when nothing has." % first.name


## Runs `body` with these quests asked for and this in the book of part two.
static func in_story(quests: Array[String], second: Dictionary, body: Callable) -> String:
	var held: Dictionary = GameState.second_state
	var asked: Dictionary = GameState.quest_state
	GameState.quest_state = {}
	for quest: String in quests:
		GameState.quest_state[quest] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.second_state = second
	var why: Variant = body.call()
	GameState.second_state = held
	GameState.quest_state = asked
	return why if why is String else "The check stopped early."


func test_the_scope_stands_on_its_stand_and_the_sign_on_the_ground() -> String:
	return with_and_without_models(func(models: bool) -> String:
		var why: String = ""
		for stop: Array in [["ship", {}], ["ship", { "lent": true }], ["datum", { "lent": true, "sights": [["datum", "east", 1.0]] }],
				["ship", { "lent": true, "sights": [["datum", "east", 1.0]], "done": true }]]:
			var state: Dictionary = StarCase.clean()
			state.merge(stop[1], true)
			if why == "":
				why = in_story([StarCase.QUEST_ID], { StarCase.KEY: state }, _scope_at.bind(stop[0], models))
		return why
	)


static func _scope_at(spot: String, models: bool) -> String:
	var site: StarScope = StarScope.build()
	var again: StarScope = StarScope.build()
	var why: String = same_again(site, again)
	again.free()
	for each: String in StarCase.SPOTS:
		if why == "":
			why = stands_at(site._stands[each], StarCase.stand(each), Vector2(0.9, 0.9))
	if why == "":
		why = stands_at(site._sign, StarCase.SIGN_AT, Vector2(1.3, 1.3))
	var stand: Node3D = site._stands[spot]
	var under: AABB = room_of(stand)
	var scope: AABB = room_of(site._scope)
	var lamp := site._scope.get_node_or_null("ChartLamp") as OmniLight3D
	var use: Dictionary = StarCase.use_at(GameState.second_state, Vector2(site._scope.position.x, site._scope.position.z))
	if why == "" and shapes_of(site._scope).is_empty():
		why = "There is no scope."
	elif why == "" and (absf(scope.position.y - under.end.y) > 0.12 or Vector2(site._scope.position.x, site._scope.position.z).distance_to(StarCase.stand(spot)) > 0.01):
		why = "The scope should sit on top of the %s's stand: its foot is at %.2f m and the stand's top at %.2f m." % [spot, scope.position.y, under.end.y]
	elif why == "" and (lamp == null or not lamp.visible or lamp.light_energy <= 0.0 or place_of(lamp).origin.distance_to(scope.get_center()) > 1.5):
		why = "The chart lamp should burn by the scope."
	elif why == "" and Vector2(use.get("at", Vector2.INF)).distance_to(StarCase.stand(spot)) > 0.01 and use.get("star") != "sign":
		why = "E at the scope should use it: %s" % use
	elif why == "" and (site._stands["ship"].get_node_or_null("Model") != null) != models:
		why = "The stand is drawn from the wrong thing."
	site.free()
	return why


func test_the_ship_and_its_crew_stand_on_the_ground() -> String:
	return with_and_without_models(func(models: bool) -> String:
		return in_story([SecondCase.QUEST_ID], {}, func() -> String:
			var site: QuillShip = QuillShip.build()
			var again: QuillShip = QuillShip.build()
			var why: String = ""
			for part: String in ["Ship", "Pim", "Ballast"]:
				if why == "" and parts_of(site._site.get_node(part)) != parts_of(again._site.get_node(part)):
					why = "%s should be built the same the second time." % part
			again.free()
			var ship: Node3D = site._site.get_node("Ship")
			if why == "" and (room_of(ship).size.y < 3.0 or absf(room_of(ship).position.y - ClaimPatch.ground(SecondCase.LANDING).y) > 0.5):
				why = "The ship should stand on the ground: %s" % room_of(ship)
			var middle: Vector3 = room_of(ship).get_center()
			if why == "" and (Vector2(ship.position.x, ship.position.z).distance_to(SecondCase.LANDING) > 0.01 or Vector2(middle.x, middle.z).distance_to(SecondCase.LANDING) > 1.0):
				why = "The ship should stand where it landed, not at %s with its middle at %s." % [ship.position, middle]
			if why == "" and (ship.get_node_or_null("Model") != null) != models:
				why = "The ship is drawn from the wrong thing."
			for part: String in ["Pim", "Ballast"]:
				var one: Node3D = site._site.get_node(part)
				if why == "" and ((one.get_node_or_null("Body") != null) != models or (one.get_node_or_null("Fallback") != null) == models):
					why = "%s is drawn from the wrong thing." % part
			for who: String in SecondCase.CREW:
				var size: Vector3 = QuillShip.CREW_SIZES[who]
				if why == "":
					why = stands_at(site._site.get_node(who.capitalize()), SecondCase.spot(who), Vector2(size.x, size.z) * 0.75)
			site.free()
			return why
		)
	)


func test_the_ping_set_and_the_pod_stand_on_the_ground() -> String:
	return with_and_without_models(func(models: bool) -> String:
		var posts: Array = [[10.0, 12.0], [30.0, 12.0], [10.0, 40.0], [-20.0, 41.0]]
		var state: Dictionary = PingCase.clean()
		state.merge({ "lent": true, "posts": posts, "told": 5.0, "mark": [15.0, 25.0] }, true)
		return in_story([PingCase.QUEST_ID], { PingCase.KEY: state }, func() -> String:
			var site: PingWorld = PingWorld.build()
			var again: PingWorld = PingWorld.build()
			var why: String = same_again(site, again)
			again.free()
			if why == "":
				why = stands_at(site._case, PingCase.CASE_AT, Vector2(1.7, 1.7))
			for i: int in posts.size():
				if why == "":
					why = stands_at(site._posts[i], Vector2(posts[i][0], posts[i][1]), Vector2.ONE)
			if why == "":
				why = stands_at(site._flag, Vector2(15.0, 25.0), Vector2(0.7, 0.7))
			# Somebody finds her pod.
			state.found = [18.0, 26.0]
			site.refresh()
			if why == "":
				why = stands_at(site._pod, Vector2(18.0, 26.0), Vector2(3.4, 3.4))
			var lamp := site._pod.get_node_or_null("DoorLamp") as OmniLight3D
			if why == "" and (lamp == null or not lamp.visible or lamp.light_energy <= 0.0 or not room_of(site._pod).grow(0.6).has_point(place_of(lamp).origin)):
				why = "The lamp should burn by the pod's door."
			if why == "" and PingCase.use_at(GameState.second_state, Vector2(site._pod.position.x, site._pod.position.z)).get("ping") != "note":
				why = "E at the pod should read the note."
			if why == "" and (site._pod.get_node_or_null("Model") != null) != models:
				why = "The pod is drawn from the wrong thing."
			site.free()
			return why
		)
	)


## The beam leaves the tractor's own receiver, or the antenna while the tractor has no model.
func test_the_uplink_beam_starts_at_what_the_rover_carries() -> String:
	var why: String = ""
	for model: bool in [true, false]:
		var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
		var rover: RoverController = farm.get_node("WorldView/WorldViewport/World/Rover")
		rover.get_parent().remove_child(rover)
		rover.ground = null
		rover.soil_grid = null
		rover.boulders_root = null
		rover.ore_fissures_root = null
		farm.free()
		rover.keep_parked_on_exit = true
		var slot := rover.get_node("VisualRoot") as ModelSlot
		if not model:
			slot.model_path = ""
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		root.add_child(rover)
		var relay := SatelliteRelay.new()
		relay.position = Vector3(20.0, 0.0, -15.0)
		root.add_child(relay)
		rover.satellite_relay = relay
		var beam := rover.get_node("Antenna/UplinkBeam") as UplinkBeam
		beam._process(0.0)
		var from: Vector3 = beam.global_position - beam.global_basis.y * beam.length_m * 0.5
		# The receiver's foot on the tractor's model and the short stalk over it, in the model's own units.
		var receiver: Vector3 = Vector3(2.5, 17.5, 4.5) + Vector3(-0.25, 1.0, -0.55).normalized() * 0.75
		var start: Vector3 = slot.to_global(receiver * slot.model_scale) if model else (beam.get_parent() as Node3D).global_position
		if why == "" and slot.has_model() != model:
			why = "The rover should %shave its model." % ("" if model else "not ")
		elif why == "" and (not beam.visible or from.distance_to(start) > 0.001):
			why = "The beam should start at the %s, %s: %s" % ["receiver" if model else "antenna", start, from]
		elif why == "" and beam.global_basis.y.angle_to(relay.get_uplink_point() - from) > 0.01:
			why = "The beam should point at the relay."
		rover.free()
		relay.free()
	return why
