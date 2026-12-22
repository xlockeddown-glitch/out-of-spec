extends RefCounted
## A made-up tarantula whose ideal climate nobody has set, for the rules on a value left unset.
## add() before use and remove() after: it stands in the loaded table only, never in data/.

const ID: String = "test_unset_morph"


static func add() -> void:
	DataManager._section_index(GameState.SPECIES_TABLE, "")[StringName(ID)] = { "id": ID, "common_name": "Unset Morph",
		"ideal_temp_c": null, "temp_tolerance_c": 0.4, "ideal_humidity_pct": null, "humidity_tolerance_pct": 1.5 }


static func remove() -> void:
	DataManager._section_index(GameState.SPECIES_TABLE, "").erase(StringName(ID))
