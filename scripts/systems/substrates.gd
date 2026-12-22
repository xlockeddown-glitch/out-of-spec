class_name Substrates
extends RefCounted
## Lin's stock and the four physical tanks in the dome. Some caught morphs
## have enclosure records but no tank the player can visit.


static func has_tank(tank: String, enclosures: Dictionary) -> bool:
	return tank == "main" or (tank in [GameState.SENTINEL, GameState.TEST_POD_SPECIES, GameState.TERRACOTTA_KNEE]
		and enclosures.has(tank))


static func all() -> Array[Dictionary]:
	return DataManager.get_records(&"substrates", "substrates")


static func bed(id: String) -> Dictionary:
	return DataManager.get_record(&"substrates", id, "substrates")


static func species_name(id: String) -> String:
	return DataManager.get_record(GameState.SPECIES_TABLE, id).get("common_name", id)


## How much of the normal webbing time is left on this bed: 1.0 unless the spider likes it.
## Clamped, so a bad table value can never stop the webbing or finish it at once.
static func factor(id: String, species: String) -> float:
	if id == "" or bed(id).get("likes") != species:
		return 1.0
	return clampf(DataManager.get_number(&"substrates", "molt_factor", 1.0), 0.1, 1.0)


## The most Husbandry XP one day's beds give a player, as a share of the XP to their next level.
static func xp_day_share() -> float:
	return clampf(DataManager.get_number(&"substrates", "xp_day_share", 0.6), 0.0, 1.0)


static func sooner(multiplier: float) -> String:
	var percent: int = roundi(100.0 * (1.0 - multiplier))
	return "webs " + SP811.integer(percent) + " % sooner"


static func clean_stock(raw: Variant) -> Dictionary:
	var stock: Dictionary = {}
	if not raw is Dictionary:
		push_warning("Substrates: skipped invalid stock.")
		return stock
	for id: Variant in raw:
		var count: Variant = raw[id]
		# As with decor, JSON can give a whole float. Check the range before converting.
		if not id is String or bed(id).is_empty() or not FabRules.positive_count(count) or count >= 0x7fffffffffffffff:
			push_warning("Substrates: skipped an unknown substrate or invalid stock count.")
			continue
		stock[id] = int(count)
	return stock


static func clean_tanks(raw: Variant, enclosures: Dictionary) -> Dictionary:
	var tanks: Dictionary = {}
	if not raw is Dictionary:
		push_warning("Substrates: skipped invalid tank beds.")
		return tanks
	for tank: Variant in raw:
		var id: Variant = raw[tank]
		if not tank is String or not has_tank(tank, enclosures) or not id is String or bed(id).is_empty():
			push_warning("Substrates: skipped an unknown tank or substrate.")
			continue
		tanks[tank] = id
	return tanks
