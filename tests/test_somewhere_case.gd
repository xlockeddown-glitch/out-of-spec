extends "res://tests/coop_net.gd"
## Somewhere to Be (slice 473): the three give or takes, their one total, the Zero Stone, the
## choice, the mornings after and saves.

const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const SEED: int = 473
const TABLE_PATH: String = "res://data/somewhere_to_be.json"
const FONT_PATH: String = "res://assets/fonts/vt323/VT323-Regular.ttf"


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
	if asked:
		_ask_for_it(farm)
		_walk(walkers, SomewhereCase.spot_at("ondine"))
	var result: Variant = body.call(farm, walkers)
	walkers.free()
	farm.free()
	GameClock.elapsed_days = elapsed
	GameClock.morning_waits = waits
	FarmCommands.guest = guest
	SaveGame.farm_open = was_open
	return result if result is String else "The test stopped early."


static func _cave_done(farm: Node) -> void:
	farm.quest_state[SomewhereCase.BEFORE] = { "accepted": 5, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": 5 }


func _ask_for_it(farm: GameStateScript) -> void:
	_cave_done(farm)
	QuestEngine.update(farm, farm.players_present(), true, {}, SomewhereCase.QUESTS)


func _walk(walkers: Node, at: Vector2, who: String = HOST) -> void:
	walkers.stand(who, Vector3(at.x, 0.0, at.y))


static func _book(farm: Node) -> Dictionary:
	return SomewhereCase.of(farm.second_state)


static func _answer() -> float:
	return snappedf(SomewhereCase.total_m(), 0.1)


## The first part nobody has asked about yet.
static func _missing(farm: Node) -> String:
	for part: String in SomewhereCase.PARTS:
		if part not in _book(farm).heard:
			return part
	return ""


## Plays up to `stage`, the right way every time. "" or what went wrong.
func _to(farm: GameStateScript, walkers: Node, stage: String, choice: String = "go") -> String:
	var order: Array[String] = SomewhereCase.STAGES
	while order.find(farm.somewhere_stage) < order.find(stage):
		var said: Dictionary
		_walk(walkers, SomewhereCase.spot_at("ondine"))
		match farm.somewhere_stage:
			"":
				said = farm.somewhere_talk(HOST)
			"talked":
				var part: String = _missing(farm)
				_walk(walkers, SomewhereCase.spot_at(SomewhereCase.WHO[part]))
				said = farm.somewhere_collect(part, HOST)
			"budget":
				said = farm.somewhere_total(_answer(), HOST)
			"answered":
				said = farm.somewhere_improve("stars", HOST)
			"stone":
				_walk(walkers, SomewhereCase.STONE_AT)
				said = farm.somewhere_stone(HOST)
			"choice":
				said = farm.somewhere_choose(choice, HOST)
			_:
				GameClock.elapsed_days += 1.0
				said = { "ok": SomewhereCase.dawn(farm, GameClock.get_day_index()), "line": "no dawn" }
		if not said.ok:
			return "At '%s': %s" % [farm.somewhere_stage, said.line]
		if SomewhereCase.problem(farm.second_state[SomewhereCase.KEY]) != "":
			return "At '%s' the farm is not sound: %s" % [farm.somewhere_stage, SomewhereCase.problem(farm.second_state[SomewhereCase.KEY])]
	return ""


func _phoned(farm: GameStateScript, key: String) -> int:
	var want: String = PlayerText.clean(SomewhereCase.line(key)).get_slice("%s", 0)
	return farm.phone_log.filter(func(entry: Variant) -> bool: return str(entry).contains(want)).size()


static func _came(farm: GameStateScript, choice: String) -> int:
	var count: int = 0
	for index: int in SomewhereCase.AFTER_LINES:
		var want: String = PlayerText.clean(SomewhereCase.line("%s_day_%d" % [choice, index]))
		count += farm.phone_log.filter(func(entry: Variant) -> bool: return str(entry).contains(want)).size()
	return count


# --- The numbers ------------------------------------------------------------------

func test_the_three_make_one_by_root_of_squares() -> String:
	if not is_equal_approx(SomewhereCase.clock_s(), snappedf(SecondCase.expanded_s(SecondCase.TICKS), 0.01)):
		return "The plate should keep the give or take published on the ship's console."
	if not is_equal_approx(SomewhereCase.clock_m(), 2.4) or absf(SomewhereCase.total_m() - sqrt(25.0 + 5.76 + 0.49)) > 0.0001:
		return "The clock is 2.4 m and the total the root of the squares: %s %s" % [SomewhereCase.clock_m(), SomewhereCase.total_m()]
	if SP811.number(SomewhereCase.total_m(), 1) != "5.6" or SP811.number(SomewhereCase.total_without("tape"), 1) != "5.5":
		return "5.6 m, and 5.5 m with a perfect tape."
	if SP811.number(SomewhereCase.fourfold_total(), 1) != "3.5":
		return "Four times the sights should bring it to about 3.5 m."
	for good: float in [5.5, 5.6]:
		if not SomewhereCase.answer_ok(good):
			return "%s is within 0.1 m." % good
	for bad: float in [5.0, 5.4, 5.7, 8.1, 2.7]:
		if SomewhereCase.answer_ok(bad):
			return "%s is not the total." % bad
	return ""


func test_each_slip_gets_its_own_hint() -> String:
	var line: Callable = SomewhereCase.line
	var want: Dictionary = {
		8.1: line.call("hint_add") % ["5.0", "2.4", "0.7", "8.1"],
		5.0: line.call("hint_biggest") % ["5.0", "2.4", "0.7"],
		2.7: line.call("hint_average") % "2.7",
		sqrt(25.0 + 0.0001 + 0.49): line.call("hint_seconds") % ["0.010", "240", "2.4"],
		5.1: line.call("hint_seconds") % ["0.010", "240", "2.4"],
		5.7: line.call("hint_seconds") % ["0.010", "240", "2.4"],
		3.0: line.call("hint_total") % ["5.0", "2.4", "0.7"],
	}
	for value: float in want:
		var said: String = SomewhereCase.wrong_hint(value)
		if said != want[value] or said.contains("%") or said.contains("5.6"):
			return "%s should get its own hint, without the answer: %s" % [value, said]
	if not SomewhereCase.row_line("clock").contains("240") or not SomewhereCase.row_line("clock").contains("0.010"):
		return "The clock's row should show its seconds and the ground's speed."
	for part: String in ["clock", "tape"]:
		if not SomewhereCase.improve_line(part).contains(SP811.number(SomewhereCase.total_without(part), 1)):
			return "A wrong pick should say what the total would be with it perfect: " + part
	return "" if SomewhereCase.improve_line("stars").contains("3.5") else "The right pick should say 3.5 m."


# --- Playing it -------------------------------------------------------------------

func test_the_offer_waits_for_the_singing_cave() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		QuestEngine.update(farm, farm.players_present(), true, {}, SomewhereCase.QUESTS)
		_walk(walkers, SomewhereCase.spot_at("ondine"))
		if SomewhereCase.open(farm) or farm.somewhere_talk(HOST).ok or farm.second_state.has(SomewhereCase.KEY):
			return "Nothing should happen before the cave."
		_ask_for_it(farm)
		return "" if SomewhereCase.open(farm) else "Ondine should ask once the cave is done."
	, false)


func _through(choice: String) -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var credits: float = farm.credits
		var why: String = _to(farm, walkers, "waiting", choice)
		if why != "":
			return why
		if int(farm.quest_state[SomewhereCase.QUEST_ID].done) >= 0:
			return "It ends the next morning, not today."
		if SomewhereCase.dawn(farm, GameClock.get_day_index()):
			return "A dawn on the day of the choice is not the morning."
		_walk(walkers, SomewhereCase.spot_at("ondine"))
		if farm.somewhere_choose("go", HOST).ok or farm.somewhere_choose("stay", HOST).ok:
			return "The choice is made once."
		why = _to(farm, walkers, "done", choice)
		if why != "":
			return why
		if int(farm.quest_state[SomewhereCase.QUEST_ID].done) < 0 or str(_book(farm).choice) != choice:
			return "The quest should be done: %s" % farm.somewhere_stage
		if farm.credits != credits:
			return "Neither way pays."
		return SomewhereCase.problem(farm.second_state[SomewhereCase.KEY])
	)


func test_host_goes() -> String:
	return _through("go")


func test_host_stays() -> String:
	return _through("stay")


func test_the_give_or_takes_come_in_any_order() -> String:
	for order: Array in [["tape", "stars", "clock"], ["clock", "tape", "stars"]]:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			farm.somewhere_talk(HOST)
			for part: String in order:
				_walk(walkers, SomewhereCase.spot_at(SomewhereCase.WHO[part]))
				var said: Dictionary = farm.somewhere_collect(part, HOST)
				if not said.ok or str(said.line) != SomewhereCase.part_line(part) or farm.somewhere_collect(part, HOST).ok:
					return "Each is given once: %s %s" % [part, said]
			return "" if farm.somewhere_stage == "budget" else "All three should open the budget.")
		if why != "":
			return why
	return ""


func test_a_wrong_answer_costs_time_and_nothing_else() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "budget")
		if why != "":
			return why
		_walk(walkers, SomewhereCase.spot_at("ondine"))
		for value: float in [8.1, 5.0, 2.7, 5.1]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.somewhere_total(value, HOST)
			var hours: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			if not said.ok or str(said.line) != SomewhereCase.wrong_hint(value) or farm.somewhere_stage != "budget":
				return "A wrong total should get a hint: %s" % said
			if absf(hours - LiarCase.WRONG_HOURS) > 0.001:
				return "A wrong total should cost a little time: %.2f h" % hours
		why = _to(farm, walkers, "answered")
		if why != "":
			return why
		for part: String in ["tape", "clock"]:
			var before: float = GameClock.elapsed_days
			var said: Dictionary = farm.somewhere_improve(part, HOST)
			if not said.ok or str(said.line) != SomewhereCase.improve_line(part) or farm.somewhere_stage != "answered" or GameClock.elapsed_days <= before:
				return "A wrong pick should say what it would be, and cost a little time: %s" % said
		return _to(farm, walkers, "done")
	)


func test_refusals_cost_nothing_and_say_why() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		for stage: String in ["", "talked", "budget", "answered", "stone", "choice"]:
			var why: String = _to(farm, walkers, stage)
			if why != "":
				return why
			var state: Dictionary = farm.second_state.duplicate(true)
			var before: float = GameClock.elapsed_days
			var refused: Array = []
			# From the rover, from far off, out of turn, and by nobody.
			walkers.out.clear()
			refused.append(farm.somewhere_talk(HOST))
			_walk(walkers, SomewhereCase.spot_at("ondine") + Vector2(30.0, 30.0))
			refused.append_array([farm.somewhere_talk(HOST), farm.somewhere_collect("stars", HOST), farm.somewhere_total(_answer(), HOST),
				farm.somewhere_improve("stars", HOST), farm.somewhere_stone(HOST), farm.somewhere_choose("go", HOST),
				farm.somewhere_talk("nobody"), farm.somewhere_talk(farm.MANAGER_ID)])
			_walk(walkers, SomewhereCase.spot_at("ondine"))
			if stage != "":
				refused.append(farm.somewhere_talk(HOST))
			if stage != "stone":
				refused.append(farm.somewhere_stone(HOST))
			refused.append(farm.somewhere_collect("moon", HOST))
			for value: float in [NAN, INF, -INF, 0.0, -5.6, SomewhereCase.ANSWER_MOST_M + 1.0]:
				refused.append(farm.somewhere_total(value, HOST))
			refused.append(farm.somewhere_improve("luck", HOST))
			refused.append(farm.somewhere_choose("later", HOST))
			FarmCommands.guest = true
			refused.append(SomewhereCase.talk(farm, HOST))
			refused.append(SomewhereCase.choose(farm, "go", HOST))
			FarmCommands.guest = false
			for said: Dictionary in refused:
				if said.ok or str(said.line) == "":
					return "Should be refused in words at '%s': %s" % [stage, said]
			if farm.second_state != state or GameClock.elapsed_days != before:
				return "A refusal should cost nothing at '%s'." % stage
		return ""
	)


func test_the_morning_comes_with_a_load_too() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "waiting")
		if why != "":
			return why
		FarmCommands.guest = true
		var guest_advanced := SomewhereCase.dawn(farm, GameClock.get_day_index() + 3)
		FarmCommands.guest = false
		if guest_advanced or farm.somewhere_stage != "waiting":
			return "A guest cannot settle the choice or send a letter."
		farm.update_quests_on_load()
		if farm.somewhere_stage != "waiting":
			return "A load on the same day is not the morning."
		GameClock.elapsed_days += 1.0
		farm.update_quests_on_load()
		return "" if farm.somewhere_stage == "done" else "A farm opened the next day should be done."
	)


func test_a_line_every_third_morning_eight_in_all() -> String:
	for choice: String in SomewhereCase.CHOICES:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			var said: String = _to(farm, walkers, "waiting", choice)
			if said != "":
				return said
			var start: float = GameClock.elapsed_days
			var day: int = GameClock.get_day_index()
			# The phone only retains the last forty messages, including unrelated dispatches.
			var all: Array[String] = []
			var expected: Array[String] = []
			var received: Array[String] = []
			for branch: String in SomewhereCase.CHOICES:
				for i: int in 8:
					var note: String = SomewhereCase.line("%s_day_%d" % [branch, i])
					if note.is_empty() or note in all or "%" in note:
						return "Missing, duplicate or unformatted phone line: " + note
					all.append(note)
					if branch == choice:
						expected.append(note)
			farm.phone_message.connect(func(text: String) -> void:
				if text in all:
					received.append(text))
			for after: int in range(1, 34):
				GameClock.elapsed_days = start + after
				if after <= 3:
					farm._on_day_started(day + after)
				else:
					SomewhereCase.dawn(farm, day + after)
				if SomewhereCase.dawn(farm, day + after):
					return "A second look at dawn posted something twice."
				var due: int = mini(8, floori(after / 3.0))
				if received != expected.slice(0, due) or int(_book(farm).delivered) != due:
					return "%s: %d days after, %d lines should have come, got %s." % [choice, after, due, received]
				if SomewhereCase.kept_lines(farm.second_state) != received or farm.somewhere_stage != "done":
					return "What came should be kept by the ship after the quest ends."
			return SomewhereCase.problem(farm.second_state[SomewhereCase.KEY]))
		if why != "":
			return why
	return ""


func test_lines_owed_come_once_after_a_load() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "waiting", "stay")
		if why != "":
			return why
		GameClock.elapsed_days += 12.0
		farm.update_quests_on_load()
		if _came(farm, "stay") != 4 or _phoned(farm, "stay_day_0") != 1:
			return "Twelve days on, four lines, once each: %d" % _came(farm, "stay")
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		why = farm.farm_from_dict(saved)
		if why != "":
			return why
		farm.update_quests_on_load()
		if _came(farm, "stay") != 4 or int(_book(farm).delivered) != 4:
			return "A load should not send them again: %d" % _came(farm, "stay")
		GameClock.elapsed_days += 15.0
		farm.update_quests_on_load()
		for note: String in SomewhereCase.kept_lines(farm.second_state):
			if farm.phone_log.count(note) != 1:
				return "Expected exactly one copy of " + note
		return "" if _came(farm, "stay") == 8 else "The remaining four should follow after a reload."
	)


# --- Saves ------------------------------------------------------------------------

func _again(farm: GameStateScript) -> String:
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	if farm.farm_dict_problem(saved) != "":
		return farm.farm_dict_problem(saved)
	var state: Dictionary = farm.second_state.duplicate(true)
	farm.farm_from_dict(saved)
	return "" if farm.second_state == state else "Something was lost."


func test_every_stage_loads() -> String:
	for choice: String in SomewhereCase.CHOICES:
		var why: String = _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
			for stage: String in SomewhereCase.STAGES:
				var said: String = _to(farm, walkers, stage, choice)
				said = _again(farm) if said == "" else said
				if said == "":
					farm.update_quests_on_load()
					if farm.somewhere_stage != stage:
						said = "A load should change nothing."
				if said != "":
					return "At '%s' (%s): %s" % [stage, choice, said]
			return "")
		if why != "":
			return why
	return ""


func test_a_farm_from_before_this_quest_loads_and_is_asked() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		_cave_done(farm)
		var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if (old.second_state as Dictionary).has(SomewhereCase.KEY):
			return "A farm that hasn't got to it saves nothing of it."
		old["quests_known"] = QuestEngine.all_ids().filter(func(id: String) -> bool: return id != SomewhereCase.QUEST_ID)
		if farm.farm_dict_problem(old) != "":
			return farm.farm_dict_problem(old)
		var why: String = farm.farm_from_dict(old)
		if why != "" or SomewhereCase.open(farm):
			return "Loading alone must not offer a quest: " + why
		var previous: Dictionary = farm.quest_state.duplicate(true)
		var second: Dictionary = farm.second_state.duplicate(true)
		farm.update_quests_on_load()
		var other: Dictionary = farm.quest_state.duplicate(true)
		other.erase(SomewhereCase.QUEST_ID)
		if previous != other or second != farm.second_state:
			return "Offering the new quest changed the old story."
		return "" if SomewhereCase.open(farm) and farm.somewhere_stage == "" else "An old farm done with the cave should be asked."
	, false)


func test_bad_saves_are_refused() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		var why: String = _to(farm, walkers, "done")
		if why != "":
			return why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var changes: Array = [{ "talked": 1 }, { "talked": false }, { "heard": "x" }, { "heard": [] }, { "heard": ["stars", "stars", "clock"] },
			{ "heard": ["stars", "clock", "moon"] }, { "heard": ["stars", "clock", "tape", "tape"] }, { "answer": 8.1 }, { "answer": NAN }, { "answer": INF },
			{ "answer": "5.6" }, { "answer": 0.0 }, { "improve": "tape" }, { "improve": "" }, { "stone": false }, { "stone": 1 }, { "choice": "later" },
			{ "choice": "" }, { "choice": 1 }, { "day": 0 }, { "day": -1 }, { "day": 1.5 }, { "day": INF }, { "done": 1 }, { "done": false, "delivered": 1 },
			{ "delivered": 9 }, { "delivered": -1 }, { "delivered": 0.5 }, { "more": 1 }]
		for change: Dictionary in changes:
			var bad: Dictionary = saved.duplicate(true)
			(bad.second_state[SomewhereCase.KEY] as Dictionary).merge(change, true)
			if farm.farm_dict_problem(bad) == "":
				return "This should be refused: %s" % change
		for key: String in SomewhereCase.clean():
			var short: Dictionary = saved.duplicate(true)
			(short.second_state[SomewhereCase.KEY] as Dictionary).erase(key)
			if farm.farm_dict_problem(short) == "":
				return "A missing '%s' should be refused." % key
		var odd: Dictionary = saved.duplicate(true)
		odd.second_state[SomewhereCase.KEY] = [1, 2]
		if farm.farm_dict_problem(odd) == "":
			return "A book that is no dictionary should be refused."
		return farm.farm_dict_problem(saved)
	)


# --- The ground -------------------------------------------------------------------

## The stone's ground is kept: nothing else is on it, nothing can be dug or built there, and a
## walker gets to it from the datum.
func test_the_stone_stands_on_clear_ground() -> String:
	var at: Vector2 = SomewhereCase.STONE_AT
	var ground: Rect2 = SomewhereCase.stone_footprint()
	for spot: Vector2 in [StarCase.DATUM_STAND, StarCase.SIGN_AT]:
		if ground.grow(0.8).has_point(spot):
			return "The stone crowds what stands at %s." % spot
	var fixed: Dictionary[Vector2i, String] = LayoutSweep.lane_context()["fixed"]
	var goal: Vector2i = Terrain.cell_at(at)
	if fixed.has(goal) or Terrain.is_near_water(goal):
		return "Something is in the stone's way at %s: %s" % [goal, fixed.get(goal, "water")]
	var reached := LayoutSweep._reachable(fixed)
	if not LayoutSweep._has_approach(reached, at):
		return "No rover approach to the Zero Stone."
	for world_seed: int in [0, 1, SEED, 2043]:
		for foot: Rect2 in FrostDressing.feature_footprints(world_seed).values():
			if ground.intersects(foot):
				return "The stone shares its ground with a frost feature on seed %d." % world_seed
		if not BigScatter.keep_clear(world_seed).has(goal):
			return "A boulder can stand where the clock belongs."
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	var said: String = farm.dig_problem(goal)
	var cell3 := Vector3i(goal.x, 0, goal.y)
	var refusals: Array = [farm.preview_structure(cell3, "fence", 0), farm.place_structure(cell3, "fence", 0),
		farm.place_stone(cell3, StonePieces.PAD), Terrain.dig_problem(goal, {}, SEED, {}, true)]
	farm.free()
	if refusals.count(said) != refusals.size():
		return "The stone must also prevent fences, paving and drilling: %s" % [refusals]
	if not QuillShip.covers(at) or said != QuillShip.dig_refusal(goal) or said != SomewhereCase.line("stone_dig_refusal"):
		return "Nothing should be dug under the stone, and the refusal should name it: " + said
	var from: Vector2i = Terrain.cell_at(SecondCase.DATUM + Vector2(1.5, 1.5))
	var queue: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = { from: true }
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		if cell == goal:
			return ""
		for by: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + by
			if seen.has(next) or fixed.has(next) or Terrain.is_near_water(next) \
					or Vector2(next - goal).length() * Terrain.CELL_M > 14.0:
				continue
			seen[next] = true
			queue.append(next)
	return "No way on foot from the datum to the stone."


func test_the_stone_returns_existing_builds_once() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var here := Terrain.cell_at(SomewhereCase.STONE_AT)
		var elsewhere := Terrain.cell_at(StarCase.DATUM_STAND)
		farm.stone_pieces[here] = StonePieces.WALL
		farm.stone_pieces[elsewhere] = StonePieces.WALL
		var before: int = farm.stone
		if RiverSave.settle(farm) != 1 or farm.stone_pieces.has(here) or not farm.stone_pieces.has(elsewhere):
			return "Only what used to stand on the stone's ground should come up."
		if RiverSave.settle(farm) != 0 or farm.stone != before + StonePieces.cost(StonePieces.WALL):
			return "A former wall should be refunded exactly once."
		return ""
	)


## The same farm with a hole, a paid light post and a parked rover on the stone's ground (as at the
## ship, test_quill_site): the ground is cleared, paid back and told about, all of it once.
func test_an_old_farm_that_built_on_the_stones_ground_gets_it_all_back() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		(Engine.get_main_loop() as SceneTree).root.add_child(farm)
		farm.set_world_seed(SEED)  # joining the tree draws a seed of its own
		var post: Vector2i = Terrain.cell_at(SomewhereCase.STONE_AT)
		var hole: Vector2i = post
		for side: Vector2i in Terrain.neighbors(post):
			if QuillShip.on_stone(side):
				hole = side
		if hole == post:
			return "The stone's ground should be more than one cell."
		var outside: Vector2i = Terrain.cell_at(SomewhereCase.STONE_AT + Vector2(-12, 0))
		farm.dug[hole] = 1
		farm.dug[outside] = 1
		farm.structures[post] = { "kind": "light_post", "rot": 0, "wear": 0 }
		farm.stone = 5
		var cost: Dictionary = Structures.cost_of("light_post")
		var stone: int = farm.stone + int(cost.get("stone", 0))
		var credits: int = farm.credits + int(cost.get("credits", 0))
		if stone == farm.stone and credits == farm.credits:
			return "The test needs a structure that costs something."
		var parked := Transform3D(Basis.IDENTITY, Vector3(SomewhereCase.STONE_AT.x, 0, SomewhereCase.STONE_AT.y))
		farm.rover_transforms[farm.ROVER] = parked
		var phoned: int = farm.phone_count
		var settled: int = RiverSave.settle(farm)
		if settled != 2 or farm.dug.has(hole) or farm.structures.has(post):
			return "The hole and the post should go: %d settled." % settled
		if farm.stone != stone or farm.credits != credits:
			return "The post should be paid back: %d stone and %d credits, not %d and %d." % [farm.stone, farm.credits, stone, credits]
		if not farm.dug.has(outside):
			return "A hole off the stone's ground is none of our business."
		if farm.rover_transforms[farm.ROVER] != parked:
			return "A rover may stay parked there."
		var told: String = SomewhereCase.line("stone_settle_phone")
		if farm.phone_count != phoned + 1 or farm.phone_log.count(told) != 1:
			return "One message should say so: %d came." % (farm.phone_count - phoned)
		if RiverSave.settle(farm) != 0 or farm.stone != stone or farm.credits != credits:
			return "A second load should pay nothing back again."
		if farm.phone_count != phoned + 1 or farm.phone_log.count(told) != 1:
			return "A second load should post no second message."
		return "" if farm.rover_transforms[farm.ROVER] == parked else "A second load should leave the rover too."
	)


## The flat ground the shapes under `node` take, in world meters.
static func _flat(node: Node3D) -> Rect2:
	var out := Rect2()
	var first: bool = true
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var to_world: Transform3D = mesh.transform
		var up: Node = mesh.get_parent()
		while up is Node3D:
			to_world = (up as Node3D).transform * to_world
			up = up.get_parent()
		var box: AABB = to_world * mesh.get_aabb()
		var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = flat if first else out.merge(flat)
		first = false
	return out


func test_what_stays_by_the_ship_overlaps_nothing() -> String:
	var kept := QuillShip.footprint()
	var site: SomewhereWorld = SomewhereWorld.build()
	var why: String = ""
	var hull_m: float = Vector2(QuillShip.SHIP_SIZE.x, QuillShip.SHIP_SIZE.z).length() / 2.0
	var places: Dictionary = { "hull": [SecondCase.LANDING, hull_m], "board": [LiarCase.BOARD_AT, 1.0], "Nana": [EchoCase.NANA_AT, 1.0],
		"radio": [NanaCase.RADIO_AT, 0.6], "star stand": [StarCase.SHIP_STAND, 1.0], "west side": [SecondCase.LANDING + Vector2(-3.1, 3.5), 2.0] }
	for who: String in SecondCase.SPOTS:
		places[who] = [SecondCase.spot(who), 0.6]
	for node_name: String in ["TradeRoute", "MapRoom"]:
		var ground: Rect2 = _flat(site.find_child(node_name, true, false))
		if not kept.encloses(ground):
			why = "%s leaves the ship's kept ground: %s" % [node_name, ground]
		for place: String in places:
			var spot: Vector2 = places[place][0]
			var near := Vector2(clampf(spot.x, ground.position.x, ground.end.x), clampf(spot.y, ground.position.y, ground.end.y))
			if near.distance_to(spot) < float(places[place][1]):
				why = "%s overlaps the %s: %s" % [node_name, place, ground]
	var stone: Rect2 = _flat(site.find_child("ZeroStone", true, false))
	if why == "" and not SomewhereCase.stone_footprint().grow(0.05).encloses(stone):
		why = "The stone spills off its own ground: %s" % stone
	site.free()
	return why


func test_the_stone_and_what_stays_show_when_they_should() -> String:
	var held: Dictionary = GameState.second_state
	var quests: Dictionary = GameState.quest_state
	GameState.quest_state = { SomewhereCase.QUEST_ID: { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 } }
	var state: Dictionary = SomewhereCase.clean()
	GameState.second_state = { SomewhereCase.KEY: state }
	var site: SomewhereWorld = SomewhereWorld.build()
	var stone: Node3D = site.find_child("ZeroStone", true, false)
	var go: Node3D = site.find_child("TradeRoute", true, false)
	var stay: Node3D = site.find_child("MapRoom", true, false)
	var why: String = ""
	if not site.find_children("*", "CollisionObject3D", true, false).is_empty():
		why = "Nothing here should be solid."
	elif stone.visible or go.visible or stay.visible:
		why = "Nothing stands before the stone is set."
	var numbers: Label3D = site.find_child("Numbers", true, false)
	if why == "" and (not numbers.text.contains("± 5.6 m") or not numbers.text.contains("± 0.010 s")):
		why = "The plate should carry both give or takes: " + numbers.text
	var hour: Node3D = site.find_child("HourHand", true, false)
	var minute: Node3D = site.find_child("MinuteHand", true, false)
	site.set_hands(3.0)
	var at_three: Array = [hour.rotation.z, minute.rotation.z]
	site.set_hands(3.5)
	if why == "" and (is_equal_approx(hour.rotation.z, at_three[0]) or is_equal_approx(minute.rotation.z, at_three[1])):
		why = "Both hands should move with the time."
	state.stone = true
	(Engine.get_main_loop() as SceneTree).root.add_child(site)
	var elapsed: float = GameClock.elapsed_days
	var guest: bool = FarmCommands.guest
	FarmCommands.guest = true
	var before_tick: float = minute.rotation.z
	GameClock.elapsed_days += 0.25 / GameClock.HOURS_PER_DAY
	GameClock.guest_time_shown.emit()
	if why == "" and is_equal_approx(before_tick, minute.rotation.z):
		why = "A guest's clock hands should move without day_started."
	GameClock.elapsed_days = elapsed
	FarmCommands.guest = guest
	if why == "" and (not stone.visible or go.visible or stay.visible):
		why = "The stone stands as soon as it is set."
	for choice: String in SomewhereCase.CHOICES:
		state.merge({ "choice": choice, "day": 3, "done": false, "delivered": 0 }, true)
		site.refresh()
		if why == "" and (go.visible or stay.visible):
			why = "Nothing by the ship until the morning."
		state.merge({ "done": true, "delivered": 3 }, true)
		site.refresh()
		if why == "" and (not stone.visible or go.visible != (choice == "go") or stay.visible != (choice == "stay")):
			why = "The ship should show the road taken: " + choice
		var shelf: Array = go.find_children("Find*", "Node3D", false, false).filter(func(node: Node3D) -> bool: return node.visible)
		if why == "" and shelf.size() != 3:
			why = "Three finds should be on the shelf: %d" % shelf.size()
	site.free()
	GameState.second_state = held
	GameState.quest_state = quests
	return why


# --- Words ------------------------------------------------------------------------

func test_every_line_named_in_the_scripts_exists() -> String:
	var find := RegEx.create_from_string("(?:SomewhereCase\\.line|[^_a-zA-Z.]line)\\(\"([a-z_0-9]*[a-z0-9])\"")
	var seen: int = 0
	for path: String in ["res://scripts/quest/somewhere_case.gd", "res://scripts/ui/somewhere_ui.gd", "res://scripts/world/somewhere_world.gd", "res://scripts/main_farm.gd", "res://scripts/world/river_save.gd", "res://scripts/world/quill_ship.gd"]:
		for hit: RegExMatch in find.search_all(FileAccess.get_file_as_string(path)):
			if not path.contains("somewhere") and not hit.get_string(0).begins_with("SomewhereCase"):
				continue
			seen += 1
			if SomewhereCase.line(hit.get_string(1)) == "":
				return "%s uses a line that isn't there: %s" % [path, hit.get_string(1)]
	var named: Array[String] = ["row_stars", "row_clock", "row_tape", "chosen_go", "chosen_stay", "verb_keep_go", "verb_keep_stay", "verb_read", "verb_waiting"]
	for part: String in SomewhereCase.PARTS:
		named.append_array(["part_" + part, "verb_part_" + part, "name_" + str(SomewhereCase.WHO[part])])
	for spot: String in ["ondine", "ballast", "pim", "stone", "keep"]:
		named.append("too_far_" + spot)
	for choice: String in SomewhereCase.CHOICES:
		for day: int in SomewhereCase.AFTER_LINES:
			named.append("%s_day_%d" % [choice, day])
	for key: String in named:
		if SomewhereCase.line(key) == "":
			return "No line " + key
	for key: String in ["npcs/ondine/quests/somewhere_to_be_offer", "npcs/ondine/quests/somewhere_to_be_done"]:
		if str(DataManager.get_value(&"dialogue_dispatches", key, "")) == "":
			return "Ondine has no words for " + key
	return "" if seen > 30 else "Only %d lines found." % seen


func test_the_words_are_in_the_screen_font_and_american() -> String:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
	if not str(table.get("_note", "")).contains("[PLACEHOLDER]"):
		return "The table should say its numbers are placeholders."
	var font: Font = load(FONT_PATH)
	for key: String in table:
		if key.begins_with("_") or key == "budget":
			continue
		if str(table[key]).contains(PlayerText.TAG):
			return "Still a draft: " + key
		if str(table[key]).strip_edges() == "":
			return "An empty line: " + key
		var text: String = SomewhereCase.line(key).replace("\n", "")
		for i: int in text.length():
			if not font.has_char(text.unicode_at(i)):
				return "'%s' has a character the screen font lacks: %s" % [key, text[i]]
		if text.contains("metre") or text.contains("colour"):
			return "American spelling in '%s'." % key
	return ""


func test_the_quest_pays_no_credits_and_knows_its_places() -> String:
	var steps: Dictionary = DataManager.get_value(&"quest_places", "steps/" + SomewhereCase.QUEST_ID, {})
	for row: Dictionary in DataManager.get_value(&"quests", "quests", []):
		if row.get("id") != SomewhereCase.QUEST_ID:
			continue
		for step: Dictionary in row.steps:
			if steps.get(step.id) != ("colony_datum" if step.id == "stone" else "quill_ship"):
				return "Step '%s' has the wrong place." % step.id
		var rewards: Dictionary = row.rewards
		if row.gates != { "quest_done": SomewhereCase.BEFORE } or rewards.has("credits") or int(rewards.quest_points) != 1 or int(rewards.lab_xp) != 80:
			return "It follows the cave, pays no credits, one point and 80 lab XP: %s" % rewards
		return ""
	return "The quest is not in the table."


# --- What stands on the ground (slice 651) -----------------------------------------------------

const Sites: GDScript = preload("res://tests/test_star_case.gd")


func test_the_stone_and_what_stays_stand_on_the_ground() -> String:
	var why: String = ""
	for choice: String in SomewhereCase.CHOICES:
		var state: Dictionary = SomewhereCase.clean()
		state.merge({ "stone": true, "done": true, "choice": choice, "delivered": 3 }, true)
		if why != "":
			break
		why = Sites.in_story([SomewhereCase.QUEST_ID] as Array[String], { SomewhereCase.KEY: state }, func() -> String:
			var site: SomewhereWorld = SomewhereWorld.build()
			var again: SomewhereWorld = SomewhereWorld.build()
			var wrong: String = Sites.same_again(site, again)
			again.free()
			for row: Array in [[site._stone, SomewhereCase.STONE_AT, Vector2(0.86, 0.86)], [site._go, SomewhereCase.KEEP_AT, Vector2(1.06, 0.86)], [site._stay, SomewhereCase.KEEP_AT, Vector2(1.15, 0.88)]]:
				if wrong == "":
					wrong = Sites.stands_at(row[0], row[1], row[2])
				var use: Dictionary = SomewhereCase.use_at(GameState.second_state, Vector2((row[0] as Node3D).position.x, (row[0] as Node3D).position.z))
				if wrong == "" and Vector2(use.get("at", Vector2.INF)).distance_to(row[1]) > 0.01:
					wrong = "E at %s should use it: %s" % [(row[0] as Node3D).name, use]
			site.free()
			return wrong
		)
	return why


func test_the_liars_board_stands_on_the_ground() -> String:
	var why: String = ""
	for choice: String in LiarCase.CHOICES:
		var state: Dictionary = LiarCase.clean()
		state.merge({ "done": true, "choice": choice }, true)
		if why != "":
			break
		why = Sites.in_story([LiarCase.QUEST_ID] as Array[String], { LiarCase.KEY: state }, func() -> String:
			var site: LiarWorld = LiarWorld.build()
			var again: LiarWorld = LiarWorld.build()
			var wrong: String = Sites.same_again(site, again)
			again.free()
			var piece: Node3D = site.get_node("Board")
			if wrong == "":
				wrong = Sites.stands_at(piece, LiarCase.BOARD_AT, Vector2(1.5, 1.0))
			if wrong == "" and LiarCase.use_at(GameState.second_state, Vector2(piece.position.x, piece.position.z)).get("liar") != "board":
				wrong = "E at the board should read it."
			site.free()
			return wrong
		)
	return why
