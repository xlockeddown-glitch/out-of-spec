class_name FabRules
extends RefCounted
## Fabrication recipes and quantities in data/recipes.json are [PLACEHOLDER].

## Inputs a recipe may name. Anything else is refused, not written into the farm.
const PLAIN_INPUTS: Array[String] = ["stone", "crystal_ore", "optical_silk_spools"]
const COLLECTIBLE_INPUT: String = "walk_collectibles/"
## Stores a recipe may fill. Anything else is skipped at load, not written into the farm.
const OUTPUT_STORES: Array[String] = ["parts", "tools", "decor_found"]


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
		if not positive_count(inputs[id]):
			return "has a bad quantity for '%s'." % str(id)
	return ""


## Why a recipe row cannot be loaded, or "". Quantities are positive whole numbers
## (JSON gives those as floats). The output store is parts, tools or decor_found.
static func recipe_problem(record: Dictionary) -> String:
	var inputs: String = inputs_problem(record.get("inputs"))
	if inputs != "":
		return inputs
	var store: String = str(record.get("output_store", ""))
	if not OUTPUT_STORES.has(store):
		return "has output store '%s'." % store
	if not positive_count(record.get("count")):
		return "has a bad output count."
	return ""


## A recipe quantity: a positive whole number. A bool is not one, even though it is an int.
static func positive_count(value: Variant) -> bool:
	if typeof(value) == TYPE_BOOL:
		return false
	if value is int:
		return value > 0
	if value is float:
		return is_finite(value) and value >= 1.0 and value == floorf(value)
	return false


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
	var recipe: Dictionary = DataManager.get_record(&"fab_recipes", recipe_id, "recipes")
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
	if recipe.output_store == "decor_found":
		farm.house_changed.emit()
	farm.workshop_changed.emit()
	return ""


## Shape only. An id that is not a current recipe output still loads: the recipe list changes.
static func saved_problem(data: Dictionary) -> String:
	for field: String in ["parts", "tools"]:
		var held: Variant = data.get(field, {})
		if not held is Dictionary:
			return "Invalid workshop stock in %s." % field
		for key: Variant in held:
			var count: Variant = held[key]
			if typeof(count) == TYPE_BOOL or not key is String or not WalkAreaState.is_count(count):
				return "Invalid workshop stock in %s." % field
	return ""
