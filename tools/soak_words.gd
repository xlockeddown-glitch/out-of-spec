extends RefCounted
## What to say with a command. The game's own tests already name every answer, item and place worth trying,
## so their literal arguments are read from tests/*.gd. Ids that only live in today's farm come from pool().

const DATA: Array[String] = ["fab_recipes", "recipes", "hydro_crops", "trade_rates", "decor", "upgrades", "substrates", "animals", "robots", "fish", "crops", "tarantula_species", "pets", "quests", "zones"]

## Action -> the argument lists found for it (none for its player).
var lines: Dictionary = {}
## Data file -> its ids.
var ids: Dictionary = {}
var _literal: RegEx = RegEx.create_from_string("^\\s*(?:(?:-?\\d+(?:\\.\\d+)?|true|false|&?\"[^\"%]*\"|Vector3i\\(-?\\d+, -?\\d+, -?\\d+\\)|\\[(?:\\s*\"[^\"]*\"\\s*,?)*\\])\\s*,?\\s*)+$")


func read(commands: Node) -> void:
	for file: String in DATA:
		var found: Array[String] = []
		_ids_in(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)), found, 0)
		ids[file] = found
	var call_like: RegEx = RegEx.create_from_string("\\b(\\w+)\\(([^()\\n]*(?:\\(-?\\d+, -?\\d+, -?\\d+\\)[^()\\n]*)?)\\)|\"(\\w+)\",\\s*\\[([^\\[\\]\\n]*)\\]|\\[(\\s*\"[^\\[\\]\\n]*)\\]")
	var by_name: Dictionary = {}
	for action: StringName in commands.ACTIONS:
		by_name[str(action)] = action
		lines[action] = []
	var files: PackedStringArray = DirAccess.get_files_at("res://tests")
	files.sort()
	for file: String in files:
		if not file.ends_with(".gd") or file == "test_soak.gd":
			continue
		var text: String = FileAccess.get_file_as_string("res://tests/" + file)
		# "groundfall_step" and "groundfall_answer" are often handed their words in a bare list.
		var bare: Array[StringName] = []
		for name: String in by_name:
			if (name.ends_with("_step") or name.ends_with("_answer")) and name in text:
				bare.append(by_name[name])
		for hit: RegExMatch in call_like.search_all(text):
			if by_name.has(hit.get_string(1)):
				_keep(commands, by_name[hit.get_string(1)], hit.get_string(2))
			elif by_name.has(hit.get_string(3)):
				_keep(commands, by_name[hit.get_string(3)], hit.get_string(4))
			elif hit.get_string(5) != "":
				for action: StringName in bare:
					_keep(commands, action, hit.get_string(5))


## Every "id" in a data file, down to its third level of lists.
func _ids_in(value: Variant, found: Array[String], depth: int) -> void:
	if value is Array:
		for entry: Variant in value:
			_ids_in(entry, found, depth + 1)
	elif value is Dictionary:
		if value.get("id") is String and not value["id"] in found:
			found.append(value["id"])
		if depth < 2:
			for key: Variant in value:
				if value[key] is Array:
					_ids_in(value[key], found, depth + 1)


func _keep(commands: Node, action: StringName, words: String) -> void:
	if words.strip_edges() == "" or _literal.search(words) == null:
		return
	var given: Variant = str_to_var("[%s]" % words)
	if given is Array:
		var fitted: Variant = fit(commands, action, given)
		if fitted is Array and not fitted in lines[action]:
			lines[action].append(fitted)


## `given` as the action takes it: each argument's type checked, the ones left out filled from the
## function's own defaults. null when it doesn't fit.
func fit(commands: Node, action: StringName, given: Array) -> Variant:
	var record: Dictionary = commands._method(action)
	var takes: int = commands._own_count(action)
	var defaults: Array = record["default_args"]
	var first_default: int = (record["args"] as Array).size() - defaults.size()
	var out: Array = []
	for i: int in takes:
		var type: int = record["args"][i]["type"]
		if i < given.size():
			var value: Variant = given[i]
			if type == TYPE_STRING and value is StringName:
				value = str(value)
			elif type == TYPE_FLOAT and value is int:
				value = float(value)
			elif type == TYPE_STRING_NAME and value is String:
				value = StringName(value)
			if typeof(value) != type:
				return null
			out.append(value)
		elif i == takes - 1 and action in commands.PANEL_TARGETS:
			break  # the ID shown on the panel may be left out, but not sent blank
		elif i >= first_default:
			out.append(defaults[i - first_default])
		else:
			return null
	return out


## Values for one argument, by its name, from the farm as it stands. [] when nothing fits.
func pool(action: StringName, argument: String, farm: Node) -> Array:
	var verb: String = str(action)
	match argument:
		"instrument_id", "target":
			return farm.sensors.keys()
		"standard_id":
			return farm.all_standard_ids() if farm.has_method("all_standard_ids") else farm.owned_standards.keys()
		"crop_id":
			return ids["hydro_crops"].filter(func(id: String) -> bool: return id.begins_with("hydro") or id.begins_with("tray")) if verb.begins_with("hydro") else ids["crops"]
		"species_id", "species", "first", "second":
			return farm.enclosures.keys() + ids["tarantula_species"] + ids["pets"]
		"job_id":
			return farm.active_jobs.map(func(job: Dictionary) -> Variant: return job["job_id"])
		"index", "number", "slot":
			return range(0, 6)
		"robot_id":
			return farm.robots.keys()
		"rover_id":
			return farm.rover_transforms.keys()
		"fissure_id":
			return farm.FISSURES
		"boulder_id":
			return farm.BOULDERS
		"group_id":
			return ids["animals"]
		"recipe_id":
			return ids["fab_recipes"] if verb == "fab_craft" else ids["recipes"]
		"dish_id":
			return ids["recipes"]
		"line_id":
			return ids["trade_rates"]
		"piece_id":
			return farm.house_state.get("owned", {}).keys() + farm.decor_found.keys() + ids["decor"]
		"upgrade_id":
			return ids["upgrades"]
		"treatment_id":
			return ids["hydro_crops"]
		"npc_id":
			return ["lin", "bram", "odalys", "orin", "vance", "kestrel", "tibby", "roz", "rill", "aud1t"]
		"discipline":
			return farm.lab_areas.keys() + farm.job_board.map(func(job: Dictionary) -> Variant: return job.get("discipline", "")) + farm.active_jobs.map(func(job: Dictionary) -> Variant: return job.get("discipline", ""))
		"quest_id":
			return ids["quests"]
		"zone_id":
			return farm.zones_unlocked
		"moon", "place":
			return ["phobos", "deimos", "asteroid_belt", "outer_moons"]
		"frame_id":
			return ids["robots"]
		"spot_id":
			return ids["fish"]
		"fish_id":
			return ids["fish"]
		"tank":
			return ["main"] + farm.enclosures.keys()
		"id":
			return ids["substrates"] + ids["pets"]
		"for_day", "layout_day", "day":
			return [GameClock.get_day_index(), GameClock.get_day_index() + 1]
		"rot":
			return [0, 1, 2, 3]
		"units", "days", "steps", "tier":
			return [1, 2, 3, -1]
	return []
