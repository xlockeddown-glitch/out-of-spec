extends RefCounted
## What must hold each morning. Each check returns its complaints as [kind, text] rows; none changes the farm.


## Where two values differ, as short paths: "job_log/12/pay: 40 -> 41". A type change counts.
static func differences(a: Variant, b: Variant, path: String = "", most: int = 6) -> Array[String]:
	var out: Array[String] = []
	if is_same(a, b) or typeof(a) == typeof(b) and a == b:
		return out
	if typeof(a) != typeof(b):
		out.append("%s: %s -> %s" % [path, _short(a), _short(b)])
	elif a is Dictionary:
		for key: Variant in a:
			if out.size() >= most:
				break
			if not b.has(key):
				out.append("%s/%s: %s -> gone" % [path, key, _short(a[key])])
			else:
				out.append_array(differences(a[key], b[key], "%s/%s" % [path, key], most - out.size()))
		for key: Variant in b:
			if not a.has(key) and out.size() < most:
				out.append("%s/%s: new %s" % [path, key, _short(b[key])])
	elif a is Array:
		if a.size() != b.size():
			out.append("%s: %d -> %d entries" % [path, a.size(), b.size()])
		# A list that only moved up is told by what came in at its end, not row by row.
		for step: int in range(1, mini(12, a.size())):
			if a.size() == b.size() and a.slice(step) == b.slice(0, -step):
				out.append("%s: new at the end %s" % [path, _short(b.slice(-step))])
				return out
			if a.size() == b.size() and b.slice(step) == a.slice(0, -step):
				out.append("%s: missing at the end %s" % [path, _short(a.slice(-step))])
				return out
		for i: int in mini(a.size(), b.size()):
			if out.size() >= most:
				break
			out.append_array(differences(a[i], b[i], "%s/%d" % [path, i], most - out.size()))
	elif a != b and not (a is float and is_nan(a) and is_nan(b)):
		out.append("%s: %s -> %s" % [path, _short(a), _short(b)])
	return out


static func _short(value: Variant) -> String:
	return var_to_str(value).replace("\n", " ").left(160)


## Every number that isn't finite, by path.
static func not_finite(value: Variant, path: String = "") -> Array[String]:
	var out: Array[String] = []
	match typeof(value):
		TYPE_FLOAT:
			if not is_finite(value):
				out.append(path)
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_TRANSFORM3D:
			if not value.is_finite():
				out.append(path)
		TYPE_DICTIONARY:
			for key: Variant in value:
				out.append_array(not_finite(value[key], "%s/%s" % [path, key]))
		TYPE_ARRAY:
			for i: int in value.size():
				out.append_array(not_finite(value[i], "%s/%d" % [path, i]))
	return out


## A difference that means nothing: the count a step that counts from ever began at, which nobody reads
## (QuestEngine.step_count) and a load brings down.
static func is_idle_base(row: String) -> bool:
	var path: PackedStringArray = row.get_slice(":", 0).split("/")
	if path.size() < 4 or path[-2] != "base":
		return false
	return QuestEngine.quests().any(func(quest: Dictionary) -> bool:
		return str(quest["id"]) == path[-3] and (quest["steps"] as Array).any(func(step: Dictionary) -> bool:
			return str(step["id"]) == path[-1] and bool(step.get("ever", false))))


## The save as the game writes it: it must be loadable, and load and save again to the same farm.
static func round_trip(farm: Node, data: Dictionary) -> Array:
	var problem: String = farm.farm_dict_problem(data)
	if problem != "":
		return [["save refused", problem]]
	var got: Dictionary = SaveGame.from_bytes(SaveGame.to_bytes({ "clock": { "elapsed_days": GameClock.elapsed_days }, "farm": data }), "soak")
	if got.has("problem"):
		return [["save refused", str(got["problem"])]]
	var copy: Node = (farm.get_script() as GDScript).new()
	copy.build_registry()
	problem = copy.farm_from_dict(got["data"]["farm"])
	var again: Dictionary = copy.farm_to_dict()
	copy.free()
	if problem != "":
		return [["save refused", problem]]
	return differences(data, again).map(func(row: String) -> Array: return ["save changed by loading", row])


## Names in one part of the farm that another part no longer has.
static func dangling(farm: Node, words: RefCounted) -> Array:
	var out: Array = []
	var gone: Callable = func(where: String, id: Variant) -> void: out.append(["points at nothing", "%s: %s" % [where, id]])
	for id: Variant in farm.at_oirm:
		if not farm.owned_standards.has(id) and not id in farm.standard_ids():
			gone.call("at_oirm", id)
	for id: Variant in farm.tagged_instruments:
		if farm.get_sensor(str(id)) == null:
			gone.call("tagged_instruments", id)
	for cell: Variant in farm.plantings:
		if not farm.tilled_cells.has(cell):
			gone.call("plantings on untilled ground", cell)
		if farm.crop(str(farm.plantings[cell]["crop_id"])).is_empty():
			gone.call("plantings crop", farm.plantings[cell]["crop_id"])
	for entry: Dictionary in farm.harvest_bin:
		if entry.has("crop_id") and farm.crop(str(entry["crop_id"])).is_empty():
			gone.call("harvest_bin crop", entry["crop_id"])
	var quests: Array = QuestEngine.all_ids()
	for id: Variant in farm.quest_state:
		if not str(id) in quests:
			gone.call("quest_state", id)
	for player: Variant in farm.player_quest_state:
		for id: Variant in farm.player_quest_state[player]:
			if not str(id) in quests:
				gone.call("player_quest_state", id)
	for robot: Variant in farm.robots:
		for card: Dictionary in farm.robot_cards(str(robot)):
			if card.has("target") and farm.get_sensor(str(card["target"])) == null:
				gone.call("robot card target", card["target"])
	for robot: Variant in farm.robot_proposals:
		if not farm.robots.has(robot):
			gone.call("robot_proposals", robot)
	for rover: Variant in farm.rover_owners:
		if not farm.rover_transforms.has(rover):
			gone.call("rover_owners without a place", rover)
	for job: Dictionary in farm.active_jobs:
		var quest: String = str(job.get("quest", ""))
		if quest != "" and not quest in quests and not quest.begins_with(CollapseCase.WALK_IN):
			gone.call("active_jobs quest", quest)
		if quest == "" and farm.job_standards(job).is_empty():
			gone.call("active_jobs with no standard owned", job.get("id"))
	for species: Variant in farm.enclosures:
		if not str(species) in words.ids["tarantula_species"]:
			gone.call("enclosures species", species)
	for player: Variant in farm.dishes_held:
		for dish: Variant in farm.dishes_held[player]:
			if not str(dish) in words.ids["recipes"]:
				gone.call("dishes_held", dish)
	if farm._spool_species.size() != farm.optical_silk_spools:
		out.append(["counts disagree", "optical_silk_spools %d, their species %d" % [farm.optical_silk_spools, farm._spool_species.size()]])
	for amount: String in ["crystal_ore", "stone", "optical_silk_spools", "camp_supplies", "ice_cores_held", "credibility"]:
		if float(farm.get(amount)) < 0.0:
			out.append(["below zero", "%s = %s" % [amount, farm.get(amount)]])
	for table: String in ["parts", "walk_collectibles", "feed_bin", "decor_found", "substrate_stock"]:
		for key: Variant in farm.get(table):
			var held: Variant = farm.get(table)[key]
			if (held is int or held is float) and held < 0:
				out.append(["below zero", "%s/%s = %s" % [table, key, held]])
	return out


## Quests taken and not done: id (player's own: "who/id") -> [day taken, steps done, steps in all].
static func open_quests(farm: Node) -> Dictionary:
	var out: Dictionary = {}
	var steps: Dictionary = {}
	for quest: Dictionary in QuestEngine.quests():
		steps[str(quest["id"])] = (quest["steps"] as Array).size()
	var note: Callable = func(name: String, id: String, entry: Variant) -> void:
		if entry is Dictionary and int(entry.get("accepted", -1)) >= 0 and int(entry.get("done", -1)) < 0:
			out[name] = [int(entry["accepted"]), (entry.get("steps_done", []) as Array).size(), int(steps.get(id, 0))]
	for id: Variant in farm.quest_state:
		note.call(str(id), str(id), farm.quest_state[id])
	for player: Variant in farm.player_quest_state:
		for id: Variant in farm.player_quest_state[player]:
			note.call("%s/%s" % [player, id], str(id), farm.player_quest_state[player][id])
	return out


## How many bytes each saved thing takes.
static func sizes(data: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in data:
		out[str(key)] = var_to_bytes(data[key]).size()
	return out
