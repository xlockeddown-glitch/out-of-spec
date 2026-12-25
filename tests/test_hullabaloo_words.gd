extends RefCounted
## Slice 679: the finished words of Hullabaloo: the town, the Hullabaloo Run, the Claim Duel with
## BIG LOUD and the cards of the first meetings. The files are read raw, because DataManager takes
## the draft tag off as it loads them.

const FILES: Array[String] = ["loudest", "hullabaloo", "hullabaloo_run", "slam_cards"]
## Keys that start like this are notes, which a player never reads.
const NOTE_PREFIX: String = "_"
## Text that may keep the tag, by its path, and why. Nothing else may. Today nothing needs it: only
## the two notes about tuning numbers still have it.
const MAY_KEEP_TAG: Dictionary[String, String] = {}
## Keys whose text no player reads: ids, the kind of a gadget, picture names and colors.
const NOT_LINES: Array[String] = ["id", "kind", "art", "color"]
## How many values each line has to take. Every mark is a %s. A line that isn't here has none.
## This table is written by hand from the case scripts, so a new value there has to be added here too.
const MARKS: Dictionary[String, int] = {
	"loudest/lines/panel_measured": 2,
	"loudest/lines/otto_lent": 1,
	"loudest/lines/calibrator": 1,
	"loudest/lines/screen_db": 1,
	"loudest/lines/known_claim": 2,
	"loudest/lines/known_correction": 1,
	"loudest/lines/known_reading": 2,
	"loudest/lines/known_real": 2,
	"loudest/lines/known_times": 1,
	"loudest/lines/read": 1,
	"loudest/lines/drop": 2,
	"loudest/lines/mark_near": 1,
	"loudest/lines/mark_far": 1,
	"loudest/lines/q_correct": 2,
	"loudest/lines/q_walk_near": 1,
	"loudest/lines/q_level": 2,
	"loudest/lines/q_power": 4,
	"loudest/lines/q_walk_far": 1,
	"loudest/lines/q_crowd": 3,
	"loudest/lines/rule": 3,
	"loudest/lines/rule_row": 2,
	"loudest/lines/q_show": 3,
	"loudest/lines/pick": 1,
	"loudest/lines/cost": 1,
	"loudest/lines/hint_correct_sign": 3,
	"loudest/lines/hint_correct": 4,
	"loudest/lines/hint_level_raw": 1,
	"loudest/lines/hint_level_wrong_way": 1,
	"loudest/lines/hint_level": 3,
	"loudest/lines/hint_power": 4,
	"loudest/lines/hint_crowd_divided": 1,
	"loudest/lines/hint_crowd_once": 3,
	"loudest/lines/hint_crowd_raw": 2,
	"loudest/lines/hint_crowd": 4,
	"hullabaloo/lines/voucher_total": 1,
	"hullabaloo/lines/box": 3,
	"hullabaloo/lines/dug": 2,
	"hullabaloo/lines/carrying": 2,
	"hullabaloo/lines/shelf_piece": 5,
	"hullabaloo/places/Junk/says": 1,
	"hullabaloo_run/pieces/whisperer/claim_words": 1,
	"hullabaloo_run/pieces/scale/claim_words": 1,
	"hullabaloo_run/pieces/scale/verdict": 1,
	"hullabaloo_run/pieces/clock/claim_words": 1,
	"hullabaloo_run/pieces/clock/verdict": 1,
	"hullabaloo_run/pieces/gray/claim_words": 1,
}
## Words that places share on purpose, and the lines that say them. Nowhere else may.
const MAY_REPEAT: Dictionary[String, Array] = {
	# Both marks for the meter show their distance.
	"%s m": ["loudest/lines/mark_near", "loudest/lines/mark_far"],
	# The same action at several places.
	"Read": ["hullabaloo/places/Junk/verb", "hullabaloo/places/FieldHouse/verb", "hullabaloo/places/Gantry/verb", "hullabaloo/places/Homes/verb"],
	"Look": ["hullabaloo/places/Goat/verb", "hullabaloo/places/FreeA/verb", "hullabaloo/places/FreeB/verb", "hullabaloo/places/FreeC/verb"],
	# Three signs, one joke.
	"FREE SCENERY": ["hullabaloo/places/FreeA/sign", "hullabaloo/places/FreeB/sign", "hullabaloo/places/FreeC/sign"],
	# The name, in the duel and on the card.
	"BIG LOUD": ["loudest/lines/big_loud", "slam_cards/cards/big_loud/name"],
}
## [line, the words with the number, what the number is called in _facts()].
const FACT_WORDS: Array[Array] = [
	["loudest/lines/loud_measured", "a hundred", "real level"],
	["loudest/lines/otto_measured", "A hundred dB", "real level"],
	["loudest/lines/otto_measured", "one meter", "claim meters"],
	["loudest/lines/loud_powered", "ten thousand times", "times"],
	["loudest/lines/right_power", "Ten thousand times", "times"],
	["loudest/lines/q_power", "ten times", "step times"],
	["loudest/lines/hint_power", "ten times", "step times"],
	["loudest/lines/hint_crowd_once", "one doubling", "first doubling"],
	["loudest/lines/cost_one", "one hour", "duel hours"],
	["loudest/lines/wrong", "An hour", "duel hours"],
	["hullabaloo/places/Homes/says", "Eleven people", "people"],
	["hullabaloo/signs/2", "ELEVEN FANS", "people"],
	["hullabaloo_run/pieces/clock/verdict", "two runs", "clock runs"],
	["hullabaloo_run/lines/wrong", "An hour", "bench hours"],
]
const WORDS: Dictionary[String, float] = {
	"a": 1.0, "an": 1.0, "one": 1.0, "two": 2.0, "three": 3.0, "four": 4.0, "five": 5.0, "six": 6.0,
	"seven": 7.0, "eight": 8.0, "nine": 9.0, "ten": 10.0, "eleven": 11.0, "twelve": 12.0,
}
## The other words for a number. A line with one of them has to be looked at too.
const MORE_WORDS: String = ("zero|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty"
		+ "|sixty|seventy|eighty|ninety|hundred|thousand|million|billion|dozen|half|quarter|once|twice|both"
		+ "|first|second|third|fourth|fifth|sixth|seventh|eighth|ninth|tenth|eleventh|double|pair")
## Every number a line names, in digits or words. A new or changed one has to be looked at here.
const NUMBERS: Dictionary[String, String] = {
	"loudest/lines/loud_measured": "hundred",
	"loudest/lines/loud_powered": "ten thousand",
	"loudest/lines/otto_measured": "hundred one",
	"loudest/lines/q_power": "ten",
	"loudest/lines/cost_one": "one",
	"loudest/lines/right_power": "ten thousand",
	"loudest/lines/hint_power": "ten",
	"loudest/lines/hint_crowd_once": "one",
	"loudest/lines/already": "one",
	"hullabaloo/lines/leaflet": "third one",
	"hullabaloo/lines/voucher_held": "first once",
	"hullabaloo/lines/phobos_first": "once",
	"hullabaloo/places/Junk/says": "one",
	"hullabaloo/places/Homes/says": "eleven nine one one",
	"hullabaloo/places/FreeA/says": "one",
	"hullabaloo/places/FreeC/says": "twice",
	"hullabaloo/places/Gantry/says": "first",
	"hullabaloo_run/lines/open_last": "first",
	"slam_cards/cards/pru/line": "first",
	"hullabaloo/signs/2": "eleven one",
	"hullabaloo_run/pieces/whisperer/name": "9000",
	"hullabaloo_run/pieces/scale/name": "four",
	"hullabaloo_run/pieces/clock/verdict": "two",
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
			var row: Variant = value[i]
			var part: String = str(row["id"]) if row is Dictionary and row.has("id") else str(i)
			_walk(row, "%s/%s" % [path, part], out)
	elif value is Dictionary:
		for key: String in value:
			if key.begins_with(NOTE_PREFIX) or (value[key] is String and key in NOT_LINES):
				continue
			_walk(value[key], "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in FILES:
		_walk(_raw(file), file, out)
	return out


## The number at the start of a few words: "ten thousand times" is 10000, "An hour" is 1.
func _number(words: String) -> float:
	var total: float = -1.0
	for word: String in words.to_lower().split(" "):
		if word.is_valid_float():
			return word.to_float()
		if word in WORDS:
			total = WORDS[word]
		elif word in ["hundred", "thousand"]:
			total *= 100.0 if word == "hundred" else 1000.0
		else:
			break
	return total


## The numbers in the lines, as the case scripts and the number tables have them.
func _facts() -> Dictionary[String, float]:
	var pieces: Dictionary = _raw("hullabaloo_run")["pieces"]
	return {
		"real level": LoudCase.real_near(),
		"claim meters": LoudCase.num("claim_m"),
		"times": float(LoudCase.times()),
		"step times": pow(10.0, LoudCase.num("power_step_db") / 10.0),
		"first doubling": log(float(_raw("loudest")["doublings"][0]) / LoudCase.num("claim_m")) / log(2.0),
		"duel hours": LoudCase.num("wrong_minutes") / 60.0,
		"people": _homes_people(),
		"clock runs": float((pieces["clock"]["readings"]["runs"] as Array).size()),
		"bench hours": float(_raw("hullabaloo_run")["wrong_minutes"]) / 60.0,
	}


## The people the sign at the homes counts one by one.
func _homes_people() -> float:
	var says: String = _lines()["hullabaloo/places/Homes/says"]
	var sum: float = 0.0
	for word: String in says.get_slice(".", 1).to_lower().replace(",", "").split(" ", false):
		if word != "a" and word != "an":
			sum += WORDS.get(word, 0.0)
	return sum


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 170:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG.strip_edges() in lines[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, lines[path]]
		if lines[path].strip_edges() == "" or lines[path] != lines[path].strip_edges():
			return "%s is empty or has a space at an end: '%s'" % [path, lines[path]]
	return ""


func test_every_line_has_the_marks_the_code_fills_in() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in MARKS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var text: String = lines[path]
		var marks: int = MARKS.get(path, 0)
		if "{" in text or "}" in text:
			return "%s has a {field}, and nothing fills it: %s" % [path, text]
		if text.count("%s") != marks or text.count("%") != marks:
			return "%s must have %d marks (%%s) and no other percent sign: %s" % [path, marks, text]
	return ""


func test_no_two_lines_are_the_same() -> String:
	var said: Dictionary[String, String] = {}
	var lines: Dictionary[String, String] = _lines()
	for path: String in lines:
		var text: String = lines[path]
		if text in said and not (path in MAY_REPEAT.get(text, []) and said[text] in MAY_REPEAT[text]):
			return "%s and %s are the same line: %s" % [said[text], path, text]
		said[text] = path
	return ""


func test_every_number_in_a_line_is_the_games_number() -> String:
	var lines: Dictionary[String, String] = _lines()
	var facts: Dictionary[String, float] = _facts()
	for row: Array in FACT_WORDS:
		var text: String = lines.get(row[0], "")
		# Whole numbers only: "one meter" isn't found in "twenty-one meters", nor "a hundred" in "a hundred and fifty",
		# "a hundred and Fifty", "a hundred and 50" or "a hundred and a half".
		# A capital after a line break starts a new count: "ELEVEN FANS", then "AND ONE GOAT".
		var more: String = "(?!(\\W+and)?\\W+(%s)\\b)(?!(?i:([^\\w\\n]+and([^\\w\\n]+an?)?)?[^\\w\\n]+(\\d|(%s)\\b)))" % [_number_words(), _number_words()]
		if RegEx.create_from_string("(?<![\\w.-])%s(?!\\w)%s" % [row[1], more]).search(text) == null:
			return "%s no longer says '%s': %s" % [row[0], row[1], text]
		if not is_equal_approx(facts[row[2]], _number(row[1])):
			return "%s says '%s', but %s is %s." % [row[0], row[1], row[2], facts[row[2]]]
	return ""


## The words that name a number, for a search. "A" and "an" are left out: most of them name none.
func _number_words() -> String:
	return "%s|%s" % ["|".join(WORDS.keys().filter(func(word: String) -> bool: return word != "a" and word != "an")), MORE_WORDS]


## A line can't name a number that this test doesn't know, in digits or in words.
func test_every_number_is_listed() -> String:
	var numbers: RegEx = RegEx.create_from_string("(?i)\\b(\\d+(\\.\\d+)?|%s)\\b" % _number_words())
	var lines: Dictionary[String, String] = _lines()
	for path: String in lines:
		var found: PackedStringArray = []
		for hit: RegExMatch in numbers.search_all(lines[path]):
			found.append(hit.get_string().to_lower())
		if " ".join(found) != NUMBERS.get(path, ""):
			return "%s has the numbers '%s', not '%s': %s" % [path, " ".join(found), NUMBERS.get(path, ""), lines[path]]
	return ""


## The refusal says that Bunting asks once Otto's bench quest is done, and the quest table must agree.
func test_the_duel_waits_for_ottos_bench_quest() -> String:
	for quest: Dictionary in _raw("quests")["quests"]:
		if quest["id"] == LoudCase.QUEST_ID:
			var extra: Array = ["any_gate", "after"].filter(func(key: String) -> bool: return quest.has(key))
			var alone: bool = quest["gates"] == { "quest_done": "four_decimals" } and extra.is_empty()
			return "" if alone and quest["giver"] == "bunting" else "The duel waits for something else: gates %s, giver %s, extra keys %s." % [quest["gates"], quest["giver"], extra]
	return "The duel's quest is gone."
