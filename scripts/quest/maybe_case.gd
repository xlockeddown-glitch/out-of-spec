class_name MaybeCase
extends RefCounted
## The Maybe, Dr. Overton's test shed (slice 376).

const AREA: String = "the_maybe"
const TABLE: StringName = &"maybe_cases"
const MAX_ROWS: int = 24  # [PLACEHOLDER]
const PARTS: Array[String] = ["morning", "midday", "evening"]
## Morning starts with the game day, so the hour before dawn is still last evening.
const STARTS: Array[float] = [GameClock.DAY_START_HOUR, 11.0, 16.0]  # [PLACEHOLDER] midday, evening
const WALK_IN: String = "Dr. Overton's test shed is in the Lab Quarter. Walk in first."
const NO_CASE: String = "Open a case with Dr. Overton first."  # [PLACEHOLDER]
## What a test's own "kinds" may change (slice 378).
const KIND_KEYS: Array[String] = ["unit", "decimals", "resolution", "machine_label", "bench_label"]


static func clean() -> Dictionary:
	return { "open": "", "solved": [], "sign": "maybe", "case": {} }


static func _new_case() -> Dictionary:
	return { "stage": "look", "heard": [], "readings": [], "causes_out": [], "fixes_out": [],
		"clues": [], "cause": "", "fix": "" }


static func episode(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, id, "episodes")


static func episodes() -> Array[Dictionary]:
	return DataManager.get_records(TABLE, "episodes")


static func line(key: String) -> String:
	return DataManager.get_value(TABLE, key, "")


static func invite(farm: Node) -> void:
	if FarmCommands.guest or farm.maybe_invited or farm.maybe_state.open != "" or not farm.maybe_state.solved.is_empty():
		return
	farm.maybe_invited = true
	farm.post_phone(episode(unlocked(farm.maybe_state)).phone)


static func is_invitation(text: String) -> bool:
	for story: Dictionary in episodes():
		if text == story.phone:
			return true
	return text != "" and text == ending().get("phone", "")


## The last form, after every case (slice 379).
static func ending() -> Dictionary:
	var block: Variant = DataManager.get_value(TABLE, "ending", {})
	return block if block is Dictionary else {}


static func ending_open(farm: Node) -> bool:
	var state: Dictionary = farm.maybe_state
	return state.open == "" and ending().get("after", "") in state.solved and unlocked(state) == "" \
		and farm.maybe_ending == ""


static func _filled(text: Variant) -> bool:
	return text is String and text.strip_edges() != ""


## Why the ending block can't be shown, or "" (slice 379). Checked as the data loads.
static func ending_problem(block: Variant) -> String:
	if not block is Dictionary:
		return "needs an 'ending' object"
	var after: Variant = block.get("after")
	if not after is String or episode(after).is_empty():
		return "ending needs a known 'after'"
	for key: String in ["title", "phone", "confirm", "works", "tea"]:
		if not _filled(block.get(key)):
			return "ending needs a '%s' line" % key
	for key: String in ["opening", "closing"]:
		var lines: Variant = block.get(key)
		if not lines is Array or lines.is_empty():
			return "ending needs '%s' lines" % key
		for text: Variant in lines:
			if not _filled(text):
				return "ending needs '%s' lines" % key
	var choices: Variant = block.get("choices")
	if not choices is Array or choices.size() != 2:
		return "ending needs exactly two choices"
	var ids: Array[String] = []
	for choice: Variant in choices:
		if not choice is Dictionary:
			return "ending has a choice that is not an object"
		for key: String in ["id", "name", "about", "plaque", "done"]:
			if not _filled(choice.get(key)):
				return "ending choice needs a '%s'" % key
		if choice.id in ids:
			return "ending has two choices called '%s'" % choice.id
		ids.append(choice.id)
	return ""


static func unlocked(state: Dictionary) -> String:
	for story: Dictionary in episodes():
		if story.id not in state.solved and (story.after == "" or story.after in state.solved):
			return story.id
	return ""


static func kit(state: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in state.solved:
		rows.append(episode(id).kit)
	return rows


static func _find(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row.id == id:
			return row
	return {}


static func day_part(hour: float) -> String:
	# An exact change of part can come back a fraction early from the clock.
	hour = snappedf(hour, 0.000000001)  # [PLACEHOLDER]
	if hour >= STARTS[0] and hour < STARTS[1]:
		return PARTS[0]
	if hour >= STARTS[1] and hour < STARTS[2]:
		return PARTS[1]
	return PARTS[2]


static func next_part(hour: float) -> String:
	return PARTS[(PARTS.find(day_part(hour)) + 1) % PARTS.size()]


static func hours_to_next_part(hour: float) -> float:
	return fposmod(STARTS[PARTS.find(next_part(hour))] - hour, GameClock.HOURS_PER_DAY)


static func _base(test: Dictionary, part: String) -> float:
	return float(test.reads[part]) if test.reads is Dictionary else float(test.reads)


## The episode's units and labels, with this test's own "kinds" on top (slice 378).
static func kinds_of(story: Dictionary, test: Dictionary) -> Dictionary:
	return story.kinds.merged(test.get("kinds", {}), true)


## Why a story's units can't be read, or "" (slice 378). Checked as the data loads.
static func kinds_problem(story: Dictionary) -> String:
	var kinds: Variant = story.get("kinds")
	var tests: Variant = story.get("tests")
	if not kinds is Dictionary or not tests is Array:
		return "needs a 'kinds' object and a 'tests' list"
	for test: Variant in tests:
		if not test is Dictionary:
			return "has a test that is not an object"
		var extra: Variant = test.get("kinds", {})
		if not extra is Dictionary:
			return "test '%s' has 'kinds' that is not an object" % test.get("id", "")
		for key: Variant in extra:
			if key not in KIND_KEYS:
				return "test '%s' has an unknown kind '%s'" % [test.get("id", ""), key]
		var step: Variant = kinds.merged(extra, true).get("resolution")
		if not (step is float or step is int) or step <= 0:
			return "test '%s' needs a positive resolution" % test.get("id", "")
	return ""


static func values(story: Dictionary, test: Dictionary, part: String, seed_value: int) -> Array[float]:
	var step: float = kinds_of(story, test).resolution
	var base: float = _base(test, part)
	var rolls := RandomNumberGenerator.new()
	rolls.seed = seed_value
	var result: Array[float] = []
	for i: int in int(test.get("repeats", 1)):
		var wobble: int = rolls.randi_range(-1, 1) if test.has("repeats") else 0
		result.append(snappedf(base + wobble * step, step))
	return result


static func needs_problem(state: Dictionary) -> String:
	if state.open == "":
		return NO_CASE
	var needs: Dictionary = episode(state.open).needs
	var book: Dictionary = state.case
	if book.heard.size() < needs.witnesses:
		return "Ask both witnesses what they saw."  # [PLACEHOLDER]
	var seen: Dictionary = {}
	for row: Dictionary in book.readings:
		if row.compared:
			seen.get_or_add(row.test, {})[row.part] = true
	for id: String in needs.get("tests", []):
		if not seen.has(id):
			return needs.hint
	for id: String in needs.get("day_parts", {}):
		if seen.get(id, {}).size() < needs.day_parts[id]:
			return needs.hint
	return ""


## Keep the last comparison too, even if a newer pair still needs comparing.
static func _trim(rows: Array) -> void:
	if rows.size() <= MAX_ROWS:
		return
	var counts: Dictionary = {}
	var parts: Dictionary = {}
	var compared: Dictionary = {}
	for row: Dictionary in rows:
		var pair: Array = [row.test, row.part]
		counts[row.test] = counts.get(row.test, 0) + 1
		parts[pair] = parts.get(pair, 0) + 1
		if row.compared:
			compared[pair] = compared.get(pair, 0) + 1
	var most: int = 0
	var oldest: int = -1
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var pair: Array = [row.test, row.part]
		if parts[pair] == 1 or (row.compared and compared[pair] == 1):
			continue
		if counts[row.test] > most:
			most = counts[row.test]
			oldest = i
	rows.remove_at(oldest)


# --- The host (slice 376) -----------------------------------------------------

static func _guard(farm: Node, who: String, need_case: bool = true) -> String:
	if FarmCommands.guest:
		return "Only the host can change a case."  # [PLACEHOLDER]
	var why: String = farm.maybe_reach_problem(who)
	if why == "" and need_case and farm.maybe_state.open == "":
		return NO_CASE
	return why


static func open(farm: Node, id: String, who: String) -> String:
	var why: String = _guard(farm, who, false)
	if why != "":
		return why
	var state: Dictionary = farm.maybe_state
	if state.open != "" or id == "" or id != unlocked(state):
		return "That case isn't available."  # [PLACEHOLDER]
	state.open = id
	state.case = _new_case()
	state.sign = "maybe"
	farm.maybe_changed.emit()
	return ""


static func hear(farm: Node, id: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	var state: Dictionary = farm.maybe_state
	if _find(episode(state.open).witnesses, id).is_empty():
		return "That witness isn't on this case."  # [PLACEHOLDER]
	if id not in state.case.heard:
		state.case.heard.append(id)
		farm.maybe_changed.emit()
	return ""


static func hold_bench(farm: Node, on: bool, who: String) -> String:
	var why: String = _guard(farm, who, false)
	if why != "":
		return why
	var holder: String = farm.maybe_holder
	if holder != "" and holder != who and farm.maybe_reach_problem(holder) == "":
		return "%s is holding the bench end." % holder  # [PLACEHOLDER]
	var wanted: String = who if on else ""
	if holder != wanted:
		farm.maybe_holder = wanted
		farm.maybe_changed.emit()
	return ""


static func read(farm: Node, id: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if farm.maybe_holder == who:
		return "You're holding the bench end. Let go first."
	var state: Dictionary = farm.maybe_state
	var story: Dictionary = episode(state.open)
	var test: Dictionary = _find(story.tests, id)
	if test.is_empty():
		return "That test isn't on this case."  # [PLACEHOLDER]
	var partner: String = farm.maybe_holder
	if partner != "" and farm.maybe_reach_problem(partner) != "":
		partner = ""
		farm.maybe_holder = ""
	var day: int = GameClock.get_day_index()
	var part: String = day_part(GameClock.get_hour())
	var rows: Array = state.case.readings
	var samples := values(story, test, part, hash([farm.world_seed, id, day, part, rows.size()]))
	var fixed: bool = state.case.stage == "retest"
	var done: bool = fixed and id == story.retest.test
	if fixed:
		samples.fill(float(story.retest.value if done else test.reference))
	var row := { "test": id, "day": day, "part": part, "values": samples, "reference": float(test.reference),
		"by": who, "with": partner, "compared": partner == "" }
	rows.append(row)
	_trim(rows)
	if done:
		state.solved.append(state.open)
		state.open = ""
		state.case = {}
		state.sign = "yes"
		var next := unlocked(state)
		if next != "":
			farm.post_phone(episode(next).phone)
		elif ending().get("phone", "") != "":
			farm.post_phone(ending().phone)
		for player: String in [row.by, row.with]:
			if player != "":
				farm._award_xp("calibrate_player", player)  # [PLACEHOLDER] one bench calibration each
				NpcMoods.event(farm, "quest_done", "", player, "tibby")
	farm.maybe_changed.emit()
	return ""


static func compare(farm: Node, index: int, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	var rows: Array = farm.maybe_state.case.readings
	if index < 0 or index >= rows.size():
		return "Choose a reading to compare."  # [PLACEHOLDER]
	if not rows[index].compared:
		rows[index].compared = true
		farm.maybe_changed.emit()
	return ""


static func choose(farm: Node, id: String, fixing: bool, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	var state: Dictionary = farm.maybe_state
	var book: Dictionary = state.case
	if book.stage != ("fix" if fixing else "look"):
		return "That step isn't open."  # [PLACEHOLDER]
	if not fixing:
		why = needs_problem(state)
		if why != "":
			return why
	var deck: String = "fixes" if fixing else "causes"
	var card: Dictionary = _find(episode(state.open)[deck], id)
	if card.is_empty() or id in book.clues:
		return "Choose another card."  # [PLACEHOLDER]
	if not card.get("right", false):
		var days: float = DataManager.get_number(TABLE, "wrong_hours", 1.0) / GameClock.HOURS_PER_DAY  # [PLACEHOLDER]
		if GameClock.waits_within(days):
			return GameState.NO_TIME_TONIGHT
		book[deck + "_out"].append(id)
		book.clues.append(id)
		state.sign = "oops"
		GameClock.advance(days)
		NpcMoods.event(farm, "case_wrong", "", who, "tibby")
	elif fixing:
		book.fix = id
		book.stage = "retest"
		state.sign = "maybe"
	else:
		book.cause = id
		book.stage = "fix"
	farm.maybe_changed.emit()
	return ""


static func tea(farm: Node, who: String) -> String:
	var why: String = _guard(farm, who, false)
	if why != "":
		return why
	var hour: float = GameClock.get_hour()
	var days: float = hours_to_next_part(hour) / GameClock.HOURS_PER_DAY
	if GameClock.waits_within(days):
		return GameState.NO_TIME_TONIGHT
	if day_part(hour) == "evening" or hour < GameClock.DAY_START_HOUR:
		return "Come back in the morning for more tea."  # [PLACEHOLDER]
	GameClock.advance(days)
	farm.maybe_changed.emit()
	return ""


## Sign Dr. Overton's form: what becomes of the old thermometer (slice 379).
static func sign_out(farm: Node, choice: String, who: String) -> String:
	var why: String = _guard(farm, who, false)
	if why != "":
		return why
	if farm.maybe_ending != "":
		return "The form is already signed."  # [PLACEHOLDER]
	if not ending_open(farm):
		return "There's nothing to sign yet."  # [PLACEHOLDER]
	if _find(ending().get("choices", []), choice).is_empty():
		return "Choose one of the two."  # [PLACEHOLDER]
	farm.maybe_ending = choice
	NpcMoods.event(farm, "quest_done", "", who, "tibby")
	farm.maybe_changed.emit()
	return ""


# --- Saves (slice 376) --------------------------------------------------------

static func _matches(raw: Variant, blank: Dictionary) -> bool:
	if not raw is Dictionary or raw.size() != blank.size():
		return false
	for key: Variant in raw:
		if not key is String or not blank.has(key) or typeof(raw[key]) != typeof(blank[key]):
			return false
	return true


static func problem(raw: Variant) -> String:
	var progress := clean()
	if not _matches(raw, progress):
		return "'maybe_state' has the wrong keys or types."
	for id: Variant in raw.solved:
		if not id is String or id == "" or id != unlocked(progress):
			return "'maybe_state' has a bad solved list."
		progress.solved.append(id)
	if raw.open == "":
		if not raw.case.is_empty() or raw.sign != ("maybe" if raw.solved.is_empty() else "yes"):
			return "'maybe_state' has no open case for that sign or notebook."
		return ""
	if raw.open != unlocked(progress):
		return "'maybe_state' has a locked or solved case open."
	var story: Dictionary = episode(raw.open)
	var book: Dictionary = raw.case
	if not _matches(book, _new_case()):
		return "'maybe_state' case has the wrong keys or types."
	if not _valid_ids(book.heard, story.witnesses) or not _valid_ids(book.causes_out, story.causes) \
			or not _valid_ids(book.fixes_out, story.fixes) or book.clues != book.causes_out + book.fixes_out:
		return "'maybe_state' has bad witnesses or clues."
	if book.stage not in ["look", "fix", "retest"]:
		return "'maybe_state' has a bad stage."
	if book.stage == "look":
		if book.cause != "" or not book.fixes_out.is_empty():
			return "'maybe_state' has a cause or fixes too soon."
	elif not _find(story.causes, book.cause).get("right", false):
		return "'maybe_state' needs the right cause."
	if book.stage == "retest":
		if not _find(story.fixes, book.fix).get("right", false):
			return "'maybe_state' needs the right fix."
	elif book.fix != "":
		return "'maybe_state' has a fix too soon."
	var oops: bool = not book.clues.is_empty() and book.stage != "retest"
	if raw.sign != ("oops" if oops else "maybe"):
		return "'maybe_state' has the wrong sign."
	if book.readings.size() > MAX_ROWS:
		return "'maybe_state' has too many readings."
	for row: Variant in book.readings:
		if not _valid_row(row, story, book.stage == "retest"):
			return "'maybe_state' has a bad reading."
	if (book.stage != "look" or oops) and needs_problem(raw) != "":
		return "'maybe_state' has a guess without the evidence."
	return ""


## Why a saved 'maybe_ending' can't load next to that save's maybe_state, or "" (slice 379).
static func ending_save_problem(raw: Variant, state: Variant) -> String:
	if not raw is String or (raw != "" and _find(ending().get("choices", []), raw).is_empty()):
		return "'maybe_ending' must be \"\" or a known choice."
	if raw == "":
		return ""
	if not state is Dictionary or state.get("open") != "" or not state.get("solved") is Array:
		return "'maybe_ending' is chosen before every case is solved."
	for story: Dictionary in episodes():
		if story.id not in state.solved:
			return "'maybe_ending' is chosen before every case is solved."
	return ""


static func _valid_ids(ids: Array, choices: Array) -> bool:
	var seen: Array[String] = []
	for id: Variant in ids:
		if not id is String or id in seen:
			return false
		var entry: Dictionary = _find(choices, id)
		if entry.is_empty() or entry.get("right", false):
			return false
		seen.append(id)
	return true


static func _valid_row(row: Variant, story: Dictionary, fixed: bool) -> bool:
	if not _matches(row, { "test": "", "part": "", "day": 0, "values": [], "reference": 0.0,
			"by": "", "with": "", "compared": false }):
		return false
	if row.part not in PARTS or row.day < 1 or row.by == "" or row.by == row.with or (row.with == "" and not row.compared):
		return false
	for who: String in [row.by, row.with]:
		if who == GameState.MANAGER_ID or who.length() > CoopSession.MAX_TEXT or who.strip_edges() != who:
			return false
	var test: Dictionary = _find(story.tests, row.test)
	if test.is_empty() or row.reference != test.reference or row.values.size() != int(test.get("repeats", 1)):
		return false
	var step: float = kinds_of(story, test).resolution
	var base: float = _base(test, row.part)
	var allowed: Array[float] = [snappedf(base, step)]
	if test.has("repeats"):
		allowed.append(snappedf(base - step, step))
		allowed.append(snappedf(base + step, step))
	var can_be_fixed: bool = fixed and row.test != story.retest.test
	var can_be_faulty: bool = true
	for sample: Variant in row.values:
		if not sample is float or not is_finite(sample):
			return false
		can_be_fixed = can_be_fixed and sample == row.reference
		can_be_faulty = can_be_faulty and sample in allowed
	return can_be_fixed or can_be_faulty
