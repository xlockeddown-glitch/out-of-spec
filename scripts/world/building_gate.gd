class_name BuildingGate
## Slice 331 (a house on the cal lab) asks here before it spends or shows a
## house upgrade. This slice does not build the house.
##
## meets(unlock_id, player_id) is GameState.has_skill_unlock. An unlock with
## `requires` (data/skills.json) is met only when every named skill is at its
## level (GameState.skills_meet). The house rows, added only if they were
## missing, are:
##   house_bigger_footprint: Building 40 and Decorating 20
##   house_loft: Building 50 and Decorating 30
##   house_second_storey: Building 70 and Decorating 40
## Each row also carries skill/level so the skills table will load it. `requires`
## is what meets() uses.
##
## level_text(requires) is the UI line, skills in dictionary order, e.g.
## "Building 50 + Decorating 30".
##
## can_build(kind, player_id) is true when that player's Building level reaches
## the kind's gate in Structures (not the house unlocks).

## House unlock ids slice 331 can pass to meets().
const HOUSE_LOFT: String = "house_loft"
const HOUSE_BIGGER: String = "house_bigger_footprint"
const HOUSE_STOREY: String = "house_second_storey"


static func meets(unlock_id: String, player_id: String = "") -> bool:
	return GameState.has_skill_unlock(unlock_id, player_id)


## "Building 50 + Decorating 30" for a requires map of skill id -> level.
static func level_text(requires: Dictionary) -> String:
	var parts: PackedStringArray = []
	for skill: Variant in requires:
		var name: String = str(DataManager.get_record(&"skills", str(skill), "skills").get("display_name", skill))
		parts.append("%s %d" % [name, int(requires[skill])])
	return " + ".join(parts)


static func can_build(kind: String, player_id: String = "") -> bool:
	return Structures.has_kind(kind) and GameState.skill_level("building", player_id) >= Structures.level_of(kind)
