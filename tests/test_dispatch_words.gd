extends RefCounted
## Slice 675: the finished words of data/dialogue_dispatches.json: job offers, thank-yous, the
## export launch, the morning dispatches and the long recalibration. The file is read raw, because
## DataManager takes the draft tag off as it loads it.

const FILE: String = "res://data/dialogue_dispatches.json"
const QUESTS: String = "res://data/quests.json"
const ECONOMY: String = "res://data/economy.json"
const SKILLS: String = "res://data/skills.json"
## Text that may keep the tag, by its path, and why. Nothing else may. Today nothing needs it.
const MAY_KEEP_TAG: Dictionary[String, String] = {}
## The {fields} the code fills in, line by line, in the order they stand. A line not named has none.
const FIELDS: Dictionary[String, Array] = {
	"morning_dispatches/12/text": ["as_found", "as_left"],
	"export_launch/count": ["count"],
	"export_launch/hold": ["reading"],
}
## Plain percent signs ("10 %") in lines nothing is filled into.
const PERCENTS: Dictionary[String, int] = {
	"morning_dispatches/0/text": 1,
	"morning_dispatches/6/text": 1,
	"morning_dispatches/18/text": 1,
	"npcs/odalys/quests/gossamer_link_done": 1,
}
## The marks the code fills in with `%`, line by line, in order. A line not named has none.
const MARKS: Dictionary[String, String] = {
	"long_recal/next_tag": "%s",
	"long_recal/short_tag": "%s",
	"long_recal/next_bench": "%s",
	"long_recal/short_bench": "%s",
	"long_recal/next_away": "%s",
	"long_recal/short_away": "%s",
	"long_recal/next_wait": "%s",
	"long_recal/short_wait": "%s",
	"long_recal/next_earn_can": "%s",
	"long_recal/next_send_one": "%s",
	"long_recal/short_send_one": "%s",
	"long_recal/next_earn_trip": "%s",
	"long_recal/next_earn_level": "%s%s",
	"long_recal/short_earn_level": "%s",
	"long_recal/row_failed_wait": "%s",
	"long_recal/next_audit": "%s",
	"long_recal/short_audit": "%s",
	"long_recal/fault_away": "%s",
	"long_recal/start_higher": "%s%s%s",
	"long_recal/start_there": "%s%s%s%s",
	"long_recal/found_away": "%s",
	"long_recal/found_reading": "%s%s%s",
	"long_recal/found_chain": "%s%s",
	"long_recal/found_own_chain": "%s",
	"long_recal/found_fine": "%s",
	"long_recal/asked_already": "%s",
	"long_recal/not_yet": "%s%s",
	"long_recal/due_before": "%s%s%s",
	"long_recal/began": "%s",
	"long_recal/no_evidence": "%s",
	"long_recal/lost_evidence": "%s%s%s",
	"long_recal/at_risk": "%s%s%s%s%s",
	"long_recal/at_risk_robot": "%s%s%s%s%s",
	"long_recal/lost_robot": "%s%s",
	"long_recal/lost_robots": "%s%s",
	"long_recal/sent": "%s%s%s",
	"long_recal/said_sent": "%s",
	"long_recal/asked": "%s",
	"long_recal/said_asked": "%s",
	"long_recal/waits_regular": "%s",
	"long_recal/waits_away": "%s",
	"long_recal/lands": "%s",
	"long_recal/passed": "%s",
	"long_recal/stamp_phone": "%s%s",
	"long_recal/stamp": "%s",
	"long_recal/stamp_certificate": "%s",
	"long_recal/fined": "%s%s",
	"long_recal/failed": "%s",
	"long_recal/phone_running": "%s%s%s%s%s",
	"long_recal/phone_standards": "%s%s",
	"long_recal/phone_asked": "%s",
	"long_recal/row_holds_due": "%s",
	"long_recal/row_away": "%s",
	"long_recal/row_waits": "%s%s",
	"long_recal/row_waits_own": "%s%s",
	"long_recal/row_relay": "%s",
	"long_recal/row_send": "%s",
	"long_recal/row_send_or_bench": "%s",
	"long_recal/row_bench": "%s",
	"long_recal/row_field": "%s",
	"long_recal/stamped_job": "%s",
	"long_recal/ui_time_pay": "%s%s",
	"long_recal/row_gauge": "%s%s",
	"long_recal/row_meter": "%s%s",
	"long_recal/ui_row_tag": "%s%s",
	"long_recal/ui_row_leave": "%s%s",
	"long_recal/ui_under_sticker": "%s",
	"long_recal/ui_send": "%s%s",
	"long_recal/ui_send_one": "%s%s",
	"long_recal/ui_ask": "%s",
	"long_recal/ui_booked": "%s",
}
## Short stock words that two rows share on purpose, and why.
const MAY_REPEAT: Dictionary[String, String] = {
	"at oirm until day %s": "one label, on the phone and on the row of the bench list",
}
## A sender, a severity and a condition are labels, not talk.
const NOT_TALK: Array[String] = ["sender", "severity", "when"]
## The numbers a line promises that the quest also holds: the line, its words with the number in
## front, the quest, and where the number stands in it. The words must be in the line, and their
## number must be the quest's.
const PROMISES: Array[Array] = [
	["oirm", "second_contract_offer", "8 traceable", "second_contract", "steps/0/at_least"],
	["oirm", "second_contract_offer", "400 CR", "second_contract", "rewards/credits"],
	["oirm", "second_contract_offer", "900 lab XP", "second_contract", "rewards/lab_xp"],
	["oirm", "second_contract_done", "Eight traceable", "second_contract", "steps/0/at_least"],
	["oirm", "second_contract_done", "400 CR", "second_contract", "rewards/credits"],
	["oirm", "intrinsic_silk_offer", "3 whole Crystal Weaver silk spools", "intrinsic_silk", "steps/1/at_least"],
	["oirm", "intrinsic_silk_offer", "5 traceable", "intrinsic_silk", "steps/2/at_least"],
	["oirm", "intrinsic_silk_done", "800 CR", "intrinsic_silk", "rewards/credits"],
	["oirm", "intrinsic_silk_done", "2 000 lab XP", "intrinsic_silk", "rewards/lab_xp"],
	["oirm", "colony_wildlife_survey_done", "120 CR", "colony_wildlife_survey", "rewards/credits"],
	["oirm", "colony_wildlife_survey_done", "150 lab XP", "colony_wildlife_survey", "rewards/lab_xp"],
	["oirm", "belt_balance_job_offer", "three different days", "belt_balance_job", "steps/0/at_least"],
	["oirm", "belt_balance_job_done", "Three samples", "belt_balance_job", "steps/0/at_least"],
	["oirm", "belt_balance_job_done", "150 CR", "belt_balance_job", "rewards/credits"],
	["oirm", "belt_balance_job_done", "200 lab XP", "belt_balance_job", "rewards/lab_xp"],
	["oirm", "core_for_the_lab_done", "120 CR", "core_for_the_lab", "rewards/credits"],
	["oirm", "core_for_the_lab_done", "150 lab XP", "core_for_the_lab", "rewards/lab_xp"],
	["oirm", "paperwork_from_orbit_done", "100 CR", "paperwork_from_orbit", "rewards/credits"],
	["oirm", "count_the_dose_done", "100 CR", "count_the_dose", "rewards/credits"],
	["oirm", "count_the_dose_done", "150 lab XP", "count_the_dose", "rewards/lab_xp"],
	["bram", "the_gate_key_offer", "two fissures", "the_gate_key", "steps/0/at_least"],
	["bram", "the_gate_key_done", "Two fissures", "the_gate_key", "steps/0/at_least"],
	["bram", "brams_ore_run_offer", "five fissures", "brams_ore_run", "steps/0/at_least"],
	["bram", "brams_ore_run_done", "Five fissures", "brams_ore_run", "steps/0/at_least"],
	["bram", "daily_ore_offer", "Two ore", "daily_bram_ore", "steps/0/at_least"],
	["bram", "daily_ore_done", "Two ore", "daily_bram_ore", "steps/0/at_least"],
	["bram", "old_props_offer", "two rockfalls", "old_props", "steps/0/at_least"],
	["bram", "old_props_offer", "depth 3", "old_props", "steps/1/depth"],
	["bram", "old_props_done", "Two rooms", "old_props", "steps/0/at_least"],
	["bram", "old_props_done", "depth 3", "old_props", "steps/1/depth"],
	["bram", "colonists_set_offer", "three of those cases", "colonists_set", "steps/0/at_least"],
	["bram", "colonists_set_done", "Three cases", "colonists_set", "steps/0/at_least"],
	["bram", "three_veins_offer", "three different kinds of vein", "three_veins", "steps/0/at_least"],
	["bram", "three_veins_done", "Three kinds of vein", "three_veins", "steps/0/at_least"],
	["vance", "on_the_dot_offer", "five calibrations", "on_the_dot", "steps/0/at_least"],
	["vance", "on_the_dot_done", "Five", "on_the_dot", "steps/0/at_least"],
	["vance", "deimos_survey_offer", "two nights", "deimos_survey", "steps/1/at_least"],
	["vance", "deimos_survey_done", "Two nights", "deimos_survey", "steps/1/at_least"],
	["vance", "layer_by_layer_offer", "three different bands", "layer_by_layer", "steps/0/at_least"],
	["vance", "layer_by_layer_done", "Three bands", "layer_by_layer", "steps/0/at_least"],
	["odalys", "larder_offer", "6 Orbital Silk-Spinner spools", "larder", "steps/0/at_least"],
	["odalys", "cold_calibration_offer", "depth 2", "cold_calibration", "steps/0/depth"],
	["odalys", "cold_calibration_offer", "depth 3", "cold_calibration", "steps/1/depth"],
	["orin", "cool_hand_offer", "Twice", "cool_hand", "steps/0/at_least"],
	["orin", "cool_hand_done", "Twice", "cool_hand", "steps/0/at_least"],
	["orin", "beacon_run_offer", "Three", "beacon_run", "steps/0/at_least"],
	["orin", "beacon_run_done", "Three little lights", "beacon_run", "steps/0/at_least"],
	["orin", "missing_blocks_offer", "three", "missing_blocks", "steps/0/at_least"],
	["lin", "daily_reeds_offer", "Three Biscuit Reeds", "daily_lin_reeds", "steps/0/at_least"],
	["lin", "daily_reeds_done", "Three", "daily_lin_reeds", "steps/0/at_least"],
	["orin", "daily_vents_offer", "three different vents", "daily_orin_vents", "steps/0/at_least"],
	["orin", "daily_vents_done", "Three jars", "daily_orin_vents", "steps/0/at_least"],
	["rill", "daily_river_offer", "catch two", "daily_rill_river", "steps/0/at_least"],
	["rill", "daily_river_done", "Two fish", "daily_rill_river", "steps/0/at_least"],
	["roz", "daily_holes_offer", "three holes", "daily_roz_holes", "steps/0/at_least"],
	["roz", "daily_holes_done", "Three good holes", "daily_roz_holes", "steps/0/at_least"],
	["tibby", "daily_hello_offer", "two people", "daily_tibby_hello", "steps/0/at_least"],
	["tibby", "daily_hello_done", "Two out", "daily_tibby_hello", "steps/0/at_least"],
	["belt_dock", "daily_pair_offer", "two metal samples", "daily_belt_pair", "steps/0/at_least"],
]
## The lab level an offer names, and the gate in data/skills.json that opens it.
const LEVELS: Array[Array] = [
	["oirm", "second_contract_offer", "level 35", "second_contract"],
	["oirm", "master_audit_offer", "level 52", "master_audit"],
	["oirm", "intrinsic_silk_offer", "level 56", "intrinsic_silk_contract"],
]
const WORDS: Dictionary[String, int] = {
	"two": 2, "twice": 2, "three": 3, "five": 5, "eight": 8, "ten": 10,
}


func _raw(path: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return raw if raw is Dictionary else {}


## Every text under `value`, as "path" -> text.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			_walk(value[key], key if path == "" else "%s/%s" % [path, key], out)


func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	_walk(_raw(FILE), "", out)
	return out


func _quest(id: String) -> Dictionary:
	for quest: Dictionary in _raw(QUESTS).get("quests", []):
		if quest.get("id") == id:
			return quest
	return {}


## The value at "steps/0/at_least", or null.
func _at(value: Variant, path: String) -> Variant:
	for part: String in path.split("/"):
		if value is Array and part.is_valid_int() and int(part) < (value as Array).size():
			value = value[int(part)]
		elif value is Dictionary and (value as Dictionary).has(part):
			value = value[part]
		else:
			return null
	return value


## The number in a few words: "2 000 lab XP" is 2000, "Three cases" is 3, "level 35" is 35.
func _number(words: String) -> int:
	var find := RegEx.create_from_string("\\d[\\d ]*")
	var found: RegExMatch = find.search(words)
	if found != null:
		return int(found.get_string().replace(" ", ""))
	for word: String in words.to_lower().split(" "):
		if word in WORDS:
			return WORDS[word]
	return -1


## True if `line` holds `words` whole: "8 traceable" is not in "18 traceable", nor "level 35" in
## "level 350".
func _says(line: String, words: String) -> bool:
	return RegEx.create_from_string("(?<!\\w)(?<!\\d )%s(?!\\w)" % words).search(line) != null


func test_no_line_still_has_the_draft_tag() -> String:
	var lines: Dictionary[String, String] = _lines()
	if lines.size() < 500:
		return "Only %d lines were read." % lines.size()
	for path: String in lines:
		if PlayerText.TAG in lines[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, lines[path]]
	return ""


func test_every_line_has_the_marks_the_code_fills() -> String:
	var lines: Dictionary[String, String] = _lines()
	for path: String in FIELDS.keys() + PERCENTS.keys() + MARKS.keys():
		if not path in lines:
			return "%s is gone." % path
	var field := RegEx.create_from_string("\\{(\\w+)\\}")
	var mark := RegEx.create_from_string("%[sd%]")
	for path: String in lines:
		var text: String = lines[path]
		var want: Array[String] = []
		want.assign(FIELDS.get(path, []))
		var got: Array[String] = []
		for found: RegExMatch in field.search_all(text):
			got.append(found.get_string(1))
		if got != want or text.count("{") != want.size() or text.count("}") != want.size():
			return "%s has the fields %s, not %s: %s" % [path, got, want, text]
		if path in PERCENTS:
			if text.count("%") != PERCENTS[path]:
				return "%s has %d percent signs, not %d: %s" % [path, text.count("%"), PERCENTS[path], text]
			continue
		var marks: String = ""
		for found: RegExMatch in mark.search_all(text):
			marks += found.get_string()
		if marks != MARKS.get(path, "") or text.count("%") != marks.count("%"):
			return "%s has the marks '%s', not '%s': %s" % [path, marks, MARKS.get(path, ""), text]
	return ""


func test_nobody_says_the_same_line_twice() -> String:
	var lines: Dictionary[String, String] = _lines()
	var said: Dictionary[String, String] = {}
	for path: String in lines:
		if path.get_file() in NOT_TALK:
			continue
		var line: String = lines[path].replace(PlayerText.TAG, "").strip_edges().to_lower()
		if line == "":
			return "%s says nothing." % path
		if line in said and not line in MAY_REPEAT:
			return "%s and %s are the same line: %s" % [said[line], path, lines[path]]
		said[line] = path
	return ""


func test_the_numbers_a_line_promises_are_the_quests_numbers() -> String:
	var lines: Dictionary[String, String] = _lines()
	for row: Array in PROMISES:
		var path: String = "npcs/%s/quests/%s" % [row[0], row[1]]
		var words: String = row[2]
		var quest: Dictionary = _quest(row[3])
		if not _says(lines.get(path, ""), words):
			return "%s no longer says '%s': %s" % [path, words, lines.get(path, "")]
		if not path in JSON.stringify(quest).replace("\\/", "/"):
			return "The quest '%s' does not use %s." % [row[3], path]
		var real: Variant = _at(quest, row[4])
		if real == null or int(real) != _number(words):
			return "%s says '%s', but %s of '%s' is %s." % [path, words, row[4], row[3], real]
	for row: Array in LEVELS:
		var path: String = "npcs/%s/quests/%s" % [row[0], row[1]]
		if not _says(lines.get(path, ""), row[2]):
			return "%s no longer says '%s': %s" % [path, row[2], lines.get(path, "")]
		var level: int = -1
		for gate: Dictionary in _raw(SKILLS).get("lab_gates", []):
			if gate.get("id") == row[3]:
				level = int(gate["level"])
		if level != _number(row[2]):
			return "%s says '%s', but the gate '%s' opens at %d." % [path, row[2], row[3], level]
	# What Bram takes off stands with the one-use rewards.
	var off: int = -1
	for reward: Dictionary in _raw(QUESTS).get("one_use_rewards", []):
		if reward.get("id") == "bram_discount_10":
			off = int(reward["pct"])
	for key: String in ["brams_ore_run_offer", "brams_ore_run_done"]:
		var line: String = lines.get("npcs/bram/quests/" + key, "")
		if off != _number("ten") or not _says(line.to_lower(), "ten percent"):
			return "Bram takes %d %% off, and %s says: %s" % [off, key, line]
	# The bigger lab's price stands in data/economy.json, not in the quest.
	var offer: String = lines.get("npcs/bram/quests/greenhouse_four_offer", "")
	var price: Dictionary = {}
	for size: Dictionary in _at(_raw(ECONOMY), "lab/sizes"):
		if size.get("id") == "medium":
			price = size
	if not "Six hundred credits and four ore" in offer or int(price.get("credits", 0)) != 600 or int(price.get("ore", 0)) != 4:
		return "The bigger lab costs %s CR and %s ore, and Bram says: %s" % [price.get("credits"), price.get("ore"), offer]
	return ""
