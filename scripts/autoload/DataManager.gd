extends Node
## Global read-only game data. Autoloaded as `DataManager` (no class_name on
## purpose: it would collide with the autoload singleton name).
##
## Files are loaded as-is (no required envelope). Two ways to read them:
##   - Record sections: arrays of objects with a string "id", indexed by id.
##     Declared in RECORD_SECTIONS. Section "" means the file root is the array.
##     -> get_record(), get_records(), get_ids()
##   - Anything else (keyed objects like instruments, guardband, npcs):
##     -> get_value("instruments/rover_steering_encoder/max_permissible_error")
##
## Treat returned Dictionaries/Arrays as read-only; they are the cached data.
##
## EXPORT NOTE: .json is not a Godot resource. export_presets.cfg includes
## `data/*.json` under "Filters to export non-resource files"; keep it there
## in any new preset, or the exported build will ship without its data.

signal data_loaded(all_ok: bool)
signal table_failed(table: StringName, reason: String)

## Table name -> res:// path.
const DATA_FILES: Dictionary = {
	&"chet_calls": "res://data/chet_calls.json",
	&"mug_cases": "res://data/mug_cases.json",
	&"jokes": "res://data/jokes.json",
	&"show_and_tell": "res://data/show_and_tell.json",
	&"character_bram": "res://data/character_bram.json",
	&"character_lin": "res://data/character_lin.json",
	&"character_kestrel": "res://data/character_kestrel.json",
	&"character_tibby": "res://data/character_tibby.json",
	&"character_roz": "res://data/character_roz.json",
	&"character_rill": "res://data/character_rill.json",
	&"character_ondine": "res://data/character_ondine.json",
	&"character_nana": "res://data/character_nana.json",
	&"character_bunting": "res://data/character_bunting.json",
	&"character_fizz": "res://data/character_fizz.json",
	&"character_pru": "res://data/character_pru.json",
	&"character_otto": "res://data/character_otto.json",
	&"character_odile": "res://data/character_odile.json",
	&"character_merritt": "res://data/character_merritt.json",
	&"character_aurelia": "res://data/character_aurelia.json",
	&"character_hester": "res://data/character_hester.json",
	&"character_desmond": "res://data/character_desmond.json",
	&"character_ilse": "res://data/character_ilse.json",
	&"character_noor": "res://data/character_noor.json",
	&"character_mungo": "res://data/character_mungo.json",
	&"character_winifred": "res://data/character_winifred.json",
	&"character_alf": "res://data/character_alf.json",
	&"character_imogen": "res://data/character_imogen.json",
	&"character_marit": "res://data/character_marit.json",
	&"character_ravi": "res://data/character_ravi.json",
	&"character_delphine": "res://data/character_delphine.json",
	&"character_lowell": "res://data/character_lowell.json",
	&"pets": "res://data/pets.json",
	&"tarantula_species": "res://data/tarantula_species.json",
	&"crops": "res://data/crops.json",
	&"sensor_drift_config": "res://data/sensor_drift_config.json",
	&"lab_handbook": "res://data/lab_handbook.json",
	&"glitches": "res://data/glitches.json",
	&"day_night": "res://data/day_night.json",
	&"dialogue_dispatches": "res://data/dialogue_dispatches.json",
	&"items": "res://data/items.json",
	&"fab_recipes": "res://data/fab_recipes.json",
	&"hydro_crops": "res://data/hydro_crops.json",
	&"trade_rates": "res://data/trade_rates.json",
	&"upgrades": "res://data/upgrades.json",
	&"economy": "res://data/economy.json",
	&"props": "res://data/props.json",
	&"skills": "res://data/skills.json",
	&"skill_paths": "res://data/skill_paths.json",
	&"star_pictures": "res://data/star_pictures.json",
	&"level_sparks": "res://data/level_sparks.json",
	&"shopping_lists": "res://data/shopping_lists.json",
	&"robots": "res://data/robots.json",
	&"jig_lines": "res://data/jig_lines.json",
	&"quests": "res://data/quests.json",
	&"maybe_cases": "res://data/maybe_cases.json",
	&"hygrometer_case": "res://data/hygrometer_case.json",
	&"survey_case": "res://data/survey_case.json",
	&"breakfast_at_sunset": "res://data/breakfast_at_sunset.json",
	&"second_opinion": "res://data/second_opinion.json",
	&"who_is_lost": "res://data/who_is_lost.json",
	&"three_rings": "res://data/three_rings.json",
	&"kindest_liar": "res://data/kindest_liar.json",
	&"nana_at_large": "res://data/nana_at_large.json",
	&"singing_cave": "res://data/singing_cave.json",
	&"somewhere_to_be": "res://data/somewhere_to_be.json",
	&"claim_case": "res://data/claim_case.json",
	&"well_rig": "res://data/well_rig.json",
	&"river_pump": "res://data/river_pump.json",
	&"water_plant": "res://data/water_plant.json",
	&"downstream": "res://data/downstream.json",
	&"pucker": "res://data/pucker.json",
	&"burrow_end": "res://data/burrow_end.json",
	&"elevator": "res://data/elevator.json",
	&"umbra": "res://data/umbra.json",  # Slice 560
	&"side_quests": "res://data/side_quests.json",
	&"late_press": "res://data/late_press.json",
	&"old_standards": "res://data/old_standards.json",
	&"line": "res://data/line.json",
	&"marmalade_run": "res://data/marmalade_run.json",
	&"door_grease": "res://data/door_grease.json",
	&"orange_seal": "res://data/orange_seal.json",
	&"short_measure": "res://data/short_measure.json",
	&"give_or_take": "res://data/give_or_take.json",
	&"chet_shifts": "res://data/chet_shifts.json",
	&"form_t4": "res://data/form_t4.json",
	&"everyday_talk": "res://data/everyday_talk.json",
	&"form_c1": "res://data/form_c1.json",
	&"groundfall": "res://data/groundfall.json",
	&"sticks": "res://data/sticks.json",
	&"daily_dials": "res://data/daily_dials.json",
	&"town_water_play": "res://data/town_water_play.json",
	&"house_calls": "res://data/house_calls.json",
	&"quiet_house": "res://data/quiet_house.json",
	&"beds": "res://data/beds.json",
	&"ring": "res://data/ring.json",
	&"bridge": "res://data/bridge.json",
	&"vote": "res://data/vote.json",
	&"certainty": "res://data/certainty.json",
	&"lab_visits": "res://data/lab_visits.json",
	&"on_behalf": "res://data/on_behalf.json",
	&"chet_errands": "res://data/chet_errands.json",
	&"first_barrel": "res://data/first_barrel.json",
	&"zones": "res://data/zones.json",
	&"animals": "res://data/animals.json",
	&"moon_play": "res://data/moon_play.json",
	&"farm_stops": "res://data/farm_stops.json",
	&"npc_rounds": "res://data/npc_rounds.json",
	&"town_rounds": "res://data/town_rounds.json",
	&"fish": "res://data/fish.json",
	&"substrates": "res://data/substrates.json",
	&"pairing": "res://data/pairing.json",
	&"spider_care": "res://data/spider_care.json",
	&"decor": "res://data/decor.json",
	&"finishes": "res://data/finishes.json",
	&"hero_bodies": "res://data/hero_bodies.json",
	&"quest_places": "res://data/quest_places.json",
	&"within_reach": "res://data/within_reach.json",
	&"coffee_truck": "res://data/coffee_truck.json",
	&"showpieces": "res://data/showpieces.json",
	&"show_tarantulas": "res://data/show_tarantulas.json",
	&"station_gifts": "res://data/station_gifts.json",
	&"station_projects": "res://data/station_projects.json",
	&"gem_gifts": "res://data/gem_gifts.json",
	&"morning_post": "res://data/morning_post.json",
	&"own_moon": "res://data/own_moon.json",
	&"hullabaloo": "res://data/hullabaloo.json",
	&"slam_cards": "res://data/slam_cards.json",
	&"chapters": "res://data/chapters.json",
	&"curios": "res://data/curios.json",
	&"hullabaloo_run": "res://data/hullabaloo_run.json",
	&"knob": "res://data/knob.json",
	&"brick_town": "res://data/brick_town.json",
	&"loudest": "res://data/loudest.json",
	&"honesty_tin": "res://data/honesty_tin.json",
	&"drift_finds": "res://data/drift_finds.json",
	&"cave_finds": "res://data/cave_finds.json",
	&"chance_talks": "res://data/chance_talks.json",
	&"far_talks": "res://data/far_talks.json",
}

## Table -> { section -> required fields (besides "id") }.
## Records missing a required field are skipped with a warning.
const RECORD_SECTIONS: Dictionary = {
	&"chet_calls": {"": ["band", "caller", "opening", "line", "choices"]},
	&"mug_cases": {"": ["rarity", "mugs", "calls"]},
	&"house_calls": {"calls": ["id", "place", "friend", "spot", "unit", "full", "mark", "big_mark", "step", "points", "allowed", "ref_spec", "holds", "pay"]},
	&"daily_dials": {"dials": ["id", "place", "prompt", "title", "unit", "low", "high", "mark", "middle", "spread", "words"]},
	&"pets": { "species": ["name", "speech"] },
	# Alien morphs carry nulls for values the art bible hasn't defined yet, so
	# numeric fields are checked where they are used, not here.
	&"tarantula_species": {
		"": ["common_name", "tier"],
	},
	&"crops": {
		"": ["name", "growth_days", "soil_moisture_target", "tolerance_band"],
	},
	&"dialogue_dispatches": {
		"morning_dispatches": ["sender", "text"],
		"audit_fines": ["title", "credit_penalty"],
	},
	&"sensor_drift_config": {},
	&"lab_handbook": { "entries": ["word", "plain", "more", "see", "farm"] },
	&"glitches": {},
	&"day_night": {},
	&"items": {},
	&"fab_recipes": {"recipes": ["display_name", "inputs", "output_store", "output_id", "count", "min_level", "source"]},
	&"hydro_crops": {
		"crops": ["display_name", "item", "growth_days", "yield", "min_level", "solution_cost", "source"],
		"treatments": ["display_name", "min_level", "source"],
	},
	&"trade_rates": {
		"goods": ["display_name", "value"],
		"lines": ["kind", "good", "min_level", "source"],
	},
	&"upgrades": {
		"repairs": ["display_name", "target", "parts", "credits", "min_level", "source"],
		"upgrades": ["display_name", "target", "parts", "credits", "min_level", "source", "wear_factor"],
	},
	&"economy": { "kestrel_spiders": ["lab_gate", "price_credits", "price_ore"] },
	&"props": {},
	&"level_sparks": { "sparks": ["big", "small", "count", "move", "flight", "colors"] },
	&"star_pictures": { "pictures": ["slot", "title", "line", "stars", "ink"] },
	&"shopping_lists": { "lists": ["title", "text"] },
	&"skills": {
		"skills": ["display_name", "scope"],
		"xp_sources": ["skill", "xp"],
		"lab_xp_sources": ["xp"],
		"lab_gates": ["level", "opens"],
		"perks": ["skill", "base", "steps"],
		"effects": ["display_name", "skill", "full"],
		"unlocks": ["display_name", "skill", "level"],
	},
	&"jig_lines": {},
	&"robots": {
		"frames": ["display_name", "id_prefix", "required_standard", "sensors"],
		"jobs": ["skill_gate"],
	},
	&"maybe_cases": {
		"episodes": ["title", "number", "after", "machine", "machine_name", "opening", "look", "witnesses",
			"kinds", "tests", "needs", "causes", "fixes", "retest", "closing", "kit", "sorry"],
	},
	&"quests": {
		"quests": ["kind", "giver", "title", "steps"],
		"keepsakes": ["display_name", "text"],
		"one_use_rewards": ["display_name", "text"],
	},
	&"zones": {
		"zones": ["name", "band", "hazards", "finds", "hub_scene", "entrance"],
	},
	&"animals": {
		"groups": ["group_size", "home_kind", "gift_id", "gift_count", "gift_price", "model_scale"],
	},
	&"farm_stops": {
		"": ["name", "position"],
	},
	&"substrates": { "substrates": ["name", "price", "likes"] },
	&"finishes": { "finishes": ["kind", "name", "price", "line"] },
	&"hero_bodies": { "bodies": ["name", "suit", "palm", "pack", "gesture", "run_arms", "loose", "can", "coat_front", "coat_back", "coat_lap", "boot", "boot_trim", "band", "under", "sit_up", "sit_toes", "arms_bend", "arms_in", "gesture_more", "idle", "happy", "bank", "tired_lean", "tired_knee", "coat_thigh"] },
	&"decor": { "pieces": ["name", "kind", "size", "surface", "slots", "min_decorating_level", "source", "theme"] },
	&"station_projects": { "projects": ["name", "place", "zone", "needs_zone", "at", "about", "gives", "stages", "daily"] },
	&"station_gifts": { "gifts": ["name", "price", "plaza", "blurb", "press", "verb", "parts", "people"] },
	&"own_moon": { "rocks": ["name", "blurb"] },
	&"slam_cards": { "cards": ["name", "line"] },
	&"chapters": { "chapters": ["title", "line", "hint"] },
	&"showpieces": { "pieces": ["name", "price", "wide", "deep", "height", "blurb", "press", "verb"] },
	&"show_tarantulas": { "species": ["name", "scientific", "card", "from", "price", "habit", "inside_m", "home", "fact", "source"] },
	&"fish": {
		"species": ["name", "spots", "min_fishing_level", "rarity", "length_cm", "weight_per_cm", "value", "difficulty"],
		"spots": ["name", "min_level", "xp_source"],
		"rarity": ["weight"],
	},
}

## Allowed `find_reward/kind` values in data/animals.json.
const ANIMAL_FIND_KINDS: Array[String] = ["crystal_ore", "credits"]

var is_loaded: bool = false
var base_quest_ids: Array[StringName] = []

var _raw: Dictionary = {}      # StringName table -> Variant (parsed JSON root)
var _records: Dictionary = {}  # StringName table -> { String section -> { StringName id -> Dictionary } }


func _ready() -> void:
	reload_all()


## (Re)loads every table. Returns true only if all tables loaded cleanly.
func reload_all() -> bool:
	_raw.clear()
	_records.clear()
	var all_ok: bool = true
	for table_key: Variant in DATA_FILES:
		var table: StringName = table_key
		if not _load_table(table, DATA_FILES[table] as String):
			all_ok = false
	base_quest_ids = get_ids(&"quests", "quests")
	for npc_id: String in NpcMoods.IDS:
		var character: Dictionary = NpcMoods.definition(npc_id)
		var issue: String = NpcMoods.problem(character)
		if issue != "":
			all_ok = _fail(StringName("character_" + npc_id), issue) and all_ok
			continue
		if not _raw.get(&"quests") is Dictionary or not _raw[&"quests"].get("quests") is Array:
			all_ok = false
			continue
		var records: Array = character["quests"]
		_section_index(&"quests", "quests").merge(_index_records("quests/" + npc_id, records, RECORD_SECTIONS[&"quests"]["quests"]))
		_raw[&"quests"]["quests"].append_array(records)
	ShowAndTell.catalog = ShowAndTell.static_catalog()
	var show_issue: String = ShowAndTell.problem(get_raw(ShowAndTell.TABLE))
	if show_issue != "":
		all_ok = _fail(ShowAndTell.TABLE, show_issue)
	var post_issue: String = MorningPost.problem(get_raw(MorningPost.TABLE))
	if post_issue != "":
		all_ok = _fail(MorningPost.TABLE, post_issue)
	var gem_issue: String = GemGifts.problem(get_raw(GemGifts.TABLE))
	if gem_issue != "":
		all_ok = _fail(GemGifts.TABLE, gem_issue)
	is_loaded = true
	data_loaded.emit(all_ok)
	return all_ok


# --- Record API ---------------------------------------------------------------

func has_record(table: StringName, id: StringName, section: String = "") -> bool:
	return _section_index(table, section).has(id)


## Returns the record, or an empty Dictionary if not found.
func get_record(table: StringName, id: StringName, section: String = "") -> Dictionary:
	var record: Variant = _section_index(table, section).get(id, {})
	return record as Dictionary


func get_records(table: StringName, section: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_section_index(table, section).values())
	return out


func get_ids(table: StringName, section: String = "") -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(_section_index(table, section).keys())
	return out


# --- Path API -----------------------------------------------------------------

func get_raw(table: StringName) -> Variant:
	return _raw.get(table)


## Walks a "/"-separated path through objects (by key) and arrays (by index).
## Returns `fallback` if any step is missing.
func get_value(table: StringName, path: String, fallback: Variant = null) -> Variant:
	var node: Variant = _raw.get(table)
	for part: String in path.split("/", false):
		match typeof(node):
			TYPE_DICTIONARY:
				var dict: Dictionary = node
				if not dict.has(part):
					return fallback
				node = dict[part]
			TYPE_ARRAY:
				var arr: Array = node
				if not part.is_valid_int() or int(part) < 0 or int(part) >= arr.size():
					return fallback
				node = arr[int(part)]
			_:
				return fallback
	return node


## Numeric value at `path`. JSON numbers arrive as float; ints are accepted too.
func get_number(table: StringName, path: String, fallback: float) -> float:
	var value: Variant = get_value(table, path, fallback)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	push_warning("DataManager[%s] '%s' is not a number; using %s." % [table, path, fallback])
	return fallback


# --- Loading ------------------------------------------------------------------

func _section_index(table: StringName, section: String) -> Dictionary:
	var sections: Dictionary = _records.get(table, {})
	var index: Variant = sections.get(section, {})
	return index as Dictionary


func _load_table(table: StringName, path: String) -> bool:
	_records[table] = {}

	if not FileAccess.file_exists(path):
		return _fail(table, "missing file %s" % path)

	var json := JSON.new()
	var err: Error = json.parse(FileAccess.get_file_as_string(path))
	if err != OK:
		return _fail(table, "%s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
	_raw[table] = PlayerText.clean_data(json.data)

	var all_ok: bool = true
	var sections: Dictionary = RECORD_SECTIONS.get(table, {})
	for section_key: Variant in sections:
		var section: String = section_key
		var source: Variant = json.data if section.is_empty() else get_value(table, section)
		if typeof(source) != TYPE_ARRAY:
			all_ok = _fail(table, "%s: section '%s' must be an array" % [path, section]) and all_ok
			continue
		(_records[table] as Dictionary)[section] = _index_records(
			"%s%s" % [table, "" if section.is_empty() else "/" + section],
			source as Array,
			sections[section] as Array)

	if table == &"animals":
		var find_problem: String = animal_find_kind_problem(get_value(table, "find_reward/kind"))
		if find_problem != "":
			all_ok = _fail(table, "%s: %s" % [path, find_problem]) and all_ok
	if table == &"maybe_cases":
		var ending_problem: String = MaybeCase.ending_problem(get_value(table, "ending"))
		if ending_problem != "":
			push_warning("DataManager[maybe_cases] %s: %s" % [path, ending_problem])

	if table == QuestEngine.TABLE:
		var pace_problem: String = QuestQueue.pace_problem(get_value(table, QuestQueue.PACE))
		if pace_problem != "":
			all_ok = _fail(table, "%s: %s" % [path, pace_problem]) and all_ok

	print_verbose("DataManager: %s loaded." % table)
	return all_ok


## Why an animals.json find_reward/kind is invalid, or "".
static func animal_find_kind_problem(kind: Variant) -> String:
	if not kind is String or not (kind as String) in ANIMAL_FIND_KINDS:
		return "unknown find_reward/kind '%s' (expected %s)" % [str(kind), ", ".join(ANIMAL_FIND_KINDS)]
	return ""


func _index_records(label: String, raw_records: Array, required: Array) -> Dictionary:
	var index: Dictionary = {}
	for i: int in raw_records.size():
		if typeof(raw_records[i]) != TYPE_DICTIONARY:
			push_warning("DataManager[%s] item %d is not an object; skipped." % [label, i])
			continue
		var record: Dictionary = raw_records[i]

		var raw_id: Variant = record.get("id")
		if typeof(raw_id) != TYPE_STRING or (raw_id as String).is_empty():
			push_warning("DataManager[%s] item %d has no string 'id'; skipped." % [label, i])
			continue
		var id := StringName(raw_id as String)
		if index.has(id):
			push_warning("DataManager[%s] duplicate id '%s'; later item skipped." % [label, id])
			continue

		var missing: Array = required.filter(func(field: Variant) -> bool: return not record.has(field))
		if not missing.is_empty():
			push_warning("DataManager[%s] '%s' missing %s; skipped." % [label, id, missing])
			continue

		if label == "fab_recipes/recipes":
			var recipe_problem: String = FabRules.recipe_problem(record)
			if recipe_problem != "":
				push_warning("DataManager[%s] '%s' %s; skipped." % [label, id, recipe_problem])
				continue

		var data_problem: String = ""
		match label:
			"hydro_crops/crops":
				data_problem = HydroRules.crop_problem(record)
			"hydro_crops/treatments":
				data_problem = HydroRules.treatment_problem(record)
			"trade_rates/goods":
				data_problem = TradeRules.good_problem(record)
			"trade_rates/lines":
				data_problem = TradeRules.line_problem(record)
			"maybe_cases/episodes":
				data_problem = MaybeCase.kinds_problem(record)
		if data_problem != "":
			push_warning("DataManager[%s] '%s' %s; skipped." % [label, id, data_problem])
			continue

		if label == "zones/zones":
			freeze(record.get("density"))
		record.make_read_only()
		index[id] = record
	return index


## Makes a dictionary or array and its nested collections read-only.
static func freeze(value: Variant) -> void:
	if value is Dictionary:
		for key: Variant in (value as Dictionary).keys():
			freeze((value as Dictionary)[key])
		(value as Dictionary).make_read_only()
	elif value is Array:
		for item: Variant in value as Array:
			freeze(item)
		(value as Array).make_read_only()


func _fail(table: StringName, reason: String) -> bool:
	push_error("DataManager[%s] %s" % [table, reason])
	table_failed.emit(table, reason)
	return false
