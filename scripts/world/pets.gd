class_name Pets
extends RefCounted
## Pet data, save validation and rules shared by the host and the UI.

const TABLE := &"pets"
const TAME_ACTION := "tame"
const DAILY_ACTIONS := [TAME_ACTION, "pet", "help", "outing", "best"]


static func species(id: String) -> Dictionary:
	return DataManager.get_record(TABLE, id, "species")


## Kestrel sells it (SpecialPets): it has no wild animal, no level and no Taming XP.
static func is_bought(id: String) -> bool:
	return species(id).has("price")


static func for_animal(animal_id: String) -> String:
	for row: Dictionary in DataManager.get_records(TABLE, "species"):
		if not row.get("reward_only", false) and animal_id in row.get("source_animals", []):
			return row["id"]
	return ""


static func source(activity: String, id: String) -> String:
	return "pet_%s_%s" % [activity, id]


static func source_exists(activity: String, id: String) -> bool:
	return not DataManager.get_record(&"skills", source(activity, id), "xp_sources").is_empty()


static func training_level(source_id: String) -> int:
	var row: Dictionary = DataManager.get_record(&"skills", "taming", "skills")
	for tier: Dictionary in row.get("training", []):
		if tier["source"] == source_id:
			return int(tier["min_level"])
	return int(DataManager.get_number(&"skills", "level_curve/max_level", 99.0)) # [PLACEHOLDER]


static func level_problem(id: String, level: int) -> String:
	var row := species(id)
	if row.is_empty():
		return "Unknown pet species."
	if is_bought(id):
		return SpecialPets.line("not_tamed")
	if row.get("reward_only", false):
		return "This pet is available as a reward."
	if level < int(row["min_level"]):
		return "%s requires Taming level %d." % [row["name"], int(row["min_level"])]
	return ""


static func shy(farm: Node, id: String) -> String:
	var row: Dictionary = species(id)
	var missing: int = int(row.trust) - farm.animal_trust(row.source_animals[0])
	if missing <= 0:
		return ""
	var gain: int = maxi(1, int(farm.animal_trust_rule("gain_per_fed_day", 1.0)))
	var days: int = ceili(float(missing) / gain)
	return "Still shy: leave feed %d more day%s" % [days, "" if days == 1 else "s"]


static func near_wild_group(group_id: String, at: Variant, farm: Node) -> bool:
	if not at is Vector3:
		return false
	var group: Dictionary = farm.animal_group(group_id)
	if group.is_empty():
		return false
	var home: Vector3 = WildAnimals.HOME_SPOTS[group["home_kind"]]
	# [PLACEHOLDER] Host validates against the persistent feeding spot.
	return Vector2(at.x, at.z).distance_to(Vector2(home.x, home.z)) <= WildAnimals.INTERACT_REACH_M


static func allows_out(area: WalkArea, away: bool) -> bool:
	return not away and (area == null or area.allows_pets())


static func daily_key(activity: String, id: String) -> String:
	return "%s/%s" % [activity, id]


static func saved_problem(saved: Variant) -> String:
	if not saved is Dictionary:
		return "Pets must be a dictionary."
	for player: Variant in saved:
		var entry: Variant = saved[player]
		if not player is String or player.is_empty() or not entry is Dictionary:
			return "Invalid player pet record."
		var owned: Variant = entry.get("owned")
		var active: Variant = entry.get("active")
		var help: Variant = entry.get("help")
		var days: Variant = entry.get("days")
		if not owned is Dictionary or not active is String or not help is bool or not days is Dictionary:
			return "Invalid pet record fields."
		for id: Variant in owned:
			if not id is String or id.is_empty() or not owned[id] is String or owned[id].is_empty():
				return "Invalid owned pet."
		if active != "" and not owned.has(active):
			return "Active pet must be owned."
		for key: Variant in days:
			if not key is String:
				return "Invalid pet activity."
			var parts: PackedStringArray = key.split("/")
			if parts.size() != 2 or not parts[0] in DAILY_ACTIONS or parts[1].is_empty():
				return "Unknown pet activity."
			var day: Variant = days[key]
			if not (day is int or day is float) or not is_finite(float(day)) or day < 0 or day != floor(day):
				return "Invalid pet activity day."
	return ""


## Called after validation. A retired species can appear in an older farm.
static func clean(saved: Dictionary) -> Dictionary:
	var pets := saved.duplicate(true)
	for entry: Dictionary in pets.values():
		var owned: Dictionary = entry["owned"]
		for id: String in owned.keys():
			if species(id).is_empty():
				owned.erase(id)
		if not owned.has(entry["active"]):
			entry["active"] = ""
		var days: Dictionary = entry["days"]
		for key: String in days.keys():
			if species(key.get_slice("/", 1)).is_empty():
				days.erase(key)
	return pets
