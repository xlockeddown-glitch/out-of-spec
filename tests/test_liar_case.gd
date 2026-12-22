extends "res://tests/coop_net.gd"
## The Kindest Liar (slice 456): what a page of give or takes can and can't say, the player's
## own readings, the commands, the choice, the quest and saves.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 456
const SEEDS: int = 40
const FIRST_STEPS: Array[String] = ["borrow", "posts", "mark", "look", "note"]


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
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 10.0)
	var walkers: WalkersScript = WalkersScript.new()
	walkers.farm = farm
	walkers.session = CoopSession
	farm.walkers_node = walkers
	var commands: CommandsScript = CommandsScript.new()
	commands.state = farm
	commands.walkers = walkers
	if asked:
		_ask_for_it(farm)
		_walk(walkers, LiarCase.AT + Vector2(0.8, 0.6))
	var result: Variant = body.call(farm, walkers)
	commands.free()
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _part_three_done(farm: Node) -> void:
	farm.quest_state[LiarCase.BEFORE] = { "accepted": 5, "steps_done": FIRST_STEPS.duplicate(), "base": {}, "shown": {}, "players": [], "done": 5 }


func _ask_for_it(farm: GameStateScript) -> void:
	_part_three_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, LiarCase.QUESTS)


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


static func _book(farm: Node) -> Dictionary:
	return LiarCase.of(farm.second_state)


## The count as a player makes it: from the page everybody has.
static func _counted(farm: Node) -> int:
	return LiarCase.held(_book(farm).page, LiarCase.STATED_M)


## The dial's click nearest to what the readings everybody has show.
static func _dialled(farm: Node) -> float:
	return clampf(snappedf(LiarCase.estimate(_book(farm).reads), LiarCase.TIMES_STEP), LiarCase.TIMES_MIN, LiarCase.TIMES_MAX)


## Plays up to `stage`, the right way every time. "" or what went wrong.
func _to(farm: GameStateScript, stage: String, choice: String = "now", reads: int = LiarCase.READS_MIN) -> String:
	var order: Array[String] = LiarCase.STAGES
	while order.find(farm.liar_stage) < order.find(stage):
		var said: Dictionary
		match farm.liar_stage:
			"":
				said = farm.liar_take(HOST)
			"page":
				said = farm.liar_count(_counted(farm), HOST)
			"readings":
				said = farm.liar_read(HOST) if (_book(farm).reads as Array).size() < reads else farm.liar_factor(_dialled(farm), HOST)
			"found":
				said = farm.liar_ask(HOST)
			"owned":
				said = farm.liar_choose(choice, HOST)
			_:
				GameClock.elapsed_days += 1.0
				said = { "ok": LiarCase.dawn(farm, GameClock.get_day_index()), "line": "no dawn" }
		if not said.ok:
			return "At '%s': %s" % [farm.liar_stage, said.line]
		if LiarCase.problem(farm.second_state[LiarCase.KEY]) != "":
			return "At '%s' the farm is not sound: %s" % [farm.liar_stage, LiarCase.problem(farm.second_state[LiarCase.KEY])]
	return ""


func _phoned(farm: GameStateScript, key: String) -> int:
	var want: String = PlayerText.clean(LiarCase.line(key)).get_slice("%s", 0)
	return farm.phone_log.filter(func(entry: Variant) -> bool: return str(entry).contains(want)).size()


# --- The numbers ------------------------------------------------------------------

func test_the_page_always_holds_clearly_too_few() -> String:
	var factors: Dictionary = {}
	for seed_value: int in range(1, SEEDS + 1):
		var secret: Dictionary = LiarCase.draw_secret(seed_value)
		var factor: float = float(secret.factor)
		factors[factor] = true
		if factor < LiarCase.FACTOR_MIN - 0.0001 or factor > LiarCase.FACTOR_MAX + 0.0001 or LiarCase.secret_problem(secret) != "":
			return "Seed %d: a bad draw %s" % [seed_value, secret]
		var page: Array = LiarCase.page_of(secret)
		var holding: int = LiarCase.held(page, LiarCase.STATED_M)
		# Nineteen in twenty is the promise. Twelve is nowhere near it, and seven still isn't none.
		if page.size() != LiarCase.LINES or holding > LiarCase.HELD_MAX or holding < LiarCase.HELD_MIN or LiarCase.HELD_MAX > LiarCase.HONEST_HELD - 6:
			return "Seed %d: %d of %d lines hold the stud." % [seed_value, holding, page.size()]
		if LiarCase.held(page, LiarCase.true_give(factor)) < LiarCase.TRUE_HELD_MIN:
			return "Seed %d: with honest give or takes nearly every line should hold." % seed_value
		for value: float in page:
			var off: float = absf(value - LiarCase.KNOWN_M)
			if absf(off - LiarCase.STATED_M) < LiarCase.CLEAR_M - 0.0001:
				return "Seed %d: a line too close to call, %s" % [seed_value, value]
			if absf(off) > LiarCase.TRACK_M:
				return "Seed %d: a line off the page's bars, %s" % [seed_value, value]
		if page != LiarCase.page_of(secret):
			return "The same secret should write the same page."
	return "" if factors.size() >= 5 else "Ballast's number should change from farm to farm: %s" % [factors.keys()]


func test_the_real_factor_is_inside_the_answer_taken() -> String:
	for seed_value: int in range(1, SEEDS + 1):
		var secret: Dictionary = LiarCase.draw_secret(seed_value)
		var factor: float = float(secret.factor)
		var reads: Array = []
		for index: int in LiarCase.READS_MAX:
			reads.append(LiarCase.reading(secret, index))
			if reads[-1] != LiarCase.reading(secret, index):
				return "The same reading should come out the same twice."
			if reads.size() < LiarCase.READS_MIN:
				if LiarCase.pick_ok(reads, snappedf(factor, LiarCase.TIMES_STEP)):
					return "Too few readings should bear nothing out."
				continue
			var shown: float = LiarCase.estimate(reads)
			# The real number is one the game would take, were it on the dial.
			if absf(factor - shown) > LiarCase.ACCEPT_PART * shown:
				return "Seed %d, %d readings: they show %s and the truth is %s." % [seed_value, reads.size(), shown, factor]
			var click: float = snappedf(shown, LiarCase.TIMES_STEP)
			if not LiarCase.pick_ok(reads, click):
				return "Seed %d: the nearest click to %s should be taken." % [seed_value, shown]
			var taken: int = 0
			for i: int in range(roundi(LiarCase.TIMES_MIN / LiarCase.TIMES_STEP), roundi(LiarCase.TIMES_MAX / LiarCase.TIMES_STEP) + 1):
				taken += 1 if LiarCase.pick_ok(reads, i * LiarCase.TIMES_STEP) else 0
			if taken < 1 or taken > 4 or LiarCase.pick_ok(reads, 1.5) or LiarCase.pick_ok(reads, LiarCase.TIMES_MAX):
				return "Seed %d: %d clicks are taken; a guess shouldn't do." % [seed_value, taken]
	return ""


func test_the_scatter_is_twice_the_standard_deviation() -> String:
	var reads: Array = [12.01, 11.99, 12.03, 11.97]
	# Mean 12, deviations 1, 1, 3, 3 cm: s = sqrt(20 / 3) cm.
	var want: float = 2.0 * sqrt(20.0 / 3.0) / 100.0
	if absf(LiarCase.spread_m(reads) - want) > 0.0006 or absf(LiarCase.mean_m(reads) - 12.0) > 0.0001:
		return "The scatter should be 2 s about the readings' own mean: %s" % LiarCase.spread_m(reads)
	if LiarCase.spread_m([12.0]) != 0.0 or LiarCase.estimate([]) != 0.0:
		return "One reading has no scatter."
	return "" if absf(LiarCase.estimate(reads) - want / LiarCase.STATED_M) < 0.05 else "Times too small is the scatter over the stated give or take."


# --- Playing it -------------------------------------------------------------------

func test_the_offer_waits_for_three_rings() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		QuestEngine.update(farm, farm.players_present(), true, {}, LiarCase.QUESTS)
		_walk(walkers, LiarCase.AT)
		if LiarCase.open(farm) or farm.liar_take(HOST).ok or farm.second_secret.has(LiarCase.KEY):
			return "Nothing should happen before Three Rings is done."
		if not LiarCase.use_at(farm.second_state, LiarCase.AT).has("liar"):
			return "Ballast should be there to ask."
		_ask_for_it(farm)
		return "" if LiarCase.open(farm) else "Ondine should ask once it is done."
	, false)


func _through(choice: String) -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var credits: float = farm.credits
		var why: String = _to(farm, "found", choice, 8)
		if why != "":
			return why
		if float(_book(farm).factor) != 0.0 or LiarCase.view(farm).honest or not (LiarCase.view(farm).said as Array).is_empty():
			return "Ballast's number is nobody's until Ballast says it."
		why = _to(farm, "owned", choice)
		if why != "":
			return why
		var factor: float = float(_book(farm).factor)
		if factor != float(farm.second_secret[LiarCase.KEY].factor) or _phoned(farm, "ballast_why") != 1:
			return "Ballast should own up to its own number, and say why."
		if absf(factor - float(_book(farm).times)) > LiarCase.ACCEPT_PART * LiarCase.estimate(_book(farm).reads) + LiarCase.TIMES_STEP:
			return "What the player found should be near what Ballast owns up to."
		if not farm.liar_choose(choice, HOST).ok or farm.liar_choose("now", HOST).ok or farm.liar_choose("morning", HOST).ok:
			return "The choice is made once."
		if choice == "morning":
			if farm.liar_stage != "waiting" or LiarCase.dawn(farm, GameClock.get_day_index()) or int(farm.quest_state[LiarCase.QUEST_ID].done) >= 0:
				return "Ballast tells her in the morning, not today."
			GameClock.elapsed_days += 1.0
			if not LiarCase.dawn(farm, GameClock.get_day_index()) or LiarCase.dawn(farm, GameClock.get_day_index() + 1):
				return "The morning should come, once."
		var state: Dictionary = _book(farm)
		if farm.liar_stage != "done" or int(farm.quest_state[LiarCase.QUEST_ID].done) < 0 or str(state.choice) != choice:
			return "The quest should be done: %s" % farm.liar_stage
		if farm.credits != credits:
			return "Neither way pays."
		for key: String in [choice + "_ballast", choice + "_ondine", choice + "_pim", "after_search", "after_smidge"]:
			if _phoned(farm, key) != 1:
				return "The phone should say '%s' once." % key
		var view: Dictionary = LiarCase.view(farm)
		var holding: int = (view.rows as Array).filter(func(row: Dictionary) -> bool: return row.holds).size()
		if not view.honest or holding < LiarCase.TRUE_HELD_MIN or absf(float(view.give) - factor * LiarCase.STATED_M) > 0.0006:
			return "The log should be full size at the end: %d hold." % holding
		if str(view.board) == "" or str(view.today) == "" or not str(view.today).contains(SP811.number(float(view.give), 3)):
			return "Ballast should say its give or take out loud now, and the board should too."
		return LiarCase.problem(farm.second_state[LiarCase.KEY])
	)


func test_host_alone_tells_the_captain_today() -> String:
	return _through("now")


func test_host_alone_lets_ballast_tell_her_in_the_morning() -> String:
	return _through("morning")


func test_the_two_roads_leave_different_things() -> String:
	var kept: Array = []
	for choice: String in LiarCase.CHOICES:
		var why: String = _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
			var said: String = _to(farm, "done", choice)
			var state: Dictionary = _book(farm)
			var days: Array = []
			for day: int in LiarCase.AFTER_LINES:
				days.append(LiarCase.said_after(state, day))
			kept.append([LiarCase.board_line(state), LiarCase.done_lines(state).slice(0, 3), days, LiarCase.line("ui_stays_" + choice)])
			return said)
		if why != "":
			return why
	for i: int in 4:
		if kept[0][i] == kept[1][i] or str(kept[0][i]) == "":
			return "Each road should leave its own: %s" % [kept[0][i]]
	for days: Array in [kept[0][2], kept[1][2]]:
		if days[0] == days[1] or days[1] == days[2] or not str(days[0]).contains("±") and not str(days[0]).contains("plus or minus"):
			return "Ballast should have a few proud things to say: %s" % [days]
	return ""


func test_the_morning_comes_with_the_day_or_with_the_next_thing_done() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "waiting", "morning")
		if why != "":
			return why
		farm.update_quests_on_load()
		if farm.liar_stage != "waiting":
			return "A load on the same day is not the morning."
		GameClock.elapsed_days += 1.0
		farm.update_quests_on_load()
		if farm.liar_stage != "done" or _phoned(farm, "morning_ballast") != 1:
			return "A farm opened the next day should find Ballast has told her."
		return ""
	)


## The board stands to one side on the ground the ship keeps, where nothing is built or dug
## under it: clear of the hull and its legs, the crew, the scope's stand and the ping set's
## case, and a walk from Ballast.
func test_the_board_stands_clear_and_can_be_walked_to() -> String:
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var goal: Vector2i = Terrain.cell_at(LiarCase.BOARD_AT)
	var from: Vector2i = Terrain.cell_at(LiarCase.AT + Vector2(0.0, 1.0))
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var kept: bool = farm.dig_problem(goal) == QuillShip.dig_refusal()
	farm.free()
	if not kept or not QuillShip.covers(LiarCase.BOARD_AT):
		return "The board should stand on the ship's kept ground, so nothing is built or dug under it."
	if fixed.get(goal, "QuillShip") != "QuillShip" or Terrain.is_near_water(goal):
		return "Something is in the board's way at %s: %s" % [goal, fixed.get(goal, "water")]
	# The hull is turned a quarter to the camera: its corners reach half its diagonal, the legs less.
	var hull_m: float = Vector2(QuillShip.SHIP_SIZE.x, QuillShip.SHIP_SIZE.z).length() / 2.0
	if LiarCase.BOARD_AT.distance_to(SecondCase.LANDING) < hull_m + 1.5:
		return "The board touches the hull or a leg."
	for who: String in SecondCase.SPOTS:
		if LiarCase.BOARD_AT.distance_to(SecondCase.spot(who)) < 2.0:
			return "The board crowds %s." % who
	for spot: Vector2 in [StarCase.SHIP_STAND, PingCase.CASE_AT]:
		if LiarCase.BOARD_AT.distance_to(spot) < 4.0:
			return "The board crowds what the other parts left at %s." % spot
	# From the farm camera (south-east) the board must not line up with any of the crew.
	var across := Vector2(1.0, -1.0).normalized()
	for who: String in SecondCase.SPOTS:
		if absf((LiarCase.BOARD_AT - SecondCase.spot(who)).dot(across)) < 1.4:
			return "Seen from the camera the board stands before or behind %s." % who
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.get(next, "QuillShip") != "QuillShip" or Terrain.is_near_water(next) \
					or Vector2(next - goal).length() * Terrain.CELL_M > 12.0:
				continue
			var step: float = Terrain.height(Vector2(next) * Terrain.CELL_M, {}, true) - Terrain.height(Vector2(cell) * Terrain.CELL_M, {}, true)
			if absf(step) <= Terrain.CELL_M:
				seen[next] = true
				queue.append(next)
	return "No way on foot from Ballast to the board."


func test_a_real_day_start_is_the_morning() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "waiting", "morning")
		if why != "":
			return why
		farm._on_day_started(GameClock.get_day_index())
		if farm.liar_stage != "waiting" or _phoned(farm, "morning_ballast") != 0:
			return "A day start on the day of the choice is not the morning yet."
		GameClock.elapsed_days += 1.0
		farm._on_day_started(GameClock.get_day_index())
		if farm.liar_stage != "done" or _phoned(farm, "morning_ballast") != 1 or int(farm.quest_state[LiarCase.QUEST_ID].done) < 0:
			return "The next day's start should find Ballast has told her: %s" % farm.liar_stage
		farm._on_day_started(GameClock.get_day_index() + 1)
		return "" if _phoned(farm, "morning_ballast") == 1 else "Ballast tells her once."
	)


func test_a_wrong_answer_is_a_quarter_hour_and_a_hint() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "page")
		if why != "":
			return why
		var real: int = _counted(farm)
		for guess: Array in [[real - 1, "count_low"], [real + 2, "count_high"], [0, "count_low"], [LiarCase.LINES, "count_high"]]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.liar_count(guess[0], HOST)
			var hours: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if not said.ok or str(_book(farm).miss) != guess[1] or str(said.line) != LiarCase.line("miss_" + guess[1]) or farm.liar_stage != "page":
				return "A wrong count should get a hint: %s" % said
			if hours < 0.01 or hours > LiarCase.WRONG_HOURS + 0.001:
				return "A wrong count should cost a little time: %.2f h" % hours
			if LiarCase.problem(farm.second_state[LiarCase.KEY]) != "":
				return LiarCase.problem(farm.second_state[LiarCase.KEY])
		why = _to(farm, "readings")
		if why != "" or str(_book(farm).miss) != "" or int(_book(farm).tries) != 4:
			return "The right count should clear the hint and keep the tries: " + why
		for i: int in LiarCase.READS_MIN:
			farm.liar_read(HOST)
		for guess: Array in [[LiarCase.TIMES_MIN, "times_low"], [LiarCase.TIMES_MAX, "times_high"]]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.liar_factor(guess[0], HOST)
			if not said.ok or str(_book(farm).miss) != guess[1] or GameClock.elapsed_days <= before or farm.liar_stage != "readings":
				return "A wrong number of times should get a hint: %s" % said
			if not str(said.line).contains(SP811.number(LiarCase.spread_m(_book(farm).reads), 3)) or not str(LiarCase.view(farm).miss).contains("PIM"):
				return "The hint should say how far the readings scatter: %s" % said.line
			if LiarCase.problem(farm.second_state[LiarCase.KEY]) != "":
				return LiarCase.problem(farm.second_state[LiarCase.KEY])
		if not farm.liar_read(HOST).ok or str(_book(farm).miss) != "":
			return "Another reading should be allowed after a miss."
		return _to(farm, "done", "morning")
	)


func test_the_host_checks_every_command() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		walkers.out.clear()
		if farm.liar_take(HOST).ok:
			return "Nothing works from the rover."
		_walk(walkers, LiarCase.AT + Vector2(LiarCase.REACH_M + 1.0, 0.0))
		if farm.liar_take(HOST).ok:
			return "Ballast is out of reach."
		_walk(walkers, LiarCase.AT)
		for said: Dictionary in [farm.liar_count(10, HOST), farm.liar_read(HOST), farm.liar_factor(3.0, HOST), farm.liar_ask(HOST), farm.liar_choose("now", HOST),
				farm.liar_take("nobody"), farm.liar_take(farm.MANAGER_ID)]:
			if said.ok or str(said.line) == "":
				return "Out of turn should be refused in words: %s" % said
		if not farm.liar_take(HOST).ok or farm.liar_take(HOST).ok:
			return "The page is handed over once."
		for lines: int in [-1, LiarCase.LINES + 1, 1 << 40]:
			if farm.liar_count(lines, HOST).ok or int(_book(farm).tries) != 0:
				return "A count off the page is refused and costs nothing: %d" % lines
		if farm.liar_read(HOST).ok or farm.liar_factor(3.0, HOST).ok:
			return "Readings wait for the count."
		farm.liar_count(_counted(farm), HOST)
		if farm.liar_factor(3.0, HOST).ok or farm.liar_ask(HOST).ok:
			return "The answer waits for enough readings."
		for i: int in LiarCase.READS_MAX:
			if not farm.liar_read(HOST).ok:
				return "Reading %d should be allowed." % i
		if farm.liar_read(HOST).ok or (_book(farm).reads as Array).size() != LiarCase.READS_MAX:
			return "The readings stop when the page is full."
		for times: float in [NAN, INF, -INF, 0.0, -3.0, 1.0, 6.5, 3.1, 2.75]:
			if farm.liar_factor(times, HOST).ok or int(_book(farm).tries) != 0:
				return "Only the dial's clicks are answers: %s" % times
		if farm.liar_choose("now", HOST).ok or not farm.liar_factor(_dialled(farm), HOST).ok or farm.liar_choose("now", HOST).ok:
			return "The choice waits until Ballast has owned up."
		farm.liar_ask(HOST)
		for pick: String in ["", "later", "NOW", "never"]:
			if farm.liar_choose(pick, HOST).ok or farm.liar_stage != "owned":
				return "There are two roads only: '%s'" % pick
		FarmCommands.guest = true
		var guests: Dictionary = LiarCase.choose(farm, "now", HOST)
		FarmCommands.guest = false
		return "" if not guests.ok and farm.liar_stage == "owned" and LiarCase.problem(farm.second_state[LiarCase.KEY]) == "" else "A guest decides nothing."
	)


# --- Saves ------------------------------------------------------------------------

func _again(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if farm.farm_dict_problem(saved) != "":
		return farm.farm_dict_problem(saved)
	var state: Dictionary = farm.second_state.duplicate(true)
	var secret: Dictionary = farm.second_secret.duplicate(true)
	farm.farm_from_dict(saved)
	return "" if farm.second_state == state and farm.second_secret == secret else "Something was lost."


func test_every_stage_loads() -> String:
	var seen: Array[String] = []
	for choice: String in LiarCase.CHOICES:
		var why: String = _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
			for stage: String in LiarCase.STAGES:
				var said: String = _to(farm, stage, choice)
				if said == "" and stage == "page":
					farm.liar_count(0, HOST)  # and with a miss on the page
					said = _again(farm)
				if said == "" and farm.liar_stage == "readings":
					for i: int in LiarCase.READS_MIN:
						farm.liar_read(HOST)
						said = _again(farm) if said == "" else said
					farm.liar_factor(LiarCase.TIMES_MAX, HOST)
				said = _again(farm) if said == "" else said
				if said != "":
					return "At '%s' (%s): %s" % [farm.liar_stage, choice, said]
				seen.append(farm.liar_stage)
				farm.update_quests_on_load()
				if farm.liar_stage != seen[-1]:
					return "A load should change nothing at '%s'." % seen[-1]
			return "")
		if why != "":
			return why
	for stage: String in LiarCase.STAGES:
		if stage not in seen:
			return "The test never got to '%s': %s" % [stage, seen]
	return ""


func test_a_farm_from_before_this_quest_loads_and_is_asked() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_part_three_done(farm)
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if (old.second_state as Dictionary).has(LiarCase.KEY) or (old.second_secret as Dictionary).has(LiarCase.KEY):
			return "A farm that hasn't got to it saves nothing of it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != LiarCase.QUEST_ID)
		if farm.farm_dict_problem(old) != "":
			return farm.farm_dict_problem(old)
		farm.farm_from_dict(old)
		farm.update_quests_on_load()
		return "" if LiarCase.open(farm) and farm.liar_stage == "" else "An old farm that is done with Three Rings should be asked."
	, false)


func test_a_page_with_no_secret_comes_up_again() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "found")
		if why != "":
			return why
		farm.second_secret.erase(LiarCase.KEY)
		farm.update_quests_on_load()
		if farm.liar_stage != "" or _phoned(farm, "ballast_again") != 1 or LiarCase.mend(farm):
			return "A page nobody can vouch for should be handed out again, once, and said so."
		if "page" in farm.quest_state[LiarCase.QUEST_ID].steps_done:
			return "The quest should ask for the page again."
		# The same with a farm that was not just loaded: the next command puts it right first.
		why = _to(farm, "readings")
		farm.second_secret.clear()
		if why != "" or farm.liar_read(HOST).ok or farm.liar_stage != "" or not farm.liar_take(HOST).ok:
			return "A reading after the loss should start a fresh page: " + why
		return _to(farm, "done")
	)


func test_what_ballast_owned_up_to_stays_when_the_secret_is_lost() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "owned")
		if why != "":
			return why
		var factor: float = float(_book(farm).factor)
		farm.second_secret.clear()
		farm.update_quests_on_load()
		if farm.liar_stage != "owned" or float(_book(farm).factor) != factor:
			return "What everybody heard should stand."
		why = _to(farm, "done", "morning")
		return why if why != "" else "" if float(_book(farm).factor) == factor else "The number changed."
	)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var why: String = _to(farm, "waiting", "morning")
		if why != "":
			return why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var good: Dictionary = saved.second_state[LiarCase.KEY]
		var long: Array = (good.page as Array) + [12.0]
		var far: Array = (good.page as Array).duplicate()
		far[3] = 13.0
		var moved: Array = (good.page as Array).duplicate()
		moved[0] = 12.0 if absf(float(moved[0]) - 12.0) > LiarCase.STATED_M else 12.05
		for change: Dictionary in [{ "page": [] }, { "page": long }, { "page": far }, { "page": moved }, { "page": "x" }, { "count": 0 }, { "count": 2.5 }, { "count": -1 }, { "count": 21 },
				{ "count": NAN }, { "reads": [] }, { "reads": [NAN] }, { "reads": [12.0, "a"] }, { "reads": (good.reads as Array) + long }, { "times": 0.0 }, { "times": 3.1 },
				{ "times": 99.0 }, { "times": 1.5 }, { "times": INF }, { "factor": 0.0 }, { "factor": 1.0 }, { "factor": 9.0 }, { "factor": NAN }, { "factor": "3" },
				{ "choice": "" }, { "choice": "later" }, { "choice": 1 }, { "day": 0 }, { "day": -2 }, { "day": 1.5 }, { "done": 1 }, { "miss": "because" },
				{ "miss": "count_low" }, { "tries": -1 }, { "tries": 0.5 }, { "tries": INF }, { "choice": "now" }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_state[LiarCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "This should be refused: %s" % change
		for change: Dictionary in [{ "factor": 1.0 }, { "factor": 9.0 }, { "factor": NAN }, { "factor": "x" }, { "page": 0 }, { "page": 1.5 }, { "reads": -4 }, { "reads": [] }, { "more": 1 }]:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_secret[LiarCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "A bad secret should be refused: %s" % change
		for key: String in LiarCase.clean():
			var short: Dictionary = saved.duplicate(true)
			(short.second_state[LiarCase.KEY] as Dictionary).erase(key)
			if farm.farm_dict_problem(short) == "":
				return "A missing '%s' should be refused." % key
		var odd: Dictionary = saved.duplicate(true)
		odd.second_state[LiarCase.KEY] = [1, 2]
		if farm.farm_dict_problem(odd) == "":
			return "A log that is no dictionary should be refused."
		return farm.farm_dict_problem(saved)
	)


func test_no_quests_call_in_the_load() -> String:
	var text: String = FileAccess.get_file_as_string("res://scripts/quest/liar_case.gd")
	return "" if not text.contains("_quests(") and not text.contains("farm_from_dict") else "The load should not offer quests."


# --- Words and the world -----------------------------------------------------------

func test_every_line_named_in_the_scripts_exists() -> String:
	var find := RegEx.create_from_string("(?:LiarCase\\.line|[^_a-z.]line)\\(\"([a-z_0-9]*[a-z0-9])\"")
	var seen: int = 0
	for path: String in ["res://scripts/quest/liar_case.gd", "res://scripts/ui/liar_ui.gd", "res://scripts/world/liar_world.gd", "res://scripts/main_farm.gd"]:
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			if path.ends_with("main_farm.gd") and not hit.get_string(0).begins_with("LiarCase"):
				continue
			seen += 1
			if LiarCase.line(hit.get_string(1)) == "":
				return "%s uses a line that isn't there: %s" % [path, hit.get_string(1)]
	for name: String in LiarCase.MISSES.map(func(miss: String) -> String: return "miss_" + miss) + ["ui_now", "ui_morning", "ui_stays_now", "ui_stays_morning", "board_now", "board_morning"]:
		if LiarCase.line(name) == "":
			return "No line " + name
	for choice: String in LiarCase.CHOICES:
		for key: String in ["%s_ballast", "%s_ondine", "%s_pim", "chosen_%s"]:
			if LiarCase.line(key % choice) == "":
				return "No line " + key % choice
		for day: int in LiarCase.AFTER_LINES:
			if LiarCase.line("after_%s_%d" % [choice, day]).count("%s") != 1:
				return "Ballast should say its give or take every day: %s %d" % [choice, day]
	for key: String in ["npcs/ondine/quests/kindest_liar_offer", "npcs/ondine/quests/kindest_liar_done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", key, "")) == "":
			return "Ondine has no words for " + key
	return "" if seen > 40 else "Only %d lines found." % seen


func test_the_quest_names_the_key_and_the_pad_button() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var device: Controls.Device = Controls.last_device
		var pad: bool = Controls.pad_present_override
		Controls.pad_present_override = true
		var said: Array[String] = []
		for now: Controls.Device in [Controls.Device.KEY, Controls.Device.PAD]:
			Controls.last_device = now
			Controls.reset_shown()
			for row: Dictionary in QuestLog.of(farm, HOST)[QuestLog.OPEN]:
				if row.id == LiarCase.QUEST_ID:
					said.append(QuestLog.step_text(row))
		Controls.last_device = device
		Controls.pad_present_override = pad
		Controls.reset_shown()
		if said.size() != 2 or not said[0].contains("[%s]" % Controls.key_label(&"interact")) or not said[1].contains("[%s]" % Controls.pad_label(&"interact")):
			return "The step should name the key, and the button on a pad: %s" % [said]
		return ""
	)


func test_e_at_ballast_is_the_log_and_the_board_comes_last() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var verbs: Dictionary = {}
		for stage: String in LiarCase.STAGES:
			var why: String = _to(farm, stage, "morning")
			if why != "":
				return why
			var use: Dictionary = LiarCase.use_at(farm.second_state, LiarCase.AT + Vector2(0.5, 0.5))
			if use.get("liar") != "log" or str(use.verb) == "":
				return "E at Ballast should be its log at '%s': %s" % [stage, use]
			verbs[use.verb] = true
			var board: Dictionary = LiarCase.use_at(farm.second_state, LiarCase.BOARD_AT)
			if (board.get("liar") == "board") != (stage == "done"):
				return "The board is there to read once it is up, at '%s': %s" % [stage, board]
			if (LiarCase.next_spot(farm.second_state).is_empty()) != (stage in ["waiting", "done"]):
				return "The hint should point at Ballast while there is something to do there."
		if verbs.size() != 3 or not LiarCase.use_at(farm.second_state, LiarCase.AT + Vector2(9, 0)).is_empty() or not LiarCase.use_at(farm.second_state, Vector2.INF).is_empty():
			return "Three verbs, and nothing from far off: %s" % [verbs.keys()]
		return "" if StationLayout.site_at("quill_ship") == LiarCase.AT else "The map's ship should be where Ballast stands."
	)


func test_the_board_goes_up_at_the_end_and_shows_the_road_taken() -> String:
	var held: Dictionary = GameState.second_state
	var quests: Dictionary = GameState.quest_state
	GameState.quest_state = { LiarCase.QUEST_ID: { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 } }
	var state: Dictionary = LiarCase.clean()
	GameState.second_state = { LiarCase.KEY: state }
	var site: LiarWorld = LiarWorld.build()
	site.refresh()
	var why: String = ""
	var pinned: Node3D = site.find_child("Pinned", true, false)
	var chalked: Node3D = site.find_child("Chalked", true, false)
	if not site.find_children("*", "CollisionObject3D", true, false).is_empty():
		why = "Nothing here should be solid."
	elif site.visible:
		why = "There is no board until it is all out."
	state.merge({ "factor": 3.0, "choice": "morning", "day": 3 }, true)
	site.refresh()
	if why == "" and site.visible:
		why = "No board while Ballast is still practising."
	for choice: String in LiarCase.CHOICES:
		state.merge({ "choice": choice, "done": true }, true)
		site.refresh()
		if why == "" and (not site.visible or pinned.visible != (choice == "now") or chalked.visible != (choice == "morning")):
			why = "The board should show the road taken: " + choice
		if why == "" and not site._label.text.contains(SP811.number(0.06, 3)):
			why = "The board should say the honest give or take: " + site._label.text
	site.free()
	GameState.second_state = held
	GameState.quest_state = quests
	return why


func test_the_map_knows_where_every_step_is() -> String:
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + LiarCase.QUEST_ID, {})
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.get("id") == LiarCase.QUEST_ID:
			for step: Dictionary in row.steps:
				if steps.get(step.id) != "quill_ship":
					return "Step '%s' should be at the ship." % step.id
			return "" if row.gates == { "quest_done": LiarCase.BEFORE } and not (row.rewards as Dictionary).has("credits") else "It follows Three Rings and pays nothing."
	return "The quest is not in the table."
