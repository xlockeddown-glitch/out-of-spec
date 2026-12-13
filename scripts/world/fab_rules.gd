class_name FabRules
extends RefCounted
## Fabrication recipes and quantities in data/recipes.json are [PLACEHOLDER].

## Inputs a recipe may name. Anything else is refused, not written into the farm.
const PLAIN_INPUTS: Array[String] = ["stone", "crystal_ore", "optical_silk_spools"]
const COLLECTIBLE_INPUT: String = "walk_collectibles/"


static func material_name(id: String) -> String:
	return id.get_slice("/", id.get_slice_count("/") - 1).replace("_", " ")


## True for stone, crystal ore, silk spools, or walk_collectibles/<id> with a real id.
static func input_ok(id: String) -> bool:
	if id in PLAIN_INPUTS:
		return true
	if not id.begins_with(COLLECTIBLE_INPUT):
		return false
	var item: String = id.substr(COLLECTIBLE_INPUT.length())
	return item != "" and not item.contains("/")


## Why a recipe's inputs cannot be loaded, or "".
static func inputs_problem(inputs: Variant) -> String:
	if not inputs is Dictionary:
		return "has inputs that are not a dictionary."
	for id: Variant in inputs:
		if not id is String or not input_ok(id):
			return "has unknown input '%s'." % str(id)
	return ""


static func stock(farm: Node, id: String) -> int:
	if not input_ok(id):
		return 0
	if id.begins_with(COLLECTIBLE_INPUT):
		return int(farm.walk_collectibles.get(id.substr(COLLECTIBLE_INPUT.length()), 0))
	return int(farm.get(id))


static func problem(farm: Node, recipe: Dictionary, player_id: String) -> String:
	if recipe.is_empty():
		return "Unknown recipe."
	var level: int = int(recipe.min_level)
	if farm.skill_level("fabrication", player_id) < level:
		return "Requires Fabrication %d." % level
	for id: String in recipe.inputs:
		if not input_ok(id):
			return "Unknown material."
		if stock(farm, id) < int(recipe.inputs[id]):
			return "Requires %d %s." % [int(recipe.inputs[id]), material_name(id)]
	return ""


static func craft(farm: Node, recipe_id: String, player_id: String) -> String:
	var recipe: Dictionary = DataManager.get_record(&"recipes", recipe_id, "recipes")
	var refusal := problem(farm, recipe, player_id)
	if refusal != "":
		return refusal
	for id: String in recipe.inputs:
		if not input_ok(id):
			return "Unknown material."
		var count: int = int(recipe.inputs[id])
		match id:
			"optical_silk_spools":
				for index: int in count:
					farm._take_spool(true)
			"crystal_ore", "stone":
				farm.set(id, stock(farm, id) - count)
			_:
				var collectible: String = id.substr(COLLECTIBLE_INPUT.length())
				farm.walk_collectibles[collectible] = stock(farm, id) - count
	var store: Dictionary = farm.get(recipe.output_store)
	var item: String = recipe.output_id
	store[item] = int(store.get(item, 0)) + int(recipe.count)
	farm._award_xp(recipe.source, player_id)
	if recipe.inputs.has("crystal_ore"):
		farm.ore_changed.emit(farm.crystal_ore)
	if recipe.inputs.has("stone"):
		farm.stone_changed.emit()
	if recipe.inputs.has("optical_silk_spools"):
		farm.silk_changed.emit(farm.optical_silk_spools)
	farm.workshop_changed.emit()
	return ""


static func saved_problem(data: Dictionary) -> String:
	for field: String in ["parts", "tools"]:
		var held: Variant = data.get(field, {})
		if not held is Dictionary:
			return "Invalid workshop stock in %s." % field
		for key: Variant in held:
			var count: Variant = held[key]
			if typeof(count) == TYPE_BOOL or not key is String or not _known_output(field, key) or not WalkAreaState.is_count(count):
				return "Invalid workshop stock in %s." % field
	return ""


## True when a recipe puts `id` into the parts or tools store.
static func _known_output(store: String, id: String) -> bool:
	for recipe: Dictionary in DataManager.get_records(&"recipes", "recipes"):
		if str(recipe.get("output_store", "")) == store and str(recipe.get("output_id", "")) == id:
			return true
	return false
