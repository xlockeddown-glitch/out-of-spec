class_name FabRules
extends RefCounted
## Fabrication recipes and quantities in data/recipes.json are [PLACEHOLDER].

static func material_name(id: String) -> String:
	return id.get_slice("/", id.get_slice_count("/") - 1).replace("_", " ")


static func stock(farm: Node, id: String) -> int:
	if id.begins_with("walk_collectibles/"):
		return int(farm.walk_collectibles.get(id.get_slice("/", 1), 0))
	return int(farm.get(id))


static func problem(farm: Node, recipe: Dictionary, player_id: String) -> String:
	if recipe.is_empty():
		return "Unknown recipe."
	var level: int = int(recipe.min_level)
	if farm.skill_level("fabrication", player_id) < level:
		return "Requires Fabrication %d." % level
	for id: String in recipe.inputs:
		if stock(farm, id) < int(recipe.inputs[id]):
			return "Requires %d %s." % [int(recipe.inputs[id]), material_name(id)]
	return ""


static func craft(farm: Node, recipe_id: String, player_id: String) -> String:
	var recipe: Dictionary = DataManager.get_record(&"recipes", recipe_id, "recipes")
	var refusal := problem(farm, recipe, player_id)
	if refusal != "":
		return refusal
	for id: String in recipe.inputs:
		var count: int = int(recipe.inputs[id])
		match id:
			"optical_silk_spools":
				for index: int in count:
					farm._take_spool(true)
			"crystal_ore", "stone":
				farm.set(id, stock(farm, id) - count)
			_:
				farm.walk_collectibles[id.get_slice("/", 1)] = stock(farm, id) - count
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
		for key: Variant in data.get(field, {}):
			if not key is String or not WalkAreaState.is_count(data[field][key]):
				return "Invalid workshop stock in %s." % field
	return ""
