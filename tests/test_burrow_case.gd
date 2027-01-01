extends RefCounted
## Slice 507: Burrow End's book (what hatched, what was sold), Taddy's one letter, the saves and the
## soil sums (BurrowCase).

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const RIME: String = "rime_carapace_spinner"
## A cross, from a save made while two species could still share the tank.
const OLD_CROSS: String = "cobalt_sentinel+curlyhair"
const TADDY: String = "Taddy Marrow"
const START_DAYS: float = 20.25
const LETTER_LEVEL: int = 20


# --- Setup -------------------------------------------------------------------------

func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(507507)
	farm.local_player_id = HOST
	return farm


## A farm on day 21 with both climate instruments in service and freshly calibrated, as in
## tests/test_pairing.gd, and two more tarantulas caught.
func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = START_DAYS
	FarmCommands.guest = false
	var farm: GameStateScript = _farm()
	farm.owned_standards["field_meter_dc"] = 1
	for id: String in farm.standard_ids():
		farm.get_sensor(id).error = 0.0
		farm.get_sensor(id).cal_due_day = 90
		farm.certificates[id] = { "id": "TEST-1", "standard_id": id, "day": 1, "due_day": 90 }
	for id: String in [COBALT, RIME]:
		farm.catch_species(id)
	farm.player_places[HOST] = [ZonePresence.DOME, 0]
	var problem: String = ""
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		if not farm.calibrate(id, HOST).get("traceable", false):
			problem = "Setup: the %s must calibrate." % id
		farm.get_sensor(id).cal_due_day = 60
	var out: Variant = body.call(farm) if problem == "" else problem
	farm.free()
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _pass(farm: GameStateScript, days: float) -> void:
	GameClock.elapsed_days += days
	farm._on_time_advanced(days)


func _middle(mother: String, quantity: String) -> float:
	var band: Array[float] = Pairing.band_for(mother, quantity)
	return snappedf((band[0] + band[1]) / 2.0, 0.1)


## She goes in, with instruments that read true but for `humidity_error`. "" or why not.
func _start(farm: GameStateScript, mother: String, humidity_error: float = 0.0) -> String:
	farm.last_molts[mother] = GameClock.elapsed_days - 2.0  # hard again, and no molt due
	farm.get_sensor(GameState.THERMOMETER_ID).error = 0.0
	farm.get_sensor(GameState.HYGROMETER_ID).error = humidity_error
	farm.get_sensor(GameState.HYGROMETER_ID)._sign = 1.0
	return farm.start_pairing(mother, _middle(mother, Pairing.TEMPERATURE), _middle(mother, Pairing.HUMIDITY))


## A real clutch, from the start to the hatch. "" or why not.
func _clutch(farm: GameStateScript, mother: String) -> String:
	var before: int = farm.pairing_state["hatched"]
	var problem: String = _start(farm, mother)
	if problem != "":
		return "Setup: the %s did not go in: %s" % [mother, problem]
	for step: int in 5:
		_pass(farm, 1.0)
		farm.get_sensor(GameState.HYGROMETER_ID).error = 0.0
		farm.get_sensor(GameState.THERMOMETER_ID).error = 0.0
	return "" if farm.pairing_state["hatched"] == before + 1 else "Setup: the %s's clutch did not hatch: %s" % [mother, farm.pairing_state]


## Counts what the farm tells of the book.
func _ear(farm: GameStateScript) -> Array[int]:
	var told: Array[int] = []
	farm.burrow_end_changed.connect(func() -> void: told.append(1))
	return told


func _dawn(farm: GameStateScript, day: int) -> void:
	GameClock.elapsed_days = float(day - 1)
	farm._on_day_started(day)


func _from_taddy(farm: GameStateScript) -> Array[Dictionary]:
	return farm.letters.filter(func(row: Dictionary) -> bool: return row["who"] == TADDY)


func _set_level(farm: GameStateScript, level: int) -> void:
	farm.lab_xp = farm.xp_for_level(level)


func _state(stage: Variant, day: Variant, kinds: Variant, sold: Variant) -> Dictionary:
	return { "stage": stage, "day": day, "hatched": kinds, "sold": sold, "probes": [{}, {}, {}], "records": {}, "bays": {}, "homes": {}, "rounds": {}, "order": {}, "signed": 0, "rogue_mornings": 0, "sign": 0, "last": 0 }


# --- The book ------------------------------------------------------------------------

func test_a_clean_book_is_new_each_time() -> String:
	var one: Dictionary = BurrowCase.clean()
	(one["hatched"] as Array).append(CURLY)
	one["sold"] = 5
	if BurrowCase.clean() != _state("none", 0, [], 0) or BurrowCase.ORDER.slice(0, 2) != ["none", "letter"]:
		return "A clean book is empty, whatever became of the last one: %s." % BurrowCase.clean()
	return "" if BurrowCase.problem(BurrowCase.clean()) == "" else "A clean book must load."


func test_a_kind_goes_in_once() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var told: Array[int] = _ear(farm)
		var problem: String = _clutch(farm, CURLY)
		if problem != "":
			return problem
		if farm.burrow_end_state != _state("none", 0, [CURLY], 0) or told.size() != 1:
			return "Her first clutch puts her kind in the book and tells once: %s, told %d." % [farm.burrow_end_state, told.size()]
		_pass(farm, 2.1)  # she rests
		problem = _clutch(farm, CURLY)
		if problem != "":
			return problem
		if farm.burrow_end_state["hatched"] != [CURLY] or told.size() != 1:
			return "A second clutch of her kind adds and tells nothing: %s, told %d." % [farm.burrow_end_state, told.size()]
		problem = _clutch(farm, COBALT)
		if problem != "":
			return problem
		if farm.burrow_end_state["hatched"] != [CURLY, COBALT] or told.size() != 2:
			return "The next kind goes in after her: %s, told %d." % [farm.burrow_end_state, told.size()]
		return "")


## She rests after a loss too, so resting proves nothing.
func test_a_lost_clutch_adds_nothing() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var told: Array[int] = _ear(farm)
		if _start(farm, CURLY, 1.0) != "":
			return "Setup: she must go in."
		_pass(farm, 4.0)
		if farm.pairing_state["stage"] != "" or farm.pairing_state["hatched"] != 0 or not farm.pairing_state["rest"].has(CURLY):
			return "Setup: the sac must be lost, and she must rest: %s." % farm.pairing_state
		BurrowCase.mend(farm)
		farm.update_quests_on_load()
		if farm.burrow_end_state != BurrowCase.clean() or not told.is_empty():
			return "A lost clutch is not in the book: %s, told %d." % [farm.burrow_end_state, told.size()]
		return "")


func test_a_sale_is_counted_up_to_the_most() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var told: Array[int] = _ear(farm)
		farm.pairing_state["slings"] = { CURLY: 6, OLD_CROSS: 5 }
		if farm.sell_slings() == "" or farm.burrow_end_state["sold"] != 0 or not told.is_empty():
			return "No flare, no sale, nothing counted."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)),
			DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0) + 1.0)
		var credits: int = farm.credits
		if farm.sell_slings() != "" or farm.credits != credits + 6 * 12 + 5 * 24 or not farm.pairing_state["slings"].is_empty():
			return "Kestrel pays what she always paid: %d CR." % (farm.credits - credits)
		if farm.burrow_end_state != _state("none", 0, [], 11) or told.size() != 1:
			return "The 11 slings on the rack were sold, told once: %s, told %d." % [farm.burrow_end_state, told.size()]
		BurrowCase.sold(farm, 0)
		BurrowCase.sold(farm, -3)
		if farm.burrow_end_state["sold"] != 11 or told.size() != 1:
			return "Fewer than one sling is no sale: %s." % farm.burrow_end_state
		farm.burrow_end_state["sold"] = BurrowCase.MAX_SOLD - 1
		farm.pairing_state["slings"] = { CURLY: 6 }
		if farm.sell_slings() != "" or farm.burrow_end_state["sold"] != BurrowCase.MAX_SOLD or told.size() != 2:
			return "The count stops at the most: %s, told %d." % [farm.burrow_end_state, told.size()]
		var problem: String = farm.farm_dict_problem(farm.farm_to_dict())
		if problem != "":
			return "A full count must still load: %s" % problem
		BurrowCase.sold(farm, 6)
		return "" if told.size() == 2 else "A count that is full does not change, so nothing is told.")


func test_a_guest_writes_nothing() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_set_level(farm, LETTER_LEVEL)
		farm.burrow_end_state = _state("none", 0, [RIME], 3)
		farm.pairing_state["slings"] = { COBALT: 6 }
		var told: Array[int] = _ear(farm)
		var lines: int = farm.phone_count
		var calls: Dictionary[String, Callable] = {
			"hatched": BurrowCase.hatched.bind(farm, CURLY), "sold": BurrowCase.sold.bind(farm, 6),
			"mend": BurrowCase.mend.bind(farm), "dawn": BurrowCase.dawn.bind(farm, 21),
		}
		for name: String in calls:
			FarmCommands.guest = true
			calls[name].call()
			FarmCommands.guest = false
			if farm.burrow_end_state != _state("none", 0, [RIME], 3) or not told.is_empty() or farm.phone_count != lines:
				return "A guest's %s changed or told something: %s." % [name, farm.burrow_end_state]
		for name: String in calls:
			calls[name].call()
		return "" if told.size() == 4 else "Setup: each of the four must do something for the host, told %d." % told.size())


# --- The letter ------------------------------------------------------------------------

func test_the_letter_comes_one_morning_and_only_once() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		# Keep the unrelated dome instruments in date while testing the letter.
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).cal_due_day = 90
		farm.exposure_tier = 0
		var heard: Array[String] = []
		farm.phone_message.connect(func(text: String) -> void:
			if text.begins_with("TADDY MARROW:"):
				heard.append(text))
		_set_level(farm, LETTER_LEVEL)
		_dawn(farm, 22)
		if farm.burrow_end_state != BurrowCase.clean() or not heard.is_empty():
			return "With nothing hatched there is no letter: %s." % farm.burrow_end_state
		_set_level(farm, LETTER_LEVEL - 1)
		var problem: String = _clutch(farm, CURLY)
		if problem != "":
			return problem
		_set_level(farm, LETTER_LEVEL - 1)
		_dawn(farm, 28)
		if farm.burrow_end_stage != "none" or not heard.is_empty():
			return "At level %d there is no letter." % (LETTER_LEVEL - 1)
		var told: Array[int] = _ear(farm)
		# A second kind hatches at the level; then a load. It is still not a morning.
		_set_level(farm, LETTER_LEVEL)
		GameClock.elapsed_days += 0.25
		problem = _clutch(farm, COBALT)
		if problem != "":
			return problem
		farm.update_quests_on_load()
		if farm.burrow_end_stage != "none" or not heard.is_empty() or told.size() != 1:
			return "Neither the level, the hatch nor a load brings the letter: %s." % farm.burrow_end_state
		_dawn(farm, 34)
		if farm.burrow_end_state != _state("letter", 34, [CURLY, COBALT], 0) or farm.burrow_end_stage != "letter" or told.size() != 2:
			return "The letter comes at dawn and is told once: %s, told %d." % [farm.burrow_end_state, told.size()]
		var rows: Array[Dictionary] = _from_taddy(farm)
		if heard != [BurrowCase.line("letter")] or rows.size() != 1:
			return "It is heard once and kept once: %s, %s." % [heard, rows]
		if rows[0]["day"] != 34 or rows[0]["owner"] != "" or "TADDY MARROW: " + str(rows[0]["text"]) != heard[0]:
			return "It is kept as it was sent, for everybody: %s." % rows[0]
		for day: int in range(35, 45):
			_dawn(farm, day)
		if heard != [BurrowCase.line("letter"), BurrowCase.line("lamp")] or told.size() != 3 or farm.burrow_end_state != _state("open", 35, [CURLY, COBALT], 0):
			return "The morning after the letter lights the lamp once, then nine more do nothing: %d, %s." % [heard.size(), farm.burrow_end_state]
		return "")


func test_the_lamp_opens_the_next_morning_and_from_a_507_save() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var heard: Array[String] = []
		farm.phone_message.connect(func(text: String) -> void:
			if text.begins_with("TADDY MARROW:"):
				heard.append(text))
		_set_level(farm, LETTER_LEVEL)
		var problem: String = _clutch(farm, CURLY)
		if problem != "":
			return problem
		_dawn(farm, 30)
		_dawn(farm, 30)
		if farm.burrow_end_stage != "letter" or heard != [BurrowCase.line("letter")]:
			return "The lamp must not open on the letter's own morning: %s, %s." % [farm.burrow_end_state, heard]
		_dawn(farm, 31)
		if farm.burrow_end_stage != "open" or farm.burrow_end_state["day"] != 31 or heard != [BurrowCase.line("letter"), BurrowCase.line("lamp")]:
			return "The lamp should open on day 31: %s, %s." % [farm.burrow_end_state, heard]
		# A save from slice 507 at "letter" loads and opens on its next dawn.
		var save_507: Dictionary = farm.farm_to_dict()
		save_507["burrow_end_state"] = _state("letter", 20, [CURLY], 2)
		var other: GameStateScript = _farm()
		var load_problem: String = other.farm_from_dict(save_507)
		if load_problem == "":
			other.update_quests_on_load()
			_dawn(other, 20)
		if load_problem == "" and other.burrow_end_stage != "letter":
			load_problem = "A 507 save should stay at 'letter' until a later morning: %s." % other.burrow_end_state
		if load_problem == "":
			_dawn(other, 21)
		if load_problem == "" and (other.burrow_end_stage != "open" or other.burrow_end_state["day"] != 21):
			load_problem = "A 507 save should open on the next morning: %s." % other.burrow_end_state
		other.free()
		return load_problem)


func test_the_quest_is_offered_at_open_and_paid_once_at_met() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var quest: Dictionary = QuestEngine.quests().filter(func(each: Dictionary) -> bool: return each["id"] == BurrowCase.QUEST)[0]
		if quest["offer"]["is"][0] != "open":
			return "The offer starts at 'open'; the engine reads that list in order."
		var step_is: Array = quest["steps"][0]["is"]
		for stage: String in BurrowCase.ORDER.slice(BurrowCase.ORDER.find("met")):
			if not stage in step_is:
				return "Quest step must include every stage from 'met' on, missing '%s'." % stage
		var walkers: WalkersScript = WalkersScript.new()
		walkers.farm = farm
		walkers.session = CoopSession
		farm.walkers_node = walkers
		walkers.out[HOST] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		var problem: String = ""
		for stage: String in ["none", "letter"]:
			farm.burrow_end_state = _state(stage, 0 if stage == "none" else 20, [CURLY], 0)
			farm.update_quests()
			if farm.quest_state.has(BurrowCase.QUEST):
				problem = "The quest must not be offered at '%s'." % stage
		if problem == "":
			farm.burrow_end_state = _state("open", 21, [CURLY], 0)
			farm.update_quests()
			if not farm.quest_state.has(BurrowCase.QUEST) or farm.quest_state[BurrowCase.QUEST]["done"] != -1:
				problem = "The quest should be offered at 'open': %s." % [farm.quest_state.get(BurrowCase.QUEST)]
		var xp_before: int = farm.lab_xp
		var points: Callable = func(of: GameStateScript) -> int: return int((of.quest_points.get(HOST, {}) as Dictionary).get(BurrowCase.QUEST, 0))
		if problem == "":
			var first: Dictionary = farm.burrow_step("enter")
			var second: Dictionary = farm.burrow_step("enter")
			farm.claim_quests()
			if not first.get("ok", false) or not second.get("ok", false) or farm.burrow_end_stage != "met":
				problem = "Entering twice should succeed and reach 'met': %s, %s" % [first, second]
			elif farm.quest_state[BurrowCase.QUEST]["done"] < 0 or farm.lab_xp != xp_before + 40 or points.call(farm) != 1:
				problem = "The quest should pay 40 lab XP and 1 QP once: xp=%d, qp=%d" % [farm.lab_xp - xp_before, points.call(farm)]
		walkers.free()
		if problem != "":
			return problem
		# If "met" is reached before the offer is made, it is still offered and paid once.
		var late_farm: GameStateScript = _farm()
		late_farm.burrow_end_state = _state("met", 22, [CURLY], 0)
		var late_xp: int = late_farm.lab_xp
		late_farm.update_quests()
		late_farm.claim_quests()
		if not late_farm.quest_state.has(BurrowCase.QUEST) or late_farm.quest_state[BurrowCase.QUEST]["done"] < 0:
			problem = "A quest offered at 'met' must still be offered and paid."
		elif late_farm.lab_xp != late_xp + 40 or points.call(late_farm) != 1:
			problem = "A quest offered at 'met' paid wrong: xp=%d, qp=%d" % [late_farm.lab_xp - late_xp, points.call(late_farm)]
		late_farm.free()
		return problem)


func test_the_words_are_hers() -> String:
	var letter: String = BurrowCase.line("letter")
	if not letter.begins_with("TADDY MARROW: ") or not letter.ends_with("I whisper, but you can't tell that from a letter.") or letter.contains("["):
		return "The letter is hers, whole, and has no tag in it: '%s'." % letter
	return "" if Letters.read(letter)[0] == TADDY else "The messages list does not know her."


# --- Saves -----------------------------------------------------------------------------

func test_the_book_is_saved_and_the_copy_is_a_copy() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for state: Dictionary in [_state("none", 0, [RIME], 7), _state("letter", 12, [CURLY, COBALT], 30), _state("letter", BurrowCase.MAX_DAY, [CURLY], BurrowCase.MAX_SOLD)]:
			farm.burrow_end_state = state.duplicate(true)
			var saved: Dictionary = farm.farm_to_dict()
			(farm.burrow_end_state["hatched"] as Array).append("late")
			if saved.get("burrow_end_state") != state or saved.has("burrow_end_stage"):
				return "The save holds the book as it was: %s." % [saved.get("burrow_end_state")]
			var other: GameStateScript = _farm()
			var told: Array[int] = _ear(other)
			var problem: String = other.farm_from_dict(saved)
			var same: bool = other.burrow_end_state == state and other.burrow_end_stage == state["stage"]
			(other.burrow_end_state["hatched"] as Array).append("later")
			var apart: bool = saved["burrow_end_state"] == state
			other.free()
			if problem != "" or not same or told.size() != 1 or not apart:
				return "%s did not come back whole, told once: '%s', told %d." % [state, problem, told.size()]
		return "")


## Once as a save that knows its quests, and once as one from before that record.
func test_an_old_save_is_filled_from_what_it_shows() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		SpiderLine.hatched(farm, CURLY, GameClock.elapsed_days)
		farm.pairing_state["slings"] = { COBALT: 6, OLD_CROSS: 6 }
		farm.pairing_state["rest"] = { RIME: GameClock.elapsed_days + 1.0 }
		var wanted: Dictionary = _state("none", 0, [CURLY, COBALT], 0)
		for oldest: bool in [false, true]:
			var save: Dictionary = farm.farm_to_dict()
			save.erase("burrow_end_state")
			if oldest:
				save.erase("quests_known")
			var other: GameStateScript = _farm()
			var problem: String = other.farm_from_dict(save)
			if problem == "" and other.burrow_end_state != BurrowCase.clean():
				problem = "An old save starts with a clean book: %s." % other.burrow_end_state
			var told: Array[int] = _ear(other)
			other.update_quests_on_load()
			if problem == "" and (other.burrow_end_state != wanted or told.size() != 1):
				problem = "The book has the line's kind and the rack's, told once: %s, told %d." % [other.burrow_end_state, told.size()]
			var again: Dictionary = other.farm_to_dict()
			if problem == "":
				problem = other.farm_from_dict(again)
			told.clear()
			other.update_quests_on_load()
			if problem == "" and (other.burrow_end_state != wanted or not told.is_empty()):
				problem = "A second load changes nothing: %s, told %d." % [other.burrow_end_state, told.size()]
			other.free()
			if problem != "":
				return problem
		return "")


func test_a_bad_book_is_refused() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var most: Array = []
		most.resize(BurrowCase.MAX_KINDS + 1)
		most.fill(CURLY)
		var long: Dictionary = _state("none", 0, most, 0)
		var short: Dictionary = BurrowCase.clean()
		short.erase("sold")
		var extra: Dictionary = BurrowCase.clean()
		extra["orders"] = []
		var bads: Array = [
			"book", null, [], {}, short, extra, { "stage": "none", "day": 0, "hatched": [], "bought": 0 },
			_state("lamp", 3, [CURLY], 0), _state(1, 3, [CURLY], 0), _state(null, 0, [], 0),
			_state("letter", -1, [CURLY], 0), _state("letter", 1.0, [CURLY], 0), _state("letter", true, [CURLY], 0),
			_state("letter", "3", [CURLY], 0), _state("letter", BurrowCase.MAX_DAY + 1, [CURLY], 0),
			_state("open", 0, [CURLY], 0), _state("met", -1, [CURLY], 0), _state("met", 0, [CURLY], 0),
			_state("letter", 0, [CURLY], 0), _state("none", 3, [CURLY], 0), _state("none", 0.0, [], 0), _state("none", false, [], 0),
			_state("none", 0, CURLY, 0), _state("none", 0, { CURLY: 1 }, 0), _state("none", 0, null, 0),
			_state("none", 0, ["house_cat"], 0), _state("none", 0, [""], 0), _state("none", 0, [OLD_CROSS], 0),
			_state("none", 0, [CURLY, CURLY], 0), _state("none", 0, [CURLY, 4], 0), _state("none", 0, [[CURLY]], 0), long,
			_state("letter", 3, [], 0),
			_state("none", 0, [], -1), _state("none", 0, [], 1.0), _state("none", 0, [], "3"), _state("none", 0, [], true),
			_state("none", 0, [], BurrowCase.MAX_SOLD + 1),
		]
		var kept: Dictionary = _state("letter", 5, [RIME], 9)
		farm.burrow_end_state = kept.duplicate(true)
		var good: Dictionary = farm.farm_to_dict()
		var told: Array[int] = _ear(farm)
		for bad: Variant in bads:
			var save: Dictionary = good.duplicate(true)
			save["burrow_end_state"] = bad
			save["credits"] = farm.credits + 1
			var credits: int = farm.credits
			if BurrowCase.problem(bad) == "" or farm.farm_from_dict(save) == "":
				return "This book was let in: %s." % [bad]
			if farm.burrow_end_state != kept or farm.credits != credits or not told.is_empty():
				return "A refused farm changed or told something: %s." % [bad]
		# The size is looked at before what is in the list.
		if BurrowCase.problem(long) != BurrowCase.problem(_state("none", 0, CURLY, 0)):
			return "Too long a list is refused for its length: '%s'." % BurrowCase.problem(long)
		return "" if farm.farm_from_dict(good) == "" else "The good farm must load.")


# --- The soil --------------------------------------------------------------------------

func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 0.001


func test_warmth_sinks_smaller_and_later() -> String:
	var fade: float = 100.0 * sqrt(5.0e-7 * 88775.0 / PI)
	if not _near(BurrowCase.fade_cm(), fade) or absf(fade - 11.9) > 0.05:
		return "The swing fades over %s cm, got %s." % [fade, BurrowCase.fade_cm()]
	var swing_before: float = INF
	var late_before: float = -1.0
	# Depth, and the slice's own table of what it gives, to one decimal.
	for row: Array in [[0.0, 8.0, 0.0], [5.0, 5.3, 1.6], [10.0, 3.4, 3.2], [20.0, 1.5, 6.4], [30.0, 0.6, 9.6], [40.0, 0.3, 12.9]]:
		var depth: float = row[0]
		var swing: float = BurrowCase.swing_at(depth)
		var late: float = BurrowCase.hours_late(depth)
		if not _near(swing, 8.0 * exp(-depth / fade)) or not _near(late, depth / fade * 24.0 / TAU):
			return "At %s cm: a swing of %s, %s h late." % [depth, swing, late]
		if absf(swing - row[1]) > 0.051 or absf(late - row[2]) > 0.051:
			return "At %s cm the table says %s and %s, got %s and %s." % [depth, row[1], row[2], swing, late]
		if swing >= swing_before or late <= late_before:
			return "Deeper is steadier and later, not at %s cm." % depth
		swing_before = swing
		late_before = late
	return ""


func test_the_soil_is_warmest_when_the_wave_gets_there() -> String:
	for depth: float in [0.0, 7.0, 25.0]:
		var peak: float = 14.0 + BurrowCase.hours_late(depth)
		var swing: float = BurrowCase.swing_at(depth)
		if not _near(BurrowCase.temp_at(depth, peak, 21.0, 14.0), 21.0 + swing) or not _near(BurrowCase.temp_at(depth, peak + 24.0, 21.0, 14.0), 21.0 + swing):
			return "At %s cm it is warmest at %s h, and a day later." % [depth, peak]
		if not _near(BurrowCase.temp_at(depth, peak + 12.0, 21.0, 14.0), 21.0 - swing) or not _near(BurrowCase.temp_at(depth, peak + 6.0, 21.0, 14.0), 21.0):
			return "At %s cm it is coolest half a day on, and in the middle between." % depth
		for off: float in [-3.0, -0.5, 0.5, 3.0]:
			if BurrowCase.temp_at(depth, peak + off, 21.0, 14.0) >= BurrowCase.temp_at(depth, peak, 21.0, 14.0):
				return "At %s cm, %s h from the peak must be cooler." % [depth, off]
	return ""


func test_the_least_depth_holds_the_tolerance() -> String:
	for row: Array in [[3.0, 11.7], [2.5, 13.8], [0.4, 35.6]]:
		var depth: float = BurrowCase.least_depth_cm(row[0])
		if not _near(BurrowCase.swing_at(depth), row[0]) or absf(depth - row[1]) > 0.051:
			return "%s °C needs %s cm, got %s." % [row[0], row[1], depth]
	for wide: float in [8.0, 9.0, INF]:
		if not is_zero_approx(BurrowCase.least_depth_cm(wide)):
			return "%s °C is held on the surface." % wide
	for none: float in [0.0, -1.0, -INF]:
		if BurrowCase.least_depth_cm(none) != INF:
			return "No depth holds %s °C." % none
	return "" if is_zero_approx(BurrowCase.least_depth_cm(NAN)) else "A tolerance that is no number gives 0 cm."


func test_an_odd_depth_is_the_surface() -> String:
	for odd: float in [-1.0, -INF, INF, NAN]:
		if not _near(BurrowCase.swing_at(odd), 8.0) or not _near(BurrowCase.hours_late(odd), 0.0) or not _near(BurrowCase.temp_at(odd, 14.0, 21.0, 14.0), 29.0):
			return "A depth of %s counts as 0 cm." % odd
	return ""
