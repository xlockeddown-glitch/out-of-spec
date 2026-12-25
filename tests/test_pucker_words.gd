extends RefCounted
## Slice 673: the Pucker Lake quest line's finished text. The files are read raw, because
## DataManager takes the draft tag off as it loads them. Odile's everyday talk (character_odile.json)
## is not part of the quest line, and is still a draft.

const PUCKER: String = "res://data/pucker.json"
const QUESTS: Array[String] = ["pucker_up", "ten_times_sourer", "the_stone_that_quit", "how_much_lake", "one_drop_at_a_time", "fan_nine", "opening_day"]
## The other files with Pucker Lake rows in them, and the lists those rows are in.
const SHARED: Dictionary[String, String] = {
	"res://data/fish.json": "pucker_lake",
	"res://data/skills.json": "pucker_lake",
	"res://data/quest_places.json": "pucker_shore",
}
const SCRIPT_FOLDERS: Array[String] = ["res://scripts/quest", "res://scripts/ui", "res://scripts/world"]
## The fact each of these hints is there for: without it the hint sends the player the wrong way.
const CLUES: Dictionary[String, String] = {
	"hint_rust_1_8": "ten times",
	"hint_rust_2": "ten times",
	"hint_middling": "Lower is sourer",
	"hint_soaked": "white under an orange skin",
}
## Text that may keep the tag, and why. Nothing else may.
const MAY_KEEP_TAG: Dictionary[String, String] = {
	"_note": "for whoever edits the file: numbers still to be tuned",
	"_quests_note": "for whoever edits the file: numbers still to be tuned",
	"_q34_note": "for whoever edits the file: numbers still to be tuned",
	"_q5_note": "for whoever edits the file: numbers still to be tuned",
}
## The fields each line is filled with, in the order they stand. A line not named here has none.
const FIELDS: Dictionary[String, Array] = {
	"pucker/opening_scene/clock": ["m", "s"],
	"pucker/say_flow": ["name", "l", "min", "flow"],
	"pucker/say_ph": ["name", "ph"],
	"pucker/clock": ["m", "s"],
	"pucker/bench_picked": ["text"],
	"pucker/fished_after": ["with"],
	"pucker/row_bottle": ["label"],
	"pucker/set_lead": ["with"],
	"pucker/read_one": ["with"],
	"pucker/read_two": ["with"],
	"pucker/sours_row": ["l", "min"],
	"pucker/sours_value": ["flow", "ph"],
	"pucker/sours_times_choice": ["n"],
	"pucker/hint_none": ["l7", "l7"],
	"pucker/hint_only_7": ["l3", "r3"],
	"pucker/hint_only_3": ["l3", "l7", "r7"],
	"pucker/hint_only_10": ["l7", "r7"],
	"pucker/hint_3_10": ["l7", "r7"],
	"pucker/hint_rust_2": ["p_middling", "p_rust"],
	"pucker/verb_drop": ["square"],
	"pucker/say_weigh_in": ["in_kg"],
	"pucker/say_weigh_out": ["out_kg"],
	"pucker/say_weigh_drum": ["drum_out"],
	"pucker/say_line": ["s1", "r1", "s2", "r2"],
	"pucker/say_drop": ["square", "depth"],
	"pucker/done_basket": ["out_kg"],
	"pucker/done_drum": ["drum_in"],
	"pucker/done_q3": ["drum_out", "pct", "expected"],
	"pucker/done_volume": ["vol"],
	"pucker/done_q4": ["vol"],
	"pucker/drops_row_stick_val": ["s1", "r1", "s2", "r2"],
	"pucker/drops_row_square_val": ["side", "side", "area"],
	"pucker/hint_stone": ["s_in", "s_out"],
	"pucker/hint_scale": ["check", "check"],
	"pucker/q4_lead": ["end"],
	"pucker/row_jar_val": ["ml"],
	"pucker/row_base_val": ["mol"],
	"pucker/jar_tube": ["ml"],
	"pucker/jar_ph": ["ph"],
	"pucker/row_tube": ["n"],
	"pucker/row_tube_val": ["from", "to"],
	"pucker/row_sure": ["pct"],
	"pucker/row_sack_val": ["pure"],
	"pucker/row_stone_val": ["g"],
	"pucker/hint_sack": ["pure"],
	"pucker/say_forgot": ["start", "kg"],
	"pucker/done_dosed": ["kg", "spread"],
	"pucker/dosed_math": ["used", "acid", "kg"],
	"pucker/dosed_margin": ["doubt", "safe", "low", "high", "under", "over"],
	"pucker/row_ph": ["ph"],
	"pucker/done_q5": ["half_kg", "half_ph"],
	"pucker/verb_probe": ["drain"],
	"pucker/say_probe": ["name", "value", "note"],
	"pucker/q5_row_day": ["kg"],
	"pucker/q5_choice": ["n"],
	"pucker/drains_lead": ["slope", "kelvin", "neutral"],
	"pucker/drains_row": ["drain"],
	"pucker/drains_temp": ["c"],
	"pucker/hint_seven": ["warmer"],
	"pucker/done_log": ["days_now", "days_first"],
	"pucker/done_door": ["nine_ph", "seven_ph"],
	"pucker/done_q6": ["years", "oxygen", "low_kg", "days_low"],
	"pucker/say_fan_wendell": ["initials"],
	"pucker/q6_lead": ["limit"],
	"pucker/q6_row": ["jar", "ph"],
	"pucker/q6_lime": ["lime"],
	"pucker/q6_aluminum": ["metal"],
	"pucker/done_jars": ["acid", "volume", "mol", "full", "most"],
	"pucker/say_most": ["most"],
	"pucker/jars_lead": ["most"],
	"pucker/jars_ask": ["end"],
	"pucker/poured_lead": ["used"],
	"pucker/poured_rule": ["pure", "grams", "two"],
	"pucker/done_clear": ["settled"],
}
const LISTED_HINTS: int = 34


## Every text under `value`, as "path" -> text. Keys with a note's name are left out.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if not key in MAY_KEEP_TAG:
				_walk(value[key], "%s/%s" % [path, key], out)


func _raw_file(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Every line of the quest line: the lake's own file, and what the seven quests say.
func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	_walk(_raw_file(PUCKER), "pucker", out)
	for quest: Dictionary in _raw_file("res://data/quests.json")["quests"]:
		if not quest["id"] in QUESTS:
			continue
		var path: String = "quests/%s" % quest["id"]
		out[path + "/title"] = quest["title"]
		out[path + "/offer_line"] = quest["offer_line"]
		out[path + "/phone"] = quest["rewards"]["phone"]
		for step: Dictionary in quest["steps"]:
			out["%s/%s" % [path, step["id"]]] = step["text"]
	return out


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 380:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG in lines[path]:
			return "%s is still a draft: %s" % [path, lines[path]]
	var rows: int = 0
	for file: String in SHARED:
		for text: String in FileAccess.get_file_as_string(file).split("\n"):
			if SHARED[file] in text:
				rows += 1
				if PlayerText.TAG in text:
					return "%s has a draft row: %s" % [file, text.strip_edges()]
	if rows < 15:
		return "Only %d rows were read in the shared files." % rows
	return _tag_in_scripts()


## In the scripts the tag may stand in a comment (a size still to be tuned), never in the code.
func _tag_in_scripts() -> String:
	var read: int = 0
	for folder: String in SCRIPT_FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if not file.begins_with("pucker_") or file.get_extension() != "gd":
				continue
			read += 1
			for text: String in FileAccess.get_file_as_string("%s/%s" % [folder, file]).split("\n"):
				if PlayerText.TAG in text and not text.strip_edges().begins_with("#"):
					return "%s shows a draft: %s" % [file, text.strip_edges()]
	return "" if read >= 5 else "Only %d scripts were read." % read


func _fields_in(text: String) -> Array[String]:
	var out: Array[String] = []
	var find := RegEx.create_from_string("\\{(\\w+)\\}")
	for found: RegExMatch in find.search_all(text):
		out.append(found.get_string(1))
	return out


func test_every_line_has_the_fields_the_code_fills() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in FIELDS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var want: Array[String] = []
		want.assign(FIELDS.get(path, []))
		var got: Array[String] = _fields_in(lines[path])
		if got != want:
			return "%s has the fields %s, not %s." % [path, got, want]
		if lines[path].count("{") != want.size() or lines[path].count("}") != want.size() or "%s" in lines[path] or "%d" in lines[path]:
			return "%s has a broken field: %s" % [path, lines[path]]
	# The code's own words fill every one of Odile's answers.
	var words: Dictionary = PuckerCase._done_words()
	for path: String in FIELDS:
		var key: String = path.trim_prefix("pucker/")
		if key.begins_with("done_") and "{" in PuckerCase.line(key).format(words):
			return "%s is shown with a raw field." % key
	return ""


## What gives each question's answer away: its number, or its name where it is no number. For the
## bottles it is the pair as the page names it and the lake's true pH: a hint has to name a bottle
## to say what the meter reads in it.
func _answers() -> Dictionary[String, Array]:
	var ph: String = PuckerCase.lake_value("3+7")
	return {
		"fished": [PuckerCase._with("3+7"), ph],
		"set": [PuckerCase._with("3+7"), ph],
		"sours": ["100", "hundred", "ten times ten", "Rust"],
		"basket": ["coat", "coated", "rust"],
		"drops": [str(roundi(PuckerCase.lake_volume_m3()))],
		"titrated": [PuckerCase.dose_choices()[2], PuckerCase.doubt_choices()[1]],
		"q5": [PuckerCase.log_choices()[2], "nine"],
		"drains": [PuckerCase.sourest_drain(), PuckerCase.line("drain_" + PuckerCase.sourest_drain())],
		"q6": ["B"],
		"poured": [PuckerCase.top_up_choices()[1]],
	}


## A number without the zeros at its end: 3.5 gives 3.50 away as well.
func _short(number: String) -> String:
	return number.rstrip("0").trim_suffix(".") if "." in number else number


## Is `answer` in `text` as a whole word or number? 9 is not in 9.5, nor in 19.
func _says(text: String, answer: String) -> bool:
	var whole := RegEx.create_from_string("(?i)(?<![\\w.])%s(?!\\w|\\.\\d)" % answer.replace(".", "\\."))
	return whole.search(text) != null


func test_hints_keep_their_clue() -> String:
	for key: String in CLUES:
		if not CLUES[key] in PuckerCase.line(key):
			return "%s lost its clue: %s" % [key, PuckerCase.line(key)]
	return ""


func test_hints_differ_and_never_give_the_answer() -> String:
	if _short("3.50") != "3.5" or _short("20") != "20":
		return "The test cannot shorten a number."
	if not _says("It is 9.", "9") or _says("It is 9.5, or 19.", "9") or not _says("Jar b, then.", "B"):
		return "The test cannot find an answer in a line."
	var answers: Dictionary[String, Array] = _answers()
	var seen: int = 0
	for mark: String in PuckerCase.MISSES:
		var misses: Array = PuckerCase.MISSES[mark]
		if misses.is_empty():
			continue
		if not mark in answers:
			return "The test has no answer for %s." % mark
		var said: Dictionary[String, String] = {}
		for miss: String in misses:
			var hint: String = PuckerCase.hint(miss)
			seen += 1
			if hint == "" or "{" in hint:
				return "The hint %s shows as '%s'." % [miss, hint]
			if hint in said:
				return "%s and %s have the same hint: %s" % [said[hint], miss, hint]
			said[hint] = miss
			for answer: String in answers[mark]:
				if answer == "":
					return "The answer to %s is empty." % mark
				if _says(hint, answer) or _says(hint, _short(answer)):
					return "The hint %s gives the answer to %s (%s): %s" % [miss, mark, answer, hint]
	return "" if seen == LISTED_HINTS else "%d hints were read, not %d." % [seen, LISTED_HINTS]
