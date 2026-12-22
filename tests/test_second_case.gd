extends "res://tests/coop_net.gd"
## Wrong Address, the Quills' ship and its clock (slice 408): the numbers, the commands,
## saves and the quest.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 408
const BEFORE: String = "everybodys_map_is_wrong"


func _with_farm(body: Callable, asked: bool = true) -> String:
	var elapsed: float = GameClock.elapsed_days
	var waits: bool = GameClock.morning_waits
	var guest: bool = FarmCommands.guest
	var was_open: bool = SaveGame.farm_open
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(SEED)
	farm.reset_credibility()
	farm.steering.error = 0.0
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


## Orin's survey is done, so he passes the ship's call on.
func _ask_for_it(farm: GameStateScript) -> void:
	_survey_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, SecondCase.QUESTS)


func _survey_done(farm: GameStateScript) -> void:
	farm.quest_state[BEFORE] = { "accepted": 5, "steps_done": ["sight", "mark", "dig", "tell"], "base": {}, "shown": {}, "players": [], "done": 5 }


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


func _to(walkers: Node, crew: String, who: String = HOST) -> void:
	_walk(walkers, SecondCase.spot(crew) + Vector2(0.0, 1.0), who)


func _meet_all(farm: GameStateScript, walkers: Node) -> String:
	for crew: String in SecondCase.CREW:
		_to(walkers, crew)
		var said: Dictionary = farm.second_meet(crew, HOST)
		if not said.ok:
			return "%s: %s" % [crew, said.line]
	_to(walkers, SecondCase.CLOCK_KEEPER)
	return ""


func _ticks(farm: GameStateScript, count: int = SecondCase.TICKS) -> String:
	for i: int in count:
		var said: Dictionary = farm.second_ask("tick", HOST)
		if not said.ok:
			return "Tick %d: %s" % [i + 1, said.line]
	return ""


func _phoned(farm: GameStateScript, key: String) -> int:
	var count: int = 0
	var want: String = PlayerText.clean(SecondCase.line(key)).get_slice("%s", 0)
	for entry: Variant in farm.phone_log:
		if str(entry).contains(want):
			count += 1
	return count


func _state_of(secret: Dictionary) -> Dictionary:
	var state: Dictionary = SecondCase.clean()
	state.met = SecondCase.CREW.duplicate()
	for i: int in SecondCase.TICKS:
		(state.ticks as Array).append(SecondCase.tick_of(secret, i))
	state.summary = SecondCase.summary_of(secret)
	state.pinged = true
	return state


# --- The numbers ----------------------------------------------------------------

func test_the_ship_is_exactly_forty_metres_due_east_of_the_datum() -> String:
	var off: Vector2 = SecondCase.LANDING - SecondCase.DATUM
	if off != SurveyCase.SHIFT or off != Vector2(40.0, 0.0) or SecondCase.LANDING.y != SecondCase.DATUM.y:
		return "The ship stands %s from the datum, not 40 m due east." % off
	if not is_equal_approx(OrePocket.bearing_deg(SecondCase.DATUM, SecondCase.LANDING), 90.0):
		return "The arrow from the datum to the ship should point exactly east."
	# The pins miss their crosses by the same arrow, so the ship agrees with the pins.
	for pin: int in SurveyCase.CROSSES.size():
		if SurveyCase.CROSSES[pin] + off != SurveyCase.CROSSES[pin] + SurveyCase.SHIFT:
			return "The ship and pin %d disagree." % (pin + 1)
	return ""


func test_a_clock_error_is_a_distance_east_or_west() -> String:
	if SP811.number(SecondCase.error_for_m(40.0), 2) != "0.17":
		return "40 m should be 0.17 s: %s" % SP811.number(SecondCase.error_for_m(40.0), 2)
	if not is_equal_approx(SecondCase.east_m(1.0), 240.0):
		return "The ground should go 240 m in a second."
	# A fast clock puts the ship east (+x), a slow one west. That is why the wrong answer
	# tempts: the ship is east.
	if SecondCase.east_m(0.12) <= 0.0 or SecondCase.east_m(-0.12) >= 0.0 or SurveyCase.SHIFT.x <= 0.0:
		return "A fast clock should land the ship east, the way the ship is off."
	if not is_equal_approx(SecondCase.ONE_WAY_S, 0.114) or not is_equal_approx(SecondCase.ROUND_TRIP_S, 0.228) \
			or not is_equal_approx(SecondCase.ROUND_TRIP_S / 2.0, SecondCase.ONE_WAY_S):
		return "One way should be 0.114 s and half of the 0.228 s round trip."
	return ""


func test_the_mean_of_five_is_good_to_a_hundredth_of_a_second() -> String:
	var one: float = SecondCase.expanded_s(1)
	var five: float = SecondCase.expanded_s(5)
	if not is_equal_approx(one, 0.02) or not is_equal_approx(five, 2.0 * 0.01 / sqrt(5.0)):
		return "One tick is ± 0.02 s at k = 2, five are ± 0.01 s / √5 × 2: %s, %s" % [one, five]
	if SP811.number(five, 2) != "0.01" or SP811.number(SecondCase.east_m(five), 0) != "2" or SP811.number(SecondCase.east_m(one), 0) != "5":
		return "Five ticks should read ± 0.01 s and ± 2 m, one tick ± 5 m."
	return ""


func test_every_draw_reads_the_same_on_the_screen() -> String:
	for seed_value: int in 400:
		var secret: Dictionary = SecondCase.draw_secret(seed_value)
		if SecondCase.secret_problem(secret) != "":
			return "Seed %d: %s" % [seed_value, SecondCase.secret_problem(secret)]
		var state: Dictionary = _state_of(secret)
		if SecondCase.problem(state) != "":
			return "Seed %d: %s" % [seed_value, SecondCase.problem(state)]
		var mean: float = SecondCase.mean(state.ticks)
		var spread: float = 0.0
		for tick: float in state.ticks:
			spread += (tick - mean) ** 2
			if not is_equal_approx(tick, snappedf(tick, 0.001)):
				return "Seed %d: a tick isn't a whole millisecond." % seed_value
		spread = sqrt(spread / 4.0)
		if spread < 0.007 or spread > 0.013:
			return "Seed %d: the ticks scatter by %s s, not about 0.01 s." % [seed_value, spread]
		var shown: Array = []
		for pick: String in SecondCase.PICKS:
			var error: float = SecondCase.worked(state, pick)
			shown.append("%s %s" % [SP811.number(error, 2), SP811.number(SecondCase.east_m(error), 0)])
		# Ballast's half; the raw mean; all of the ping off (too much); half of it off.
		if shown[0] != "0.06 14" or shown[1] != "0.12 30" or shown[3] != "0.01 2":
			return "Seed %d reads %s." % [seed_value, shown]
		var whole: float = SecondCase.worked(state, "whole")
		if whole > -0.10 or whole < -0.11 or SecondCase.east_m(whole) > -24.0:
			return "Seed %d: taking the whole ping off should make the clock about 0.10 s slow: %s" % [seed_value, whole]
		# The true error is inside what the mean of five claims.
		if absf(SecondCase.worked(state, "half") - float(secret.error)) > SecondCase.expanded_s(5):
			return "Seed %d: the answer misses the true error by more than it claims." % seed_value
		if SecondCase.east_m(SecondCase.worked(state, "half")) + SecondCase.east_m(SecondCase.expanded_s(5)) >= 10.0:
			return "Seed %d: the clock could explain too much of the 40 m." % seed_value
	return ""


func test_the_draw_is_salted_and_only_the_hosts() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _meet_all(farm, walkers)
		if why != "" or not farm.second_secret.is_empty():
			return "Nothing should be drawn before the console is asked. " + why
		var seen: Dictionary = {}
		for _i: int in 5:
			farm.second_secret = {}
			farm.second_state.ticks = []
			farm.second_ask("tick", HOST)
			seen[str(farm.second_secret)] = true
		if seen.size() < 4 or seen.has(str(SecondCase.draw_secret(farm.world_seed))):
			return "The draw can be worked out from the farm's seed."
		farm.second_secret = {}
		FarmCommands.guest = true
		var guests: Dictionary = SecondCase.ensure_secret(farm)
		var asked: Dictionary = farm.second_ask("tick", HOST)
		FarmCommands.guest = false
		return "" if guests.is_empty() and farm.second_secret.is_empty() and not asked.ok else "A guest drew one."
	)


# --- Playing it -----------------------------------------------------------------

func test_the_quest_plays_through_and_pays_no_credits() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		if not SecondCase.open(farm) or farm.second_stage != "":
			return "The ship should land once Orin's survey is done."
		var credits: int = farm.credits
		var before: float = GameClock.elapsed_days
		_to(walkers, "ballast")
		if farm.second_ask("tick", HOST).ok:
			return "The console should wait until everybody is met."
		var hello: Dictionary = farm.second_meet("ballast", HOST)
		if not hello.ok or not str(hello.line).contains("smidge") or _phoned(farm, "orin_clock_1") != 0:
			return "Ballast should say the clock is a smidge out: %s" % hello.line
		var why: String = _meet_all(farm, walkers)
		if why != "" or farm.second_stage != "met" or _phoned(farm, "orin_clock_1") != 1 or _phoned(farm, "orin_clock_2") != 1:
			return "Meeting all three should bring Orin to the phone. %s" % why
		if "meet" not in farm.quest_state[SecondCase.QUEST_ID].steps_done:
			return "Meeting all three should end the first step."
		var summary: Dictionary = farm.second_ask("summary", HOST)
		if not summary.ok or not is_equal_approx(farm.second_state.summary, 0.06):
			return "Ballast should halve it: %s" % summary.line
		if farm.second_answer("half", HOST).ok or farm.second_answer("none", HOST).ok:
			return "No ticks should be no answer."
		why = _ticks(farm)
		if why != "" or farm.second_stage != "ticked" or _phoned(farm, "ballast_halved") != 1 or _phoned(farm, "orin_signal") != 1:
			return "Five ticks: %s, stage '%s'." % [why, farm.second_stage]
		if farm.second_ask("tick", HOST).ok:
			return "A sixth tick was taken."
		if SecondCase.verdict(farm.second_state) != SecondCase.line("verdict_ticks") % ["0.12", "30"]:
			return "The console should say 0.12 s looks like 30 m: " + SecondCase.verdict(farm.second_state)
		if farm.second_answer("half", HOST).ok:
			return "Half of a ping nobody has sent should be no answer."
		if not farm.second_ask("ping", HOST).ok or farm.second_stage != "pinged":
			return "The ping should come back."
		var done: Dictionary = farm.second_answer("half", HOST)
		if not done.ok or farm.second_stage != "done" or farm.second_state.tries != 1:
			return "Half the ping off should be right: %s" % done.line
		if done.line != SecondCase.line("verdict_done") % ["0.01", "0.01", "2", "2", "40"]:
			return "The answer should read (0.01 ± 0.01) s and (2 ± 2) m: %s" % done.line
		if _phoned(farm, "ondine_done") != 1 or _phoned(farm, "pim_done_phone") != 1:
			return "Ondine and Pim should have the last word."
		if int(farm.quest_state[SecondCase.QUEST_ID].done) < 0:
			return "The quest should be done: %s" % [farm.quest_state[SecondCase.QUEST_ID]]
		if farm.second_answer("half", HOST).ok or farm.second_ask("tick", HOST).ok:
			return "A checked clock should stay checked."
		_to(walkers, "ballast")
		if farm.second_meet("ballast", HOST).line != SecondCase.line("ballast_done"):
			return "Ballast should say he never doubted it."
		_to(walkers, "pim")
		if farm.second_meet("pim", HOST).line != SecondCase.line("pim_done"):
			return "Pim should have drawn the colony in."
		if not is_equal_approx(GameClock.elapsed_days, before):
			return "The right working should cost no time."
		return "" if farm.credits == credits else "It paid credits."
	)


func test_wrong_workings_cost_half_an_hour_and_say_why() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _meet_all(farm, walkers)
		farm.second_ask("summary", HOST)
		farm.second_ask("ping", HOST)
		if why == "":
			why = _ticks(farm)
		if why != "":
			return why
		var tries: int = 0
		for pick: String in ["none", "whole", "summary"]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.second_answer(pick, HOST)
			tries += 1
			if not said.ok or farm.second_state.done or farm.second_state.miss != pick or farm.second_state.tries != tries:
				return "'%s' should be taken and be wrong: %s" % [pick, said.line]
			if not is_equal_approx(GameClock.elapsed_days - before, SecondCase.WRONG_HOURS / GameClock.HOURS_PER_DAY):
				return "A wrong working should take %s h." % SecondCase.WRONG_HOURS
			if said.line != SecondCase.miss_line(farm.second_state, pick) or SecondCase.verdict(farm.second_state) != said.line:
				return "The console should say why '%s' is wrong." % pick
			if SecondCase.problem(farm.second_state) != "":
				return SecondCase.problem(farm.second_state)
		if not SecondCase.miss_line(farm.second_state, "none").contains("0.12 s looks like 30 m") \
				or not SecondCase.miss_line(farm.second_state, "none").contains("travel time hasn't been taken off"):
			return "Skipping the travel time should give 30 m and the hint."
		if not SecondCase.miss_line(farm.second_state, "whole").contains("0.10 s slow, which is 25 m west"):
			return "The whole ping should overcorrect to the west: " + SecondCase.miss_line(farm.second_state, "whole")
		# Too late in the day to be wrong; never too late to be right.
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 5.9)
		var late: Dictionary = farm.second_answer("none", HOST)
		if late.ok or late.line != GameState.NO_TIME_TONIGHT or farm.second_state.tries != tries:
			return "A wrong working past 06:00 should wait: %s" % late.line
		var right: Dictionary = farm.second_answer("half", HOST)
		GameClock.morning_waits = false
		return "" if right.ok and farm.second_state.done and farm.second_state.miss == "" else "No dead end: the right working should still be open. %s" % right.line
	)


func test_wrong_places_and_people_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		_to(walkers, "ondine")
		if farm.second_meet("ondine", HOST).line != SecondCase.line("not_asked"):
			return "Nobody is there before Orin's survey is done."
		_ask_for_it(farm)
		if farm.second_meet("nana", HOST).line != SecondCase.line("nobody_here"):
			return "Nana Bea isn't at the ship."
		_walk(walkers, SecondCase.spot("ondine") + Vector2(0.0, SecondCase.REACH_M + 0.5))
		if farm.second_meet("ondine", HOST).line != SecondCase.line("too_far"):
			return "Ondine should be out of reach."
		for who: String in [farm.MANAGER_ID, "nobody"]:
			if farm.second_meet("ondine", who).line != SecondCase.line("players_only"):
				return "%s met Ondine." % who
		var why: String = _meet_all(farm, walkers)
		if why != "":
			return why
		for ask: Array in [["luck", "no_such_ask"]]:
			if farm.second_ask(ask[0], HOST).line != SecondCase.line(ask[1]):
				return "Asking for %s." % ask[0]
		if farm.second_answer("luck", HOST).line != SecondCase.line("no_such_pick") or farm.second_answer("summary", HOST).line != SecondCase.line("need_summary"):
			return "A made-up working, or Ballast's figure unasked, was taken."
		farm.second_ask("tick", HOST)
		var few: Dictionary = farm.second_answer("none", HOST)
		if few.ok or not str(few.line).contains("± 0.02 s") or not str(few.line).contains("5 m") or farm.second_state.tries != 0:
			return "One tick should be too few, and say why: %s" % few.line
		farm.second_ask("ping", HOST)
		if farm.second_ask("ping", HOST).line != SecondCase.line("ping_already"):
			return "The ping was sent twice."
		_to(walkers, "pim")
		if farm.second_ask("tick", HOST).line != SecondCase.line("too_far") or farm.second_answer("half", HOST).line != SecondCase.line("too_far"):
			return "The console should be out of reach from Pim's spot."
		return ""
	, false)


func test_what_e_does_where() -> String:
	var state: Dictionary = SecondCase.clean()
	if not SecondCase.use_at(state, SecondCase.LANDING + Vector2(0.0, 12.0)).is_empty():
		return "Nothing to do 12 m from the ship."
	for crew: String in SecondCase.CREW:
		var use: Dictionary = SecondCase.use_at(state, SecondCase.spot(crew) + Vector2(0.0, 1.0))
		if use.get("second") != "meet" or use.get("who") != crew or use.verb != SecondCase.line("verb_meet") % SecondCase.line("name_" + crew):
			return "E should say hello to %s: %s" % [crew, use]
		for other: String in SecondCase.CREW:
			if other != crew and SecondCase.spot(crew).distance_to(SecondCase.spot(other)) < 2.5:
				return "%s and %s stand on each other." % [crew, other]
		if not QuillShip.footprint().has_point(SecondCase.spot(crew)):
			return "%s stands off the ship's ground." % crew
	state.met = ["ondine", "ballast"]
	if SecondCase.use_at(state, SecondCase.spot("ballast")).second != "meet" or SecondCase.use_at(state, SecondCase.spot("ondine")).second != "talk":
		return "With Pim unmet, Ballast should wait and Ondine should talk."
	if SecondCase.next_spot(state, Vector2.ZERO).name != SecondCase.line("name_pim"):
		return "The hint should point at Pim."
	state.met = SecondCase.CREW.duplicate()
	var clock: Dictionary = SecondCase.use_at(state, SecondCase.spot("ballast"))
	if clock.second != "clock" or clock.verb != SecondCase.line("verb_clock") or not SecondCase.clock_near(state, SecondCase.spot("ballast")):
		return "With everybody met, E at Ballast should open the console."
	if SecondCase.next_spot(state, Vector2.ZERO).at != SecondCase.spot("ballast"):
		return "The hint should point at the console."
	state.done = true
	if SecondCase.use_at(state, SecondCase.spot("ballast")).second != "meet":
		return "Once the clock is checked, E at Ballast should be a word with him, or his last line is never heard."
	return "" if SecondCase.next_spot(state, Vector2.ZERO).is_empty() else "A checked clock needs no hint."


# --- Saves ----------------------------------------------------------------------

func test_save_and_load_at_every_stage() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var steps: Array[Callable] = [
			func() -> void:
				_to(walkers, "pim")
				farm.second_meet("pim", HOST),
			func() -> void: _meet_all(farm, walkers),
			func() -> void: farm.second_ask("summary", HOST),
			func() -> void: _ticks(farm, 2),
			func() -> void: farm.second_answer("summary", HOST),
			func() -> void: _ticks(farm, 3),
			func() -> void: farm.second_answer("none", HOST),
			func() -> void: farm.second_ask("ping", HOST),
			func() -> void: farm.second_answer("whole", HOST),
			func() -> void: farm.second_answer("half", HOST)]
		var stages: Array = []
		for step: Callable in steps:
			step.call()
			var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
			var state: Dictionary = farm.second_state.duplicate(true)
			var secret: Dictionary = farm.second_secret.duplicate(true)
			stages.append(farm.second_stage)
			farm.second_state = SecondCase.clean()
			farm.second_secret = {}
			var why: String = farm.farm_from_dict(saved)
			if why != "" or farm.second_state != state or farm.second_secret != secret:
				return "Lost the clock check on reload at step %d ('%s'). %s" % [stages.size(), stages.back(), why]
		return "" if stages == ["", "met", "met", "met", "met", "ticked", "ticked", "pinged", "pinged", "done"] else "Stages went %s." % [stages]
	)


func test_an_old_save_starts_clean_and_gets_the_ship() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_survey_done(farm)
		var old: Dictionary = farm.farm_to_dict()
		old.erase("second_state")
		old.erase("second_secret")
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != SecondCase.QUEST_ID)
		farm.second_state = { "junk": 1 }
		var why: String = farm.farm_from_dict(old)
		if why != "" or farm.second_state != SecondCase.clean() or not farm.second_secret.is_empty():
			return "An old save should start the clock check clean. " + why
		farm.update_quests_on_load()
		return "" if SecondCase.open(farm) else "An old save with the survey done should get the ship."
	, false)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _meet_all(farm, walkers)
		farm.second_ask("summary", HOST)
		farm.second_ask("ping", HOST)
		if why == "":
			why = _ticks(farm)
		farm.second_answer("none", HOST)
		farm.second_answer("half", HOST)
		if why != "" or not farm.second_state.done:
			return "Couldn't finish: " + why
		var saved: Dictionary = farm.farm_to_dict()
		var good: Dictionary = saved.second_state
		if SecondCase.problem(good) != "" or farm.farm_dict_problem(saved) != "":
			return "A good save was refused: " + SecondCase.problem(good)
		var ticks: Array = good.ticks
		var cases: Array = [null, [], {}, good.merged({ "junk": 1 }, true)]
		for change: Dictionary in [{ "met": ["ondine", "pim"] }, { "met": ["ondine", "pim", "pim"] }, { "met": ["ondine", "pim", "nana"] },
				{ "met": [1, 2, 3] }, { "ticks": ticks.slice(0, 4) }, { "ticks": ticks + [ticks[0]] }, { "ticks": ticks.slice(0, 4) + [NAN] },
				{ "ticks": ticks.slice(0, 4) + [0.4] }, { "ticks": ticks.slice(0, 4) + ["0.12"] }, { "ticks": ticks.slice(0, 4) + [-0.12] },
				{ "summary": 0.5 }, { "summary": NAN }, { "summary": "0.06" }, { "summary": -0.06 }, { "pinged": false }, { "pinged": 1 },
				{ "miss": "half" }, { "miss": "none" }, { "miss": "luck" }, { "tries": 0 }, { "tries": -1 }, { "done": 1 }]:
			cases.append(good.merged(change, true))
		var early: Dictionary = SecondCase.clean()
		cases.append_array([early.merged({ "ticks": [0.123] }, true), early.merged({ "pinged": true }, true), early.merged({ "summary": 0.06 }, true),
			early.merged({ "miss": "summary", "tries": 1, "met": SecondCase.CREW.duplicate() }, true),
			early.merged({ "miss": "whole", "tries": 1, "met": SecondCase.CREW.duplicate(), "ticks": ticks }, true)])
		for bad: Variant in cases:
			saved.second_state = bad
			if SecondCase.problem(bad) == "" or farm.farm_dict_problem(saved) == "":
				return "Accepted a bad second_state %s." % [bad]
		saved.second_state = good
		var secret: Dictionary = saved.second_secret
		for bad: Variant in [[], secret.merged({ "junk": 1 }, true), secret.merged({ "noise": [] }, true), secret.merged({ "error": 0.17 }, true),
				secret.merged({ "error": NAN }, true), secret.merged({ "error": -0.0096 }, true), secret.merged({ "noise": [0.0, 0.0, 0.0, 0.0, 0.5] }, true),
				secret.merged({ "noise": [0.0, 0.0, 0.0, 0.0, "x"] }, true)]:
			saved.second_secret = bad
			if farm.farm_dict_problem(saved) == "":
				return "Accepted a bad second_secret %s." % [bad]
		return ""
	)


# --- What it says ---------------------------------------------------------------

func test_every_line_is_there_and_gives_nothing_away() -> String:
	var table: Dictionary = DataManager.get_raw(SecondCase.TABLE)
	var source: String = FileAccess.get_file_as_string("res://scripts/quest/second_case.gd")
	var asked := RegEx.create_from_string("line\\(\"([a-z_0-9]+)\"[,)]")
	for found: RegExMatch in asked.search_all(source):
		if SecondCase.line(found.get_string(1)) == "":
			return "No line for %s." % found.get_string(1)
	for crew: String in SecondCase.CREW:
		for key: String in ["name_", "%s_hello", "%s_again", "%s_done"]:
			if SecondCase.line(key % crew if key.contains("%s") else key + crew) == "":
				return "No line %s for %s." % [key, crew]
	for pick: String in SecondCase.PICKS:
		if SecondCase.line("pick_" + pick) == "" or pick != SecondCase.RIGHT_PICK and SecondCase.line("miss_" + pick) == "":
			return "No line for the working %s." % pick
	var said: Array = table.keys().filter(func(key: String) -> bool: return not key.begins_with("_")).map(func(key: String) -> String: return str(table[key]))
	var quest: Dictionary = {}
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.id == SecondCase.QUEST_ID:
			quest = row
	if quest.is_empty() or quest.rewards.has("credits") or quest.gates != { "quest_done": BEFORE }:
		return "The quest is missing, pays credits, or doesn't follow Orin's survey."
	said.append_array(quest.steps.map(func(step: Dictionary) -> String: return step.text))
	for name: String in ["offer", "done"]:
		said.append(str(DataManager.get_value(&"dialogue_dispatches", "npcs/orin/quests/%s_%s" % [SecondCase.QUEST_ID, name], "")))
	var ondine: Dictionary = DataManager.get_raw(&"character_ondine")
	said.append(JSON.stringify(ondine))
	if ondine.is_empty():
		return "Ondine has no character file."
	for text: String in said:
		# Who is in the wrong place is a later slice's to tell ("Who Is Lost?").
		for word: String in ["pins are right", "pins were right", "pins are where", "colony is off", "colony is wrong", "colony was built",
				"colony is in the wrong", "colony is lost", "colony moved", "built in the wrong", "wrong place", "Orin's clock", "his clock",
				"Orin was slow", "map is wrong", "map was wrong", "40 m west", "too far west", "you are lost", "you're lost", "we're lost"]:
			if text.containsn(word):
				return "\"%s\" gives the later reveal away." % text.left(120)
		if text == "":
			return "A line is empty."
	return ""


func test_the_numbers_on_the_page_are_the_rules_numbers() -> String:
	var note: String = str(DataManager.get_raw(SecondCase.TABLE).get("_note", ""))
	if not note.contains("0.114 s") or not note.contains("40 m"):
		return "The table's note should carry the one-way time and the 40 m."
	var done: String = str(DataManager.get_value(&"dialogue_dispatches", "npcs/orin/quests/%s_done" % SecondCase.QUEST_ID, ""))
	return "" if done.contains("%s m" % SP811.number(SurveyCase.SHIFT.length(), 0)) else "Orin's last line should carry the 40 m."
