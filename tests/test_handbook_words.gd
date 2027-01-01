extends RefCounted
## Slice 677: the finished words of the lab handbook (data/lab_handbook.json) and of the skills
## list (data/skills.json). Both files are read raw, because DataManager takes the draft tag off as
## it loads them. A milestone in the skills list is a promise, so its numbers are held to the rules
## that keep it.

const BOOK: String = "res://data/lab_handbook.json"
const SKILLS: String = "res://data/skills.json"
const ROBOTS: String = "res://data/robots.json"
const PETS: String = "res://data/pets.json"
const FISH: String = "res://data/fish.json"
const DECOR: String = "res://data/decor.json"
const RECIPES: String = "res://data/recipes.json"
const FAB: String = "res://data/fab_recipes.json"
const UPGRADES: String = "res://data/upgrades.json"
## Text that may keep the tag, and why. Nothing else may.
const MAY_KEEP_TAG: Dictionary[String, String] = {
	"skills _note": "A note on tuning: the XP, levels and shares it explains are still open.",
	"skills _skills_note": "A note on tuning: every number in the table is still open.",
	"skills _suit_note": "Suit patch XP is still open.",
	"skills _survey_note": "The XP for a survey nail is still open.",
	"skills _taming_note": "A note on tuning: the taming XP and activity levels are still open.",
	"skills _echo_note": "The ledges, pay and chalk counts are still open.",
	"skills _bottle_note": "Bottle timing, reach and rewards are still open.",
	"skills _skipping_note": "A note on tuning: the skipping stones' numbers are still open.",
	"skills gnat_note/_note": "Glow gnat tuning is still open.",
	"skills kite_note/_note": "A note on tuning: the kites' numbers are still open.",
	"skills _chimes_note": "The tune lengths, pay and milestones are open.",
	"skills _lamp_note": "A note on tuning: the lamp strings' numbers are still open.",
	"skills crockery/_note": "A note on tuning: the crockery's numbers are still open.",
	"skills _stray_cases_note": "A note on tuning: the stray cases' presses, pay and shelf steps are still open.",
}
## The {fields} that HandbookUI fills in, line by line, in the order they stand. A line not named
## has none.
const FIELDS: Dictionary[String, Array] = {
	"farm_none": ["calibrate"],
	"acceptance_sampling/farm": ["unit", "day", "result"],
	"adjustment/farm": ["unit", "day", "as_found", "as_left"],
	"adjustment/farm_untraceable": ["unit", "day", "as_found", "as_left"],
	"as_found/farm": ["unit", "day", "as_found"],
	"as_left/farm": ["unit", "day", "as_left"],
	"calibration/farm": ["unit", "day", "standard", "as_found", "u", "k"],
	"interval/farm": ["unit", "day", "due"],
	"certificate/farm": ["unit", "day", "certificate", "standard"],
	"correction/farm": ["unit", "day", "as_left", "correction"],
	"k/more": ["k"],
	"k/farm": ["unit", "day", "u", "k"],
	"drift/farm": ["unit", "prev_left", "prev_day", "as_found", "day"],
	"error/farm": ["unit", "day", "as_found", "side"],
	"false_accept/farm": ["unit", "day", "as_found", "limit"],
	"guard_band/farm": ["unit", "day", "mpe", "limit", "as_found", "result"],
	"tolerance/farm": ["unit", "day", "as_found", "mpe", "in_or_out"],
	"mpe/farm": ["unit", "day", "mpe", "as_found"],
	"proficiency/farm": ["unit", "day", "result"],
	"recall/farm": ["unit", "day", "recalled_by", "result"],
	"standard/farm": ["unit", "day", "standard"],
	"repeatability/farm": ["unit", "day", "u", "k"],
	"resolution/farm": ["unit", "day", "u", "k"],
	"tur/more": ["clean", "floor"],
	"tur/farm": ["unit", "day", "mpe", "u", "k", "tur"],
	"traceability/farm": ["unit", "day", "standard", "certificate"],
	"uncertainty/farm": ["unit", "day", "as_found", "u", "k"],
	"end_of_period_reliability/farm": ["unit", "day", "in_or_out"],
	"false_accept_risk/farm": ["unit", "day", "as_found", "limit", "u", "k"],
}
## What a page of the handbook says. The rest of an entry is ids, names and the bench's own words.
const SAID: Array[String] = ["word", "plain", "more", "farm", "farm_none", "farm_untraceable", "text"]
## The one milestone that several skills may share: a level that does nothing so far.
const NOTHING_YET: String = "Nothing new yet."
## Things a milestone says are open: the skill, the milestone's level, its words, the file or list
## the thing stands in, and its id there. Its own level must not be above the milestone's.
const OPEN_BY: Array[Array] = [
	["building", 10, "fences", "structures", "fence"],
	["building", 10, "paths", "structures", "path"],
	["building", 30, "windbreaks", "structures", "windbreak"],
	["building", 30, "sheds", "structures", "shed"],
	["building", 30, "light posts", "structures", "light_post"],
	["building", 30, "small greenhouse", "structures", "small_greenhouse"],
	["building", 60, "storage crates", "structures", "storage_crate"],
	["building", 60, "wide paths", "structures", "wide_path"],
	["building", 60, "long fences", "structures", "long_fence"],
	["building", 60, "tool barn", "structures", "tool_barn"],
	["building", 99, "lookout", "structures", "lookout_tower"],
	["building", 99, "long wind wall", "structures", "wind_wall_long"],
	["cooking", 10, "Porridge", "recipes", "reed_porridge"],
	["cooking", 10, "mash", "recipes", "pod_mash"],
	["cooking", 10, "soup", "recipes", "turnip_soup"],
	["cooking", 30, "Stews", "recipes", "reed_stew"],
	["cooking", 30, "reed loaf", "recipes", "reed_loaf"],
	["cooking", 30, "fried fish", "recipes", "fish_fry"],
	["cooking", 60, "Baked beans", "recipes", "dome_baked_beans"],
	["cooking", 60, "squash cake", "recipes", "sweet_squash_cake"],
	["cooking", 60, "curry", "recipes", "vent_curry"],
	["cooking", 99, "feasts", "recipes", "harvest_feast"],
	["fishing", 10, "aquifer pool", "spots", "aquifer_pool"],
	["fishing", 30, "cave pool", "spots", "cave_pool"],
	["fishing", 30, "ice hole", "spots", "ice_hole"],
	["fishing", 60, "Frost Flats ice hole", "spots", "frost_hole"],
	["fishing", 60, "hot basalt pool", "spots", "lava_pool"],
	["taming", 10, "Dome Rabbits", "pets", "rabbit"],
	["taming", 30, "Dome Goats", "pets", "goat"],
	["taming", 60, "Cobalt Sentinel", "pets", "cobalt_sentinel"],
	["decorating", 10, "Crystal Lantern", "decor", "decor_crystal_lantern"],
	["decorating", 30, "Wall Lamp", "decor", "decor_shop_wall_lamp"],
	["decorating", 60, "Crystal Arch", "decor", "decor_crystal_arch"],
	["fabrication", 10, "stone pickaxe", "parts", "stone_pickaxe"],
	["fabrication", 30, "crystal pickaxe", "parts", "crystal_pickaxe"],
	["fabrication", 30, "Crystal Lantern", "parts", "decor_crystal_lantern"],
	["fabrication", 60, "pressure fittings", "parts", "pressure_fitting"],
	["fabrication", 60, "ice pickaxe", "parts", "ice_pickaxe"],
	["fabrication", 60, "servo housings", "parts", "servo_housing"],
	["fabrication", 99, "Crystal Chandelier", "parts", "decor_crystal_chandelier"],
	["hand_mining", 10, "stone", "nodes", "stone_seam"],
	["hand_mining", 10, "ironstone", "nodes", "ironstone_vein"],
	["hand_mining", 30, "basalt", "nodes", "basalt_nodule"],
	["hand_mining", 30, "quartz", "nodes", "quartz_seam"],
	["hand_mining", 30, "ice", "nodes", "frost_crust"],
	["hand_mining", 60, "clear ice", "nodes", "clear_ice"],
	["hand_mining", 60, "citrine", "nodes", "citrine_pocket"],
	["hand_mining", 60, "vug crystals", "nodes", "vug_crystals"],
	["hand_mining", 99, "glacial crystal", "nodes", "glacial_crystal"],
	["mechanics", 10, "rovers", "upgrades", "repair_rover"],
	["mechanics", 10, "suits", "upgrades", "repair_suit"],
	["mechanics", 30, "robot servos", "upgrades", "robot_servo"],
	["mechanics", 60, "robot bushings", "upgrades", "robot_bushings"],
	["mechanics", 60, "suits", "upgrades", "service_suit_valves"],
	["mechanics", 99, "rover frames", "upgrades", "service_rover_frame"],
	["mechanics", 99, "suit liners", "upgrades", "service_suit_liner"],
]


func _raw(path: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return raw if raw is Dictionary else {}


## Every text under `value`, as "path" -> text. An entry with an id is named by it.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			var item: Variant = value[i]
			var part: String = str((item as Dictionary)["id"]) if item is Dictionary and (item as Dictionary).has("id") else str(i)
			_walk(item, "%s/%s" % [path, part], out)
	elif value is Dictionary:
		for key: String in value:
			_walk(value[key], key if path == "" else "%s/%s" % [path, key], out)


## The handbook's texts: "entries/drift/farm" is named "drift/farm".
func _book() -> Dictionary[String, String]:
	var all: Dictionary[String, String] = {}
	_walk(_raw(BOOK), "", all)
	var out: Dictionary[String, String] = {}
	for path: String in all:
		out[path.trim_prefix("entries/")] = all[path]
	return out


## Every milestone text, as "piloting 10" -> text.
func _milestones() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for skill: Dictionary in _raw(SKILLS).get("skills", []):
		for row: Dictionary in skill["milestones"]:
			out["%s %d" % [skill["id"], int(row["level"])]] = str(row["text"])
	return out


## True if `line` holds `words` whole: "8 trays" is not in "18 trays", nor "level 8" in "level 80".
func _says(line: String, words: String) -> bool:
	return _whole(words).search(line) != null


func _whole(words: String) -> RegEx:
	return RegEx.create_from_string("(?<!\\w)(?<!\\d[ .])%s(?!\\w)(?!\\.\\d)" % words.replace(".", "\\.").replace("(", "\\(").replace(")", "\\)"))


func _record(rows: Array, id: String) -> Dictionary:
	for row: Dictionary in rows:
		if row.get("id") == id:
			return row
	return {}


func _own_level(place: String, id: String) -> int:
	match place:
		"structures":
			return int(_record(Structures.KINDS, id).get("level", -1))
		"recipes":
			for rows: Variant in _raw(RECIPES).values():
				if rows is Array and not _record(rows, id).is_empty():
					return int(_record(rows, id)["min_level"])
		"spots":
			return int(_record(_raw(FISH)["spots"], id).get("min_level", -1))
		"pets":
			return int(_record(_raw(PETS)["species"], id).get("min_level", -1))
		"decor":
			return int(_record(_raw(DECOR)["pieces"], id).get("min_decorating_level", -1))
		"parts":
			return int(_record(_raw(FAB)["recipes"], id).get("min_level", -1))
		"nodes":
			for area: String in HandMining.NODES:
				if not _record(HandMining.NODES[area], id).is_empty():
					return int(_record(HandMining.NODES[area], id)["min_level"])
		"training":
			for skill: Dictionary in _raw(SKILLS)["skills"]:
				for row: Dictionary in skill.get("training", []):
					if row["source"] == id:
						return int(row["min_level"])
		"upgrades":
			return int(_record(_jobs(), id).get("min_level", -1))
	return -1


## Every repair, service and upgrade that Mechanics opens, from the table the game reads.
func _jobs() -> Array:
	var table: Dictionary = _raw(UPGRADES)
	return (table["repairs"] as Array) + (table["upgrades"] as Array)


## What an effect in data/skills.json cuts (or adds) at `level`, in percent.
func _effect(id: String, level: int) -> float:
	return absf(float(_record(_raw(SKILLS)["effects"], id)["full"])) * GameState.effect_share(level) * 100.0


## How many robots a player of this Robotics level may order, by data/robots.json.
func _robots(level: int) -> int:
	var frame: Dictionary = _raw(ROBOTS)["frames"][0]
	var by_robot: Dictionary = frame["robotics_level_by_robot"]
	var count: int = 0
	while level >= int(by_robot.get(str(count + 1), int(frame["robotics_level"]) + count * int(frame["extra_robot_levels"]))):
		count += 1
	return count


## Every number in a milestone: the skill, the level, its words with %s for the number, and the
## number the game uses.
func _numbers() -> Array[Array]:
	var skills: Dictionary = _raw(SKILLS)
	var jobs: Array = _raw(ROBOTS)["jobs"]
	var calibrate: Dictionary = _record(jobs, "calibrate")["skill_gate"]
	var loft: Dictionary = _record(skills["unlocks"], "house_loft")["requires"]
	var storey: Dictionary = _record(skills["unlocks"], "house_second_storey")["requires"]
	var out: Array[Array] = [
		["calibration", 10, "Calibration %s", calibrate["calibration"]],
		["robotics", 10, "Robotics %s", calibrate["robotics"]],
		["robotics", 10, "Calibration %s", calibrate["calibration"]],
		["robotics", 10, "lab level %s", _record(skills["lab_gates"], "calibrate_card")["level"]],
		["robotics", 30, "WATER at %s", _record(jobs, "water")["skill_gate"]["robotics"]],
		["robotics", 30, "COLLECT SPOOL at %s", _record(jobs, "collect_spool")["skill_gate"]["robotics"]],
		["robotics", 30, "CALIBRATE at %s", calibrate["robotics"]],
		["robotics", 60, "%s robots", _robots(60)],
		["robotics", 99, "%s robots", _robots(99)],
		["robotics", 60, "level %s", _record(skills["lab_gates"], "robot_4")["level"]],
		["robotics", 99, "level %s", _record(skills["lab_gates"], "robot_4")["level"]],
		["husbandry", 10, "level %s", _record(skills["unlocks"], "molt_on_phone")["level"]],
		["hydroponics", 10, "level %s", HydroRules.SLOT_LEVELS[1]],
		["hydroponics", 30, "level %s", HydroRules.SLOT_LEVELS[2]],
		["hydroponics", 60, "level %s", HydroRules.SLOT_LEVELS[4]],
		["hydroponics", 99, "%s % less time", (1.0 - HydroRules.growth_factor(99)) * 100.0],
		["taming", 10, "level %s", _own_level("pets", "rabbit")],
		["taming", 30, "level %s", _own_level("pets", "goat")],
		["taming", 60, "level %s", _own_level("pets", "cobalt_sentinel")],
		["fishing", 10, "level %s", _own_level("spots", "aquifer_pool")],
		["fishing", 30, "cave pool (from level %s)", _own_level("spots", "cave_pool")],
		["fishing", 30, "ice hole (from level %s)", _own_level("spots", "ice_hole")],
		["fishing", 60, "Frost Flats ice hole (from level %s)", _own_level("spots", "frost_hole")],
		["fishing", 60, "hot basalt pool (from level %s)", _own_level("spots", "lava_pool")],
		["navigation", 10, "level %s", WalkAreaScene.MAP_LEVEL],
		["metrology_theory", 60, "%s sets", FalseWeight.EXTRA_SET_SOLVES],
		["prospecting", 10, "up from %s m", ProspectRules.survey_range(1)],
		["prospecting", 99, "%s % chance", ProspectRules.rare_chance(99) * 100.0],
		["decorating", 10, "Fabrication %s, you can make the Crystal Lantern", _own_level("parts", "decor_crystal_lantern")],
		["decorating", 60, "Fabrication %s, you can make the Crystal Arch", _own_level("parts", "decor_crystal_arch")],
		["decorating", 30, "Building %s", loft["building"]],
		["decorating", 60, "Building %s", storey["building"]],
	]
	for level: int in [10, 30, 60, 99]:
		out.append_array([
			["calibration", level, "Bench time −%s %", _effect("bench_time", level)],
			["calibration", level, "as-left error −%s %", _effect("as_left_residual", level)],
			["uncertainty", level, "Operator uncertainty −%s %", _effect("operator_uncertainty", level)],
			["husbandry", level, "Webbing time −%s %", _effect("molt_time", level)],
			["agronomy", level, "Lin pays %s % more", _effect("lin_price", level)],
			["field_ops", level, "−%s %", _effect("steering_usage", level)],
			["driving", level, "−%s %", _effect("steering_usage", level)],
			["earthworks", level, "%s % wider", WringTheBlocks.SKILL_WIDENING * GameState.effect_share(level) * 100.0],
			["hydroponics", level, "%s trays", HydroRules.slot_count(level)],
			["prospecting", level, "reach %s m", ProspectRules.survey_range(level)],
			["trading", level, "charge %s % less", (1.0 - TradeRules.buy_factor(level)) * 100.0],
			["trading", level, "pay %s % of", TradeRules.sell_factor(level) * 100.0],
			["decorating", level, "%s decor slots", House.slot_cap(level)],
		])
	var wording: Dictionary = {
		"run_drain": "Running tires you %s % slower.",
		"stamina_refill": "Stamina returns %s % faster.",
		"climb_drain": "Climbing tires you %s % slower.",
		"lamp_reach": "Your lamp reaches %s % farther.",
		"air_use": "Your suit uses %s % less air.",
		"extra_refills": "%s extra air refill per visit.",
		"extra_find": "%s % chance of one extra item.",
		"vent_trail": "Vent map dots are %s times as wide.",
		"rare_shape": "Rare shapes turn up %s times as often.",
		"case_presses": "Stray cases allow %s % more presses.",
		"extra_strings": "%s extra lamp",
		"tidy_neat": "Each tidy string counts as %s neat string.",
		"social_gain": "%s % more friendship from chats and gifts",
		"shuttle_fare": "Shuttle fares cost %s % less.",
		"weight_hint": "About 1/%s fewer possible weights.",
		"extra_weight": "%s extra weight set a day.",
		"spare_touch": "Each lamp string allows %s more touch",
		"fuel_use": "Your driving uses %s % less fuel.",
		"battery_use": "battery drains %s % slower",
		"dig_wear": "Digging wears your rover %s % less.",
		"repair_price": "Repairing a structure costs %s % less.",
		"bed_price": "Tank beds from Lin cost %s % less.",
	}
	for perk: Dictionary in skills.perks:
		for step: Dictionary in perk.steps:
			var amount: float = step.value
			if perk.id == "weight_hint":
				amount = 1.0 / (1.0 - amount)
				if not is_equal_approx(amount, roundf(amount)):
					out.append([perk.skill, int(step.level), "About %s/5 fewer possible weights.", (1.0 - step.value) * 5.0])
					continue
			elif perk.id not in ["extra_refills", "extra_strings", "tidy_neat", "extra_weight", "vent_trail", "rare_shape", "spare_touch"]:
				amount = absf(amount - perk.base) * 100.0
			if perk.id == "social_gain":
				out.append([perk.skill, int(step.level), "%s % more chime XP.", amount])
			out.append([perk.skill, int(step.level), wording[perk.id], amount])
	# The title a certificate carries is the skill's own name with the level that gives it.
	for skill: Dictionary in skills["skills"]:
		var line: String = str(skill["milestones"][-1]["text"])
		if line.begins_with("Your certificates"):
			out.append([skill["id"], 99, "title %s %%s" % skill["display_name"], Cosmetics.CERT_TITLE_LEVEL])
	return out


## A number as a milestone writes it: including half percents and multipliers.
func _written(value: float, skill: String) -> String:
	if skill in ["navigation", "archaeology"]:
		return String.num(snappedf(value, 0.01), 2).trim_suffix(".0")
	if skill in ["agronomy", "piloting"]:
		return String.num(snappedf(value, 0.1), 1).trim_suffix(".0")
	return str(roundi(value + 0.000001))


func test_no_text_of_the_two_files_has_the_draft_tag_but_the_tuning_notes() -> String:
	var texts: Dictionary[String, String] = _book()
	var skills: Dictionary[String, String] = {}
	_walk(_raw(SKILLS), "", skills)
	if texts.size() < 200 or skills.size() < 400:
		return "Only %d and %d texts were read." % [texts.size(), skills.size()]
	for path: String in skills:
		texts["skills " + path] = skills[path]
	for path: String in texts:
		if PlayerText.TAG in texts[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, texts[path]]
	for path: String in MAY_KEEP_TAG:
		if not PlayerText.TAG in texts.get(path, ""):
			return "%s has no tag any more, so take it off the list." % path
	return ""


func test_every_handbook_line_has_the_fields_listed_for_it() -> String:
	var lines: Dictionary[String, String] = _book()
	for path: String in FIELDS:
		if not path in lines:
			return "%s is gone." % path
	var field := RegEx.create_from_string("\\{(\\w+)\\}")
	for path: String in lines:
		if path == "_note":
			continue
		var text: String = lines[path]
		var want: Array[String] = []
		want.assign(FIELDS.get(path, []))
		var got: Array[String] = []
		for found: RegExMatch in field.search_all(text):
			got.append(found.get_string(1))
		if got != want or text.count("{") != want.size() or text.count("}") != want.size():
			return "%s has the fields %s, not %s: %s" % [path, got, want, text]
	return ""


func test_no_two_handbook_lines_are_the_same() -> String:
	var lines: Dictionary[String, String] = _book()
	var said: Dictionary[String, String] = {}
	var read: int = 0
	for path: String in lines:
		if not path.get_file() in SAID:
			continue
		read += 1
		var line: String = lines[path].strip_edges().to_lower()
		if line == "":
			return "%s says nothing." % path
		if line in said:
			return "%s and %s are the same line: %s" % [said[line], path, lines[path]]
		said[line] = path
	return "" if read > 130 else "Only %d lines were read." % read


func test_skills_share_only_the_line_for_a_level_that_does_nothing() -> String:
	var lines: Dictionary[String, String] = _milestones()
	for skill: Dictionary in _raw(SKILLS)["skills"]:
		lines["%s description" % skill["id"]] = str(skill["description"])
	if lines.size() != 185:
		return "%d lines were read, not 32 skills with 5 each, 8 steps at level 20 and 17 at level 45." % lines.size()
	var said: Dictionary[String, String] = {}
	for path: String in lines:
		var line: String = lines[path]
		if line in said and line != NOTHING_YET:
			return "%s and %s are the same line: %s" % [said[line], path, line]
		said[line] = path
	return ""


func test_every_number_in_a_milestone_is_the_games_number() -> String:
	var lines: Dictionary[String, String] = _milestones()
	var left: Dictionary[String, String] = lines.duplicate()
	for row: Array in _numbers():
		var path: String = "%s %d" % [row[0], row[1]]
		var words: String = str(row[2]).replace("%s", _written(float(row[3]), row[0]))
		if not path in lines:
			return "%s is gone." % path
		if not _says(lines[path], words):
			return "%s should say '%s', and says: %s" % [path, words, lines[path]]
		left[path] = _whole(words).sub(left[path], "", true)
	# Whatever number is still there stands for nothing the game has.
	var digit := RegEx.create_from_string("\\d")
	for path: String in left:
		if digit.search(left[path]) != null:
			return "%s has a number that is held to nothing: %s" % [path, lines[path]]
	return ""


func test_what_a_milestone_names_is_open_by_its_level() -> String:
	var lines: Dictionary[String, String] = _milestones()
	for row: Array in OPEN_BY:
		var path: String = "%s %d" % [row[0], row[1]]
		if not _says(lines.get(path, ""), row[2]):
			return "%s no longer says '%s': %s" % [path, row[2], lines.get(path, "")]
		var level: int = _own_level(row[3], row[4])
		if level < 1 or level > int(row[1]):
			return "%s says '%s', but '%s' opens at %d." % [path, row[2], row[4], level]
	return ""


## Wherever Decorating names a piece you can only craft, it names the Fabrication level too.
func test_a_milestone_names_the_second_skill_a_crafted_piece_needs() -> String:
	var lines: Dictionary[String, String] = _milestones()
	var crafted: int = 0
	var named: int = 0
	for piece: Dictionary in _raw(DECOR)["pieces"]:
		if piece.get("source", "") != "craft":
			continue
		crafted += 1
		for path: String in lines:
			if not path.begins_with("decorating ") or not _says(lines[path].to_lower(), str(piece["name"]).to_lower()):
				continue
			named += 1
			if not _says(lines[path], "With Fabrication %d, you can make the %s" % [_own_level("parts", piece["id"]), piece["name"]]):
				return "%s doesn't say which Fabrication level '%s' needs: %s" % [path, piece["name"], lines[path]]
	return "" if crafted == 22 and named == 2 else "%d crafted pieces were read, not 22, and %d were named, not 2." % [crafted, named]


## "Nothing new yet." is only said when no training and no unlock opens since the milestone before,
## and never by a skill with an effect, because an effect grows with every level.
func test_a_level_with_nothing_new_opens_nothing() -> String:
	var skills: Dictionary = _raw(SKILLS)
	var quiet: int = 0
	var growing: Dictionary[String, String] = {}
	for effect: Dictionary in skills["effects"]:
		for key: String in ["skill", "legacy_skill"]:
			if effect.has(key):
				growing[str(effect[key])] = str(effect["id"])
	for skill: Dictionary in skills["skills"]:
		var opens: Dictionary[String, int] = {}
		for row: Dictionary in skill.get("training", []):
			# Some sources stand here more than once, each time with a level of its own.
			opens["%s from %d" % [row["source"], int(row["min_level"])]] = int(row["min_level"])
		for row: Dictionary in skills["unlocks"]:
			var needs: Dictionary = row.get("requires", {row["skill"]: row["level"]})
			if needs.has(skill["id"]):
				opens[str(row["id"])] = int(needs[skill["id"]])
		for perk: Dictionary in skills.perks:
			if perk.skill == skill.id:
				for step: Dictionary in perk.steps:
					opens["%s at %d" % [perk.id, step.level]] = int(step.level)
		var before: int = 1
		for milestone: Dictionary in skill["milestones"]:
			var level: int = int(milestone["level"])
			if str(milestone["text"]).begins_with(NOTHING_YET):
				quiet += 1
				if skill["id"] in growing:
					return "%s %d says nothing is new, but '%s' grows with every level." % [skill["id"], level, growing[skill["id"]]]
				for thing: String in opens:
					if opens[thing] > before and opens[thing] <= level:
						return "%s %d says nothing is new, but '%s' opens at %d." % [skill["id"], level, thing, opens[thing]]
			before = level
	return "" if quiet == 1 else "%d quiet levels were read, expected 1." % quiet


func test_puff_boats_train_navigation_from_level_one() -> String:
	var rows: Array = DataManager.get_record(&"skills", "navigation", "skills").training
	for rarity: String in MugCall.TIERS:
		var id := "puff_" + rarity
		var xp: int = DataManager.get_record(&"skills", id, "xp_sources").xp
		if rows.count({"min_level": 1.0, "xp": float(xp), "source": id}) != 1:
			return "Missing boat lesson for " + rarity
	return ""


func test_egg_runs_train_husbandry_from_level_one() -> String:
	var rows: Array = DataManager.get_record(&"skills", "husbandry", "skills").training
	for rarity: String in MugCall.TIERS:
		var id := "egg_" + rarity
		var xp: int = DataManager.get_record(&"skills", id, "xp_sources").xp
		if rows.count({"min_level": 1.0, "xp": float(xp), "source": id}) != 1:
			return "Missing egg lesson for " + rarity
	return ""


func test_returning_mugs_trains_relationships_from_level_one() -> String:
	var rows: Array = DataManager.get_record(&"skills", "relationships", "skills").training
	for rarity: String in MugCall.TIERS:
		var id := "mug_" + rarity
		var xp: int = DataManager.get_record(&"skills", id, "xp_sources").xp
		if rows.count({"min_level": 1.0, "xp": float(xp), "source": id}) != 1:
			return "Missing mug lesson for " + rarity
	return ""


func test_joining_cores_trains_earthworks_from_level_one() -> String:
	var rows: Array = DataManager.get_record(&"skills", "earthworks", "skills").training
	for rarity: String in MugCall.TIERS:
		var id := "core_" + rarity
		var xp: int = DataManager.get_record(&"skills", id, "xp_sources").xp
		if rows.count({"min_level": 1.0, "xp": float(xp), "source": id}) != 1:
			return "Missing core lesson for " + rarity
	return ""


func test_level_99_opens_every_structure_recipe_fish_tray_and_decor_piece() -> String:
	var levels: Dictionary[String, int] = {}
	for row: Dictionary in Structures.KINDS:
		levels["structure " + str(row["id"])] = int(row["level"])
	for rows: Variant in _raw(RECIPES).values():
		if rows is Array:
			for row: Variant in rows:
				if row is Dictionary and (row as Dictionary).has("min_level"):
					levels["recipe " + str(row["id"])] = int(row["min_level"])
	for row: Dictionary in _raw(FISH)["species"]:
		levels["fish " + str(row["id"])] = int(row["min_fishing_level"])
	for row: Dictionary in _raw(DECOR)["pieces"]:
		levels["decor " + str(row["id"])] = int(row.get("min_decorating_level", 1))
	for row: Dictionary in _raw(FAB)["recipes"]:
		levels["part " + str(row["id"])] = int(row["min_level"])
	for area: String in HandMining.NODES:
		for row: Dictionary in HandMining.NODES[area]:
			levels["node " + str(row["id"])] = int(row["min_level"])
	for skill: Dictionary in _raw(SKILLS)["skills"]:
		for row: Dictionary in skill.get("training", []):
			levels["training %s from %d" % [row["source"], int(row["min_level"])]] = int(row["min_level"])
	for row: Dictionary in _jobs():
		levels["job " + str(row["id"])] = int(row["min_level"])
	for level: int in HydroRules.SLOT_LEVELS:
		levels["tray from %d" % level] = level
	for kind: String in ["structure", "recipe", "fish", "decor", "part", "node", "training", "job", "tray"]:
		if not levels.keys().any(func(thing: String) -> bool: return thing.begins_with(kind + " ")):
			return "Nothing of the kind '%s' was read." % kind
	if levels.size() < 100:
		return "Only %d things were read." % levels.size()
	for thing: String in levels:
		if levels[thing] > 99:
			return "%s opens at %d." % [thing, levels[thing]]
	return ""
