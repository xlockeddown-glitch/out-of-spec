extends RefCounted
## Slice 678: the finished words of data/somewhere_to_be.json ("Somewhere to Be") and
## data/curios.json (the curio boxes and the Prove-It Bench). The files are read raw, because
## DataManager takes the draft tag off as it loads them.

const FILES: Array[String] = ["somewhere_to_be", "curios"]
## Keys that start like this are notes, which a player never reads.
const NOTE_PREFIX: String = "_"
## Text that may keep the tag, by its path, and why. Nothing else may. Today nothing needs it: only
## the two notes about tuning numbers still have it.
const MAY_KEEP_TAG: Dictionary[String, String] = {}
## Keys whose text no player reads: the ids, the test a kind needs, and the colors. Names and
## units are shown, so they are checked like any other line.
const NOT_LINES: Array[String] = ["id", "test", "color"]
## How many values the code puts in each line. Every mark is a %s. A line that isn't here has none.
const MARKS: Dictionary[String, int] = {
	"somewhere_to_be/talked": 1,
	"somewhere_to_be/stars_value": 7,
	"somewhere_to_be/clock_value": 3,
	"somewhere_to_be/tape_value": 1,
	"somewhere_to_be/row_stars": 2,
	"somewhere_to_be/row_clock": 4,
	"somewhere_to_be/row_tape": 2,
	"somewhere_to_be/right_total": 1,
	"somewhere_to_be/hint_add": 4,
	"somewhere_to_be/hint_biggest": 3,
	"somewhere_to_be/hint_average": 1,
	"somewhere_to_be/hint_seconds": 3,
	"somewhere_to_be/hint_total": 3,
	"somewhere_to_be/right_improve": 1,
	"somewhere_to_be/hint_improve": 2,
	"somewhere_to_be/stone_set": 2,
	"somewhere_to_be/stone_position": 2,
	"somewhere_to_be/stone_clock": 2,
	"somewhere_to_be/stone_meaning": 2,
	"somewhere_to_be/ui_budget_head": 1,
	"somewhere_to_be/ui_whole": 1,
	"somewhere_to_be/ui_tenths": 1,
	"somewhere_to_be/ui_tell": 1,
	"somewhere_to_be/ui_total_is": 1,
	"somewhere_to_be/stay_day_0": 1,
	"somewhere_to_be/plate": 2,
	"curios/tests/two_baths/asks": 6,
	"curios/tests/two_baths/general": 3,
	"curios/tests/five_weighings/asks": 2,
	"curios/tests/five_weighings/general": 3,
	"curios/tests/two_runs/asks": 3,
	"curios/tests/two_runs/general": 4,
	"curios/tests/meter/asks": 3,
	"curios/tests/meter/general": 2,
	"curios/bench/boasts": 2,
	"curios/bench/one_boast": 2,
	"curios/bench/box": 2,
	"curios/bench/carrier": 1,
	"curios/bench/run": 1,
	"curios/bench/cost": 1,
	"curios/bench/otto_box": 1,
	"curios/bench/baths_done": 4,
	"curios/lines/featured": 1,
	"curios/lines/bunting": 1,
	"curios/lines/hands_full": 1,
	"curios/lines/wrong_test": 4,
	"curios/lines/verdict_lives": 4,
	"curios/lines/verdict_misses": 5,
	"curios/lines/boast_capped": 1,
	"curios/lines/shelf_full": 3,
}
## Every box's claim has one mark, its number, but this one: it is written out in words.
const CLAIM_WITHOUT_MARK: String = "curios/kinds/clock/claims/preposterous/words"
## Words that two places share on purpose.
const MAY_REPEAT: Dictionary[String, String] = {
	"Close": "the same button on both panels",
}
## [line, the words with the number, what the number is called in _facts()].
const FACT_WORDS: Array[Array] = [
	["somewhere_to_be/bad_part", "of the three", "parts"],
	["somewhere_to_be/bad_choice", "of the two", "choices"],
	["somewhere_to_be/right_improve", "Four times", "more sights"],
	["somewhere_to_be/ui_step_hint", "a quarter hour", "wrong hours"],
	["somewhere_to_be/ui_go_about", "eight finds", "letters"],
	["somewhere_to_be/ui_go_about", "every third morning", "letter days"],
	["somewhere_to_be/ui_stay_about", "eight notes", "letters"],
	["somewhere_to_be/ui_stay_about", "every third morning", "letter days"],
	["somewhere_to_be/ui_shelf_empty", "every third morning", "letter days"],
	["curios/lines/wrong", "1 hour", "bench hours"],
	["curios/lines/boast", "1 Boast", "boast"],
	["curios/tests/two_baths/name", "Two baths", "baths"],
	["curios/tests/five_weighings/name", "Five weighings", "weighings"],
	["curios/tests/five_weighings/asks", "Five weighings", "weighings"],
	["curios/tests/five_weighings/mistakes/largest", "all five", "weighings"],
	["curios/tests/five_weighings/general", "The five readings", "weighings"],
	["curios/tests/two_runs/name", "Two runs", "runs"],
	["curios/tests/two_runs/asks", "Two runs", "runs"],
	["curios/bench/baths_need", "Two baths", "baths"],
	["curios/bench/baths_need", "two numbers", "baths"],
]
const WORDS: Dictionary[String, float] = {
	"quarter": 0.25, "two": 2.0, "three": 3.0, "third": 3.0, "four": 4.0, "five": 5.0, "eight": 8.0,
}


func _raw(file: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	return raw if raw is Dictionary else {}


## Every line under `value`, as "path" -> text. Notes are left out, and so is what isn't a line.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if key.begins_with(NOTE_PREFIX):
				continue
			if value[key] is String and key in NOT_LINES:
				continue
			_walk(value[key], "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in FILES:
		_walk(_raw(file), file, out)
	return out


func _marks(path: String) -> int:
	if path.begins_with("curios/kinds/") and path.ends_with("/words"):
		return 0 if path == CLAIM_WITHOUT_MARK else 1
	return MARKS.get(path, 0)


## The number in a few words: "1 hour" is 1, "a quarter hour" is 0.25, "every third morning" is 3.
func _number(words: String) -> float:
	var found: RegExMatch = RegEx.create_from_string("\\d+(\\.\\d+)?").search(words)
	if found != null:
		return found.get_string().to_float()
	for word: String in words.to_lower().split(" "):
		if word in WORDS:
			return WORDS[word]
	return -1.0


## The numbers in the lines, as the case scripts and the number tables have them.
func _facts() -> Dictionary[String, float]:
	var budget: Dictionary = _raw("somewhere_to_be")["budget"]
	var stars: float = SomewhereCase.stars_m()
	var others: float = SomewhereCase.total_without("stars")
	var improved: float = SomewhereCase.fourfold_total()
	return {
		"parts": float(SomewhereCase.PARTS.size()),
		"choices": float(SomewhereCase.CHOICES.size()),
		# A mean's give or take goes down with the root of the count, so the count is the square.
		"more sights": stars * stars / (improved * improved - others * others),
		"wrong hours": float(budget["wrong_hours"]),
		"letters": float(SomewhereCase.AFTER_LINES),
		"letter days": float(budget["interval_days"]),
		"bench hours": CurioCase.wrong_minutes() / 60.0,
		"boast": float(CurioCase.boasts_total(CurioCase.with_boast({}, 0))),
		"baths": float([CurioCase.ICE_C, CurioCase.WARM_C].size()),
		"weighings": float((CurioCase.SCATTERS[0] as Array).size()),
		"runs": float(_clock_runs()),
	}


## How many runs the test gives a clock from the pile, or 0 when no clock turned up.
func _clock_runs() -> int:
	for day: int in 40:
		for i: int in CurioCase.finds_per_day():
			var found: Dictionary = CurioCase.find(1, day, i)
			if found["kind"] == CurioCase.CLOCK:
				return (found["readings"]["runs"] as Array).size()
	return 0


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 185:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG in lines[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, lines[path]]
		if lines[path].strip_edges() == "" or lines[path] != lines[path].strip_edges():
			return "%s is empty or has a space at an end: '%s'" % [path, lines[path]]
	return ""


func test_every_line_has_the_marks_the_code_fills_in() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in MARKS:
		if not path in lines:
			return "%s is gone." % path
	if not CLAIM_WITHOUT_MARK in lines:
		return "%s is gone." % CLAIM_WITHOUT_MARK
	for path: String in lines:
		var text: String = lines[path]
		if "{" in text or "}" in text:
			return "%s has a {field}, and nothing fills it: %s" % [path, text]
		if text.count("%s") != _marks(path) or text.count("%") != _marks(path):
			return "%s must have %d marks (%%s) and no other percent sign: %s" % [path, _marks(path), text]
	return ""


func test_no_two_lines_are_the_same() -> String:
	var said: Dictionary[String, String] = {}
	var lines: Dictionary[String, String] = _lines()
	for path: String in lines:
		var text: String = lines[path]
		if text in said and not text in MAY_REPEAT:
			return "%s and %s are the same line: %s" % [said[text], path, text]
		said[text] = path
	return ""


func test_every_number_in_a_line_is_the_games_number() -> String:
	var lines: Dictionary[String, String] = _lines()
	var facts: Dictionary[String, float] = _facts()
	for row: Array in FACT_WORDS:
		var text: String = lines.get(row[0], "")
		if not str(row[1]) in text:
			return "%s no longer says '%s': %s" % [row[0], row[1], text]
		if not is_equal_approx(facts[row[2]], _number(row[1])):
			return "%s says '%s', but %s is %s." % [row[0], row[1], row[2], facts[row[2]]]
	# "1 second in 100 years", in the seconds a day that the bench compares with.
	var clock: Dictionary = _raw("curios")["kinds"]["clock"]["claims"]["preposterous"]
	var a_day: float = 1.0 / (100.0 * 365.25)
	if not "1 SECOND IN 100 YEARS" in str(clock["words"]) or absf(float(clock["value"]) - a_day) > a_day * 0.001:
		return "The loudest clock's words and its number differ: %s, %s" % [clock["words"], clock["value"]]
	return ""


## A line can't name a digit that this test doesn't know, so a changed or new number is looked at.
func test_every_digit_is_listed() -> String:
	var known: Dictionary[String, String] = {
		"curios/lines/wrong": "1", "curios/lines/boast": "1", "curios/tests/meter/asks": "1",
		CLAIM_WITHOUT_MARK: "1 100 100",
	}
	var digits: RegEx = RegEx.create_from_string("\\d+(\\.\\d+)?")
	var lines: Dictionary[String, String] = _lines()
	for path: String in lines:
		var found: PackedStringArray = []
		for hit: RegExMatch in digits.search_all(lines[path]):
			found.append(hit.get_string())
		# Every noisemaker's level is claimed and measured at 1 m.
		var wanted: String = "1" if path.begins_with("curios/kinds/noisemaker/claims/") else known.get(path, "")
		if " ".join(found) != wanted:
			return "%s has the numbers '%s', not '%s': %s" % [path, " ".join(found), wanted, lines[path]]
	return ""


## The thermometer's puzzle is worked from the first dip in the third bath, and says so.
func test_the_bench_says_which_reading_counts() -> String:
	var asks: String = _lines()["curios/tests/two_baths/asks"]
	if not "first dip" in asks:
		return "The thermometer's question must say that the first dip counts: %s" % asks
	var readings: Dictionary = { "ice": 0.5, "warm": 41.3, "third": 25.0, "again": 25.4 }
	var solved: Dictionary = CurioCase.solve(CurioCase.THERMOMETER, readings, 0.5)
	readings["again"] = 24.6
	var other: Dictionary = CurioCase.solve(CurioCase.THERMOMETER, readings, 0.5)
	if not is_equal_approx(solved["answer"], other["answer"]):
		return "The second dip changes the answer."
	# Off comes the 0.5 of the ice, and then the scale that turns 40 degrees into 40.8.
	var third: float = (25.0 - 0.5) / ((41.3 - 0.5) / 40.0)
	if not is_equal_approx(solved["answer"], third):
		return "The third bath is %s, not %s." % [solved["answer"], third]
	var runs: String = _lines()["curios/tests/two_runs/asks"]
	for words: String in ["on average", "minus sign"]:
		if not words in runs:
			return "The clock's question must say '%s': %s" % [words, runs]
	# The mean of the two runs, and a clock that loses time has a minus sign.
	var clock: Dictionary = CurioCase.solve(CurioCase.CLOCK, { "runs": [-1.20, -1.80] }, 5.0)
	return "" if is_equal_approx(clock["answer"], -216.0) else "The clock gains %s s a day, not -216." % clock["answer"]
