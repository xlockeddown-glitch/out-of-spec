extends RefCounted
## Slice 680: the finished words of the Umbra Society, the knob in the Field House and Roz Tandy's
## claim. The files are read raw, because DataManager takes the draft tag off as it loads them.

const FILES: Array[String] = ["umbra", "knob", "claim_case"]
## The only key that is a note, which a player never reads. A note may keep the tag for numbers that
## are still being tuned.
const NOTE: String = "_note"
## Texts this test leaves out: the posts' short names, by the start of their path, and the names the code
## looks a color up by, by the end of it.
const NOT_UNDER: String = "umbra/meters/posts/"
const NOT_LINES: Array[String] = ["/layout/shade", "/layout/panel"]
## Text that may keep the tag, by its path, and why. Nothing else may. Today nothing needs it.
const MAY_KEEP_TAG: Dictionary[String, String] = {}
## The {fields} and percent marks of each line, in order. The case scripts fill them in. A line that
## isn't here has none. A new value in a script has to be added here too.
const MARKS: Dictionary[String, String] = {
	"umbra/line_test/miss": "%",
	"umbra/society/moon": "{blur}",
	"umbra/society/wait/marks": "{n}",
	"umbra/society/wait/loss": "{n}",
	"umbra/society/wait/moon": "{n}",
	"umbra/society/pool": "% % % % % % % % %",
	"umbra/line_test/guide": "% %",
	"umbra/society/talk": "{name}",
	"umbra/society/paper": "{km}",
	"umbra/society/unit_loss": "%",
	"umbra/society/cover": "{share} %",
	"umbra/line_test/watch": "{day} {hour}",
	"umbra/line_test/marks": "{day}",
	"umbra/line_test/ten": "%",
	"umbra/line_test/record": "{meter} {time}",
	"umbra/line_test/wait": "{n}",
	"umbra/line_test/speed": "{day} % {camp} {east} {km}",
	"umbra/line_test/row": "{place} {source} {down} {up} {offset}",
	"umbra/line_test/width": "{time}",
	"umbra/meter_pages/meter": "{letter}",
	"umbra/meter_pages/selected": "{name}",
	"umbra/meter_pages/seconds": "{s}",
	"umbra/meter_pages/marked": "{n} {mark}",
	"umbra/meter_pages/no_stand": "{name}",
	"umbra/meter_pages/put_out": "{letter}",
	"umbra/meter_pages/taken_in": "{letter}",
	"umbra/meter_pages/chosen": "{n}",
	"umbra/meter_pages/reading": "{value}",
	"umbra/meter_pages/card_safe": "{lux}",
	"umbra/meter_pages/where": "{place} {state}",
	"umbra/meter_pages/on_rack": "{letter}",
	"umbra/meter_pages/day": "{day}",
	"umbra/meter_pages/label": "{letter} {place}",
	"umbra/meter_pages/steady": "{lux}",
	"umbra/meter_pages/lowest": "{lux}",
	"umbra/meter_pages/down": "{s}",
	"umbra/meter_pages/up": "{s}",
	"umbra/ledge/counter": "%s",
	"umbra/stones/stone": "{name} {km}",
	"umbra/stones/is_out": "{letter}",
	"umbra/stones/put": "{letter}",
	"umbra/stones/take": "{letter}",
	"umbra/stones/out_at": "{letter} {name}",
	"umbra/widest/widest": "{a}",
	"umbra/widest/angle": "{a}",
	"umbra/widest/minutes": "{mean}",
	"umbra/widest/wait": "{n}",
	"umbra/edge/north": "{km}",
	"umbra/edge/south": "{km}",
	"umbra/edge/one": "{pass} {pass}",
	"umbra/edge/asks": "{pass}",
	"umbra/edge/wait": "{n}",
	"umbra/edge/accepted": "{side} {pass} {day} {hour}",
	"umbra/edge/ride": "{side} {pass} {day} {hour}",
	"umbra/edge/flag/wait": "{pass} {day} {hour}",
	"umbra/edge/flag/other": "{seen} {pass}",
	"umbra/edge/card/tab": "{pass} {day}",
	"umbra/edge/card/tab_done": "{pass} {day}",
	"umbra/edge/card/tab_flag": "{pass}",
	"umbra/edge/card/slid": "{pass} {side}",
	"umbra/edge/card/draw": "{pass}",
	"umbra/edge/card/standing": "{flagged} {pass}",
	"umbra/edge/card/missed": "{pass} {day} {hour}",
	"umbra/edge/card/move": "{pass}",
	"umbra/edge/card/plant": "{side}",
	"umbra/edge/card/cut": "{cut}",
	"umbra/edge/card/timed": "{timed}",
	"umbra/edge/card/pass": "{pass}",
	"umbra/edge/card/patch": "{side}",
	"umbra/edge/calendar/row": "{day} {hour}",
	"umbra/edge/calendar/pass": "{pass}",
	"umbra/edge/and": "{first} {last}",
	"umbra/edge/signed": "{names}",
	"knob/lines/read": "%s",
	"knob/lines/reading": "%s",
	"knob/lines/predict": "%s %s %%",
	"knob/lines/right_predict": "%s",
	"knob/lines/label": "%s",
	"knob/lines/log": "%s",
	"knob/lines/turn": "%s",
	"knob/lines/preview_festival": "%s",
	"knob/lines/preview_plain": "%s %s",
	"knob/lines/cost": "%s",
	"knob/lines/ratios": "%s",
	"knob/lines/average": "%s %s",
	"knob/lines/last": "%s %s",
	"knob/lines/ahead": "%s %s",
	"knob/lines/other": "%s",
	"knob/lines/index": "%s",
	"knob/lines/add": "%s %s",
	"knob/lines/extra": "%s",
	"knob/lines/double": "%s",
	"knob/lines/compare": "%s",
	"claim_case/phone_call": "%s %s",
	"claim_case/stake_good": "%s",
	"claim_case/stake_off": "%s %s",
	"claim_case/post_log": "%s %s",
	"claim_case/encoder_read": "%s %s",
	"claim_case/mark_text": "%s",
	"claim_case/line_log": "%s %s",
	"claim_case/ui_reading_empty": "%s",
	"claim_case/ui_reading_tin": "%s",
	"claim_case/ui_weighed": "%s",
	"claim_case/ui_line": "%s %s",
	"claim_case/ui_line_true": "%s %s %s %s",
	"claim_case/ui_angle": "%s",
	"claim_case/ui_tries": "%s",
	"claim_case/ui_next_lines": "%s",
	"claim_case/ui_next_one": "%s",
	"claim_case/ui_next_plant": "%s",
	"claim_case/ui_next_pull": "%s",
	"claim_case/map_scale": "%s",
}
## Words that places share on purpose, and the lines that say them. Nowhere else may.
const MAY_REPEAT: Dictionary[String, Array] = {
	"km": ["umbra/society/unit_moon", "umbra/line_test/width_unit"],
	"Close": ["umbra/meter_pages/close", "knob/lines/close", "claim_case/ui_close"],
	# The same news at the rack and at a stone.
	"Meter {letter} is set up.": ["umbra/meter_pages/put_out", "umbra/stones/is_out"],
}
## [line, the words with the number, the number, what it is called in _facts()].
const FACT_WORDS: Array[Array] = [
	["umbra/hints/none_pass", "All eleven", 11.0, "viewers"],
	["umbra/hints/width_not_area", "a third of the light", 3.0, "one part of the light"],
	["umbra/hints/clock_wrong_way", "2.4 seconds", 2.4, "clock of B"],
	["umbra/society/test", "all eleven marks", 11.0, "viewers"],
	["umbra/society/test", "one part in 32\u202f000", 32000.0, "parts of sunlight"],
	["umbra/widest/trip", "three times", 3.0, "staff readings"],
	["umbra/widest/home", "three readings", 3.0, "staff readings"],
	["umbra/society/ready", "All eleven", 11.0, "viewers"],
	["umbra/society/watch", "All eleven of us", 11.0, "guesses"],
	["umbra/society/third", "about a third", 3.0, "one part of the light"],
	["umbra/society/fold", "thirty-two", 32.0, "one more eclipse"],
	["umbra/society/cost", "an hour’s wait", 1.0, "Hester's hours"],
	["umbra/society/desmond/first", "eleven matching ponchos", 11.0, "viewers"],
	["umbra/meter_pages/all_marked", "All eleven", 11.0, "viewers"],
	["umbra/line_test/poncho", "all four", 4.0, "meters"],
	["umbra/line_test/invite", "all four meters", 4.0, "meters"],
	["umbra/line_test/guide", "drops to 90 %", 90.0, "ten mark"],
	["umbra/line_test/guide", "back up to 90 %", 90.0, "ten mark"],
	["umbra/line_test/miss", "90 %", 90.0, "ten mark"],
	["umbra/line_test/ten", "90 %", 90.0, "ten mark"],
	["umbra/line_test/speed", "90 %", 90.0, "ten mark"],
	["umbra/line_test/crossing", "It's only thirty-one seconds", 31.0, "crossing"],
	["umbra/line_test/crossing", "manage thirty-one seconds", 31.0, "crossing"],
	["knob/lines/mystery", "Seven positions", 7.0, "positions"],
	["knob/lines/asked", "No higher than five", 5.0, "readings"],
	["knob/lines/label", "doubles", 2.0, "one click"],
	["knob/lines/right_predict", "doubles", 2.0, "one click"],
	["knob/lines/right_label", "pair of digits", 2.0, "digits"],
	["knob/lines/confession", "Position seven was", 7.0, "old position"],
	["knob/lines/confession", "Position seven is", 7.0, "old position"],
	["knob/lines/preview_festival", "every seventh day", 7.0, "festival days"],
	["knob/lines/preview_festival", "half an hour", 0.5, "confetti hours"],
	["claim_case/no_such_reading", "two readings", 2.0, "hook readings"],
	["claim_case/nothing_to_sight", "32 m", 32.0, "field"],
	["claim_case/try_post", "300.0°", 300.0, "post"],
	["claim_case/roz_post", "300.0°", 300.0, "post"],
]
## The words for a number. A line with one of them has to be looked at.
const NUMBER_WORDS: String = ("zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen"
		+ "|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand"
		+ "|million|billion|dozen|half|quarter|once|twice|both|first|second|third|fourth|fifth|sixth|seventh|eighth"
		+ "|ninth|tenth|eleventh|double|doubles|pair")
## Every number a line names, in digits or words. A new or changed one has to be looked at here.
const NUMBERS: Dictionary[String, String] = {
	"umbra/talk/viewer/reply/1": "both",
	"umbra/line_test/up": "both",
	"umbra/line_test/taken": "one",
	"umbra/hints/time_it_stayed": "one one",
	"umbra/hints/clocks_unmatched": "two",
	"umbra/dark/lines/1/Desmond": "eleven",
	"umbra/dark/lines/4/Hester": "nineteen",
	"umbra/dark/lines/11/Hester": "both",
	"umbra/dark/lines/17/Hester": "sixteen",
	"umbra/dark/lines/26/Hester": "one",
	"umbra/dark/lines/27/Wick": "one",
	"umbra/dark/lines/28/Hester": "thirty two one",
	"umbra/dark/lines/29/Hester": "one",
	"umbra/dark/lines/30/Desmond": "seven thirty nine",
	"umbra/talk/before": "fifty",
	"umbra/widest/tickets": "three",
	"umbra/widest/trip": "three",
	"umbra/widest/align": "both",
	"umbra/widest/home": "three",
	"umbra/widest/minutes": "one 360 7.65",
	"umbra/widest/seats": "both",
	"umbra/widest/desmond": "two one one",
	"umbra/hints/none_pass": "eleven",
	"umbra/hints/all_pass": "one",
	"umbra/hints/two_meters": "one",
	"umbra/hints/width_not_area": "third third third",
	"umbra/hints/clock_wrong_way": "2.4",
	"umbra/hints/same_middle": "two both",
	"umbra/hints/cap_forgotten": "first",
	"umbra/society/test": "one 32 000 eleven",
	"umbra/society/ready": "eleven",
	"umbra/society/shoes": "thirty once",
	"umbra/society/thanks": "thirty one once once",
	"umbra/society/watch": "eleven both one both",
	"umbra/society/third": "third",
	"umbra/society/fold": "thirty two",
	"umbra/society/lin": "nine one",
	"umbra/society/closed": "one",
	"umbra/society/told": "one",
	"umbra/society/desmond/first": "eleven",
	"umbra/society/pool": "95 90 85 80 75 70 60 50 40",
	"umbra/line_test/poncho": "four",
	"umbra/line_test/guide": "90 90",
	"umbra/line_test/watch": "00",
	"umbra/line_test/done": "both",
	"umbra/line_test/ten": "90",
	"umbra/line_test/invite": "four",
	"umbra/line_test/crossing": "thirty one thirty one",
	"umbra/line_test/need": "both both",
	"umbra/line_test/speed": "ten 90 2",
	"umbra/line_test/width": "two",
	"umbra/line_test/out": "one",
	"umbra/line_test/miss": "90",
	"umbra/line_test/owner": "both",
	"umbra/line_test/order": "first",
	"umbra/meter_pages/stale": "one",
	"umbra/meter_pages/viewers_first": "first",
	"umbra/meter_pages/no_stand": "one",
	"umbra/meter_pages/all_marked": "eleven",
	"umbra/stones/shut": "first",
	"umbra/edge/need": "one both",
	"umbra/edge/one": "one",
	"umbra/edge/another": "two",
	"umbra/edge/ready": "two",
	"umbra/edge/accepted": "00",
	"umbra/edge/ride": "00 11",
	"umbra/edge/flag/wait": "00",
	"umbra/edge/card/missed": "00",
	"umbra/edge/card/big_south": "3",
	"umbra/edge/card/small_south": "0.5",
	"umbra/edge/card/small_north": "0.5",
	"umbra/edge/card/big_north": "3",
	"umbra/edge/calendar/row": "00",
	"knob/lines/mystery": "seven one",
	"knob/lines/asked": "five",
	"knob/lines/pretty": "one",
	"knob/lines/right_predict": "doubles first",
	"knob/lines/label": "doubles",
	"knob/lines/right_label": "pair",
	"knob/lines/confession": "seven one seven",
	"knob/lines/choose": "once",
	"knob/lines/preview_festival": "seventh 00 half first",
	"knob/lines/preview_plain": "00 00",
	"knob/lines/picked_plain": "one",
	"knob/lines/ratios": "one",
	"knob/lines/ahead": "one one",
	"knob/lines/other": "once",
	"knob/lines/add": "once",
	"knob/lines/double": "one",
	"knob/lines/already": "first",
	"knob/lines/not_ready": "one first",
	"claim_case/on_foot": "first",
	"claim_case/need_met": "first",
	"claim_case/no_such_reading": "two",
	"claim_case/need_scooped": "first",
	"claim_case/need_readings": "first",
	"claim_case/no_such_answer": "one",
	"claim_case/weigh_hint_plus": "twice",
	"claim_case/need_weighed": "first",
	"claim_case/nothing_to_sight": "32",
	"claim_case/need_lines": "two first",
	"claim_case/pull_first": "first",
	"claim_case/cause_mixed": "two",
	"claim_case/cause_shallow": "one",
	"claim_case/cause_encoder": "both",
	"claim_case/try_post": "300.0",
	"claim_case/roz_first_line": "one",
	"claim_case/roz_second_line": "two first three",
	"claim_case/roz_post": "300.0 zero",
	"claim_case/ui_hook_intro": "one",
	"claim_case/ui_not_yet": "first",
	"claim_case/ui_next_weigh": "first",
	"claim_case/ui_next_one": "one second",
	"claim_case/ui_fix_mixed": "both zero",
	"claim_case/ui_fix_shallow": "one two",
	"claim_case/ui_fix_encoder": "zero both",
}


func _raw(file: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	return raw if raw is Dictionary else {}


## Every line under `value`, as "path" -> text, without the notes and the texts nobody reads.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		if not path.begins_with(NOT_UNDER) and not NOT_LINES.any(func(end: String) -> bool: return path.ends_with(end)):
			out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if key != NOTE:
				_walk(value[key], "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in FILES:
		_walk(_raw(file), file, out)
	return out


## The numbers in the lines, as the scripts and the tables have them.
func _facts() -> Dictionary[String, float]:
	var umbra: Dictionary = _raw("umbra")
	var sky: Dictionary = umbra["sky"]
	var meters: Dictionary = umbra["meters"]
	var viewers: Dictionary = umbra["viewers"]
	var knob: Dictionary = _raw("knob")
	return {
		"staff readings": float(UmbraWidest.READS),
		"viewers": float((viewers["lux"] as Array).size()),
		"parts of sunlight": snappedf(float(meters["steady_lux"]) / float(viewers["safe_lux"]), 1000.0),
		"guesses": float(str(umbra["society"]["pool"]).replace("\n", "·").split("·", false).size()),
		"one part of the light": roundf(pow(float(sky["blur_km"]) / float(sky["moon_km"]), 2.0)),
		"one more eclipse": 1.0 + _eclipses(str(umbra["society"]["thanks"])),
		"Hester's hours": UmbraCase.MAX_WAIT_DAYS * 24.0,
		"clock of B": float(meters["posts"][1]["clock_s"]),
		"meters": float((meters["posts"] as Array).size()),
		"ten mark": float(meters["mark_share"]) * 100.0,
		"crossing": roundf((float(sky["blur_km"]) + float(sky["moon_km"])) / float(sky["speed_km_s"])),
		"positions": KnobCase.num("positions"),
		"readings": float(KnobCase.readings().size()),
		"one click": float(KnobCase.label_at(4)) / float(KnobCase.label_at(3)),
		"digits": float(str(KnobCase.label_at(int(KnobCase.num("positions")))).length()),
		"old position": float(KnobCase.old_position()),
		"festival days": float(knob["festival_days"]),
		"confetti hours": float(knob["confetti_hours"]),
		"hook readings": float(ClaimCase.HOOKS.size()),
		"field": ClaimCase.FIELD_M,
		"post": ClaimCase.POST_BEARING,
	}


## Hester's count of eclipses before this one, 0 if she no longer says it.
func _eclipses(says: String) -> float:
	return 31.0 if _whole("thirty-one eclipses").search(says) != null else 0.0


## `words` as a whole number: "five" isn't found in "twenty-five", "fifteen" or "five hundred", nor "5" in "15" or "5.2".
func _whole(words: String) -> RegEx:
	var before: String = "(?<![\\w-])(?<!\\d[.,\u202f ])(?<!(?i:hundred|thousand|hundred and|thousand and) )"
	var after: String = "(?![\\w-])(?![.,\u202f]\\d)(?!(?i:([^\\w\\n]+and([^\\w\\n]+an?)?)?[^\\w\\n.!?…·]+(\\d|(%s)\\b)))" % NUMBER_WORDS
	return RegEx.create_from_string(before + words.replace(".", "\\.") + after)


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 321:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG.strip_edges() in lines[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, lines[path]]
		if lines[path].strip_edges() == "" or lines[path] != lines[path].strip_edges():
			return "%s is empty or has a space at an end: '%s'" % [path, lines[path]]
	return ""


func test_every_line_has_the_fields_and_marks_the_code_fills_in() -> String:
	var lines: Dictionary[String, String] = _lines()
	var marks: RegEx = RegEx.create_from_string("\\{\\w*\\}|%[sd%]|[%{}]")
	for path: String in MARKS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var found: PackedStringArray = []
		for hit: RegExMatch in marks.search_all(lines[path]):
			found.append(hit.get_string())
		if " ".join(found) != MARKS.get(path, ""):
			return "%s has the marks '%s', not '%s': %s" % [path, " ".join(found), MARKS.get(path, ""), lines[path]]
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
		if _whole(row[1]).search(lines.get(row[0], "")) == null:
			return "%s no longer says '%s': %s" % [row[0], row[1], lines.get(row[0], "")]
		if not is_equal_approx(facts[row[3]], row[2]):
			return "%s says '%s', but %s is %s." % [row[0], row[1], row[3], facts[row[3]]]
	return ""


## A line can't name a number that this test doesn't know, in digits or in words.
func test_every_number_is_listed() -> String:
	var numbers: RegEx = RegEx.create_from_string("(?i)(?<![{\\w])(\\d+(\\.\\d+)?|%s)(?!\\w)" % NUMBER_WORDS)
	var lines: Dictionary[String, String] = _lines()
	for path: String in NUMBERS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var found: PackedStringArray = []
		for hit: RegExMatch in numbers.search_all(lines[path]):
			found.append(hit.get_string().to_lower())
		if " ".join(found) != NUMBERS.get(path, ""):
			return "%s has the numbers '%s', not '%s': %s" % [path, " ".join(found), NUMBERS.get(path, ""), lines[path]]
	return ""


## What Roz says about adding the empty hook has to hold for a hook that reads below zero too.
func test_the_plus_hint_doesnt_say_heavier_or_lighter() -> String:
	var hint: String = _lines()["claim_case/weigh_hint_plus"].to_lower()
	for word: String in ["heavier", "lighter", "more", "less"]:
		if word in hint:
			return "The hook's error can go either way, and the hint says '%s'." % word
	return ""
