extends RefCounted
## A line of your own, and the Standard-Bearer (SpiderLine): how thread is passed on, what a
## reading can and can't say, the guard-banded call, the cards, saves, co-op and the quest.

const Tank: GDScript = preload("res://tests/test_pairing.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const GUEST: String = "player_2"
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const QUEST: String = "standard_bearer"

var _tank: Tank = Tank.new()


# --- Setup -------------------------------------------------------------------------

func _with_farm(body: Callable) -> String:
	return _tank._with_farm(func(farm: GameStateScript) -> String:
		farm.line_secret = { "salt": 4590, "t": {} }
		return body.call(farm))


## Starts a pairing with the instruments freshly calibrated, as a careful keeper would.
func _begin(farm: GameStateScript, mother: String = CURLY) -> String:
	var today: int = GameClock.get_day_index()
	for id: String in farm.standard_ids():
		farm.get_sensor(id).cal_due_day = today + 60
		farm.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": today + 60 }
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		if not farm.calibrate(id, HOST).get("traceable", false):
			return "Setup: the %s must calibrate." % id
	return _tank._start(farm, mother)


## One pairing of `mother` from start to hatch: "" or why it did not start.
func _clutch(farm: GameStateScript, mother: String = CURLY) -> String:
	var slings: int = Pairing.sling_count(farm)
	var why: String = _begin(farm, mother)
	if why != "":
		return why
	_tank._pass(farm, Pairing.num("hatch_days") + 0.01, 6)
	return "" if farm.pairing_state["stage"] == "" and Pairing.sling_count(farm) > slings else "The clutch should have hatched: %s." % [farm.pairing_state]


## Waits until the youngest are grown and the mother has rested.
func _grow(farm: GameStateScript) -> void:
	_tank._pass(farm, SpiderLine.num("grow_days") + 0.01, 4)


## Readings on every grown card that has too few. "" or what was refused.
func _measure_all(farm: GameStateScript, readings: int = 5) -> String:
	for id: int in SpiderLine.grown(farm.line_state, GameClock.elapsed_days):
		while int(SpiderLine.card(farm.line_state, id)["n"]) < readings:
			var said: Dictionary = farm.line_measure(id, 5)
			if not said.ok and GameClock.morning_waits:
				_tank._pass(farm, 0.5)
			elif not said.ok:
				return str(said.line)
	return ""


## The grown female and male of the newest generation that read nearest the middle.
func _best_pair(farm: GameStateScript) -> Array[int]:
	var out: Array[int] = []
	var state: Dictionary = farm.line_state
	for sex: String in [SpiderLine.FEMALE, SpiderLine.MALE]:
		var best: int = 0
		var newest: int = -1
		for id: int in SpiderLine.adults(state, sex, GameClock.elapsed_days):
			var card: Dictionary = SpiderLine.card(state, id)
			if int(card["g"]) < newest:
				continue
			if int(card["g"]) > newest or absf(float(card["m"]) - SpiderLine.num("middle_um")) < absf(float(SpiderLine.card(state, best)["m"]) - SpiderLine.num("middle_um")):
				best = id
				newest = card["g"]
		out.append(best)
	return out


## Plays the line to grown spiders of `generation`: measure everyone, pair the best two, grow.
func _play_to(farm: GameStateScript, generation: int) -> String:
	var why: String = _clutch(farm)
	if why != "":
		return why
	_grow(farm)
	for gen: int in range(2, generation + 1):
		why = _measure_all(farm)
		if why != "":
			return why
		var pair: Array[int] = _best_pair(farm)
		var said: Dictionary = farm.line_plan(pair[0], pair[1])
		if not said.ok:
			return str(said.line)
		why = _clutch(farm)
		if why != "":
			return why
		_grow(farm)
	return _measure_all(farm)


func _sd(values: Array) -> float:
	var mean: float = 0.0
	for value: float in values:
		mean += value / values.size()
	var total: float = 0.0
	for value: float in values:
		total += pow(value - mean, 2.0) / values.size()
	return sqrt(total)


## The mean spread of each generation's clutch over many lines, when the pair that reads nearest
## the middle is kept each time with `readings` readings that scatter by `scatter`.
func _spreads(readings: int, scatter: float, generations: int = 4, lines: int = 400) -> Array[float]:
	var out: Array[float] = []
	out.resize(generations)
	out.fill(0.0)
	var middle: float = SpiderLine.num("middle_um")
	for seed_value: int in lines:
		var dice := RandomNumberGenerator.new()
		dice.seed = 9000 + seed_value
		var bias: float = dice.randf_range(-SpiderLine.num("bias_max_um"), SpiderLine.num("bias_max_um"))
		var dam: float = SpiderLine.bought_um(dice)
		var sire: float = SpiderLine.bought_um(dice)
		for gen: int in generations:
			var kids: Array[float] = []
			var read: Array[float] = []
			for i: int in 6:
				kids.append(SpiderLine.child_um(dam, sire, dice))
				var total: float = 0.0
				for k: int in readings:
					total += SpiderLine.reading_um(kids[i], bias, dice, scatter)
				read.append(total / readings)
			out[gen] += _sd(kids) / lines
			var pick: Array[int] = [0, 1]
			for i: int in 6:
				if absf(read[i] - middle) < absf(read[pick[i % 2]] - middle):
					pick[i % 2] = i
			dam = kids[pick[0]]
			sire = kids[pick[1]]
	return out


# --- How thread is passed on ---------------------------------------------------------

func test_a_good_gauge_narrows_the_line_and_a_poor_one_hardly_does() -> String:
	var good: Array[float] = _spreads(5, SpiderLine.num("scatter_um"))
	var poor: Array[float] = _spreads(1, 3.0)
	if good[2] > good[0] * 0.55 or good[3] > good[2]:
		return "Pairing like with like on good readings should narrow each clutch: %s." % [good]
	if poor[3] < poor[0] * 0.75:
		return "Readings that say nothing should hardly narrow it: %s." % [poor]
	return "" if poor[3] > good[3] * 2.0 else "The good gauge should end far narrower: %s against %s." % [good, poor]


func test_youngsters_sit_between_their_parents_pulled_to_the_middle() -> String:
	var middle: float = SpiderLine.num("middle_um")
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var total: float = 0.0
	var alike: Array = []
	var unlike: Array = []
	for i: int in 4000:
		total += SpiderLine.child_um(middle + 0.8, middle + 0.4, dice) / 4000.0
		alike.append(SpiderLine.child_um(middle + 0.1, middle + 0.1, dice))
		unlike.append(SpiderLine.child_um(middle - 0.5, middle + 0.7, dice))
	if total <= middle + 0.45 or total >= middle + 0.6:
		return "The clutch's mean should sit a little inside its parents' middle, not at %s." % total
	if _sd(unlike) < _sd(alike) * 3.0:
		return "Unlike parents should throw an uneven clutch."
	for i: int in 200:
		if absf(SpiderLine.bought_um(dice) - middle) > SpiderLine.num("limit_um") + 0.0001:
			return "A bought spider is past the limits."
	return ""


func test_more_readings_shrink_the_scatter_and_never_the_bias() -> String:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var bias: float = 0.05
	var few: float = 0.0
	var many: float = 0.0
	for trial: int in 300:
		var one: float = SpiderLine.reading_um(4.0, bias, dice)
		var total: float = 0.0
		for k: int in 30:
			total += SpiderLine.reading_um(4.0, bias, dice) / 30.0
		few += absf(one - 4.0 - bias) / 300.0
		many += absf(total - 4.0 - bias) / 300.0
	if many > few * 0.35:
		return "Thirty readings should scatter far less than one."
	var long_run: float = 0.0
	for k: int in 20000:
		long_run += SpiderLine.reading_um(4.0, bias, dice) / 20000.0
	if absf(long_run - 4.0 - bias) > 0.01:
		return "However many readings, the mean stays off by the gauge's own error."
	if SpiderLine.expanded_u(30) >= SpiderLine.expanded_u(3) or SpiderLine.expanded_u(1000000) < SpiderLine.num("k") * SpiderLine.num("gauge_u_um") - 0.0001:
		return "The stated doubt shrinks with readings, down to the gauge's part and no further."
	return "" if SpiderLine.num("bias_max_um") <= SpiderLine.num("k") * SpiderLine.num("gauge_u_um") else "The gauge's stated part must cover its real error."


func test_the_call_counts_the_doubt_against_the_spider() -> String:
	var middle: float = SpiderLine.num("middle_um")
	var window: float = SpiderLine.num("window_um")
	var u: float = 0.1
	for sign_to: float in [-1.0, 1.0]:
		for case: Array in [[window - u - 0.001, SpiderLine.INSIDE], [window - u + 0.001, SpiderLine.UNSURE], [window - 0.001, SpiderLine.UNSURE],
				[window + u - 0.001, SpiderLine.UNSURE], [window + u + 0.001, SpiderLine.OUTSIDE], [0.0, SpiderLine.INSIDE]]:
			var call: String = SpiderLine.decide(middle + sign_to * float(case[0]), u)
			if call != case[1]:
				return "%s µm off with %s µm of doubt should be %s, not %s." % [case[0], u, case[1], call]
	return "" if SpiderLine.decide(middle, window + 0.01) == SpiderLine.UNSURE else "A doubt wider than the window can accept nobody."


# --- The cards -----------------------------------------------------------------------

func test_the_first_clutch_starts_the_line_and_keeps_six() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if farm.line_stage != "" or farm.line_measure(1, 1).ok or farm.line_plan(1, 0).ok:
			return "No line, nothing to do."
		var before: int = Pairing.sling_count(farm)
		var why: String = _clutch(farm)
		var state: Dictionary = farm.line_state
		if why != "" or state["species"] != CURLY or state["spiders"].size() != 7:
			return "The first clutch should start the line with the founder and six youngsters. %s" % why
		if Pairing.sling_count(farm) != before + int(Pairing.num("clutch")):
			return "The rack's slings are as before."
		var founder: Dictionary = SpiderLine.card(state, SpiderLine.FOUNDER)
		if founder["g"] != 0 or founder["x"] != SpiderLine.FEMALE or not SpiderLine.is_adult(founder, GameClock.elapsed_days):
			return "The founder is a grown, bought female: generation 0."
		var females: int = 0
		for id: int in range(2, 8):
			var card: Dictionary = SpiderLine.card(state, id)
			if card["g"] != 1 or card["d"] != SpiderLine.FOUNDER or card["s"] != 0 or SpiderLine.is_adult(card, GameClock.elapsed_days):
				return "A youngster's card names its mother, no father's card, and generation 1: %s." % card
			females += int(card["x"] == SpiderLine.FEMALE)
		if females != 3 or farm.line_measure(2, 1).ok or farm.line_stage != "":
			return "Three of each, and nobody is measured before it is grown."
		if SpiderLine.problem(state) != "" or not _tank._said(farm, "THE LINE:"):
			return "The state should be valid and the phone should say so. %s" % SpiderLine.problem(state)
		SpiderLine.hatched(farm, COBALT, GameClock.elapsed_days)
		if farm.line_state["spiders"].size() != 7:
			return "Another species' clutch is not of the line."
		_grow(farm)
		return "" if farm.line_stage == "raised" and _tank._said(farm, "are grown now") else "Grown youngsters should be told and move the quest: %s." % farm.line_stage)


func test_a_planned_pair_of_your_own_goes_in_and_raises_the_generation() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 1)
		if why != "":
			return why
		var state: Dictionary = farm.line_state
		var now: float = GameClock.elapsed_days
		var dam: int = SpiderLine.adults(state, SpiderLine.FEMALE, now)[0]
		var sire: int = SpiderLine.adults(state, SpiderLine.MALE, now)[0]
		if farm.line_plan(sire, dam).ok or farm.line_plan(dam, dam).ok or farm.line_plan(99, 0).ok or farm.line_plan(dam, 99).ok:
			return "A plan is a grown female and a grown male of the line."
		var said: Dictionary = farm.line_plan(dam, sire)
		if not said.ok or not str(said.line).contains("brother and sister") or state["plan"] != [dam, sire]:
			return "Brother and sister are allowed, with a warning: %s." % said
		if SpiderLine.kin(state, SpiderLine.FOUNDER, sire) != SpiderLine.PARENT or SpiderLine.kin(state, dam, 0) != "":
			return "Mother and son are kin; the male on loan is nobody's."
		why = _begin(farm)
		if why != "" or state["cur"] != [dam, sire] or not _tank._said(farm, "of your own line"):
			return "The planned pair should go into the tank. %s" % why
		_tank._pass(farm, Pairing.num("hatch_days") + 0.01, 6)
		var newest: Dictionary = SpiderLine.card(state, int(state["next"]) - 1)
		if newest["g"] != 2 or newest["d"] != dam or newest["s"] != sire or farm.line_stage != "second":
			return "Their youngsters are generation 2 with both parents on the card: %s." % newest
		farm.line_plan(dam, 0)
		_tank._pass(farm, Pairing.num("rest_days") + 0.01)
		why = _clutch(farm)
		newest = SpiderLine.card(state, int(state["next"]) - 1)
		if why != "" or newest["g"] != 2 or newest["s"] != 0:
			return "A male on loan has no card and no generation of his own. %s" % why
		return "" if farm.line_plan(0, 0).ok and SpiderLine.pair_for(state, CURLY, GameClock.elapsed_days) == [SpiderLine.FOUNDER, 0] else "No plan: the founder and a male on loan.")


func test_a_lost_sac_harms_nobody_and_keeps_the_plan() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 1)
		if why != "":
			return why
		var pair: Array[int] = _best_pair(farm)
		farm.line_plan(pair[0], pair[1])
		var cards: int = farm.line_state["spiders"].size()
		if _begin(farm) != "":
			return "The pair should start."
		_tank._set_error(farm, GameState.HYGROMETER_ID, 30.0)
		_tank._pass(farm, 4.0, 8)
		if farm.pairing_state["stage"] != "" or farm.pairing_state["suspect"].is_empty():
			return "Setup: the sac should be lost."
		var state: Dictionary = farm.line_state
		return "" if state["cur"].is_empty() and state["plan"] == [pair[0], pair[1]] and state["spiders"].size() == cards and SpiderLine.card(state, pair[0])["h"] \
			else "A lost sac takes no card and no spider.")


func test_a_reading_goes_on_the_card_with_who_took_it() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 1)
		if why != "":
			return why
		var state: Dictionary = farm.line_state
		var id: int = SpiderLine.adults(state, SpiderLine.FEMALE, GameClock.elapsed_days)[0]
		var card: Dictionary = SpiderLine.card(state, id)
		var before: float = GameClock.elapsed_days
		var first_mean: float = card["m"]
		var said: Dictionary = farm.line_measure(id, 5)
		if not said.ok or card["n"] != 10 or card["by"] != HOST or not str(said.line).contains("±") or not str(said.line).contains("µm"):
			return "Five more readings should go on the card: %s." % said
		if absf(GameClock.elapsed_days - before - 5.0 * SpiderLine.hours_for("reading") / 24.0) > 0.0001:
			return "Each reading takes a little time."
		if absf(float(card["m"]) - first_mean) > 0.5 or absf(float(card["m"]) - float(farm.line_secret["t"][str(id)])) > 0.3:
			return "Ten readings should be near the truth."
		if farm.line_measure(id, 0).ok or farm.line_measure(id, 6).ok or farm.line_measure(999, 1).ok:
			return "From one to five readings, of a card that exists."
		for i: int in 4:
			farm.line_measure(id, 5)
		if card["n"] != 30 or farm.line_measure(id, 1).ok:
			return "A card holds thirty readings."
		farm.player_places[HOST] = [ZonePresence.FARM, 0]
		var commands: Node = CommandsScript.new()
		commands.state = farm
		var away: Variant = commands.execute(HOST, &"line_measure", [SpiderLine.FOUNDER, 1])
		var bad: Variant = commands.execute(HOST, &"line_measure", [SpiderLine.FOUNDER, 1, "player_9"])
		commands.free()
		if not away is Dictionary or away.get("ok", true) or not str(away.get("reason", "")).contains("dome") or bad.get("ok", true):
			return "The cards are in the dome, and nobody names another player."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 23.99)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		return "" if not farm.line_measure(SpiderLine.FOUNDER, 5).ok or not GameClock.morning_waits else "Readings can't run past the night's wait.")


func test_the_same_readings_come_back_after_a_reload() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 1)
		if why != "":
			return why
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		farm.line_measure(2, 3)
		var first: float = SpiderLine.card(farm.line_state, 2)["m"]
		why = farm.farm_from_dict(saved)
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		farm.line_measure(2, 3)
		return "" if why == "" and is_equal_approx(first, float(SpiderLine.card(farm.line_state, 2)["m"])) else "Loading again must not roll new readings. %s" % why)


# --- The Standard-Bearer -------------------------------------------------------------

func test_a_measured_third_generation_inside_the_window_is_named() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var started: float = GameClock.elapsed_days
		var why: String = _play_to(farm, 3)
		if why != "":
			return why
		var days: float = GameClock.elapsed_days - started
		if days < 30.0 or days > 45.0:
			return "Generation 3 should be grown 30 to 45 days after the first pairing, not %s." % days
		print("  [line] generation 3 grown %.1f game days after the first pairing" % days)
		var state: Dictionary = farm.line_state
		if farm.line_stage != "third":
			return "A grown third generation moves the quest on: %s." % farm.line_stage
		var named: int = 0
		for id: int in SpiderLine.adults(state, "", GameClock.elapsed_days):
			var card: Dictionary = SpiderLine.card(state, id)
			farm.line_measure(id, 5)
			var before: float = GameClock.elapsed_days
			var hint: String = SpiderLine.name_problem(state, id)
			var said: Dictionary = farm.line_name(id)
			if said.ok != (hint == ""):
				return "The name and its reasons disagree: %s." % said
			if not said.ok and (said.line != hint or GameClock.elapsed_days <= before or state["bearer"] != 0):
				return "A wrong call costs a little time and a hint, nothing else: %s." % said
			if int(card["g"]) < 3 and said.ok:
				return "Generation %s is too early to be named." % card["g"]
			if said.ok:
				named = id
				break
		if named == 0:
			return "With this draw one of the third generation should be inside."
		var card: Dictionary = SpiderLine.card(state, named)
		if absf(float(card["m"]) - SpiderLine.num("middle_um")) + SpiderLine.expanded_u(card["n"]) > SpiderLine.num("window_um"):
			return "The Standard-Bearer's reading and doubt must fit the window."
		if state["bearer"] != named or state["by"] != HOST or farm.line_stage != "done" or not farm.line_name(named).ok:
			return "The name is kept, with who gave it."
		if SpiderLine.wall(farm).is_empty() or not CertificateWall.earned_from(farm).any(func(cert: Dictionary) -> bool: return cert.id == "stamp_standard_bearer"):
			return "The certificate should hang on the dome's wall."
		if SpiderLine.spool_note(farm, CURLY) != "from a proven line" or SpiderLine.spool_note(farm, COBALT) != "":
			return "Only the line's own spools are from a proven line."
		return "" if SpiderLine.problem(state) == "" else "The state should still be valid.")


func test_an_unmeasured_card_in_the_line_holds_the_name_back() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 3)
		if why != "":
			return why
		var state: Dictionary = farm.line_state
		var id: int = int(state["next"]) - 1
		var dam: int = SpiderLine.card(state, id)["d"]
		var kept: Dictionary = SpiderLine.card(state, dam).duplicate()
		SpiderLine.card(state, dam)["n"] = 2
		var said: Dictionary = farm.line_name(id)
		if said.ok or not str(said.line).contains(SpiderLine.name_of(state, dam)) or SpiderLine.unmeasured_in(state, id) != dam:
			return "A card behind it with two readings should hold the name back, and be named in the hint: %s." % said
		state["spiders"][str(dam)] = kept
		kept["h"] = false
		kept["n"] = 0
		if not farm.line_measure(dam, 3).ok:
			return "A spider that lives with another keeper can still be read, so no branch is ever lost."
		return "" if SpiderLine.unmeasured_in(state, id) == 0 else "Every card behind it is measured now.")


func test_every_hint_keeps_the_truth_to_the_host() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 3)
		if why != "":
			return why
		var state: Dictionary = farm.line_state
		var said: Array[String] = []
		said.append_array(farm.phone_log)
		for id: int in SpiderLine.ids(state):
			said.append(str(farm.line_name(id).line))
			said.append(str(farm.line_measure(id, 1).line))
			said.append_array(SpiderLine.tree_lines(state, id))
		for row: Dictionary in SpiderLine.generations(state):
			said.append(SpiderLine.gen_line(row))
		var shown: String = var_to_str(state) + "\n".join(said)
		for key: String in farm.line_secret["t"]:
			var truth: float = farm.line_secret["t"][key]
			for places: int in [4, 3]:
				var text: String = String.num(truth, places)
				if text.length() >= places + 2 and shown.contains(text):
					return "No. %s's true thread %s is on a page, a hint or the phone." % [key, text]
		return "" if farm.line_secret["t"].size() == state["spiders"].size() else "Every card has one truth, drawn once.")


# --- Saves ---------------------------------------------------------------------------

func test_an_old_save_has_no_line_and_its_spider_becomes_the_founder() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		saved.erase("line_state")
		saved.erase("line_secret")
		why += farm.farm_dict_problem(saved) + farm.farm_from_dict(saved)
		farm.update_quests_on_load()
		if why != "" or farm.line_state != SpiderLine.clean() or not farm.line_secret.is_empty() or farm.quest_state.has(QUEST):
			return "An old save loads with no line and no quest. %s" % why
		farm.player_places[HOST] = [ZonePresence.DOME, 0]
		_tank._pass(farm, Pairing.num("rest_days") + 0.01)
		why = _clutch(farm)
		_grow(farm)
		if why != "" or SpiderLine.card(farm.line_state, SpiderLine.FOUNDER).get("g", -1) != 0:
			return "Her next clutch starts the line with her as generation 0. %s" % why
		if not farm.line_measure(SpiderLine.FOUNDER, 3).ok:
			return "The founder can be measured."
		var truth: float = farm.line_secret["t"][str(SpiderLine.FOUNDER)]
		saved = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		why = farm.farm_from_dict(saved)
		return "" if why == "" and is_equal_approx(truth, float(farm.line_secret["t"][str(SpiderLine.FOUNDER)])) else "Her true thread is drawn once and kept. %s" % why)


func test_a_bad_save_is_refused_and_a_damaged_secret_is_drawn_again() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _play_to(farm, 2)
		if why != "":
			return why
		var good: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		if farm.farm_dict_problem(good) != "":
			return "A good save should load: %s" % farm.farm_dict_problem(good)
		for damage: Callable in [
				func(state: Dictionary) -> void: state.erase("plan"),
				func(state: Dictionary) -> void: state["extra"] = 1,
				func(state: Dictionary) -> void: state["spiders"]["2"]["m"] = NAN,
				func(state: Dictionary) -> void: state["spiders"]["2"]["n"] = 31,
				func(state: Dictionary) -> void: state["spiders"]["2"]["x"] = "q",
				func(state: Dictionary) -> void: state["spiders"]["2"]["d"] = 2,
				func(state: Dictionary) -> void: state["spiders"]["2"].erase("h"),
				func(state: Dictionary) -> void: state["spiders"]["x"] = state["spiders"]["2"],
				func(state: Dictionary) -> void: state["plan"] = [1, 999],
				func(state: Dictionary) -> void: state["cur"] = [1],
				func(state: Dictionary) -> void: state["bearer"] = 2,
				func(state: Dictionary) -> void: state["species"] = "",
				func(state: Dictionary) -> void: state["next"] = 2]:
			var saved: Dictionary = good.duplicate(true)
			damage.call(saved["line_state"])
			if farm.farm_dict_problem(saved) == "":
				return "A damaged line should be refused: %s." % [saved["line_state"]]
		for damage: Callable in [
				func(secret: Dictionary) -> void: secret["t"]["2"] = NAN,
				func(secret: Dictionary) -> void: secret["salt"] = "x",
				func(secret: Dictionary) -> void: secret.erase("t")]:
			var saved: Dictionary = good.duplicate(true)
			damage.call(saved["line_secret"])
			if farm.farm_dict_problem(saved) != "":
				return "A damaged secret should be dropped, not refuse the save."
			farm.farm_from_dict(saved)
			if not farm.line_secret.is_empty():
				return "The damaged secret should be dropped."
			farm.player_places[HOST] = [ZonePresence.DOME, 0]
			if not farm.line_measure(2, 1).ok or SpiderLine.secret_problem(farm.line_secret) != "":
				return "A new truth should be drawn when it is next needed."
		return "")


func test_the_binder_stays_small_and_nobody_is_culled() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		var empty: int = var_to_bytes(SpiderLine.clean()).size()
		var most: int = 0
		for round_no: int in 7:
			_grow(farm)
			var pair: Array[int] = _best_pair(farm)
			farm.line_plan(pair[0], pair[1])
			farm.pairing_state["slings"] = {}
			why += _clutch(farm)
			var state: Dictionary = farm.line_state
			var here: int = 0
			for id: int in SpiderLine.ids(state):
				here += int(SpiderLine.card(state, id)["h"] and id != SpiderLine.FOUNDER)
			if why != "" or here > int(SpiderLine.num("living")) or state["spiders"].size() > int(SpiderLine.num("cards")):
				return "The shelf holds %s and the binder %s: %s on the shelf, %s cards. %s" % [SpiderLine.num("living"), SpiderLine.num("cards"), here, state["spiders"].size(), why]
			if not SpiderLine.card(state, pair[0])["h"] or SpiderLine.card(state, SpiderLine.FOUNDER).is_empty() or SpiderLine.problem(state) != "":
				return "The planned pair and the founder always stay. %s" % SpiderLine.problem(state)
			if farm.line_secret["t"].size() > state["spiders"].size():
				return "A card that leaves the binder takes its truth with it."
			most = maxi(most, var_to_bytes(state).size() + var_to_bytes(farm.line_secret).size() - empty)
		print("  [line] a full binder adds %d bytes to a save" % most)
		if most > 7500:
			return "The line should add little to a save, not %d bytes." % most
		if int(farm.line_state["gone"]) == 0 or not _tank._said(farm, "Nobody is ever culled"):
			return "Seven more clutches should fill the binder, and the extra spiders go to other keepers."
		var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		return farm.farm_dict_problem(saved))


# --- Co-op ---------------------------------------------------------------------------

func test_a_guest_measures_and_pairs_through_the_host_and_never_holds_the_truth() -> String:
	return await _tank._with_farm_async(func(host: GameStateScript) -> String:
		host.line_secret = { "salt": 77, "t": {} }
		var problem: String = _play_to(host, 1)
		var server: Node = CommandsScript.new()
		server.state = host
		var guest: GameStateScript = _tank._farm()
		guest.local_player_id = GUEST
		var client: Node = CommandsScript.new()
		client.state = guest
		client.guest = true
		client.remote = func(action: StringName, arguments: Array) -> Variant:
			FarmCommands.guest = false
			var answer: Variant = server.execute(GUEST, action, arguments)
			FarmCommands.guest = true
			return answer
		CoopSession.players.append(GUEST)
		FarmCommands.guest = true
		var snapshot: PackedByteArray = FarmSync.capture(host)
		if FarmSync._read(snapshot).has("line_secret") or var_to_str(FarmSync._read(snapshot)).contains("\"salt\""):
			problem = "The truths must never be sent."
		problem += FarmSync.join(snapshot, guest)
		if problem == "" and (not guest.line_secret.is_empty() or guest.line_state != host.line_state):
			problem = "A guest sees the cards and holds no truth."
		var state: Dictionary = host.line_state
		var dam: int = SpiderLine.adults(state, SpiderLine.FEMALE, GameClock.elapsed_days)[0]
		var sire: int = SpiderLine.adults(state, SpiderLine.MALE, GameClock.elapsed_days)[0]
		host.player_places[GUEST] = [ZonePresence.FARM, 0]
		var away: Variant = await client.request(&"line_measure", [dam, 1])
		if problem == "" and (away.get("ok", true) or not WellUI.said_by(away).contains("dome")):
			problem = "A guest on the farm can't reach the cards."
		host.player_places[GUEST] = [ZonePresence.DOME, 0]
		if problem == "" and (guest.line_measure(dam, 1).ok or guest.line_plan(dam, sire).ok or guest.line_name(dam).ok):
			problem = "A guest's own copy decides nothing."
		var had: int = SpiderLine.card(state, dam)["n"]
		var said: Variant = await client.request(&"line_measure", [dam, 2])
		if problem == "" and (not said.get("ok", false) or SpiderLine.card(state, dam)["n"] != had + 2 or SpiderLine.card(state, dam)["by"] != GUEST):
			problem = "The guest's readings go on the host's card under the guest's name: %s." % [said]
		said = await client.request(&"line_plan", [dam, sire])
		if problem == "" and (not said.get("ok", false) or state["plan"] != [dam, sire]):
			problem = "The guest's plan is the farm's plan: %s." % [said]
		said = await client.request(&"line_name", [dam])
		if problem == "" and (said.get("ok", true) or not str(said.get("line", "")).contains("generation")):
			problem = "The host judges a guest's call and gives the hint: %s." % [said]
		var seen: Array = []
		guest.line_changed.connect(func() -> void: seen.append(1))
		if problem == "":
			problem = FarmSync.update(FarmSync.capture(host), guest)
		if problem == "" and (guest.line_state != host.line_state or seen.is_empty() or not guest.line_secret.is_empty()):
			problem = "The guest's screen is told, and still holds no truth."
		CoopSession.players.erase(GUEST)
		FarmCommands.guest = false
		for node: Node in [client, server, guest]:
			node.free()
		return problem)


# --- The quest -----------------------------------------------------------------------

func test_the_quest_from_offer_to_end() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		if why != "" or farm.quest_state.has(QUEST):
			return "Slings alone offer nothing. %s" % why
		_grow(farm)
		if not farm.quest_state.has(QUEST):
			return "The first grown spider of your own should offer the quest."
		var steps: Array = []
		for goal: Array in [["measured", 1], ["second", 2], ["third", 3]]:
			why = _measure_all(farm)
			if why != "":
				return why
			if goal[0] != "measured":
				var pair: Array[int] = _best_pair(farm)
				farm.line_plan(pair[0], pair[1])
				why = _clutch(farm)
				_grow(farm)
				if why != "":
					return why
			if farm.line_stage != goal[0]:
				return "The line should be at '%s', not '%s'. %s" % [goal[0], farm.line_stage, why]
			steps = farm.quest_state[QUEST].get("steps_done", [])
			if steps.size() != goal[1]:
				return "At '%s' %s steps should be done: %s." % [goal[0], goal[1], steps]
		_measure_all(farm, 15)
		var credits: int = farm.credits
		for id: int in SpiderLine.adults(farm.line_state, "", GameClock.elapsed_days):
			if int(SpiderLine.card(farm.line_state, id)["g"]) >= 3 and farm.line_name(id).ok:
				break
		if farm.line_stage != "done" or int(farm.quest_state[QUEST].get("done", -1)) < 0:
			return "Naming the Standard-Bearer ends the quest: %s." % [farm.quest_state[QUEST]]
		return "" if farm.credits == credits else "A story quest pays no credits.")
