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
## Most of these are about the line, so she is kept clear of a molt. One plays with molts left on.
var _molts_on: bool = false
var _waits: int = 0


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
	_keep_from_molting(farm)
	return _tank._start(farm, mother)


## Where a molt is not what a test is about, nobody is near one now.
func _keep_from_molting(farm: GameStateScript) -> void:
	if not _molts_on:
		farm.last_molts.clear()


## Starts a pairing on the first day she can have one: each time the tank says how long to wait, waits
## just that long and calibrates again. She may need her rest first, then her molt.
func _begin_when_ready(farm: GameStateScript, mother: String) -> String:
	var why: String = _begin(farm, mother)
	for i: int in 2:
		if why == "":
			return ""
		var words: PackedStringArray = why.split(" ")
		var days: float = words[-2].to_float() if words.size() > 1 and words[-1] == "days." else 0.0
		if days <= 0.0:
			return "The panel should say how long to wait: %s" % why
		if why.contains("molt"):
			_waits += 1
		_tank._pass(farm, days, 4)
		why = _begin(farm, mother)
	return why


## One pairing of `mother` from start to hatch: "" or why it did not start.
func _clutch(farm: GameStateScript, mother: String = CURLY) -> String:
	var slings: int = Pairing.sling_count(farm)
	var why: String = _begin_when_ready(farm, mother) if _molts_on else _begin(farm, mother)
	if why != "":
		return why
	_tank._pass(farm, Pairing.num("hatch_days") + 0.01, 6)
	return "" if farm.pairing_state["stage"] == "" and Pairing.sling_count(farm) > slings else "The clutch should have hatched: %s." % [farm.pairing_state]


## Waits until the youngest are grown and the mother has rested.
func _grow(farm: GameStateScript) -> void:
	_tank._pass(farm, SpiderLine.num("grow_days") + 0.01, 4)
	_keep_from_molting(farm)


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
		for id: int in SpiderLine.pairable(state, sex, GameClock.elapsed_days):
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
		var bias: float = dice.randf_range(-1.0, 1.0) * (SpiderLine.num("laser_max_um") + SpiderLine.num("table_max_um"))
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
	return "" if SpiderLine.num("laser_max_um") + SpiderLine.num("table_max_um") <= SpiderLine.num("k") * SpiderLine.num("gauge_u_um") + 1.0e-9 else "The stated part must cover the laser's and the table's real error."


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
		var sire: int = SpiderLine.pairable(state, SpiderLine.MALE, now)[0]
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
		if SpiderLine.spool_note(farm, [CURLY, CURLY]) != "from a proven line" or SpiderLine.spool_note(farm, [COBALT]) != "":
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
				func(state: Dictionary) -> void: state["species"] = "no_such_spider",
				func(state: Dictionary) -> void: state["spiders"].erase("1"),
				func(state: Dictionary) -> void: state["spiders"]["1"]["x"] = SpiderLine.MALE,
				func(state: Dictionary) -> void: state["spiders"]["1"]["g"] = 1,
				func(state: Dictionary) -> void: state["spiders"]["1"]["g"] = "0",
				func(state: Dictionary) -> void: state["spiders"]["1"]["g"] = [],
				func(state: Dictionary) -> void: state["spiders"]["1"]["x"] = 0,
				func(state: Dictionary) -> void: state["spiders"]["1"]["x"] = Vector2.ZERO,
				func(state: Dictionary) -> void:
					# A Standard-Bearer of the first generation was never named.
					state["bearer"] = 2
					state["day"] = 3
					state["by"] = HOST,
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


# --- The review's cases ----------------------------------------------------------------

## The note goes by what each spool is, not by which species the line is.
func test_only_spools_of_the_lines_own_species_are_from_a_proven_line() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		if SpiderLine.spool_note(farm, [CURLY]) != "":
			return "No note before a Standard-Bearer is named."
		farm.line_state = SpiderLine.clean()
		farm.line_state["species"] = CURLY
		farm.line_state["bearer"] = 1
		if SpiderLine.spool_note(farm, [&"cobalt_sentinel", &"cobalt_sentinel"]) != "":
			return "A stack of only cobalt spools is not from the curlyhair line."
		if SpiderLine.spool_note(farm, [&"curlyhair", &"curlyhair"]) != "from a proven line":
			return "A stack of the line's own spools says so."
		var mixed: String = SpiderLine.spool_note(farm, [&"curlyhair", &"cobalt_sentinel", &"curlyhair"])
		if not mixed.contains("2") or not mixed.contains("proven line") or SpiderLine.spool_note(farm, []) != "":
			return "A mixed stack says how many are the line's: %s." % mixed
		return "")


## A clutch that hatches onto a full shelf stays whole, whatever its generation.
func test_a_full_shelf_never_sends_the_new_clutch_away() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		for round_no: int in 3:
			_grow(farm)
			var pair: Array[int] = _best_pair(farm)
			farm.line_plan(pair[0], pair[1])
			farm.pairing_state["slings"] = {}
			why += _clutch(farm)
		_grow(farm)
		var state: Dictionary = farm.line_state
		if why != "" or not SpiderLine.ids(state).any(func(id: int) -> bool: return not SpiderLine.card(state, id)["h"]):
			return "Setup: the shelf should be full by now. %s" % why
		# The founder again with a male on loan: the lowest generation there is.
		farm.line_plan(0, 0)
		farm.pairing_state["slings"] = {}
		var first: int = state["next"]
		farm.phone_log.clear()
		why = _clutch(farm)
		if why != "":
			return why
		var keep: int = int(SpiderLine.num("keep"))
		if int(state["next"]) != first + keep:
			return "Six cards should have been started, not %s." % (int(state["next"]) - first)
		for id: int in range(first, first + keep):
			var card: Dictionary = SpiderLine.card(state, id)
			if card.is_empty() or not card["h"] or int(card["g"]) != 1:
				return "No. %s hatched today and must still be on the shelf: %s." % [id, card]
		var here: int = 0
		for id: int in SpiderLine.ids(state):
			here += int(SpiderLine.card(state, id)["h"] and id != SpiderLine.FOUNDER)
		if here > int(SpiderLine.num("living")):
			return "The shelf still holds no more than %s: %s." % [SpiderLine.num("living"), here]
		# Every parent of the newest generation's cards keeps its card.
		var newest: int = 0
		for id: int in SpiderLine.ids(state):
			newest = maxi(newest, int(SpiderLine.card(state, id)["g"]))
		for id: int in SpiderLine.ids(state):
			var card: Dictionary = SpiderLine.card(state, id)
			if int(card["g"]) == newest and (SpiderLine.card(state, int(card["d"])).is_empty() or (int(card["s"]) > 0 and SpiderLine.card(state, int(card["s"])).is_empty())):
				return "The newest generation's parents keep their cards."
		return SpiderLine.problem(state))


func test_one_shared_parent_is_half_brother_and_half_sister() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var state: Dictionary = SpiderLine.clean()
		state["species"] = CURLY
		state["spiders"] = {
			"1": SpiderLine._new_card(0, SpiderLine.FEMALE, 0, 0, -1.0),
			"2": SpiderLine._new_card(1, SpiderLine.FEMALE, 1, 0, 1.0),
			"3": SpiderLine._new_card(1, SpiderLine.MALE, 1, 0, 1.0),
			"4": SpiderLine._new_card(1, SpiderLine.MALE, 1, 0, 20.0),
			"5": SpiderLine._new_card(2, SpiderLine.FEMALE, 2, 3, 30.0),
			"6": SpiderLine._new_card(2, SpiderLine.MALE, 2, 3, 30.0),
			"7": SpiderLine._new_card(2, SpiderLine.MALE, 2, 4, 50.0),
		}
		state["next"] = 8
		for row: Array in [[2, 3, SpiderLine.SIBLINGS], [2, 4, SpiderLine.HALF], [5, 6, SpiderLine.SIBLINGS], [5, 7, SpiderLine.HALF],
				[2, 6, SpiderLine.PARENT], [1, 3, SpiderLine.PARENT], [5, 4, ""]]:
			if SpiderLine.kin(state, row[0], row[1]) != row[2]:
				return "No. %s and No. %s should be '%s', not '%s'." % [row[0], row[1], row[2], SpiderLine.kin(state, row[0], row[1])]
		GameClock.elapsed_days = 50.0 + SpiderLine.num("grow_days") + 0.1
		farm.line_state = state
		var said: Dictionary = farm.line_plan(5, 7)
		if not said.ok or not str(said.line).contains("half brother and half sister"):
			return "One shared parent is a half brother and half sister: %s." % said
		if str(said.line).replace("half brother and half sister", "").contains("brother and sister"):
			return "They aren't called full brother and sister as well: %s." % said
		return "")


## A grown male pairs for a limited time. After it he keeps his card, his place and his readings.
func test_a_male_retires_from_pairing_and_nothing_else() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		if why != "":
			return why
		_grow(farm)
		var state: Dictionary = farm.line_state
		var dam: int = SpiderLine.pairable(state, SpiderLine.FEMALE, GameClock.elapsed_days)[0]
		var males: Array[int] = SpiderLine.pairable(state, SpiderLine.MALE, GameClock.elapsed_days)
		if males.is_empty() or not SpiderLine.retired(state, GameClock.elapsed_days).is_empty():
			return "Setup: the first clutch needs a grown male who can pair."
		if not _tank._said(farm, "about %s d" % SP811.number(SpiderLine.num("male_pair_days"), 0)):
			return "The phone says how long the males can pair when they grow up."
		var sire: int = males[0]
		if not farm.line_plan(dam, sire).ok:
			return "A young grown male can be planned."
		_tank._pass(farm, SpiderLine.num("male_pair_days") - 1.0, 4)
		if state["plan"] != [dam, sire] or SpiderLine.is_retired(SpiderLine.card(state, sire), GameClock.elapsed_days):
			return "He pairs for all of his %s days." % SpiderLine.num("male_pair_days")
		farm.phone_log.clear()
		_tank._pass(farm, 1.2, 2)
		var now: float = GameClock.elapsed_days
		var card: Dictionary = SpiderLine.card(state, sire)
		if not SpiderLine.is_retired(card, now) or sire in SpiderLine.pairable(state, SpiderLine.MALE, now):
			return "After his pairing days he is retired."
		if state["plan"] != [dam, 0] or not _tank._said(farm, "No. %d" % sire):
			return "A retired father steps out of the plan and the phone says so: %s." % [state["plan"]]
		if not card["h"] or not sire in SpiderLine.adults(state, SpiderLine.MALE, now) or not sire in SpiderLine.retired(state, now) or int(state["gone"]) != 0:
			return "He keeps his card and his place on the shelf."
		if SpiderLine.sex_word(card, now) != SpiderLine.line("male_retired") or SpiderLine.is_retired(SpiderLine.card(state, dam), now + 1000.0):
			return "His card says retired. A female never retires."
		var said: Dictionary = farm.line_plan(dam, sire)
		if said.ok or not str(said.line).contains("retired") or state["plan"] != [dam, 0]:
			return "A retired male can't be planned, and the reply says why: %s." % said
		var before: int = card["n"]
		said = farm.line_measure(sire, 3)
		if not said.ok or int(card["n"]) != before + 3:
			return "A retired male can still be measured: %s." % said
		if not farm.line_name(sire).line is String or SpiderLine.problem(state) != "":
			return "The state stays valid."
		# The line is never stuck: a male on loan pairs with her.
		if SpiderLine.pair_for(state, CURLY, now) != [dam, 0]:
			return "A male on loan takes his place: %s." % [SpiderLine.pair_for(state, CURLY, now)]
		why = _clutch(farm)
		if why != "":
			return "The next pairing must still start: " + why
		var newest: Dictionary = SpiderLine.card(state, int(state["next"]) - 1)
		return "" if int(newest["g"]) == 2 and int(newest["d"]) == dam and int(newest["s"]) == 0 else "Her clutch by the loan male is generation 2: %s." % newest)


## Readings are taken on the farm's own rotary table, so its calibration counts.
func test_a_reading_needs_the_rotary_table_in_calibration() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		if why != "":
			return why
		_grow(farm)
		var state: Dictionary = farm.line_state
		var id: int = SpiderLine.grown(state, GameClock.elapsed_days)[0]
		var table: DriftingSensor = farm.get_sensor(SpiderLine.TURNTABLE)
		if table == null or SpiderLine.table_problem(farm) != "":
			return "Setup: the farm has its rotary table, in calibration: %s" % SpiderLine.table_problem(farm)
		var due: int = table.cal_due_day
		table.cal_due_day = GameClock.get_day_index() - 1
		var before: float = GameClock.elapsed_days
		var said: Dictionary = farm.line_measure(id, 3)
		if said.ok or said.line != SpiderLine.table_problem(farm) or not str(said.line).contains("calibration date") or GameClock.elapsed_days != before or int(SpiderLine.card(state, id)["n"]) != 0:
			return "An overdue table takes no reading and costs no time: %s." % said
		table.cal_due_day = due
		farm.at_oirm[SpiderLine.TURNTABLE] = GameClock.get_day_index() + 3
		said = farm.line_measure(id, 3)
		if said.ok or not str(said.line).contains("OIRM") or int(SpiderLine.card(state, id)["n"]) != 0:
			return "A table away at OIRM takes no reading: %s." % said
		farm.at_oirm.erase(SpiderLine.TURNTABLE)
		var held: Variant = farm.owned_standards[SpiderLine.TURNTABLE]
		farm.owned_standards.erase(SpiderLine.TURNTABLE)
		if farm.line_measure(id, 3).ok:
			return "No table, no reading."
		farm.owned_standards[SpiderLine.TURNTABLE] = held
		said = farm.line_measure(id, 3)
		if not said.ok or int(SpiderLine.card(state, id)["n"]) != 3:
			return "With the table back in calibration the reading is taken: %s." % said
		return "")


## The table's own error is in every reading, the same way each time, and the stated doubt covers it.
func test_the_tables_error_shifts_every_reading() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var secret: Dictionary = SpiderLine.ensure_secret(farm)
		var table: DriftingSensor = farm.get_sensor(SpiderLine.TURNTABLE)
		table.error = 0.0
		var laser: float = SpiderLine._bias(farm, secret)
		if absf(laser) > SpiderLine.num("laser_max_um") + 1.0e-9:
			return "The laser's part stays inside its limit."
		table.error = 0.05
		var shift: float = SpiderLine._bias(farm, secret) - laser
		if not _tank._near(shift, -0.05 * SpiderLine.um_per_degree()) or shift >= 0.0:
			return "A table that reads 0.05° large makes a thread look thinner by %s µm, not %s." % [0.05 * SpiderLine.um_per_degree(), shift]
		for error: float in [5.0, -5.0]:
			table.error = error
			if absf(SpiderLine._bias(farm, secret) - laser) > SpiderLine.num("table_max_um") + 1.0e-9:
				return "The table's part is held to what the stated doubt covers."
		# The first dark band of a 4 µm thread in 0.65 µm light sits near 9.35°.
		if not _tank._near(SpiderLine.band_angle(4.0), rad_to_deg(asin(0.65 / 4.0)), 0.001) or SpiderLine.um_per_degree() < 0.3 or SpiderLine.um_per_degree() > 0.5:
			return "The angle follows sin(angle) = wavelength / width: %s°, %s µm per degree." % [SpiderLine.band_angle(4.0), SpiderLine.um_per_degree()]
		return "")


## The generation line gives the mean with its doubt and says the spread has reading scatter in it.
func test_a_generations_mean_has_its_doubt() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var why: String = _clutch(farm)
		if why != "":
			return why
		_grow(farm)
		why = _measure_all(farm, 3)
		if why != "":
			return why
		var row: Dictionary = SpiderLine.generations(farm.line_state).back()
		if int(row["measured"]) != int(SpiderLine.num("keep")):
			return "Setup: six measured, not %s." % row["measured"]
		var floor_u: float = SpiderLine.num("k") * SpiderLine.num("gauge_u_um")
		if float(row["u"]) <= floor_u or float(row["u"]) >= SpiderLine.expanded_u(3):
			return "Six cards' mean is surer than one card's, and never surer than the instrument: %s." % row["u"]
		var text: String = SpiderLine.gen_line(row)
		if not text.contains("± " + SP811.number(row["u"], 2)) or not text.contains("k = 2") or not text.contains("reading scatter"):
			return "The line should show the mean's doubt and name the scatter: %s" % text
		return "")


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
		var sire: int = SpiderLine.pairable(state, SpiderLine.MALE, GameClock.elapsed_days)[0]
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


func test_a_changed_line_reaches_a_guest_in_a_part_and_the_truth_never_does() -> String:
	return _with_farm(func(host: GameStateScript) -> String:
		host.line_secret = { "salt": 77, "t": {} }
		var problem: String = _play_to(host, 1)
		var guest: GameStateScript = _tank._farm()
		guest.local_player_id = GUEST
		var first: Dictionary = FarmSync.snapshot(host)
		var marks: Dictionary = FarmSync.marks_of(first)
		if first.has("line_secret") or marks.has("line_secret") or var_to_str(FarmSync._read(FarmSync.whole(first, host))).contains("\"salt\""):
			problem = "The truths are in no whole farm and no mark."
		FarmCommands.guest = true
		problem += FarmSync.join(FarmSync.whole(first, host), guest)
		FarmCommands.guest = false
		var seen: Array = []
		guest.line_changed.connect(func() -> void: seen.append(1))
		host.player_places[HOST] = [ZonePresence.DOME, 0]
		var dam: int = SpiderLine.adults(host.line_state, SpiderLine.FEMALE, GameClock.elapsed_days)[0]
		var had: int = SpiderLine.card(host.line_state, dam)["n"]
		if problem == "" and not host.line_measure(dam, 2).ok:
			problem = "The host should be able to measure."
		var taken: Dictionary = FarmSync.snapshot(host)
		var every: Array[String] = []
		every.assign(taken.keys())
		for again: Array[String] in [[] as Array[String], every]:
			var part: PackedByteArray = FarmSync.part(taken, FarmSync.marks_of(taken), marks, again, host)
			var sent: Dictionary = bytes_to_var(part.slice(FarmSync.SUM_BYTES))
			var text: String = var_to_str(sent)
			if problem == "" and (not sent["fields"].has("line_state") or "line_secret" in text or "\"salt\"" in text):
				problem = "A part carries the changed cards and never the truths."
			if problem == "" and again.is_empty():
				FarmCommands.guest = true
				problem = FarmSync.update_part(part, guest)
				FarmCommands.guest = false
		if problem == "" and (guest.line_state != host.line_state or int(SpiderLine.card(guest.line_state, dam)["n"]) != had + 2 or seen.is_empty() or not guest.line_secret.is_empty()):
			problem = "The guest gets the new readings from a part, is told, and holds no truth: same %s, readings %s, told %s." % [guest.line_state == host.line_state, SpiderLine.card(guest.line_state, dam)["n"], seen.size()]
		guest.free()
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


## A keeper who waits out each molt as the panel says still gets the Standard-Bearer, whenever she
## molts, and the plan never says to start on a day when the tank won't take her.
func test_the_quest_goes_on_around_her_molts() -> String:
	_molts_on = true
	_waits = 0
	var out: String = ""
	for first: float in [0.05, 0.3, 0.6, 0.85]:
		out = _with_farm(func(farm: GameStateScript) -> String:
			farm.last_molts[CURLY] = GameClock.elapsed_days - Molts.length(CURLY) * first
			var why: String = _clutch(farm)
			if why != "":
				return why
			_grow(farm)
			for gen: int in [2, 3]:
				why = _measure_all(farm)
				if why != "":
					return why
				var pair: Array[int] = _best_pair(farm)
				if 0 in pair:
					return "Generation %d has no pair of the line's own: %s." % [gen, pair]
				for sire: int in [0, pair[1]]:
					var wait: String = Pairing.mother_problem(farm, CURLY)
					var said: String = farm.line_plan(pair[0], sire).line
					if wait != "" and (said.contains("Start them") or not said.contains(wait)):
						return "She can't pair today, and the plan has to say so: %s" % said
					if wait == "" and sire > 0 and not said.contains("Start them"):
						return "She can pair today: %s" % said
				why = _clutch(farm)
				if why != "":
					return why
				var newest: Dictionary = SpiderLine.card(farm.line_state, int(farm.line_state["next"]) - 1)
				if int(newest["g"]) != gen or int(newest["s"]) != pair[1]:
					return "The planned pair has to go in after the wait: %s." % newest
				_grow(farm)
			return "" if farm.line_stage == "third" else "The line should reach its third generation, not '%s'." % farm.line_stage)
		if out != "":
			out = "First molt at %.2f of the way: %s" % [first, out]
			break
	_molts_on = false
	return out if out != "" or _waits > 0 else "Nobody waited for a molt, so this proves nothing."
