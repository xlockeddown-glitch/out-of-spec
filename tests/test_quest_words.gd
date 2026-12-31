extends RefCounted
## Slice 676: the finished words of data/quests.json: offers, steps, phone messages, titles and
## keepsake cards. The file is read raw, because DataManager takes the draft tag off as it loads it.

const FILE: String = "res://data/quests.json"
## Keys that start like this are notes, which a player never reads.
const NOTE_PREFIX: String = "_"
## Text that may keep the tag, by its path, and why. Nothing else may. Today nothing needs it: only
## the notes about tuning numbers still have it.
const MAY_KEEP_TAG: Dictionary[String, String] = {}
## Plain percent signs in the texts. No text here has a {field} or a mark that code fills in.
const PERCENTS: Dictionary[String, int] = {
	"quests/larder/steps/tolerance/text": 1,
	"one_use_rewards/bram_discount_10/display_name": 1,
	"one_use_rewards/bram_discount_10/text": 1,
}
## Stock steps that two quests share on purpose: the same thing is done in the same place.
const MAY_REPEAT: Dictionary[String, String] = {
	"On foot, walk up to the soil probe just south of the plot and look at what it says.": "read_the_probe and masa_public_lease",
	"Re-torque the rover's wheel nuts in Bram's bay.": "to_the_click and its daily",
	"Seat a silk spool in the uplink relay.": "a_clean_line and masa_silk_in_the_uplink",
}
## [quest, text, the words with the number, where the quest itself keeps that number].
const PROMISES: Array[Array] = [
	["second_contract", "steps/calibrations/text", "8 traceable, on-time", "steps/calibrations/at_least"],
	["daily_lin_reeds", "steps/sell/text", "three in-spec Biscuit", "steps/sell/at_least"],
	["daily_bram_ore", "steps/mine/text", "two fissures for", "steps/mine/at_least"],
	["daily_orin_row", "steps/till/text", "six cells of", "steps/till/at_least"],
	["daily_orin_vents", "steps/samples/text", "three different vents", "steps/samples/at_least"],
	["daily_rill_river", "steps/catch/text", "two fish in", "steps/catch/at_least"],
	["daily_tibby_hello", "steps/talk/text", "two different people", "steps/talk/at_least"],
	["daily_roz_holes", "steps/dig/text", "three times", "steps/dig/at_least"],
	["missing_blocks", "steps/find/text", "three more reference", "steps/find/at_least"],
	["brams_ore_run", "steps/mine/text", "five fissures yourself", "steps/mine/at_least"],
	["on_the_dot", "steps/on_time/text", "5 traceable, on-time", "steps/on_time/at_least"],
	["the_gate_key", "steps/prove/text", "two fissures in", "steps/prove/at_least"],
	["old_props", "steps/shore/text", "two rockfalls in", "steps/shore/at_least"],
	["old_props", "steps/lift/text", "depth 3 of", "steps/lift/depth"],
	["colonists_set", "steps/cases/text", "three colonist's cases", "steps/cases/at_least"],
	["beacon_run", "steps/place/text", "three of Orin's", "steps/place/at_least"],
	["cool_hand", "steps/pass/text", "twice", "steps/pass/at_least"],
	["deimos_survey", "steps/nights/text", "2 nights at", "steps/nights/at_least"],
	["cold_calibration", "steps/depth/text", "depth 2 of", "steps/depth/depth"],
	["cold_calibration", "steps/lift/text", "depth 3 repaired", "steps/lift/depth"],
	["gossamer_link", "steps/calibrate_dish/text", "1 traceable, on-time", "steps/calibrate_dish/at_least"],
	["larder", "steps/colony/text", "6 whole Orbital", "steps/colony/at_least"],
	["intrinsic_silk", "steps/crystal_silk/text", "3 whole Crystal", "steps/crystal_silk/at_least"],
	["intrinsic_silk", "steps/calibrations/text", "5 traceable, on-time", "steps/calibrations/at_least"],
	["layer_by_layer", "steps/bands/text", "three different bands", "steps/bands/at_least"],
	["three_veins", "steps/veins/text", "three different kinds", "steps/veins/at_least"],
	["belt_balance_job", "steps/weigh_samples/text", "three different days", "steps/weigh_samples/at_least"],
	["masa_audit_eve", "steps/calibrate/text", "two different tools", "steps/calibrate/at_least"],
	["presumed_innocent", "steps/folder/text", "8 traceable as-founds", "steps/folder/at_least"],
	["presumed_innocent", "rewards/phone", "You found eight", "steps/folder/at_least"],
	["daily_belt_pair", "steps/take/text", "two metal samples", "steps/take/at_least"],
]
## [quest, text, the words with the number, what the number is called in _facts()].
const FACT_WORDS: Array[Array] = [
	["two_lines_and_a_stake", "steps/stake/text", "within 0.75 m", "stake"],
	["the_old_one", "endings/release/phone", "2000 CR", "old_one"],
	["bring_a_poncho", "steps/viewers/text", "all eleven viewers", "viewers"],
	["label_the_knob", "steps/dial_read/text", "all five working positions", "positions"],
	["the_missing_floor", "offer_line", "five thousand", "top"],
	["going_up", "steps/door/text", "2 game hours", "drive"],
	["going_up", "steps/ride/text", "all five floors", "floors"],
	["floor_by_floor", "steps/order/text", "the five tags", "floors"],
	["someone_stays_down", "steps/ports/text", "at most 5 minutes", "sheet"],
	["someone_stays_down", "steps/sheet/text", "the five heights", "floors"],
	["tenants_meeting", "steps/vigil/text", "from 18:00", "dusk"],
]
const WORDS: Dictionary[String, int] = {
	"twice": 2, "two": 2, "three": 3, "five": 5, "six": 6, "eight": 8, "eleven": 11,
	"five thousand": 5000,
}
## The steps where a calibration counts only if it is traceable and half of its interval has run.
## One that asks for "interval_evidence" also passes over the first one after an untraceable adjustment.
const HALF_INTERVAL: Array[String] = ["on_the_dot/steps/on_time", "intrinsic_silk/steps/calibrations",
	"second_contract/steps/calibrations"]
## Exactly half counts.
const HALFWAY: Array[String] = ["after half its interval has passed", "at least halfway to due"]
const NOT_THE_FIRST: Array[String] = ["none first after an untraceable adjustment",
	"The first one after an untraceable adjustment does not count"]


func _raw(path: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return raw if raw is Dictionary else {}


## Every text under `value`, as "path" -> text. A quest, step or ending goes by its id. Notes are left out.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			var item: Variant = value[i]
			var part: String = str(item["id"]) if item is Dictionary and (item as Dictionary).has("id") else str(i)
			_walk(item, "%s/%s" % [path, part], out)
	elif value is Dictionary:
		for key: String in value:
			if not key.begins_with(NOTE_PREFIX):
				_walk(value[key], key if path == "" else "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	_walk(_raw(FILE), "", out)
	return out


## The value at "quests/on_the_dot/steps/on_time/at_least", or null.
func _at(value: Variant, path: String) -> Variant:
	for part: String in path.split("/"):
		if value is Array:
			var found: Variant = null
			for item: Variant in value:
				if item is Dictionary and str((item as Dictionary).get("id")) == part:
					found = item
			value = found
		elif value is Dictionary:
			value = (value as Dictionary).get(part)
		else:
			return null
	return value


## The number in a few words: "within 0.75 m" is 0.75, "Eight, and you" is 8, "from 18:00" is 18.
func _number(words: String) -> float:
	var found: RegExMatch = RegEx.create_from_string("\\d+(\\.\\d+)?").search(words)
	if found != null:
		return found.get_string().to_float()
	if words.to_lower() in WORDS:
		return WORDS[words.to_lower()]
	for word: String in words.to_lower().replace(",", "").split(" "):
		if word in WORDS:
			return WORDS[word]
	return -1.0


## Whether the line has these words as whole words: "5 traceable" is not in "15 traceable".
func _says(line: String, words: String) -> bool:
	return RegEx.create_from_string("(?<![\\w.])\\Q%s\\E(?!\\w)" % words).search(line) != null


## Numbers the lines name that stand in the game's rules and not in the quest.
func _facts() -> Dictionary[String, float]:
	var knob: Dictionary = _raw("res://data/knob.json")
	return {
		"stake": ClaimCase.GOOD_M,
		"old_one": float(_raw("res://data/downstream.json")["release_cr"]),
		"viewers": float((_at(_raw("res://data/umbra.json"), "viewers/lux") as Array).size()),
		"positions": float((knob["readings"] as Array).size()),
		"dial": float(knob["positions"]),
		"top": float(ElevatorCase.TOP_M),
		"drive": VallesDepth.FIRST_DRIVE_HOURS,
		"floors": float(ElevatorCase.FLOORS.size()),
		"sheet": float(ElevatorCase.SHEET_MIN),
		"dusk": ElevatorMeeting.DUSK_H,
	}


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 1000:
		return "Only %d texts were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG in lines[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, lines[path]]
	return ""


func test_no_line_has_a_mark_nothing_fills() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in PERCENTS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var text: String = lines[path]
		if "{" in text or "}" in text:
			return "%s has a {field}, and nothing fills it: %s" % [path, text]
		if text.count("%") != PERCENTS.get(path, 0):
			return "%s has %d percent signs, not %d: %s" % [path, text.count("%"), PERCENTS.get(path, 0), text]
	return ""


func test_no_two_lines_are_the_same() -> String:
	var lines: Dictionary[String, String] = _lines()
	var said: Dictionary[String, String] = {}
	for path: String in lines:
		var line: String = lines[path].strip_edges()
		if not path.get_file() in ["text", "offer_line", "offer_line_ahead", "phone"] or line.begins_with("npcs/"):
			continue
		if line == "":
			return "%s says nothing." % path
		if line in said and not line in MAY_REPEAT:
			return "%s and %s are the same line: %s" % [said[line], path, line]
		said[line] = path
	return ""


func test_every_number_in_a_line_is_the_games_number() -> String:
	var raw: Dictionary = _raw(FILE)
	var facts: Dictionary[String, float] = _facts()
	for row: Array in PROMISES + FACT_WORDS:
		var text: String = str(_at(raw, "quests/%s/%s" % [row[0], row[1]]))
		if not _says(text, str(row[2])):
			return "%s, %s no longer says '%s': %s" % [row[0], row[1], row[2], text]
		var real: Variant = facts[row[3]] if row in FACT_WORDS else _at(raw, "quests/%s/%s" % [row[0], row[3]])
		if real == null or not is_equal_approx(float(real), _number(row[2])):
			return "%s says '%s', but %s is %s." % [row[0], row[2], row[3], real]
	var plate: String = str(_at(raw, "keepsakes/dial_plate/text"))
	if not _says(plate, "Positions 1 to %d" % int(facts["dial"])):
		return "The dial has %d positions, but its plate says: %s" % [int(facts["dial"]), plate]
	return ""


func test_a_step_names_what_a_night_and_a_calibration_need() -> String:
	var raw: Dictionary = _raw(FILE)
	var nights: int = 0
	var strict_steps: int = 0
	for quest: Dictionary in raw["quests"]:
		for step: Dictionary in quest["steps"]:
			# A step has room for one plain instruction, so the giver says this rule in the offer.
			var strict: bool = (step.get("where", {}) as Dictionary).get("interval_evidence") == true
			if strict:
				strict_steps += 1
				var offer: String = QuestEngine.phone_line(str(quest["offer_line"]))
				if not NOT_THE_FIRST.any(func(said: String) -> bool: return said in offer):
					return "%s: the offer does not say that one after an untraceable adjustment does not count: %s" % [quest["id"], offer]
			if str(step.get("counter", "")).begins_with("camp_night"):
				nights += 1
				for said: String in ["Park at the ", "a night's supplies", "sold there"]:
					if not said in str(step["text"]):
						return "%s does not say '%s': park there first, and what the night uses: %s" % [quest["id"], said, step["text"]]
	if strict_steps != 3:
		return "%d steps count only evidence for the interval, not 3." % strict_steps
	if nights != 7:
		return "%d steps ask for a night at a camp, not 7." % nights
	for path: String in HALF_INTERVAL:
		var text: String = str(_at(raw, "quests/%s/text" % path))
		if not "traceable, on-time" in text or not HALFWAY.any(func(said: String) -> bool: return said in text):
			return "%s does not say which calibrations count: %s" % [path, text]
	return ""


## Halfway counts, and so does the due day. Distance can bring both sooner, so no day is named.
func test_the_daily_calibration_says_its_first_and_last_day() -> String:
	var raw: Dictionary = _raw(FILE)
	var text: String = str(_at(raw, "quests/daily_vance_due/steps/calibrate/text"))
	for said: String in ["at least halfway into its interval", "not overdue", "standard in date"]:
		if not said in text:
			return "The step does not say '%s': %s" % [said, text]
	var offer: String = QuestEngine.phone_line(str(_at(raw, "quests/daily_vance_due/offer_line")))
	return "" if "before it is overdue" in offer else "The due day counts too, and driving can end it sooner: %s" % offer


func test_a_short_step_keeps_the_rule_that_fails_it() -> String:
	var raw: Dictionary = _raw(FILE)
	for row: Array in [
			["masa_sticky_catch", "Set the cup to the hygrometer", ["Walk", "lamp off", "room"]],  # Running scares her off for the day.
			["stand_in_a_line", "East Stone", ["the same pass at camp and East Stone", "meter or friend", "speed and width"]]]:  # Only a pair counts.
		var steps: Array = (_at(raw, "quests/%s/steps" % row[0]) as Array).filter(func(step: Dictionary) -> bool: return row[1] in step["text"])
		if steps.size() != 1:
			return "%s: %d steps say '%s'." % [row[0], steps.size(), row[1]]
		for said: String in row[2]:
			if not said in steps[0]["text"]:
				return "%s does not say '%s': %s" % [row[0], said, steps[0]["text"]]
	return ""


## The game shows a star as a star, so *word* never reads as emphasis.
func test_no_stars_around_words() -> String:
	var starred := RegEx.create_from_string("\\*(?!chime\\*)[A-Za-z][A-Za-z' ]*\\*")
	for file: String in ["quests", "side_quests", "knob"]:
		var found := starred.search(FileAccess.get_file_as_string("res://data/%s.json" % file))
		if found != null:
			return "%s.json has %s." % [file, found.get_string()]
	return ""
